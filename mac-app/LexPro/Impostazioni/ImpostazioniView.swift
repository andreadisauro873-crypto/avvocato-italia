import SwiftUI
import LexCore

enum Impostazioni {
    static let chiavePatrono = "patrono"
    static let chiaveNome = "nomeAvvocato"

    static func calendario(patrono citta: String) -> CalendarioFestivo {
        CalendarioFestivo(patrono: Patrono.elenco.first { $0.citta == citta })
    }
}

struct ImpostazioniView: View {
    var body: some View {
        TabView {
            ImpostazioniGenerali()
                .tabItem { Label("Generali", systemImage: "gearshape") }
            ImpostazioniStudio()
                .tabItem { Label("Studio", systemImage: "building.columns") }
            ImpostazioniAssistente()
                .tabItem { Label("Assistente", systemImage: "sparkles") }
            ImpostazioniFirme()
                .tabItem { Label("Firme", systemImage: "signature") }
            ImpostazioniLexPro()
                .tabItem { Label("Lex Pro", systemImage: "checkmark.seal") }
        }
        .frame(width: 560)
    }
}

struct ImpostazioniGenerali: View {
    @AppStorage(Impostazioni.chiavePatrono) private var patrono = ""
    @AppStorage(Impostazioni.chiaveNome) private var nome = ""
    @Environment(\.modelContext) private var contesto
    @State private var esempiCaricati = false

    var body: some View {
        Form {
            TextField("Come vi chiamiamo", text: $nome, prompt: Text("Es. Avv. Rossi"))
            Divider()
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
            Text("Scadenze, pratiche e atti restano solo su questo Mac.")
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack {
                Button(esempiCaricati ? "Dati di esempio aggiunti" : "Aggiungi pratiche e scadenze di esempio") {
                    DatiDiEsempio.carica(in: contesto)
                    esempiCaricati = true
                }
                .disabled(esempiCaricati)
            }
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
            if account.dimostrativo {
                LabeledContent("Stato", value: "Dimostrazione")
                Text("Sentenze e Verifica funzionano con un piccolo archivio di esempio, senza internet. Quando avrete l'abbonamento, inserite qui la vostra chiave.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("Esci dalla dimostrazione") { account.esci() }
            } else if let chiave = account.chiave {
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
                Button("Prova con la chiave DEMO") {
                    account.attivaDimostrazione()
                    esito = "Dimostrazione attiva: aprite Sentenze o Verifica di un atto."
                }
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
