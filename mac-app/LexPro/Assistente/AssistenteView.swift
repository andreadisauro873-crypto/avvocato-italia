import SwiftUI
import SwiftData
import PDFKit
import UniformTypeIdentifiers
import LexCore

/// Istruzioni fisse per l'assistente.
enum IstruzioniAssistente {
    static func sistema(studio: String, contesto: String) -> String {
        var s = """
        Sei l'assistente legale integrato in Lex Pro, un'app per avvocati italiani. Lavori per un avvocato \
        iscritto all'albo, che resta responsabile di ogni atto e lo rivede prima di usarlo.

        Come rispondere:
        - Scrivi sempre in italiano giuridico corretto, chiaro e senza giri di parole.
        - Diritto italiano vigente: indica gli articoli precisi (es. art. 163 c.p.c.) e segnala quando una \
        norma è stata modificata di recente (es. riforma Cartabia) o quando conviene controllare il testo vigente.
        - Non inventare mai sentenze, numeri di massima, date o estremi. Se citi un orientamento senza estremi \
        certi, scrivi "orientamento da verificare" e suggerisci di cercarlo nella sezione Sentenze di Lex Pro.
        - Quando calcoli un termine, mostra il conteggio e ricorda la sospensione feriale (1-31 agosto, legge 742/1969) e la proroga \
        al primo giorno seguente non festivo, anche quando il termine scade di sabato (art. 155 c.p.c.); suggerisci di confermarlo con Calcolo termini.
        - Nelle bozze di atti e lettere usa la struttura tipica dell'atto, lascia tra parentesi quadre i dati \
        mancanti, es. [data di notifica], e non aggiungere commenti dentro la bozza.
        - Se i documenti non bastano per rispondere, dillo e indica cosa manca.
        - Formattazione semplice: titoli brevi in grassetto, elenchi puntati, niente tabelle.
        """
        if !studio.isEmpty { s += "\n\nDati dello studio, da usare nelle intestazioni e nelle firme:\n" + studio }
        if !contesto.isEmpty { s += "\n\nPratica su cui si lavora:\n" + contesto }
        return s
    }

    static var datiStudio: String {
        DatiStudio.campi.compactMap { c in
            let v = DatiStudio.valore(c.chiave)
            return v.isEmpty ? nil : "- \(c.etichetta): \(v)"
        }.joined(separator: "\n")
    }

    static func contesto(_ p: Pratica, scadenze: [Scadenza], attivita: [Attivita]) -> String {
        var r = ["- Nome: \(p.nome)"]
        if !p.materia.isEmpty { r.append("- Materia: \(p.materia)") }
        if !p.cliente.isEmpty { r.append("- Cliente: \(p.cliente)") }
        if !p.controparte.isEmpty { r.append("- Controparte: \(p.controparte)") }
        if !p.ufficio.isEmpty { r.append("- Ufficio giudiziario: \(p.ufficio)") }
        if !p.numeroRG.isEmpty { r.append("- R.G.: \(p.numeroRG)") }
        if !p.note.isEmpty { r.append("- Note dell'avvocato: \(p.note)") }
        let proprie = scadenze.filter { $0.pratica == p.nome }
        if !proprie.isEmpty {
            r.append("- Scadenze:")
            r += proprie.map { "  - \($0.giorno.testo): \($0.titolo)\($0.completata ? " (fatta)" : "")" }
        }
        let lavori = attivita.filter { $0.pratica == p.nome }.prefix(15)
        if !lavori.isEmpty {
            r.append("- Ultime attività svolte:")
            r += lavori.map { "  - \(Giorno($0.data).testo): \($0.descrizione) (\(Attivita.durataTesto($0.durata)))" }
        }
        r.append("- Data di oggi: \(Giorno(.now).testo)")
        return r.joined(separator: "\n")
    }
}

/// Richieste pronte, per non dover scrivere il prompt.
struct AzioneRapida: Identifiable {
    let id: String
    let titolo: String
    let icona: String
    let testo: String
    var serveDocumento = false

