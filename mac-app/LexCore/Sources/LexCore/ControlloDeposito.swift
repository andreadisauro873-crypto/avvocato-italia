import Foundation

/// Controllo di una busta per il deposito telematico: formati, firme, dimensioni e nomi dei file.
public enum ControlloDeposito {
    public enum Ruolo: String, Sendable {
        case attoPrincipale, allegato
    }

    public enum Livello: Int, Comparable, Sendable {
        case ok, attenzione, errore
        public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    public struct Segnalazione: Hashable, Sendable {
        public let livello: Livello
        public let testo: String
    }

    public struct FileDaDepositare: Sendable {
        public let nome: String
        public let dimensione: Int
        public let ruolo: Ruolo
        /// Stato delle firme (dal verificatore), `nil` se il file non è firmato.
        public let firma: StatoFirma?
        /// Per i PDF: contiene testo selezionabile (PDF nativo) o è una scansione.
        public let pdfConTesto: Bool?
        public let documentoInterno: String
        public init(nome: String, dimensione: Int, ruolo: Ruolo, firma: StatoFirma?, pdfConTesto: Bool?, documentoInterno: String) {
            self.nome = nome
            self.dimensione = dimensione
            self.ruolo = ruolo
            self.firma = firma
            self.pdfConTesto = pdfConTesto
            self.documentoInterno = documentoInterno
        }
    }

    /// Limite tradizionale della busta telematica.
    public static let limiteBusta = 30 * 1024 * 1024

    static let formatiAllegati: Set<String> = ["pdf", "rtf", "txt", "jpg", "jpeg", "gif", "tif", "tiff", "xml", "eml", "msg",
                                                "zip", "rar", "arj", "p7m", "tsd", "m7m"]

    public static func controlla(_ file: FileDaDepositare) -> [Segnalazione] {
        var r: [Segnalazione] = []
        let interno = file.documentoInterno.lowercased()
        let estensione = (interno as NSString).pathExtension
        switch file.ruolo {
        case .attoPrincipale:
            if estensione != "pdf" {
                r.append(.init(livello: .errore, testo: "L'atto principale deve essere un PDF."))
            } else if file.pdfConTesto == false {
                r.append(.init(livello: .errore, testo: "Sembra una scansione: l'atto principale va depositato come PDF nativo, ottenuto salvando dal programma di scrittura."))
            }
            if file.firma == nil {
                r.append(.init(livello: .errore, testo: "L'atto principale non è firmato digitalmente (PAdES o CAdES)."))
            }
        case .allegato:
            if !formatiAllegati.contains(estensione) {
                r.append(.init(livello: .errore, testo: "Formato .\(estensione) non ammesso per gli allegati."))
            }
        }
        switch file.firma {
        case .nonValida?: r.append(.init(livello: .errore, testo: "La firma non è valida."))
        case .nonVerificabile?: r.append(.init(livello: .attenzione, testo: "Firma da verificare con il software di firma."))
        case .integra?: r.append(.init(livello: .ok, testo: "Firma integra (certificatore da confermare)."))
        case .valida?: r.append(.init(livello: .ok, testo: "Firma valida."))
        case nil: break
        }
        let base = (file.nome as NSString).deletingPathExtension
        let ammessi = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_. "))
        if base.unicodeScalars.contains(where: { !ammessi.contains($0) || $0.value > 127 }) {
            r.append(.init(livello: .attenzione, testo: "Nel nome ci sono lettere accentate o simboli: meglio usare solo lettere, cifre, trattini."))
        }
        if file.nome.count > 100 {
            r.append(.init(livello: .attenzione, testo: "Nome del file molto lungo."))
        }
        if r.allSatisfy({ $0.livello == .ok }) {
            r.append(.init(livello: .ok, testo: "Pronto per il deposito."))
        }
        return r
    }

    public static func controllaBusta(_ files: [FileDaDepositare]) -> [Segnalazione] {
        var r: [Segnalazione] = []
        let principali = files.filter { $0.ruolo == .attoPrincipale }.count
        if principali == 0 { r.append(.init(livello: .errore, testo: "Manca l'atto principale.")) }
        if principali > 1 { r.append(.init(livello: .errore, testo: "Un deposito ha un solo atto principale.")) }
        let totale = files.reduce(0) { $0 + $1.dimensione }
        // La codifica nella busta aumenta il peso di circa un terzo.
        let stimato = totale * 4 / 3
        if stimato > limiteBusta {
            r.append(.init(livello: .errore, testo: "Busta stimata di \(megabyte(stimato)): oltre il limite di 30 MB. Dividete gli allegati con uno o più depositi complementari."))
        } else if stimato > limiteBusta * 8 / 10 {
            r.append(.init(livello: .attenzione, testo: "Busta stimata di \(megabyte(stimato)), vicina al limite di 30 MB."))
        } else {
            r.append(.init(livello: .ok, testo: "Busta stimata di \(megabyte(stimato)) su 30 MB."))
        }
        let nomi = files.map { $0.nome.lowercased() }
        if Set(nomi).count != nomi.count {
            r.append(.init(livello: .errore, testo: "Due file hanno lo stesso nome."))
        }
        return r
    }

    public static func megabyte(_ byte: Int) -> String {
        let mb = Double(byte) / 1_048_576
        return mb.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "it_IT"))) + " MB"
    }
}
