#!/usr/bin/env python3
"""
Lex Pro - server MCP remoto (HTTP) con abbonamenti.

Solo libreria standard di Python 3.9+. Avvio:
    LEX_PRO_DB=lexpro.db STRIPE_WEBHOOK_SECRET=whsec_... python3 lex_pro_server.py --port 8080

Endpoint:
    POST /mcp              protocollo MCP (JSON-RPC, risposta application/json)
                           richiede "Authorization: Bearer <chiave Lex Pro>"
    POST /stripe/webhook   eventi Stripe che attivano o sospendono le chiavi
    GET  /health           controllo di funzionamento

Gestione chiavi (amministratore):
    python3 lex_pro_server.py nuova-chiave --email avv@studio.it --piano pro [--studio "Studio Rossi"]
    python3 lex_pro_server.py elenco-chiavi
    python3 lex_pro_server.py indicizza-cost --anno 2019 --da 1 --a 300
"""
import argparse
import hashlib
import html
import urllib.parse
import hmac
import json
import os
import re
import secrets
import sqlite3
import sys
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

QUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(QUI, "..", "lex-plus", "servers"))
import fonti_giuridiche as fg  # noqa: E402  (strumenti di Lex Plus)

VERSIONE = "0.1.0"
DB_PATH = os.environ.get("LEX_PRO_DB", os.path.join(QUI, "lexpro.db"))
STRIPE_SECRET = os.environ.get("STRIPE_WEBHOOK_SECRET", "")
ADMIN_TOKEN = os.environ.get("LEX_PRO_ADMIN_TOKEN", "")
SITO = os.path.join(QUI, "sito")
PAGINE = {"/": "index.html", "/privacy": "privacy.html", "/termini": "termini.html"}
LIMITI = {"pro": {"richieste_giorno": 500, "documenti_studio": 0},
          "studio": {"richieste_giorno": 2500, "documenti_studio": 5000},
          "prova": {"richieste_giorno": 100, "documenti_studio": 50}}

_lock = threading.Lock()


# ---------------------------------------------------------------------------
# Database
# ---------------------------------------------------------------------------
def db():
    con = sqlite3.connect(DB_PATH, check_same_thread=False)
    con.row_factory = sqlite3.Row
    return con


def init_db():
    with _lock, db() as c:
        c.executescript("""
        CREATE TABLE IF NOT EXISTS chiavi (
            hash TEXT PRIMARY KEY, prefisso TEXT, email TEXT, studio TEXT,
            piano TEXT, attiva INTEGER DEFAULT 1, stripe_customer TEXT,
            scadenza REAL, creata REAL);
        CREATE TABLE IF NOT EXISTS chiavi_da_consegnare (session_id TEXT PRIMARY KEY, chiave TEXT, creata REAL);
        CREATE TABLE IF NOT EXISTS uso (hash TEXT, giorno TEXT, n INTEGER, PRIMARY KEY(hash, giorno));
        CREATE VIRTUAL TABLE IF NOT EXISTS archivio USING fts5(
            fonte, organo, estremi, data, url UNINDEXED, testo, tokenize='unicode61 remove_diacritics 2');
        CREATE VIRTUAL TABLE IF NOT EXISTS documenti_studio USING fts5(
            studio UNINDEXED, titolo, testo, aggiunto UNINDEXED, tokenize='unicode61 remove_diacritics 2');
        """)


def _h(chiave):
    return hashlib.sha256(chiave.encode()).hexdigest()


def nuova_chiave(email, piano="pro", studio=None, giorni=None, stripe_customer=None):
    if piano not in LIMITI:
        raise ValueError("piano non valido: %s" % piano)
    chiave = "lexpro_" + secrets.token_urlsafe(24)
    scad = time.time() + giorni * 86400 if giorni else None
    with _lock, db() as c:
        c.execute("INSERT INTO chiavi VALUES (?,?,?,?,?,1,?,?,?)",
                  (_h(chiave), chiave[:12], email, studio or email, piano, stripe_customer, scad, time.time()))
    return chiave  # mostrata una sola volta: nel database resta solo l'impronta


