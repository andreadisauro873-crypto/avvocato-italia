import SwiftUI
import LexCore

enum Impostazioni {
    static let chiavePatrono = "patrono"

    static func calendario(patrono citta: String) -> CalendarioFestivo {
        CalendarioFestivo(patrono: Patrono.elenco.first { $0.citta == citta })
    }
}

struct ImpostazioniView: View {
    var body: some View {
        TabView {
            ImpostazioniGenerali()
                .tabItem { Label("Generali", systemImage: "gearshape") }
            ImpostazioniLexPro()
                .tabItem { Label("Lex Pro", systemImage: "checkmark.seal") }
        }
        .frame(width: 500)
    }
}

struct ImpostazioniGenerali: View {
    @AppStorage(Impostazioni.chiavePatrono) private var patrono = ""

    var body: some View {
        Form {
            Picker("Santo patrono del foro", selection: $patrono) {
                Text("Nessuno").tag("")
                ForEach(Patrono.elenco) { p in
                    Text("\(p.citta) (\(p.giorno)/\(p.mese))").tag(p.citta)
                }
            }
            Text("Il giorno del patrono vale come festivo nel calcolo dei termini, per gli uffici di quella città.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Divider()
            Text("Scadenze e atti restano solo su questo Mac.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(24)
    }
}

struct ImpostazioniLexPro: View {
    @Environment(AccountLexPro.self) private var account
    @State private var nuovaChiave = ""
    @State private var esito: String?

    var body: some View {
        @Bindable var account = account
        Form {
            if let chiave = account.chiave {
                LabeledContent("Stato", value: "Attivo")
                LabeledContent("Chiave", value: String(chiave.prefix(12)) + "…")
                Button("Rimuovi la chiave da questo Mac", role: .destructive) { account.esci() }
            } else {
                SecureField("Chiave Lex Pro", text: $nuovaChiave, prompt: Text("lexpro_…"))
                HStack {
                    Button("Attiva") {
                        Task {
                            if await account.attiva(nuovaChiave) {
                                nuovaChiave = ""
                                esito = "Lex Pro è attivo."
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(nuovaChiave.isEmpty || account.verificando)
                    if account.verificando { ProgressView().controlSize(.small) }
                }
                if let errore = account.ultimoErrore {
                    Text(errore).font(.callout).foregroundStyle(.red)
                }
                Text("La chiave vi viene mostrata dopo l'acquisto sul sito di Lex Pro. Sul Mac resta nel Portachiavi.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            if let esito { Text(esito).font(.callout).foregroundStyle(.green) }
            Divider()
            TextField("Indirizzo del servizio", text: $account.indirizzo)
                .font(.system(.body, design: .monospaced))
            Text("Da cambiare solo se ve lo indichiamo noi.").font(.caption).foregroundStyle(.secondary)
        }
        .padding(24)
    }
}
