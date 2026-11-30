import SwiftUI
import SwiftData

@main
struct LexProApp: App {
    @State private var navigazione = Navigazione()
    @State private var account = AccountLexPro()
    /// Un solo archivio per la finestra principale e le Impostazioni.
    private let archivio: ModelContainer = {
        do {
            return try ModelContainer(for: Scadenza.self, Pratica.self)
        } catch {
            fatalError("Archivio dello studio non apribile: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup("Lex Pro", id: "principale") {
            ContentView()
                .environment(navigazione)
                .environment(account)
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
                    Button(sezione.titolo) { navigazione.sezione = sezione }
                        .keyboardShortcut(sezione.scorciatoia, modifiers: .command)
                }
            }
        }

        MenuBarExtra("Lex Pro", systemImage: "building.columns") {
            RicercaRapidaView()
                .environment(navigazione)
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
    case oggi, sentenze, verifica, norme, pratiche, scadenze, termini, calcolatori
    var id: String { rawValue }

    /// Sezioni che richiedono l'abbonamento Lex Pro.
    var isPro: Bool { self == .sentenze || self == .verifica }

    var titolo: String {
        switch self {
        case .oggi: return "Oggi"
        case .sentenze: return "Sentenze"
        case .verifica: return "Verifica di un atto"
        case .norme: return "Norme"
        case .pratiche: return "Pratiche"
        case .scadenze: return "Scadenze"
        case .termini: return "Calcolo termini"
        case .calcolatori: return "Calcolatori"
        }
    }

    var icona: String {
        switch self {
        case .oggi: return "sun.max"
        case .sentenze: return "text.magnifyingglass"
        case .verifica: return "checkmark.seal"
        case .norme: return "book.closed"
        case .pratiche: return "folder"
        case .scadenze: return "checklist"
        case .termini: return "calendar.badge.clock"
        case .calcolatori: return "eurosign.circle"
        }
    }

    var descrizione: String {
        switch self {
        case .oggi: return "Il riepilogo della giornata"
        case .sentenze: return "Cerca tra le pronunce ufficiali"
        case .verifica: return "Controlla le citazioni di un atto"
        case .norme: return "Apri articoli e leggi su Normattiva"
        case .pratiche: return "Clienti, controparti e fascicoli"
        case .scadenze: return "Lo scadenzario dello studio"
        case .termini: return "Termini processuali con sospensione feriale"
        case .calcolatori: return "Contributo unificato e interessi legali"
        }
    }

    var scorciatoia: KeyEquivalent {
        switch self {
        case .oggi: return "1"
        case .sentenze: return "2"
        case .verifica: return "3"
        case .norme: return "4"
        case .pratiche: return "5"
        case .scadenze: return "6"
        case .termini: return "7"
        case .calcolatori: return "8"
        }
    }

    static let ricerca: [Sezione] = [.sentenze, .verifica, .norme]
    static let studio: [Sezione] = [.pratiche, .scadenze, .termini, .calcolatori]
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
}