def verifica_chiave(chiave):
    if not chiave:
        return None, "Manca la chiave Lex Pro (intestazione Authorization: Bearer ...)."
    with _lock, db() as c:
        r = c.execute("SELECT * FROM chiavi WHERE hash=?", (_h(chiave),)).fetchone()
        if not r:
            return None, "Chiave Lex Pro non valida."
        if not r["attiva"]:
            return None, "Abbonamento Lex Pro sospeso o disdetto."
        if r["scadenza"] and r["scadenza"] < time.time():
            return None, "Periodo di prova o abbonamento scaduto."
        giorno = time.strftime("%Y-%m-%d")
        c.execute("INSERT INTO uso VALUES (?,?,1) ON CONFLICT(hash, giorno) DO UPDATE SET n=n+1", (r["hash"], giorno))
        n = c.execute("SELECT n FROM uso WHERE hash=? AND giorno=?", (r["hash"], giorno)).fetchone()["n"]
    if n > LIMITI[r["piano"]]["richieste_giorno"]:
        return None, "Limite giornaliero di richieste del piano raggiunto."
    return dict(r), None


# ---------------------------------------------------------------------------
# Strumenti Pro
# ---------------------------------------------------------------------------
def _fts_query(testo):
    parole = re.findall(r"[\wÀ-ÿ]{2,}", testo.lower())
    return " ".join('"%s"' % p for p in parole[:12]) or '""'


def cerca_archivio(query, fonte=None, limite=10):
    sql = ("SELECT fonte, organo, estremi, data, url, snippet(archivio, 5, '[', ']', ' … ', 24) AS estratto "
           "FROM archivio WHERE archivio MATCH ?")
    args = [_fts_query(query)]
    if fonte:
        sql += " AND fonte = ?"
        args.append(fonte)
    sql += " ORDER BY rank LIMIT ?"
    args.append(max(1, min(int(limite), 30)))
    with _lock, db() as c:
        righe = [dict(r) for r in c.execute(sql, args)]
    return {"query": query, "risultati": righe, "n": len(righe),
            "nota": "Archivio Lex Pro indicizzato da fonti ufficiali. Aprire il link per leggere il testo integrale prima di citare."}


def aggiungi_documento_studio(utente, titolo, testo):
    lim = LIMITI[utente["piano"]]["documenti_studio"]
    if lim == 0:
        return {"errore": "L'archivio dello studio è incluso nel piano Studio."}
    with _lock, db() as c:
        n = c.execute("SELECT count(*) FROM documenti_studio WHERE studio=?", (utente["studio"],)).fetchone()[0]
        if n >= lim:
            return {"errore": "Limite di %d documenti raggiunto per il piano." % lim}
        c.execute("INSERT INTO documenti_studio VALUES (?,?,?,?)", (utente["studio"], titolo, testo, time.time()))
    return {"ok": True, "titolo": titolo, "documenti_totali": n + 1}


def cerca_documenti_studio(utente, query, limite=10):
    with _lock, db() as c:
        righe = [dict(r) for r in c.execute(
            "SELECT rowid AS id, titolo, snippet(documenti_studio, 2, '[', ']', ' … ', 24) AS estratto "
            "FROM documenti_studio WHERE documenti_studio MATCH ? AND studio = ? ORDER BY rank LIMIT ?",
            (_fts_query(query), utente["studio"], max(1, min(int(limite), 30))))]
    return {"query": query, "risultati": righe, "n": len(righe),
            "nota": "Documenti privati dello studio: visibili solo con le chiavi di questo studio."}


SEGNALI_VIGENZA = [
    (r"\babrogat[oaie]\b", "risulta la parola 'abrogato'"),
    (r"illegittimit[àa] costituzionale", "menzione di illegittimità costituzionale"),
    (r"\bsoppress[oaie]\b", "risulta la parola 'soppresso'"),
    (r"\(\(|\)\)", "testo con modifiche evidenziate tra doppie parentesi"),
]


