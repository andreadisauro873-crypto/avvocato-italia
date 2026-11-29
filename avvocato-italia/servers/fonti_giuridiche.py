#!/usr/bin/env python3
"""
Server MCP "fonti-giuridiche-it" per il plugin Avvocato Italia.

Solo libreria standard di Python (3.9+): nessuna installazione richiesta.
Parla il protocollo MCP su stdio (JSON-RPC, un messaggio per riga).

Strumenti:
  - elenco_fonti            catalogo delle fonti con livello di affidabilità
  - analizza_citazione      estrae citazioni (sentenze, ECLI, norme) e crea link di verifica ufficiali
  - link_norma              costruisce il link Normattiva (URN) a una legge o a un articolo di codice
  - query_ricerca_ufficiale prepara ricerche web limitate ai siti ufficiali
  - valuta_affidabilita     classifica una fonte (URL) per affidabilità
  - leggi_fonte_ufficiale   scarica e ripulisce il testo di una pagina, solo da domini ufficiali
"""
import html
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from html.parser import HTMLParser

SERVER_NAME = "fonti-giuridiche-it"
SERVER_VERSION = "0.2.0"

# ---------------------------------------------------------------------------
# Catalogo fonti
# Livelli: A = fonte ufficiale (testo autentico o istituzionale)
#          B = fonte istituzionale secondaria / pubblica ma non ufficiale
#          C = editoria giuridica / riviste / banche dati private (affidabili ma da riscontrare)
#          D = fonte non verificabile (blog, forum, siti commerciali, AI)
# ---------------------------------------------------------------------------
FONTI = [
    {"id": "normattiva", "nome": "Normattiva", "livello": "A", "area": "normativa",
     "domini": ["normattiva.it"], "url": "https://www.normattiva.it/",
     "copertura": "Leggi e atti normativi statali vigenti e storici (multivigenza), codici.",
     "accesso": "Gratuito, pubblico."},
    {"id": "gazzetta", "nome": "Gazzetta Ufficiale", "livello": "A", "area": "normativa",
     "domini": ["gazzettaufficiale.it"], "url": "https://www.gazzettaufficiale.it/",
     "copertura": "Testo ufficiale pubblicato di leggi, decreti, atti; serie speciali (Corte cost., UE, concorsi, regioni).",
     "accesso": "Gratuito per la consultazione."},
    {"id": "cassazione", "nome": "Corte di Cassazione - SentenzeWeb (Italgiure)", "livello": "A", "area": "giurisprudenza",
     "domini": ["italgiure.giustizia.it", "cortedicassazione.it"], "url": "https://www.italgiure.giustizia.it/sncass/",
     "copertura": "Sentenze e ordinanze civili e penali della Cassazione degli ultimi anni (circa 5 anni) in accesso libero; massime e archivio completo tramite Italgiure Web (abbonamento per avvocati).",
     "accesso": "SentenzeWeb gratuito; Italgiure completo a pagamento. Ricerca tramite modulo, nessuna API pubblica."},
    {"id": "corte_costituzionale", "nome": "Corte costituzionale", "livello": "A", "area": "giurisprudenza",
     "domini": ["cortecostituzionale.it"], "url": "https://www.cortecostituzionale.it/",
     "copertura": "Tutte le sentenze e ordinanze dal 1956, con massime ufficiali; open data.",
     "accesso": "Gratuito, pubblico."},
    {"id": "giustizia_amministrativa", "nome": "Giustizia amministrativa (Consiglio di Stato, TAR, CGARS)", "livello": "A", "area": "giurisprudenza",
     "domini": ["giustizia-amministrativa.it"], "url": "https://www.giustizia-amministrativa.it/",
     "copertura": "Provvedimenti pubblicati di Consiglio di Stato, TAR e CGA Sicilia; pareri.",
     "accesso": "Gratuito, ricerca tramite modulo."},
    {"id": "corte_conti", "nome": "Corte dei conti", "livello": "A", "area": "giurisprudenza",
     "domini": ["corteconti.it"], "url": "https://www.corteconti.it/",
     "copertura": "Sentenze, deliberazioni e pareri delle sezioni giurisdizionali e di controllo.",
     "accesso": "Gratuito, ricerca tramite banca dati."},
    {"id": "giustizia_tributaria", "nome": "Giustizia tributaria - banca dati CeRDEF/MEF", "livello": "A", "area": "giurisprudenza",
     "domini": ["def.finanze.it", "giustiziatributaria.gov.it", "finanze.gov.it"], "url": "https://www.def.finanze.it/",
     "copertura": "Sentenze delle Corti di giustizia tributaria di primo e secondo grado (pubblicazione progressiva, anonimizzata), prassi.",
     "accesso": "Gratuito."},
    {"id": "garante_privacy", "nome": "Garante per la protezione dei dati personali", "livello": "A", "area": "autorita",
     "domini": ["garanteprivacy.it", "gpdp.it"], "url": "https://www.garanteprivacy.it/",
     "copertura": "Provvedimenti, linee guida, sanzioni.", "accesso": "Gratuito."},
    {"id": "agcm", "nome": "Autorità garante della concorrenza e del mercato", "livello": "A", "area": "autorita",
     "domini": ["agcm.it"], "url": "https://www.agcm.it/",
     "copertura": "Provvedimenti antitrust e pratiche commerciali scorrette.", "accesso": "Gratuito."},
    {"id": "anac", "nome": "ANAC", "livello": "A", "area": "autorita",
     "domini": ["anticorruzione.it"], "url": "https://www.anticorruzione.it/",
     "copertura": "Delibere, pareri di precontenzioso sugli appalti, linee guida.", "accesso": "Gratuito."},
    {"id": "agenzia_entrate", "nome": "Agenzia delle Entrate", "livello": "A", "area": "prassi",
     "domini": ["agenziaentrate.gov.it"], "url": "https://www.agenziaentrate.gov.it/",
     "copertura": "Circolari, risoluzioni, risposte a interpello.", "accesso": "Gratuito."},
    {"id": "ministero_giustizia", "nome": "Ministero della Giustizia", "livello": "A", "area": "istituzionale",
     "domini": ["giustizia.it"], "url": "https://www.giustizia.it/",
     "copertura": "Circolari, decreti ministeriali, servizi PST.", "accesso": "Gratuito."},
    {"id": "senato_camera", "nome": "Senato e Camera (lavori preparatori, dossier)", "livello": "A", "area": "normativa",
     "domini": ["senato.it", "camera.it"], "url": "https://www.senato.it/",
     "copertura": "Lavori preparatori, dossier dei servizi studi, testi dei disegni di legge.", "accesso": "Gratuito."},
    {"id": "eurlex", "nome": "EUR-Lex", "livello": "A", "area": "ue",
     "domini": ["eur-lex.europa.eu", "op.europa.eu", "publications.europa.eu"], "url": "https://eur-lex.europa.eu/",
     "copertura": "Trattati, regolamenti, direttive, decisioni e giurisprudenza UE in tutte le lingue.",
     "accesso": "Gratuito; endpoint SPARQL e servizi web pubblici."},
    {"id": "curia", "nome": "CURIA - Corte di giustizia UE", "livello": "A", "area": "ue",
     "domini": ["curia.europa.eu", "infocuria.curia.europa.eu"], "url": "https://curia.europa.eu/",
     "copertura": "Sentenze, conclusioni degli avvocati generali, ordinanze di CGUE e Tribunale.", "accesso": "Gratuito."},
    {"id": "hudoc", "nome": "HUDOC - Corte europea dei diritti dell'uomo", "livello": "A", "area": "cedu",
     "domini": ["hudoc.echr.coe.int", "echr.coe.int"], "url": "https://hudoc.echr.coe.int/",
     "copertura": "Sentenze e decisioni CEDU (anche traduzioni italiane del Ministero della Giustizia).", "accesso": "Gratuito."},
    {"id": "ecli_ue", "nome": "Motore di ricerca ECLI (Portale e-Justice)", "livello": "A", "area": "ue",
     "domini": ["e-justice.europa.eu"], "url": "https://e-justice.europa.eu/",
     "copertura": "Ricerca per identificativo ECLI tra i paesi aderenti.", "accesso": "Gratuito."},
    {"id": "regioni", "nome": "Bollettini ufficiali regionali e siti dei Consigli regionali", "livello": "A", "area": "normativa",
     "domini": ["regione.", "consiglio."], "url": "",
     "copertura": "Leggi regionali (verificare il BUR della singola regione).", "accesso": "Gratuito."},
    {"id": "tribunali", "nome": "Siti istituzionali di Tribunali e Corti d'appello", "livello": "B", "area": "giurisprudenza",
     "domini": ["tribunale.", "corteappello.", "giustizia.it"], "url": "",
     "copertura": "Pubblicazione occasionale e selettiva di provvedimenti di merito, protocolli, linee guida.",
     "accesso": "Gratuito, copertura molto parziale."},
    {"id": "banca_dati_merito", "nome": "Banca dati della giurisprudenza di merito (Ministero della Giustizia)", "livello": "A", "area": "giurisprudenza",
     "domini": ["giustizia.it"], "url": "https://www.giustizia.it/",
     "copertura": "Banca dati pubblica dei provvedimenti civili di merito in fase di avvio (copertura da verificare caso per caso).",
     "accesso": "Da verificare: l'accesso pubblico è stato annunciato in modo progressivo."},
    {"id": "editoria", "nome": "Banche dati e riviste giuridiche (DeJure, One Legale, Leggi d'Italia, Il Foro italiano, Altalex, Diritto.it...)", "livello": "C", "area": "dottrina",
     "domini": ["dejure.it", "onelegale.wolterskluwer.it", "leggiditalia.it", "altalex.com", "diritto.it",
                "ilcaso.it", "giurisprudenzapenale.com", "dirittoegiustizia.it", "ilsole24ore.com",
                "questionegiustizia.it", "sistemapenale.it", "brocardi.it", "ilfamiliarista.it", "ilprocessocivile.it"],
     "url": "",
     "copertura": "Massime, note a sentenza, dottrina, sentenze di merito. Molte sono a pagamento: usarle solo con abbonamento dell'utente e nel rispetto delle condizioni d'uso.",
     "accesso": "Misto, spesso a pagamento."},
]

