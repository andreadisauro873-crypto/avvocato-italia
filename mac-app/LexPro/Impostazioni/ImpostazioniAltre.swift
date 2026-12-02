import SwiftUI
import UniformTypeIdentifiers
import LexCore

/// Dati dello studio usati nei modelli e dall'assistente.
struct ImpostazioniStudio: View {
    var body: some View {
        Form {
            ForEach(DatiStudio.campi, id: \.chiave) { c in
                CampoStudio(chiave: c.chiave, etichetta: c.etichetta, esempio: c.esempio)
            }
            Text("Questi dati compilano in automatico procure, relate e lettere, e firmano le bozze dell'assistente.")
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(24)
    }
}

private struct CampoStudio: View {
    @AppStorage private var valore: String
    let etichetta: String
    let esempio: String

    init(chiave: String, etichetta: String, esempio: String) {
        _valore = AppStorage(wrappedValue: "", "studio." + chiave)
        self.etichetta = etichetta
        self.esempio = esempio
    }

    var body: some View {
        TextField(etichetta, text: $valore, prompt: Text("Es. \(esempio)"))
    }
}

/// Chiave personale per Claude e preferenze dell'assistente.
struct ImpostazioniAssistente: View {
    @AppStorage("assistente.profondita") private var profondita = ClaudeAPI.Profondita.medium.rawValue
    @State private var chiave = Portachiavi.leggi(Portachiavi.assistente) ?? ""
    @State private var nuova = ""
    @State private var lavorando = false
    @State private var esito: (Bool, String)?

