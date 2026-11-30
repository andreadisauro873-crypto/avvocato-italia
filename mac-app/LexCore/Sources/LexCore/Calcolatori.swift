import Foundation

// MARK: Contributo unificato

/// Contributo unificato nel processo civile (art. 13 d.P.R. 30 maggio 2002, n. 115).
public enum ContributoUnificato {
    public enum Grado: String, CaseIterable, Identifiable, Sendable {
        case primoGrado, monitorio, appello, cassazione
        public var id: String { rawValue }

        public var nome: String {
            switch self {
            case .primoGrado: return "Primo grado"
            case .monitorio: return "Procedimento monitorio"
            case .appello: return "Appello"
            case .cassazione: return "Giudizio di cassazione"
            }
        }

        /// Moltiplicatore rispetto all'importo base (art. 13, commi 1-bis e 3).
        public var fattore: Decimal {
            switch self {
            case .primoGrado: return 1
            case .monitorio: return Decimal(string: "0.5")!
            case .appello: return Decimal(string: "1.5")!
            case .cassazione: return 2
            }
        }

        public var regola: String {
            switch self {
            case .primoGrado: return "Importo dello scaglione."
            case .monitorio: return "Ridotto alla metà (art. 13, comma 3)."
            case .appello: return "Aumentato della metà (art. 13, comma 1-bis)."
            case .cassazione: return "Pari al doppio (art. 13, comma 1-bis)."
            }
        }
    }

    public struct Scaglione: Sendable {
        /// Limite superiore del valore; `nil` per l'ultimo scaglione.
        public let fino: Decimal?
        public let importo: Decimal
        public let descrizione: String
    }

    public static let scaglioni: [Scaglione] = [
        Scaglione(fino: 1_100, importo: 43, descrizione: "fino a 1.100 €"),
        Scaglione(fino: 5_200, importo: 98, descrizione: "da 1.100,01 a 5.200 €"),
        Scaglione(fino: 26_000, importo: 237, descrizione: "da 5.200,01 a 26.000 €"),
        Scaglione(fino: 52_000, importo: 518, descrizione: "da 26.000,01 a 52.000 €"),
        Scaglione(fino: 260_000, importo: 759, descrizione: "da 52.000,01 a 260.000 €"),
        Scaglione(fino: 520_000, importo: 1_214, descrizione: "da 260.000,01 a 520.000 €"),
        Scaglione(fino: nil, importo: 1_686, descrizione: "oltre 520.000 €"),
    ]

    /// Importo per le cause di valore indeterminabile.
    public static let indeterminabile: Decimal = 518
    /// Anticipazione forfettaria per le notifiche (art. 30), dovuta in aggiunta.
    public static let anticipazioneForfettaria: Decimal = 27

    public struct Risultato: Sendable {
        public let scaglione: String
        public let base: Decimal
        public let contributo: Decimal
        public let regola: String
    }

    /// - Parameter valore: valore della causa; `nil` se indeterminabile.
    public static func calcola(valore: Decimal?, grado: Grado) -> Risultato {
        let base: Decimal
        let descrizione: String
        if let valore {
            let s = scaglioni.first { $0.fino == nil || valore <= $0.fino! } ?? scaglioni[scaglioni.count - 1]
            base = s.importo
            descrizione = s.descrizione
        } else {
            base = indeterminabile
            descrizione = "valore indeterminabile"
        }
        return Risultato(scaglione: descrizione, base: base, contributo: arrotonda(base * grado.fattore), regola: grado.regola)
    }
}

// MARK: Interessi legali

/// Interessi al tasso legale (art. 1284 c.c.), semplici, anno per anno.
public enum InteressiLegali {
    public struct Tasso: Hashable, Sendable {
        public let anno: Int
        /// Percentuale annua, es. 2.5 per il 2,5%.
        public var percentuale: Decimal
        public var provvisorio: Bool
        public init(anno: Int, percentuale: Decimal, provvisorio: Bool = false) {
            self.anno = anno
            self.percentuale = percentuale
            self.provvisorio = provvisorio
        }
    }

