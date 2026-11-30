import SwiftUI
import SwiftData
import LexCore

/// Le pratiche dello studio, con le loro scadenze.
struct PraticheView: View {
    @Environment(\.modelContext) private var contesto
    @Environment(Navigazione.self) private var navigazione
    @Query(sort: \Pratica.nome) private var pratiche: [Pratica]
    @Query(filter: #Predicate<Scadenza> { !$0.completata }, sort: \Scadenza.data) private var aperte: [Scadenza]

    @State private var selezione: Pratica.ID?
    @State private var filtro = ""
    @State private var mostraArchiviate = false
    @State private var nuova = false

    private var visibili: [Pratica] {
        let f = filtro.trimmingCharacters(in: .whitespaces).lowercased()
        return pratiche.filter { p in
            (mostraArchiviate || !p.archiviata)
                && (f.isEmpty || [p.nome, p.cliente, p.controparte, p.ufficio, p.numeroRG, p.materia]
                    .contains { $0.lowercased().contains(f) })
        }
    }

    var body: some View {
        HSplitView {
            elenco
                .frame(minWidth: 280, idealWidth: 320, maxWidth: 420)
            Group {
                if let p = pratiche.first(where: { $0.id == selezione }) {
                    DettaglioPratica(pratica: p)
                        .id(p.id)
                } else {
                    ContentUnavailableView {
                        Label(pratiche.isEmpty ? "Nessuna pratica" : "Scegliete una pratica", systemImage: "folder")
                    } description: {
                        Text("Raccogliete qui cliente, controparte, ufficio giudiziario e numero di ruolo. Le scadenze della pratica compaiono da sole.")
                    } actions: {
                        Button("Nuova pratica") { nuova = true }
                            .buttonStyle(.borderedProminent)
                        if pratiche.isEmpty {
                            Button("Carica pratiche di esempio") { DatiDiEsempio.carica(in: contesto) }
                        }
                    }
                }
            }
            .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle("Pratiche")
        .toolbar {
            ToolbarItemGroup {
                Toggle("Archiviate", isOn: $mostraArchiviate)
                Button {
                    nuova = true
                } label: {
                    Label("Nuova pratica", systemImage: "folder.badge.plus")
                }
            }
        }
        .sheet(isPresented: $nuova) {
            ModificaPraticaView(pratica: nil) { creata in selezione = creata.id }
        }
        .onAppear(perform: apriRichiesta)
        .onChange(of: navigazione.praticaDaAprire) { apriRichiesta() }
    }

    private var elenco: some View {
        VStack(spacing: 0) {
            TextField("Cerca per nome, cliente, R.G.…", text: $filtro)
                .textFieldStyle(.roundedBorder)
                .padding(10)
            List(visibili, selection: $selezione) { p in
                let n = aperte.filter { $0.pratica == p.nome }
                HStack(spacing: 10) {
                    Text(p.iniziali.isEmpty ? "?" : p.iniziali)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(colore(p).gradient, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.nome).font(.headline).lineLimit(1)
                        Text([p.ufficio, p.numeroRG.isEmpty ? "" : "R.G. \(p.numeroRG)"].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    if let prossima = n.first {
                        Text(prossima.descrizioneDistanza)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(prossima.isUrgente ? Color.orange : Color.secondary)
                    }
                }
                .padding(.vertical, 3)
                .opacity(p.archiviata ? 0.5 : 1)
                .contextMenu {
                    Button(p.archiviata ? "Riapri" : "Archivia") { p.archiviata.toggle() }
                    Divider()
                    Button("Elimina", role: .destructive) { contesto.delete(p) }
                }
            }
        }
    }

    private func colore(_ p: Pratica) -> Color {
        let tavolozza: [Color] = [.blue, .teal, .indigo, .purple, .orange, .pink, .green, .brown]
        let somma = p.nome.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return tavolozza[somma % tavolozza.count]
    }

    private func apriRichiesta() {
        guard let nome = navigazione.praticaDaAprire else { return }
        navigazione.praticaDaAprire = nil
        if let p = pratiche.first(where: { $0.nome == nome }) {
            selezione = p.id
        } else {
            filtro = nome
        }
    }
}

/// Scheda di una pratica con le sue scadenze.
struct DettaglioPratica: View {
    @Environment(\.modelContext) private var contesto
    @Environment(Navigazione.self) private var navigazione
    @Bindable var pratica: Pratica
    @Query(sort: \Scadenza.data) private var scadenze: [Scadenza]
    @State private var modifica = false

    private var collegate: [Scadenza] { scadenze.filter { $0.pratica == pratica.nome } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        if !pratica.materia.isEmpty {
                            Text(pratica.materia.uppercased())
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.accentColor)
                        }
                        Text(pratica.nome).font(.system(size: 26, weight: .bold, design: .serif))
                    }
                    Spacer()
                    Button {
                        navigazione.praticaPerAssistente = pratica.nome
                        navigazione.sezione = .assistente
                    } label: {
                        Label("Chiedi all'assistente", systemImage: "sparkles")
                    }
                    Button("Modifica") { modifica = true }
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
                    campo("Cliente", pratica.cliente)
                    campo("Controparte", pratica.controparte)
                    campo("Ufficio giudiziario", pratica.ufficio)
                    campo("Numero di ruolo", pratica.numeroRG)
                    campo("Aperta il", Giorno(pratica.creataIl).testo)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10))

