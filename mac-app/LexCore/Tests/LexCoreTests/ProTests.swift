import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import LexCore

final class CitazioniTests: XCTestCase {
    let atto = """
    La struttura risponde ex art. 1218 c.c., come chiarito da Cass. civ., Sez. Un., 11 gennaio 2008, n. 577.
    Il danno va liquidato secondo Cass. civ., Sez. Un., n. 26972/2008, nelle forme del d.lgs. 17 gennaio 2003, n. 5.
    Si richiama Cass. civ., Sez. III, 14 marzo 2019, n. 99871 e Corte cost. 11 luglio 2003, n. 233, nonché Corte cost. n. 141/2019.
    Cons. Stato, sez. IV, n. 1234/2020; legge 18 giugno 2009, n. 69; art. 360-bis c.p.c.; art. 32 Cost.; art. 1218 c.c.
    """

    func testRiconosceTutteLeCitazioni() {
        let c = EstrattoreCitazioni.estrai(da: atto)
        let titoli = c.map(\.titolo)
        XCTAssertTrue(titoli.contains("Art. 1218 c.c."))
        XCTAssertTrue(titoli.contains("Cass. civ. Sez. Un. n. 577/2008"))
        XCTAssertTrue(titoli.contains("Cass. civ. Sez. Un. n. 26972/2008"))
        XCTAssertTrue(titoli.contains("Cass. civ. n. 99871/2019"))
        XCTAssertTrue(titoli.contains("Corte cost. n. 233/2003"))
        XCTAssertTrue(titoli.contains("Corte cost. n. 141/2019"))
        XCTAssertTrue(titoli.contains("Cons. Stato n. 1234/2020"))
        XCTAssertTrue(titoli.contains("Decreto legislativo 17 gennaio 2003, n. 5"))
        XCTAssertTrue(titoli.contains("Legge 18 giugno 2009, n. 69"))
        XCTAssertTrue(titoli.contains("Art. 360-bis c.p.c."))
        XCTAssertTrue(titoli.contains("Art. 32 cost."))
    }

    func testNessunDoppione() {
        let c = EstrattoreCitazioni.estrai(da: atto)
        XCTAssertEqual(c.filter { $0.id == "ART-c.c.-1218" }.count, 1)
        XCTAssertEqual(Set(c.map(\.id)).count, c.count)
    }

    func testOrdineEPosizione() {
        let c = EstrattoreCitazioni.estrai(da: atto)
        XCTAssertEqual(c.first?.titolo, "Art. 1218 c.c.")
        let ns = atto as NSString
        for x in c { XCTAssertEqual(ns.substring(with: x.posizione), x.testo) }
    }

    func testLinkUfficiali() {
        let c = EstrattoreCitazioni.estrai(da: "Corte cost. n. 141/2019 e legge 18 giugno 2009, n. 69")
        XCTAssertEqual(c[0].linkUfficiale?.absoluteString, "https://www.cortecostituzionale.it/scheda-pronuncia/2019/141")
        XCTAssertEqual(c[1].linkUfficiale?.absoluteString, "https://www.normattiva.it/uri-res/N2Ls?urn:nir:stato:legge:2009-06-18;69")
    }

    func testMateriaNonIndicata() {
        let c = EstrattoreCitazioni.estrai(da: "Cass. n. 1234/2021")
        XCTAssertEqual(c.count, 1)
        XCTAssertNil(c[0].materia)
        XCTAssertFalse(c[0].avvertenze.isEmpty)
    }

    func testTestoSenzaCitazioni() {
        XCTAssertTrue(EstrattoreCitazioni.estrai(da: "Ill.mo Tribunale, il sottoscritto avvocato…").isEmpty)
    }
}

/// Finto servizio Lex Pro per le prove.
final class FintoServizio: URLProtocol {
    nonisolated(unsafe) static var gestore: ((URLRequest, [String: Any]) -> (Int, Any))?
    nonisolated(unsafe) static var richieste: [[String: Any]] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var corpo = request.httpBody
        if corpo == nil, let flusso = request.httpBodyStream {
            flusso.open()
            var dati = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while flusso.hasBytesAvailable {
                let n = flusso.read(&buffer, maxLength: buffer.count)
                if n <= 0 { break }
                dati.append(buffer, count: n)
            }
            flusso.close()
            corpo = dati
        }
        let json = (corpo.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:]
        FintoServizio.richieste.append(json)
        let (stato, risposta) = FintoServizio.gestore?(request, json) ?? (500, [:])
        let dati = try! JSONSerialization.data(withJSONObject: risposta)
        let r = HTTPURLResponse(url: request.url!, statusCode: stato, httpVersion: nil,
                                headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: r, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: dati)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    static func risultato(_ oggetto: Any, errore: Bool = false) -> [String: Any] {
        let testo = String(data: try! JSONSerialization.data(withJSONObject: oggetto), encoding: .utf8)!
        return ["jsonrpc": "2.0", "id": 1, "result": ["content": [["type": "text", "text": testo]], "isError": errore]]
    }
}

