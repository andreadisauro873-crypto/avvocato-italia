import Foundation
#if canImport(Security)
import Security
#endif
#if canImport(CryptoKit)
import CryptoKit
#endif
#if canImport(FoundationXML)
import FoundationXML
#endif

// MARK: Risultati

/// Una marca temporale (RFC 3161) letta da un file o da una firma.
public struct MarcaTemporale: Hashable, Sendable, Identifiable {
    public let data: Date
    public let ente: String?
    public let numeroSerie: String?
    public let algoritmo: String?
    /// La marca corrisponde ai dati marcati (impronta uguale). `nil` se non controllabile.
    public let corrisponde: Bool?
    /// La firma dell'ente sulla marca è integra.
    public let integra: Bool?
    public var id: String { (numeroSerie ?? "") + data.description }
}

/// Una firma trovata in un documento.
public struct FirmaRilevata: Hashable, Sendable, Identifiable {
    public let id: Int
    public let certificato: CertificatoFirma?
    /// Data dichiarata dal firmatario (attributo signingTime o /M del PDF). Non è opponibile ai terzi.
    public let dataDichiarata: Date?
    public let marca: MarcaTemporale?
    public let algoritmoImpronta: String?
    /// La firma corrisponde al documento. `nil` se non è stato possibile controllarlo.
    public let integra: Bool?
    /// Il certificatore è tra quelli riconosciuti (sistema o importati dall'utente).
    public let certificatoreRiconosciuto: Bool?
    public let cades: Bool
    public let note: [String]

    /// Giorno in cui conta la validità del certificato: marca temporale, se c'è, altrimenti oggi.
    public func dataDiRiferimento(adesso: Date) -> Date { marca?.data ?? adesso }

    public func certificatoValido(adesso: Date) -> Bool? {
        certificato?.valido(il: dataDiRiferimento(adesso: adesso))
    }

    public func stato(adesso: Date) -> StatoFirma {
        if integra == false { return .nonValida }
        if certificatoValido(adesso: adesso) == false { return .nonValida }
        if marca?.corrisponde == false || marca?.integra == false { return .nonValida }
        guard integra == true else { return .nonVerificabile }
        return certificatoreRiconosciuto == true ? .valida : .integra
    }
}

public enum StatoFirma: Int, Comparable, Sendable {
    case nonValida, nonVerificabile, integra, valida
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    public var titolo: String {
        switch self {
        case .valida: return "Firma valida"
        case .integra: return "Firma integra"
        case .nonVerificabile: return "Da verificare"
        case .nonValida: return "Firma non valida"
        }
    }

    public var spiegazione: String {
        switch self {
        case .valida: return "Il documento non è stato modificato, il certificato era valido e il certificatore è riconosciuto."
        case .integra: return "Il documento non è stato modificato e il certificato era valido. Il certificatore (prestatore di servizi fiduciari qualificato) non è tra quelli noti a questo Mac: scaricate l'elenco AgID in Impostazioni › Firme o controllate che sia nell'elenco di fiducia europeo."
        case .nonVerificabile: return "La firma è stata letta ma non è stato possibile controllarla del tutto."
        case .nonValida: return "Il documento è stato modificato dopo la firma, oppure il certificato non era valido."
        }
    }
}

public enum FormatoFirma: String, Sendable {
    case cades = "CAdES (.p7m)"
    case pades = "PAdES (PDF firmato)"
    case xades = "XAdES (XML firmato)"
    case marcaTemporale = "Marca temporale (.tsd)"
    case marcaSeparata = "Marca temporale (.tsr)"
    case m7m = "Busta con marca (.m7m)"
}

/// Uno strato del file: una busta di firma o di marca. I file possono avere più strati (es. .p7m.p7m o .p7m.tsd).
public struct StratoFirma: Sendable, Identifiable {
    public let id: Int
    public let formato: FormatoFirma
    public let nomeFile: String
    public let firme: [FirmaRilevata]
    public let marche: [MarcaTemporale]
    public let avvisi: [String]
}

public struct RapportoFirme: Sendable {
    public let nomeFile: String
    public let strati: [StratoFirma]
    /// Il documento contenuto, una volta tolte tutte le buste.
    public let documento: Data
    public let nomeDocumento: String
    public let adesso: Date

