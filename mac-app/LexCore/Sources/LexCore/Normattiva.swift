import Foundation

/// Collegamenti a Normattiva tramite URN (lo stesso schema del plugin Avvocato Italia).
public enum Normattiva {

    public struct Codice: Hashable, Identifiable, Sendable {
        public let sigla: String
        public let nome: String
        public let urn: String
        public var id: String { sigla }
    }

    public static let codici: [Codice] = [
        Codice(sigla: "c.c.", nome: "Codice civile", urn: "urn:nir:stato:regio.decreto:1942-03-16;262:2"),
        Codice(sigla: "c.p.", nome: "Codice penale", urn: "urn:nir:stato:regio.decreto:1930-10-19;1398:1"),
        Codice(sigla: "c.p.c.", nome: "Codice di procedura civile", urn: "urn:nir:stato:regio.decreto:1940-10-28;1443:1"),
        Codice(sigla: "c.p.p.", nome: "Codice di procedura penale", urn: "urn:nir:stato:decreto.del.presidente.della.repubblica:1988-09-22;447"),
        Codice(sigla: "cost.", nome: "Costituzione", urn: "urn:nir:stato:costituzione:1947-12-27"),
        Codice(sigla: "c.p.a.", nome: "Codice del processo amministrativo", urn: "urn:nir:stato:decreto.legislativo:2010-07-02;104"),
        Codice(sigla: "cod. cons.", nome: "Codice del consumo", urn: "urn:nir:stato:decreto.legislativo:2005-09-06;206"),
        Codice(sigla: "c.d.s.", nome: "Codice della strada", urn: "urn:nir:stato:decreto.legislativo:1992-04-30;285"),
        Codice(sigla: "cod. privacy", nome: "Codice privacy", urn: "urn:nir:stato:decreto.legislativo:2003-06-30;196"),
        Codice(sigla: "c.c.i.i.", nome: "Codice della crisi d'impresa e dell'insolvenza", urn: "urn:nir:stato:decreto.legislativo:2019-01-12;14"),
        Codice(sigla: "cod. app.", nome: "Codice dei contratti pubblici", urn: "urn:nir:stato:decreto.legislativo:2023-03-31;36"),
        Codice(sigla: "t.u.i.r.", nome: "Testo unico imposte sui redditi", urn: "urn:nir:stato:decreto.del.presidente.della.repubblica:1986-12-22;917"),
        Codice(sigla: "t.u.b.", nome: "Testo unico bancario", urn: "urn:nir:stato:decreto.legislativo:1993-09-01;385"),
        Codice(sigla: "t.u.f.", nome: "Testo unico della finanza", urn: "urn:nir:stato:decreto.legislativo:1998-02-24;58"),
        Codice(sigla: "t.u. edilizia", nome: "Testo unico edilizia", urn: "urn:nir:stato:decreto.del.presidente.della.repubblica:2001-06-06;380"),
        Codice(sigla: "stat. lav.", nome: "Statuto dei lavoratori", urn: "urn:nir:stato:legge:1970-05-20;300"),
    ]

    static let alias: [String: String] = [
        "cc": "c.c.", "codice civile": "c.c.", "cod. civ.": "c.c.", "cod civ": "c.c.",
        "cp": "c.p.", "codice penale": "c.p.", "cod. pen.": "c.p.", "cod pen": "c.p.",
        "cpc": "c.p.c.", "codice di procedura civile": "c.p.c.", "cod. proc. civ.": "c.p.c.", "cod proc civ": "c.p.c.",
        "cpp": "c.p.p.", "codice di procedura penale": "c.p.p.", "cod. proc. pen.": "c.p.p.", "cod proc pen": "c.p.p.",
        "cost": "cost.", "costituzione": "cost.",
        "cpa": "c.p.a.", "codice del processo amministrativo": "c.p.a.",
        "codice del consumo": "cod. cons.", "cod. consumo": "cod. cons.", "cod cons": "cod. cons.",
        "cds": "c.d.s.", "codice della strada": "c.d.s.",
        "codice privacy": "cod. privacy", "cod privacy": "cod. privacy",
        "ccii": "c.c.i.i.", "codice della crisi": "c.c.i.i.",
        "codice appalti": "cod. app.", "codice dei contratti pubblici": "cod. app.", "cod app": "cod. app.",
        "tuir": "t.u.i.r.", "tub": "t.u.b.", "tuf": "t.u.f.",
        "tu edilizia": "t.u. edilizia", "statuto dei lavoratori": "stat. lav.", "stat lav": "stat. lav.",
    ]

