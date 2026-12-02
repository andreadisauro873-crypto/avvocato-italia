import Foundation

/// Compensi forensi secondo i parametri del d.m. 55/2014 (tabelle aggiornate dal d.m. 147/2022)
/// e conteggio di spese generali, cassa, IVA e ritenuta.
public enum CompensiForensi {
    public enum Giudizio: String, CaseIterable, Identifiable, Sendable {
        case tribunale, appello
        public var id: String { rawValue }
        public var nome: String {
            switch self {
            case .tribunale: return "Tribunale (giudizi di cognizione)"
            case .appello: return "Corte d'appello"
            }
        }
    }

    public enum Fase: String, CaseIterable, Identifiable, Sendable {
        case studio, introduttiva, istruttoria, decisionale
        public var id: String { rawValue }
        public var nome: String {
            switch self {
            case .studio: return "Fase di studio della controversia"
            case .introduttiva: return "Fase introduttiva del giudizio"
            case .istruttoria: return "Fase istruttoria e/o di trattazione"
            case .decisionale: return "Fase decisionale"
            }
        }
        /// Riduzione massima rispetto al valore medio (art. 4 d.m. 55/2014).
        public var riduzioneMassima: Int { self == .istruttoria ? 70 : 50 }
    }

    /// Limiti superiori degli scaglioni coperti dalle tabelle.
    public static let scaglioni: [Decimal] = [1_100, 5_200, 26_000, 52_000, 260_000, 520_000]
    public static let nomiScaglioni = ["fino a 1.100 €", "da 1.100,01 a 5.200 €", "da 5.200,01 a 26.000 €",
                                       "da 26.000,01 a 52.000 €", "da 52.000,01 a 260.000 €", "da 260.000,01 a 520.000 €"]

    /// Valori medi in euro per fase, uno per scaglione.
    static let medi: [Giudizio: [Fase: [Decimal]]] = [
        .tribunale: [
            .studio: [131, 425, 919, 1_701, 2_552, 3_544],
            .introduttiva: [131, 425, 777, 1_204, 1_628, 2_338],
            .istruttoria: [200, 851, 1_680, 1_806, 5_670, 10_411],
            .decisionale: [200, 851, 1_701, 2_905, 4_253, 6_164],
        ],
        .appello: [
            .studio: [142, 536, 1_134, 2_058, 2_977, 4_389],
            .introduttiva: [142, 536, 921, 1_418, 1_911, 2_552],
            .istruttoria: [179, 992, 1_843, 3_045, 4_326, 5_880],
            .decisionale: [210, 851, 1_911, 3_470, 5_103, 7_298],
        ],
    ]

    /// Indice dello scaglione per il valore; `nil` oltre 520.000 € (tabelle con regole proprie).
    public static func scaglione(per valore: Decimal) -> Int? {
        scaglioni.firstIndex { valore <= $0 }
    }

    public static func medio(_ giudizio: Giudizio, _ fase: Fase, scaglione: Int) -> Decimal {
        medi[giudizio]?[fase]?[scaglione] ?? 0
    }

    // MARK: Conteggio

    public struct Voci: Sendable {
        public var compenso: Decimal
        /// Spese non imponibili (art. 15 d.P.R. 633/1972), es. contributo unificato.
        public var speseEsenti: Decimal = 0
        public var speseGenerali: Decimal = 15
        public var cassa: Decimal = 4
        public var iva: Decimal = 22
        public var ritenuta: Bool = true
        public init(compenso: Decimal, speseEsenti: Decimal = 0, speseGenerali: Decimal = 15,
                    cassa: Decimal = 4, iva: Decimal = 22, ritenuta: Bool = true) {
            self.compenso = compenso
            self.speseEsenti = speseEsenti
            self.speseGenerali = speseGenerali
            self.cassa = cassa
            self.iva = iva
            self.ritenuta = ritenuta
        }
    }

    public struct Parcella: Sendable {
        public let compenso: Decimal
        public let speseGenerali: Decimal
        public let cassa: Decimal
        public let imponibile: Decimal
        public let iva: Decimal
        public let speseEsenti: Decimal
        public let totale: Decimal
        public let ritenuta: Decimal
        public let netto: Decimal
    }

    /// Spese generali sul compenso; cassa (CPA) su compenso e spese generali; IVA su tutto l'imponibile;
    /// ritenuta d'acconto del 20% su compenso e spese generali.
    public static func parcella(_ v: Voci) -> Parcella {
        let sg = arrotonda(v.compenso * v.speseGenerali / 100)
        let cpa = arrotonda((v.compenso + sg) * v.cassa / 100)
        let imponibile = v.compenso + sg + cpa
        let iva = arrotonda(imponibile * v.iva / 100)
        let totale = imponibile + iva + v.speseEsenti
        let ritenuta = v.ritenuta ? arrotonda((v.compenso + sg) * 20 / 100) : 0
        return Parcella(compenso: v.compenso, speseGenerali: sg, cassa: cpa, imponibile: imponibile, iva: iva,
                        speseEsenti: v.speseEsenti, totale: totale, ritenuta: ritenuta, netto: totale - ritenuta)
    }
}