    public var firme: [FirmaRilevata] { strati.flatMap(\.firme) }
    public var firmato: Bool { !firme.isEmpty }

    public var stato: StatoFirma? {
        let stati = firme.map { $0.stato(adesso: adesso) } + strati.flatMap(\.marche).map {
            $0.corrisponde == false || $0.integra == false ? StatoFirma.nonValida : .valida
        }
        return stati.min()
    }

    /// Tipo del documento estratto, per il deposito telematico.
    public var tipoDocumento: String {
        let n = nomeDocumento.lowercased()
        if n.hasSuffix(".pdf") { return "PDF" }
        if n.hasSuffix(".xml") { return "XML" }
        if n.hasSuffix(".docx") || n.hasSuffix(".doc") { return "Word" }
        if n.hasSuffix(".zip") { return "ZIP" }
        if n.hasSuffix(".eml") || n.hasSuffix(".msg") { return "Email" }
        return "File"
    }
}

// MARK: Verifica

/// Verifica di firme digitali CAdES, PAdES e XAdES e di marche temporali, tutto sul Mac.
public enum VerificaFirme {
    /// - Parameters:
    ///   - certificatori: certificati (DER) delle autorità da considerare affidabili, oltre a quelle del sistema.
    public static func verifica(_ dati: Data, nome: String, certificatori: [Data] = [], adesso: Date = .now) -> RapportoFirme {
        var strati: [StratoFirma] = []
        var corrente = dati
        var nomeCorrente = nome
        for livello in 0..<8 {
            guard let aperto = apri(corrente, nome: nomeCorrente, livello: livello, certificatori: certificatori) else { break }
            strati.append(aperto.0)
            guard let interno = aperto.1 else { break }
            corrente = interno
            nomeCorrente = aperto.2
        }
        return RapportoFirme(nomeFile: nome, strati: strati, documento: corrente,
                             nomeDocumento: nomeCorrente, adesso: adesso)
    }

    /// Apre uno strato: restituisce il rapporto dello strato e, se c'è, il contenuto interno.
    static func apri(_ dati: Data, nome: String, livello: Int, certificatori: [Data])
        -> (StratoFirma, Data?, String)? {
        let dati = decodificaBase64SeServe(dati)
        if dati.starts(with: Array("%PDF".utf8)) {
            guard let s = pades(dati, nome: nome, livello: livello, certificatori: certificatori) else { return nil }
            return (s, nil, nome)
        }
        if let testo = String(data: dati.prefix(400), encoding: .utf8) ?? String(data: dati.prefix(400), encoding: .isoLatin1) {
            if testo.contains("MIME-Version") || testo.lowercased().contains("content-type: multipart") {
                return m7m(dati, nome: nome, livello: livello, certificatori: certificatori)
            }
            if testo.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("<") {
                guard let s = xades(dati, nome: nome, livello: livello) else { return nil }
                return (s, nil, nome)
            }
        }
        guard let radice = try? NodoASN1.leggi(dati) else { return nil }
        // TimeStampResp (.tsr dei certificatori): stato + token.
        if radice[0]?.etichetta == 0x30, radice[0]?[0]?.etichetta == 0x02, let token = radice[1], token[0]?.oid == oidSignedData {
            return marcaSeparata(token, nome: nome, livello: livello, certificatori: certificatori)
        }
        switch radice[0]?.oid {
        case oidSignedData:
            if let sd = radice.contesto(0)?[0], sd[2]?[0]?.oid == oidTSTInfo {
                return marcaSeparata(radice, nome: nome, livello: livello, certificatori: certificatori)
            }
            return cades(radice, der: dati, nome: nome, livello: livello, certificatori: certificatori)
        case oidTimeStampedData:
            return tsd(radice, nome: nome, livello: livello, certificatori: certificatori)
        default:
            return nil
        }
    }

    // MARK: CAdES

