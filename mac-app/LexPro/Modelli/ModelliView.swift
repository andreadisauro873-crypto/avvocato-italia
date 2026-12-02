import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import LexCore

/// Dati dello studio usati nei modelli, salvati nelle Impostazioni.
enum DatiStudio {
    static let campi: [(chiave: String, etichetta: String, esempio: String)] = [
        ("avvocato", "Nome e cognome", "Laura Bianchi"),
        ("cf_avvocato", "Codice fiscale", "BNCLRA85T50F205A"),
        ("foro", "Foro di iscrizione", "Milano"),
        ("pec_avvocato", "PEC", "laura.bianchi@milano.pecavvocati.it"),
        ("studio", "Indirizzo dello studio", "Via Roma 1, 20121 Milano"),
        ("luogo", "Città per le date", "Milano"),
    ]

    static func valore(_ chiave: String) -> String {
        UserDefaults.standard.string(forKey: "studio." + chiave) ?? ""
    }
}

struct ModelliView: View {
    @Environment(Navigazione.self) private var navigazione
    @Query(filter: #Predicate<Pratica> { !$0.archiviata }, sort: \Pratica.nome) private var pratiche: [Pratica]

    @State private var scelto = ModelloAtto.elenco[0].id
    @State private var pratica = ""
    @State private var valori: [String: String] = [:]
    @State private var testo = ""
    @State private var modificato = false
    @State private var copiato = false

    private var modello: ModelloAtto { ModelloAtto.elenco.first { $0.id == scelto } ?? ModelloAtto.elenco[0] }

    var body: some View {
        HSplitView {
            List(selection: $scelto) {
                ForEach(Array(Set(ModelloAtto.elenco.map(\.categoria))).sorted(), id: \.self) { categoria in
                    Section(categoria) {
                        ForEach(ModelloAtto.elenco.filter { $0.categoria == categoria }) { m in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.titolo).font(.headline)
                                Text(m.descrizione).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                            .padding(.vertical, 2)
                            .tag(m.id)
                        }
                    }
                }
            }
            .frame(minWidth: 230, idealWidth: 260, maxWidth: 320)

            Form {
                Section("Pratica") {
                    Picker("Compila dalla pratica", selection: $pratica) {
                        Text("Nessuna").tag("")
                        ForEach(pratiche) { Text($0.nome).tag($0.nome) }
                    }
                }
                Section("Campi") {
                    ForEach(modello.campi, id: \.self) { campo in
                        TextField(ModelloAtto.etichetta(campo), text: Binding(
                            get: { valori[campo] ?? "" },
                            set: { valori[campo] = $0; aggiorna() }))
                    }
                }
                Section {
                    Text("I dati dello studio si impostano una volta in Impostazioni › Studio.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .frame(minWidth: 300, idealWidth: 340, maxWidth: 420)

            VStack(spacing: 0) {
                HStack {
                    Text(modello.titolo).font(.headline)
                    if modificato { Text("modificato").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    Button(copiato ? "Copiato" : "Copia") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(testo, forType: .string)
                        copiato = true
                    }
                    Button {
                        navigazione.chiediAssistente(
                            testo: testo, nome: modello.titolo,
                            domanda: "Rivedi la bozza allegata (\(modello.titolo)): correggi forma e riferimenti normativi, adattala ai dati della pratica e restituiscimi il testo completo pronto da usare.",
                            pratica: pratica, subito: true)
                    } label: { Label("Migliora con l'assistente", systemImage: "sparkles") }
                    Button("Salva per Word…", action: salva)
                        .buttonStyle(.borderedProminent)
                }
                .padding(10)
                Divider()
                TextEditor(text: Binding(get: { testo }, set: { testo = $0; modificato = true }))
                    .font(.system(size: 14, design: .serif))
                    .scrollContentBackground(.hidden)
                    .padding(14)
                    .background(Color(nsColor: .textBackgroundColor))
            }
            .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle("Modelli di atti")
        .onAppear(perform: riempi)
        .onChange(of: scelto) { riempi() }
        .onChange(of: pratica) { riempi() }
    }

    private func riempi() {
        var v = valori
        for c in DatiStudio.campi where !DatiStudio.valore(c.chiave).isEmpty {
            v[c.chiave] = DatiStudio.valore(c.chiave)
        }
        v["data"] = Giorno(.now).testo
        if let p = pratiche.first(where: { $0.nome == pratica }) {
            v["cliente"] = p.cliente
            v["controparte"] = p.controparte
            v["ufficio"] = p.ufficio
            v["numero_rg"] = p.numeroRG
        }
        valori = v
        modificato = false
        copiato = false
        aggiorna()
    }

    private func aggiorna() {
        testo = modello.compila(valori)
        modificato = false
    }

    private func salva() {
        let pannello = NSSavePanel()
        pannello.allowedContentTypes = [.rtf]
        pannello.nameFieldStringValue = modello.titolo + (pratica.isEmpty ? "" : " - " + pratica) + ".rtf"
        guard pannello.runModal() == .OK, let url = pannello.url else { return }
        let paragrafo = NSMutableParagraphStyle()
        paragrafo.lineSpacing = 6
        paragrafo.paragraphSpacing = 8
        paragrafo.alignment = .justified
        let font = NSFont(name: "Times New Roman", size: 12) ?? NSFont.systemFont(ofSize: 12)
        let a = NSAttributedString(string: testo, attributes: [.font: font, .paragraphStyle: paragrafo])
        if let dati = try? a.data(from: NSRange(location: 0, length: a.length),
                                  documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]) {
            try? dati.write(to: url)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }
}