def controlla_vigenza(codice=None, articolo=None, tipo=None, numero=None, data=None):
    ln = fg.link_norma(tipo=tipo, numero=numero, data=data, articolo=articolo, codice=codice)
    if "errore" in ln:
        return ln
    pagina = fg.leggi_fonte_ufficiale(ln["url"], max_caratteri=200000)
    if "errore" in pagina:
        return {"url": ln["url"], **pagina}
    testo = pagina.get("testo", "")
    estratto = testo
    if articolo:
        m = re.search(r"Art\.\s*%s\b" % re.escape(str(articolo).replace("-", "[- ]?")), testo)
        if m:
            estratto = testo[m.start(): m.start() + 4000]
    segnali = [desc for pat, desc in SEGNALI_VIGENZA if re.search(pat, estratto, re.I)]
    return {"atto": ln.get("atto"), "articolo": articolo, "url": ln["url"],
            "segnali": segnali,
            "esito": "DA CONTROLLARE" if segnali else "NESSUN SEGNALE DI MODIFICA NEL TESTO VIGENTE",
            "estratto": estratto[:1500],
            "nota": "Controllo automatico sul testo vigente di Normattiva: in caso di segnali, verificare la multivigenza e la giurisprudenza costituzionale."}


# ---------------------------------------------------------------------------
# Indicizzazione (amministratore): Corte costituzionale
# ---------------------------------------------------------------------------
def indicizza_corte_costituzionale(anno, da, a, pausa=2.0):
    fatte = 0
    for numero in range(da, a + 1):
        url = "https://www.cortecostituzionale.it/scheda-pronuncia/%d/%d" % (anno, numero)
        p = fg.leggi_fonte_ufficiale(url, max_caratteri=60000)
        testo = p.get("testo", "")
        if "errore" in p or "ECLI:IT:COST" not in testo:
            continue
        m = re.search(r"(Sentenza|Ordinanza)\s+\d+/\d{4}", testo)
        dep = re.search(r"Deposito del\s*([\d/]+)", testo)
        with _lock, db() as c:
            c.execute("DELETE FROM archivio WHERE url=?", (url,))
            c.execute("INSERT INTO archivio VALUES (?,?,?,?,?,?)",
                      ("corte_costituzionale", "Corte costituzionale",
                       (m.group(0) if m else "Pronuncia %d/%d" % (numero, anno)) + " (ECLI:IT:COST:%d:%d)" % (anno, numero),
                       dep.group(1) if dep else str(anno), url, testo))
        fatte += 1
        time.sleep(pausa)
    return fatte


def aggiungi_all_archivio(fonte, organo, estremi, data, url, testo):
    with _lock, db() as c:
        c.execute("INSERT INTO archivio VALUES (?,?,?,?,?,?)", (fonte, organo, estremi, data, url, testo))


# ---------------------------------------------------------------------------
# MCP
# ---------------------------------------------------------------------------
STRUMENTI_PRO = [
    {"name": "cerca_archivio",
     "description": "Cerca nell'archivio Lex Pro di pronunce ufficiali già indicizzate (Corte costituzionale, e altre fonti man mano aggiunte). Restituisce estremi, data, link ufficiale ed estratto.",
     "inputSchema": {"type": "object", "required": ["query"], "properties": {
         "query": {"type": "string"}, "fonte": {"type": "string"}, "limite": {"type": "integer"}}}},
    {"name": "controlla_vigenza",
     "description": "Controlla sul testo vigente di Normattiva se un articolo mostra segnali di abrogazione, modifica o illegittimità costituzionale.",
     "inputSchema": {"type": "object", "properties": {
         "codice": {"type": "string"}, "articolo": {"type": "string"}, "tipo": {"type": "string"},
         "numero": {"type": "string"}, "data": {"type": "string"}}}},
    {"name": "aggiungi_documento_studio",
     "description": "Aggiunge all'archivio privato dello studio il testo di un provvedimento o documento (piano Studio).",
     "inputSchema": {"type": "object", "required": ["titolo", "testo"], "properties": {
         "titolo": {"type": "string"}, "testo": {"type": "string"}}}},
    {"name": "cerca_documenti_studio",
     "description": "Cerca nell'archivio privato dello studio.",
     "inputSchema": {"type": "object", "required": ["query"], "properties": {
         "query": {"type": "string"}, "limite": {"type": "integer"}}}},
]
STRUMENTI = fg.TOOLS + STRUMENTI_PRO


