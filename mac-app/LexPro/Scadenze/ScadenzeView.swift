import SwiftUI
import SwiftData
import LexCore

struct ScadenzeView: View {
    @Environment(\.modelContext) private var contesto
    @Environment(Navigazione.self) private var navigazione
    @Query(sort: \Scadenza.data) private var scadenze: [Scadenza]
    @State private var mostraCompletate = false
    @AppStorage("vistaScadenze") private var vista = "elenco"
    @State private var inModifica: Scadenza?
    @State private var errore: String?

    private var visibili: [Scadenza] {
        scadenze.filter { mostraCompletate || !$0.completata }
    }

    var body: some View {
        Group {
            if vista == "calendario" {
                CalendarioScadenzeView(scadenze: visibili) { inModifica = $0 }
            } else if visibili.isEmpty {
                ContentUnavailableView {
                    Label("Nessuna scadenza", systemImage: "checklist")
                } description: {
                    Text("Calcolate un termine e salvatelo, oppure aggiungete una scadenza a mano.")
                } actions: {
                    Button("Nuova scadenza") {
                        navigazione.praticaPerNuovaScadenza = ""
                        navigazione.mostraNuovaScadenza = true
                    }
                    Button("Carica dati di esempio") { DatiDiEsempio.carica(in: contesto) }
                }
            } else {
                List {
                    ForEach(visibili) { s in
                        RigaScadenza(scadenza: s)
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) { inModifica = s }
                            .contextMenu {
                                Button("Modifica…") { inModifica = s }
                                Button(s.completata ? "Segna da fare" : "Segna come fatta") { alterna(s) }
                                Button("Aggiungi al Calendario") { aggiungiAlCalendario(s) }
                                    .disabled(s.idEventoCalendario != nil)
                                Divider()
                                Button("Elimina", role: .destructive) { elimina(s) }
                            }
                    }
                    .onDelete { indici in indici.map { visibili[$0] }.forEach(elimina) }
                }
            }
        }
        .navigationTitle("Scadenze")
        .toolbar {
            ToolbarItemGroup {
                Picker("Vista", selection: $vista) {
                    Label("Elenco", systemImage: "list.bullet").tag("elenco")
                    Label("Calendario", systemImage: "calendar").tag("calendario")
                }
                .pickerStyle(.segmented)
                .help("Elenco o calendario")
                Toggle("Mostra completate", isOn: $mostraCompletate)
                Button {
                    navigazione.praticaPerNuovaScadenza = ""
                    navigazione.mostraNuovaScadenza = true
                } label: {
                    Label("Nuova scadenza", systemImage: "plus")
                }
                .help("Nuova scadenza (⇧⌘N)")
            }
        }
        .sheet(item: $inModifica) { s in
            ModificaScadenzaView(scadenza: s)
        }
        .alert("Calendario", isPresented: Binding(get: { errore != nil }, set: { if !$0 { errore = nil } })) {
            Button("OK") { errore = nil }
        } message: {
            Text(errore ?? "")
        }
    }

    private func alterna(_ s: Scadenza) {
        s.completata.toggle()
        if s.completata { Promemoria.cancellaNotifiche(per: s) } else { Task { await Promemoria.programmaNotifiche(s) } }
    }

    private func elimina(_ s: Scadenza) {
        Promemoria.cancellaNotifiche(per: s)
        contesto.delete(s)
    }

    private func aggiungiAlCalendario(_ s: Scadenza) {
        Task {
            do {
                s.idEventoCalendario = try await Promemoria.aggiungiAlCalendario(s)
            } catch {
                errore = error.localizedDescription
            }
        }
    }
}

struct RigaScadenza: View {
    @Bindable var scadenza: Scadenza

    var body: some View {
        HStack(spacing: 14) {
            Toggle("Fatta", isOn: $scadenza.completata)
                .toggleStyle(.checkbox)
                .labelsHidden()
            VStack(spacing: 0) {
                Text(Giorno.nomiMesiBrevi[scadenza.giorno.mese - 1])
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(scadenza.isUrgente ? Color.orange : Color.accentColor)
                Text("\(scadenza.giorno.giorno)")
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
            }
            .frame(width: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(scadenza.titolo).font(.headline).strikethrough(scadenza.completata)
                Text([scadenza.pratica, scadenza.descrizioneDistanza].filter { !$0.isEmpty }.joined(separator: " · "))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if scadenza.idEventoCalendario != nil {
                Image(systemName: "calendar").foregroundStyle(.secondary).help("Nel Calendario")
            }
            if scadenza.isUrgente {
                Text("Urgente")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(.orange.opacity(0.18), in: Capsule())
            }
        }
        .padding(.vertical, 6)
        .opacity(scadenza.completata ? 0.55 : 1)
    }
}

struct ModificaScadenzaView: View {
    @Environment(\.modelContext) private var contesto
    @Environment(\.dismiss) private var chiudi
    @Query(filter: #Predicate<Pratica> { !$0.archiviata }, sort: \Pratica.nome) private var pratiche: [Pratica]
    let scadenza: Scadenza?
    var praticaIniziale = ""
    var dataIniziale: Date? = nil

    @State private var titolo = ""
    @State private var pratica = ""
    @State private var data = Date.now
    @State private var note = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Form {
                TextField("Titolo", text: $titolo, prompt: Text("Es. Memoria integrativa"))
                HStack {
                    TextField("Pratica", text: $pratica, prompt: Text("Es. Rossi c. Bianchi"))
                    if !pratiche.isEmpty {
                        Menu {
                            ForEach(pratiche) { p in
                                Button(p.nome) { pratica = p.nome }
                            }
                        } label: {
                            Image(systemName: "folder")
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .help("Scegli una pratica")
                    }
                }
                DatePicker("Ultimo giorno utile", selection: $data, displayedComponents: .date)
                TextField("Note", text: $note, axis: .vertical)
                    .lineLimit(3...8)
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Annulla", role: .cancel) { chiudi() }
                    .keyboardShortcut(.cancelAction)
                Button(scadenza == nil ? "Aggiungi" : "Salva", action: salva)
                    .keyboardShortcut(.defaultAction)
                    .disabled(titolo.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding()
        }
        .frame(width: 480)
        .onAppear {
            guard let s = scadenza else {
                pratica = praticaIniziale
                if let dataIniziale { data = dataIniziale }
                return
            }
            titolo = s.titolo; pratica = s.pratica; data = s.data; note = s.note
        }
    }

    private func salva() {
        let giornoScelto = Giorno(data).data()
        let s: Scadenza
        if let esistente = scadenza {
            esistente.titolo = titolo
            esistente.pratica = pratica
            esistente.data = giornoScelto
            esistente.note = note
            s = esistente
        } else {
            s = Scadenza(titolo: titolo, pratica: pratica, data: giornoScelto, note: note)
            contesto.insert(s)
        }
        Task { await Promemoria.programmaNotifiche(s) }
        chiudi()
    }
}

extension Giorno {
    static let nomiMesiBrevi = ["GEN", "FEB", "MAR", "APR", "MAG", "GIU", "LUG", "AGO", "SET", "OTT", "NOV", "DIC"]
}
