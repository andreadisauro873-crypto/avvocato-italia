import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(Navigazione.self) private var navigazione
    @Query(filter: #Predicate<Scadenza> { !$0.completata }) private var aperte: [Scadenza]

    var body: some View {
        @Bindable var navigazione = navigazione
        NavigationSplitView {
            List(selection: $navigazione.sezione) {
                Section("Studio") {
                    ForEach(Sezione.allCases) { sezione in
                        Label(sezione.titolo, systemImage: sezione.icona)
                            .badge(sezione == .scadenze ? urgenti : 0)
                            .tag(sezione)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
        } detail: {
            switch navigazione.sezione ?? .termini {
            case .termini: CalcoloTerminiView()
            case .scadenze: ScadenzeView()
            case .norme: NormeView()
            }
        }
        .sheet(isPresented: $navigazione.mostraNuovaScadenza) {
            ModificaScadenzaView(scadenza: nil)
        }
    }

    private var urgenti: Int { aperte.filter(\.isUrgente).count }
}
