import SwiftUI
import UniformTypeIdentifiers
import LexCore

struct VerificaAttoView: View {
    @Environment(AccountLexPro.self) private var account
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.openURL) private var apriURL

    @State private var testo = ""
    @State private var nomeDocumento: String?
    @State private var esiti: [String: EsitoCitazione] = [:]
    @State private var verificando = false
    @State private var fatte = 0
    @State private var scegliFile = false
    @State private var errore: String?
    @State private var trascinamento = false

    private var citazioni: [Citazione] { EstrattoreCitazioni.estrai(da: testo) }

    var body: some View {
        VStack(spacing: 0) {
            BannerDimostrazione()
            HSplitView {
                documento
                    .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
                pannello
                    .frame(minWidth: 360, idealWidth: 420, maxWidth: 520, maxHeight: .infinity)
            }
        }
        .navigationTitle(nomeDocumento.map { "Verifica · \($0)" } ?? "Verifica di un atto")
        .toolbar {
            ToolbarItemGroup {
                Button {
                    scegliFile = true
                } label: {
                    Label("Apri un atto", systemImage: "doc.badge.plus")
                }
                .help("Apri un atto Word, PDF o RTF")
                if let cliente = account.cliente {
                    Button {
                        Task { await verifica(cliente) }
                    } label: {
                        Label("Verifica con Lex Pro", systemImage: "checkmark.seal")
                    }
                    .disabled(citazioni.isEmpty || verificando)
                }
            }
        }
        .fileImporter(isPresented: $scegliFile, allowedContentTypes: LetturaDocumenti.tipiAccettati) { esito in
            if case .success(let url) = esito { apri(url) }
        }
        .onChange(of: testo) { esiti = [:] }
    }

    // MARK: Documento

    private var documento: some View {
        ZStack {
            TextEditor(text: $testo)
                .font(.system(size: 14, design: .serif))
                .scrollContentBackground(.hidden)
                .padding(12)
            if testo.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "doc.text.magnifyingglass").font(.system(size: 40)).foregroundStyle(.secondary)
                    Text("Trascinate qui un atto (Word, PDF, RTF) o incollatene il testo").font(.headline)
                    Text("Il documento resta sul Mac: a Lex Pro vanno solo gli estremi delle citazioni.")
                        .font(.callout).foregroundStyle(.secondary)
                    HStack {
                        Button("Scegli un file…") { scegliFile = true }
                        Button("Prova con un atto di esempio") {
                            testo = ServizioDimostrativo.attoDiEsempio
                            nomeDocumento = "Atto di esempio"
                        }
                    }
                }
                .padding(40)
                .allowsHitTesting(true)
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
        .overlay {
            if trascinamento {
                RoundedRectangle(cornerRadius: 10).strokeBorder(Color.accentColor, lineWidth: 3).padding(6)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            apri(url)
            return true
        } isTargeted: { trascinamento = $0 }
        .alert("Documento", isPresented: Binding(get: { errore != nil }, set: { if !$0 { errore = nil } })) {
            Button("OK") { errore = nil }
        } message: {
            Text(errore ?? "")
        }
    }

    // MARK: Esito

    private var pannello: some View {
        let elenco = citazioni
        let valutati = elenco.compactMap { esiti[$0.id] }
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(elenco.isEmpty ? "Nessuna citazione" : "\(elenco.count) citazioni trovate")
                    .font(.title3.weight(.bold))
                Spacer()
                Button {
                    navigazione.chiediAssistente(
                        testo: testo, nome: nomeDocumento ?? "Atto",
                        domanda: "Rileggi l'atto allegato come farebbe un collega esperto: controlla che norme e precedenti citati siano pertinenti e aggiornati, segnala citazioni dubbie, errori di diritto, eccezioni non sollevate e passaggi poco chiari, e proponi le correzioni.")
                } label: { Label("Rileggi con l'assistente", systemImage: "sparkles") }
                .disabled(testo.isEmpty)
            }

            if !valutati.isEmpty {
                HStack(spacing: 8) {
                    contatore(valutati.filter { $0.stato == .corretta }.count, "corrette", .green)
                    contatore(valutati.filter { $0.stato == .daControllare }.count, "da controllare", .orange)
                    contatore(valutati.filter { $0.stato == .nonTrovata }.count, "non trovate", .red)
                    contatore(valutati.filter { $0.stato == .verificaManuale }.count, "a mano", .gray)
                }
            }

            if verificando {
                ProgressView(value: Double(fatte), total: Double(max(elenco.count, 1))) {
                    Text("Controllo \(fatte) di \(elenco.count)…")
                }
            } else if let cliente = account.cliente, valutati.isEmpty, !elenco.isEmpty {
                Button {
                    Task { await verifica(cliente) }
                } label: {
                    Label("Verifica le \(elenco.count) citazioni", systemImage: "checkmark.seal")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            } else if account.cliente == nil && !elenco.isEmpty {
                Label("Con Lex Pro ogni citazione viene confrontata con le fonti ufficiali.", systemImage: "lock.shield")
                    .font(.callout)
                SettingsLink { Text("Inserisci la chiave Lex Pro") }
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(ordinate(elenco)) { c in
                        RigaCitazione(citazione: c, esito: esiti[c.id]) { url in apriURL(url) }
                    }
                }
            }

            Text("Il controllo aiuta, non sostituisce la lettura delle fonti. Verificate sempre prima del deposito.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .padding(18)
    }

    private func contatore(_ n: Int, _ etichetta: String, _ colore: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(n)").font(.title2.weight(.bold)).monospacedDigit()
            Text(etichetta).font(.caption)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colore.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
    }

    /// Prima i problemi, poi il resto nell'ordine del testo.
    private func ordinate(_ elenco: [Citazione]) -> [Citazione] {
        func peso(_ c: Citazione) -> Int {
            switch esiti[c.id]?.stato {
            case .nonTrovata: return 0
            case .daControllare: return 1
            case .verificaManuale: return 2
            case .corretta: return 3
            case nil: return 2
            }
        }
        return elenco.enumerated()
            .sorted { (peso($0.element), $0.offset) < (peso($1.element), $1.offset) }
            .map(\.element)
    }

    // MARK: Azioni

    private func apri(_ url: URL) {
        do {
            testo = try LetturaDocumenti.testo(di: url)
            nomeDocumento = url.lastPathComponent
            esiti = [:]
        } catch {
            errore = error.localizedDescription
        }
    }

    private func verifica(_ cliente: ClienteLexPro) async {
        let elenco = citazioni
        verificando = true
        fatte = 0
        defer { verificando = false }
        let verificatore = VerificatoreAtto(cliente: cliente)
        for c in elenco {
            let e = await verificatore.verifica(c)
            esiti[c.id] = e
            fatte += 1
        }
    }
}

struct RigaCitazione: View {
    let citazione: Citazione
    let esito: EsitoCitazione?
    let apri: (URL) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: icona).foregroundStyle(colore)
                Text(citazione.titolo).font(.headline)
                Spacer()
                if let url = esito?.link ?? citazione.linkUfficiale {
                    Button("Fonte") { apri(url) }.buttonStyle(.link)
                }
            }
            Text(citazione.testo).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            if let esito {
                Text(esito.dettaglio).font(.callout)
            }
            ForEach(citazione.avvertenze, id: \.self) { a in
                Text(a).font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colore.opacity(esito == nil ? 0.05 : 0.10), in: RoundedRectangle(cornerRadius: 10))
    }

    private var colore: Color {
        switch esito?.stato {
        case .corretta: return .green
        case .daControllare: return .orange
        case .nonTrovata: return .red
        case .verificaManuale, nil: return .gray
        }
    }

    private var icona: String {
        switch esito?.stato {
        case .corretta: return "checkmark.circle.fill"
        case .daControllare: return "exclamationmark.triangle.fill"
        case .nonTrovata: return "xmark.octagon.fill"
        case .verificaManuale: return "hand.raised.fill"
        case nil: return "circle.dashed"
        }
    }
}