LIVELLI = {
    "A": "Fonte ufficiale: citabile, verificare comunque estremi e versione vigente.",
    "B": "Fonte istituzionale ma non ufficiale o incompleta: riscontrare sulla fonte A se esiste.",
    "C": "Editoria giuridica affidabile: utile per massime e dottrina, ma la citazione va riscontrata sul testo ufficiale.",
    "D": "Fonte non verificabile: NON citare senza riscontro su fonte A.",
}


def _dominio(url):
    try:
        host = urllib.parse.urlparse(url if "://" in url else "https://" + url).hostname or ""
    except ValueError:
        return ""
    return host.lower().lstrip(".")


def classifica_dominio(host):
    """Ritorna (fonte, livello) per un hostname."""
    host = host.lower()
    # prima i domini per prefisso (tribunale., regione., ...), poi quelli esatti
    ordinati = sorted(FONTI, key=lambda f: 0 if any(d.endswith(".") for d in f["domini"]) else 1)
    for fonte in ordinati:
        for d in fonte["domini"]:
            if d.endswith("."):
                # prefisso, es. "tribunale." -> tribunale.milano.giustizia.it
                if host.startswith(d) or ("." + d) in host:
                    if host.endswith(".it"):
                        return fonte, fonte["livello"]
            elif host == d or host.endswith("." + d):
                return fonte, fonte["livello"]
    if host.endswith(".gov.it") or host.endswith(".europa.eu"):
        return None, "B"
    return None, "D"