final class ClienteLexProTests: XCTestCase {
    var cliente: ClienteLexPro!

    override func setUp() {
        let conf = URLSessionConfiguration.ephemeral
        conf.protocolClasses = [FintoServizio.self]
        cliente = ClienteLexPro(indirizzo: URL(string: "https://lex.example")!, chiave: "lexpro_prova",
                                sessione: URLSession(configuration: conf))
        FintoServizio.richieste = []
    }

    func testChiaveNonValida() async {
        FintoServizio.gestore = { _, _ in
            (401, ["jsonrpc": "2.0", "id": NSNull(), "error": ["code": -32001, "message": "Chiave Lex Pro non valida."]])
        }
        do {
            try await cliente.verificaChiave()
            XCTFail("doveva fallire")
        } catch {
            XCTAssertEqual(error as? ClienteLexPro.Errore, .nonAutorizzato("Chiave Lex Pro non valida."))
        }
    }

    func testInviaChiaveEDecodificaArchivio() async throws {
        FintoServizio.gestore = { req, _ in
            XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer lexpro_prova")
            XCTAssertEqual(req.url?.absoluteString, "https://lex.example/mcp")
            return (200, FintoServizio.risultato([
                "query": "233 2003", "n": 1, "nota": "…",
                "risultati": [["fonte": "corte_costituzionale", "organo": "Corte costituzionale",
                               "estremi": "Sentenza 233/2003 (ECLI:IT:COST:2003:233)", "data": "11/07/2003",
                               "url": "https://www.cortecostituzionale.it/scheda-pronuncia/2003/233",
                               "estratto": "danno [non] [patrimoniale]"]],
            ]))
        }
        let r = try await cliente.cercaArchivio("233 2003")
        XCTAssertEqual(r.risultati.first?.data, "11/07/2003")
        let params = FintoServizio.richieste.first?["params"] as? [String: Any]
        XCTAssertEqual(params?["name"] as? String, "cerca_archivio")
    }

    func testVerificaDiUnAtto() async {
        FintoServizio.gestore = { _, json in
            let p = json["params"] as? [String: Any] ?? [:]
            let args = p["arguments"] as? [String: Any] ?? [:]
            switch p["name"] as? String {
            case "cerca_archivio":
                let trovata = (args["query"] as? String) == "233 2003"
                let pronuncia: [String: String] = [
                    "fonte": "corte_costituzionale", "organo": "Corte costituzionale",
                    "estremi": "Sentenza 233/2003 (ECLI:IT:COST:2003:233)", "data": "11/07/2003",
                    "url": "https://www.cortecostituzionale.it/scheda-pronuncia/2003/233"]
                let lista: [Any] = trovata ? [pronuncia] : []
                return (200, FintoServizio.risultato(["query": args["query"] ?? "", "risultati": lista]))
            case "controlla_vigenza":
                let abrogato = (args["numero"] as? String) == "5"
                return (200, FintoServizio.risultato(["url": "https://www.normattiva.it/x",
                                                      "segnali": abrogato ? ["abrogazione"] : [String]()]))
            default:
                return (200, ["jsonrpc": "2.0", "id": 1, "error": ["code": -32602, "message": "sconosciuto"]])
            }
        }
        let citazioni = EstrattoreCitazioni.estrai(da:
            "Corte cost. 11 luglio 2003, n. 233; Corte cost. n. 999/2019; d.lgs. 17 gennaio 2003, n. 5; art. 2059 c.c.; Cass. civ. n. 577/2008")
        let esiti = await VerificatoreAtto(cliente: cliente).verifica(citazioni)
        let stati = Dictionary(uniqueKeysWithValues: esiti.map { ($0.citazione.titolo, $0.stato) })
        XCTAssertEqual(stati["Corte cost. n. 233/2003"], .corretta)
        XCTAssertEqual(stati["Corte cost. n. 999/2019"], .nonTrovata)
        XCTAssertEqual(stati["Decreto legislativo 17 gennaio 2003, n. 5"], .daControllare)
        XCTAssertEqual(stati["Art. 2059 c.c."], .corretta)
        XCTAssertEqual(stati["Cass. civ. n. 577/2008"], .verificaManuale)

        // Al servizio non arriva mai il testo dell'atto.
        for r in FintoServizio.richieste {
            let args = ((r["params"] as? [String: Any])?["arguments"] as? [String: Any]) ?? [:]
            XCTAssertNil(args["testo"])
        }
    }
}