    static let elenco: [AzioneRapida] = [
        AzioneRapida(id: "riassunto", titolo: "Riassumi", icona: "text.alignleft",
                     testo: "Riassumi i documenti allegati per un avvocato: parti, oggetto, domande e eccezioni, fatti rilevanti, date e termini. Chiudi con i punti che richiedono attenzione.",
                     serveDocumento: true),
        AzioneRapida(id: "termini", titolo: "Termini e scadenze", icona: "calendar.badge.exclamationmark",
                     testo: "Individua tutti i termini processuali o sostanziali che derivano dai documenti allegati e dalla pratica. Per ciascuno indica norma, dies a quo, calcolo e data di scadenza.",
                     serveDocumento: true),
        AzioneRapida(id: "difese", titolo: "Punti deboli e difese", icona: "shield.lefthalf.filled",
                     testo: "Analizza l'atto della controparte allegato: elenca i punti deboli in fatto e in diritto, le eccezioni (preliminari, di rito e di merito) che possiamo sollevare e le prove da chiedere.",
                     serveDocumento: true),
        AzioneRapida(id: "lettera", titolo: "Lettera al cliente", icona: "envelope",
                     testo: "Scrivi una lettera al cliente, in linguaggio semplice e senza tecnicismi, sullo stato della pratica, i prossimi passi e cosa gli chiediamo di fare."),
        AzioneRapida(id: "diffida", titolo: "Bozza di diffida", icona: "exclamationmark.bubble",
                     testo: "Prepara una bozza di diffida e messa in mora alla controparte, con richiesta di pagamento entro 15 giorni e riserva di agire in giudizio."),
        AzioneRapida(id: "atto", titolo: "Bozza di atto", icona: "doc.richtext",
                     testo: "Prepara la bozza dell'atto più adatto alla fase della pratica (dimmi prima quale scegli e perché), con intestazione, fatto, diritto e conclusioni."),
        AzioneRapida(id: "email", titolo: "Rispondi a una PEC", icona: "arrowshape.turn.up.left",
                     testo: "Scrivi una risposta formale alla comunicazione allegata, cortese ma ferma, tutelando la posizione del nostro cliente.",
                     serveDocumento: true),
    ]
}