# domini su cui leggi_fonte_ufficiale può scaricare testo (solo livello A/B istituzionali)
def dominio_consentito(host):
    fonte, livello = classifica_dominio(host)
    return livello in ("A", "B") and (fonte is None or fonte["id"] != "editoria")


# ---------------------------------------------------------------------------
# Normattiva: URN dei principali codici
# ---------------------------------------------------------------------------
CODICI = {
    "c.c.": ("Codice civile", "urn:nir:stato:regio.decreto:1942-03-16;262:2"),
    "c.p.": ("Codice penale", "urn:nir:stato:regio.decreto:1930-10-19;1398:1"),
    "c.p.c.": ("Codice di procedura civile", "urn:nir:stato:regio.decreto:1940-10-28;1443:1"),
    "c.p.p.": ("Codice di procedura penale", "urn:nir:stato:decreto.del.presidente.della.repubblica:1988-09-22;447"),
    "cost.": ("Costituzione", "urn:nir:stato:costituzione:1947-12-27"),
    "c.p.a.": ("Codice del processo amministrativo (all. 1 d.lgs. 104/2010)", "urn:nir:stato:decreto.legislativo:2010-07-02;104"),
    "cod. cons.": ("Codice del consumo", "urn:nir:stato:decreto.legislativo:2005-09-06;206"),
    "c.d.s.": ("Codice della strada", "urn:nir:stato:decreto.legislativo:1992-04-30;285"),
    "cod. privacy": ("Codice privacy", "urn:nir:stato:decreto.legislativo:2003-06-30;196"),
    "c.c.i.i.": ("Codice della crisi d'impresa e dell'insolvenza", "urn:nir:stato:decreto.legislativo:2019-01-12;14"),
    "cod. app.": ("Codice dei contratti pubblici 2023", "urn:nir:stato:decreto.legislativo:2023-03-31;36"),
    "t.u.i.r.": ("Testo unico imposte sui redditi", "urn:nir:stato:decreto.del.presidente.della.repubblica:1986-12-22;917"),
    "t.u.b.": ("Testo unico bancario", "urn:nir:stato:decreto.legislativo:1993-09-01;385"),
    "t.u.f.": ("Testo unico della finanza", "urn:nir:stato:decreto.legislativo:1998-02-24;58"),
    "t.u. edilizia": ("Testo unico edilizia", "urn:nir:stato:decreto.del.presidente.della.repubblica:2001-06-06;380"),
    "stat. lav.": ("Statuto dei lavoratori", "urn:nir:stato:legge:1970-05-20;300"),
}
ALIAS_CODICI = {
    "cc": "c.c.", "codice civile": "c.c.", "cod. civ.": "c.c.",
    "cp": "c.p.", "codice penale": "c.p.", "cod. pen.": "c.p.",
    "cpc": "c.p.c.", "codice di procedura civile": "c.p.c.", "cod. proc. civ.": "c.p.c.",
    "cpp": "c.p.p.", "codice di procedura penale": "c.p.p.", "cod. proc. pen.": "c.p.p.",
    "cost": "cost.", "costituzione": "cost.", "cost.": "cost.",
    "cpa": "c.p.a.", "codice del processo amministrativo": "c.p.a.",
    "codice del consumo": "cod. cons.", "cod. consumo": "cod. cons.",
    "cds": "c.d.s.", "codice della strada": "c.d.s.", "c.d.s.": "c.d.s.",
    "codice privacy": "cod. privacy",
    "ccii": "c.c.i.i.", "codice della crisi": "c.c.i.i.",
    "codice appalti": "cod. app.", "codice dei contratti pubblici": "cod. app.",
    "tuir": "t.u.i.r.", "tub": "t.u.b.", "tuf": "t.u.f.",
    "statuto dei lavoratori": "stat. lav.",
}

TIPI_ATTO = {
    "legge": "legge", "l.": "legge", "l": "legge",
    "d.lgs.": "decreto.legislativo", "d.lgs": "decreto.legislativo", "dlgs": "decreto.legislativo",
    "decreto legislativo": "decreto.legislativo",
    "d.l.": "decreto.legge", "dl": "decreto.legge", "decreto-legge": "decreto.legge", "decreto legge": "decreto.legge",
    "d.p.r.": "decreto.del.presidente.della.repubblica", "dpr": "decreto.del.presidente.della.repubblica",
    "r.d.": "regio.decreto", "rd": "regio.decreto",
}

MESI = {"gennaio": 1, "febbraio": 2, "marzo": 3, "aprile": 4, "maggio": 5, "giugno": 6, "luglio": 7,
        "agosto": 8, "settembre": 9, "ottobre": 10, "novembre": 11, "dicembre": 12}


def _normattiva(urn):
    return "https://www.normattiva.it/uri-res/N2Ls?" + urn


def _norm_codice(sigla):
    s = sigla.strip().lower()
    if s in CODICI:
        return s
    return ALIAS_CODICI.get(s) or ALIAS_CODICI.get(s.replace(".", "")) or (
        s if s in CODICI else None)


