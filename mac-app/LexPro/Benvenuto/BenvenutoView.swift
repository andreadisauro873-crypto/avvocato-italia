import SwiftUI
import SwiftData
import LexCore

/// Presentazione al primo avvio, in tre passi.
struct BenvenutoView: View {
    @Environment(\.dismiss) private var chiudi
    @Environment(\.modelContext) private var contesto
    @Environment(AccountLexPro.self) private var account
    @Environment(Navigazione.self) private var navigazione
    @AppStorage(Impostazioni.chiavePatrono) private var patrono = ""
    @AppStorage(Impostazioni.chiaveNome) private var nome = ""
    @Query private var pratiche: [Pratica]

    @State private var passo = 0
    @State private var esempi = true
    @State private var demo = true

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch passo {
                case 0: presentazione
                case 1: studio
                default: prova
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(32)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
            .id(passo)

            Divider()
            HStack {
                HStack(spacing: 6) {
                    ForEach(0..<3) { i in
                        Circle()
                            .fill(i == passo ? Color.accentColor : Color.secondary.opacity(0.3))
                            .frame(width: 7, height: 7)
                    }
                }
                Spacer()
                if passo > 0 {
                    Button("Indietro") { withAnimation(.snappy) { passo -= 1 } }
                }
                Button(passo < 2 ? "Avanti" : "Inizia") {
                    if passo < 2 { withAnimation(.snappy) { passo += 1 } } else { inizia() }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 620, height: 500)
        .clipped()
    }

    private var presentazione: some View {
        VStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            Text("Benvenuti in Lex Pro")
                .font(.system(size: 30, weight: .bold, design: .serif))
            Text("Lo studio legale sul vostro Mac.")
                .font(.title3)
                .foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 12) {
                punto("calendar.badge.clock", "Termini e scadenze", "Calcolo con sospensione feriale e festivi, promemoria e calendario.")
                punto("folder", "Pratiche", "Clienti, controparti e numeri di ruolo, con le loro scadenze.")
                punto("checkmark.seal", "Verifica degli atti", "Trova le citazioni sbagliate o inventate prima del deposito.")
                punto("eurosign.circle", "Calcolatori", "Contributo unificato e interessi legali.")
            }
            .padding(.top, 6)
        }
    }

    private func punto(_ icona: String, _ titolo: String, _ testo: String) -> some View {
        GridRow(alignment: .top) {
            Image(systemName: icona).font(.title2).foregroundStyle(Color.accentColor).frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(titolo).font(.headline)
                Text(testo).foregroundStyle(.secondary)
            }
        }
    }

    private var studio: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Il vostro studio").font(.system(size: 26, weight: .bold, design: .serif))
            Text("Due informazioni per personalizzare l'app. Potete cambiarle quando volete in Impostazioni.")
                .foregroundStyle(.secondary)
            Form {
                TextField("Come vi chiamiamo", text: $nome, prompt: Text("Es. Avv. Rossi"))
                Picker("Foro (santo patrono)", selection: $patrono) {
                    Text("Nessuno").tag("")
                    ForEach(Patrono.elenco) { p in
                        Text(p.citta).tag(p.citta)
                    }
                }
                Text("Il giorno del patrono vale come festivo nel calcolo dei termini.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .formStyle(.grouped)
        }
    }

    private var prova: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Provate tutto subito").font(.system(size: 26, weight: .bold, design: .serif))
            Text("Ricerca delle sentenze e verifica degli atti fanno parte di Lex Pro. Con la dimostrazione le provate su un archivio di esempio, senza abbonamento.")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $demo) {
                    VStack(alignment: .leading) {
                        Text("Attiva la dimostrazione di Lex Pro").font(.headline)
                        Text("Equivale a inserire la chiave DEMO.").font(.callout).foregroundStyle(.secondary)
                    }
                }
                .disabled(account.attivo && !account.dimostrativo)
                Toggle(isOn: $esempi) {
                    VStack(alignment: .leading) {
                        Text("Aggiungi pratiche e scadenze di esempio").font(.headline)
                        Text("Tre pratiche e cinque scadenze, da cancellare quando volete.").font(.callout).foregroundStyle(.secondary)
                    }
                }
                .disabled(!pratiche.isEmpty)
            }
            .toggleStyle(.checkbox)
            .padding(16)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            Label("Premete ⌘K in qualsiasi momento per cercare ovunque.", systemImage: "command")
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    private func inizia() {
        if demo && !account.attivo { account.attivaDimostrazione() }
        if esempi && pratiche.isEmpty { DatiDiEsempio.carica(in: contesto) }
        navigazione.sezione = .oggi
        chiudi()
    }
}
