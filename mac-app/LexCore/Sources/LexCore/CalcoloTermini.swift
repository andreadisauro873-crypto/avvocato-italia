import Foundation

public enum UnitaTermine: String, Codable, CaseIterable, Sendable, Identifiable {
    case giorni, mesi, anni
    public var id: String { rawValue }
}

public enum DirezioneTermine: String, Codable, CaseIterable, Sendable, Identifiable {
    /// Il termine decorre da un evento (notifica, pubblicazione…) e scade dopo.
    case aDecorrere
    /// Il termine si conta all'indietro da un evento futuro (es. udienza).
    case aRitroso
    public var id: String { rawValue }
}

public struct Termine: Hashable, Codable, Sendable {
    public var durata: Int
    public var unita: UnitaTermine
    public var direzione: DirezioneTermine
    /// Se applicare la sospensione feriale dal 1° al 31 agosto (legge 7 ottobre 1969, n. 742).
    public var sospensioneFeriale: Bool

    public init(durata: Int, unita: UnitaTermine = .giorni,
                direzione: DirezioneTermine = .aDecorrere, sospensioneFeriale: Bool = true) {
        self.durata = durata
        self.unita = unita
        self.direzione = direzione
        self.sospensioneFeriale = sospensioneFeriale
    }
}

public struct RisultatoTermine: Hashable, Sendable {
    /// Ultimo giorno utile.
    public let scadenza: Giorno
    /// Il giorno su cui cadrebbe il termine prima dello spostamento per sabato o festivo.
    public let scadenzaNaturale: Giorno
    /// Spiegazione del calcolo, passo per passo.
    public let passaggi: [String]
    /// Avvertenze per i casi in cui la giurisprudenza non è uniforme.
    public let avvertenze: [String]
}

/// Calcolo dei termini processuali civili.
///
/// Regole applicate:
/// - il giorno iniziale non si conta (art. 155, primo comma, c.p.c.);
/// - i termini a mesi o ad anni seguono il calendario comune (art. 155, secondo comma);
/// - sospensione feriale dal 1° al 31 agosto (art. 1, legge 742/1969), se applicabile;
/// - se l'ultimo giorno è festivo o sabato, il termine scade il primo giorno utile successivo
///   (art. 155, quarto e quinto comma); per i termini a ritroso si anticipa al giorno utile precedente.
public struct CalcolatoreTermini: Sendable {
    public var calendario: CalendarioFestivo

    public init(calendario: CalendarioFestivo = CalendarioFestivo()) {
        self.calendario = calendario
    }

    static func isFeriale(_ g: Giorno) -> Bool { g.mese == 8 }

    public func calcola(_ termine: Termine, da evento: Giorno) -> RisultatoTermine {
        precondition(termine.durata > 0, "La durata deve essere positiva")
        switch termine.direzione {
        case .aDecorrere: return calcolaInAvanti(termine, da: evento)
        case .aRitroso: return calcolaARitroso(termine, da: evento)
        }
    }

    // MARK: Termini a decorrere