    var body: some View {
        Form {
            if chiave.isEmpty {
                Text("Collegate l'assistente al vostro account Claude in tre passi:")
                    .font(.headline)
                VStack(alignment: .leading, spacing: 6) {
                    Text("1. Aprite la pagina delle chiavi ed entrate con il vostro account Claude.")
                    Text("2. Premete «Create Key», date un nome (es. Lex Pro) e copiate la chiave.")
                    Text("3. Incollatela qui sotto e premete «Collega e prova».")
                }
                .font(.callout)
                Link("Apri platform.claude.com › API keys", destination: URL(string: "https://platform.claude.com/settings/keys")!)
                SecureField("Chiave API", text: $nuova, prompt: Text("sk-ant-…"))
                HStack {
                    Button("Collega e prova") { Task { await salva() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(nuova.trimmingCharacters(in: .whitespaces).isEmpty || lavorando)
                    if lavorando { ProgressView().controlSize(.small) }
                }
                Text("L'abbonamento claude.ai non si usa direttamente per l'API: i consumi si pagano sull'account sviluppatori. I piani Max e Team includono crediti API mensili, da attivare su claude.ai › Impostazioni › Fatturazione. Senza chiave l'assistente risponde con esempi.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                LabeledContent("Chiave", value: String(chiave.prefix(10)) + "…" + String(chiave.suffix(4)))
                LabeledContent("Modello in uso", value: ClaudeAPI.nomeModello(ClaudeAPI.modelloInUso))
                HStack {
                    Button("Prova il collegamento") { Task { await prova(chiave) } }
                        .buttonStyle(.borderedProminent)
                        .disabled(lavorando)
                    if lavorando { ProgressView().controlSize(.small) }
                    Spacer()
                    Button("Rimuovi la chiave", role: .destructive) {
                        Portachiavi.cancella(Portachiavi.assistente)
                        chiave = ""
                        esito = nil
                        NotificationCenter.default.post(name: .chiaveAssistenteCambiata, object: nil)
                    }
                }
                Link("Credito e consumi su platform.claude.com", destination: URL(string: "https://platform.claude.com/settings/billing")!)
                    .font(.callout)
            }
            if let esito {
                Label(esito.1, systemImage: esito.0 ? "checkmark.circle.fill" : "xmark.octagon.fill")
                    .foregroundStyle(esito.0 ? Color.green : Color.red)
                    .font(.callout)
                    .textSelection(.enabled)
            }
            Divider()
            Picker("Profondità delle risposte", selection: $profondita) {
                ForEach(ClaudeAPI.Profondita.allCases) { Text($0.nome).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            Text("Approfondita ragiona più a lungo: utile per pareri e atti complessi, più lenta e costosa.")
                .font(.caption).foregroundStyle(.secondary)
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Label("Claude Opus 5.5 di Anthropic; se l'account non lo ha, Lex passa da sé a Opus 5 o Sonnet 5.5.", systemImage: "sparkles")
                Label("La chiave resta nel Portachiavi del Mac.", systemImage: "key")
                Label("Domande e documenti partono solo quando premete Invia, direttamente verso Anthropic: non passano dal servizio Lex Pro.", systemImage: "lock.shield")
                Label("Il costo dipende dall'uso e viene addebitato sul vostro account Anthropic.", systemImage: "eurosign.circle")
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
        .padding(24)
    }

    private func salva() async {
        let pulita = nuova.trimmingCharacters(in: .whitespacesAndNewlines)
        lavorando = true
        do {
            try await ClaudeAPI.verificaChiave(pulita)
            Portachiavi.salva(pulita, account: Portachiavi.assistente)
            chiave = pulita
            nuova = ""
            NotificationCenter.default.post(name: .chiaveAssistenteCambiata, object: nil)
            lavorando = false
            await prova(pulita)
        } catch {
            lavorando = false
            esito = (false, error.localizedDescription)
        }
    }

    /// Una vera domanda a Claude: controlla chiave, credito e modello insieme.
    private func prova(_ chiave: String) async {
        lavorando = true
        defer { lavorando = false }
        esito = nil
        do {
            let modello = try await ClaudeAPI.provaCollegamento(chiave: chiave)
            esito = (true, "Funziona: \(ClaudeAPI.nomeModello(modello)) ha risposto. L'assistente è operativo in tutte le sezioni.")
        } catch {
            esito = (false, error.localizedDescription)
        }
    }
}

/// Certificatori fidati per la verifica delle firme.
struct ImpostazioniFirme: View {
    @State private var elenco = Certificatori.elenco
    @State private var importa = false
    @State private var scaricando = false
    @State private var esito: String?

    private var certificati: [(Int, CertificatoFirma?)] {
        elenco.enumerated().map { ($0.offset, CertificatoFirma(der: $0.element)) }
    }

    var body: some View {
        Form {
            Text("Una firma risulta valida quando il certificato del firmatario è emesso da un certificatore di questo elenco. Il modo più semplice è scaricare l'elenco ufficiale italiano dei prestatori fiduciari, pubblicato da AgID.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                Button("Scarica l'elenco AgID") { Task { await scaricaAgID() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(scaricando)
                Button("Importa certificato…") { importa = true }
                if scaricando { ProgressView().controlSize(.small) }
                Spacer()
                if !elenco.isEmpty {
                    Button("Svuota", role: .destructive) {
                        Certificatori.elenco = []
                        elenco = []
                    }
                }
            }
            if let esito { Text(esito).font(.callout).foregroundStyle(.secondary) }
            LabeledContent("Certificatori fidati", value: "\(elenco.count)")
            if !elenco.isEmpty {
                List(certificati.prefix(200), id: \.0) { i, c in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(c?.titolare ?? "Certificato \(i + 1)").lineLimit(1)
                        if let fine = c?.validoAl {
                            Text("valido fino al \(Giorno(fine).testo)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(height: 180)
            }
            Link("Elenco europeo dei servizi fiduciari", destination: URL(string: "https://eidas.ec.europa.eu/efda/trust-services/browse/eidas/tls")!)
                .font(.callout)
        }
        .padding(24)
        .fileImporter(isPresented: $importa, allowedContentTypes: [.x509Certificate, .data], allowsMultipleSelection: true) { r in
            guard case .success(let urls) = r else { return }
            var n = 0
            for u in urls {
                let accesso = u.startAccessingSecurityScopedResource()
                if let d = try? Data(contentsOf: u) { n += Certificatori.aggiungi(d) }
                if accesso { u.stopAccessingSecurityScopedResource() }
            }
            elenco = Certificatori.elenco
            esito = n == 0 ? "Nessun certificato nuovo." : "Aggiunti \(n) certificati."
        }
    }

    /// Scarica la Trusted List italiana e ne estrae i certificati dei prestatori.
    private func scaricaAgID() async {
        scaricando = true
        defer { scaricando = false }
        do {
            let (dati, _) = try await URLSession.shared.data(from: URL(string: "https://eidas.agid.gov.it/TL/TSL-IT.xml")!)
            let xml = try XMLDocument(data: dati)
            let nodi = try xml.nodes(forXPath: "//*[local-name()='ServiceDigitalIdentity']//*[local-name()='X509Certificate']")
            let certificati = nodi.compactMap { Data(base64Encoded: ($0.stringValue ?? "").filter { !$0.isWhitespace }) }
            var nuovi = 0
            var tutti = Certificatori.elenco
            for c in certificati where !tutti.contains(c) {
                tutti.append(c)
                nuovi += 1
            }
            Certificatori.elenco = tutti
            elenco = tutti
            esito = "Elenco AgID: \(certificati.count) certificati letti, \(nuovi) nuovi."
        } catch {
            esito = "Download non riuscito: \(error.localizedDescription)"
        }
    }
}
