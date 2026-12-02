import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Collegamento al servizio Lex Pro (server in `lex-pro-server/`), con la chiave dell'abbonamento.
///
/// Usa lo stesso protocollo del plugin (JSON-RPC su `/mcp`). Al servizio vanno solo
/// parole di ricerca ed estremi delle citazioni, mai il testo degli atti.
public struct ClienteLexPro: Sendable {
    public var indirizzo: URL
    public var chiave: String
    private let sessione: URLSession

    public init(indirizzo: URL, chiave: String, sessione: URLSession = .shared) {
        self.indirizzo = indirizzo
        self.chiave = chiave
        self.sessione = sessione
    }

    public enum Errore: LocalizedError, Equatable {
        case nonAutorizzato(String)
        case servizio(String)
        case rispostaNonValida

        public var errorDescription: String? {
            switch self {
            case .nonAutorizzato(let m): return m
            case .servizio(let m): return m
            case .rispostaNonValida: return "Risposta del servizio Lex Pro non valida. Riprovate tra poco."
            }
        }
    }

    // MARK: Chiamate

    /// Controlla che la chiave sia valida e l'abbonamento attivo.
    public func verificaChiave() async throws {
        _ = try await rpc(metodo: "ping", parametri: [:])
    }

    public func cercaArchivio(_ query: String, fonte: String? = nil, limite: Int = 10) async throws -> RisultatiArchivio {
        var argomenti: [String: Any] = ["query": query, "limite": limite]
        if let fonte { argomenti["fonte"] = fonte }
        return try await strumento("cerca_archivio", argomenti: argomenti)
    }

    public func controllaVigenza(codice: String, articolo: String?) async throws -> EsitoVigenza {
        var argomenti: [String: Any] = ["codice": codice]
        if let articolo { argomenti["articolo"] = articolo }
        return try await strumento("controlla_vigenza", argomenti: argomenti)
    }

    public func controllaVigenza(atto: Normattiva.TipoAtto, numero: String, data: Giorno, articolo: String? = nil) async throws -> EsitoVigenza {
        var argomenti: [String: Any] = ["tipo": atto.siglaServizio, "numero": numero, "data": data.description]
        if let articolo { argomenti["articolo"] = articolo }
        return try await strumento("controlla_vigenza", argomenti: argomenti)
    }

    // MARK: Protocollo

    func strumento<T: Decodable>(_ nome: String, argomenti: [String: Any]) async throws -> T {
        let risultato = try await rpc(metodo: "tools/call", parametri: ["name": nome, "arguments": argomenti])
        guard let contenuto = risultato["content"] as? [[String: Any]],
              let testo = contenuto.first?["text"] as? String else { throw Errore.rispostaNonValida }
        if risultato["isError"] as? Bool == true {
            if let d = testo.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
               let msg = obj["errore"] as? String {
                throw Errore.servizio(msg)
            }
            throw Errore.servizio(testo.replacingOccurrences(of: "Errore: ", with: ""))
        }
        do {
            return try JSONDecoder().decode(T.self, from: Data(testo.utf8))
        } catch {
            throw Errore.rispostaNonValida
        }
    }

    func rpc(metodo: String, parametri: [String: Any]) async throws -> [String: Any] {
        var richiesta = URLRequest(url: indirizzo.appendingPathComponent("mcp"))
        richiesta.httpMethod = "POST"
        richiesta.timeoutInterval = 60
        richiesta.setValue("application/json", forHTTPHeaderField: "Content-Type")
        richiesta.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        richiesta.setValue("Bearer \(chiave)", forHTTPHeaderField: "Authorization")
        let corpo: [String: Any] = ["jsonrpc": "2.0", "id": 1, "method": metodo, "params": parametri]
        richiesta.httpBody = try JSONSerialization.data(withJSONObject: corpo)

        let (dati, risposta) = try await sessione.data(for: richiesta)
        let stato = (risposta as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: dati)) as? [String: Any]
        let messaggioErrore = (json?["error"] as? [String: Any])?["message"] as? String
        if stato == 401 {
            throw Errore.nonAutorizzato(messaggioErrore ?? "Chiave Lex Pro non valida.")
        }
        guard (200..<300).contains(stato), let json else {
            throw Errore.servizio(messaggioErrore ?? "Il servizio Lex Pro non risponde (codice \(stato)).")
        }
        if let messaggioErrore { throw Errore.servizio(messaggioErrore) }
        guard let risultato = json["result"] as? [String: Any] else { throw Errore.rispostaNonValida }
        return risultato
    }
}

// MARK: Risposte

public struct RisultatiArchivio: Decodable, Sendable {
    public let query: String
    public let risultati: [Pronuncia]
    public let nota: String?
}

public struct Pronuncia: Decodable, Hashable, Identifiable, Sendable {
    public let fonte: String
    public let organo: String
    public let estremi: String
    public let data: String
    public let url: String
    /// Estratto con le parole cercate tra parentesi quadre.
    public let estratto: String?
    public var id: String { url }
}

public struct EsitoVigenza: Decodable, Sendable {
    public let atto: String?
    public let articolo: String?
    public let url: String?
    public let segnali: [String]?
    public let esito: String?
    public let estratto: String?
    public let nota: String?
    public let errore: String?
}

extension Normattiva.TipoAtto {
    /// Sigla che il servizio Lex Pro si aspetta.
    var siglaServizio: String {
        switch self {
        case .legge: return "legge"
        case .decretoLegislativo: return "d.lgs."
        case .decretoLegge: return "d.l."
        case .dpr: return "d.p.r."
        case .regioDecreto: return "r.d."
        }
    }
}
