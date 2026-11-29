import Foundation

/// Esito del controllo di una citazione.
public struct EsitoCitazione: Hashable, Identifiable, Sendable {
    public enum Stato: String, Hashable, Sendable {
        /// Trovata nelle fonti ufficiali, o norma senza segnali di modifica.
        case corretta
        /// Norma con segnali di abrogazione, modifica o illegittimità.
        case daControllare
        /// Pronuncia non trovata nell'archivio ufficiale di Lex Pro.
        case nonTrovata
        /// Fonte non ancora coperta dall'archivio: va verificata a mano.
        case verificaManuale
    }

    public let citazione: Citazione
    public let stato: Stato
    public let dettaglio: String
    public let link: URL?
    public var id: String { citazione.id }
}

/// Controlla le citazioni di un atto con il servizio Lex Pro.
///
/// Al servizio arrivano solo gli estremi (numero, anno, articolo), mai il testo dell'atto.
public struct VerificatoreAtto: Sendable {
    public let cliente: ClienteLexPro

    public init(cliente: ClienteLexPro) {
        self.cliente = cliente
    }

    public func verifica(_ citazioni: [Citazione],
                         avanzamento: (@Sendable (Int, Int) async -> Void)? = nil) async -> [EsitoCitazione] {
        var esiti: [EsitoCitazione] = []
        for (i, c) in citazioni.enumerated() {
            esiti.append(await verifica(c))
            await avanzamento?(i + 1, citazioni.count)
        }
        return esiti
    }

    public func verifica(_ c: Citazione) async -> EsitoCitazione {
        do {
            switch c.tipo {
            case .corteCostituzionale:
                return try await verificaPronuncia(c, fonte: "corte_costituzionale",
                                                   segno: { e in e.contains("COST:\(c.anno ?? ""):\(c.numero ?? ""))") })
            case .cassazione, .giustiziaAmministrativa:
                return try await verificaPronuncia(c, fonte: nil, segno: { e in
                    guard let n = c.numero, let a = c.anno else { return false }
                    return e.contains("\(n)/\(a)") || e.contains(":\(a):\(n)")
                })
            case .articoloCodice:
                guard let codice = c.codice else { return manuale(c, "Codice non riconosciuto.") }
                return esitoVigenza(c, try await cliente.controllaVigenza(codice: codice, articolo: c.articolo))
            case .atto:
                guard let tipo = c.tipoAtto, let numero = c.numero, let data = c.dataAtto else {
                    return manuale(c, "Manca la data completa dell'atto: Lex non può individuarlo con certezza.")
                }
                return esitoVigenza(c, try await cliente.controllaVigenza(atto: tipo, numero: numero, data: data))
            }
        } catch {
            return manuale(c, "Controllo non riuscito: \(error.localizedDescription)")
        }
    }

    private func verificaPronuncia(_ c: Citazione, fonte: String?, segno: (String) -> Bool) async throws -> EsitoCitazione {
        guard let numero = c.numero, let anno = c.anno else { return manuale(c, "Estremi incompleti.") }
        let r = try await cliente.cercaArchivio("\(numero) \(anno)", fonte: fonte, limite: 30)
        if let p = r.risultati.first(where: { segno($0.estremi) }) {
            return EsitoCitazione(citazione: c, stato: .corretta,
                                  dettaglio: "Trovata nelle fonti ufficiali: \(p.estremi), \(p.data).",
                                  link: URL(string: p.url))
        }
        if c.tipo == .corteCostituzionale {
            return EsitoCitazione(citazione: c, stato: .nonTrovata,
                                  dettaglio: "Nessuna pronuncia con questi estremi nell'archivio ufficiale di Lex Pro. Può essere un errore di battitura o una citazione inventata: controllate sul sito della Corte prima del deposito.",
                                  link: c.linkUfficiale)
        }
        return manuale(c, "L'archivio di Lex Pro non copre ancora questa fonte: verificatela sul sito ufficiale.")
    }

    private func esitoVigenza(_ c: Citazione, _ v: EsitoVigenza) -> EsitoCitazione {
        let link = v.url.flatMap(URL.init(string:)) ?? c.linkUfficiale
        if let errore = v.errore { return manuale(c, errore) }
        let segnali = v.segnali ?? []
        if segnali.isEmpty {
            return EsitoCitazione(citazione: c, stato: .corretta,
                                  dettaglio: "Testo vigente su Normattiva senza segnali di modifica.", link: link)
        }
        return EsitoCitazione(citazione: c, stato: .daControllare,
                              dettaglio: "Segnali nel testo vigente: \(segnali.joined(separator: "; ")). Verificate la multivigenza.",
                              link: link)
    }

    private func manuale(_ c: Citazione, _ testo: String) -> EsitoCitazione {
        EsitoCitazione(citazione: c, stato: .verificaManuale, dettaglio: testo, link: c.linkUfficiale)
    }
}