struct AssistenteView: View {
    @Environment(Navigazione.self) private var navigazione
    @Query(filter: #Predicate<Pratica> { !$0.archiviata }, sort: \Pratica.nome) private var pratiche: [Pratica]
    @Query(sort: \Scadenza.data) private var scadenze: [Scadenza]
    @Query(sort: \Attivita.data, order: .reverse) private var attivita: [Attivita]
    @AppStorage("assistente.profondita") private var profondita = ClaudeAPI.Profondita.medium.rawValue

    @State private var pratica = ""
    @State private var conversazione: [ClaudeAPI.Messaggio] = []
    @State private var allegati: [ClaudeAPI.Allegato] = []
    @State private var domanda = ""
    @State private var inCorso = false
    @State private var errore: String?
    @State private var avviso: String?
    @State private var sopra = false
    @State private var scegliFile = false
    @State private var lavoro: Task<Void, Never>?
    @State private var chiave = Portachiavi.leggi(Portachiavi.assistente) ?? ""

    var body: some View {
        VStack(spacing: 0) {
            barraContesto
            Divider()
            if conversazione.isEmpty {
                accoglienza
            } else {
                elencoMessaggi
            }
            Divider()
            compositore
        }
        .navigationTitle("Assistente")
        .toolbar {
            ToolbarItemGroup {
                Picker("Profondità", selection: $profondita) {
                    ForEach(ClaudeAPI.Profondita.allCases) { Text($0.nome).tag($0.rawValue) }
                }
                .help("Quanto deve ragionare l'assistente prima di rispondere")
                Button {
                    lavoro?.cancel()
                    conversazione = []
                    allegati = []
                    errore = nil
                    avviso = nil
                } label: { Label("Nuova conversazione", systemImage: "square.and.pencil") }
                .disabled(conversazione.isEmpty && allegati.isEmpty)
            }
        }
        .onAppear(perform: prendiRichieste)
        .onChange(of: navigazione.praticaPerAssistente) { prendiRichieste() }
        .onChange(of: navigazione.fileperAssistente) { prendiRichieste() }
        .onReceive(NotificationCenter.default.publisher(for: .chiaveAssistenteCambiata)) { _ in
            chiave = Portachiavi.leggi(Portachiavi.assistente) ?? ""
        }
        .fileImporter(isPresented: $scegliFile, allowedContentTypes: Self.tipi, allowsMultipleSelection: true) { esito in
            if case .success(let urls) = esito { urls.forEach(aggiungi) }
        }
        .dropDestination(for: URL.self) { urls, _ in
            urls.forEach(aggiungi)
            return !urls.isEmpty
        } isTargeted: { sopra = $0 }
        .overlay {
            if sopra {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [8]))
                    .background(Color.accentColor.opacity(0.06))
                    .overlay(Label("Rilasciate qui i documenti", systemImage: "doc.badge.plus").font(.title2))
                    .padding(8)
                    .allowsHitTesting(false)
            }
        }
    }

    // MARK: Parti

    private var barraContesto: some View {
        HStack(spacing: 12) {
            Image(systemName: "folder").foregroundStyle(.secondary)
            Picker("Pratica", selection: $pratica) {
                Text("Nessuna pratica").tag("")
                ForEach(pratiche) { Text($0.nome).tag($0.nome) }
            }
            .frame(maxWidth: 320)
            Spacer()
            if chiave.isEmpty {
                Label("Modalità prova: risposte di esempio", systemImage: "sparkles")
                    .font(.callout).foregroundStyle(.orange)
                SettingsLink { Text("Inserisci la chiave…") }
            } else {
                Label("Claude · collegato", systemImage: "checkmark.circle.fill")
                    .font(.callout).foregroundStyle(.green)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var accoglienza: some View {
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 40))
                        .foregroundStyle(LinearGradient(colors: [.accentColor, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Text("Come posso aiutarvi?").font(.system(size: 26, weight: .bold, design: .serif))
                    Text("Scegliete una pratica, trascinate qui atti e documenti, e chiedete un riassunto, una bozza o un parere.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
                    ForEach(AzioneRapida.elenco) { a in
                        Button { usa(a) } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Image(systemName: a.icona).font(.title2).foregroundStyle(Color.accentColor)
                                Text(a.titolo).font(.headline)
                                Text(a.serveDocumento ? "Allegate un documento" : "Dalla pratica scelta")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
                            .padding(12)
                            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: 760)
                Label("I documenti e le domande vengono inviati ad Anthropic (Claude) solo quando premete Invia, con la vostra chiave. Secondo i termini dell'API, Anthropic non li usa per addestrare i modelli. Il resto dell'archivio rimane su questo Mac.",
                      systemImage: "lock.shield")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 620)
            }
            .padding(32)
            .frame(maxWidth: .infinity)
        }
    }

    private var elencoMessaggi: some View {
        ScrollViewReader { lettore in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(conversazione.enumerated()), id: \.offset) { i, m in
                        Fumetto(messaggio: m, inScrittura: inCorso && i == conversazione.count - 1)
                            .id(i)
                    }
                    if let avviso {
                        Label(avviso, systemImage: "info.circle").font(.callout).foregroundStyle(.orange)
                    }
                    if let errore {
                        Label(errore, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                    }
                    Color.clear.frame(height: 1).id("fondo")
                }
                .padding(20)
                .frame(maxWidth: 860)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: conversazione.last?.testo) { lettore.scrollTo("fondo", anchor: .bottom) }
        }
    }

    private var compositore: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !allegati.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(allegati) { a in
                            HStack(spacing: 4) {
                                Image(systemName: a.pdf != nil ? "doc.richtext" : "doc.text")
                                Text(a.nome).lineLimit(1)
                                Text(ByteCountFormatter.string(fromByteCount: Int64(a.dimensione), countStyle: .file))
                                    .foregroundStyle(.secondary)
                                Button { allegati.removeAll { $0.id == a.id } } label: { Image(systemName: "xmark.circle.fill") }
                                    .buttonStyle(.plain).foregroundStyle(.secondary)
                            }
                            .font(.caption)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.accentColor.opacity(0.12), in: Capsule())
                        }
                    }
                }
            }
            HStack(alignment: .bottom, spacing: 10) {
                Button { scegliFile = true } label: { Image(systemName: "paperclip").font(.title3) }
                    .buttonStyle(.borderless)
                    .help("Allega PDF, Word, RTF, XML o testo")
                TextField("Scrivete una domanda o una richiesta…", text: $domanda, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...8)
                    .font(.body)
                    .padding(10)
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10))
                    .onSubmit(invia)
                if inCorso {
                    Button { lavoro?.cancel() } label: { Image(systemName: "stop.circle.fill").font(.title) }
                        .buttonStyle(.borderless)
                        .help("Interrompi")
                } else {
                    Button(action: invia) { Image(systemName: "arrow.up.circle.fill").font(.title) }
                        .buttonStyle(.borderless)
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(domanda.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && allegati.isEmpty)
                        .help("Invia (⌘↩)")
                }
            }
        }
        .padding(12)
    }

    // MARK: Azioni

    static let tipi: [UTType] = LetturaDocumenti.tipiAccettati + [.xml, .data]

    private func prendiRichieste() {
        if let p = navigazione.praticaPerAssistente {
            pratica = p
            navigazione.praticaPerAssistente = nil
        }
        if !navigazione.fileperAssistente.isEmpty {
            navigazione.fileperAssistente.forEach(aggiungi)
            navigazione.fileperAssistente = []
        }
    }

    private func aggiungi(_ url: URL) {
        let accesso = url.startAccessingSecurityScopedResource()
        defer { if accesso { url.stopAccessingSecurityScopedResource() } }
        let nome = url.lastPathComponent
        guard !allegati.contains(where: { $0.nome == nome }) else { return }
        let est = url.pathExtension.lowercased()
        // Atti firmati: si invia il documento contenuto nella busta.
        if ["p7m", "tsd", "m7m"].contains(est), let dati = try? Data(contentsOf: url) {
            let r = VerificaFirme.verifica(dati, nome: nome)
            aggiungi(dati: r.documento, nome: r.nomeDocumento)
            return
        }
        guard let dati = try? Data(contentsOf: url) else {
            errore = "Non riesco ad aprire \(nome)."
            return
        }
        if est == "pdf" || est == "xml" || est == "txt" {
            aggiungi(dati: dati, nome: nome)
        } else if let testo = try? LetturaDocumenti.testo(di: url) {
            allegati.append(.init(nome: nome, testo: testo))
        } else {
            errore = "Non riesco a leggere il testo di \(nome)."
        }
    }

    private func aggiungi(dati: Data, nome: String) {
        if dati.starts(with: Array("%PDF".utf8)) {
            if dati.count > 30_000_000 {
                errore = "\(nome) supera i 30 MB: dividetelo prima di allegarlo."
                return
            }
            allegati.append(.init(nome: nome, pdf: dati))
        } else {
            allegati.append(.init(nome: nome, testo: String(decoding: dati, as: UTF8.self)))
        }
    }

    private func usa(_ a: AzioneRapida) {
        domanda = a.testo
        if a.serveDocumento && allegati.isEmpty {
            scegliFile = true
        }
    }

    private func invia() {
        let testo = domanda.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !inCorso, !testo.isEmpty || !allegati.isEmpty else { return }
        errore = nil
        avviso = nil
        conversazione.append(.init(ruolo: .user, testo: testo.isEmpty ? "Esamina i documenti allegati." : testo, allegati: allegati))
        domanda = ""
        allegati = []
        let storia = conversazione
        conversazione.append(.init(ruolo: .assistant, testo: ""))
        inCorso = true

        let contesto = pratiche.first { $0.nome == pratica }
            .map { IstruzioniAssistente.contesto($0, scadenze: scadenze, attivita: attivita) } ?? ""
        let sistema = IstruzioniAssistente.sistema(studio: IstruzioniAssistente.datiStudio, contesto: contesto)
        let livello = ClaudeAPI.Profondita(rawValue: profondita) ?? .medium
        let chiaveUsata = chiave

        lavoro = Task { @MainActor in
            defer { inCorso = false }
            if chiaveUsata.isEmpty {
                await rispostaDiProva(per: storia.last!)
                return
            }
            do {
                for try await evento in ClaudeAPI.invia(chiave: chiaveUsata, sistema: sistema, messaggi: storia, profondita: livello) {
                    switch evento {
                    case .testo(let t): conversazione[conversazione.count - 1].testo += t
                    case .fine(.troncata): avviso = "La risposta è stata interrotta perché troppo lunga: chiedete \"continua\"."
                    case .fine(.rifiutata): avviso = ClaudeAPI.Errore.rifiuto.errorDescription
                    case .fine(.completa): break
                    }
                }
            } catch is CancellationError {
                avviso = "Risposta interrotta."
            } catch let e as URLError where e.code == .cancelled {
                avviso = "Risposta interrotta."
            } catch {
                errore = error.localizedDescription
            }
            if conversazione.last?.testo.isEmpty == true { conversazione.removeLast() }
        }
    }

    /// Senza chiave, mostra come funziona con una risposta preparata.
    private func rispostaDiProva(per m: ClaudeAPI.Messaggio) async {
        let nomi = m.allegati.map(\.nome).joined(separator: ", ")
        let testo = """
        **Risposta di esempio (modalità prova)**

        Con la chiave API inserita, qui leggereste la risposta di Claude\(nomi.isEmpty ? "" : " sui documenti \(nomi)")\(pratica.isEmpty ? "" : " per la pratica \(pratica)").

        Per esempio, chiedendo un riassunto di una comparsa di risposta otterreste:
        • **Parti e oggetto**: chi agisce, contro chi e per cosa.
        • **Eccezioni**: preliminari di rito, di merito, prescrizione e decadenze.
        • **Termini**: le scadenze che ne derivano, con norma e calcolo.
        • **Da fare**: i punti che richiedono la vostra attenzione.

        Per attivarlo: Impostazioni › Assistente › incollate la chiave creata su console.anthropic.com.
        """
        for parola in testo.split(separator: " ", omittingEmptySubsequences: false) {
            if Task.isCancelled { return }
            conversazione[conversazione.count - 1].testo += parola + " "
            try? await Task.sleep(for: .milliseconds(18))
        }
    }
}

