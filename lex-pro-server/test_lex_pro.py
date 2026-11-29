"""Test di Lex Pro: python3 test_lex_pro.py"""
import hashlib, hmac, json, os, socket, subprocess, sys, tempfile, time, urllib.request, urllib.error

QUI = os.path.dirname(os.path.abspath(__file__))
DB = os.path.join(tempfile.mkdtemp(), "test.db")
ENV = dict(os.environ, LEX_PRO_DB=DB, STRIPE_WEBHOOK_SECRET="whsec_test")
sys.path.insert(0, QUI)
os.environ.update(LEX_PRO_DB=DB, STRIPE_WEBHOOK_SECRET="whsec_test")
import lex_pro_server as s  # noqa: E402


def porta_libera():
    so = socket.socket(); so.bind(("127.0.0.1", 0)); p = so.getsockname()[1]; so.close(); return p


def post(url, dati, headers=None):
    req = urllib.request.Request(url, data=json.dumps(dati).encode() if not isinstance(dati, bytes) else dati,
                                 headers={"Content-Type": "application/json", **(headers or {})})
    try:
        with urllib.request.urlopen(req, timeout=10) as r:
            return r.status, json.loads(r.read() or b"null")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"null")


def main():
    s.init_db()
    chiave_pro = s.nuova_chiave("avv@esempio.it", "pro", stripe_customer="cus_1")
    chiave_studio = s.nuova_chiave("a@studio.it", "studio", studio="Studio Rossi")
    chiave_altro = s.nuova_chiave("b@altro.it", "studio", studio="Studio Bianchi")
    s.aggiungi_all_archivio("corte_costituzionale", "Corte costituzionale", "Sentenza 242/2019 (ECLI:IT:COST:2019:242)",
                            "22/11/2019", "https://www.cortecostituzionale.it/scheda-pronuncia/2019/242",
                            "aiuto al suicidio art. 580 codice penale autodeterminazione del malato")

    porta = porta_libera()
    proc = subprocess.Popen([sys.executable, os.path.join(QUI, "lex_pro_server.py"), "--host", "127.0.0.1", "--port", str(porta)],
                            env=ENV, stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
    base = "http://127.0.0.1:%d" % porta
    try:
        for _ in range(50):
            try:
                urllib.request.urlopen(base + "/health", timeout=1); break
            except Exception:
                time.sleep(0.1)
        H = lambda k: {"Authorization": "Bearer " + k}  # noqa: E731

        st, r = post(base + "/mcp", {"jsonrpc": "2.0", "id": 1, "method": "tools/list"})
        assert st == 401, st; print("OK senza chiave -> 401")

        st, r = post(base + "/mcp", {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18"}}, H(chiave_pro))
        assert st == 200 and r["result"]["serverInfo"]["name"] == "lex-pro"; print("OK initialize")

        st, r = post(base + "/mcp", {"jsonrpc": "2.0", "method": "notifications/initialized"}, H(chiave_pro))
        assert st == 202; print("OK notifica -> 202")

        st, r = post(base + "/mcp", {"jsonrpc": "2.0", "id": 2, "method": "tools/list"}, H(chiave_pro))
        nomi = [t["name"] for t in r["result"]["tools"]]
        assert "cerca_archivio" in nomi and "analizza_citazione" in nomi; print("OK strumenti:", len(nomi))

        st, r = post(base + "/mcp", {"jsonrpc": "2.0", "id": 3, "method": "tools/call",
                                     "params": {"name": "cerca_archivio", "arguments": {"query": "suicidio autodeterminazione"}}}, H(chiave_pro))
        out = json.loads(r["result"]["content"][0]["text"])
        assert out["n"] == 1 and "242/2019" in out["risultati"][0]["estremi"]; print("OK archivio")

        st, r = post(base + "/mcp", {"jsonrpc": "2.0", "id": 4, "method": "tools/call",
                                     "params": {"name": "aggiungi_documento_studio", "arguments": {"titolo": "x", "testo": "y"}}}, H(chiave_pro))
        assert r["result"]["isError"]; print("OK piano Pro senza archivio studio")

        post(base + "/mcp", {"jsonrpc": "2.0", "id": 5, "method": "tools/call", "params": {"name": "aggiungi_documento_studio",
             "arguments": {"titolo": "Trib. Milano 2024 locazione", "testo": "morosità del conduttore sfratto convalida"}}}, H(chiave_studio))
        st, r = post(base + "/mcp", {"jsonrpc": "2.0", "id": 6, "method": "tools/call",
                                     "params": {"name": "cerca_documenti_studio", "arguments": {"query": "sfratto morosità"}}}, H(chiave_studio))
        assert json.loads(r["result"]["content"][0]["text"])["n"] == 1
        st, r = post(base + "/mcp", {"jsonrpc": "2.0", "id": 7, "method": "tools/call",
                                     "params": {"name": "cerca_documenti_studio", "arguments": {"query": "sfratto morosità"}}}, H(chiave_altro))
        assert json.loads(r["result"]["content"][0]["text"])["n"] == 0; print("OK archivi degli studi separati")

        corpo = json.dumps({"type": "customer.subscription.deleted", "data": {"object": {"customer": "cus_1", "status": "canceled"}}}).encode()
        st, r = post(base + "/stripe/webhook", corpo, {"Stripe-Signature": "t=1,v1=falsa"})
        assert st == 400; print("OK firma Stripe falsa rifiutata")
        ts = str(int(time.time()))
        firma = hmac.new(b"whsec_test", (ts + ".").encode() + corpo, hashlib.sha256).hexdigest()
        st, r = post(base + "/stripe/webhook", corpo, {"Stripe-Signature": "t=%s,v1=%s" % (ts, firma)})
        assert st == 200 and r["esito"] == "sospesa"
        st, r = post(base + "/mcp", {"jsonrpc": "2.0", "id": 8, "method": "tools/list"}, H(chiave_pro))
        assert st == 401; print("OK disdetta Stripe sospende la chiave")
        corpo = json.dumps({"type": "checkout.session.completed", "data": {"object": {"id": "cs_123", "customer": "cus_9",
                            "customer_details": {"email": "nuovo@studio.it"}, "metadata": {"piano": "pro"}}}}).encode()
        ts = str(int(time.time()))
        firma = hmac.new(b"whsec_test", (ts + ".").encode() + corpo, hashlib.sha256).hexdigest()
        st, r = post(base + "/stripe/webhook", corpo, {"Stripe-Signature": "t=%s,v1=%s" % (ts, firma)})
        assert r["esito"] == "chiave creata"
        pagina = urllib.request.urlopen(base + "/benvenuto?session_id=cs_123").read().decode()
        nuova = pagina.split("<pre style='font-size:18px'>")[1].split("</pre>")[0]
        st, r = post(base + "/mcp", {"jsonrpc": "2.0", "id": 9, "method": "ping"}, H(nuova))
        assert st == 200; print("OK pagamento Stripe crea e consegna la chiave (una sola volta)")
        assert "lexpro_" not in urllib.request.urlopen(base + "/benvenuto?session_id=cs_123").read().decode()
    finally:
        proc.terminate()
    print("Tutti i test superati")


if __name__ == "__main__":
    main()
