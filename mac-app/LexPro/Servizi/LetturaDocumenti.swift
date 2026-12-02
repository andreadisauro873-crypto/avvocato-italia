import AppKit
import PDFKit
import UniformTypeIdentifiers

/// Legge il testo di un atto sul Mac (PDF, Word, RTF, testo). Nulla viene inviato.
enum LetturaDocumenti {
    static let tipiAccettati: [UTType] = [
        .pdf, .rtf, .plainText, .html,
        UTType("org.openxmlformats.wordprocessingml.document") ?? .data,
        UTType("com.microsoft.word.doc") ?? .data,
    ]

    enum Errore: LocalizedError {
        case illeggibile(String)
        var errorDescription: String? {
            switch self {
            case .illeggibile(let nome):
                return "Non riesco a leggere il testo di \(nome). Se è una scansione, esportatela come PDF con testo."
            }
        }
    }

    static func testo(di url: URL) throws -> String {
        let accesso = url.startAccessingSecurityScopedResource()
        defer { if accesso { url.stopAccessingSecurityScopedResource() } }

        if url.pathExtension.lowercased() == "pdf" {
            guard let testo = PDFDocument(url: url)?.string,
                  !testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { throw Errore.illeggibile(url.lastPathComponent) }
            return testo
        }
        do {
            let documento = try NSAttributedString(url: url, options: [:], documentAttributes: nil)
            return documento.string
        } catch {
            throw Errore.illeggibile(url.lastPathComponent)
        }
    }
}
