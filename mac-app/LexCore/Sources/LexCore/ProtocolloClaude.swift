import Foundation

/// Forma delle richieste e delle risposte dell'API Messages di Claude (Anthropic),
/// separata dalla rete così da poterla provare senza chiave.
public enum ProtocolloClaude {
    public static let indirizzo = URL(string: "https://api.anthropic.com/v1/messages")!
    public static let indirizzoModelli = URL(string: "https://api.anthropic.com/v1/models")!
    public static let versione = "2026-10-21"
    /// Modelli in ordine di preferenza: se l'account non può usare il primo si passa al successivo.
    public static let modelli = ["claude-opus-5-5", "claude-opus-5", "claude-sonnet-5-5"]
    /// Ripiego automatico lato server quando il modello declina una richiesta.
    public static let betaRiserva = "server-side-fallback-2026-07-01"

    public struct Allegato: Sendable, Equatable {
        public let nome: String
        public var pdf: Data?
        public var testo: String?
        public init(nome: String, pdf: Data? = nil, testo: String? = nil) {
            self.nome = nome
            self.pdf = pdf
            self.testo = testo
        }
    }

    public struct Messaggio: Sendable, Equatable {
        public enum Ruolo: String, Sendable { case user, assistant }
        public let ruolo: Ruolo
        public var testo: String
        public var allegati: [Allegato]
        public init(ruolo: Ruolo, testo: String, allegati: [Allegato] = []) {
            self.ruolo = ruolo
            self.testo = testo
            self.allegati = allegati
        }
    }

    // MARK: Richiesta

    /// Corpo JSON della richiesta. Il modello ragiona sempre in modo adattivo:
    /// non si inviano "thinking", "temperature" né budget, che darebbero errore 400.
    public static func corpo(modello: String, sistema: String, messaggi: [Messaggio], profondita: String,
                             maxToken: Int = 16_000, stream: Bool = true, riserva: Bool = true) -> [String: Any] {
        // L'API vuole una conversazione che inizia dall'utente e senza messaggi vuoti.
        let validi = messaggi.filter { !$0.testo.isEmpty || !$0.allegati.isEmpty }
        let contenuti: [[String: Any]] = validi.map { m in
            var blocchi: [[String: Any]] = []
            for a in m.allegati {
                if let pdf = a.pdf {
                    blocchi.append([
                        "type": "document",
                        "title": a.nome,
                        "source": ["type": "base64", "media_type": "application/pdf", "data": pdf.base64EncodedString()],
                    ])
                } else if let testo = a.testo, !testo.isEmpty {
                    blocchi.append([
                        "type": "document",
                        "title": a.nome,
                        "source": ["type": "text", "media_type": "text/plain", "data": testo],
                    ])
                }
            }
            blocchi.append(["type": "text", "text": m.testo.isEmpty ? "Esamina i documenti allegati." : m.testo])
            return ["role": m.ruolo.rawValue, "content": blocchi]
        }
        var c: [String: Any] = [
            "model": modello,
            "max_tokens": maxToken,
            "system": sistema,
            "messages": contenuti,
            "output_config": ["effort": profondita],
        ]
        if stream { c["stream"] = true }
        if riserva { c["fallbacks"] = "default" }
        return c
    }

    public static func intestazioni(chiave: String, riserva: Bool = true) -> [String: String] {
        var h = [
            "content-type": "application/json",
            "x-api-key": chiave,
            "anthropic-version": versione,
        ]
        if riserva { h["anthropic-beta"] = betaRiserva }
        return h
    }

    // MARK: Streaming

    public enum Evento: Equatable, Sendable {
        case testo(String)
        case fine(motivo: String?)
        case errore(tipo: String, messaggio: String)
    }

    /// Legge una riga dello stream SSE ("data: {...}"). Le righe "event:" e quelle vuote si ignorano.
    public static func interpreta(riga: String) -> Evento? {
        guard riga.hasPrefix("data:") else { return nil }
        let json = riga.dropFirst(5).trimmingCharacters(in: .whitespaces)
        guard let dati = json.data(using: .utf8),
              let evento = try? JSONSerialization.jsonObject(with: dati) as? [String: Any],
              let tipo = evento["type"] as? String else { return nil }
        switch tipo {
        case "content_block_delta":
            guard let delta = evento["delta"] as? [String: Any], delta["type"] as? String == "text_delta",
                  let testo = delta["text"] as? String else { return nil }
            return .testo(testo)
        case "message_delta":
            let motivo = (evento["delta"] as? [String: Any])?["stop_reason"] as? String
            return motivo.map { .fine(motivo: $0) }
        case "error":
            let e = evento["error"] as? [String: Any]
            return .errore(tipo: e?["type"] as? String ?? "error", messaggio: e?["message"] as? String ?? "")
        default:
            return nil
        }
    }

    /// Testo di una risposta non in streaming.
    public static func testo(risposta dati: Data) -> (testo: String, motivo: String?)? {
        guard let j = try? JSONSerialization.jsonObject(with: dati) as? [String: Any],
              let blocchi = j["content"] as? [[String: Any]] else { return nil }
        let testo = blocchi.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }.joined()
        return (testo, j["stop_reason"] as? String)
    }

    // MARK: Errori

    public struct ErroreAPI: Error, Equatable, Sendable {
        public let stato: Int
        public let tipo: String
        public let messaggio: String
        public init(stato: Int, tipo: String, messaggio: String) {
            self.stato = stato
            self.tipo = tipo
            self.messaggio = messaggio
        }

        public init(stato: Int, corpo: Data) {
            let j = (try? JSONSerialization.jsonObject(with: corpo)) as? [String: Any]
            let e = j?["error"] as? [String: Any]
            self.init(stato: stato, tipo: e?["type"] as? String ?? "",
                      messaggio: e?["message"] as? String ?? String(decoding: corpo.prefix(300), as: UTF8.self))
        }

        /// Il modello non è disponibile per questo account: conviene provare il successivo.
        public var modelloNonDisponibile: Bool {
            stato == 404 && (tipo == "not_found_error" || messaggio.lowercased().contains("model"))
        }

        /// La richiesta è stata rifiutata per il ripiego lato server (beta non abilitata):
        /// si ripete senza.
        public var ripiegoNonAccettato: Bool {
            stato == 400 && (messaggio.contains("fallback") || messaggio.contains("anthropic-beta"))
        }

        public var creditoEsaurito: Bool {
            stato == 402 || tipo == "billing_error" || messaggio.lowercased().contains("credit balance")
        }

        /// Spiegazione per l'avvocato, in italiano.
        public var spiegazione: String {
            if creditoEsaurito {
                return "Il credito dell'account Anthropic è esaurito o manca un metodo di pagamento. Ricaricatelo su console.anthropic.com › Billing e riprovate."
            }
            switch stato {
            case 401: return "La chiave API non è valida o è stata revocata. Controllatela in Impostazioni › Assistente."
            case 403: return "La chiave non ha i permessi per usare Claude. Verificate l'account su console.anthropic.com."
            case 404: return "Il modello di Claude non è disponibile per questo account."
            case 413: return "I documenti allegati sono troppo grandi: allegatene meno o dividete il PDF."
            case 429: return "Troppe richieste in poco tempo. Attendete un minuto e riprovate."
            case 500, 502, 503, 529: return "Il servizio di Claude è momentaneamente sovraccarico. Riprovate tra qualche istante."
            case 400 where messaggio.contains("prompt is too long"):
                return "I documenti superano la quantità di testo che Claude può leggere in una volta: allegatene meno."
            default:
                return "Errore dal servizio (\(stato)): \(messaggio)"
            }
        }
    }
}
