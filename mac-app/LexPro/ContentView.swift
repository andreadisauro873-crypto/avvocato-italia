import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(Navigazione.self) private var navigazione
    @Environment(AccountLexPro.self) private var account
    @Query(filter: #Predicate<Scadenza> { !$0.completata }) private var aperte: [Scadenza]
    @AppStorage("benvenutoVisto") private var benvenutoVisto = false

    var body: some View {
        @Bindable var navigazione = navigazione
        NavigationSplitView {
            List(selection: $navigazione.sezione) {
                riga(.oggi)
                riga(.assistente)
                ForEach(Sezione.gruppi) { gruppo in
                    Section(gruppo.titolo) {
                        ForEach(gruppo.sezioni) { riga($0) }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 210, ideal: 230)
            .safeAreaInset(edge: .bottom) {
                Button {
                    navigazione.mostraRicercaGlobale = true
                } label: {
                    HStack {
                        Image(systemName: "magnifyingglass")
                        Text("Cerca ovunque")
                        Spacer()
                        Text("⌘K").foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .padding(10)
            }
        } detail: {
            switch navigazione.sezione ?? .oggi {
            case .oggi: OggiView()
            case .assistente: AssistenteView()
            case .sentenze: RicercaSentenzeView()
            case .verifica: VerificaAttoView()
            case .norme: NormeView()
            case .pratiche: PraticheView()
            case .scadenze: ScadenzeView()
            case .termini: CalcoloTerminiView()
            case .calcolatori: CalcolatoriView()
            case .tempo: TempoView()
            case .firme: FirmeView()
            case .deposito: DepositoView()
            case .modelli: ModelliView()
            case .strumenti: StrumentiView()
            }
        }
        .sheet(isPresented: $navigazione.mostraNuovaScadenza) {
            ModificaScadenzaView(scadenza: nil, praticaIniziale: navigazione.praticaPerNuovaScadenza)
        }
        .sheet(isPresented: $navigazione.mostraRicercaGlobale) {
            RicercaGlobaleView()
        }
        .sheet(isPresented: $navigazione.mostraBenvenuto) {
            BenvenutoView()
        }
        .onAppear {
            if !benvenutoVisto {
                benvenutoVisto = true
                navigazione.mostraBenvenuto = true
            }
        }
    }

    private func riga(_ sezione: Sezione) -> some View {
        Label {
            HStack {
                Text(sezione.titolo)
                if sezione.isPro && account.dimostrativo {
                    Text("DEMO")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(.purple.opacity(0.2), in: Capsule())
                }
            }
        } icon: {
            Image(systemName: sezione.icona)
        }
        .badge(sezione == .scadenze ? urgenti : 0)
        .tag(sezione)
    }

    private var urgenti: Int { aperte.filter(\.isUrgente).count }
}
