import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(Navigazione.self) private var navigazione
    @Query(filter: #Predicate<Scadenza> { !$0.completata }) private var aperte: [Scadenza]

    var body: some View {
        @Bindable var navigazione = navigazione
        NavigationSplitView {
            List(selection: $navigazione.sezione) {
                Section("Ricerca") {
                    ForEach(Sezione.ricerca) { riga($0) }
                }
                Section("Studio") {
                    ForEach(Sezione.studio) { riga($0) }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
        } detail: {
            switch navigazione.sezione ?? .termini {
            case .sentenze: RicercaSentenzeView()
            case .verifica: VerificaAttoView()
            case .norme: NormeView()
            case .termini: CalcoloTerminiView()
            case .scadenze: ScadenzeView()
            }
        }
        .sheet(isPresented: $navigazione.mostraNuovaScadenza) {
            ModificaScadenzaView(scadenza: nil)
        }
    }

    private func riga(_ sezione: Sezione) -> some View {
        Label(sezione.titolo, systemImage: sezione.icona)
            .badge(sezione == .scadenze ? urgenti : 0)
            .tag(sezione)
    }

    private var urgenti: Int { aperte.filter(\.isUrgente).count }
}