def link_norma(tipo=None, numero=None, data=None, anno=None, articolo=None, codice=None):
    out = {"avvertenze": []}
    art = ""
    if articolo:
        a = str(articolo).strip().lower().replace(" ", "")
        m = re.match(r"(\d+)[-]?(bis|ter|quater|quinquies|sexies|septies|octies|novies|decies)?", a)
        if m:
            art = "~art" + m.group(1) + (m.group(2) or "")
    if codice:
        key = _norm_codice(codice)
        if not key:
            return {"errore": "Codice non riconosciuto: %s. Codici gestiti: %s" % (codice, ", ".join(CODICI))}
        nome, urn = CODICI[key]
        out.update({"atto": nome, "articolo": articolo, "url": _normattiva(urn + art), "fonte": "Normattiva (livello A)"})
        if key == "c.p.a.":
            out["avvertenze"].append("Il c.p.a. è l'allegato 1 del d.lgs. 104/2010: se il link all'articolo non apre il punto giusto (collaudo 29/11/2026: non lo apre), navigare all'allegato 1 dalla pagina dell'atto.")
        return out
    if not tipo or not numero:
        return {"errore": "Indicare 'codice' oppure 'tipo' e 'numero' (con 'data' o 'anno')."}
    t = TIPI_ATTO.get(str(tipo).strip().lower())
    if not t:
        return {"errore": "Tipo di atto non riconosciuto: %s. Usare legge, d.lgs., d.l., d.P.R., r.d." % tipo}
    if data:
        when = str(data)
    elif anno:
        when = str(anno)
        out["avvertenze"].append("Senza la data completa il link URN potrebbe non risolversi: indicare la data (AAAA-MM-GG) quando nota.")
    else:
        return {"errore": "Indicare la data (AAAA-MM-GG) o almeno l'anno dell'atto."}
    urn = "urn:nir:stato:%s:%s;%s" % (t, when, str(numero).strip())
    out.update({"atto": "%s n. %s del %s" % (tipo, numero, when), "articolo": articolo,
                "url": _normattiva(urn + art), "urn": urn, "fonte": "Normattiva (livello A)"})
    out["avvertenze"].append("Controllare sempre la versione vigente alla data dei fatti (funzione multivigenza di Normattiva).")
    return out


# ---------------------------------------------------------------------------
# Analisi citazioni
# ---------------------------------------------------------------------------
RE_ECLI = re.compile(r"\bECLI:([A-Z]{2}):([A-Z0-9]{1,7}):(\d{4}):([A-Z0-9.]{1,25})\b", re.I)
RE_CASS = re.compile(
    r"\bCass(?:azione)?\.?\s*,?\s*"
    r"(?P<mat>civ(?:ile)?\.?|pen(?:ale)?\.?|lav\.?|trib\.?)?\s*,?\s*"
    r"(?P<sez>(?:sez(?:ione|\.)?\s*(?:un(?:ite)?\.?|[IVX]+|\d+|lav(?:oro)?\.?|trib\.?|[IVX]+-\d)\s*|S\.?\s?U\.?\s*|SS\.?\s?UU\.?\s*))?,?\s*"
    r"(?:(?:sent(?:enza)?|ord(?:inanza)?)\.?\s*)?,?\s*"
    r"(?:(?:del\s+|dep\.\s*)?(?P<data>\d{1,2}[./-]\d{1,2}[./-]\d{2,4}|\d{1,2}\s+\w+\s+\d{4}))?\s*,?\s*"
    r"n\.?\s*(?P<num>\d{1,6})\s*/\s*(?P<anno>\d{2,4})", re.I)
RE_COST = re.compile(
    r"\bC(?:orte)?\.?\s*cost(?:ituzionale)?\.?\s*,?\s*(?P<tipo>sent(?:enza)?|ord(?:inanza)?)?\.?\s*"
    r"(?:n\.?\s*)?(?P<num>\d{1,4})\s*(?:/|del(?:l')?\s*)(?P<anno>\d{4})", re.I)
RE_CDS = re.compile(
    r"\b(?P<org>Cons(?:iglio)?\.?\s*(?:di\s*)?St(?:ato)?\.?|T\.?A\.?R\.?\s*[A-Za-zÀ-ú' ,]{0,30}?|C\.?G\.?A\.?R\.?S\.?)\s*,?\s*"
    r"(?:(?:sez(?:ione|\.)?\s*(?P<sez>[IVX]+|\d+|ad\.?\s*plen\.?|[A-Za-z-]+)|Ad\.?\s*plen(?:aria)?\.?)\s*,?\s*)?"
    r"(?:sent(?:enza)?\.?\s*|ord(?:inanza)?\.?\s*)?(?:\d{1,2}[./-]\d{1,2}[./-]\d{2,4}\s*,?\s*)?"
    r"n\.?\s*(?P<num>\d{1,6})\s*/\s*(?P<anno>\d{4})", re.I)
RE_CGUE = re.compile(r"\b(?P<tipo>C|T|F)\s*[-‑–]\s*(?P<num>\d{1,4})\s*/\s*(?P<anno>\d{2})\b(?:\s*(?P<p>P))?")
RE_ATTO = re.compile(
    r"\b(?P<tipo>legge|l\.|d\.\s?lgs\.?|decreto legislativo|d\.\s?l\.|decreto[- ]legge|d\.\s?p\.\s?r\.|r\.\s?d\.)\s*"
    r"(?:(?P<g>\d{1,2})\s+(?P<m>gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre)\s+(?P<a>\d{4})\s*,?\s*)?"
    r"n\.?\s*(?P<num>\d{1,5})(?:\s*/\s*(?P<anno>\d{4}))?", re.I)
RE_ART = re.compile(
    r"\bart(?:t)?\.?\s*(?P<art>\d{1,4}(?:[-\s]?(?:bis|ter|quater|quinquies|sexies|septies|octies|novies|decies))?)"
    r"(?:\s*,?\s*(?:comma|co\.|c\.)\s*\d+)?\s*,?\s*"
    r"(?P<cod>c\.\s?p\.\s?c\.|c\.\s?p\.\s?p\.|c\.\s?p\.\s?a\.|c\.\s?c\.\s?i\.\s?i\.|c\.\s?c\.|c\.\s?p\.|cost\.|c\.\s?d\.\s?s\.|cod\.\s?civ\.|cod\.\s?pen\.|codice civile|codice penale|Costituzione|tuir|t\.u\.i\.r\.)", re.I)


