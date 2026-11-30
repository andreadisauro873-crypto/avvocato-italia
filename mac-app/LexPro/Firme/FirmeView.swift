import SwiftUI
import PDFKit
import UniformTypeIdentifiers
import LexCore

/// Certificatori (autorità di certificazione) che l'utente considera affidabili, oltre a quelli del Mac.
enum Certificatori {
    static let chiave = "certificatoriFidati"

    static var elenco: [Data] {
        get { UserDefaults.standard.array(forKey: chiave) as? [Data] ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: chiave) }
    }

    /// Legge un certificato in DER o PEM.
    static func leggi(_ dati: Data) -> [Data] {
        let testo = String(decoding: dati, as: UTF8.self)
        guard testo.contains("-----BEGIN") else { return [dati] }
        return testo.components(separatedBy: "-----BEGIN CERTIFICATE-----").dropFirst().compactMap { blocco in
            let corpo = blocco.components(separatedBy: "-----END").first ?? ""
            return Data(base64Encoded: corpo.filter { !$0.isWhitespace })
        }
    }

    static func aggiungi(_ dati: Data) -> Int {
        let nuovi = leggi(dati).filter { !elenco.contains($0) }
        elenco += nuovi
        return nuovi.count
    }

    /// Certificatore di prova dei file di esempio.
    static var diProva: [Data] {
        guard let url = Bundle.main.url(forResource: "esempio-certificatore", withExtension: "pem"),
              let d = try? Data(contentsOf: url) else { return [] }
        return leggi(d)
    }
}

/// Un file aperto nella sezione Firme.
struct FileVerificato: Identifiable {
    let id = UUID()
    let rapporto: RapportoFirme
    let esempio: Bool
}

struct FirmeView: View {
    @State private var files: [FileVerificato] = []
    @State private var selezione: FileVerificato.ID?
    @State private var scegli = false
    @State private var trascinamento = false
    @State private var errore: String?

    var body: some View {
        HSplitView {
            elenco
                .frame(minWidth: 260, idealWidth: 300, maxWidth: 380)
            Group {
                if let f = files.first(where: { $0.id == selezione }) {
                    DettaglioFirme(file: f)
                        .id(f.id)
                } else {
                    accoglienza
                }
            }
            .frame(minWidth: 520, maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle("Firme digitali")
        .toolbar {
            ToolbarItem {
                Button { scegli = true } label: { Label("Apri file firmati", systemImage: "doc.badge.plus") }
            }
        }
        .fileImporter(isPresented: $scegli, allowedContentTypes: [.data], allowsMultipleSelection: true) { esito in
            if case .success(let urls) = esito { urls.forEach { apri($0) } }
        }
        .dropDestination(for: URL.self) { urls, _ in
            urls.forEach { apri($0) }
            return !urls.isEmpty
        } isTargeted: { trascinamento = $0 }
        .overlay {
            if trascinamento {
                RoundedRectangle(cornerRadius: 12).strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [8]))
                    .padding(8)
                    .allowsHitTesting(false)
            }
        }
        .alert("File", isPresented: Binding(get: { errore != nil }, set: { if !$0 { errore = nil } })) {
            Button("OK") { errore = nil }
        } message: { Text(errore ?? "") }
    }