                if !pratica.note.isEmpty {
                    Text(pratica.note).textSelection(.enabled)
                }

                HStack {
                    Text("Scadenze").font(.title3.weight(.semibold))
                    Spacer()
                    Button {
                        navigazione.sezione = .termini
                    } label: {
                        Label("Calcola un termine", systemImage: "calendar.badge.clock")
                    }
                    Button {
                        navigazione.praticaPerNuovaScadenza = pratica.nome
                        navigazione.mostraNuovaScadenza = true
                    } label: {
                        Label("Nuova scadenza", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }

                if collegate.isEmpty {
                    Text("Nessuna scadenza per questa pratica.").foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(collegate) { s in
                            RigaScadenza(scadenza: s)
                                .padding(.horizontal, 10)
                            Divider()
                        }
                    }
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $modifica) {
            ModificaPraticaView(pratica: pratica) { _ in }
        }
    }

    @ViewBuilder
    private func campo(_ etichetta: String, _ valore: String) -> some View {
        if !valore.isEmpty {
            GridRow {
                Text(etichetta).foregroundStyle(.secondary)
                Text(valore).textSelection(.enabled)
            }
        }
    }
}

struct ModificaPraticaView: View {
    @Environment(\.modelContext) private var contesto
    @Environment(\.dismiss) private var chiudi
    @Query private var scadenze: [Scadenza]
    let pratica: Pratica?
    let fatto: (Pratica) -> Void

    @State private var nome = ""
    @State private var cliente = ""
    @State private var controparte = ""
    @State private var ufficio = ""
    @State private var numeroRG = ""
    @State private var materia = "Civile"
    @State private var note = ""

    var body: some View {
        VStack(spacing: 0) {
            Form {
                TextField("Nome della pratica", text: $nome, prompt: Text("Es. Rossi c. Bianchi"))
                Picker("Materia", selection: $materia) {
                    ForEach(Pratica.materie, id: \.self) { Text($0).tag($0) }
                }
                TextField("Cliente", text: $cliente)
                TextField("Controparte", text: $controparte)
                TextField("Ufficio giudiziario", text: $ufficio, prompt: Text("Es. Tribunale di Milano"))
                TextField("Numero di ruolo", text: $numeroRG, prompt: Text("Es. 12345/2026"))
                TextField("Note", text: $note, axis: .vertical).lineLimit(3...8)
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Annulla", role: .cancel) { chiudi() }
                    .keyboardShortcut(.cancelAction)
                Button(pratica == nil ? "Crea" : "Salva", action: salva)
                    .keyboardShortcut(.defaultAction)
                    .disabled(nome.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding()
        }
        .frame(width: 480)
        .onAppear {
            guard let p = pratica else { return }
            nome = p.nome; cliente = p.cliente; controparte = p.controparte
            ufficio = p.ufficio; numeroRG = p.numeroRG; materia = p.materia; note = p.note
        }
    }

    private func salva() {
        let nuovoNome = nome.trimmingCharacters(in: .whitespaces)
        let p: Pratica
        if let esistente = pratica {
            // Le scadenze seguono la pratica anche se cambia nome.
            if esistente.nome != nuovoNome {
                for s in scadenze where s.pratica == esistente.nome { s.pratica = nuovoNome }
            }
            p = esistente
        } else {
            p = Pratica(nome: nuovoNome)
            contesto.insert(p)
        }
        p.nome = nuovoNome
        p.cliente = cliente; p.controparte = controparte; p.ufficio = ufficio
        p.numeroRG = numeroRG; p.materia = materia; p.note = note
        fatto(p)
        chiudi()
    }
}
