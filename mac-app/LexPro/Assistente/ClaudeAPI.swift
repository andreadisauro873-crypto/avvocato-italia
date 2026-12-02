import Foundation
import LexCore

/// Collegamento diretto all'API di Claude (Anthropic) con la chiave personale dell'avvocato.
///
/// Swift non ha una libreria ufficiale: la richiesta segue la forma HTTP documentata
/// (POST /v1/messages, risposta in streaming SSE). La forma dei dati è in `ProtocolloClaude`
/// (LexCore), provata senza rete.
enum ClaudeAPI {
    static var modello: String { modelloInUso }
    static var versione: String { ProtocolloClaude.versione }

    /// Ultimo modello che ha risposto con questa chiave; si riparte da lì.
    static var modelloInUso: String {
        get { UserDefaults.standard.string(forKey: "assistente.modello") ?? ProtocolloClaude.modelli[0] }
        set { UserDefaults.standard.set(newValue, forKey: "assistente.modello") }
    }

    static func nomeModello(_ id: String) -> String {
        switch id {
        case "claude-opus-5-5": return "Claude Opus 5.5"
        case "claude-opus-5": return "Claude Opus 5"
        case "claude-sonnet-5-5": return "Claude Sonnet 5.5"
        default: return id
        }
    }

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

        var perAPI: ProtocolloClaude.Messaggio {
            .init(ruolo: ruolo == .user ? .user : .assistant, testo: testo,
                  allegati: allegati.map { .init(nome: $0.nome, pdf: $0.pdf, testo: $0.testo) })
        }
    }

    enum Errore: LocalizedError {
        case senzaChiave
        case api(ProtocolloClaude.ErroreAPI)
        case rete(String)
        case rifiuto
        var errorDescription: String? {
            switch self {
            case .senzaChiave: return "Manca la chiave API: inseritela in Impostazioni › Assistente."
            case .api(let e): return e.spiegazione
            case .rete(let m): return "Nessuna connessione con Claude: \(m)"
            case .rifiuto: return "L'assistente non può rispondere a questa richiesta."
            }
        }
    }

    enum Fine: Equatable {
        case completa
        case troncata
        case rifiutata
    }

    enum Evento {
        case testo(String)
        case fine(Fine)
    }

    // MARK: Invio

    private static func richiesta(chiave: String, corpo: [String: Any], riserva: Bool, url: URL = ProtocolloClaude.indirizzo) throws -> URLRequest {
        var r = URLRequest(url: url)
        r.httpMethod = "POST"
        r.timeoutInterval = 600
        for (k, v) in ProtocolloClaude.intestazioni(chiave: chiave, riserva: riserva) { r.setValue(v, forHTTPHeaderField: k) }
        r.httpBody = try JSONSerialization.data(withJSONObject: corpo)
        return r
    }

    private static func leggiErrore(_ byte: URLSession.AsyncBytes, stato: Int) async -> ProtocolloClaude.ErroreAPI {
        var dati = Data()
        do { for try await b in byte { dati.append(b) } } catch {}
        return ProtocolloClaude.ErroreAPI(stato: stato, corpo: dati)
    }

    /// Apre lo stream provando, se serve, il modello successivo, senza il ripiego lato server
    /// e ripetendo dopo un sovraccarico momentaneo.
    private static func apri(chiave: String, sistema: String, messaggi: [ProtocolloClaude.Messaggio],
                             profondita: Profondita) async throws -> URLSession.AsyncBytes {
        var modelli = ProtocolloClaude.modelli
        if let i = modelli.firstIndex(of: modelloInUso) { modelli = Array(modelli[i...]) + Array(modelli[..<i]) }
        var riserva = true
        var tentativi = 0
        var indice = 0
        while true {
            let modello = modelli[indice]
            let corpo = ProtocolloClaude.corpo(modello: modello, sistema: sistema, messaggi: messaggi,
                                               profondita: profondita.rawValue, riserva: riserva)
            let r = try richiesta(chiave: chiave, corpo: corpo, riserva: riserva)
            let byte: URLSession.AsyncBytes
            let risposta: URLResponse
            do {
                (byte, risposta) = try await URLSession.shared.bytes(for: r)
            } catch let e as URLError where e.code != .cancelled {
                throw Errore.rete(e.localizedDescription)
            }
            let stato = (risposta as? HTTPURLResponse)?.statusCode ?? 0
            if stato == 200 {
                modelloInUso = modello
                return byte
            }
            let errore = await leggiErrore(byte, stato: stato)
            if errore.ripiegoNonAccettato && riserva {
                riserva = false
                continue
            }
            if errore.modelloNonDisponibile && indice + 1 < modelli.count {
                indice += 1
                continue
            }
            if [429, 500, 502, 503, 529].contains(stato) && tentativi < 2 {
                tentativi += 1
                try await Task.sleep(for: .seconds(tentativi * 3))
                continue
            }
            throw Errore.api(errore)
        }
    }

    /// Invia la conversazione e restituisce il testo man mano che arriva.
    static func invia(chiave: String, sistema: String, messaggi: [Messaggio],
                      profondita: Profondita) -> AsyncThrowingStream<Evento, Error> {
        AsyncThrowingStream { continuazione in
            let lavoro = Task {
                do {
                    guard !chiave.isEmpty else { throw Errore.senzaChiave }
                    let byte = try await apri(chiave: chiave, sistema: sistema, messaggi: messaggi.map(\.perAPI), profondita: profondita)
                    var fine = Fine.completa
                    for try await riga in byte.lines {
                        switch ProtocolloClaude.interpreta(riga: riga) {
                        case .testo(let t)?: continuazione.yield(.testo(t))
                        case .fine(let motivo)?:
                            if motivo == "refusal" { fine = .rifiutata }
                            if motivo == "max_tokens" { fine = .troncata }
                        case .errore(let tipo, let messaggio)?:
                            let stato = tipo == "overloaded_error" ? 529 : 500
                            throw Errore.api(.init(stato: stato, tipo: tipo, messaggio: messaggio))
                        case nil: break
                        }
                    }
                    continuazione.yield(.fine(fine))
                    continuazione.finish()
                } catch let e as URLError where e.code != .cancelled {
                    continuazione.finish(throwing: Errore.rete(e.localizedDescription))
                } catch {
                    continuazione.finish(throwing: error)
                }
            }
            continuazione.onTermination = { _ in lavoro.cancel() }
        }
    }

    // MARK: Prova del collegamento

    /// Fa una piccola domanda reale a Claude per verificare chiave, credito e modello.
    /// Restituisce il modello che ha risposto.
    static func provaCollegamento(chiave: String) async throws -> String {
        var testo = ""
        for try await e in invia(chiave: chiave, sistema: "Rispondi in italiano con una sola parola.",
                                 messaggi: [.init(ruolo: .user, testo: "Scrivi soltanto: pronto")], profondita: .low) {
            if case .testo(let t) = e { testo += t }
        }
        guard !testo.isEmpty else { throw Errore.rifiuto }
        return modelloInUso
    }

    /// Controlla solo che la chiave sia accettata (non consuma credito).
    static func verificaChiave(_ chiave: String) async throws {
        var r = URLRequest(url: ProtocolloClaude.indirizzoModelli)
        r.setValue(chiave, forHTTPHeaderField: "x-api-key")
        r.setValue(ProtocolloClaude.versione, forHTTPHeaderField: "anthropic-version")
        let dati: Data
        let risposta: URLResponse
        do {
            (dati, risposta) = try await URLSession.shared.data(for: r)
        } catch {
            throw Errore.rete(error.localizedDescription)
        }
        let stato = (risposta as? HTTPURLResponse)?.statusCode ?? 0
        guard stato == 200 else { throw Errore.api(.init(stato: stato, corpo: dati)) }
    }
}