    private var elenco: some View {
        VStack(spacing: 0) {
            if files.isEmpty {
                Text("Nessun file").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(files, selection: $selezione) { f in
                    HStack(spacing: 10) {
                        IconaStato(stato: f.rapporto.stato, firmato: f.rapporto.firmato)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(f.rapporto.nomeFile).font(.headline).lineLimit(1)
                            Text(sottotitolo(f.rapporto)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .padding(.vertical, 3)
                    .contextMenu {
                        Button("Togli dall'elenco") { files.removeAll { $0.id == f.id } }
                    }
                }
            }
            Divider()
            HStack {
                Button { scegli = true } label: { Label("Apri…", systemImage: "plus") }
                Spacer()
                if !files.isEmpty {
                    Button("Svuota") { files = []; selezione = nil }
                }
            }
            .buttonStyle(.borderless)
            .padding(8)
        }
    }

    private func sottotitolo(_ r: RapportoFirme) -> String {
        if !r.firmato && r.strati.isEmpty { return "Nessuna firma trovata" }
        let nomi = r.firme.compactMap { $0.certificato?.titolare }
        let chi = nomi.isEmpty ? "" : " · " + nomi.joined(separator: ", ")
        return (r.stato?.titolo ?? "Marca temporale") + chi
    }

    private var accoglienza: some View {
        VStack(spacing: 20) {
            Image(systemName: "signature")
                .font(.system(size: 54))
                .foregroundStyle(Color.accentColor)
            Text("Trascinate qui i file firmati").font(.title2.weight(.semibold))
            Text("File .p7m (anche con più firme o buste una dentro l'altra), PDF firmati, XML firmati, marche temporali .tsd, .m7m e .tsr. Lex controlla firma per firma e vi restituisce il documento originale pronto da aprire, stampare o depositare. Tutto resta su questo Mac.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 520)
            HStack {
                Button("Scegli i file…") { scegli = true }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                Button("Prova con i file di esempio") { caricaEsempi() }
                    .controlSize(.large)
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func apri(_ url: URL) {
        let accesso = url.startAccessingSecurityScopedResource()
        defer { if accesso { url.stopAccessingSecurityScopedResource() } }
        do {
            let dati = try Data(contentsOf: url)
            let r = VerificaFirme.verifica(dati, nome: url.lastPathComponent, certificatori: Certificatori.elenco)
            let f = FileVerificato(rapporto: r, esempio: false)
            withAnimation { files.append(f) }
            selezione = f.id
        } catch {
            errore = "Non riesco ad aprire \(url.lastPathComponent): \(error.localizedDescription)"
        }
    }

    private func caricaEsempi() {
        let nomi = ["esempio-atto.pdf.p7m", "esempio-comparsa-firmata.pdf", "esempio-atto.pdf.p7m.tsd",
                    "esempio-manomesso.pdf.p7m", "esempio-nota-iscrizione.xml"]
        let ancore = Certificatori.elenco + Certificatori.diProva
        for nome in nomi {
            guard let url = Bundle.main.url(forResource: nome, withExtension: nil),
                  let dati = try? Data(contentsOf: url) else { continue }
            let r = VerificaFirme.verifica(dati, nome: nome.replacingOccurrences(of: "esempio-", with: ""), certificatori: ancore)
            files.append(FileVerificato(rapporto: r, esempio: true))
        }
        selezione = files.first?.id
    }
}

struct IconaStato: View {
    let stato: StatoFirma?
    let firmato: Bool

    var body: some View {
        Image(systemName: simbolo)
            .font(.title2)
            .foregroundStyle(colore)
            .frame(width: 28)
    }

    private var simbolo: String {
        switch stato {
        case .valida?: return "checkmark.seal.fill"
        case .integra?: return "checkmark.shield.fill"
        case .nonVerificabile?: return "questionmark.circle.fill"
        case .nonValida?: return "xmark.octagon.fill"
        case nil: return firmato ? "clock.fill" : "doc"
        }
    }

    var colore: Color {
        switch stato {
        case .valida?: return .green
        case .integra?: return .teal
        case .nonVerificabile?: return .orange
        case .nonValida?: return .red
        case nil: return .secondary
        }
    }
}

// MARK: Dettaglio

struct DettaglioFirme: View {
    @Environment(Navigazione.self) private var navigazione
    let file: FileVerificato
    @State private var mostraDocumento = true
    @State private var copiato = false

    private var r: RapportoFirme { file.rapporto }

    var body: some View {
        HSplitView {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    intestazione
                    if file.esempio {
                        Label("File di esempio firmati con un certificatore di prova.", systemImage: "info.circle")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    ForEach(r.strati) { strato in
                        CardStrato(strato: strato, adesso: r.adesso)
                    }
                    if r.strati.isEmpty {
                        Text("Il file non contiene firme digitali né marche temporali riconosciute.")
                            .foregroundStyle(.secondary)
                    }
                    Text("Il controllo verifica integrità, certificato e marca temporale sul Mac. La revoca del certificato si controlla in rete: per un parere definitivo usate anche il verificatore del vostro certificatore.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(22)
            }
            .frame(minWidth: 380, idealWidth: 460)

            if mostraDocumento {
                AnteprimaDocumento(dati: r.documento, nome: r.nomeDocumento)
                    .frame(minWidth: 300, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Toggle(isOn: $mostraDocumento) { Label("Anteprima", systemImage: "sidebar.right") }
                Button { chiediAssistente() } label: { Label("Chiedi all'assistente", systemImage: "sparkles") }
                    .help("Allega il documento firmato a una domanda all'assistente")
                Button { apriDocumento() } label: { Label("Apri il documento", systemImage: "arrow.up.forward.app") }
                    .help("Apre \(r.nomeDocumento) con l'app predefinita")
                Button { salvaDocumento() } label: { Label("Salva il documento…", systemImage: "square.and.arrow.down") }
                    .help("Salva il documento senza buste di firma")
                Button { copiaRapporto() } label: { Label(copiato ? "Copiato" : "Copia rapporto", systemImage: "doc.on.clipboard") }
            }
        }
    }

    private var intestazione: some View {
        let stato = r.stato
        return HStack(alignment: .top, spacing: 14) {
            IconaStato(stato: stato, firmato: r.firmato).font(.largeTitle).scaleEffect(1.6).frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(stato?.titolo ?? (r.strati.isEmpty ? "Nessuna firma" : "Marca temporale"))
                    .font(.system(size: 24, weight: .bold, design: .serif))
                Text(r.nomeFile).font(.headline).foregroundStyle(.secondary)
                if let s = stato { Text(s.spiegazione).font(.callout) }
                if r.nomeDocumento != r.nomeFile {
                    Label("Documento contenuto: \(r.nomeDocumento) (\(ControlloDeposito.megabyte(r.documento.count)))",
                          systemImage: "doc.richtext")
                        .font(.callout)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IconaStato(stato: stato, firmato: r.firmato).colore.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }

    private func fileTemporaneo() throws -> URL {
        let cartella = FileManager.default.temporaryDirectory.appendingPathComponent("LexPro-documenti", isDirectory: true)
        try FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
        let url = cartella.appendingPathComponent(r.nomeDocumento)
        try r.documento.write(to: url)
        return url
    }

    private func chiediAssistente() {
        guard let url = try? fileTemporaneo() else { return }
        navigazione.fileperAssistente = [url]
        navigazione.sezione = .assistente
    }

    private func apriDocumento() {
        if let url = try? fileTemporaneo() { NSWorkspace.shared.open(url) }
    }

    private func salvaDocumento() {
        let pannello = NSSavePanel()
        pannello.nameFieldStringValue = r.nomeDocumento
        pannello.canCreateDirectories = true
        if pannello.runModal() == .OK, let url = pannello.url {
            try? r.documento.write(to: url)
        }
    }

    private func copiaRapporto() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(RapportoTestuale.testo(r), forType: .string)
        copiato = true
    }
}

/// Rapporto di verifica in testo semplice, da incollare in una mail o in un atto.
enum RapportoTestuale {
    static let formato: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.timeZone = TimeZone(identifier: "Europe/Rome")
        f.dateFormat = "d MMMM yyyy 'ore' HH:mm"
        return f
    }()

    static func data(_ d: Date?) -> String { d.map { formato.string(from: $0) } ?? "non indicata" }

    static func testo(_ r: RapportoFirme) -> String {
        var righe = ["RAPPORTO DI VERIFICA – \(r.nomeFile)",
                     "Verificato il \(data(r.adesso)) con Lex Pro",
                     "Esito: \(r.stato?.titolo ?? "nessuna firma")",
                     "Documento contenuto: \(r.nomeDocumento)", ""]
        for s in r.strati {
            righe.append("Busta \(s.id + 1): \(s.formato.rawValue)")
            for f in s.firme {
                let c = f.certificato
                righe.append("  Firmatario: \(c?.titolare ?? "sconosciuto")\(c?.codiceFiscale.map { " (C.F. \($0))" } ?? "")")
                righe.append("  Esito: \(f.stato(adesso: r.adesso).titolo)")
                righe.append("  Certificatore: \(c?.emittente ?? "sconosciuto")")
                righe.append("  Certificato valido dal \(data(c?.validoDal)) al \(data(c?.validoAl))\(c?.qualificato == true ? ", qualificato" : "")")
                righe.append("  Data dichiarata di firma: \(data(f.dataDichiarata))")
                if let m = f.marca { righe.append("  Marca temporale: \(data(m.data)) – \(m.ente ?? "")") }
                f.note.forEach { righe.append("  Nota: \($0)") }
            }
            for m in s.marche {
                righe.append("  Marca temporale del \(data(m.data)), ente \(m.ente ?? "sconosciuto"), \(m.corrisponde == true ? "corrisponde al documento" : m.corrisponde == false ? "NON corrisponde al documento" : "corrispondenza non controllata")")
            }
            s.avvisi.forEach { righe.append("  Attenzione: \($0)") }
            righe.append("")
        }
        return righe.joined(separator: "\n")
    }
}

// MARK: Strati e firme

struct CardStrato: View {
    let strato: StratoFirma
    let adesso: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(strato.formato.rawValue, systemImage: strato.formato == .pades ? "doc.richtext" : "envelope")
                    .font(.headline)
                Spacer()
                Text(strato.nomeFile).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            ForEach(strato.avvisi, id: \.self) { a in
                Label(a, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.callout)
            }
            ForEach(strato.firme) { f in
                CardFirma(firma: f, adesso: adesso)
            }
            ForEach(strato.marche) { m in
                CardMarca(marca: m)
            }
        }
        .padding(14)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct CardFirma: View {
    let firma: FirmaRilevata
    let adesso: Date
    @State private var dettagli = false

    var body: some View {
        let c = firma.certificato
        let stato = firma.stato(adesso: adesso)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                IconaStato(stato: stato, firmato: true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(c?.titolare ?? "Firmatario sconosciuto").font(.title3.weight(.semibold))
                    if let cf = c?.codiceFiscale { Text("C.F. \(cf)").font(.callout).textSelection(.enabled) }
                    if let o = c?.organizzazione { Text(o).font(.callout).foregroundStyle(.secondary) }
                }
                Spacer()
                Text(stato.titolo)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(IconaStato(stato: stato, firmato: true).colore.opacity(0.18), in: Capsule())
            }
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 5) {
                riga("Integrità", firma.integra == true ? "Il documento non è stato modificato" :
                        firma.integra == false ? "Il documento è stato modificato dopo la firma" : "Non controllata",
                     firma.integra == false ? .red : nil)
                riga("Certificato", validita(c), firma.certificatoValido(adesso: adesso) == false ? .red : nil)
                riga("Tipo", [c?.qualificato == true ? "qualificato" : nil,
                              c?.dispositivoSicuro == true ? "su dispositivo sicuro" : nil,
                              firma.cades ? "CAdES-BES" : nil,
                              c?.nonRipudio == true ? "non ripudio" : nil].compactMap { $0 }.joined(separator: ", "), nil)
                riga("Certificatore", (c?.emittente ?? "—") + (firma.certificatoreRiconosciuto == true ? " (riconosciuto)" : " (da confermare)"), nil)
                riga("Data dichiarata", RapportoTestuale.data(firma.dataDichiarata), nil)
                if let m = firma.marca {
                    riga("Marca temporale", "\(RapportoTestuale.data(m.data)) · \(m.ente ?? "")", m.integra == false ? .red : nil)
                }
            }
            .font(.callout)
            ForEach(firma.note, id: \.self) { n in
                Label(n, systemImage: "info.circle").font(.caption).foregroundStyle(.secondary)
            }
            DisclosureGroup("Dettagli tecnici", isExpanded: $dettagli) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Impronta: \(firma.algoritmoImpronta ?? "—")")
                    Text("Numero di serie: \(c?.numeroSerie ?? "—")")
                    if let org = c?.emittenteOrganizzazione { Text("Ente certificatore: \(org)") }
                    if let p = c?.paese { Text("Paese: \(p)") }
                }
                .font(.caption.monospaced())
                .textSelection(.enabled)
                .padding(.top, 4)
            }
            .font(.caption)
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
    }

    private func validita(_ c: CertificatoFirma?) -> String {
        guard let c else { return "Non trovato nella busta" }
        let periodo = "dal \(RapportoTestuale.data(c.validoDal)) al \(RapportoTestuale.data(c.validoAl))"
        let rif = firma.marca == nil ? "oggi" : "alla data della marca"
        return (firma.certificatoValido(adesso: adesso) == true ? "Valido \(rif), " : "NON valido \(rif), ") + periodo
    }

    @ViewBuilder
    private func riga(_ etichetta: String, _ valore: String, _ colore: Color?) -> some View {
        if !valore.isEmpty {
            GridRow {
                Text(etichetta).foregroundStyle(.secondary)
                Text(valore).foregroundStyle(colore ?? Color.primary).textSelection(.enabled)
            }
        }
    }
}

struct CardMarca: View {
    let marca: MarcaTemporale

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "clock.badge.checkmark.fill")
                .font(.title2)
                .foregroundStyle(marca.corrisponde == false || marca.integra == false ? Color.red : Color.blue)
            VStack(alignment: .leading, spacing: 3) {
                Text("Marca temporale del \(RapportoTestuale.data(marca.data))").font(.headline)
                Text("Ente: \(marca.ente ?? "sconosciuto")").font(.callout)
                Text(marca.corrisponde == true ? "Corrisponde al documento marcato." :
                        marca.corrisponde == false ? "NON corrisponde al documento marcato." :
                        "Corrispondenza non controllabile senza il documento.")
                    .font(.callout)
                    .foregroundStyle(marca.corrisponde == false ? Color.red : Color.secondary)
                if marca.integra == false {
                    Text("La firma dell'ente sulla marca non è valida.").font(.callout).foregroundStyle(.red)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: Anteprima

struct AnteprimaDocumento: View {
    let dati: Data
    let nome: String

    var body: some View {
        Group {
            if let pdf = PDFDocument(data: dati) {
                VistaPDF(documento: pdf)
            } else if let testo = testoLeggibile {
                ScrollView {
                    Text(testo).font(.system(.callout, design: .monospaced)).textSelection(.enabled).padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if let img = NSImage(data: dati) {
                Image(nsImage: img).resizable().scaledToFit().padding()
            } else {
                ContentUnavailableView("Anteprima non disponibile", systemImage: "doc",
                                       description: Text("Usate \"Apri il documento\" per vederlo con l'app adatta."))
            }
        }
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private var testoLeggibile: String? {
        let n = nome.lowercased()
        guard n.hasSuffix(".xml") || n.hasSuffix(".txt") || n.hasSuffix(".eml") else { return nil }
        return String(data: dati.prefix(200_000), encoding: .utf8)
    }
}

struct VistaPDF: NSViewRepresentable {
    let documento: PDFDocument

    func makeNSView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.displayMode = .singlePageContinuous
        v.document = documento
        return v
    }

    func updateNSView(_ v: PDFView, context: Context) {
        if v.document !== documento { v.document = documento }
    }
}
