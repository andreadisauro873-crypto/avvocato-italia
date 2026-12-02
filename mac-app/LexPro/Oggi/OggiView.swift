import SwiftUI
import SwiftData
import LexCore

/// Pagina iniziale: cosa scade, un termine al volo, una norma al volo.
struct OggiView: View {
    @Environment(\.modelContext) private var contesto
    @Environment(Navigazione.self) private var navigazione
    @Environment(AccountLexPro.self) private var account
    @Environment(\.openURL) private var apriURL
    @AppStorage(Impostazioni.chiavePatrono) private var patrono = ""
    @AppStorage(Impostazioni.chiaveNome) private var nome = ""

    @Query(filter: #Predicate<Scadenza> { !$0.completata }, sort: \Scadenza.data) private var aperte: [Scadenza]
    @Query(filter: #Predicate<Pratica> { !$0.archiviata }) private var pratiche: [Pratica]

    @State private var idTermine = TerminePredefinito.elenco[0].id
    @State private var dataTermine = Date.now
    @State private var salvato = false
    @State private var norma = ""

    private var oggi: Giorno { Giorno(.now) }
    private var scadute: [Scadenza] { aperte.filter { $0.giorniMancanti < 0 } }
    private var settimana: [Scadenza] { aperte.filter { (0...7).contains($0.giorniMancanti) } }
    private var prossime: [Scadenza] { Array(aperte.filter { $0.giorniMancanti >= 0 }.prefix(6)) }

    @State private var domandaRapida = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                intestazione
                assistenteCard
                contatori
                HStack(alignment: .top, spacing: 18) {
                    scadenzeCard
                        .frame(maxWidth: .infinity)
                    VStack(spacing: 18) {
                        termineCard
                        normaCard
                    }
                    .frame(width: 340)
                }
                scorciatoie
            }
            .padding(28)
            .frame(maxWidth: 1100, alignment: .leading)
        }
        .navigationTitle("Oggi")
        .toolbar {
            ToolbarItem {
                Button {
                    navigazione.praticaPerNuovaScadenza = ""
                    navigazione.mostraNuovaScadenza = true
                } label: {
                    Label("Nuova scadenza", systemImage: "plus")
                }
            }
        }
    }

    // MARK: Parti

    private var assistenteCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles").font(.title3).foregroundStyle(Color.accentColor)
            TextField("Chiedete qualcosa all'assistente: un termine, una norma, una bozza…", text: $domandaRapida)
                .textFieldStyle(.plain)
                .font(.title3)
                .onSubmit(chiedi)
            Button("Riepiloga la settimana") {
                let elenco = (scadute + settimana).map { "- \($0.giorno.testo): \($0.titolo)\($0.pratica.isEmpty ? "" : " (\($0.pratica))")" }
                let testo = elenco.isEmpty ? "Nessuna scadenza aperta nei prossimi 7 giorni." : elenco.joined(separator: "\n")
                navigazione.chiediAssistente(
                    testo: testo, nome: "Scadenze della settimana",
                    domanda: "Ecco le mie scadenze aperte e quelle dei prossimi 7 giorni. Mettile in ordine di priorità, dimmi cosa preparare per ciascuna e segnala quelle già passate da sistemare.",
                    subito: true)
            }
        }
        .padding(14)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
    }

    private func chiedi() {
        let d = domandaRapida.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !d.isEmpty else { return }
        domandaRapida = ""
        navigazione.chiediAssistente(testo: "", nome: "", domanda: d, subito: true)
    }

    private var intestazione: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(oggi.testoEsteso.capitalizzata)
                .font(.callout.weight(.semibold))
                .foregroundStyle(Color.accentColor)
            Text(saluto)
                .font(.system(size: 30, weight: .bold, design: .serif))
            Text(riassunto)
                .font(.title3)
                .foregroundStyle(.secondary)
        }
    }

    private var saluto: String {
        let ora = Calendar.current.component(.hour, from: .now)
        let base = ora < 13 ? "Buongiorno" : (ora < 18 ? "Buon pomeriggio" : "Buonasera")
        let n = nome.trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? base : "\(base), \(n)"
    }

    private var riassunto: String {
        if aperte.isEmpty { return "Nessuna scadenza aperta. Calcolate un termine per iniziare." }
        var parti: [String] = []
        if !scadute.isEmpty { parti.append(scadute.count == 1 ? "1 scadenza passata da chiudere" : "\(scadute.count) scadenze passate da chiudere") }
        let oggiN = aperte.filter { $0.giorniMancanti == 0 }.count
        if oggiN > 0 { parti.append(oggiN == 1 ? "1 scade oggi" : "\(oggiN) scadono oggi") }
        parti.append(settimana.count == 1 ? "1 nei prossimi 7 giorni" : "\(settimana.count) nei prossimi 7 giorni")
        return parti.joined(separator: " · ")
    }

    private var contatori: some View {
        HStack(spacing: 12) {
            contatore("\(settimana.count)", "in scadenza questa settimana", "exclamationmark.circle", .orange) {
                navigazione.sezione = .scadenze
            }
            contatore("\(aperte.count)", "scadenze aperte", "checklist", .accentColor) {
                navigazione.sezione = .scadenze
            }
            contatore("\(pratiche.count)", "pratiche in corso", "folder", .teal) {
                navigazione.sezione = .pratiche
            }
            contatore(account.attivo ? (account.dimostrativo ? "Demo" : "Attivo") : "Prova",
                      "Lex Pro", "checkmark.seal", .purple) {
                navigazione.sezione = .sentenze
            }
        }
    }

    private func contatore(_ valore: String, _ etichetta: String, _ icona: String, _ colore: Color,
                           azione: @escaping () -> Void) -> some View {
        Button(action: azione) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icona).font(.title3).foregroundStyle(colore)
                Text(valore).font(.system(size: 26, weight: .bold)).monospacedDigit()
                Text(etichetta).font(.callout).foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colore.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    private var scadenzeCard: some View {
        Riquadro(titolo: "Prossime scadenze", icona: "calendar") {
            if !scadute.isEmpty {
                Label("\(scadute.count) passate e non segnate come fatte", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .font(.callout)
                    .onTapGesture { navigazione.sezione = .scadenze }
            }
            if prossime.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Niente in arrivo.").foregroundStyle(.secondary)
                    HStack {
                        Button("Calcola un termine") { navigazione.sezione = .termini }
                        if pratiche.isEmpty {
                            Button("Carica dati di esempio") { DatiDiEsempio.carica(in: contesto) }
                        }
                    }
                }
            } else {
                ForEach(prossime) { s in
                    RigaOggi(scadenza: s)
                    if s.id != prossime.last?.id { Divider() }
                }
                Button("Tutte le scadenze →") { navigazione.sezione = .scadenze }
                    .buttonStyle(.link)
            }
        }
    }

    private var termineCard: some View {
        let predefinito = TerminePredefinito.elenco.first { $0.id == idTermine } ?? TerminePredefinito.elenco[0]
        let risultato = CalcolatoreTermini(calendario: Impostazioni.calendario(patrono: patrono))
            .calcola(predefinito.termine, da: Giorno(dataTermine))
        return Riquadro(titolo: "Termine al volo", icona: "calendar.badge.clock") {
            Picker("Atto", selection: $idTermine) {
                ForEach(TerminePredefinito.elenco) { Text($0.nome).tag($0.id) }
            }
            .labelsHidden()
            DatePicker(predefinito.evento, selection: $dataTermine, displayedComponents: .date)
                .datePickerStyle(.field)
                .font(.callout)
            VStack(alignment: .leading, spacing: 2) {
                Text("Ultimo giorno utile").font(.caption).foregroundStyle(.secondary)
                Text(risultato.scadenza.testoEsteso.capitalizzata)
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .contentTransition(.numericText())
                    .animation(.snappy, value: risultato.scadenza)
            }
            HStack {
                Button(salvato ? "Salvata ✓" : "Salva nello scadenzario") {
                    let s = Scadenza(titolo: predefinito.nome, data: risultato.scadenza.data(),
                                     note: risultato.passaggi.joined(separator: "\n"))
                    contesto.insert(s)
                    Task { await Promemoria.programmaNotifiche(s) }
                    salvato = true
                }
                .disabled(salvato)
                Button("Dettagli") { navigazione.sezione = .termini }
                    .buttonStyle(.link)
            }
        }
        .onChange(of: idTermine) { salvato = false }
        .onChange(of: dataTermine) { salvato = false }
    }

    private var normaCard: some View {
        let riferimento = Normattiva.interpreta(norma)
        return Riquadro(titolo: "Norma al volo", icona: "book.closed") {
            TextField("Es. art. 2059 c.c.", text: $norma)
                .textFieldStyle(.roundedBorder)
                .onSubmit { if let r = riferimento { apriURL(r.url) } }
            if let r = riferimento {
                Text(r.titolo).font(.callout.weight(.semibold))
                HStack {
                    Button("Apri qui") {
                        navigazione.normaDaAprire = norma
                        navigazione.sezione = .norme
                    }
                    Button("Nel browser") { apriURL(r.url) }
                }
            } else {
                Text("Articolo e codice, per esempio \"art. 155 c.p.c.\".").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var scorciatoie: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
            ForEach(Sezione.allCases.filter { $0 != .oggi }) { s in
                Button {
                    navigazione.sezione = s
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: s.icona)
                            .font(.title2)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.titolo).font(.headline)
                            Text(s.descrizione).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                        if let tasto = s.scorciatoia {
                            Text("⌘\(String(tasto.character))").font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10))
                    .contentShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Riga compatta di una scadenza nella pagina Oggi.
private struct RigaOggi: View {
    @Environment(Navigazione.self) private var navigazione
    @Bindable var scadenza: Scadenza

    var body: some View {
        HStack(spacing: 12) {
            Toggle("Fatta", isOn: Binding(get: { scadenza.completata }, set: { nuovo in
                withAnimation {
                    scadenza.completata = nuovo
                    if nuovo { Promemoria.cancellaNotifiche(per: scadenza) }
                }
            }))
            .toggleStyle(.checkbox)
            .labelsHidden()
            VStack(alignment: .leading, spacing: 2) {
                Text(scadenza.titolo).font(.body.weight(.medium))
                if !scadenza.pratica.isEmpty {
                    Button(scadenza.pratica) {
                        navigazione.praticaDaAprire = scadenza.pratica
                        navigazione.sezione = .pratiche
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
            }
            Spacer()
            Text(scadenza.descrizioneDistanza)
                .font(.callout.weight(.semibold))
                .foregroundStyle(scadenza.giorniMancanti <= 2 ? Color.red : (scadenza.isUrgente ? Color.orange : Color.secondary))
            Text(scadenza.giorno.testo)
                .font(.callout)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
    }
}

/// Riquadro con titolo usato nelle pagine dell'app.
struct Riquadro<Contenuto: View>: View {
    let titolo: String
    let icona: String
    @ViewBuilder let contenuto: Contenuto

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(titolo, systemImage: icona).font(.headline)
            contenuto
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.secondary.opacity(0.15)))
    }
}
