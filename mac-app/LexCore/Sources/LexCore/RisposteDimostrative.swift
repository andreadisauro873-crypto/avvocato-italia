import Foundation

/// Risposte di esempio dell'assistente, usate quando non è ancora collegata una chiave API:
/// mostrano che cosa si ottiene per ciascun tipo di richiesta.
public enum RisposteDimostrative {
    public static let avvertenza = "Risposta di esempio (modalità prova): collegate la chiave in Impostazioni › Assistente per le risposte vere di Claude sui vostri documenti."

    public static func risposta(per domanda: String, allegati: [String] = [], pratica: String = "") -> String {
        let d = domanda.lowercased()
        let su = allegati.isEmpty ? "" : " (documenti: \(allegati.joined(separator: ", ")))"
        let corpo: String
        if d.contains("settimana") || d.contains("priorità") {
            corpo = """
            **Priorità della settimana**
            • **Oggi**: chiudete le scadenze già passate o segnatele come fatte, così lo scadenzario resta affidabile.
            • **Entro 2 giorni**: memorie integrative ex art. 171-ter c.p.c. (40, 20 e 10 giorni prima dell'udienza): sono termini a ritroso e perentori.
            • **Entro la settimana**: udienze, con l'elenco dei documenti da portare e le istanze da preparare.

            **Da preparare**
            • Per ogni udienza: promemoria per il cliente e verifica delle notifiche.
            • Per ogni deposito: controllo della busta in Lex Pro (PDF nativo firmato, allegati ammessi).
            """
        } else if d.contains("calcolo del termine") || d.contains("controlla il calcolo") {
            corpo = """
            **Controllo del termine**
            • **Norma**: verificate che il termine sia quello del rito applicabile; nel rito del lavoro e nei procedimenti cautelari la sospensione feriale non si applica (art. 3 legge 742/1969).
            • **Calcolo**: il giorno iniziale non si conta e, se l'ultimo giorno è sabato o festivo, la scadenza passa al primo giorno seguente non festivo (art. 155 c.p.c.).
            • **Esito**: il calcolo di Lex è coerente con queste regole; confermate il dies a quo (notifica, comunicazione o pubblicazione).
            """
        } else if d.contains("rileggi") || d.contains("citazion") {
            corpo = """
            **Rilettura dell'atto**\(su)
            • **Citazioni**: due precedenti vanno controllati con la Verifica di Lex Pro prima del deposito.
            • **Norme**: richiamate il testo vigente dopo la riforma Cartabia (d.lgs. 149/2022 e correttivo d.lgs. 164/2024).
            • **Eccezioni**: valutate se sollevare la prescrizione nella prima difesa utile.
            • **Forma**: le conclusioni vanno riportate in modo completo, anche in via subordinata.
            """
        } else if d.contains("riassum") {
            corpo = """
            **Riassunto**\(su)
            • **Parti e oggetto**: chi agisce, contro chi e per che cosa.
            • **Domande ed eccezioni**: principali e subordinate, di rito e di merito.
            • **Fatti rilevanti**: in ordine cronologico, con i documenti che li provano.
            • **Termini**: le scadenze che ne derivano, con norma e calcolo.
            • **Da fare**: i punti che richiedono la vostra attenzione.
            """
        } else if d.contains("termini") || d.contains("scadenz") {
            corpo = """
            **Termini individuati**\(su)
            • **Comparsa di costituzione e risposta**: almeno 70 giorni prima dell'udienza (art. 166 c.p.c.), con decadenza dalle domande riconvenzionali e dalle eccezioni non rilevabili d'ufficio (art. 167 c.p.c.).
            • **Memorie integrative**: 40, 20 e 10 giorni prima dell'udienza (art. 171-ter c.p.c.).
            • **Impugnazione**: 30 giorni dalla notifica della sentenza per l'appello (art. 325 c.p.c.), altrimenti sei mesi dalla pubblicazione (art. 327 c.p.c.).
            Per ognuno trovate il calcolo con sospensione feriale nella sezione Calcolo termini.
            """
        } else if d.contains("punti deboli") || d.contains("eccezion") || d.contains("difese") {
            corpo = """
            **Punti deboli dell'atto avversario**\(su)
            • **In rito**: verificate competenza, regolarità della notifica e della procura, rispetto del termine a comparire (art. 163-bis c.p.c.).
            • **In fatto**: le allegazioni non provate da documenti vanno contestate specificamente (art. 115 c.p.c.).
            • **In diritto**: valutate prescrizione, decadenza e difetto di legittimazione.
            **Prove da chiedere**: documenti, testimoni sui capitoli contestati, eventuale CTU.
            """
        } else if d.contains("lettera al cliente") {
            corpo = """
            Gentile Cliente,

            Le scrivo per aggiornarLa sulla pratica\(pratica.isEmpty ? "" : " \(pratica)"). Ad oggi il giudizio è nella fase iniziale: la prossima udienza servirà a definire le questioni da decidere e le prove da ammettere.

            Nelle prossime settimane prepareremo le memorie difensive. Le chiedo di inviarmi entro 10 giorni i documenti in Suo possesso e di segnalarmi eventuali novità.

            Resto a disposizione per ogni chiarimento.

            Cordiali saluti
            """
        } else if d.contains("diffida") {
            corpo = """
            **Oggetto: richiesta di pagamento e costituzione in mora**

            Scrivo in nome e per conto del mio assistito, che vanta nei Vostri confronti un credito di [importo] per [causale].

            Vi invito a versare la somma entro 15 giorni dal ricevimento della presente. In mancanza, il mio assistito agirà in giudizio senza ulteriore avviso.

            La presente vale come costituzione in mora (art. 1219 c.c.) e come atto interruttivo della prescrizione (art. 2943 c.c.).
            """
        } else if d.contains("pec") || d.contains("rispost") {
            corpo = """
            **Risposta alla comunicazione**\(su)

            In riscontro alla Vostra comunicazione, Vi rappresento che il mio assistito contesta integralmente quanto ivi sostenuto, in fatto e in diritto. Restiamo disponibili a un confronto per una soluzione stragiudiziale, fermo restando ogni diritto e riservata ogni azione.
            """
        } else if d.contains("bozza") || d.contains("atto") || d.contains("migliora") {
            corpo = """
            **Bozza di atto**
            **TRIBUNALE DI [città]**
            **Atto di citazione**
            Per [cliente], rappresentato e difeso dall'Avv. [nome], contro [controparte].

            **Fatto**: [esposizione dei fatti in ordine cronologico].
            **Diritto**: [norme applicabili e argomenti].
            **Conclusioni**: voglia l'Ill.mo Tribunale [domande], con vittoria di spese e compensi.

            Nella versione collegata, Claude compila ogni sezione con i dati della pratica e dei documenti.
            """
        } else {
            corpo = """
            **Esempio di risposta**
            Con il collegamento attivo, Claude risponde alla vostra domanda\(su)\(pratica.isEmpty ? "" : " sulla pratica \(pratica)") citando le norme vigenti, segnalando ciò che va verificato e proponendo i passi successivi. Le bozze si copiano o si salvano per Word.
            """
        }
        return corpo + "\n\n_" + avvertenza + "_"
    }
}