def esegui(nome, args, utente):
    if nome in fg.HANDLERS:
        return fg.HANDLERS[nome](args)
    if nome == "cerca_archivio":
        return cerca_archivio(args["query"], args.get("fonte"), args.get("limite") or 10)
    if nome == "controlla_vigenza":
        return controlla_vigenza(**{k: args.get(k) for k in ("codice", "articolo", "tipo", "numero", "data")})
    if nome == "aggiungi_documento_studio":
        return aggiungi_documento_studio(utente, args["titolo"], args["testo"])
    if nome == "cerca_documenti_studio":
        return cerca_documenti_studio(utente, args["query"], args.get("limite") or 10)
    raise KeyError(nome)


def gestisci_rpc(msg, utente):
    metodo, id_ = msg.get("method"), msg.get("id")
    if id_ is None:
        return None
    ok = lambda r: {"jsonrpc": "2.0", "id": id_, "result": r}  # noqa: E731
    err = lambda c, m: {"jsonrpc": "2.0", "id": id_, "error": {"code": c, "message": m}}  # noqa: E731
    if metodo == "initialize":
        return ok({"protocolVersion": (msg.get("params") or {}).get("protocolVersion") or "2025-06-18",
                   "capabilities": {"tools": {"listChanged": False}},
                   "serverInfo": {"name": "lex-pro", "version": VERSIONE},
                   "instructions": "Lex Pro: fonti giuridiche ufficiali, archivio indicizzato, vigenza e archivio dello studio. Citare solo ciò che è verificato sulla fonte ufficiale."})
    if metodo == "ping":
        return ok({})
    if metodo == "tools/list":
        return ok({"tools": STRUMENTI})
    if metodo == "tools/call":
        p = msg.get("params") or {}
        try:
            out = esegui(p.get("name"), p.get("arguments") or {}, utente)
        except KeyError:
            return err(-32602, "Strumento sconosciuto: %s" % p.get("name"))
        except Exception as e:  # noqa: BLE001
            return ok({"content": [{"type": "text", "text": "Errore: %s" % e}], "isError": True})
        return ok({"content": [{"type": "text", "text": json.dumps(out, ensure_ascii=False, indent=2)}],
                   "isError": isinstance(out, dict) and "errore" in out})
    if metodo in ("resources/list", "prompts/list"):
        return ok({metodo.split("/")[0]: []})
    return err(-32601, "Metodo non supportato: %s" % metodo)


# ---------------------------------------------------------------------------
# Stripe
# ---------------------------------------------------------------------------
def verifica_firma_stripe(corpo, intestazione, segreto, tolleranza=300):
    if not segreto or not intestazione:
        return False
    parti = dict(p.split("=", 1) for p in intestazione.split(",") if "=" in p)
    ts, firma = parti.get("t"), parti.get("v1")
    if not ts or not firma or abs(time.time() - int(ts)) > tolleranza:
        return False
    atteso = hmac.new(segreto.encode(), (ts + ".").encode() + corpo, hashlib.sha256).hexdigest()
    return hmac.compare_digest(atteso, firma)