    /// Tassi fissati ogni anno con decreto del Ministro dell'economia.
    public static let tassi: [Tasso] = [
        Tasso(anno: 2015, percentuale: Decimal(string: "0.5")!),
        Tasso(anno: 2016, percentuale: Decimal(string: "0.2")!),
        Tasso(anno: 2017, percentuale: Decimal(string: "0.1")!),
        Tasso(anno: 2018, percentuale: Decimal(string: "0.3")!),
        Tasso(anno: 2019, percentuale: Decimal(string: "0.8")!),
        Tasso(anno: 2020, percentuale: Decimal(string: "0.05")!),
        Tasso(anno: 2021, percentuale: Decimal(string: "0.01")!),
        Tasso(anno: 2022, percentuale: Decimal(string: "1.25")!),
        Tasso(anno: 2023, percentuale: 5),
        Tasso(anno: 2024, percentuale: Decimal(string: "2.5")!),
        Tasso(anno: 2025, percentuale: 2),
        Tasso(anno: 2026, percentuale: Decimal(string: "1.6")!),
    ]

    public struct Periodo: Hashable, Identifiable, Sendable {
        public let dal: Giorno
        public let al: Giorno
        public let giorni: Int
        public let percentuale: Decimal
        public let interessi: Decimal
        public let provvisorio: Bool
        public var id: String { dal.description }
    }

    public struct Risultato: Sendable {
        public let periodi: [Periodo]
        public let interessi: Decimal
        public let totale: Decimal
        /// Anni senza tasso nella tabella: si è usato l'ultimo noto.
        public let anniSenzaTasso: [Int]
    }

    /// Interessi dal giorno dopo `dal` fino a `al` compreso, su `capitale`.
    public static func calcola(capitale: Decimal, dal: Giorno, al: Giorno, tassi: [Tasso] = tassi) -> Risultato {
        guard dal < al, let primo = tassi.min(by: { $0.anno < $1.anno }) else {
            return Risultato(periodi: [], interessi: 0, totale: capitale, anniSenzaTasso: [])
        }
        let perAnno = Dictionary(tassi.map { ($0.anno, $0) }, uniquingKeysWith: { _, b in b })
        let ultimo = tassi.max(by: { $0.anno < $1.anno })!
        var periodi: [Periodo] = []
        var mancanti: [Int] = []
        var inizio = dal
        while inizio < al {
            // Ogni periodo va dal primo giorno contato fino al 31 dicembre dello stesso anno.
            let anno = inizio.aggiungendo(giorni: 1).anno
            let fine = min(Giorno(anno, 12, 31), al)
            let giorni = inizio.giorni(fino: fine)
            let tasso: Tasso
            if let t = perAnno[anno] {
                tasso = t
            } else {
                mancanti.append(anno)
                tasso = anno < primo.anno ? primo : ultimo
            }
            let giorniAnno: Decimal = Giorno.isBisestile(anno) ? 366 : 365
            let interessi = arrotonda(capitale * tasso.percentuale / 100 * Decimal(giorni) / giorniAnno)
            periodi.append(Periodo(dal: inizio.aggiungendo(giorni: 1), al: fine, giorni: giorni,
                                   percentuale: tasso.percentuale, interessi: interessi,
                                   provvisorio: tasso.provvisorio || perAnno[anno] == nil))
            inizio = fine
        }
        let totale = periodi.reduce(Decimal(0)) { $0 + $1.interessi }
        return Risultato(periodi: periodi, interessi: totale, totale: capitale + totale, anniSenzaTasso: mancanti)
    }
}

/// Arrotonda al centesimo.
func arrotonda(_ x: Decimal) -> Decimal {
    var x = x
    var r = Decimal()
    NSDecimalRound(&r, &x, 2, .plain)
    return r
}