    static func cades(_ radice: NodoASN1, der: Data, nome: String, livello: Int, certificatori: [Data])
        -> (StratoFirma, Data?, String)? {
        guard let sd = radice.contesto(0)?[0] else { return nil }
        let contenuto = sd[2]?.contesto(0)?[0]?.contenuto
        var avvisi: [String] = []
        if contenuto == nil { avvisi.append("Firma staccata (.p7s): il documento firmato non è dentro la busta.") }
        let firme = leggiFirme(sd, der: der, staccato: nil, certificatori: certificatori, dataPDF: nil)
        let interno = nomeInterno(nome, togliendo: [".p7m", ".p7s"], contenuto: contenuto)
        let strato = StratoFirma(id: livello, formato: .cades, nomeFile: nome, firme: firme, marche: [], avvisi: avvisi)
        return (strato, contenuto, interno)
    }

    /// Legge le SignerInfo di una SignedData e ne controlla la crittografia.
    static func leggiFirme(_ sd: NodoASN1, der: Data, staccato: Data?, certificatori: [Data], dataPDF: Date?) -> [FirmaRilevata] {
        let certificati = (sd.contesto(0)?.figli ?? []).compactMap { CertificatoFirma(der: $0.codifica) }
        guard let infos = sd.figli.last, infos.etichetta == 0x31 else { return [] }
        let esiti = controllaCMS(der, staccato: staccato, certificati: certificati, certificatori: certificatori)
        return infos.figli.enumerated().map { indice, si in
            // Certificato del firmatario: per numero di serie o identificativo della chiave.
            var cert: CertificatoFirma?
            if let sid = si[1] {
                if sid.etichetta == 0x30, let serie = sid[1]?.contenuto {
                    cert = certificati.first { $0.serieGrezza == serie }
                } else if sid.contestuale {
                    cert = certificati.first { $0.identificativoChiave == sid.contenuto }
                }
            }
            if cert == nil { cert = certificati.first { !$0.autofirmato } ?? certificati.first }

            let algoritmo = si[2]?[0]?.oid.map(nomeAlgoritmo)
            var data: Date?
            var cadesBES = false
            if let attributi = si.contesto(0) {
                for a in attributi.figli {
                    switch a[0]?.oid {
                    case "1.2.840.113549.1.9.5": data = a[1]?[0]?.data
                    case "1.2.840.113549.1.9.16.2.47", "1.2.840.113549.1.9.16.2.12": cadesBES = true
                    default: break
                    }
                }
            }
            // Marca temporale dentro la firma (CAdES-T): l'impronta è quella del valore di firma.
            var marca: MarcaTemporale?
            if let nonFirmati = si.contesto(1) {
                for a in nonFirmati.figli where a[0]?.oid == "1.2.840.113549.1.9.16.2.14" {
                    if let token = a[1]?[0] {
                        let valore = si.figli.first { $0.etichetta == 0x04 }?.contenuto
                        marca = leggiMarca(token, dati: valore, certificatori: certificatori)
                    }
                }
            }
            var note: [String] = []
            let esito = esiti.indices.contains(indice) ? esiti[indice] : nil
            if let n = esito?.nota { note.append(n) }
            if algoritmo == "SHA-1" {
                note.append("Impronta SHA-1: dal 1° luglio 2011 le firme qualificate devono usare SHA-256 o superiore (deliberazione CNIPA n. 45/2009). Verificate la data di firma.")
            }
            if data == nil, let dataPDF { data = dataPDF }
            return FirmaRilevata(id: indice, certificato: cert, dataDichiarata: data, marca: marca,
                                 algoritmoImpronta: algoritmo, integra: esito?.integra,
                                 certificatoreRiconosciuto: esito?.riconosciuto, cades: cadesBES, note: note)
        }
    }

    // MARK: PAdES