/// Un messaggio della conversazione.
struct Fumetto: View {
    let messaggio: ClaudeAPI.Messaggio
    let inScrittura: Bool
    @State private var copiato = false

    var body: some View {
        if messaggio.ruolo == .user {
            VStack(alignment: .trailing, spacing: 6) {
                if !messaggio.allegati.isEmpty {
                    Label(messaggio.allegati.map(\.nome).joined(separator: ", "), systemImage: "paperclip")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text(messaggio.testo)
                    .textSelection(.enabled)
                    .padding(12)
                    .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, 80)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles").foregroundStyle(Color.accentColor)
                    Text("Assistente").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    if inScrittura { ProgressView().controlSize(.small) }
                }
                if messaggio.testo.isEmpty && inScrittura {
                    Text("Sto leggendo e ragionando…").foregroundStyle(.secondary).italic()
                } else {
                    Text(Self.formattato(messaggio.testo))
                        .textSelection(.enabled)
                        .lineSpacing(3)
                }
                if !inScrittura && !messaggio.testo.isEmpty {
                    HStack {
                        Button(copiato ? "Copiato" : "Copia", systemImage: "doc.on.doc") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(Self.semplice(messaggio.testo), forType: .string)
                            copiato = true
                        }
                        Button("Salva per Word…", systemImage: "square.and.arrow.down") {
                            EsportaRTF.salva(Self.semplice(messaggio.testo), nome: "Bozza")
                        }
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                }
                Text("Testo generato dall'AI: rivedetelo prima di usarlo.")
                    .font(.caption2).foregroundStyle(.tertiary)
                    .opacity(inScrittura ? 0 : 1)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    static func formattato(_ testo: String) -> AttributedString {
        let pulito = testo.replacingOccurrences(of: "\n#### ", with: "\n")
            .replacingOccurrences(of: "\n### ", with: "\n")
            .replacingOccurrences(of: "\n## ", with: "\n")
            .replacingOccurrences(of: "\n# ", with: "\n")
        let opzioni = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: pulito, options: opzioni)) ?? AttributedString(testo)
    }

    /// Testo senza simboli di formattazione, per Word e appunti.
    static func semplice(_ testo: String) -> String {
        String(formattato(testo).characters)
    }
}

/// Salvataggio in RTF, che Word apre direttamente.
enum EsportaRTF {
    @MainActor
    static func salva(_ testo: String, nome: String) {
        let pannello = NSSavePanel()
        pannello.allowedContentTypes = [.rtf]
        pannello.nameFieldStringValue = nome + ".rtf"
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

extension Notification.Name {
    static let chiaveAssistenteCambiata = Notification.Name("chiaveAssistenteCambiata")
}