    private func calcolaInAvanti(_ t: Termine, da evento: Giorno) -> RisultatoTermine {
        var passaggi: [String] = []
        var avvertenze: [String] = []
        var naturale: Giorno

        switch t.unita {
        case .giorni:
            passaggi.append("Il giorno di partenza (\(evento.testo)) non si conta (art. 155, primo comma, c.p.c.).")
            var x = evento
            var contati = 0
            var sospesi = 0
            while contati < t.durata {
                x = x.aggiungendo(giorni: 1)
                if t.sospensioneFeriale && Self.isFeriale(x) {
                    sospesi += 1
                    continue
                }
                contati += 1
            }
            naturale = x
            if sospesi > 0 {
                if Self.isFeriale(evento) {
                    passaggi.append("Il termine comincia a decorrere dal 1° settembre, perché la partenza cade nel periodo feriale (art. 1, legge 742/1969).")
                } else {
                    passaggi.append("Non si contano \(sospesi) giorni di sospensione feriale, dal 1° al 31 agosto (legge 742/1969).")
                }
            }
            passaggi.append("Contando \(t.durata) giorni si arriva a \(naturale.testoEsteso).")

        case .mesi, .anni:
            let mesi = t.unita == .mesi ? t.durata : t.durata * 12
            let etichetta = t.unita == .mesi
                ? (t.durata == 1 ? "1 mese" : "\(t.durata) mesi")
                : (t.durata == 1 ? "1 anno" : "\(t.durata) anni")
            var partenza = evento
            if t.sospensioneFeriale && Self.isFeriale(evento) {
                partenza = Giorno(evento.anno, 8, 31)
                passaggi.append("La partenza cade nel periodo feriale: il termine comincia a decorrere dal 1° settembre (art. 1, legge 742/1969).")
                avvertenze.append("Termine a mesi con partenza in agosto: gli orientamenti non sono uniformi. Verificate il calcolo.")
            }
            naturale = partenza.aggiungendo(mesi: mesi)
            passaggi.append("Termine di \(etichetta), secondo il calendario comune (art. 155, secondo comma, c.p.c.): si arriva a \(naturale.testo).")
            if t.sospensioneFeriale {
                var periodi = 0
                var anno = partenza.anno
                while anno <= naturale.anno {
                    let inizioFerie = Giorno(anno, 8, 1)
                    let fineFerie = Giorno(anno, 8, 31)
                    if fineFerie > partenza && inizioFerie <= naturale {
                        naturale = naturale.aggiungendo(giorni: 31)
                        periodi += 1
                    }
                    anno += 1
                }
                if periodi > 0 {
                    let giorni = periodi * 31
                    passaggi.append("Si aggiungono \(giorni) giorni di sospensione feriale (legge 742/1969): si arriva a \(naturale.testoEsteso).")
                }
            }
        }

        var scadenza = naturale
        while calendario.isNonUtile(scadenza) {
            if let motivo = calendario.motivo(scadenza) {
                passaggi.append("\(scadenza.testoEsteso.capitalizzataIniziale) \(motivo): si passa al giorno dopo.")
            }
            scadenza = scadenza.aggiungendo(giorni: 1)
        }
        passaggi.append("Ultimo giorno utile: \(scadenza.testoEsteso).")
        return RisultatoTermine(scadenza: scadenza, scadenzaNaturale: naturale,
                                passaggi: passaggi, avvertenze: avvertenze)
    }

    // MARK: Termini a ritroso

    private func calcolaARitroso(_ t: Termine, da evento: Giorno) -> RisultatoTermine {
        var passaggi: [String] = []
        var avvertenze: [String] = []
        var naturale: Giorno

        switch t.unita {
        case .giorni:
            passaggi.append("Il giorno dell'evento (\(evento.testo)) non si conta; si conta all'indietro.")
            var x = evento
            var contati = 0
            var sospesi = 0
            while contati < t.durata {
                x = x.aggiungendo(giorni: -1)
                if t.sospensioneFeriale && Self.isFeriale(x) {
                    sospesi += 1
                    continue
                }
                contati += 1
            }
            naturale = x
            if sospesi > 0 {
                passaggi.append("Non si contano \(sospesi) giorni di sospensione feriale, dal 1° al 31 agosto (legge 742/1969).")
            }
            passaggi.append("Contando \(t.durata) giorni all'indietro si arriva a \(naturale.testoEsteso).")
        case .mesi, .anni:
            let mesi = t.unita == .mesi ? t.durata : t.durata * 12
            naturale = evento.aggiungendo(mesi: -mesi)
            passaggi.append("Contando all'indietro secondo il calendario comune si arriva a \(naturale.testo).")
            if t.sospensioneFeriale {
                var anno = evento.anno
                while anno >= naturale.anno {
                    let inizioFerie = Giorno(anno, 8, 1)
                    let fineFerie = Giorno(anno, 8, 31)
                    if inizioFerie < evento && fineFerie >= naturale {
                        naturale = naturale.aggiungendo(giorni: -31)
                        passaggi.append("Si tolgono 31 giorni di sospensione feriale (legge 742/1969): si arriva a \(naturale.testoEsteso).")
                    }
                    anno -= 1
                }
            }
        }

        var scadenza = naturale
        var anticipato = false
        while calendario.isNonUtile(scadenza) {
            if let motivo = calendario.motivo(scadenza) {
                passaggi.append("\(scadenza.testoEsteso.capitalizzataIniziale) \(motivo): per un termine a ritroso si anticipa al giorno prima.")
            }
            scadenza = scadenza.aggiungendo(giorni: -1)
            anticipato = true
        }
        if anticipato {
            avvertenze.append("Per i termini a ritroso che cadono di sabato o festivo Lex anticipa per prudenza al giorno utile precedente.")
        }
        passaggi.append("Ultimo giorno utile: \(scadenza.testoEsteso).")
        return RisultatoTermine(scadenza: scadenza, scadenzaNaturale: naturale,
                                passaggi: passaggi, avvertenze: avvertenze)
    }
}

extension String {
    var capitalizzataIniziale: String {
        guard let primo = first else { return self }
        return primo.uppercased() + dropFirst()
    }
}