    static func pades(_ dati: Data, nome: String, livello: Int, certificatori: [Data]) -> StratoFirma? {
        let segno = Data("/ByteRange".utf8)
        var firme: [FirmaRilevata] = []
        var avvisi: [String] = []
        var cerca = dati.startIndex
        var n = 0
        while let r = dati.range(of: segno, in: cerca..<dati.endIndex) {
            cerca = r.upperBound
            guard let fine = dati.range(of: Data("]".utf8), in: r.upperBound..<min(dati.endIndex, r.upperBound + 120)) else { continue }
            let numeri = String(decoding: dati[r.upperBound..<fine.lowerBound], as: UTF8.self)
                .components(separatedBy: CharacterSet(charactersIn: "[ \r\n\t")).compactMap { Int($0) }
            guard numeri.count == 4 else { continue }
            let (a, b, c, d) = (numeri[0], numeri[1], numeri[2], numeri[3])
            guard a >= 0, b > 0, c > a + b, c + d <= dati.count else { continue }
            let firmati = dati[a..<(a + b)] + dati[c..<(c + d)]
            let esa = dati[(a + b)..<c].filter { $0 != 0x3C && $0 != 0x3E }
            guard let grezzo = Data(esadecimale: String(decoding: esa, as: UTF8.self)),
                  let cms = try? NodoASN1.leggi(grezzo), let sd = cms.contesto(0)?[0] else { continue }

            // Dizionario della firma, intorno a /ByteRange e /Contents.
            let inizioDiz = max(dati.startIndex, min(r.lowerBound, a + b) - 1500)
            let dizionario = String(decoding: dati[inizioDiz..<(a + b)], as: UTF8.self)
                + String(decoding: dati[c..<min(dati.endIndex, c + 800)], as: UTF8.self)
            let dataPDF = dataPDF(dizionario)
            var nuove = leggiFirme(sd, der: cms.codifica, staccato: Data(firmati), certificatori: certificatori, dataPDF: dataPDF)
            // Firme vecchio tipo (adbe.pkcs7.sha1): dentro c'è l'impronta SHA-1 del documento.
            if let impronta = sd[2]?.contesto(0)?[0]?.contenuto, impronta.count == 20 {
                let uguale = hash(Data(firmati), algoritmo: "1.3.14.3.2.26") == impronta
                nuove = leggiFirme(sd, der: cms.codifica, staccato: nil, certificatori: certificatori, dataPDF: dataPDF)
                    .map { f in
                        FirmaRilevata(id: f.id, certificato: f.certificato, dataDichiarata: f.dataDichiarata, marca: f.marca,
                                      algoritmoImpronta: f.algoritmoImpronta, integra: (f.integra ?? true) && uguale,
                                      certificatoreRiconosciuto: f.certificatoreRiconosciuto, cades: false, note: f.note)
                    }
            }
            let copreTutto = c + d >= ultimoByteUtile(dati)
            for f in nuove {
                var note = f.note
                if !copreTutto {
                    note.append("Dopo questa firma il PDF è stato modificato o integrato (salvataggio successivo): controllate le modifiche.")
                }
                firme.append(FirmaRilevata(id: n, certificato: f.certificato, dataDichiarata: f.dataDichiarata, marca: f.marca,
                                           algoritmoImpronta: f.algoritmoImpronta, integra: f.integra,
                                           certificatoreRiconosciuto: f.certificatoreRiconosciuto, cades: f.cades, note: note))
                n += 1
            }
            if !copreTutto && !avvisi.contains(where: { $0.hasPrefix("Il PDF contiene") }) {
                avvisi.append("Il PDF contiene modifiche successive a una firma.")
            }
        }
        guard !firme.isEmpty else { return nil }
        return StratoFirma(id: livello, formato: .pades, nomeFile: nome, firme: firme, marche: [], avvisi: avvisi)
    }

    /// Fine del file senza spazi finali: alcune applicazioni aggiungono un a capo dopo %%EOF.
    static func ultimoByteUtile(_ dati: Data) -> Int {
        var fine = dati.endIndex
        while fine > dati.startIndex, [0x0A, 0x0D, 0x20, 0x00].contains(dati[fine - 1]) { fine -= 1 }
        return fine
    }

