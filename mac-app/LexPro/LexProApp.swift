import SwiftUI
import SwiftData

@main
struct LexProApp: App {
    @State private var navigazione = Navigazione()
    @State private var account = AccountLexPro()

    var body: some Scene {
        WindowGroup("Lex Pro", id: "principale") {
            ContentView()
                .environment(navigazione)
                .environment(account)
                .frame(minWidth: 960, minHeight: 620)
        }
        .modelContainer(for: Scadenza.self)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Nuova scadenza") { navigazione.mostraNuovaScadenza = true }
                    .keyboardShortcut("n", modifiers: [.command, .shift])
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
        }
    }
}

enum Sezione: String, CaseIterable, Identifiable, Hashable {
    case sentenze, verifica, norme, termini, scadenze
    var id: String { rawValue }

    /// Sezioni che richiedono l'abbonamento Lex Pro.
    var isPro: Bool { self == .sentenze || self == .verifica }

    var titolo: String {
        switch self {
        case .sentenze: return "Sentenze"
        case .verifica: return "Verifica di un atto"
        case .norme: return "Norme"
        case .termini: return "Calcolo termini"
        case .scadenze: return "Scadenze"
        }
    }

    var icona: String {
        switch self {
        case .sentenze: return "text.magnifyingglass"
        case .verifica: return "checkmark.seal"
        case .norme: return "book.closed"
        case .termini: return "calendar.badge.clock"
        case .scadenze: return "checklist"
        }
    }

    var scorciatoia: KeyEquivalent {
        switch self {
        case .sentenze: return "1"
        case .verifica: return "2"
        case .norme: return "3"
        case .termini: return "4"
        case .scadenze: return "5"
        }
    }

    static let ricerca: [Sezione] = [.sentenze, .verifica, .norme]
    static let studio: [Sezione] = [.termini, .scadenze]
}

@Observable
final class Navigazione {
    var sezione: Sezione? = .termini
    var mostraNuovaScadenza = false
    /// Testo da cercare nella sezione Norme (es. passato dalla ricerca rapida).
    var normaDaAprire: String?
}
