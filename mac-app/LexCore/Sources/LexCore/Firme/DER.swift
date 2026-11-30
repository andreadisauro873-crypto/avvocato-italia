import Foundation

/// Lettore minimo di strutture ASN.1 in codifica DER/BER, quanto basta per firme e certificati.
struct NodoASN1 {
    /// Primo byte dell'etichetta (classe, costruito, numero).
    let etichetta: UInt8
    /// Contenuto (senza intestazione). Per le stringhe BER spezzate, i pezzi già uniti.
    let contenuto: Data
    /// Codifica completa del nodo, intestazione compresa (per i nodi a lunghezza definita).
    let codifica: Data
    let figli: [NodoASN1]

    var costruito: Bool { etichetta & 0x20 != 0 }
    var classe: UInt8 { etichetta & 0xC0 }
    var numero: UInt8 { etichetta & 0x1F }
    var contestuale: Bool { classe == 0x80 }

    enum Errore: Error { case troncato, nonValido }

    static func leggi(_ dati: Data) throws -> NodoASN1 {
        var i = dati.startIndex
        return try leggi(dati, da: &i)
    }

    static func leggi(_ dati: Data, da i: inout Data.Index) throws -> NodoASN1 {
        let inizio = i
        guard i < dati.endIndex else { throw Errore.troncato }
        let etichetta = dati[i]
        i += 1
        if etichetta & 0x1F == 0x1F {
            // Etichetta lunga: non usata nelle strutture che leggiamo, ma la saltiamo.
            while i < dati.endIndex, dati[i] & 0x80 != 0 { i += 1 }
            i += 1
        }
        guard i < dati.endIndex else { throw Errore.troncato }
        let primo = dati[i]
        i += 1
        let costruito = etichetta & 0x20 != 0

        if primo == 0x80 {
            // Lunghezza indefinita (BER): figli fino a 00 00.
            guard costruito else { throw Errore.nonValido }
            var figli: [NodoASN1] = []
            while true {
                guard i + 1 < dati.endIndex else { throw Errore.troncato }
                if dati[i] == 0 && dati[i + 1] == 0 { i += 2; break }
                figli.append(try leggi(dati, da: &i))
            }
            let contenuto = unisci(etichetta, figli: figli, grezzo: nil)
            return NodoASN1(etichetta: etichetta, contenuto: contenuto, codifica: Data(dati[inizio..<i]), figli: figli)
        }

        var lunghezza = 0
        if primo & 0x80 == 0 {
            lunghezza = Int(primo)
        } else {
            let n = Int(primo & 0x7F)
            guard n <= 4, i + n <= dati.endIndex else { throw Errore.nonValido }
            for _ in 0..<n {
                lunghezza = (lunghezza << 8) | Int(dati[i])
                i += 1
            }
        }
        guard lunghezza >= 0, i + lunghezza <= dati.endIndex else { throw Errore.troncato }
        let grezzo = Data(dati[i..<(i + lunghezza)])
        var figli: [NodoASN1] = []
        if costruito {
            var j = grezzo.startIndex
            while j < grezzo.endIndex {
                figli.append(try leggi(grezzo, da: &j))
            }
        }
        i += lunghezza
        let contenuto = unisci(etichetta, figli: figli, grezzo: grezzo)
        return NodoASN1(etichetta: etichetta, contenuto: contenuto, codifica: Data(dati[inizio..<i]), figli: figli)
    }

    /// Una OCTET STRING costruita (BER) va letta come l'unione dei suoi pezzi.
    private static func unisci(_ etichetta: UInt8, figli: [NodoASN1], grezzo: Data?) -> Data {
        if etichetta == 0x24 {
            return figli.reduce(into: Data()) { $0.append($1.contenuto) }
        }
        if let grezzo { return grezzo }
        return figli.reduce(into: Data()) { $0.append($1.codifica) }
    }

    // MARK: Valori

    subscript(_ i: Int) -> NodoASN1? { figli.indices.contains(i) ? figli[i] : nil }

    /// Primo figlio con etichetta di contesto [n].
    func contesto(_ n: UInt8) -> NodoASN1? { figli.first { $0.contestuale && $0.numero == n } }

    var oid: String? {
        guard etichetta == 0x06, let primo = contenuto.first else { return nil }
        var parti = [Int(primo) / 40, Int(primo) % 40]
        var v = 0
        for b in contenuto.dropFirst() {
            v = (v << 7) | Int(b & 0x7F)
            if b & 0x80 == 0 { parti.append(v); v = 0 }
        }
        return parti.map(String.init).joined(separator: ".")
    }

    var intero: Int? {
        guard etichetta == 0x02, !contenuto.isEmpty, contenuto.count <= 8 else { return nil }
        var v = 0
        for b in contenuto { v = (v << 8) | Int(b) }
        return v
    }

    var testo: String? {
        switch etichetta {
        case 0x0C, 0x13, 0x16, 0x14, 0x1A: // UTF8, Printable, IA5, Teletex, Visible
            return String(data: contenuto, encoding: .utf8) ?? String(data: contenuto, encoding: .isoLatin1)
        case 0x1E: // BMPString
            return String(data: contenuto, encoding: .utf16BigEndian)
        default:
            return nil
        }
    }

    /// UTCTime o GeneralizedTime.
    var data: Date? {
        guard etichetta == 0x17 || etichetta == 0x18,
              var s = String(data: contenuto, encoding: .ascii) else { return nil }
        if etichetta == 0x17 {
            let anno = Int(s.prefix(2)) ?? 0
            s = (anno >= 50 ? "19" : "20") + s
        }
        // Frazioni di secondo: le togliamo.
        if let punto = s.firstIndex(of: ".") {
            let fine = s[punto...].firstIndex { $0 == "Z" || $0 == "+" || $0 == "-" } ?? s.endIndex
            s.removeSubrange(punto..<fine)
        }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        for formato in ["yyyyMMddHHmmssX", "yyyyMMddHHmmX", "yyyyMMddHHmmssZ", "yyyyMMddHHmmss"] {
            f.dateFormat = formato
            if let d = f.date(from: s) { return d }
        }
        return nil
    }
}

extension Data {
    /// Esadecimale maiuscolo con i due punti, come lo mostrano i certificatori.
    var esadecimale: String {
        map { String(format: "%02X", $0) }.joined(separator: ":")
    }

    init?(esadecimale testo: some StringProtocol) {
        var dati = Data()
        var alto: UInt8?
        for c in testo.utf8 {
            let v: UInt8
            switch c {
            case 48...57: v = c - 48
            case 65...70: v = c - 55
            case 97...102: v = c - 87
            case 32, 10, 13, 9: continue
            default: return nil
            }
            if let a = alto { dati.append(a << 4 | v); alto = nil } else { alto = v }
        }
        self = dati
    }
}
