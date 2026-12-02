import SwiftUI
import SwiftData

@main
struct LexProApp: App {
    @State private var navigazione = Navigazione()
    @State private var account = AccountLexPro()
    @State private var cronometro = Cronometro()
    /// Un solo archivio per la finestra principale e le Impostazioni.
    private let archivio: ModelContainer = {
        do {
            return try ModelContainer(for: Scadenza.self, Pratica.self, Attivita.self)
        } catch {
            fatalError("Archivio dello studio non apribile: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup("Lex Pro", id: "principale") {
            ContentView()
                .environment(navigazione)
                .environment(account)
                .environment(cronometro)
                .frame(minWidth: 960, minHeight: 620)
        }
        .modelContainer(archivio)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Nuova scadenza") {
                    navigazione.praticaPerNuovaScadenza = ""
                    navigazione.mostraNuovaScadenza = true
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                Button("Cerca ovunque…") { navigazione.mostraRicercaGlobale = true }
                    .keyboardShortcut("k", modifiers: .command)
            }
            CommandGroup(replacing: .help) {
                Button("Guida di benvenuto") { navigazione.mostraBenvenuto = true }
            }
            CommandMenu("Vai") {
                ForEach(Sezione.allCases) { sezione in
                    if let tasto = sezione.scorciatoia {
                        Button(sezione.titolo) { navigazione.sezione = sezione }
                            .keyboardShortcut(tasto, modifiers: .command)
                    } else {
                        Button(sezione.titolo) { navigazione.sezione = sezione }
                    }
                }
            }
        }

        MenuBarExtra("Lex Pro", systemImage: "building.columns") {
            RicercaRapidaView()
                .environment(navigazione)
                .environment(cronometro)
        }
        .menuBarExtraStyle(.window)

        Settings {
            ImpostazioniView()
                .environment(account)
                .modelContainer(archivio)
        }
    }
}

enum Sezione: String, CaseIterable, Identifiable, Hashable {
    case oggi, assistente
    case sentenze, verifica, norme
    case pratiche, scadenze, tempo
    case firme, deposito, modelli
    case termini, calcolatori, strumenti
    var id: String { rawValue }

    /// Sezioni che richiedono l'abbonamento Lex Pro.
    var isPro: Bool { self == .sentenze || self == .verifica }

    var titolo: String {
        switch self {
        case .oggi: return "Oggi"
        case .assistente: return "Assistente AI"
        case .sentenze: return "Sentenze"
        case .verifica: return "Verifica di un atto"
        case .norme: return "Norme"
        case .pratiche: return "Pratiche"
        case .scadenze: return "Scadenze"
        case .tempo: return "Tempo e parcelle"
        case .firme: return "Firme digitali"
        case .deposito: return "Controllo deposito"
        case .modelli: return "Modelli di atti"
        case .termini: return "Calcolo termini"
        case .calcolatori: return "Calcolatori"
        case .strumenti: return "Strumenti"
        }
    }

    var icona: String {
        switch self {
        case .oggi: return "sun.max"
        case .assistente: return "sparkles"
        case .sentenze: return "text.magnifyingglass"
        case .verifica: return "checkmark.seal"
        case .norme: return "book.closed"
        case .pratiche: return "folder"
        case .scadenze: return "checklist"
        case .tempo: return "stopwatch"
        case .firme: return "signature"
        case .deposito: return "tray.and.arrow.up"
        case .modelli: return "doc.text"
        case .termini: return "calendar.badge.clock"
        case .calcolatori: return "eurosign.circle"
        case .strumenti: return "wrench.and.screwdriver"
        }
    }

    var descrizione: String {
        switch self {
        case .oggi: return "Il riepilogo della giornata"
        case .assistente: return "Riassunti, bozze e pareri su atti e pratiche, con Claude"
        case .sentenze: return "Cerca tra le pronunce ufficiali"
        case .verifica: return "Controlla le citazioni di un atto"
        case .norme: return "Apri articoli e leggi su Normattiva"
        case .pratiche: return "Clienti, controparti, documenti e fascicoli"
        case .scadenze: return "Lo scadenzario dello studio, a elenco o calendario"
        case .tempo: return "Cronometro, attività e preavvisi di parcella"
        case .firme: return "Verifica p7m, PDF firmati, XML e marche temporali"
        case .deposito: return "Controlla la busta prima del deposito telematico"
        case .modelli: return "Procura, relata PEC, attestazione, diffida…"
        case .termini: return "Termini processuali con sospensione feriale"
        case .calcolatori: return "Contributo unificato, interessi, compensi"
        case .strumenti: return "Conflitto di interessi, codice fiscale, IBAN"
        }
    }

    var scorciatoia: KeyEquivalent? {
        switch self {
        case .oggi: return "1"
        case .sentenze: return "2"
        case .verifica: return "3"
        case .pratiche: return "4"
        case .scadenze: return "5"
        case .tempo: return "6"
        case .firme: return "7"
        case .deposito: return "8"
        case .calcolatori: return "9"
        case .assistente: return "0"
        default: return nil
        }
    }

    struct Gruppo: Identifiable {
        let titolo: String
        let sezioni: [Sezione]
        var id: String { titolo }
    }

    static let gruppi: [Gruppo] = [
        Gruppo(titolo: "Ricerca", sezioni: [.sentenze, .verifica, .norme]),
        Gruppo(titolo: "Studio", sezioni: [.pratiche, .scadenze, .tempo]),
        Gruppo(titolo: "Documenti", sezioni: [.firme, .deposito, .modelli]),
        Gruppo(titolo: "Strumenti", sezioni: [.termini, .calcolatori, .strumenti]),
    ]
}

@Observable
final class Navigazione {
    var sezione: Sezione? = .oggi
    var mostraNuovaScadenza = false
    var mostraRicercaGlobale = false
    var mostraBenvenuto = false
    /// Pratica da preimpostare nella nuova scadenza.
    var praticaPerNuovaScadenza = ""
    /// Testo da cercare nella sezione Norme (es. passato dalla ricerca rapida).
    var normaDaAprire: String?
    /// Parole da cercare nella sezione Sentenze.
    var sentenzaDaCercare: String?
    /// Pratica da mostrare aperta nella sezione Pratiche.
    var praticaDaAprire: String?
    /// Pratica da preimpostare nell'assistente.
    var praticaPerAssistente: String?
    /// Documenti da allegare alla prossima domanda all'assistente.
    var fileperAssistente: [URL] = []
    /// Domanda già scritta per l'assistente.
    var domandaPerAssistente: String?
    /// Se la domanda va inviata subito, senza aspettare Invia.
    var inviaSubitoAssistente = false

    /// Apre l'assistente con un testo allegato e una domanda pronta.
    func chiediAssistente(testo: String, nome: String, domanda: String, pratica: String? = nil, subito: Bool = false) {
        let cartella = FileManager.default.temporaryDirectory.appendingPathComponent("LexPro-assistente", isDirectory: true)
        try? FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
        let sicuro = nome.replacingOccurrences(of: "/", with: "-")
        let url = cartella.appendingPathComponent(sicuro.hasSuffix(".txt") ? sicuro : sicuro + ".txt")
        if !testo.isEmpty, (try? testo.write(to: url, atomically: true, encoding: .utf8)) != nil {
            fileperAssistente = [url]
        }
        if let pratica, !pratica.isEmpty { praticaPerAssistente = pratica }
        inviaSubitoAssistente = subito
        domandaPerAssistente = domanda
        sezione = .assistente
    }
}
