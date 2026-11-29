"""Test di base: python3 tests/test_server.py"""
import json, os, subprocess, sys
QUI = os.path.dirname(os.path.abspath(__file__))
SERVER = os.path.join(QUI, "..", "servers", "fonti_giuridiche.py")
sys.path.insert(0, os.path.join(QUI, "..", "servers"))
import fonti_giuridiche as f  # noqa: E402

def test_citazioni():
    t = ("Cass. civ., sez. III, n. 12345/2020; Cass. SS.UU. n. 500/1999; Corte cost. sent. n. 242/2019; "
         "Cons. Stato, sez. IV, n. 1234/2021; TAR Lazio, Roma, sez. II, n. 456/2022; C-311/18; "
         "art. 2043 c.c.; legge 7 agosto 1990, n. 241; ECLI:IT:COST:2019:242")
    tipi = [c["tipo"] for c in f.analizza_citazione(t)["citazioni"]]
    for atteso in ["Cassazione", "Corte costituzionale", "Giustizia amministrativa",
                   "Corte di giustizia UE / Tribunale UE", "Articolo di codice", "Atto normativo", "ECLI"]:
        assert atteso in tipi, (atteso, tipi)
    assert tipi.count("Cassazione") == 2 and tipi.count("Giustizia amministrativa") == 2

def test_link_norma():
    assert f.link_norma(codice="c.c.", articolo="2043")["url"].endswith("1942-03-16;262:2~art2043")
    assert "1990-08-07;241~art21octies" in f.link_norma(tipo="legge", numero="241", data="1990-08-07", articolo="21-octies")["url"]

def test_affidabilita():
    assert f.valuta_affidabilita("https://www.normattiva.it/x")["livello"] == "A"
    assert f.valuta_affidabilita("https://www.altalex.com/x")["livello"] == "C"
    assert f.valuta_affidabilita("https://blog.example.com/x")["livello"] == "D"
    assert "errore" in f.leggi_fonte_ufficiale("https://www.dejure.it/x")

def test_protocollo():
    msgs = [{"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18"}},
            {"jsonrpc": "2.0", "method": "notifications/initialized"},
            {"jsonrpc": "2.0", "id": 2, "method": "tools/list"},
            {"jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": {"name": "elenco_fonti", "arguments": {}}}]
    out = subprocess.run([sys.executable, SERVER], input="\n".join(json.dumps(m) for m in msgs) + "\n",
                         capture_output=True, text=True, timeout=20).stdout.splitlines()
    risposte = [json.loads(l) for l in out]
    assert [r["id"] for r in risposte] == [1, 2, 3]
    assert len(risposte[1]["result"]["tools"]) == 6
    assert risposte[2]["result"]["isError"] is False

if __name__ == "__main__":
    for nome, fn in list(globals().items()):
        if nome.startswith("test_"):
            fn(); print("OK", nome)
