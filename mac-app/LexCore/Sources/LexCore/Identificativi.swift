import Foundation

/// Controllo di codice fiscale, partita IVA e IBAN.
public enum Identificativi {
    public struct DatiCodiceFiscale: Equatable, Sendable {
        public let valido: Bool
        public let carattereAtteso: Character?
        public let sesso: String?
        /// Anno a due cifre, mese e giorno di nascita.
        public let anno: Int?
        public let mese: Int?
        public let giorno: Int?
        /// Codice catastale del comune (o Z… per lo Stato estero).
        public let comune: String?
        public let messaggio: String
    }

    private static let dispari: [Character: Int] = {
        var d: [Character: Int] = [:]
        let valori = [1, 0, 5, 7, 9, 13, 15, 17, 19, 21, 2, 4, 18, 20, 11, 3, 6, 8, 12, 14, 16, 10, 22, 25, 24, 23]
        for (i, c) in "0123456789".enumerated() { d[c] = valori[i] }
        for (i, c) in "ABCDEFGHIJKLMNOPQRSTUVWXYZ".enumerated() { d[c] = valori[i] }
        return d
    }()

    private static func pari(_ c: Character) -> Int {
        if let n = c.wholeNumberValue { return n }
        return Int(c.asciiValue ?? 65) - 65
    }

    /// Lettere usate al posto delle cifre nei codici "omocodici".
    private static let omocodia: [Character: Character] = [
        "L": "0", "M": "1", "N": "2", "P": "3", "Q": "4", "R": "5", "S": "6", "T": "7", "U": "8", "V": "9",
    ]
    private static let mesi: [Character] = ["A", "B", "C", "D", "E", "H", "L", "M", "P", "R", "S", "T"]

    public static func codiceFiscale(_ testo: String) -> DatiCodiceFiscale {
        let cf = Array(testo.uppercased().filter { !$0.isWhitespace })
        func errore(_ m: String) -> DatiCodiceFiscale {
            DatiCodiceFiscale(valido: false, carattereAtteso: nil, sesso: nil, anno: nil, mese: nil, giorno: nil, comune: nil, messaggio: m)
        }
        guard cf.count == 16 else { return errore("Il codice fiscale ha 16 caratteri (qui \(cf.count)).") }
        guard cf.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return errore("Solo lettere e cifre.") }
        var somma = 0
        for (i, c) in cf.prefix(15).enumerated() {
            somma += i % 2 == 0 ? (dispari[c] ?? 0) : pari(c)
        }
        let atteso = Character(UnicodeScalar(UInt8(65 + somma % 26)))
        // Le cifre possono essere sostituite da lettere (omocodia).
        let normale = cf.enumerated().map { i, c -> Character in
            [6, 7, 9, 10, 12, 13, 14].contains(i) ? (omocodia[c] ?? c) : c
        }
        let anno = Int(String(normale[6...7]))
        let mese = mesi.firstIndex(of: normale[8]).map { $0 + 1 }
        var giorno = Int(String(normale[9...10]))
        var sesso: String?
        if let g = giorno {
            sesso = g > 40 ? "F" : "M"
            giorno = g > 40 ? g - 40 : g
        }
        let comune = String(normale[11...14])
        let valido = cf[15] == atteso && anno != nil && mese != nil && (1...31).contains(giorno ?? 0)
        let messaggio: String
        if cf[15] != atteso {
            messaggio = "Carattere di controllo errato: dovrebbe essere \(atteso)."
        } else if !valido {
            messaggio = "Data di nascita non valida."
        } else {
            messaggio = "Codice fiscale corretto."
        }
        return DatiCodiceFiscale(valido: valido, carattereAtteso: atteso, sesso: sesso, anno: anno, mese: mese,
                                 giorno: giorno, comune: comune, messaggio: messaggio)
    }

    public static func partitaIVA(_ testo: String) -> (valida: Bool, messaggio: String) {
        let p = testo.filter { !$0.isWhitespace }.replacingOccurrences(of: "IT", with: "")
        guard p.count == 11, p.allSatisfy(\.isNumber) else { return (false, "La partita IVA ha 11 cifre.") }
        let cifre = p.compactMap(\.wholeNumberValue)
        var somma = 0
        for (i, d) in cifre.prefix(10).enumerated() {
            if i % 2 == 0 {
                somma += d
            } else {
                let doppio = d * 2
                somma += doppio > 9 ? doppio - 9 : doppio
            }
        }
        let controllo = (10 - somma % 10) % 10
        return controllo == cifre[10]
            ? (true, "Partita IVA corretta.")
            : (false, "Cifra di controllo errata: dovrebbe essere \(controllo).")
    }

    public static func iban(_ testo: String) -> (valido: Bool, messaggio: String) {
        let i = testo.uppercased().filter { !$0.isWhitespace }
        guard i.count >= 15, i.count <= 34, i.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else {
            return (false, "IBAN incompleto.")
        }
        if i.hasPrefix("IT") && i.count != 27 { return (false, "L'IBAN italiano ha 27 caratteri (qui \(i.count)).") }
        let riordinato = i.dropFirst(4) + i.prefix(4)
        var resto = 0
        for c in riordinato {
            let v = c.wholeNumberValue ?? (Int(c.asciiValue ?? 0) - 55)
            for d in String(v) { resto = (resto * 10 + (d.wholeNumberValue ?? 0)) % 97 }
        }
        return resto == 1 ? (true, "IBAN corretto.") : (false, "IBAN errato: controllate le cifre.")
    }
}
