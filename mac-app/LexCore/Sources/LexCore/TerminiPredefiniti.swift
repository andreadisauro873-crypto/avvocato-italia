import Foundation

/// Un termine processuale ricorrente, pronto da calcolare.
public struct TerminePredefinito: Hashable, Identifiable, Sendable {
    public let id: String
    public let nome: String
    public let riferimento: String
    /// Da quale evento si conta, es. "dalla notifica della sentenza".
    public let evento: String
    public let termine: Termine
    public let nota: String?

    public init(id: String, nome: String, riferimento: String, evento: String,
                termine: Termine, nota: String? = nil) {
        self.id = id
        self.nome = nome
        self.riferimento = riferimento
        self.evento = evento
        self.termine = termine
        self.nota = nota
    }

    public static let elenco: [TerminePredefinito] = [
        TerminePredefinito(
            id: "appello-breve", nome: "Appello, termine breve", riferimento: "art. 325 c.p.c.",
            evento: "Data di notifica della sentenza",
            termine: Termine(durata: 30)),
        TerminePredefinito(
            id: "cassazione-breve", nome: "Ricorso per cassazione, termine breve", riferimento: "art. 325 c.p.c.",
            evento: "Data di notifica della sentenza",
            termine: Termine(durata: 60)),
        TerminePredefinito(
            id: "impugnazione-lungo", nome: "Impugnazione, termine lungo", riferimento: "art. 327 c.p.c.",
            evento: "Data di pubblicazione della sentenza",
            termine: Termine(durata: 6, unita: .mesi),
            nota: "Sei mesi per le cause iniziate dopo il 4 luglio 2009; prima era un anno."),
        TerminePredefinito(
            id: "opposizione-di", nome: "Opposizione a decreto ingiuntivo", riferimento: "art. 641 c.p.c.",
            evento: "Data di notifica del decreto",
            termine: Termine(durata: 40)),
        TerminePredefinito(
            id: "opposizione-atti", nome: "Opposizione agli atti esecutivi", riferimento: "art. 617 c.p.c.",
            evento: "Data dell'atto o della sua conoscenza",
            termine: Termine(durata: 20)),
        TerminePredefinito(
            id: "reclamo-cautelare", nome: "Reclamo cautelare", riferimento: "art. 669-terdecies c.p.c.",
            evento: "Data di pronuncia o comunicazione dell'ordinanza",
            termine: Termine(durata: 15, sospensioneFeriale: false),
            nota: "Nei procedimenti cautelari la sospensione feriale non si applica (art. 3, legge 742/1969)."),
        TerminePredefinito(
            id: "comparsa-risposta", nome: "Comparsa di costituzione e risposta", riferimento: "art. 166 c.p.c.",
            evento: "Data dell'udienza di prima comparizione",
            termine: Termine(durata: 70, direzione: .aRitroso),
            nota: "Almeno 70 giorni prima dell'udienza, per i procedimenti instaurati dopo il 28 febbraio 2023 (d.lgs. 149/2022)."),
        TerminePredefinito(
            id: "termine-comparire", nome: "Termine a comparire", riferimento: "art. 163-bis c.p.c.",
            evento: "Data dell'udienza indicata nella citazione",
            termine: Termine(durata: 120, direzione: .aRitroso),
            nota: "La citazione va notificata almeno 120 giorni liberi prima dell'udienza (150 se il convenuto risiede all'estero): lasciate un margine di un giorno."),
        TerminePredefinito(
            id: "costituzione-attore", nome: "Costituzione dell'attore", riferimento: "art. 165 c.p.c.",
            evento: "Data di notifica della citazione",
            termine: Termine(durata: 10)),
        TerminePredefinito(
            id: "riassunzione", nome: "Riassunzione del processo interrotto", riferimento: "art. 305 c.p.c.",
            evento: "Data di conoscenza legale dell'evento interruttivo",
            termine: Termine(durata: 3, unita: .mesi)),
        TerminePredefinito(
            id: "memoria-171ter-1", nome: "Prima memoria integrativa", riferimento: "art. 171-ter, primo comma, n. 1, c.p.c.",
            evento: "Data dell'udienza di prima comparizione",
            termine: Termine(durata: 40, direzione: .aRitroso)),
        TerminePredefinito(
            id: "memoria-171ter-2", nome: "Seconda memoria integrativa", riferimento: "art. 171-ter, primo comma, n. 2, c.p.c.",
            evento: "Data dell'udienza di prima comparizione",
            termine: Termine(durata: 20, direzione: .aRitroso)),
        TerminePredefinito(
            id: "memoria-171ter-3", nome: "Terza memoria integrativa", riferimento: "art. 171-ter, primo comma, n. 3, c.p.c.",
            evento: "Data dell'udienza di prima comparizione",
            termine: Termine(durata: 10, direzione: .aRitroso)),
    ]
}
