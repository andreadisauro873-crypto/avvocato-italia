import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Servizio Lex Pro finto, dentro l'app, per provare Sentenze e Verifica senza abbonamento.
///
/// Risponde come il server vero (JSON-RPC su `/mcp`) ma con un piccolo archivio di pronunce
/// reali, scelte come esempio. Non usa la rete.
public final class ServizioDimostrativo: URLProtocol {
    public static let chiave = "DEMO"
    public static let indirizzo = URL(string: "https://dimostrazione.lexpro.invalid")!

    /// Sessione che porta ogni richiesta a questo servizio.
    public static func sessione() -> URLSession {
        let conf = URLSessionConfiguration.ephemeral
        conf.protocolClasses = [ServizioDimostrativo.self]
        return URLSession(configuration: conf)
    }

    /// Atto di esempio per provare la verifica: contiene citazioni corrette, una norma abrogata,
    /// una sentenza inesistente e una fonte da verificare a mano.
    public static let attoDiEsempio = """
    TRIBUNALE ORDINARIO DI MILANO
    Atto di citazione

    Il sig. Mario Rossi, rappresentato e difeso dall'avv. Laura Bianchi, espone quanto segue.

    1. In data 3 marzo 2024 l'attore veniva sottoposto a intervento chirurgico presso la struttura convenuta, che ne risponde ai sensi dell'art. 1218 c.c. Secondo Cass. civ., Sez. Un., 11 gennaio 2008, n. 577, grava sulla struttura la prova che l'inadempimento non vi è stato o non ha causato il danno.

    2. Il danno non patrimoniale va risarcito ai sensi dell'art. 2059 c.c., letto alla luce di Corte cost. 11 luglio 2003, n. 233 e di Cass. civ., Sez. Un., n. 26972/2008. Il danno biologico è tutelato dall'art. 32 Cost., come affermato da Corte cost. n. 184/1986.

    3. A conferma si richiama Corte cost. n. 999/2019, che avrebbe esteso il risarcimento ai familiari, e Cass. civ., Sez. III, n. 12345/2022.

    4. Quanto al rito, si chiede l'applicazione del d.lgs. 17 gennaio 2003, n. 5.

    Tutto ciò premesso, l'attore cita la struttura convenuta a comparire all'udienza indicata.
    """

    public override class func canInit(with request: URLRequest) -> Bool { true }
    public override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    public override func stopLoading() {}

    public override func startLoading() {
        let json = (Self.corpo(di: request).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:]
        let risposta = Self.rispondi(json)
        let dati = (try? JSONSerialization.data(withJSONObject: risposta)) ?? Data()
        let r = HTTPURLResponse(url: request.url ?? Self.indirizzo, statusCode: 200, httpVersion: nil,
                                headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: r, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: dati)
        client?.urlProtocolDidFinishLoading(self)
    }

    private static func corpo(di richiesta: URLRequest) -> Data? {
        if let corpo = richiesta.httpBody { return corpo }
        guard let flusso = richiesta.httpBodyStream else { return nil }
        flusso.open()
        defer { flusso.close() }
        var dati = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while flusso.hasBytesAvailable {
            let n = flusso.read(&buffer, maxLength: buffer.count)
            if n <= 0 { break }
            dati.append(buffer, count: n)
        }
        return dati
    }

    // MARK: Risposte

    static func rispondi(_ richiesta: [String: Any]) -> [String: Any] {
        let metodo = richiesta["method"] as? String ?? ""
        let parametri = richiesta["params"] as? [String: Any] ?? [:]
        guard metodo == "tools/call" else {
            return ["jsonrpc": "2.0", "id": 1, "result": [String: Any]()]
        }
        let argomenti = parametri["arguments"] as? [String: Any] ?? [:]
        let oggetto: [String: Any]
        switch parametri["name"] as? String {
        case "cerca_archivio":
            oggetto = cerca(argomenti["query"] as? String ?? "", fonte: argomenti["fonte"] as? String)
        case "controlla_vigenza":
            oggetto = vigenza(argomenti)
        default:
            oggetto = ["errore": "Funzione non disponibile nella dimostrazione."]
        }
        let testo = String(data: (try? JSONSerialization.data(withJSONObject: oggetto)) ?? Data(), encoding: .utf8) ?? "{}"
        return ["jsonrpc": "2.0", "id": 1,
                "result": ["content": [["type": "text", "text": testo]], "isError": oggetto["errore"] != nil]]
    }

