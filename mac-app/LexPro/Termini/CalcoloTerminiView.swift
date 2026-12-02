import SwiftUI
import SwiftData
import LexCore

struct CalcoloTerminiView: View {
    @Environment(\.modelContext) private var contesto
    @Environment(Navigazione.self) private var navigazione
    @AppStorage(Impostazioni.chiavePatrono) private var patrono = ""

    @State private var idPredefinito = TerminePredefinito.elenco[0].id
    @State private var dataEvento = Date.now
    @State private var durata = 30
    @State private var unita = UnitaTermine.giorni
    @State private var direzione = DirezioneTermine.aDecorrere
    @State private var sospensione = true
    @State private var pratica = ""
    @State private var messaggio: String?

    private static let personalizzato = "personalizzato"

    private var predefinito: TerminePredefinito? {
        TerminePredefinito.elenco.first { $0.id == idPredefinito }
    }

    private var termine: Termine {
        predefinito?.termine
            ?? Termine(durata: max(1, durata), unita: unita, direzione: direzione, sospensioneFeriale: sospensione)
    }

    private var risultato: RisultatoTermine {
        CalcolatoreTermini(calendario: Impostazioni.calendario(patrono: patrono))
            .calcola(termine, da: Giorno(dataEvento))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Form {
                Section {
                    Picker("Atto", selection: $idPredefinito) {
                        ForEach(TerminePredefinito.elenco) { p in
                            Text("\(p.nome) (\(p.riferimento))").tag(p.id)
                        }
                        Divider()
                        Text("Termine personalizzato").tag(Self.personalizzato)
                    }
                    if let p = predefinito, let nota = p.nota {
                        Text(nota).font(.callout).foregroundStyle(.secondary)
                    }
                }
                Section {
                    DatePicker(predefinito?.evento ?? "Data di partenza", selection: $dataEvento, displayedComponents: .date)
                        .datePickerStyle(.field)
                    if predefinito == nil {
                        Stepper(value: $durata, in: 1...3650) {
                            LabeledContent("Durata") {
                                TextField("Durata", value: $durata, format: .number)
                                    .frame(width: 64)
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                        Picker("Unità", selection: $unita) {
                            Text("Giorni").tag(UnitaTermine.giorni)
                            Text("Mesi").tag(UnitaTermine.mesi)
                            Text("Anni").tag(UnitaTermine.anni)
                        }
                        Picker("Direzione", selection: $direzione) {
                            Text("Dopo l'evento").tag(DirezioneTermine.aDecorrere)
                            Text("Prima dell'evento (a ritroso)").tag(DirezioneTermine.aRitroso)
                        }
                        Toggle("Sospensione feriale (1–31 agosto)", isOn: $sospensione)
                    } else {
                        LabeledContent("Sospensione feriale", value: termine.sospensioneFeriale ? "Si applica" : "Non si applica")
                    }
                    LabeledContent("Patrono", value: patrono.isEmpty ? "Nessuno (Impostazioni)" : patrono)
                }
                Section("Salva") {
                    TextField("Pratica (facoltativo)", text: $pratica, prompt: Text("Es. Rossi c. Bianchi"))
                    HStack {
                        Button("Salva nello scadenzario", action: salva)
                            .keyboardShortcut("s", modifiers: .command)
                            .buttonStyle(.borderedProminent)
                        if let messaggio {
                            Text(messaggio).font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    Button {
                        let r = risultato
                        let testo = (r.passaggi + r.avvertenze.map { "Avvertenza: " + $0 }).joined(separator: "\n")
                        navigazione.chiediAssistente(
                            testo: testo, nome: "Calcolo del termine",
                            domanda: "Controlla il calcolo del termine allegato: la norma applicabile, se nel mio caso vale davvero la sospensione feriale, eventuali regole speciali del rito e se la scadenza è corretta.",
                            pratica: pratica, subito: true)
                    } label: { Label("Fai controllare all'assistente", systemImage: "sparkles") }
                }
            }
            .formStyle(.grouped)
            .frame(minWidth: 380, idealWidth: 440, maxWidth: 520)

            Divider()

            RisultatoTermineView(risultato: risultato)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .navigationTitle("Calcolo termini")
        .onChange(of: idPredefinito) { messaggio = nil }
        .onChange(of: dataEvento) { messaggio = nil }
    }

    private func salva() {
        let r = risultato
        let nome = predefinito?.nome ?? "Termine di \(termine.durata) \(termine.unita.rawValue)"
        let scadenza = Scadenza(
            titolo: nome,
            pratica: pratica.trimmingCharacters(in: .whitespaces),
            data: r.scadenza.data(),
            note: r.passaggi.joined(separator: "\n"))
        contesto.insert(scadenza)
        Task { await Promemoria.programmaNotifiche(scadenza) }
        messaggio = "Salvata: \(r.scadenza.testo)"
    }
}

struct RisultatoTermineView: View {
    let risultato: RisultatoTermine

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ULTIMO GIORNO UTILE")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                    Text(risultato.scadenza.testoEsteso.capitalizzata)
                        .font(.system(size: 30, weight: .semibold, design: .serif))
                        .textSelection(.enabled)
                    let mancano = Giorno(.now).giorni(fino: risultato.scadenza)
                    if mancano >= 0 {
                        Text(mancano == 0 ? "È oggi" : "Tra \(mancano) giorni")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 10) {
                    Text("Come ci arriva Lex").font(.headline)
                    ForEach(Array(risultato.passaggi.enumerated()), id: \.offset) { i, passo in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(i + 1).").monospacedDigit().foregroundStyle(.secondary)
                            Text(passo)
                        }
                    }
                }
                .textSelection(.enabled)

                ForEach(risultato.avvertenze, id: \.self) { avvertenza in
                    Label(avvertenza, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }

                Text("Calcolo indicativo: verificate sempre le regole speciali del vostro rito e le eventuali sospensioni straordinarie.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(28)
        }
    }
}

extension String {
    var capitalizzata: String {
        guard let primo = first else { return self }
        return primo.uppercased() + dropFirst()
    }
}
