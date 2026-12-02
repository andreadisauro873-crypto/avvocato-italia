import SwiftUI
import PDFKit
import UniformTypeIdentifiers
import LexCore

/// Controllo di una busta per il deposito telematico prima di inviarla.
struct DepositoView: View {
    struct Voce: Identifiable {
        let id = UUID()
        let url: URL
        var ruolo: ControlloDeposito.Ruolo
        let file: ControlloDeposito.FileDaDepositare
        let rapporto: RapportoFirme

        func conRuolo(_ r: ControlloDeposito.Ruolo) -> Voce {
            Voce(url: url, ruolo: r, file: .init(nome: file.nome, dimensione: file.dimensione, ruolo: r, firma: file.firma,
                                                  pdfConTesto: file.pdfConTesto, documentoInterno: file.documentoInterno),
                 rapporto: rapporto)
        }
    }

    @State private var voci: [Voce] = []
    @State private var scegli = false
    @State private var trascinamento = false

    private var busta: [ControlloDeposito.Segnalazione] {
        ControlloDeposito.controllaBusta(voci.map(\.file))
    }

    var body: some View {
        VStack(spacing: 0) {
            if voci.isEmpty {
                vuoto
            } else {
                riepilogo
                Divider()
                List {
                    ForEach(voci) { v in
                        RigaDeposito(voce: v) { nuovo in
                            sostituisci(v, con: v.conRuolo(nuovo))
                        } togli: {
                            withAnimation { voci.removeAll { $0.id == v.id } }
                        }
                    }
                    .onMove { voci.move(fromOffsets: $0, toOffset: $1) }
                }
            }
        }
        .navigationTitle("Controllo deposito")
        .toolbar {
            ToolbarItemGroup {
                if !voci.isEmpty {
                    Button("Svuota") { voci = [] }
                }
                Button { scegli = true } label: { Label("Aggiungi file", systemImage: "plus") }
            }
        }
        .fileImporter(isPresented: $scegli, allowedContentTypes: [.data], allowsMultipleSelection: true) { esito in
            if case .success(let urls) = esito { aggiungi(urls) }
        }
        .dropDestination(for: URL.self) { urls, _ in
            aggiungi(urls)
            return !urls.isEmpty
        } isTargeted: { trascinamento = $0 }
        .overlay {
            if trascinamento {
                RoundedRectangle(cornerRadius: 12).strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [8]))
                    .padding(8).allowsHitTesting(false)
            }
        }
    }

    private var vuoto: some View {
        VStack(spacing: 18) {
            Image(systemName: "tray.and.arrow.up").font(.system(size: 52)).foregroundStyle(Color.accentColor)
            Text("Preparate il deposito telematico").font(.title2.weight(.semibold))
            Text("Trascinate qui l'atto principale e gli allegati. Lex controlla che l'atto sia un PDF nativo firmato, che le firme siano valide, che i formati siano ammessi, che i nomi dei file siano puliti e che la busta non superi il limite di peso.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary).frame(maxWidth: 540)
            Button("Scegli i file…") { scegli = true }.buttonStyle(.borderedProminent).controlSize(.large)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var riepilogo: some View {
        let peggiore = (busta + voci.flatMap { ControlloDeposito.controlla($0.file) }).map(\.livello).max() ?? .ok
        return HStack(alignment: .top, spacing: 16) {
            Image(systemName: peggiore == .ok ? "checkmark.circle.fill" : peggiore == .attenzione ? "exclamationmark.triangle.fill" : "xmark.octagon.fill")
                .font(.system(size: 34))
                .foregroundStyle(peggiore == .ok ? Color.green : peggiore == .attenzione ? Color.orange : Color.red)
            VStack(alignment: .leading, spacing: 4) {
                Text(peggiore == .ok ? "Busta pronta per il deposito" : peggiore == .attenzione ? "Busta depositabile, con qualche avvertenza" : "Da correggere prima del deposito")
                    .font(.title3.weight(.semibold))
                ForEach(busta, id: \.self) { s in
                    Label(s.testo, systemImage: iconaLivello(s.livello)).foregroundStyle(coloreLivello(s.livello)).font(.callout)
                }
                Text("Trascinate le righe per ordinare gli allegati; il primo PDF firmato diventa l'atto principale.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
    }

    private func aggiungi(_ urls: [URL]) {
        for url in urls {
            let accesso = url.startAccessingSecurityScopedResource()
            defer { if accesso { url.stopAccessingSecurityScopedResource() } }
            guard let dati = try? Data(contentsOf: url) else { continue }
            let rapporto = VerificaFirme.verifica(dati, nome: url.lastPathComponent, certificatori: Certificatori.elenco)
            let interno = rapporto.nomeDocumento
            var conTesto: Bool?
            if interno.lowercased().hasSuffix(".pdf"), let pdf = PDFDocument(data: rapporto.documento) {
                let pagine = min(pdf.pageCount, 3)
                let testo = (0..<pagine).compactMap { pdf.page(at: $0)?.string }.joined()
                conTesto = testo.trimmingCharacters(in: .whitespacesAndNewlines).count > 20
            }
            let primo = !voci.contains { $0.ruolo == .attoPrincipale } && interno.lowercased().hasSuffix(".pdf") && rapporto.firmato
            let ruolo: ControlloDeposito.Ruolo = primo ? .attoPrincipale : .allegato
            let file = ControlloDeposito.FileDaDepositare(nome: url.lastPathComponent, dimensione: dati.count, ruolo: ruolo,
                                                          firma: rapporto.firmato ? rapporto.stato : nil,
                                                          pdfConTesto: conTesto, documentoInterno: interno)
            withAnimation { voci.append(Voce(url: url, ruolo: ruolo, file: file, rapporto: rapporto)) }
        }
    }

    private func sostituisci(_ v: Voce, con nuova: Voce) {
        guard let i = voci.firstIndex(where: { $0.id == v.id }) else { return }
        if nuova.ruolo == .attoPrincipale {
            voci = voci.map { $0.ruolo == .attoPrincipale ? $0.conRuolo(.allegato) : $0 }
        }
        voci[i] = nuova
    }
}

func iconaLivello(_ l: ControlloDeposito.Livello) -> String {
    switch l {
    case .ok: return "checkmark.circle.fill"
    case .attenzione: return "exclamationmark.triangle.fill"
    case .errore: return "xmark.octagon.fill"
    }
}

func coloreLivello(_ l: ControlloDeposito.Livello) -> Color {
    switch l {
    case .ok: return .green
    case .attenzione: return .orange
    case .errore: return .red
    }
}

struct RigaDeposito: View {
    let voce: DepositoView.Voce
    let cambiaRuolo: (ControlloDeposito.Ruolo) -> Void
    let togli: () -> Void

    var body: some View {
        let segnalazioni = ControlloDeposito.controlla(voce.file)
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: voce.ruolo == .attoPrincipale ? "doc.text.fill" : "paperclip")
                .font(.title2)
                .foregroundStyle(voce.ruolo == .attoPrincipale ? Color.accentColor : Color.secondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(voce.file.nome).font(.headline)
                    Text(ControlloDeposito.megabyte(voce.file.dimensione)).font(.caption).foregroundStyle(.secondary)
                }
                if let firmatari = Optional(voce.rapporto.firme.compactMap { $0.certificato?.titolare }), !firmatari.isEmpty {
                    Text("Firmato da \(firmatari.joined(separator: ", "))").font(.caption).foregroundStyle(.secondary)
                }
                ForEach(segnalazioni, id: \.self) { s in
                    Label(s.testo, systemImage: iconaLivello(s.livello)).foregroundStyle(coloreLivello(s.livello)).font(.callout)
                }
            }
            Spacer()
            Picker("Ruolo", selection: Binding(get: { voce.ruolo }, set: cambiaRuolo)) {
                Text("Atto principale").tag(ControlloDeposito.Ruolo.attoPrincipale)
                Text("Allegato").tag(ControlloDeposito.Ruolo.allegato)
            }
            .labelsHidden()
            .frame(width: 150)
            Button(action: togli) { Image(systemName: "xmark.circle.fill") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
    }
}