    static func cerca(_ query: String, fonte: String?) -> [String: Any] {
        let parole = parti(query)
        let candidate = archivio.filter { fonte == nil || $0.fonte == fonte }
        let punteggi = candidate.map { p -> (Esempio, Int) in
            let testo = parti(p.estremi + " " + p.data + " " + p.estratto + " " + p.parole)
            return (p, parole.filter { testo.contains($0) }.count)
        }
        var trovate = punteggi.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }.map(\.0)
        var nota = "Dimostrazione: archivio di \(archivio.count) pronunce di esempio."
        // Una ricerca a parole libere senza risultati mostra comunque l'archivio, per far provare l'app.
        // Una ricerca per numero e anno (come fa la verifica degli atti) resta invece vuota.
        let perEstremi = parole.contains { $0.allSatisfy(\.isNumber) }
        if trovate.isEmpty && !perEstremi {
            trovate = candidate
            nota = "Dimostrazione: nessuna corrispondenza per \"\(query)\", ecco tutte le pronunce di esempio."
        }
        return [
            "query": query,
            "n": trovate.count,
            "nota": nota,
            "risultati": trovate.map { p in
                ["fonte": p.fonte, "organo": p.organo, "estremi": p.estremi, "data": p.data, "url": p.url,
                 "estratto": evidenzia(p.estratto, parole: parole)]
            },
        ]
    }

    static func vigenza(_ a: [String: Any]) -> [String: Any] {
        let nota = "Dimostrazione: esito di esempio, non letto da Normattiva."
        if let tipo = a["tipo"] as? String {
            let numero = a["numero"] as? String ?? ""
            let data = a["data"] as? String ?? ""
            let atto = "\(tipo) \(numero)/\(data.prefix(4))"
            if tipo == "d.lgs." && numero == "5" && data.hasPrefix("2003") {
                return ["atto": atto, "segnali": ["abrogato dall'art. 54 della legge 18 giugno 2009, n. 69"],
                        "esito": "abrogato", "nota": nota]
            }
            return ["atto": atto, "segnali": [String](), "esito": "vigente", "nota": nota]
        }
        let codice = a["codice"] as? String ?? ""
        let articolo = a["articolo"] as? String ?? ""
        return ["atto": codice, "articolo": articolo, "segnali": [String](), "esito": "vigente", "nota": nota]
    }

    /// Parole in minuscolo, senza punteggiatura, di almeno tre lettere (i numeri valgono sempre).
    static func parti(_ testo: String) -> Set<String> {
        let separatori = CharacterSet.alphanumerics.inverted
        return Set(testo.lowercased().components(separatedBy: separatori).filter {
            $0.count >= 3 || (!$0.isEmpty && $0.allSatisfy(\.isNumber))
        })
    }

    /// Mette tra parentesi quadre le parole cercate, come fa il server.
    static func evidenzia(_ estratto: String, parole: Set<String>) -> String {
        estratto.split(separator: " ", omittingEmptySubsequences: false).map { parola -> String in
            let pulita = String(parola).lowercased().trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            return parole.contains(pulita) ? "[\(parola)]" : String(parola)
        }.joined(separator: " ")
    }

    // MARK: Archivio di esempio

    struct Esempio {
        let fonte: String
        let organo: String
        let estremi: String
        let data: String
        let url: String
        let estratto: String
        /// Parole chiave in più per la ricerca.
        let parole: String
    }

    private static let cassazione = "https://www.italgiure.giustizia.it/sncass/"

    static let archivio: [Esempio] = [
        Esempio(fonte: "cassazione", organo: "Corte di cassazione, Sezioni Unite civili",
                estremi: "Sentenza n. 26972/2008", data: "11/11/2008", url: cassazione + "#26972-2008",
                estratto: "Il danno non patrimoniale previsto dall'art. 2059 c.c. è categoria unitaria: è risarcibile nei casi previsti dalla legge e quando il fatto lede in modo grave un diritto inviolabile della persona tutelato dalla Costituzione. Il danno esistenziale non è una categoria autonoma.",
                parole: "danno esistenziale morale biologico sezioni unite san martino"),
        Esempio(fonte: "cassazione", organo: "Corte di cassazione, Sezioni Unite civili",
                estremi: "Sentenza n. 577/2008", data: "11/01/2008", url: cassazione + "#577-2008",
                estratto: "Nella responsabilità della struttura sanitaria il paziente prova il contratto o il contatto e l'insorgenza o l'aggravamento della malattia, e allega un inadempimento qualificato del medico; spetta al debitore provare che l'inadempimento non c'è stato o non ha causato il danno.",
                parole: "responsabilità medica sanitaria ospedale onere della prova nesso causale 1218"),
        Esempio(fonte: "cassazione", organo: "Corte di cassazione, Sezioni Unite civili",
                estremi: "Sentenza n. 13533/2001", data: "30/10/2001", url: cassazione + "#13533-2001",
                estratto: "Il creditore che agisce per la risoluzione, il risarcimento o l'adempimento deve provare la fonte del suo diritto e può limitarsi ad allegare l'inadempimento della controparte; il debitore deve provare il fatto estintivo, cioè l'avvenuto adempimento.",
                parole: "onere della prova inadempimento contratto risoluzione 1218 1453"),
        Esempio(fonte: "cassazione", organo: "Corte di cassazione, Sezioni Unite civili",
                estremi: "Sentenza n. 500/1999", data: "22/07/1999", url: cassazione + "#500-1999",
                estratto: "Anche la lesione di un interesse legittimo può dar luogo al risarcimento del danno ingiusto ai sensi dell'art. 2043 c.c., quando risulta leso l'interesse al bene della vita al quale l'interesse legittimo si collega.",
                parole: "interesse legittimo pubblica amministrazione danno ingiusto 2043 responsabilità"),
        Esempio(fonte: "cassazione", organo: "Corte di cassazione, Sezioni Unite civili",
                estremi: "Sentenza n. 15350/2015", data: "22/07/2015", url: cassazione + "#15350-2015",
                estratto: "Il danno da perdita della vita, quando la morte segue immediatamente o a brevissima distanza dalle lesioni, non è risarcibile iure hereditatis: manca un soggetto nel cui patrimonio il diritto possa entrare.",
                parole: "danno tanatologico morte eredi iure hereditatis non patrimoniale"),
        Esempio(fonte: "cassazione", organo: "Corte di cassazione, Sezioni Unite civili",
                estremi: "Sentenza n. 16601/2017", data: "05/07/2017", url: cassazione + "#16601-2017",
                estratto: "I danni punitivi non sono di per sé contrari all'ordine pubblico: una sentenza straniera che li riconosce può essere delibata se nell'ordinamento d'origine sono previsti da una norma con limiti prevedibili.",
                parole: "danni punitivi delibazione sentenza straniera ordine pubblico risarcimento"),
        Esempio(fonte: "corte_costituzionale", organo: "Corte costituzionale",
                estremi: "Sentenza 233/2003 (ECLI:IT:COST:2003:233)", data: "11/07/2003",
                url: "https://www.cortecostituzionale.it/scheda-pronuncia/2003/233",
                estratto: "L'art. 2059 c.c. va letto in modo costituzionalmente orientato: il danno non patrimoniale comprende ogni danno da lesione di valori della persona tutelati dalla Costituzione, compresi il danno morale e il danno biologico.",
                parole: "danno non patrimoniale morale biologico 2059 costituzione"),
        Esempio(fonte: "corte_costituzionale", organo: "Corte costituzionale",
                estremi: "Sentenza 184/1986 (ECLI:IT:COST:1986:184)", data: "14/07/1986",
                url: "https://www.cortecostituzionale.it/scheda-pronuncia/1986/184",
                estratto: "Il danno biologico, cioè la lesione dell'integrità psicofisica tutelata dall'art. 32 della Costituzione, è risarcibile ai sensi dell'art. 2043 c.c., indipendentemente dalle conseguenze sul reddito.",
                parole: "danno biologico salute integrità 2043 32"),
    ]
}

extension ClienteLexPro {
    /// Cliente collegato al servizio dimostrativo interno all'app.
    public static func dimostrativo() -> ClienteLexPro {
        ClienteLexPro(indirizzo: ServizioDimostrativo.indirizzo, chiave: ServizioDimostrativo.chiave,
                      sessione: ServizioDimostrativo.sessione())
    }
}
