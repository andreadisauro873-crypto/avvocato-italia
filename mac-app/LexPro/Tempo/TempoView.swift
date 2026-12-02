import SwiftUI
import SwiftData
import Charts
import LexCore

/// Cronometro, registro delle attività e preavvisi di parcella.
struct TempoView: View {
    @Environment(\.modelContext) private var contesto
    @Environment(Cronometro.self) private var cronometro
    @AppStorage("tariffaOraria") private var tariffa = 150.0
    @Query(sort: \Attivita.data, order: .reverse) private var attivita: [Attivita]
    @Query(filter: #Predicate<Pratica> { !$0.archiviata }, sort: \Pratica.nome) private var pratiche: [Pratica]

    @State private var filtroPratica = ""
    @State private var soloDaFatturare = true
    @State private var parcellaPer: String?
    @State private var aggiungiAMano = false

    private var visibili: [Attivita] {
        attivita.filter { (filtroPratica.isEmpty || $0.pratica == filtroPratica) && (!soloDaFatturare || !$0.fatturata) }
    }

    var body: some View {
        VStack(spacing: 0) {
            pannelloCronometro
                .padding(16)
            Divider()
            HStack(alignment: .top, spacing: 0) {
                registro
                    .frame(maxWidth: .infinity)
                Divider()
                riepilogo
                    .frame(width: 320)
            }
        }
        .navigationTitle("Tempo e parcelle")
        .sheet(item: Binding(get: { parcellaPer.map(Identificato.init) }, set: { parcellaPer = $0?.valore })) { p in
            PreavvisoParcellaView(pratica: p.valore)
        }
        .sheet(isPresented: $aggiungiAMano) {
            NuovaAttivitaView(tariffa: tariffa)
        }
    }

    // MARK: Cronometro

    private var pannelloCronometro: some View {
        @Bindable var cronometro = cronometro
        return HStack(spacing: 16) {
            TimelineView(.periodic(from: .now, by: 1)) { contesto in
                Text(Attivita.durataTesto(cronometro.trascorso(al: contesto.date)) + String(format: ":%02d", Int(cronometro.trascorso(al: contesto.date)) % 60))
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(cronometro.attivo ? Color.accentColor : Color.primary)
                    .frame(minWidth: 170, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Picker("Pratica", selection: $cronometro.pratica) {
                        Text("Scegliete la pratica").tag("")
                        ForEach(pratiche) { Text($0.nome).tag($0.nome) }
                    }
                    .frame(maxWidth: 300)
                    TextField("Cosa state facendo? Es. studio del fascicolo", text: $cronometro.descrizione)
                        .textFieldStyle(.roundedBorder)
                }
                HStack {
                    if cronometro.attivo {
                        Button { cronometro.pausa() } label: { Label("Pausa", systemImage: "pause.fill") }
                    } else {
                        Button { cronometro.avvia() } label: { Label(cronometro.trascorso() > 0 ? "Riprendi" : "Avvia", systemImage: "play.fill") }
                            .buttonStyle(.borderedProminent)
                            .keyboardShortcut("t", modifiers: [.command, .option])
                    }
                    Button { registra() } label: { Label("Ferma e registra", systemImage: "stop.fill") }
                        .disabled(cronometro.trascorso() < 1)
                    Spacer()
                    LabeledContent("Tariffa oraria") {
                        TextField("€/ora", value: $tariffa, format: .number)
                            .frame(width: 70)
                            .multilineTextAlignment(.trailing)
                        Text("€")
                    }
                    .frame(width: 200)
                    Button { aggiungiAMano = true } label: { Label("Attività a mano", systemImage: "plus") }
                }
            }
        }
        .padding(14)
        .background(Color.accentColor.opacity(cronometro.attivo ? 0.1 : 0.04), in: RoundedRectangle(cornerRadius: 12))
    }

    private func registra() {
        let secondi = cronometro.ferma()
        guard secondi >= 1 else { return }
        let a = Attivita(pratica: cronometro.pratica, descrizione: cronometro.descrizione.isEmpty ? "Attività" : cronometro.descrizione,
                         durata: max(secondi, 60), tariffa: tariffa)
        contesto.insert(a)
        cronometro.descrizione = ""
    }

    // MARK: Registro

    private var registro: some View {
        VStack(spacing: 0) {
            HStack {
                Picker("Pratica", selection: $filtroPratica) {
                    Text("Tutte le pratiche").tag("")
                    ForEach(Array(Set(attivita.map(\.pratica))).sorted(), id: \.self) { Text($0.isEmpty ? "Senza pratica" : $0).tag($0) }
                }
                .frame(maxWidth: 280)
                Toggle("Solo da fatturare", isOn: $soloDaFatturare)
                Spacer()
            }
            .padding(10)
            if visibili.isEmpty {
                ContentUnavailableView("Nessuna attività", systemImage: "stopwatch",
                                       description: Text("Avviate il cronometro mentre lavorate: a fine giornata il tempo è già registrato, pratica per pratica."))
            } else {
                Table(visibili) {
                    TableColumn("Data") { a in Text(Giorno(a.data).testo).monospacedDigit() }
                        .width(90)
                    TableColumn("Pratica") { a in Text(a.pratica.isEmpty ? "—" : a.pratica) }
                    TableColumn("Attività") { a in Text(a.descrizione) }
                    TableColumn("Ore") { a in Text(Attivita.durataTesto(a.durata)).monospacedDigit() }
                        .width(55)
                    TableColumn("Importo") { a in Text(Decimal(a.importo).euro).monospacedDigit() }
                        .width(90)
                    TableColumn("Fatturata") { a in
                        Toggle("", isOn: Binding(get: { a.fatturata }, set: { a.fatturata = $0 })).labelsHidden()
                    }
                    .width(70)
                }
                .contextMenu(forSelectionType: Attivita.ID.self) { ids in
                    Button("Elimina", role: .destructive) {
                        attivita.filter { ids.contains($0.id) }.forEach(contesto.delete)
                    }
                }
            }
        }
    }

    // MARK: Riepilogo

    private struct Totale: Identifiable {
        let pratica: String
        let ore: Double
        let importo: Double
        var id: String { pratica }
    }

    private var totali: [Totale] {
        Dictionary(grouping: attivita.filter { !$0.fatturata }, by: \.pratica).map { p, voci in
            Totale(pratica: p, ore: voci.reduce(0) { $0 + $1.ore }, importo: voci.reduce(0) { $0 + $1.importo })
        }
        .sorted { $0.importo > $1.importo }
    }

    private var riepilogo: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Da fatturare").font(.headline)
                let t = totali
                Text(Decimal(t.reduce(0) { $0 + $1.importo }).euro)
                    .font(.system(size: 30, weight: .semibold, design: .serif))
                Text("\(Attivita.durataTesto(t.reduce(0) { $0 + $1.ore } * 3600)) ore non ancora fatturate")
                    .foregroundStyle(.secondary)
                if !t.isEmpty {
                    Chart(t.prefix(6)) { r in
                        BarMark(x: .value("Ore", r.ore), y: .value("Pratica", r.pratica.isEmpty ? "Senza pratica" : r.pratica))
                            .foregroundStyle(Color.accentColor.gradient)
                            .annotation(position: .trailing) {
                                Text(String(format: "%.1f h", r.ore)).font(.caption2).foregroundStyle(.secondary)
                            }
                    }
                    .chartXAxis(.hidden)
                    .frame(height: CGFloat(min(t.count, 6)) * 34 + 10)
                }
                ForEach(t) { r in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(r.pratica.isEmpty ? "Senza pratica" : r.pratica).font(.callout.weight(.medium))
                            Text(Decimal(r.importo).euro).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Preavviso") { parcellaPer = r.pratica }
                            .controlSize(.small)
                    }
                }
            }
            .padding(16)
        }
    }
}

