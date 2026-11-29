# Lex Pro per Mac

App nativa per macOS (14 Sonoma e successivi) per gli avvocati italiani. Questa è la prima parte, gratuita e utilizzabile senza internet:

- **Calcolo termini**: termini processuali civili a giorni, mesi o anni, in avanti o a ritroso, con sospensione feriale (1–31 agosto, legge 742/1969), sabato e festivi (art. 155 c.p.c.), Pasqua e santo patrono. Spiega ogni passaggio del calcolo.
- **Scadenze**: scadenzario dello studio salvato solo sul Mac, con notifiche tre giorni prima e il giorno stesso, e aggiunta al Calendario.
- **Norme**: apertura di articoli e atti su Normattiva scrivendo, per esempio, "art. 2059 c.c.".
- **Barra dei menu**: ricerca rapida di una norma senza aprire la finestra principale.

Parte Pro (serve la chiave Lex Pro, da inserire in Impostazioni › Lex Pro):

- **Sentenze**: ricerca nell'archivio di pronunce ufficiali del servizio Lex Pro (`../lex-pro-server`), con il testo integrale dentro l'app.
- **Verifica di un atto**: si trascina un atto Word, PDF o RTF. Le citazioni (Cassazione, Corte costituzionale, Consiglio di Stato e TAR, leggi e decreti, articoli di codice) vengono riconosciute sul Mac; a Lex Pro vanno solo gli estremi. Esito: corretta, da controllare (norma con segnali di modifica), non trovata, da verificare a mano. Il riconoscimento delle citazioni funziona anche senza chiave.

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