def _anno4(a):
    a = str(a)
    if len(a) == 2:
        n = int(a)
        return str(2000 + n if n <= int(time.strftime("%y")) + 1 else 1900 + n)
    return a


def _q(s):
    return urllib.parse.quote_plus(s)


def _cgue_celex(tipo, num, anno):
    # Formato CELEX sentenze: 6 + anno di iscrizione + CJ/TJ + numero a 4 cifre (es. 62018CJ0311)
    sez = {"C": "CJ", "T": "TJ", "F": "FJ"}[tipo.upper()]
    return "6%s%s%04d" % (_anno4(anno), sez, int(num))


def analizza_citazione(testo):
    risultati = []
    visti = set()

    def add(item):
        key = item.get("chiave")
        if key in visti:
            return
        visti.add(key)
        risultati.append(item)

    for m in RE_ECLI.finditer(testo):
        paese, corte, anno, num = (g.upper() for g in m.groups())
        ecli = "ECLI:%s:%s:%s:%s" % (paese, corte, anno, num)
        links = [{"descrizione": "Motore di ricerca ECLI (e-Justice)",
                  "url": "https://e-justice.europa.eu/ecli/" + ecli}]
        if paese == "EU":
            links.insert(0, {"descrizione": "EUR-Lex per ECLI", "url": "https://eur-lex.europa.eu/legal-content/IT/TXT/?uri=ecli:" + ecli})
        if corte == "COST":
            links.insert(0, {"descrizione": "Corte costituzionale, scheda pronuncia",
                             "url": "https://www.cortecostituzionale.it/scheda-pronuncia/%s/%s" % (anno, num.lstrip("0"))})
        if corte == "CASS":
            links.insert(0, {"descrizione": "SentenzeWeb Cassazione (cercare numero e anno)", "url": "https://www.italgiure.giustizia.it/sncass/"})
        add({"chiave": ecli, "tipo": "ECLI", "testo": m.group(0), "ecli": ecli,
             "organo": corte, "anno": anno, "link_verifica": links})

    for m in RE_CASS.finditer(testo):
        anno = _anno4(m.group("anno"))
        num = m.group("num")
        mat = (m.group("mat") or "").lower()
        sez = (m.group("sez") or "").strip()
        sezione_unite = bool(re.search(r"un|s\.?\s?u|ss", sez, re.I))
        materia = "penale" if mat.startswith("pen") else ("civile" if mat else "non indicata")
        avv = []
        if materia == "non indicata":
            avv.append("Materia (civile/penale) non indicata: lo stesso numero può esistere in entrambe le sezioni.")
        avv.append("Distinguere numero di sentenza e numero di massima (Rv.) e la data di deposito da quella di udienza.")
        add({"chiave": "CASS-%s-%s-%s" % (materia, num, anno), "tipo": "Cassazione", "testo": m.group(0).strip(),
             "materia": materia, "sezione": sez or None, "sezioni_unite": sezione_unite,
             "numero": num, "anno": anno, "data": m.group("data"),
             "ecli_probabile": "ECLI:IT:CASS:%s:%s%s" % (anno, num, "PEN" if materia == "penale" else "CIV") if materia != "non indicata" else None,
             "link_verifica": [
                 {"descrizione": "SentenzeWeb (gratuito, ultimi anni): ricerca per numero e anno", "url": "https://www.italgiure.giustizia.it/sncass/"},
                 {"descrizione": "Ricerca web sul sito ufficiale", "query": 'site:italgiure.giustizia.it "%s" %s' % (num, anno)},
             ],
             "avvertenze": avv})

    for m in RE_COST.finditer(testo):
        anno, num = m.group("anno"), m.group("num")
        add({"chiave": "COST-%s-%s" % (num, anno), "tipo": "Corte costituzionale", "testo": m.group(0).strip(),
             "provvedimento": (m.group("tipo") or "sentenza/ordinanza").lower(), "numero": num, "anno": anno,
             "ecli_probabile": "ECLI:IT:COST:%s:%s" % (anno, num),
             "link_verifica": [
                 {"descrizione": "Scheda della pronuncia (sito ufficiale)",
                  "url": "https://www.cortecostituzionale.it/scheda-pronuncia/%s/%s" % (anno, num)},
             ]})

    for m in RE_CDS.finditer(testo):
        org = re.sub(r"\s+", " ", m.group("org")).strip()
        anno, num = m.group("anno"), m.group("num")
        add({"chiave": "GA-%s-%s-%s" % (org.lower(), num, anno), "tipo": "Giustizia amministrativa", "testo": m.group(0).strip(),
             "organo": org, "sezione": m.group("sez"), "numero": num, "anno": anno,
             "link_verifica": [
                 {"descrizione": "Portale giustizia amministrativa, ricerca provvedimenti", "url": "https://www.giustizia-amministrativa.it/"},
                 {"descrizione": "Ricerca web sul sito ufficiale", "query": 'site:giustizia-amministrativa.it "%s/%s"' % (num, anno)},
             ],
             "avvertenze": ["Per i TAR verificare la sede (es. TAR Lazio, Roma) e la sezione."]})

    for m in RE_CGUE.finditer(testo):
        tipo, num, anno = m.group("tipo").upper(), m.group("num"), m.group("anno")
        causa = "%s-%s/%s%s" % (tipo, num, anno, " P" if m.group("p") else "")
        celex = _cgue_celex(tipo, num, anno)
        add({"chiave": "CGUE-" + causa, "tipo": "Corte di giustizia UE / Tribunale UE", "testo": m.group(0).strip(),
             "causa": causa, "celex_probabile_sentenza": celex,
             "link_verifica": [
                 {"descrizione": "CURIA, scheda della causa", "url": "https://curia.europa.eu/juris/liste.jsf?num=%s&language=it" % urllib.parse.quote(causa.replace(" P", ""))},
                 {"descrizione": "EUR-Lex, sentenza (CELEX probabile)", "url": "https://eur-lex.europa.eu/legal-content/IT/TXT/?uri=CELEX:" + celex},
             ],
             "avvertenze": ["Il CELEX è ricavato dal numero di causa: vale per la sentenza; ordinanze e conclusioni hanno codici diversi (CO, CC)."]})

    for m in RE_ATTO.finditer(testo):
        tipo = re.sub(r"\s", "", m.group("tipo").lower())
        tipo_n = {"legge": "legge", "l.": "legge", "d.lgs.": "d.lgs.", "d.lgs": "d.lgs.", "decretolegislativo": "d.lgs.",
                  "d.l.": "d.l.", "decreto-legge": "d.l.", "decretolegge": "d.l.", "d.p.r.": "d.p.r.", "r.d.": "r.d."}.get(tipo, tipo)
        num = m.group("num")
        data = None
        if m.group("a"):
            data = "%s-%02d-%02d" % (m.group("a"), MESI[m.group("m").lower()], int(m.group("g")))
        anno = m.group("a") or m.group("anno")
        if not anno:
            continue
        ln = link_norma(tipo=tipo_n, numero=num, data=data, anno=None if data else anno)
        add({"chiave": "ATTO-%s-%s-%s" % (tipo_n, num, anno), "tipo": "Atto normativo", "testo": m.group(0).strip(),
             "atto": tipo_n, "numero": num, "data": data, "anno": anno,
             "link_verifica": [{"descrizione": "Normattiva", "url": ln.get("url")},
                               {"descrizione": "Ricerca web sul sito ufficiale", "query": 'site:normattiva.it "%s" %s n. %s' % (tipo_n, anno, num)}],
             "avvertenze": ln.get("avvertenze", [])})

    for m in RE_ART.finditer(testo):
        cod_raw = re.sub(r"\s", "", m.group("cod").lower())
        key = _norm_codice(cod_raw) or {"cod.civ.": "c.c.", "cod.pen.": "c.p.", "codicecivile": "c.c.",
                                         "codicepenale": "c.p.", "costituzione": "cost."}.get(cod_raw)
        if not key:
            continue
        art = re.sub(r"[\s-]", "", m.group("art"))
        ln = link_norma(codice=key, articolo=art)
        add({"chiave": "ART-%s-%s" % (key, art), "tipo": "Articolo di codice", "testo": m.group(0).strip(),
             "codice": CODICI[key][0], "articolo": art,
             "link_verifica": [{"descrizione": "Normattiva", "url": ln.get("url")}],
             "avvertenze": ln.get("avvertenze", [])})

    return {
        "citazioni_trovate": len(risultati),
        "citazioni": risultati,
        "stato_verifica": "DA VERIFICARE",
        "nota": ("L'analisi è solo formale: riconosce gli estremi e prepara i link ufficiali. "
                 "Una citazione è VERIFICATA solo dopo aver aperto il testo sulla fonte ufficiale "
                 "e confrontato organo, sezione, numero, data e contenuto."),
    }


