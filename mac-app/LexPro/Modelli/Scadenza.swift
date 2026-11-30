import Foundation
import SwiftData
import LexCore

/// Una scadenza dello studio, salvata solo su questo Mac.
@Model
final class Scadenza {
    var titolo: String
    var pratica: String
    /// Ultimo giorno utile, a mezzogiorno ora italiana.
    var data: Date
    var note: String
    var completata: Bool
    var creataIl: Date
    /// Identificativo dell'evento nel Calendario del Mac, se aggiunto.
    var idEventoCalendario: String?
    /// Codice stabile usato per le notifiche.
    var codice: String = UUID().uuidString

    init(titolo: String, pratica: String = "", data: Date, note: String = "") {
        self.titolo = titolo
        self.pratica = pratica
        self.data = data
        self.note = note
        self.completata = false
        self.creataIl = .now
    }

    var giorno: Giorno { Giorno(data) }

    /// Giorni da oggi alla scadenza (negativo se passata).
    var giorniMancanti: Int { Giorno(.now).giorni(fino: giorno) }

    var descrizioneDistanza: String {
        let n = giorniMancanti
        switch n {
        case ..<0: return n == -1 ? "Scaduta ieri" : "Scaduta da \(-n) giorni"
        case 0: return "Oggi"
        case 1: return "Domani"
        default: return "Tra \(n) giorni"
        }
    }

    var isUrgente: Bool { !completata && (0...7).contains(giorniMancanti) }
}
