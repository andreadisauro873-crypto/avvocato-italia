import SwiftUI
import SwiftData

@main
struct LexProApp: App {
    @State private var navigazione = Navigazione()

    var body: some Scene {
        WindowGroup("Lex Pro", id: "principale") {
            ContentView()
                .environment(navigazione)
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
        }
    }
}

enum Sezione: String, CaseIterable, Identifiable, Hashable {
    case termini, scadenze, norme
    var id: String { rawValue }

    var titolo: String {
        switch self {
        case .termini: return "Calcolo termini"
        case .scadenze: return "Scadenze"
        case .norme: return "Norme"
        }
    }

    var icona: String {
        switch self {
        case .termini: return "calendar.badge.clock"
        case .scadenze: return "checklist"
        case .norme: return "book.closed"
        }
    }

    var scorciatoia: KeyEquivalent {
        switch self {
        case .termini: return "1"
        case .scadenze: return "2"
        case .norme: return "3"
        }
    }
}

@Observable
final class Navigazione {
    var sezione: Sezione? = .termini
    var mostraNuovaScadenza = false
    /// Testo da cercare nella sezione Norme (es. passato dalla ricerca rapida).
    var normaDaAprire: String?
}
