import Foundation

/// Modelli di atti e lettere con segnaposti tra doppie graffe, es. {{cliente}}.
public struct ModelloAtto: Identifiable, Hashable, Sendable {
    public let id: String
    public let titolo: String
    public let categoria: String
    public let descrizione: String
    public let testo: String

    /// Segnaposti presenti nel testo, nell'ordine in cui compaiono.
    public var campi: [String] {
        var visti: [String] = []
        var resto = testo[...]
        while let a = resto.range(of: "{{"), let b = resto[a.upperBound...].range(of: "}}") {
            let nome = String(resto[a.upperBound..<b.lowerBound])
            if !visti.contains(nome) { visti.append(nome) }
            resto = resto[b.upperBound...]
        }
        return visti
    }

    /// Sostituisce i segnaposti; quelli senza valore restano visibili tra parentesi quadre.
    public func compila(_ valori: [String: String]) -> String {
        var r = testo
        for campo in campi {
            let v = valori[campo]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            r = r.replacingOccurrences(of: "{{\(campo)}}", with: v.isEmpty ? "[\(ModelloAtto.etichetta(campo))]" : v)
        }
        return r
    }

    public static func etichetta(_ campo: String) -> String {
        etichette[campo] ?? campo.replacingOccurrences(of: "_", with: " ")
    }

    static let etichette: [String: String] = [
        "avvocato": "Avvocato", "pec_avvocato": "PEC dell'avvocato", "foro": "Foro di iscrizione",
        "cf_avvocato": "C.F. dell'avvocato", "studio": "Indirizzo dello studio",
        "cliente": "Cliente", "cf_cliente": "C.F. del cliente", "controparte": "Controparte",
        "pec_controparte": "PEC della controparte", "ufficio": "Ufficio giudiziario", "numero_rg": "Numero di ruolo",
        "atto_notificato": "Atto notificato", "data": "Data", "luogo": "Luogo", "importo": "Importo",
        "termine_giorni": "Giorni per adempiere", "causale": "Causale", "documento": "Documento",
    ]