# ---------------------------------------------------------------------------
# Query di ricerca limitate a siti ufficiali
# ---------------------------------------------------------------------------
GRUPPI_SITI = {
    "cassazione": ["italgiure.giustizia.it", "cortedicassazione.it"],
    "costituzionale": ["cortecostituzionale.it"],
    "amministrativa": ["giustizia-amministrativa.it"],
    "conti": ["corteconti.it"],
    "tributaria": ["def.finanze.it", "giustiziatributaria.gov.it"],
    "normativa": ["normattiva.it", "gazzettaufficiale.it"],
    "ue": ["eur-lex.europa.eu", "curia.europa.eu"],
    "cedu": ["hudoc.echr.coe.int", "giustizia.it"],
    "autorita": ["garanteprivacy.it", "agcm.it", "anticorruzione.it", "agenziaentrate.gov.it"],
    "merito": ["giustizia.it"],
}


def query_ricerca_ufficiale(tema, ambiti=None):
    ambiti = ambiti or ["cassazione", "costituzionale", "amministrativa", "normativa", "ue"]
    query = []
    for a in ambiti:
        siti = GRUPPI_SITI.get(a)
        if not siti:
            continue
        for s in siti:
            query.append({"ambito": a, "sito": s, "query": "site:%s %s" % (s, tema)})
    return {
        "tema": tema,
        "query": query,
        "istruzioni": ("Eseguire le query con lo strumento di ricerca web, poi aprire i risultati con "
                       "leggi_fonte_ufficiale. Per Cassazione e giustizia amministrativa i motori di ricerca "
                       "indicizzano solo una parte dei provvedimenti: se non si trova nulla, indicare all'utente "
                       "di eseguire la ricerca direttamente su SentenzeWeb o sul portale GA con le parole chiave suggerite."),
        "ricerca_manuale": {
            "SentenzeWeb Cassazione": "https://www.italgiure.giustizia.it/sncass/",
            "Corte costituzionale": "https://www.cortecostituzionale.it/",
            "Giustizia amministrativa": "https://www.giustizia-amministrativa.it/",
            "EUR-Lex ricerca": "https://eur-lex.europa.eu/search.html?lang=it&text=" + _q(tema),
            "HUDOC": "https://hudoc.echr.coe.int/",
        },
    }


