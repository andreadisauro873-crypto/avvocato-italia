import Foundation

/// Una citazione giuridica trovata in un testo.
///
/// Il riconoscimento avviene tutto sul Mac: il testo dell'atto non viene mai inviato.
public struct Citazione: Hashable, Identifiable, Sendable {
    public enum Tipo: String, Hashable, Sendable, CaseIterable {
        case cassazione = "Cassazione"
        case corteCostituzionale = "Corte costituzionale"
        case giustiziaAmministrativa = "Giustizia amministrativa"
        case atto = "Atto normativo"
        case articoloCodice = "Articolo di codice"
    }

    public let tipo: Tipo
    /// Il testo così come scritto nell'atto.
    public let testo: String
    /// Posizione nel testo (UTF-16, come NSRange).
    public let posizione: NSRange
    public let numero: String?
    public let anno: String?
    /// "civile" o "penale" per la Cassazione, se indicata.
    public let materia: String?
    public let sezioniUnite: Bool
    /// Organo per la giustizia amministrativa (es. "Cons. Stato", "TAR Lazio").
    public let organo: String?
    /// Sigla del codice per gli articoli (es. "c.c.").
    public let codice: String?
    public let articolo: String?
    public let tipoAtto: Normattiva.TipoAtto?
    public let dataAtto: Giorno?
    public let avvertenze: [String]

    /// Chiave che identifica la stessa citazione scritta in modi diversi.
    public var id: String {
        switch tipo {
        case .cassazione: return "CASS-\(materia ?? "?")-\(numero ?? "")-\(anno ?? "")"
        case .corteCostituzionale: return "COST-\(numero ?? "")-\(anno ?? "")"
        case .giustiziaAmministrativa: return "GA-\((organo ?? "").lowercased())-\(numero ?? "")-\(anno ?? "")"
        case .atto: return "ATTO-\(tipoAtto?.rawValue ?? "")-\(numero ?? "")-\(dataAtto?.description ?? anno ?? "")"
        case .articoloCodice: return "ART-\(codice ?? "")-\(articolo ?? "")"
        }
    }

    /// Dove verificarla a mano sul sito ufficiale.
    public var linkUfficiale: URL? {
        switch tipo {
        case .cassazione:
            return URL(string: "https://www.italgiure.giustizia.it/sncass/")
        case .corteCostituzionale:
            guard let numero, let anno else { return nil }
            return URL(string: "https://www.cortecostituzionale.it/scheda-pronuncia/\(anno)/\(numero)")
        case .giustiziaAmministrativa:
            return URL(string: "https://www.giustizia-amministrativa.it/")
        case .atto:
            guard let tipoAtto, let numero, let dataAtto else { return nil }
            return Normattiva.atto(tipoAtto, numero: numero, data: dataAtto).url
        case .articoloCodice:
            guard let codice else { return nil }
            return Normattiva.articolo(articolo, codice: codice)?.url
        }
    }

    /// Descrizione breve, es. "Cass. civ. n. 26972/2008".
    public var titolo: String {
        switch tipo {
        case .cassazione:
            var s = "Cass."
            if materia == "civile" { s += " civ." } else if materia == "penale" { s += " pen." }
            if sezioniUnite { s += " Sez. Un." }
            return s + " n. \(numero ?? "?")/\(anno ?? "?")"
        case .corteCostituzionale:
            return "Corte cost. n. \(numero ?? "?")/\(anno ?? "?")"
        case .giustiziaAmministrativa:
            return "\(organo ?? "Giust. amm.") n. \(numero ?? "?")/\(anno ?? "?")"
        case .atto:
            let nome = tipoAtto?.nome ?? "Atto"
            if let dataAtto { return "\(nome) \(dataAtto.testo), n. \(numero ?? "?")" }
            return "\(nome) n. \(numero ?? "?")" + (anno.map { "/\($0)" } ?? "")
        case .articoloCodice:
            return "Art. \(articolo ?? "?") \(codice ?? "")"
        }
    }
}

/// Riconosce le citazioni in un testo, con le stesse regole del plugin Avvocato Italia.
public enum EstrattoreCitazioni {