/// Avvolge una stringa per usarla con `.sheet(item:)`.
struct Identificato: Identifiable {
    let valore: String
    var id: String { valore }
}

struct NuovaAttivitaView: View {
    @Environment(\.modelContext) private var contesto
    @Environment(\.dismiss) private var chiudi
    @Query(filter: #Predicate<Pratica> { !$0.archiviata }, sort: \Pratica.nome) private var pratiche: [Pratica]
    let tariffa: Double

    @State private var pratica = ""
    @State private var descrizione = ""
    @State private var data = Date.now
    @State private var minuti = 60
    @State private var tariffaScelta: Double = 0

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Picker("Pratica", selection: $pratica) {
                    Text("Nessuna").tag("")
                    ForEach(pratiche) { Text($0.nome).tag($0.nome) }
                }
                TextField("Attività", text: $descrizione, prompt: Text("Es. udienza di comparizione"))
                DatePicker("Data", selection: $data, displayedComponents: .date)
                Stepper("Durata: \(Attivita.durataTesto(Double(minuti * 60))) ore", value: $minuti, in: 6...1440, step: 6)
                TextField("Tariffa oraria (€)", value: $tariffaScelta, format: .number)
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Annulla", role: .cancel) { chiudi() }.keyboardShortcut(.cancelAction)
                Button("Aggiungi") {
                    contesto.insert(Attivita(pratica: pratica, descrizione: descrizione.isEmpty ? "Attività" : descrizione,
                                             data: data, durata: Double(minuti * 60), tariffa: tariffaScelta))
                    chiudi()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 460)
        .onAppear { tariffaScelta = tariffa }
    }
}

