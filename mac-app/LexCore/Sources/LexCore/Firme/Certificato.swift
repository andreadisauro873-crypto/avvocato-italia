import Foundation

/// Dati leggibili di un certificato di firma X.509.
public struct CertificatoFirma: Hashable, Sendable, Identifiable {
    public let titolare: String
    public let nome: String?
    public let cognome: String?
    /// Dal campo serialNumber "TINIT-…" dei certificati italiani.
    public let codiceFiscale: String?
    public let organizzazione: String?
    public let ruolo: String?
    public let paese: String?
    public let emittente: String
    public let emittenteOrganizzazione: String?
    public let numeroSerie: String
    public let validoDal: Date?
    public let validoAl: Date?
    /// Dichiarato qualificato (QcCompliance, Regolamento eIDAS).
    public let qualificato: Bool
    /// Chiave su dispositivo sicuro di firma (QcSSCD / QSCD).
    public let dispositivoSicuro: Bool
    /// Uso della chiave per la firma con non ripudio.
    public let nonRipudio: Bool
    public let autofirmato: Bool
    /// Codifica DER del certificato.
    public let der: Data
    let serieGrezza: Data
    let identificativoChiave: Data?

    public var id: String { numeroSerie + emittente }

    /// Valido nel giorno indicato.
    public func valido(il data: Date) -> Bool {
        guard let dal = validoDal, let al = validoAl else { return false }
        return dal <= data && data <= al
    }

    public init?(der: Data) {
        guard let cert = try? NodoASN1.leggi(der), let tbs = cert[0], tbs.etichetta == 0x30 else { return nil }
        // Il campo versione [0] è facoltativo.
        var i = tbs[0]?.contestuale == true ? 1 : 0
        guard let serie = tbs[i] else { return nil }
        i += 2 // seriale, algoritmo
        guard let emittente = tbs[i], let validita = tbs[i + 1], let soggetto = tbs[i + 2] else { return nil }
        let s = Self.nomi(soggetto)
        let e = Self.nomi(emittente)

        self.der = cert.codifica
        self.serieGrezza = serie.contenuto
        self.numeroSerie = serie.contenuto.esadecimale
        self.titolare = s["2.5.4.3"] ?? [s["2.5.4.42"], s["2.5.4.4"]].compactMap { $0 }.joined(separator: " ")
        self.nome = s["2.5.4.42"]
        self.cognome = s["2.5.4.4"]
        let seriale = s["2.5.4.5"]
        if let seriale, let r = seriale.range(of: "TINIT-") {
            self.codiceFiscale = String(seriale[r.upperBound...])
        } else if let seriale, seriale.count == 16, seriale.allSatisfy({ $0.isLetter || $0.isNumber }) {
            self.codiceFiscale = seriale
        } else {
            self.codiceFiscale = nil
        }
        self.organizzazione = s["2.5.4.10"].flatMap { $0 == "Non presente" || $0 == "non presente" ? nil : $0 }
        self.ruolo = s["2.5.4.12"]
        self.paese = s["2.5.4.6"]
        self.emittente = e["2.5.4.3"] ?? e["2.5.4.10"] ?? "Sconosciuto"
        self.emittenteOrganizzazione = e["2.5.4.10"]
        self.validoDal = validita[0]?.data
        self.validoAl = validita[1]?.data
        self.autofirmato = emittente.codifica == soggetto.codifica

        var qualificato = false, sscd = false, nonRipudio = false
        var ski: Data?
        if let estensioni = tbs.contesto(3)?[0] {
            for est in estensioni.figli {
                guard let oid = est[0]?.oid, let valore = est.figli.last?.contenuto,
                      let interno = try? NodoASN1.leggi(valore) else { continue }
                switch oid {
                case "2.5.29.15": // keyUsage
                    let bit = interno.contenuto.count > 1 ? interno.contenuto[interno.contenuto.startIndex + 1] : 0
                    nonRipudio = bit & 0x40 != 0
                case "1.3.6.1.5.5.7.1.3": // qcStatements
                    let ids = interno.figli.compactMap { $0[0]?.oid }
                    qualificato = ids.contains("0.4.0.1862.1.1")
                    sscd = ids.contains("0.4.0.1862.1.4")
                case "2.5.29.14": // subjectKeyIdentifier
                    ski = interno.contenuto
                default:
                    break
                }
            }
        }
        self.qualificato = qualificato
        self.dispositivoSicuro = sscd
        self.nonRipudio = nonRipudio
        self.identificativoChiave = ski
    }

    /// Attributi di un Name X.501, per OID.
    private static func nomi(_ nodo: NodoASN1) -> [String: String] {
        var r: [String: String] = [:]
        for rdn in nodo.figli {
            for atv in rdn.figli {
                if let oid = atv[0]?.oid, let v = atv[1]?.testo, r[oid] == nil { r[oid] = v }
            }
        }
        return r
    }
}
