import Foundation

/// Festa del santo patrono, che vale come festivo nel comune dell'ufficio giudiziario.
public struct Patrono: Hashable, Codable, Sendable, Identifiable {
    public let citta: String
    public let mese: Int
    public let giorno: Int
    public var id: String { citta }

    public init(citta: String, mese: Int, giorno: Int) {
        self.citta = citta
        self.mese = mese
        self.giorno = giorno
    }

    /// Patroni delle sedi più frequenti. Altre città si aggiungono qui.
    public static let elenco: [Patrono] = [
        Patrono(citta: "Bari", mese: 12, giorno: 6),
        Patrono(citta: "Bologna", mese: 10, giorno: 4),
        Patrono(citta: "Cagliari", mese: 10, giorno: 30),
        Patrono(citta: "Catania", mese: 2, giorno: 5),
        Patrono(citta: "Firenze", mese: 6, giorno: 24),
        Patrono(citta: "Genova", mese: 6, giorno: 24),
        Patrono(citta: "Milano", mese: 12, giorno: 7),
        Patrono(citta: "Napoli", mese: 9, giorno: 19),
        Patrono(citta: "Palermo", mese: 7, giorno: 15),
        Patrono(citta: "Roma", mese: 6, giorno: 29),
        Patrono(citta: "Torino", mese: 6, giorno: 24),
        Patrono(citta: "Trieste", mese: 11, giorno: 3),
        Patrono(citta: "Venezia", mese: 4, giorno: 25),
    ]
}

/// Calendario dei giorni festivi rilevanti per i termini processuali.
public struct CalendarioFestivo: Sendable {
    public var patrono: Patrono?

    public init(patrono: Patrono? = nil) {
        self.patrono = patrono
    }

    /// Domenica di Pasqua (algoritmo gregoriano anonimo).
    public static func pasqua(_ anno: Int) -> Giorno {
        let a = anno % 19
        let b = anno / 100
        let c = anno % 100
        let d = b / 4
        let e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4
        let k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let mese = (h + l - 7 * m + 114) / 31
        let giorno = (h + l - 7 * m + 114) % 31 + 1
        return Giorno(anno, mese, giorno)
    }

    /// Il nome della festività, se quel giorno è festivo (domeniche escluse).
    public func festivita(_ g: Giorno) -> String? {
        switch (g.mese, g.giorno) {
        case (1, 1): return "Capodanno"
        case (1, 6): return "Epifania"
        case (4, 25): return "Festa della Liberazione"
        case (5, 1): return "Festa dei lavoratori"
        case (6, 2): return "Festa della Repubblica"
        case (8, 15): return "Assunzione di Maria (Ferragosto)"
        case (10, 4) where g.anno >= 2026: return "San Francesco d'Assisi, patrono d'Italia"
        case (11, 1): return "Ognissanti"
        case (12, 8): return "Immacolata Concezione"
        case (12, 25): return "Natale"
        case (12, 26): return "Santo Stefano"
        default: break
        }
        let pasqua = CalendarioFestivo.pasqua(g.anno)
        if g == pasqua { return "Pasqua" }
        if g == pasqua.aggiungendo(giorni: 1) { return "Lunedì dell'Angelo" }
        if let p = patrono, p.mese == g.mese, p.giorno == g.giorno {
            return "Santo patrono di \(p.citta)"
        }
        return nil
    }

    public func isFestivo(_ g: Giorno) -> Bool {
        g.isDomenica || festivita(g) != nil
    }

    /// Giorno in cui un termine non può scadere: festivo o sabato
    /// (art. 155, quarto e quinto comma, c.p.c.).
    public func isNonUtile(_ g: Giorno) -> Bool {
        g.isSabato || isFestivo(g)
    }

    /// Perché il giorno non è utile, in parole.
    public func motivo(_ g: Giorno) -> String? {
        if let nome = festivita(g) { return "è festivo (\(nome))" }
        if g.isDomenica { return "è domenica" }
        if g.isSabato { return "è sabato, equiparato al festivo (art. 155, quinto comma, c.p.c.)" }
        return nil
    }
}
