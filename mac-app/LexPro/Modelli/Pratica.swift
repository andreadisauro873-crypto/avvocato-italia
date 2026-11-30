import Foundation
import SwiftData
import LexCore

/// Una pratica dello studio, salvata solo su questo Mac.
///
/// Le scadenze si collegano alla pratica con il nome (campo `Scadenza.pratica`).
@Model
final class Pratica {
    var nome: String
    var cliente: String
    var controparte: String
    var ufficio: String
    var numeroRG: String
    var materia: String
    var note: String
    var archiviata: Bool
    var creataIl: Date

    init(nome: String, cliente: String = "", controparte: String = "", ufficio: String = "",
         numeroRG: String = "", materia: String = "", note: String = "") {
        self.nome = nome
        self.cliente = cliente
        self.controparte = controparte
        self.ufficio = ufficio
        self.numeroRG = numeroRG
        self.materia = materia
        self.note = note
        self.archiviata = false
        self.creataIl = .now
    }

    static let materie = ["Civile", "Lavoro", "Famiglia", "Esecuzioni", "Societario", "Amministrativo", "Penale", "Tributario", "Stragiudiziale"]

    /// Iniziali per l'icona tonda.
    var iniziali: String {
        let parole = nome.split(separator: " ").filter { $0.first?.isLetter == true && $0.first?.isUppercase == true }
        return String(parole.prefix(2).compactMap(\.first))
    }
}

/// Dati di esempio per provare l'app.
enum DatiDiEsempio {
    @MainActor
    static func carica(in contesto: ModelContext) {
        let oggi = Giorno(.now)
        let pratiche = [
            Pratica(nome: "Rossi c. Clinica San Marco", cliente: "Mario Rossi", controparte: "Clinica San Marco S.r.l.",
                    ufficio: "Tribunale di Milano", numeroRG: "12345/2025", materia: "Civile",
                    note: "Responsabilità sanitaria. CTU fissata."),
            Pratica(nome: "Bianchi c. Verdi", cliente: "Anna Bianchi", controparte: "Luca Verdi",
                    ufficio: "Tribunale di Roma", numeroRG: "6789/2026", materia: "Civile",
                    note: "Inadempimento contrattuale, decreto ingiuntivo opposto."),
            Pratica(nome: "Esposito - licenziamento", cliente: "Giulia Esposito", controparte: "Alfa S.p.A.",
                    ufficio: "Tribunale di Napoli, sezione lavoro", materia: "Lavoro"),
        ]
        pratiche.forEach { contesto.insert($0) }
        let scadenze: [(String, String, Int)] = [
            ("Memoria integrativa (art. 171-ter n. 1)", pratiche[0].nome, 2),
            ("Osservazioni alla bozza della CTU", pratiche[0].nome, 9),
            ("Udienza di prima comparizione", pratiche[1].nome, 5),
            ("Comparsa di risposta", pratiche[1].nome, 21),
            ("Impugnazione del licenziamento", pratiche[2].nome, 14),
        ]
        for (titolo, pratica, giorni) in scadenze {
            let s = Scadenza(titolo: titolo, pratica: pratica, data: oggi.aggiungendo(giorni: giorni).data(),
                             note: "Scadenza di esempio.")
            contesto.insert(s)
        }
    }
}
