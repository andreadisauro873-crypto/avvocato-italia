import Foundation
import Observation
import LexCore

/// Stato dell'abbonamento Lex Pro su questo Mac.
@Observable
@MainActor
final class AccountLexPro {
    static let indirizzoPredefinito = "https://lex-pro.onrender.com"
    private static let chiaveIndirizzo = "indirizzoLexPro"

    private(set) var chiave: String?
    var indirizzo: String {
        didSet { UserDefaults.standard.set(indirizzo, forKey: Self.chiaveIndirizzo) }
    }
    private(set) var verificando = false
    private(set) var ultimoErrore: String?

    init() {
        chiave = Portachiavi.leggi()
        indirizzo = UserDefaults.standard.string(forKey: Self.chiaveIndirizzo) ?? Self.indirizzoPredefinito
    }

    var attivo: Bool { chiave != nil }

    /// Attivo con la chiave DEMO: Sentenze e Verifica usano dati di esempio dentro l'app.
    var dimostrativo: Bool { chiave?.uppercased() == ServizioDimostrativo.chiave }

    var cliente: ClienteLexPro? {
        if dimostrativo { return .dimostrativo() }
        guard let chiave, let url = URL(string: indirizzo.trimmingCharacters(in: .whitespaces)) else { return nil }
        return ClienteLexPro(indirizzo: url, chiave: chiave)
    }

    /// Controlla la chiave con il servizio e, se valida, la conserva nel Portachiavi.
    func attiva(_ nuova: String) async -> Bool {
        let pulita = nuova.trimmingCharacters(in: .whitespacesAndNewlines)
        if pulita.uppercased() == ServizioDimostrativo.chiave {
            attivaDimostrazione()
            return true
        }
        guard !pulita.isEmpty, let url = URL(string: indirizzo) else {
            ultimoErrore = "Inserite la chiave ricevuta dopo l'acquisto."
            return false
        }
        verificando = true
        defer { verificando = false }
        do {
            try await ClienteLexPro(indirizzo: url, chiave: pulita).verificaChiave()
            Portachiavi.salva(pulita)
            chiave = pulita
            ultimoErrore = nil
            return true
        } catch {
            ultimoErrore = error.localizedDescription
            return false
        }
    }

    /// Prova senza abbonamento: nessuna rete, dati di esempio.
    func attivaDimostrazione() {
        Portachiavi.salva(ServizioDimostrativo.chiave)
        chiave = ServizioDimostrativo.chiave
        ultimoErrore = nil
    }

    func esci() {
        Portachiavi.cancella()
        chiave = nil
    }
}
