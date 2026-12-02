import SwiftUI
import LexCore

struct RicercaSentenzeView: View {
    @Environment(AccountLexPro.self) private var account
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.openURL) private var apriURL

    @State private var ricerca = ""
    @State private var fonte = ""
    @State private var risultati: [Pronuncia] = []
    @State private var selezione: Pronuncia.ID?
    @State private var cercando = false
    @State private var errore: String?
    @State private var cercato = false
    @State private var nota: String?

    private static let suggerimenti = ["danno non patrimoniale", "responsabilità medica", "onere della prova",
                                       "interesse legittimo", "danni punitivi", "danno biologico"]

    var body: some View {
        Group {
            if let cliente = account.cliente {
                contenuto(cliente)
            } else {
                ServeLexProView(funzione: "Ricerca sentenze",
                                descrizione: "Cercate tra le pronunce ufficiali con Lex Pro. Inserite la chiave ricevuta con l'abbonamento.")
            }
        }
        .navigationTitle("Sentenze")
        .onAppear(perform: cercaRichiesta)
        .onChange(of: navigazione.sentenzaDaCercare) { cercaRichiesta() }
    }

    private func contenuto(_ cliente: ClienteLexPro) -> some View {
        VStack(spacing: 0) {
            BannerDimostrazione()
            HStack(spacing: 10) {
                TextField("Es. danno non patrimoniale perdita rapporto parentale", text: $ricerca)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await cerca(cliente) } }
                Picker("Fonte", selection: $fonte) {
                    Text("Tutte le fonti").tag("")
                    Text("Corte costituzionale").tag("corte_costituzionale")
                }
                .labelsHidden()
                .frame(width: 190)
                Button("Cerca") { Task { await cerca(cliente) } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(ricerca.trimmingCharacters(in: .whitespaces).isEmpty || cercando)
            }
            .padding(12)
            Divider()

            if cercando {
                ProgressView("Ricerca nelle fonti ufficiali…").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errore {
                ContentUnavailableView("Ricerca non riuscita", systemImage: "exclamationmark.triangle",
                                       description: Text(errore))
            } else if risultati.isEmpty {
                ContentUnavailableView {
                    Label(cercato ? "Nessun risultato" : "Cercate una pronuncia", systemImage: "text.magnifyingglass")
                } description: {
                    Text(cercato
                         ? "Provate con parole diverse o più generiche."
                         : "Lex Pro cerca solo nelle fonti ufficiali e vi porta al testo integrale.")
                } actions: {
                    suggerimentiView(cliente)
                }
            } else {
                if let nota {
                    Text(nota)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                    Divider()
                }
                HSplitView {
                    List(risultati, selection: $selezione) { p in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(p.estremi).font(.headline)
                            Text("\(p.organo) · \(p.data)").font(.caption).foregroundStyle(.secondary)
                            if let estratto = p.estratto {
                                Text(evidenzia(estratto)).font(.callout).lineLimit(3)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .frame(minWidth: 340, idealWidth: 420)

                    dettaglio
                        .frame(minWidth: 380, maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    private func suggerimentiView(_ cliente: ClienteLexPro) -> some View {
        VStack(spacing: 8) {
            Text("Provate con:").font(.callout).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                ForEach(Self.suggerimenti.prefix(3), id: \.self) { s in chip(s, cliente) }
            }
            HStack(spacing: 6) {
                ForEach(Self.suggerimenti.suffix(3), id: \.self) { s in chip(s, cliente) }
            }
        }
    }

    private func chip(_ testo: String, _ cliente: ClienteLexPro) -> some View {
        Button(testo) {
            ricerca = testo
            Task { await cerca(cliente) }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
    }

    @ViewBuilder
    private var dettaglio: some View {
        if let p = risultati.first(where: { $0.id == selezione }), let url = URL(string: p.url) {
            VStack(spacing: 0) {
                HStack {
                    Text(p.estremi).font(.headline).lineLimit(1)
                    Spacer()
                    Button("Copia citazione") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString("\(p.organo), \(p.estremi), \(p.data)", forType: .string)
                    }
                    Button("Apri nel browser") { apriURL(url) }
                }
                .padding(10)
                Divider()
                PaginaWeb(url: url)
            }
        } else {
            ContentUnavailableView("Scegliete una pronuncia", systemImage: "doc.text",
                                   description: Text("Leggete sempre il testo integrale prima di citarla."))
        }
    }

    private func cercaRichiesta() {
        guard let q = navigazione.sentenzaDaCercare else { return }
        navigazione.sentenzaDaCercare = nil
        ricerca = q
        if let cliente = account.cliente { Task { await cerca(cliente) } }
    }

    private func cerca(_ cliente: ClienteLexPro) async {
        let testo = ricerca.trimmingCharacters(in: .whitespaces)
        guard !testo.isEmpty else { return }
        cercando = true
        errore = nil
        defer { cercando = false; cercato = true }
        do {
            let r = try await cliente.cercaArchivio(testo, fonte: fonte.isEmpty ? nil : fonte, limite: 30)
            risultati = r.risultati
            nota = r.nota
            selezione = r.risultati.first?.id
        } catch {
            risultati = []
            errore = error.localizedDescription
        }
    }

    /// Le parole trovate arrivano tra parentesi quadre: le mettiamo in grassetto.
    private func evidenzia(_ estratto: String) -> AttributedString {
        var risultato = AttributedString()
        var grassetto = false
        var pezzo = ""
        func chiudi() {
            var a = AttributedString(pezzo)
            if grassetto { a.inlinePresentationIntent = .stronglyEmphasized }
            risultato += a
            pezzo = ""
        }
        for ch in estratto {
            if ch == "[" { chiudi(); grassetto = true } else if ch == "]" { chiudi(); grassetto = false } else { pezzo.append(ch) }
        }
        chiudi()
        return risultato
    }
}