def valuta_affidabilita(url):
    host = _dominio(url)
    if not host:
        return {"errore": "URL non valido"}
    fonte, livello = classifica_dominio(host)
    return {
        "url": url, "dominio": host, "livello": livello,
        "fonte": fonte["nome"] if fonte else None,
        "significato": LIVELLI[livello],
        "puo_essere_scaricata": dominio_consentito(host),
    }


# ---------------------------------------------------------------------------
# Lettura pagine ufficiali
# ---------------------------------------------------------------------------
class _Testo(HTMLParser):
    SALTA = {"script", "style", "noscript", "nav", "footer", "header", "svg", "form"}
    BLOCCHI = {"p", "div", "br", "li", "tr", "h1", "h2", "h3", "h4", "h5", "h6", "section", "article", "td"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parti, self.salta, self.titolo, self._in_title = [], 0, "", False

    def handle_starttag(self, tag, attrs):
        if tag in self.SALTA:
            self.salta += 1
        if tag == "title":
            self._in_title = True
        if tag in self.BLOCCHI:
            self.parti.append("\n")

    def handle_endtag(self, tag):
        if tag in self.SALTA and self.salta:
            self.salta -= 1
        if tag == "title":
            self._in_title = False

    def handle_data(self, data):
        if self._in_title:
            self.titolo += data
        elif not self.salta:
            self.parti.append(data)

    def testo(self):
        t = "".join(self.parti)
        t = re.sub(r"[ \t\r\f\v]+", " ", t)
        t = re.sub(r"\n\s*\n+", "\n\n", t)
        return t.strip()


_ultimo_accesso = {}


def leggi_fonte_ufficiale(url, max_caratteri=20000):
    host = _dominio(url)
    if not host:
        return {"errore": "URL non valido"}
    if not dominio_consentito(host):
        fonte, livello = classifica_dominio(host)
        return {"errore": ("Dominio %s (livello %s) non incluso tra le fonti ufficiali scaricabili. "
                           "Per fonti editoriali o private usare la navigazione dell'utente, nel rispetto delle condizioni d'uso.") % (host, livello)}
    # cortesia: massimo una richiesta ogni 2 secondi per dominio
    attesa = 2 - (time.time() - _ultimo_accesso.get(host, 0))
    if attesa > 0:
        time.sleep(attesa)
    _ultimo_accesso[host] = time.time()
    req = urllib.request.Request(url, headers={
        "User-Agent": "Mozilla/5.0 (compatible; AvvocatoItaliaPlugin/0.1; consultazione puntuale)",
        "Accept-Language": "it-IT,it;q=0.9"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            ctype = r.headers.get("Content-Type", "")
            dati = r.read(5_000_000)
            finale = r.geturl()
    except Exception as e:  # noqa: BLE001
        return {"errore": "Impossibile scaricare la pagina: %s" % e, "url": url,
                "suggerimento": "Aprire il link manualmente o usare lo strumento di lettura web di Claude."}
    if "pdf" in ctype.lower() or dati[:4] == b"%PDF":
        return {"url": finale, "tipo": "pdf", "dimensione_byte": len(dati),
                "nota": "Il documento è un PDF: aprirlo con lo strumento di lettura web/PDF di Claude per leggerne il testo.",
                **valuta_affidabilita(finale)}
    charset = "utf-8"
    m = re.search(r"charset=([\w-]+)", ctype)
    if m:
        charset = m.group(1)
    testo_html = dati.decode(charset, errors="replace")
    p = _Testo()
    p.feed(testo_html)
    testo = p.testo()
    troncato = len(testo) > max_caratteri
    return {"url": finale, "titolo": html.unescape(p.titolo.strip()),
            **{k: v for k, v in valuta_affidabilita(finale).items() if k != "url"},
            "testo": testo[:max_caratteri], "troncato": troncato,
            "citazioni_nel_testo": analizza_citazione(testo[:max_caratteri])["citazioni_trovate"]}


def elenco_fonti(area=None):
    lista = [f for f in FONTI if not area or f["area"] == area]
    return {"livelli": LIVELLI, "fonti": lista,
            "limiti_noti": [
                "Non esiste una banca dati pubblica completa delle sentenze di merito (Tribunali, Corti d'appello, Giudici di pace): molte non sono pubblicate.",
                "SentenzeWeb copre solo gli ultimi anni della Cassazione; l'archivio storico completo e le massime ufficiali sono su Italgiure Web (a pagamento).",
                "Le banche dati editoriali (DeJure, One Legale, Leggi d'Italia) sono a pagamento e vietano l'estrazione automatica: usarle solo con l'abbonamento dell'utente.",
                "I provvedimenti pubblicati sono anonimizzati: la ricerca per nome delle parti spesso non funziona.",
            ]}


# ---------------------------------------------------------------------------
# Definizione strumenti MCP
# ---------------------------------------------------------------------------
TOOLS = [
    {"name": "elenco_fonti",
     "description": "Catalogo delle fonti giuridiche italiane ed europee con livello di affidabilità (A ufficiale, B istituzionale, C editoriale, D non verificabile), copertura, modalità di accesso e limiti noti.",
     "inputSchema": {"type": "object", "properties": {
         "area": {"type": "string", "enum": ["normativa", "giurisprudenza", "autorita", "prassi", "istituzionale", "ue", "cedu", "dottrina"],
                  "description": "Filtra per area (facoltativo)."}}}},
    {"name": "analizza_citazione",
     "description": "Riconosce in un testo le citazioni giuridiche (Cassazione, Sezioni Unite, Corte costituzionale, Consiglio di Stato, TAR, CGUE, ECLI, leggi, decreti, articoli di codice) e restituisce gli estremi strutturati e i link ufficiali per verificarle. Non conferma che la sentenza esista: prepara la verifica.",
     "inputSchema": {"type": "object", "required": ["testo"], "properties": {
         "testo": {"type": "string", "description": "Testo contenente una o più citazioni (anche un intero atto)."}}}},
    {"name": "link_norma",
     "description": "Costruisce il link ufficiale Normattiva (URN) a un atto normativo o a un articolo di codice. Esempi: codice='c.c.', articolo='2043'; tipo='legge', numero='241', data='1990-08-07'.",
     "inputSchema": {"type": "object", "properties": {
         "codice": {"type": "string", "description": "Sigla del codice: c.c., c.p., c.p.c., c.p.p., cost., c.p.a., cod. cons., c.d.s., cod. privacy, c.c.i.i., cod. app., t.u.i.r., t.u.b., t.u.f., t.u. edilizia, stat. lav."},
         "articolo": {"type": "string", "description": "Numero dell'articolo, anche con bis/ter (es. 2043, 360-bis)."},
         "tipo": {"type": "string", "description": "Tipo di atto: legge, d.lgs., d.l., d.p.r., r.d."},
         "numero": {"type": "string"},
         "data": {"type": "string", "description": "Data dell'atto in formato AAAA-MM-GG."},
         "anno": {"type": "string", "description": "Anno, se la data non è nota."}}}},
    {"name": "query_ricerca_ufficiale",
     "description": "Prepara query di ricerca web limitate ai siti ufficiali (Cassazione, Corte costituzionale, giustizia amministrativa, Corte dei conti, giustizia tributaria, Normattiva/GU, EUR-Lex/CURIA, CEDU, autorità) e i link per la ricerca manuale.",
     "inputSchema": {"type": "object", "required": ["tema"], "properties": {
         "tema": {"type": "string", "description": "Parole chiave del tema giuridico (es. 'responsabilità medica onere della prova')."},
         "ambiti": {"type": "array", "items": {"type": "string", "enum": list(GRUPPI_SITI)},
                    "description": "Ambiti da includere (facoltativo)."}}}},
    {"name": "valuta_affidabilita",
     "description": "Classifica una fonte a partire dal suo URL: livello di affidabilità, ente di riferimento e se è una fonte ufficiale scaricabile.",
     "inputSchema": {"type": "object", "required": ["url"], "properties": {"url": {"type": "string"}}}},
    {"name": "leggi_fonte_ufficiale",
     "description": "Scarica e ripulisce il testo di una pagina, solo da domini ufficiali o istituzionali (Normattiva, GU, Cassazione, Corte costituzionale, GA, EUR-Lex, CURIA, HUDOC, autorità...). Rifiuta siti editoriali e non ufficiali. Massimo una richiesta ogni 2 secondi per sito.",
     "inputSchema": {"type": "object", "required": ["url"], "properties": {
         "url": {"type": "string"},
         "max_caratteri": {"type": "integer", "description": "Lunghezza massima del testo restituito (predefinito 20000)."}}}},
]

HANDLERS = {
    "elenco_fonti": lambda a: elenco_fonti(a.get("area")),
    "analizza_citazione": lambda a: analizza_citazione(a["testo"]),
    "link_norma": lambda a: link_norma(**{k: a.get(k) for k in ("tipo", "numero", "data", "anno", "articolo", "codice")}),
    "query_ricerca_ufficiale": lambda a: query_ricerca_ufficiale(a["tema"], a.get("ambiti")),
    "valuta_affidabilita": lambda a: valuta_affidabilita(a["url"]),
    "leggi_fonte_ufficiale": lambda a: leggi_fonte_ufficiale(a["url"], int(a.get("max_caratteri") or 20000)),
}


def _risposta(id_, result=None, error=None):
    msg = {"jsonrpc": "2.0", "id": id_}
    if error is not None:
        msg["error"] = error
    else:
        msg["result"] = result
    sys.stdout.write(json.dumps(msg, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def gestisci(msg):
    metodo, id_ = msg.get("method"), msg.get("id")
    if id_ is None:  # notifica
        return
    if metodo == "initialize":
        versione = (msg.get("params") or {}).get("protocolVersion") or "2025-06-18"
        _risposta(id_, {"protocolVersion": versione,
                        "capabilities": {"tools": {"listChanged": False}},
                        "serverInfo": {"name": SERVER_NAME, "version": SERVER_VERSION},
                        "instructions": "Fonti giuridiche ufficiali italiane ed europee. Usare analizza_citazione per ogni citazione prima di riportarla e leggi_fonte_ufficiale per verificarne il testo."})
    elif metodo == "ping":
        _risposta(id_, {})
    elif metodo == "tools/list":
        _risposta(id_, {"tools": TOOLS})
    elif metodo == "tools/call":
        p = msg.get("params") or {}
        nome, args = p.get("name"), p.get("arguments") or {}
        if nome not in HANDLERS:
            _risposta(id_, error={"code": -32602, "message": "Strumento sconosciuto: %s" % nome})
            return
        try:
            out = HANDLERS[nome](args)
            errore = isinstance(out, dict) and "errore" in out
            _risposta(id_, {"content": [{"type": "text", "text": json.dumps(out, ensure_ascii=False, indent=2)}],
                            "isError": errore})
        except Exception as e:  # noqa: BLE001
            _risposta(id_, {"content": [{"type": "text", "text": "Errore: %s" % e}], "isError": True})
    elif metodo in ("resources/list", "prompts/list"):
        _risposta(id_, {metodo.split("/")[0]: []})
    else:
        _risposta(id_, error={"code": -32601, "message": "Metodo non supportato: %s" % metodo})


def main():
    for riga in sys.stdin:
        riga = riga.strip()
        if not riga:
            continue
        try:
            msg = json.loads(riga)
        except json.JSONDecodeError:
            _risposta(None, error={"code": -32700, "message": "JSON non valido"})
            continue
        gestisci(msg)


if __name__ == "__main__":
    main()