    static let reCassazione = regex(
        #"\bCass(?:azione)?\.?\s*,?\s*"#
        + #"(?<mat>civ(?:ile)?\.?|pen(?:ale)?\.?|lav\.?|trib\.?)?\s*,?\s*"#
        + #"(?<sez>(?:sez(?:ione|\.)?\s*(?:un(?:ite)?\.?|[IVX]+|\d+|lav(?:oro)?\.?|trib\.?|[IVX]+-\d)\s*|S\.?\s?U\.?\s*|SS\.?\s?UU\.?\s*))?,?\s*"#
        + #"(?:(?:sent(?:enza)?|ord(?:inanza)?)\.?\s*)?,?\s*"#
        + #"(?:(?:del\s+|dep\.\s*)?(?<data>\d{1,2}[./-]\d{1,2}[./-]\d{2,4}|\d{1,2}\s+\w+\s+\d{4}))?\s*,?\s*"#
        + #"n\.?\s*(?<num>\d{1,6})(?:\s*/\s*(?<anno>\d{2,4}))?"#)

    /// "Corte cost. 11 luglio 2003, n. 233": la data per esteso prima del numero.
    static let reCorteCostituzionaleData = regex(
        #"\bC(?:orte)?\.?\s*cost(?:ituzionale)?\.?\s*,?\s*(?:sent(?:enza)?|ord(?:inanza)?)?\.?\s*,?\s*(?:del\s+)?"#
        + #"\d{1,2}\s+(?:gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre)\s+(?<anno>\d{4})\s*,?\s*"#
        + #"n\.?\s*(?<num>\d{1,4})\b"#)

    static let reCorteCostituzionale = regex(
        #"\bC(?:orte)?\.?\s*cost(?:ituzionale)?\.?\s*,?\s*(?<tipo>sent(?:enza)?|ord(?:inanza)?)?\.?\s*"#
        + #"(?:n\.?\s*)?(?<num>\d{1,4})\s*(?:/|del(?:l')?\s*)(?<anno>\d{4})"#)

    static let reGiustiziaAmministrativa = regex(
        #"\b(?<org>Cons(?:iglio)?\.?\s*(?:di\s*)?St(?:ato)?\.?|T\.?A\.?R\.?\s*[A-Za-zÀ-ú' ,]{0,30}?|C\.?G\.?A\.?R\.?S\.?)\s*,?\s*"#
        + #"(?:(?:sez(?:ione|\.)?\s*(?<sez>[IVX]+|\d+|ad\.?\s*plen\.?|[A-Za-z-]+)|Ad\.?\s*plen(?:aria)?\.?)\s*,?\s*)?"#
        + #"(?:sent(?:enza)?\.?\s*|ord(?:inanza)?\.?\s*)?(?:\d{1,2}[./-]\d{1,2}[./-]\d{2,4}\s*,?\s*)?"#
        + #"n\.?\s*(?<num>\d{1,6})\s*/\s*(?<anno>\d{4})"#)

    static let reAtto = regex(
        #"\b(?<tipo>legge|l\.|d\.\s?lgs\.?|decreto legislativo|d\.\s?l\.|decreto[- ]legge|d\.\s?p\.\s?r\.|r\.\s?d\.)\s*"#
        + #"(?:(?<g>\d{1,2})\s+(?<m>gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre)\s+(?<a>\d{4})\s*,?\s*)?"#
        + #"n\.?\s*(?<num>\d{1,5})(?:\s*/\s*(?<anno>\d{4}))?"#)

    static let reArticolo = regex(
        #"\bart(?:t)?\.?\s*(?<art>\d{1,4}(?:[-\s]?(?:bis|ter|quater|quinquies|sexies|septies|octies|novies|decies))?)"#
        + #"(?:\s*,?\s*(?:comma|co\.|c\.)\s*\d+)?\s*,?\s*"#
        + #"(?<cod>c\.\s?p\.\s?c\.|c\.\s?p\.\s?p\.|c\.\s?p\.\s?a\.|c\.\s?c\.\s?i\.\s?i\.|c\.\s?c\.|c\.\s?p\.|cost\.|c\.\s?d\.\s?s\.|cod\.\s?civ\.|cod\.\s?pen\.|codice civile|codice penale|Costituzione|tuir|t\.u\.i\.r\.)"#)

    private static func regex(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    /// Tutte le citazioni del testo, senza doppioni, nell'ordine in cui compaiono.
    public static func estrai(da testo: String) -> [Citazione] {
        let ns = testo as NSString
        let tutto = NSRange(location: 0, length: ns.length)
        var trovate: [Citazione] = []

        func gruppo(_ m: NSTextCheckingResult, _ nome: String) -> String? {
            let r = m.range(withName: nome)
            guard r.location != NSNotFound else { return nil }
            let s = ns.substring(with: r).trimmingCharacters(in: .whitespaces)
            return s.isEmpty ? nil : s
        }
        func intero(_ m: NSTextCheckingResult) -> String {
            ns.substring(with: m.range).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        for m in reCassazione.matches(in: testo, range: tutto) {
            let mat = gruppo(m, "mat")?.lowercased() ?? ""
            let sez = gruppo(m, "sez") ?? ""
            // Anno dopo la barra, oppure dalla data scritta prima del numero.
            guard let anno = gruppo(m, "anno").map(anno4) ?? gruppo(m, "data").flatMap(annoDellaData)
            else { continue }
            let materia: String? = mat.hasPrefix("pen") ? "penale" : (mat.isEmpty ? nil : "civile")
            let su = sez.range(of: #"un|s\.?\s?u|ss"#, options: [.regularExpression, .caseInsensitive]) != nil
            var avv: [String] = []
            if materia == nil {
                avv.append("Materia (civile o penale) non indicata: lo stesso numero può esistere in entrambe le sezioni.")
            }
            trovate.append(Citazione(
                tipo: .cassazione, testo: intero(m), posizione: m.range,
                numero: gruppo(m, "num"), anno: anno,
                materia: materia, sezioniUnite: su, organo: nil, codice: nil, articolo: nil,
                tipoAtto: nil, dataAtto: nil, avvertenze: avv))
        }

        for m in reCorteCostituzionale.matches(in: testo, range: tutto)
            + reCorteCostituzionaleData.matches(in: testo, range: tutto) {
            trovate.append(Citazione(
                tipo: .corteCostituzionale, testo: intero(m), posizione: m.range,
                numero: gruppo(m, "num"), anno: gruppo(m, "anno"),
                materia: nil, sezioniUnite: false, organo: nil, codice: nil, articolo: nil,
                tipoAtto: nil, dataAtto: nil, avvertenze: []))
        }

        for m in reGiustiziaAmministrativa.matches(in: testo, range: tutto) {
            let organo = (gruppo(m, "org") ?? "")
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
            trovate.append(Citazione(
                tipo: .giustiziaAmministrativa, testo: intero(m), posizione: m.range,
                numero: gruppo(m, "num"), anno: gruppo(m, "anno"),
                materia: nil, sezioniUnite: false, organo: organo, codice: nil, articolo: nil,
                tipoAtto: nil, dataAtto: nil,
                avvertenze: organo.uppercased().hasPrefix("T") ? ["Per i TAR controllate sede e sezione."] : []))
        }

        for m in reAtto.matches(in: testo, range: tutto) {
            guard let tipo = tipoAtto(gruppo(m, "tipo") ?? "") else { continue }
            var data: Giorno?
            if let g = gruppo(m, "g").flatMap(Int.init), let a = gruppo(m, "a").flatMap(Int.init),
               let nomeMese = gruppo(m, "m")?.lowercased(),
               let mese = Giorno.nomiMesi.firstIndex(of: nomeMese).map({ $0 + 1 }),
               g >= 1, g <= Giorno.giorniNelMese(anno: a, mese: mese) {
                data = Giorno(a, mese, g)
            }
            trovate.append(Citazione(
                tipo: .atto, testo: intero(m), posizione: m.range,
                numero: gruppo(m, "num"), anno: data.map { String($0.anno) } ?? gruppo(m, "anno"),
                materia: nil, sezioniUnite: false, organo: nil, codice: nil, articolo: nil,
                tipoAtto: tipo, dataAtto: data,
                avvertenze: data == nil ? ["Manca la data completa dell'atto: indicatela per un riferimento sicuro."] : []))
        }

        for m in reArticolo.matches(in: testo, range: tutto) {
            guard let grezzo = gruppo(m, "cod"),
                  let codice = Normattiva.codice(grezzo) ?? Normattiva.codice(grezzo.replacingOccurrences(of: " ", with: ""))
                      ?? Normattiva.codice(grezzo.lowercased() == "costituzione" ? "cost." : "")
            else { continue }
            let articolo = (gruppo(m, "art") ?? "")
                .replacingOccurrences(of: #"\s+"#, with: "-", options: .regularExpression)
            trovate.append(Citazione(
                tipo: .articoloCodice, testo: intero(m), posizione: m.range,
                numero: nil, anno: nil, materia: nil, sezioniUnite: false, organo: nil,
                codice: codice.sigla, articolo: articolo,
                tipoAtto: nil, dataAtto: nil, avvertenze: []))
        }

        var viste = Set<String>()
        return trovate
            .sorted { $0.posizione.location < $1.posizione.location }
            .filter { viste.insert($0.id).inserted }
    }

    static func annoDellaData(_ data: String) -> String? {
        guard let r = data.range(of: #"\d{4}$"#, options: .regularExpression) else { return nil }
        return String(data[r])
    }

    static func anno4(_ a: String) -> String {
        guard a.count == 2, let n = Int(a) else { return a }
        let adesso = Calendar(identifier: .gregorian).component(.year, from: Date()) % 100
        return String(n <= adesso + 1 ? 2000 + n : 1900 + n)
    }

    static func tipoAtto(_ grezzo: String) -> Normattiva.TipoAtto? {
        let t = grezzo.lowercased().replacingOccurrences(of: " ", with: "")
        switch t {
        case "legge", "l.": return .legge
        case "d.lgs.", "d.lgs", "decretolegislativo": return .decretoLegislativo
        case "d.l.", "decreto-legge", "decretolegge": return .decretoLegge
        case "d.p.r.": return .dpr
        case "r.d.": return .regioDecreto
        default: return nil
        }
    }
}
