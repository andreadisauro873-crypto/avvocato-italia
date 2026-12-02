# Lex Pro per Mac

App nativa per macOS (14 Sonoma e successivi) per gli avvocati italiani. Parte gratuita, utilizzabile senza internet:

- **Oggi**: pagina iniziale con le scadenze della settimana, un termine e una norma "al volo".
- **Pratiche**: cliente, controparte, ufficio, numero di ruolo; le scadenze della pratica compaiono da sole.
- **Calcolatori**: contributo unificato (art. 13 d.P.R. 115/2002) e interessi legali anno per anno, con tassi modificabili.
- **Assistente AI** (Claude Opus 5.5 di Anthropic): riassunti di atti, termini che ne derivano, punti deboli dell'atto avversario, bozze di diffide, lettere e atti, sulla pratica scelta e sui documenti trascinati (PDF, Word, RTF, XML, anche dentro un p7m). Si usa anche da Oggi, Pratiche, Firme, Verifica di un atto, Modelli e Calcolo termini. Usa una chiave API creata su platform.claude.com con il proprio account Claude (Impostazioni › Assistente, con il pulsante «Prova il collegamento»), salvata nel Portachiavi; se il modello non è disponibile per l'account passa da sé a Claude Opus 5 o Sonnet 5.5, e ripete dopo un sovraccarico; i testi partono verso Anthropic solo quando si preme Invia e non passano dal servizio Lex Pro. Risposte in streaming, profondità regolabile, ripiego automatico lato server se il modello declina. Senza chiave risponde con esempi.
- **Firme digitali**: verifica di p7m (CAdES, anche buste annidate), PDF firmati (PAdES, con controllo delle modifiche dopo la firma), XML firmati (XAdES), marche temporali (tsd, m7m, tsr). Mostra titolare, codice fiscale, certificatore, validità, firma qualificata, ed estrae il documento firmato. I certificatori fidati si scaricano dall'elenco ufficiale AgID nelle Impostazioni.
- **Controllo deposito**: controlla la busta per il PCT (formati, firme, PDF nativi, dimensione) prima del deposito.
- **Modelli di atti**: procura, relata di notifica PEC, attestazione di conformità, diffida, mandato, istanza di visibilità, compilati con i dati dello studio e della pratica; esportazione per Word.
- **Tempo e parcelle**: cronometro (anche dalla barra dei menu), registro delle attività, grafico delle ore per pratica e preavviso di parcella.
- **Compensi**: parametri del d.m. 55/2014 per fasi, con prospetto di spese generali, cassa, IVA e ritenuta.
- **Strumenti**: conflitto di interessi su tutte le pratiche, controllo di codice fiscale, partita IVA e IBAN.
- **Cerca ovunque** (⌘K): sezioni, pratiche, scadenze, norme e azioni rapide.
- **Benvenuto** al primo avvio, con dati di esempio da caricare.
- **Calcolo termini**: termini processuali civili a giorni, mesi o anni, in avanti o a ritroso, con sospensione feriale (1–31 agosto, legge 742/1969), sabato e festivi (art. 155 c.p.c.), Pasqua e santo patrono. Spiega ogni passaggio del calcolo.
- **Scadenze**: scadenzario dello studio salvato solo sul Mac, a elenco o a calendario mensile (festivi e agosto evidenziati), con notifiche tre giorni prima e il giorno stesso, e aggiunta al Calendario.
- **Norme**: apertura di articoli e atti su Normattiva scrivendo, per esempio, "art. 2059 c.c.".
- **Barra dei menu**: ricerca rapida di una norma senza aprire la finestra principale.

Parte Pro (serve la chiave Lex Pro, da inserire in Impostazioni › Lex Pro):

- **Sentenze**: ricerca nell'archivio di pronunce ufficiali del servizio Lex Pro (`../lex-pro-server`), con il testo integrale dentro l'app.
- **Verifica di un atto**: si trascina un atto Word, PDF o RTF. Le citazioni (Cassazione, Corte costituzionale, Consiglio di Stato e TAR, leggi e decreti, articoli di codice) vengono riconosciute sul Mac; a Lex Pro vanno solo gli estremi. Esito: corretta, da controllare (norma con segnali di modifica), non trovata, da verificare a mano. Il riconoscimento delle citazioni funziona anche senza chiave.

**Dimostrazione**: con la chiave `DEMO` (o il pulsante "Prova subito con dati di esempio") Sentenze e Verifica funzionano senza rete su un piccolo archivio di pronunce reali (`LexCore/ServizioDimostrativo.swift`), con un atto di esempio che contiene citazioni corrette, una norma abrogata e una sentenza inesistente.

Da fare: abbonamenti in-app dell'App Store e archivio dello studio.

## Struttura

- `LexCore/`: la logica (date, festività, calcolo dei termini, link a Normattiva), come pacchetto Swift con le sue prove.
- `LexPro/`: l'app SwiftUI.
- `Config/`: permessi dell'app (sandbox, rete, Calendario) e `Info.plist`.
- `LexPro.xcodeproj`: il progetto da aprire con Xcode 16 o successivo.

## Provarla sul Mac

1. Installate Xcode dal Mac App Store.
2. Aprite `mac-app/LexPro.xcodeproj`.
3. In *Signing & Capabilities* scegliete il vostro Team (l'Apple Account basta per provarla sul proprio Mac).
4. Premete ⌘R.

Le prove della logica si lanciano con `swift test --package-path mac-app/LexCore`. GitHub le esegue a ogni modifica, insieme alla compilazione dell'app (`.github/workflows/mac-app.yml`).

## Da sapere

- Il calcolo dei termini è uno strumento di supporto: le regole speciali di singoli riti (lavoro, cautelari, esecuzione) e le sospensioni straordinarie vanno verificate.
- La festa nazionale del 4 ottobre (San Francesco) è inclusa dal 2026.
