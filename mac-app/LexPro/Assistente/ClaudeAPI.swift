import Foundation

/// Collegamento diretto all'API di Claude (Anthropic) con la chiave personale dell'avvocato.
///
/// Swift non ha una libreria ufficiale: la richiesta segue la forma HTTP documentata
/// (POST /v1/messages, risposta in streaming SSE).
enum ClaudeAPI {
    static let indirizzo = URL(string: "https://api.anthropic.com/v1/messages")!
    static let modello = "claude-opus-5-5"
    static let versione = "2026-10-21"
    /// Se il modello principale declina una richiesta, l'API la ripete da sé con il modello di riserva consigliato.
    static let betaRiserva = "server-side-fallback-2026-07-01"

    enum Profondita: String, CaseIterable, Identifiable {
        case low, medium, high
        var id: String { rawValue }
        var nome: String {
            switch self {
            case .low: return "Rapida"
            case .medium: return "Bilanciata"
            case .high: return "Approfondita"
            }
        }
    }

    /// Un allegato inviato insieme alla domanda.
    struct Allegato: Identifiable, Equatable {
        let id = UUID()
        let nome: String
        /// PDF originale (Claude legge anche impaginazione e immagini).
        var pdf: Data?
        /// Testo estratto, per Word, RTF, XML e testo semplice.
        var testo: String?

        var dimensione: Int { pdf?.count ?? testo?.utf8.count ?? 0 }
    }

    struct Messaggio: Equatable {
        enum Ruolo: String { case user, assistant }
        let ruolo: Ruolo
        var testo: String
        var allegati: [Allegato] = []
    }

    enum Errore: LocalizedError {
        case senzaChiave
        case http(Int, String)
        case rifiuto
        var errorDescription: String? {
            switch self {
            case .senzaChiave:
                return "Manca la chiave API: inseritela in Impostazioni › Assistente."
            case .http(401, _):
                return "La chiave API non è valida. Controllatela in Impostazioni › Assistente."
            case .http(429, _):
                return "Troppe richieste in poco tempo, o credito esaurito sull'account Anthropic. Riprovate tra poco."
            case .http(529, _), .http(503, _):
                return "Il servizio di Claude è momentaneamente sovraccarico. Riprovate tra qualche istante."
            case .http(let codice, let messaggio):
                return "Errore dal servizio (\(codice)): \(messaggio)"
            case .rifiuto:
                return "L'assistente non può rispondere a questa richiesta."
            }
        }
    }

    /// Esito finale di una risposta in streaming.
    enum Fine: Equatable {
        case completa
        case troncata
        case rifiutata
    }

    enum Evento {
        case testo(String)
        case fine(Fine)
    }

    // MARK: Richiesta

    static func corpo(sistema: String, messaggi: [Messaggio], profondita: Profondita) -> [String: Any] {
        let contenuti: [[String: Any]] = messaggi.map { m in
            var blocchi: [[String: Any]] = []
            for a in m.allegati {
                if let pdf = a.pdf {
                    blocchi.append([
                        "type": "document",
                        "title": a.nome,
                        "source": ["type": "base64", "media_type": "application/pdf", "data": pdf.base64EncodedString()],
                    ])
                } else if let testo = a.testo {
                    blocchi.append([
                        "type": "document",
                        "title": a.nome,
                        "source": ["type": "text", "media_type": "text/plain", "data": testo],
                    ])
                }
            }
            blocchi.append(["type": "text", "text": m.testo.isEmpty ? "(nessun testo)" : m.testo])
            return ["role": m.ruolo.rawValue, "content": blocchi]
        }
        // Il modello pensa sempre in modo adattivo: niente "thinking" né "temperature" nella richiesta.
        return [
            "model": modello,
            "max_tokens": 16000,
            "stream": true,
            "system": sistema,
            "messages": contenuti,
            "output_config": ["effort": profondita.rawValue],
            "fallbacks": "default",
        ]
    }

    static func richiesta(chiave: String, corpo: [String: Any]) throws -> URLRequest {
        var r = URLRequest(url: indirizzo)
        r.httpMethod = "POST"
        r.timeoutInterval = 600
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        r.setValue(chiave, forHTTPHeaderField: "x-api-key")
        r.setValue(versione, forHTTPHeaderField: "anthropic-version")
        r.setValue(betaRiserva, forHTTPHeaderField: "anthropic-beta")
        r.httpBody = try JSONSerialization.data(withJSONObject: corpo)
        return r
    }

    // MARK: Streaming

    /// Invia la conversazione e restituisce il testo man mano che arriva.
    static func invia(chiave: String, sistema: String, messaggi: [Messaggio],
                      profondita: Profondita) -> AsyncThrowingStream<Evento, Error> {
        AsyncThrowingStream { continuazione in
            let lavoro = Task {
                do {
                    guard !chiave.isEmpty else { throw Errore.senzaChiave }
                    let r = try richiesta(chiave: chiave, corpo: corpo(sistema: sistema, messaggi: messaggi, profondita: profondita))
                    let (byte, risposta) = try await URLSession.shared.bytes(for: r)
                    let stato = (risposta as? HTTPURLResponse)?.statusCode ?? 0
                    guard stato == 200 else {
                        var testo = ""
                        for try await riga in byte.lines { testo += riga }
                        throw Errore.http(stato, messaggioErrore(testo))
                    }
                    var fine = Fine.completa
                    for try await riga in byte.lines {
                        guard riga.hasPrefix("data:") else { continue }
                        let json = riga.dropFirst(5).trimmingCharacters(in: .whitespaces)
                        guard let dati = json.data(using: .utf8),
                              let evento = try? JSONSerialization.jsonObject(with: dati) as? [String: Any],
                              let tipo = evento["type"] as? String else { continue }
                        switch tipo {
                        case "content_block_delta":
                            if let delta = evento["delta"] as? [String: Any],
                               delta["type"] as? String == "text_delta",
                               let testo = delta["text"] as? String {
                                continuazione.yield(.testo(testo))
                            }
                        case "message_delta":
                            let motivo = (evento["delta"] as? [String: Any])?["stop_reason"] as? String
                            if motivo == "refusal" { fine = .rifiutata }
                            if motivo == "max_tokens" { fine = .troncata }
                        case "error":
                            let e = evento["error"] as? [String: Any]
                            throw Errore.http(0, e?["message"] as? String ?? "risposta interrotta")
                        default:
                            break
                        }
                    }
                    continuazione.yield(.fine(fine))
                    continuazione.finish()
                } catch {
                    continuazione.finish(throwing: error)
                }
            }
            continuazione.onTermination = { _ in lavoro.cancel() }
        }
    }

    static func messaggioErrore(_ corpo: String) -> String {
        guard let d = corpo.data(using: .utf8),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let e = j["error"] as? [String: Any], let m = e["message"] as? String else {
            return String(corpo.prefix(200))
        }
        return m
    }
}
