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
    @State private var verificando = false
    @State private var esito: (Bool, String)?

    var body: some View {
        Form {
            if chiave.isEmpty {
                SecureField("Chiave API di Claude", text: $nuova, prompt: Text("sk-ant-…"))
                HStack {
                    Button("Salva e verifica") { Task { await salva() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(nuova.trimmingCharacters(in: .whitespaces).isEmpty || verificando)
                    if verificando { ProgressView().controlSize(.small) }
                    Spacer()
                    Link("Crea una chiave su console.anthropic.com", destination: URL(string: "https://console.anthropic.com/settings/keys")!)
                }
                Text("Senza chiave l'assistente funziona in modalità prova, con risposte di esempio.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                LabeledContent("Chiave", value: String(chiave.prefix(10)) + "…" + String(chiave.suffix(4)))
                Button("Rimuovi la chiave da questo Mac", role: .destructive) {
                    Portachiavi.cancella(Portachiavi.assistente)
                    chiave = ""
                    esito = nil
                    NotificationCenter.default.post(name: .chiaveAssistenteCambiata, object: nil)
                }
            }
            if let esito {
                Label(esito.1, systemImage: esito.0 ? "checkmark.circle.fill" : "xmark.octagon.fill")
                    .foregroundStyle(esito.0 ? Color.green : Color.red)
                    .font(.callout)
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
                Label("Modello: Claude Opus 5.5 di Anthropic", systemImage: "sparkles")
                Label("La chiave resta nel Portachiavi del Mac.", systemImage: "key")
                Label("Domande e documenti partono solo quando premete Invia, direttamente verso Anthropic: non passano dal servizio Lex Pro.", systemImage: "lock.shield")
                Label("Se Claude declina una richiesta, Anthropic la ripete in automatico con un modello di riserva.", systemImage: "arrow.triangle.2.circlepath")
                Label("Il costo dipende dall'uso e viene addebitato sul vostro account Anthropic.", systemImage: "eurosign.circle")
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
        .padding(24)
    }

    private func salva() async {
        let pulita = nuova.trimmingCharacters(in: .whitespacesAndNewlines)
        verificando = true
        defer { verificando = false }
        var r = URLRequest(url: URL(string: "https://api.anthropic.com/v1/models/\(ClaudeAPI.modello)")!)
        r.setValue(pulita, forHTTPHeaderField: "x-api-key")
        r.setValue(ClaudeAPI.versione, forHTTPHeaderField: "anthropic-version")
        do {
            let (dati, risposta) = try await URLSession.shared.data(for: r)
            let stato = (risposta as? HTTPURLResponse)?.statusCode ?? 0
            switch stato {
            case 200:
                Portachiavi.salva(pulita, account: Portachiavi.assistente)
                chiave = pulita
                nuova = ""
                esito = (true, "Chiave valida: l'assistente è collegato a Claude.")
                NotificationCenter.default.post(name: .chiaveAssistenteCambiata, object: nil)
            case 401, 403:
                esito = (false, "Chiave non valida o senza permessi.")
            default:
                esito = (false, "Verifica non riuscita (\(stato)): \(ClaudeAPI.messaggioErrore(String(decoding: dati, as: UTF8.self)))")
            }
        } catch {
            esito = (false, "Nessuna connessione: \(error.localizedDescription)")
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