    public enum TipoAtto: String, CaseIterable, Identifiable, Sendable {
        case legge = "legge"
        case decretoLegislativo = "decreto.legislativo"
        case decretoLegge = "decreto.legge"
        case dpr = "decreto.del.presidente.della.repubblica"
        case regioDecreto = "regio.decreto"
        public var id: String { rawValue }

        public var nome: String {
            switch self {
            case .legge: return "Legge"
            case .decretoLegislativo: return "Decreto legislativo"
            case .decretoLegge: return "Decreto-legge"
            case .dpr: return "D.P.R."
            case .regioDecreto: return "Regio decreto"
            }
        }
    }

    public struct Riferimento: Hashable, Sendable {
        public let titolo: String
        public let url: URL
        public let avvertenza: String?
    }

    static let suffissiLatini = "bis|ter|quater|quinquies|sexies|septies|octies|novies|decies"

    static func suffissoArticolo(_ articolo: String?) -> String {
        guard let articolo else { return "" }
        let a = articolo.lowercased().replacingOccurrences(of: " ", with: "")
        let regex = try! NSRegularExpression(pattern: "^(\\d+)-?(\(suffissiLatini))?")
        let range = NSRange(a.startIndex..., in: a)
        guard let m = regex.firstMatch(in: a, range: range),
              let numero = Range(m.range(at: 1), in: a) else { return "" }
        var s = "~art" + String(a[numero])
        if let latino = Range(m.range(at: 2), in: a) { s += String(a[latino]) }
        return s
    }

    static func url(_ urn: String) -> URL {
        URL(string: "https://www.normattiva.it/uri-res/N2Ls?" + urn)!
    }

    public static func codice(_ sigla: String) -> Codice? {
        let s = sigla.trimmingCharacters(in: .whitespaces).lowercased()
        let chiave = codici.first(where: { $0.sigla == s })?.sigla
            ?? alias[s] ?? alias[s.replacingOccurrences(of: ".", with: "")]
        return codici.first(where: { $0.sigla == chiave })
    }

    /// Link a un articolo di codice, es. articolo "2059", codice "c.c.".
    public static func articolo(_ articolo: String?, codice sigla: String) -> Riferimento? {
        guard let c = codice(sigla) else { return nil }
        let titolo = articolo.map { "Art. \($0) \(c.sigla) · \(c.nome)" } ?? c.nome
        let avvertenza = c.sigla == "c.p.a."
            ? "Il c.p.a. è l'allegato 1 del d.lgs. 104/2010: se il link non apre l'articolo, aprite l'allegato 1 dalla pagina dell'atto."
            : nil
        return Riferimento(titolo: titolo, url: url(c.urn + suffissoArticolo(articolo)), avvertenza: avvertenza)
    }

    /// Link a un atto, es. legge 18 giugno 2009, n. 69.
    public static func atto(_ tipo: TipoAtto, numero: String, data: Giorno, articolo: String? = nil) -> Riferimento {
        let urn = "urn:nir:stato:\(tipo.rawValue):\(data);\(numero.trimmingCharacters(in: .whitespaces))"
        var titolo = "\(tipo.nome) \(data.testo), n. \(numero)"
        if let articolo, !articolo.isEmpty { titolo = "Art. \(articolo) · " + titolo }
        return Riferimento(titolo: titolo, url: url(urn + suffissoArticolo(articolo)),
                           avvertenza: "Controllate la versione vigente alla data dei fatti (multivigenza di Normattiva).")
    }

    /// Riconosce scritture come "art. 2059 c.c.", "2043 cc", "art. 360-bis cpc", "art. 32 Cost.".
    public static func interpreta(_ testo: String) -> Riferimento? {
        let t = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = "^(?:artt?\\.?|articolo)?\\s*(\\d+(?:\\s*-?\\s*(?:\(suffissiLatini)))?)\\s*,?\\s*(?:del(?:la)?\\s+)?(.+)$"
        let regex = try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        let range = NSRange(t.startIndex..., in: t)
        guard let m = regex.firstMatch(in: t, range: range),
              let rArt = Range(m.range(at: 1), in: t),
              let rCod = Range(m.range(at: 2), in: t) else {
            if let c = codice(t) { return articolo(nil, codice: c.sigla) }
            return nil
        }
        let numero = String(t[rArt]).replacingOccurrences(of: " ", with: "")
        return articolo(numero, codice: String(t[rCod]))
    }
}