    static func dataPDF(_ dizionario: String) -> Date? {
        guard let r = dizionario.range(of: #"/M\s*\(D:(\d{14})([Z+\-])?(\d{2})?'?(\d{2})?"#, options: .regularExpression) else { return nil }
        var s = String(dizionario[r])
        s = s.replacingOccurrences(of: #"/M\s*\(D:"#, with: "", options: .regularExpression)
        let base = String(s.prefix(14))
        var fuso = "Z"
        let resto = s.dropFirst(14).replacingOccurrences(of: "'", with: "")
        if let segno = resto.first, segno == "+" || segno == "-" { fuso = String(resto.prefix(5)) }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMddHHmmssX"
        return f.date(from: base + fuso)
    }

    // MARK: XAdES

    static func xades(_ dati: Data, nome: String, livello: Int) -> StratoFirma? {
        #if canImport(FoundationXML) || os(macOS)
        guard let doc = try? XMLDocument(data: dati, options: []),
              let firme = try? doc.nodes(forXPath: "//*[local-name()='Signature']"), !firme.isEmpty else { return nil }
        let rilevate: [FirmaRilevata] = firme.enumerated().map { i, nodo in
            let certificato = (try? nodo.nodes(forXPath: ".//*[local-name()='X509Certificate']"))?.first?.stringValue
                .flatMap { Data(base64Encoded: $0.filter { !$0.isWhitespace }) }
                .flatMap { CertificatoFirma(der: $0) }
            let dataTesto = (try? nodo.nodes(forXPath: ".//*[local-name()='SigningTime']"))?.first?.stringValue
            let data = dataTesto.flatMap { ISO8601DateFormatter().date(from: $0.trimmingCharacters(in: .whitespaces)) }
            let algoritmo = (try? nodo.nodes(forXPath: ".//*[local-name()='DigestMethod']/@Algorithm"))?.first?.stringValue
                .map { $0.components(separatedBy: "#").last ?? $0 }
            return FirmaRilevata(id: i, certificato: certificato, dataDichiarata: data, marca: nil, algoritmoImpronta: algoritmo,
                                 integra: nil, certificatoreRiconosciuto: nil, cades: false,
                                 note: ["Firma XML letta: firmatario, certificato e data. Il controllo crittografico delle firme XML va completato con il software di firma o il verificatore online del certificatore."])
        }
        return StratoFirma(id: livello, formato: .xades, nomeFile: nome, firme: rilevate, marche: [], avvisi: [])
        #else
        return nil
        #endif
    }

    // MARK: Marche temporali

    static func tsd(_ radice: NodoASN1, nome: String, livello: Int, certificatori: [Data]) -> (StratoFirma, Data?, String)? {
        guard let tsd = radice.contesto(0)?[0] else { return nil }
        let contenuto = tsd.figli.first { $0.etichetta == 0x04 || $0.etichetta == 0x24 }?.contenuto
        let evidenze = tsd.figli.first { $0.contestuale && $0.numero == 0 && $0.costruito }
        let marche = (evidenze?.figli ?? []).compactMap { tsc -> MarcaTemporale? in
            guard let token = tsc[0] else { return nil }
            return leggiMarca(token, dati: contenuto, certificatori: certificatori)
        }
        var avvisi: [String] = []
        if contenuto == nil { avvisi.append("La marca non contiene il documento marcato.") }
        let strato = StratoFirma(id: livello, formato: .marcaTemporale, nomeFile: nome, firme: [], marche: marche, avvisi: avvisi)
        return (strato, contenuto, nomeInterno(nome, togliendo: [".tsd"], contenuto: contenuto))
    }

    static func marcaSeparata(_ token: NodoASN1, nome: String, livello: Int, certificatori: [Data]) -> (StratoFirma, Data?, String)? {
        guard let marca = leggiMarca(token, dati: nil, certificatori: certificatori) else { return nil }
        let strato = StratoFirma(id: livello, formato: .marcaSeparata, nomeFile: nome, firme: [], marche: [marca],
                                 avvisi: ["Marca separata dal documento: per controllare che corrisponda, verificate insieme il file marcato (busta .tsd o .m7m)."])
        return (strato, nil, nome)
    }

    /// Busta .m7m: messaggio MIME con il .p7m e la sua marca.
    static func m7m(_ dati: Data, nome: String, livello: Int, certificatori: [Data]) -> (StratoFirma, Data?, String)? {
        let testo = String(decoding: dati, as: UTF8.self)
        guard let r = testo.range(of: #"boundary="?([^";\r\n]+)"?"#, options: .regularExpression) else { return nil }
        let confine = String(testo[r]).replacingOccurrences(of: "boundary=", with: "").replacingOccurrences(of: "\"", with: "")
        var firmato: Data?
        var token: Data?
        for parte in testo.components(separatedBy: "--" + confine) {
            let pezzi = parte.components(separatedBy: "\r\n\r\n").count > 1
                ? parte.components(separatedBy: "\r\n\r\n") : parte.components(separatedBy: "\n\n")
            guard pezzi.count > 1 else { continue }
            let intestazioni = pezzi[0].lowercased()
            let corpo = pezzi.dropFirst().joined(separator: "\n\n")
            let decodificato = Data(base64Encoded: corpo.filter { !$0.isWhitespace }) ?? Data(corpo.utf8)
            if intestazioni.contains("timestamp") || intestazioni.contains(".tsr") {
                token = decodificato
            } else if intestazioni.contains("pkcs7") || intestazioni.contains(".p7m") {
                firmato = decodificato
            }
        }
        var marche: [MarcaTemporale] = []
        if let token, let nodo = try? NodoASN1.leggi(token) {
            let t = nodo[0]?.etichetta == 0x30 && nodo[1] != nil && nodo[0]?.oid == nil ? (nodo[1] ?? nodo) : nodo
            if let m = leggiMarca(t, dati: firmato, certificatori: certificatori) { marche.append(m) }
        }
        let strato = StratoFirma(id: livello, formato: .m7m, nomeFile: nome, firme: [], marche: marche,
                                 avvisi: firmato == nil ? ["La busta non contiene un file firmato."] : [])
        return (strato, firmato, nomeInterno(nome, togliendo: [".m7m"], contenuto: nil) + (firmato != nil && !nome.lowercased().hasSuffix(".p7m.m7m") ? ".p7m" : ""))
    }

    /// Legge un TimeStampToken e, se ci sono i dati, controlla che l'impronta corrisponda.
    static func leggiMarca(_ token: NodoASN1, dati: Data?, certificatori: [Data]) -> MarcaTemporale? {
        guard token[0]?.oid == oidSignedData, let sd = token.contesto(0)?[0],
              let info = sd[2]?.contesto(0)?[0]?.contenuto,
              let tst = try? NodoASN1.leggi(info) else { return nil }
        // TSTInfo: versione, politica, impronta, seriale, data, …
        guard let impronta = tst[2], let data = tst[4]?.data else { return nil }
        let algoritmo = impronta[0]?[0]?.oid
        let attesa = impronta[1]?.contenuto
        var corrisponde: Bool?
        if let dati, let algoritmo, let calcolata = hash(dati, algoritmo: algoritmo) {
            corrisponde = calcolata == attesa
        }
        let certificati = (sd.contesto(0)?.figli ?? []).compactMap { CertificatoFirma(der: $0.codifica) }
        let firma = controllaCMS(token.codifica, staccato: nil, certificati: certificati, certificatori: certificatori).first
        let ente = certificati.first { !$0.autofirmato }?.titolare ?? certificati.first?.titolare
        return MarcaTemporale(data: data, ente: ente, numeroSerie: tst[3]?.contenuto.esadecimale,
                              algoritmo: algoritmo.map(nomeAlgoritmo), corrisponde: corrisponde, integra: firma?.integra)
    }

    // MARK: Crittografia

    struct EsitoCMS {
        let integra: Bool?
        let riconosciuto: Bool?
        let nota: String?
    }

    /// Controlla le firme di una busta CMS con il framework Security del Mac.
    /// Ultimo problema tecnico incontrato (per la diagnosi).
    nonisolated(unsafe) static var diagnosi: [String] = []

    static func controllaCMS(_ der: Data, staccato: Data?, certificati: [CertificatoFirma], certificatori: [Data]) -> [EsitoCMS] {
        let sd = (try? NodoASN1.leggi(der))?.contesto(0)?[0]
        let infos = sd?.figli.last?.figli ?? []
        let contenuto = staccato ?? sd?[2]?.contesto(0)?[0]?.contenuto
        #if canImport(Security) && os(macOS)
        var decoder: CMSDecoder?
        guard CMSDecoderCreate(&decoder) == errSecSuccess, let decoder else { return [] }
        let stato = der.withUnsafeBytes { buffer -> OSStatus in
            guard let base = buffer.baseAddress else { return errSecParam }
            return CMSDecoderUpdateMessage(decoder, base, der.count)
        }
        guard stato == errSecSuccess else { diagnosi.append("update \(stato)"); return [] }
        if let staccato { CMSDecoderSetDetachedContent(decoder, staccato as CFData) }
        let fine = CMSDecoderFinalizeMessage(decoder)
        guard fine == errSecSuccess else { diagnosi.append("finalize \(fine)"); return [] }
        var numero = 0
        CMSDecoderGetNumSigners(decoder, &numero)
        let ancore = certificatori.compactMap { SecCertificateCreateWithData(nil, $0 as CFData) }
        let intermedi = certificati.compactMap { SecCertificateCreateWithData(nil, $0.der as CFData) }
        let politica = SecPolicyCreateBasicX509()
        return (0..<numero).map { i in
            var esito = CMSSignerStatus.unsigned
            var fiducia: SecTrust?
            var codice: OSStatus = 0
            let st = CMSDecoderCopySignerStatus(decoder, i, politica, false, &esito, &fiducia, &codice)
            diagnosi.append("signer \(i): \(st) stato \(esito.rawValue) codice \(codice)")
            // Catena del certificato: certificatori del sistema più quelli importati.
            var cert: SecCertificate?
            CMSDecoderCopySignerCert(decoder, i, &cert)
            var integra: Bool?
            var nota: String?
            switch esito {
            case .valid: integra = true
            case .invalidSignature: integra = false
            default:
                // Controllo diretto: impronta negli attributi firmati e firma con la chiave del certificato.
                if infos.indices.contains(i), let cert, let contenuto {
                    integra = verificaDiretta(infos[i], contenuto: contenuto, chiave: SecCertificateCopyKey(cert))
                }
                if integra == nil {
                    nota = esito == .needsDetachedContent
                        ? "Serve il documento firmato per controllare la firma."
                        : "La firma non è stata controllata (codice \(esito.rawValue))."
                }
            }
            var riconosciuto: Bool?
            if let cert {
                var trust: SecTrust?
                if SecTrustCreateWithCertificates([cert] + intermedi as CFArray, politica, &trust) == errSecSuccess, let trust {
                    if !ancore.isEmpty {
                        SecTrustSetAnchorCertificates(trust, ancore as CFArray)
                        SecTrustSetAnchorCertificatesOnly(trust, false)
                    }
                    SecTrustSetNetworkFetchAllowed(trust, false)
                    var problema: CFError?
                    riconosciuto = SecTrustEvaluateWithError(trust, &problema)
                    if let problema { diagnosi.append("trust: \(problema.localizedDescription)") }
                }
            }
            return EsitoCMS(integra: integra, riconosciuto: riconosciuto, nota: nota)
        }
        #else
        return []
        #endif
    }

    #if canImport(Security) && os(macOS)
    /// Verifica una SignerInfo senza CMSDecoder: serve per le marche temporali e i formati che il sistema non riconosce.
    static func verificaDiretta(_ si: NodoASN1, contenuto: Data, chiave: SecKey?) -> Bool? {
        guard let chiave, let algoritmoImpronta = si[2]?[0]?.oid, let firmati = si.contesto(0),
              let firma = si.figli.first(where: { $0.etichetta == 0x04 })?.contenuto else { return nil }
        // L'impronta del contenuto deve coincidere con l'attributo messageDigest.
        let attesa = firmati.figli.first { $0[0]?.oid == "1.2.840.113549.1.9.4" }?[1]?[0]?.contenuto
        guard let attesa, let calcolata = hash(contenuto, algoritmo: algoritmoImpronta) else { return nil }
        guard attesa == calcolata else { return false }
        // Gli attributi firmati si firmano codificati come SET.
        var daVerificare = firmati.codifica
        daVerificare[daVerificare.startIndex] = 0x31
        let algoritmoFirma = si.figli.compactMap { $0.etichetta == 0x30 ? $0[0]?.oid : nil }.dropFirst().first ?? ""
        let ecdsa = algoritmoFirma.hasPrefix("1.2.840.10045")
        let pss = algoritmoFirma == "1.2.840.113549.1.1.10"
        let algoritmo: SecKeyAlgorithm
        switch (algoritmoImpronta, ecdsa, pss) {
        case ("2.16.840.1.101.3.4.2.1", false, false): algoritmo = .rsaSignatureMessagePKCS1v15SHA256
        case ("2.16.840.1.101.3.4.2.2", false, false): algoritmo = .rsaSignatureMessagePKCS1v15SHA384
        case ("2.16.840.1.101.3.4.2.3", false, false): algoritmo = .rsaSignatureMessagePKCS1v15SHA512
        case ("1.3.14.3.2.26", false, false): algoritmo = .rsaSignatureMessagePKCS1v15SHA1
        case ("2.16.840.1.101.3.4.2.1", false, true): algoritmo = .rsaSignatureMessagePSSSHA256
        case ("2.16.840.1.101.3.4.2.2", false, true): algoritmo = .rsaSignatureMessagePSSSHA384
        case ("2.16.840.1.101.3.4.2.3", false, true): algoritmo = .rsaSignatureMessagePSSSHA512
        case ("2.16.840.1.101.3.4.2.1", true, _): algoritmo = .ecdsaSignatureMessageX962SHA256
        case ("2.16.840.1.101.3.4.2.2", true, _): algoritmo = .ecdsaSignatureMessageX962SHA384
        case ("2.16.840.1.101.3.4.2.3", true, _): algoritmo = .ecdsaSignatureMessageX962SHA512
        default: return nil
        }
        return SecKeyVerifySignature(chiave, algoritmo, daVerificare as CFData, firma as CFData, nil)
    }
    #endif

    static func hash(_ dati: Data, algoritmo oid: String) -> Data? {
        #if canImport(CryptoKit)
        switch oid {
        case "1.3.14.3.2.26": return Data(Insecure.SHA1.hash(data: dati))
        case "2.16.840.1.101.3.4.2.1": return Data(SHA256.hash(data: dati))
        case "2.16.840.1.101.3.4.2.2": return Data(SHA384.hash(data: dati))
        case "2.16.840.1.101.3.4.2.3": return Data(SHA512.hash(data: dati))
        default: return nil
        }
        #else
        return nil
        #endif
    }

    // MARK: Utilità

    static let oidSignedData = "1.2.840.113549.1.7.2"
    static let oidTSTInfo = "1.2.840.113549.1.9.16.1.4"
    static let oidTimeStampedData = "1.2.840.113549.1.9.16.1.31"

    static func nomeAlgoritmo(_ oid: String) -> String {
        switch oid {
        case "1.3.14.3.2.26": return "SHA-1"
        case "2.16.840.1.101.3.4.2.1": return "SHA-256"
        case "2.16.840.1.101.3.4.2.2": return "SHA-384"
        case "2.16.840.1.101.3.4.2.3": return "SHA-512"
        default: return oid
        }
    }

    /// Alcuni .p7m arrivano in Base64 invece che in binario.
    static func decodificaBase64SeServe(_ dati: Data) -> Data {
        guard let primo = dati.first, primo != 0x30, primo != 0x25, primo != 0x3C else { return dati }
        let testo = String(decoding: dati, as: UTF8.self)
        guard !testo.contains("MIME-Version") else { return dati }
        let pulito = testo.replacingOccurrences(of: #"-----[A-Z0-9 ]+-----"#, with: "", options: .regularExpression)
            .filter { !$0.isWhitespace }
        if let d = Data(base64Encoded: pulito), d.first == 0x30 { return d }
        return dati
    }

    /// Nome del file interno: "atto.pdf.p7m" → "atto.pdf". Se manca l'estensione, la ricava dal contenuto.
    static func nomeInterno(_ nome: String, togliendo estensioni: [String], contenuto: Data?) -> String {
        var n = nome
        for e in estensioni where n.lowercased().hasSuffix(e) { n = String(n.dropLast(e.count)) }
        if (n as NSString).pathExtension.isEmpty, let c = contenuto {
            if c.starts(with: Array("%PDF".utf8)) { n += ".pdf" }
            else if c.starts(with: [0x50, 0x4B]) { n += ".zip" }
            else if c.first == 0x30 { n += ".p7m" }
            else if c.starts(with: Array("<?xml".utf8)) { n += ".xml" }
        }
        return n
    }
}
