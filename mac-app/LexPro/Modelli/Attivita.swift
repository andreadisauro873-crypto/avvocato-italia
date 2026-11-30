import Foundation
import SwiftData
import Observation

/// Un'attività svolta per una pratica, con il tempo impiegato.
@Model
final class Attivita {
    var pratica: String
    var descrizione: String
    var data: Date
    /// Durata in secondi.
    var durata: Double
    /// Tariffa oraria in euro.
    var tariffa: Double
    var fatturata: Bool

    init(pratica: String, descrizione: String, data: Date = .now, durata: Double, tariffa: Double, fatturata: Bool = false) {
        self.pratica = pratica
        self.descrizione = descrizione
        self.data = data
        self.durata = durata
        self.tariffa = tariffa
        self.fatturata = fatturata
    }

    var ore: Double { durata / 3600 }
    var importo: Double { (ore * tariffa * 100).rounded() / 100 }

    static func durataTesto(_ secondi: Double) -> String {
        let s = Int(secondi)
        return String(format: "%d:%02d", s / 3600, (s % 3600) / 60)
    }
}

/// Cronometro condiviso tra la finestra e la barra dei menu.
@Observable
@MainActor
final class Cronometro {
    private(set) var inizio: Date?
    private(set) var accumulato: Double = 0
    var pratica = ""
    var descrizione = ""

    var attivo: Bool { inizio != nil }

    func trascorso(al momento: Date = .now) -> Double {
        accumulato + (inizio.map { momento.timeIntervalSince($0) } ?? 0)
    }

    func avvia() { if inizio == nil { inizio = .now } }

    func pausa() {
        accumulato = trascorso()
        inizio = nil
    }

    /// Ferma il cronometro e restituisce i secondi da registrare.
    func ferma() -> Double {
        let t = trascorso()
        inizio = nil
        accumulato = 0
        return t
    }
}