def gestisci_evento_stripe(evento):
    tipo = evento.get("type", "")
    ogg = (evento.get("data") or {}).get("object") or {}
    cliente = ogg.get("customer")
    if not cliente:
        return "ignorato"
    if tipo == "checkout.session.completed":
        email = ogg.get("customer_email") or (ogg.get("customer_details") or {}).get("email") or ""
        meta = ogg.get("metadata") or {}
        piano = meta.get("piano", "pro") if meta.get("piano", "pro") in LIMITI else "pro"
        chiave = nuova_chiave(email, piano, meta.get("studio"), stripe_customer=cliente)
        with _lock, db() as c:
            c.execute("INSERT OR REPLACE INTO chiavi_da_consegnare VALUES (?,?,?)", (ogg.get("id"), chiave, time.time()))
        return "chiave creata"
    if tipo in ("customer.subscription.deleted", "invoice.payment_failed"):
        stato = 0
    elif tipo in ("customer.subscription.created", "customer.subscription.updated", "invoice.paid"):
        stato = 1 if ogg.get("status", "active") in ("active", "trialing", "paid") else 0
    else:
        return "ignorato"
    with _lock, db() as c:
        c.execute("UPDATE chiavi SET attiva=? WHERE stripe_customer=?", (stato, cliente))
    return "attivata" if stato else "sospesa"


# ---------------------------------------------------------------------------
# HTTP
# ---------------------------------------------------------------------------
class Gestore(BaseHTTPRequestHandler):
    server_version = "LexPro/" + VERSIONE

    def _json(self, codice, dati, extra=None):
        corpo = json.dumps(dati, ensure_ascii=False).encode()
        self.send_response(codice)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(corpo)))
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(corpo)

    def log_message(self, fmt, *args):  # niente contenuti degli atti nei log
        sys.stderr.write("%s %s\n" % (self.command, self.path.split("?")[0]))

    def do_GET(self):
        if self.path.startswith("/benvenuto"):
            sid = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query).get("session_id", [""])[0]
            with _lock, db() as c:
                r = c.execute("SELECT chiave FROM chiavi_da_consegnare WHERE session_id=?", (sid,)).fetchone()
                if r:
                    c.execute("DELETE FROM chiavi_da_consegnare WHERE session_id=?", (sid,))
            testo = ("<h1>Benvenuto in Lex Pro</h1><p>Il pagamento è confermato. Questa è la tua chiave personale: viene mostrata <strong>una sola volta</strong>, copiala e conservala.</p>"
                     "<pre style='font-size:18px'>%s</pre><ol><li>Apri Claude e installa il plugin <strong>Lex Pro</strong>.</li><li>Quando Claude la chiede, incolla questa chiave.</li></ol>" % html.escape(r["chiave"])
                     if r else "<h1>Lex Pro</h1><p>Chiave già consegnata o pagamento non ancora confermato: ricarica tra qualche secondo o scrivi all'assistenza.</p>")
            corpo = ("<!doctype html><html lang='it'><meta charset='utf-8'><meta name='viewport' content='width=device-width, initial-scale=1'><title>Lex Pro</title>"
                     "<style>body{margin:0;font-family:system-ui,-apple-system,sans-serif;background:#f5f6f9;color:#1d2433;line-height:1.55}"
                     "header{background:#12264a;color:#d6aa52;text-align:center;padding:28px 16px;font-size:36px}"
                     "main{max-width:640px;margin:32px auto;padding:28px;background:#fff;border:1px solid #e3e6ec;border-radius:12px}"
                     "h1{margin:0 0 12px;font-size:26px}pre{background:#12264a;color:#fff;padding:16px;border-radius:8px;white-space:pre-wrap;word-break:break-all}</style>"
                     "<header>⚖</header><main>%s</main></html>" % testo).encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(corpo)))
            self.end_headers()
            self.wfile.write(corpo)
            return
        if self.path == "/health":
            return self._json(200, {"ok": True, "versione": VERSIONE})
        if self.path.split("?")[0] in PAGINE:
            with open(os.path.join(SITO, PAGINE[self.path.split("?")[0]]), encoding="utf-8") as f:
                pagina = f.read()
            pagina = (pagina.replace("{{LINK_PRO}}", os.environ.get("LINK_PRO", "#prezzi"))
                      .replace("{{LINK_STUDIO}}", os.environ.get("LINK_STUDIO", "#prezzi")))
            corpo = pagina.encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(corpo)))
            self.end_headers()
            self.wfile.write(corpo)
            return
        if self.path == "/mcp":
            self.send_response(405)
            self.send_header("Allow", "POST")
            self.end_headers()
            return
        self._json(404, {"errore": "non trovato"})

    def do_DELETE(self):
        self.send_response(405)
        self.end_headers()

    def do_POST(self):
        n = int(self.headers.get("Content-Length") or 0)
        if n > 10_000_000:
            return self._json(413, {"errore": "richiesta troppo grande"})
        corpo = self.rfile.read(n)
        if self.path == "/admin/chiavi":
            tok = self.headers.get("Authorization", "")[7:]
            if not ADMIN_TOKEN or not hmac.compare_digest(tok.encode(), ADMIN_TOKEN.encode()):
                return self._json(401, {"errore": "non autorizzato"})
            d = json.loads(corpo or b"{}")
            try:
                k = nuova_chiave(d["email"], d.get("piano", "prova"), d.get("studio"), d.get("giorni", 14 if d.get("piano", "prova") == "prova" else None))
            except (KeyError, ValueError) as e:
                return self._json(400, {"errore": str(e)})
            return self._json(200, {"chiave": k})
        if self.path == "/stripe/webhook":
            if not verifica_firma_stripe(corpo, self.headers.get("Stripe-Signature"), STRIPE_SECRET):
                return self._json(400, {"errore": "firma non valida"})
            return self._json(200, {"esito": gestisci_evento_stripe(json.loads(corpo))})
        if self.path != "/mcp":
            return self._json(404, {"errore": "non trovato"})
        auth = self.headers.get("Authorization", "")
        chiave = auth[7:].strip() if auth.lower().startswith("bearer ") else ""
        utente, problema = verifica_chiave(chiave)
        if not utente:
            return self._json(401, {"jsonrpc": "2.0", "id": None, "error": {"code": -32001, "message": problema}},
                              {"WWW-Authenticate": 'Bearer realm="lex-pro"'})
        try:
            msg = json.loads(corpo)
        except json.JSONDecodeError:
            return self._json(400, {"jsonrpc": "2.0", "id": None, "error": {"code": -32700, "message": "JSON non valido"}})
        if isinstance(msg, list):
            risposte = [r for r in (gestisci_rpc(m, utente) for m in msg) if r]
            if not risposte:
                self.send_response(202)
                self.end_headers()
                return
            return self._json(200, risposte)
        r = gestisci_rpc(msg, utente)
        if r is None:
            self.send_response(202)
            self.end_headers()
            return
        self._json(200, r)