/// Preavviso di parcella per le attività non fatturate di una pratica.
struct PreavvisoParcellaView: View {
    @Environment(\.dismiss) private var chiudi
    @Query private var attivita: [Attivita]
    @AppStorage(Impostazioni.chiaveNome) private var nome = ""
    let pratica: String

    @State private var speseEsenti: Decimal = 0
    @State private var ritenuta = true

    private var voci: [Attivita] { attivita.filter { $0.pratica == pratica && !$0.fatturata }.sorted { $0.data < $1.data } }

    private var parcella: CompensiForensi.Parcella {
        let compenso = voci.reduce(Decimal(0)) { $0 + Decimal($1.importo) }
        return CompensiForensi.parcella(.init(compenso: compenso, speseEsenti: speseEsenti, ritenuta: ritenuta))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Preavviso di parcella").font(.system(size: 24, weight: .bold, design: .serif))
                    Text("Pratica: \(pratica.isEmpty ? "senza pratica" : pratica)").foregroundStyle(.secondary)
                    ForEach(voci) { a in
                        HStack {
                            Text(Giorno(a.data).testo).monospacedDigit().frame(width: 90, alignment: .leading)
                            Text(a.descrizione)
                            Spacer()
                            Text(Attivita.durataTesto(a.durata)).monospacedDigit()
                            Text(Decimal(a.importo).euro).monospacedDigit().frame(width: 100, alignment: .trailing)
                        }
                        .font(.callout)
                    }
                    Divider()
                    HStack {
                        Text("Spese esenti (art. 15 d.P.R. 633/1972)")
                        Spacer()
                        TextField("0", value: $speseEsenti, format: .number).frame(width: 100).multilineTextAlignment(.trailing)
                    }
                    Toggle("Il cliente è sostituto d'imposta (ritenuta del 20%)", isOn: $ritenuta)
                    ProspettoParcella(p: parcella)
                }
                .padding(24)
            }
            Divider()
            HStack {
                Button("Copia testo") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(testo, forType: .string)
                }
                Spacer()
                Button("Chiudi") { chiudi() }.keyboardShortcut(.cancelAction)
                Button("Segna come fatturate") {
                    voci.forEach { $0.fatturata = true }
                    chiudi()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 620, height: 600)
    }

    private var testo: String {
        var r = ["PREAVVISO DI PARCELLA", nome.isEmpty ? "" : nome, "Pratica: \(pratica)", ""]
        for a in voci {
            r.append("\(Giorno(a.data).testo)  \(a.descrizione)  \(Attivita.durataTesto(a.durata)) h  \(Decimal(a.importo).euro)")
        }
        r.append("")
        r.append(contentsOf: ProspettoParcella.righe(parcella).map { "\($0.0): \($0.1.euro)" })
        return r.joined(separator: "\n")
    }
}

struct ProspettoParcella: View {
    let p: CompensiForensi.Parcella

    static func righe(_ p: CompensiForensi.Parcella) -> [(String, Decimal)] {
        var r: [(String, Decimal)] = [
            ("Compenso", p.compenso),
            ("Rimborso spese generali 15%", p.speseGenerali),
            ("C.P.A. 4%", p.cassa),
            ("Imponibile", p.imponibile),
            ("IVA 22%", p.iva),
        ]
        if p.speseEsenti > 0 { r.append(("Spese esenti art. 15 d.P.R. 633/1972", p.speseEsenti)) }
        r.append(("Totale documento", p.totale))
        if p.ritenuta > 0 {
            r.append(("Ritenuta d'acconto 20%", -p.ritenuta))
            r.append(("Netto a pagare", p.netto))
        }
        return r
    }

    var body: some View {
        VStack(spacing: 6) {
            ForEach(Array(Self.righe(p).enumerated()), id: \.offset) { _, riga in
                HStack {
                    Text(riga.0)
                    Spacer()
                    Text(riga.1.euro).monospacedDigit()
                }
                .fontWeight(riga.0.hasPrefix("Totale") || riga.0.hasPrefix("Netto") ? .bold : .regular)
            }
        }
        .padding(14)
        .background(Color.accentColor.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
    }
}
