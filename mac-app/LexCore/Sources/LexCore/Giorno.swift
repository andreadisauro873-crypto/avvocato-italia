import Foundation

/// Un giorno del calendario, senza ora e senza fuso orario.
///
/// I termini processuali si contano a giorni interi: usare una data "pura"
/// evita gli errori dovuti all'ora legale e ai fusi orari.
public struct Giorno: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let anno: Int
    public let mese: Int
    public let giorno: Int

    public init(_ anno: Int, _ mese: Int, _ giorno: Int) {
        precondition((1...12).contains(mese), "Mese non valido")
        precondition((1...Giorno.giorniNelMese(anno: anno, mese: mese)).contains(giorno), "Giorno non valido")
        self.anno = anno
        self.mese = mese
        self.giorno = giorno
    }

    // MARK: Numero di giorno giuliano (aritmetica sulle date)

    var numeroGiuliano: Int {
        let a = (14 - mese) / 12
        let y = anno + 4800 - a
        let m = mese + 12 * a - 3
        return giorno + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    }

    init(numeroGiuliano jdn: Int) {
        let a = jdn + 32044
        let b = (4 * a + 3) / 146097
        let c = a - 146097 * b / 4
        let d = (4 * c + 3) / 1461
        let e = c - 1461 * d / 4
        let m = (5 * e + 2) / 153
        self.giorno = e - (153 * m + 2) / 5 + 1
        self.mese = m + 3 - 12 * (m / 10)
        self.anno = 100 * b + d - 4800 + m / 10
    }

    public func aggiungendo(giorni n: Int) -> Giorno {
        Giorno(numeroGiuliano: numeroGiuliano + n)
    }

    /// Somma di mesi secondo il calendario comune (art. 155, secondo comma, c.p.c.):
    /// stesso numero del giorno; se quel giorno non esiste, l'ultimo del mese.
    public func aggiungendo(mesi n: Int) -> Giorno {
        let totale = anno * 12 + (mese - 1) + n
        let nuovoAnno = totale / 12
        let nuovoMese = totale % 12 + 1
        let g = min(giorno, Giorno.giorniNelMese(anno: nuovoAnno, mese: nuovoMese))
        return Giorno(nuovoAnno, nuovoMese, g)
    }

    public func giorni(fino altro: Giorno) -> Int {
        altro.numeroGiuliano - numeroGiuliano
    }

    /// 1 = lunedì … 7 = domenica.
    public var giornoDellaSettimana: Int {
        numeroGiuliano % 7 + 1
    }

    public var isSabato: Bool { giornoDellaSettimana == 6 }
    public var isDomenica: Bool { giornoDellaSettimana == 7 }

    public static func giorniNelMese(anno: Int, mese: Int) -> Int {
        switch mese {
        case 2: return isBisestile(anno) ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    public static func isBisestile(_ anno: Int) -> Bool {
        (anno % 4 == 0 && anno % 100 != 0) || anno % 400 == 0
    }

    public static func < (lhs: Giorno, rhs: Giorno) -> Bool {
        lhs.numeroGiuliano < rhs.numeroGiuliano
    }

    // MARK: Testo in italiano

    public static let nomiMesi = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno",
                           "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"]
    public static let nomiGiorni = ["lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato", "domenica"]

    public var nomeGiorno: String { Giorno.nomiGiorni[giornoDellaSettimana - 1] }

    /// Es. "lunedì 21 settembre 2026".
    public var testoEsteso: String {
        "\(nomeGiorno) \(giorno) \(Giorno.nomiMesi[mese - 1]) \(anno)"
    }

    /// Es. "21 settembre 2026".
    public var testo: String {
        "\(giorno) \(Giorno.nomiMesi[mese - 1]) \(anno)"
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", anno, mese, giorno)
    }

    // MARK: Conversione da e verso Date

    public static var calendarioItaliano: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Rome") ?? .current
        c.locale = Locale(identifier: "it_IT")
        return c
    }

    public init(_ data: Date, calendario: Calendar = Giorno.calendarioItaliano) {
        let c = calendario.dateComponents([.year, .month, .day], from: data)
        self.init(c.year!, c.month!, c.day!)
    }

    /// La data a mezzogiorno di quel giorno (lontano dai cambi d'ora).
    public func data(calendario: Calendar = Giorno.calendarioItaliano) -> Date {
        calendario.date(from: DateComponents(year: anno, month: mese, day: giorno, hour: 12))!
    }
}