def main():
    ap = argparse.ArgumentParser(description="Lex Pro server")
    sub = ap.add_subparsers(dest="cmd")
    ap.add_argument("--port", type=int, default=int(os.environ.get("PORT", 8080)))
    ap.add_argument("--host", default="0.0.0.0")
    k = sub.add_parser("nuova-chiave")
    k.add_argument("--email", required=True)
    k.add_argument("--piano", default="pro", choices=list(LIMITI))
    k.add_argument("--studio")
    k.add_argument("--giorni", type=int)
    k.add_argument("--stripe-customer")
    sub.add_parser("elenco-chiavi")
    ix = sub.add_parser("indicizza-cost")
    ix.add_argument("--anno", type=int, required=True)
    ix.add_argument("--da", type=int, default=1)
    ix.add_argument("--a", type=int, required=True)
    a = ap.parse_args()
    init_db()
    if a.cmd == "nuova-chiave":
        print(nuova_chiave(a.email, a.piano, a.studio, a.giorni, a.stripe_customer))
    elif a.cmd == "elenco-chiavi":
        with db() as c:
            for r in c.execute("SELECT prefisso, email, studio, piano, attiva, scadenza FROM chiavi"):
                print(dict(r))
    elif a.cmd == "indicizza-cost":
        print("Pronunce indicizzate:", indicizza_corte_costituzionale(a.anno, a.da, a.a))
    else:
        print("Lex Pro in ascolto su http://%s:%d/mcp" % (a.host, a.port))
        ThreadingHTTPServer((a.host, a.port), Gestore).serve_forever()


if __name__ == "__main__":
    main()