    public static let elenco: [ModelloAtto] = [
        ModelloAtto(
            id: "procura", titolo: "Procura alle liti", categoria: "Atti",
            descrizione: "Procura generale alle liti per il giudizio, con elezione di domicilio digitale.",
            testo: """
            PROCURA ALLE LITI

            Io sottoscritto/a {{cliente}} (C.F. {{cf_cliente}}) delego a rappresentarmi e difendermi nel giudizio contro {{controparte}} davanti al {{ufficio}}, in ogni stato e grado, compresa la fase esecutiva e di opposizione, l'Avv. {{avvocato}} (C.F. {{cf_avvocato}}) del Foro di {{foro}}, conferendo ogni facoltà di legge, comprese quelle di conciliare, transigere, incassare e quietanzare, rinunciare e accettare rinunce agli atti, chiamare terzi in causa, proporre domande riconvenzionali e nominare sostituti.

            Eleggo domicilio presso lo studio dell'Avv. {{avvocato}} in {{studio}} e all'indirizzo di posta elettronica certificata {{pec_avvocato}}.

            Dichiaro di aver ricevuto l'informativa sul trattamento dei dati personali (Regolamento UE 2016/679) e presto il consenso al trattamento per le finalità del mandato. Dichiaro di essere stato informato della possibilità di ricorrere alla mediazione e alla negoziazione assistita e dei relativi benefici fiscali.

            {{luogo}}, {{data}}

            Firma del cliente ______________________

            È autentica
            Avv. {{avvocato}}
            """),
        ModelloAtto(
            id: "relata-pec", titolo: "Relata di notifica a mezzo PEC", categoria: "Notifiche",
            descrizione: "Relata per la notifica in proprio ai sensi dell'art. 3-bis della legge 53/1994.",
            testo: """
            RELATA DI NOTIFICA A MEZZO POSTA ELETTRONICA CERTIFICATA
            (art. 3-bis legge 21 gennaio 1994, n. 53)

            Io sottoscritto Avv. {{avvocato}} (C.F. {{cf_avvocato}}), del Foro di {{foro}}, quale difensore di {{cliente}} in forza di procura alle liti, ho notificato l'atto «{{atto_notificato}}» a {{controparte}}, trasmettendone copia informatica a mezzo posta elettronica certificata dal mio indirizzo {{pec_avvocato}}, iscritto nel registro generale degli indirizzi elettronici, all'indirizzo {{pec_controparte}}, estratto dal pubblico elenco ________________.

            {{luogo}}, {{data}}

            Avv. {{avvocato}}
            (documento firmato digitalmente)
            """),
        ModelloAtto(
            id: "attestazione", titolo: "Attestazione di conformità", categoria: "Notifiche",
            descrizione: "Attestazione di conformità della copia informatica (artt. 196-octies e 196-undecies disp. att. c.p.c.).",
            testo: """
            ATTESTAZIONE DI CONFORMITÀ
            (artt. 196-octies e 196-undecies disp. att. c.p.c.)

            Il sottoscritto Avv. {{avvocato}} (C.F. {{cf_avvocato}}), difensore di {{cliente}} nel procedimento n. {{numero_rg}} pendente davanti al {{ufficio}}, attesta che la presente copia informatica del documento «{{documento}}» è conforme all'originale/alla copia contenuta nel fascicolo informatico da cui è stata estratta.

            {{luogo}}, {{data}}

            Avv. {{avvocato}}
            (documento firmato digitalmente)
            """),
        ModelloAtto(
            id: "diffida", titolo: "Diffida e messa in mora", categoria: "Lettere",
            descrizione: "Richiesta di pagamento con costituzione in mora (art. 1219 c.c.).",
            testo: """
            Spett.le {{controparte}}
            PEC: {{pec_controparte}}

            Oggetto: diffida ad adempiere e costituzione in mora

            Scrivo in nome e per conto di {{cliente}}, che mi ha conferito mandato.

            Il mio assistito vanta nei Vostri confronti un credito di {{importo}} per {{causale}}, a oggi non pagato nonostante i solleciti.

            Con la presente Vi invito e diffido a versare la somma indicata entro {{termine_giorni}} giorni dal ricevimento, con avvertenza che in mancanza agirò in giudizio senza ulteriore avviso, con aggravio di spese a Vostro carico.

            La presente vale anche come costituzione in mora ai sensi dell'art. 1219 c.c. e come atto interruttivo della prescrizione ai sensi dell'art. 2943 c.c.

            {{luogo}}, {{data}}

            Avv. {{avvocato}}
            {{studio}} – {{pec_avvocato}}
            """),
        ModelloAtto(
            id: "mandato", titolo: "Conferimento di incarico e preventivo", categoria: "Lettere",
            descrizione: "Lettera di incarico con preventivo scritto, come richiesto dall'art. 13 della legge 247/2012.",
            testo: """
            CONFERIMENTO DI INCARICO PROFESSIONALE

            Tra {{cliente}} (C.F. {{cf_cliente}}), di seguito "cliente", e l'Avv. {{avvocato}} (C.F. {{cf_avvocato}}), con studio in {{studio}}.

            1. Oggetto. Il cliente conferisce all'avvocato l'incarico di assisterlo nella controversia con {{controparte}} {{causale}}.
            2. Compenso. Le parti concordano un compenso di {{importo}}, oltre spese generali del 15%, cassa avvocati del 4% e IVA come per legge, e oltre le spese vive documentate. Il compenso è stato pattuito per iscritto ai sensi dell'art. 13 della legge 31 dicembre 2012, n. 247.
            3. Informazioni. L'avvocato ha informato il cliente sul grado di complessità dell'incarico, sugli oneri ipotizzabili, sulla possibilità di ricorrere alla mediazione e alla negoziazione assistita e sugli estremi della polizza assicurativa professionale.
            4. Dati personali. Il cliente ha ricevuto l'informativa ai sensi del Regolamento UE 2016/679.

            {{luogo}}, {{data}}

            Il cliente ______________________      Avv. {{avvocato}} ______________________
            """),
        ModelloAtto(
            id: "istanza-visibilita", titolo: "Istanza di visibilità del fascicolo", categoria: "Atti",
            descrizione: "Istanza al giudice per consultare il fascicolo telematico prima della costituzione.",
            testo: """
            {{ufficio}}
            Procedimento n. {{numero_rg}}

            ISTANZA DI VISIBILITÀ DEL FASCICOLO TELEMATICO

            Il sottoscritto Avv. {{avvocato}} (C.F. {{cf_avvocato}}), del Foro di {{foro}}, PEC {{pec_avvocato}}, nell'interesse di {{cliente}}, chiede di essere autorizzato alla consultazione del fascicolo telematico del procedimento indicato, al fine di valutare la costituzione in giudizio.

            Allega la procura alle liti.

            {{luogo}}, {{data}}

            Avv. {{avvocato}}
            """),
    ]
}
