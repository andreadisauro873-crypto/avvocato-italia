# Avvocato Italia – plugin per Claude (versione 0.1, MVP)

Plugin per avvocati che fa cercare a Claude giurisprudenza e normativa italiana ed europea **sulle fonti ufficiali**, verifica le citazioni e indica per ogni fonte il livello di affidabilità. Regola di base: Claude non deve mai inventare una sentenza. Ogni citazione esce con link alla fonte e con uno stato: VERIFICATA, DA RISCONTRARE oppure NON VERIFICATA.

## Cosa contiene

| Componente | Cosa fa |
|---|---|
| `/cerca-sentenze <tema>` | Ricerca giurisprudenziale con orientamento prevalente, contrasti e Sezioni Unite, citazioni verificate |
| `/verifica-citazioni <testo o file>` | Controlla che le sentenze e le norme citate in un atto esistano e siano corrette |
| `/norma <riferimento>` | Testo ufficiale e vigente di una norma (Normattiva, GU, EUR-Lex) |
| `/fonti` | Elenco delle fonti, livello di affidabilità e limiti di copertura |
| Skill automatiche | `ricerca-giurisprudenza`, `verifica-citazioni`, `ricerca-normativa`: Claude le usa da solo quando fai domande giuridiche |
| Server MCP `fonti-giuridiche-it` | 6 strumenti: catalogo fonti, riconoscimento citazioni (Cassazione, Corte cost., CdS, TAR, CGUE, ECLI, leggi, codici), link Normattiva, ricerche limitate ai siti ufficiali, valutazione affidabilità di un URL, lettura del testo da siti ufficiali |

Il server usa solo Python 3 standard: non servono librerie né chiavi API.

## Fonti e livelli di affidabilità

- **A, ufficiali**: Normattiva, Gazzetta Ufficiale, Cassazione (SentenzeWeb/Italgiure), Corte costituzionale, Giustizia amministrativa (CdS, TAR, CGARS), Corte dei conti, giustizia tributaria (banca dati MEF), Garante privacy, AGCM, ANAC, Agenzia Entrate, Senato e Camera, EUR-Lex, CURIA, HUDOC (CEDU).
- **B, istituzionali non ufficiali**: siti dei singoli tribunali e Corti d'appello, altri siti `.gov.it`.
- **C, editoria giuridica**: riviste e banche dati (DeJure, One Legale, Leggi d'Italia, Altalex, Il Caso.it, Sistema Penale...). Servono a trovare gli estremi, che poi vanno riscontrati sulla fonte A. Il plugin non scarica da questi siti.
- **D, non verificabili**: blog, forum, siti commerciali. Non si citano.

## Installazione

### Dall'app Claude (senza terminale)

1. Apri l'app Claude sul computer, vai su **Personalizza > Plugin**.
2. Scegli **Aggiungi > Carica plugin** e seleziona il file `avvocato-italia.zip`.
   In alternativa, quando il plugin sarà su GitHub: **Aggiungi marketplace** e incolla l'indirizzo del repository.
3. Il server delle fonti è un piccolo programma Python: funziona nelle sessioni Cowork che girano sul tuo computer e in Claude Code. Serve **Python 3.9 o successivo** (su Mac è già presente; su Windows installarlo da python.org e, se `python3` non esiste, usare `python` nel file `.mcp.json`).

### Da Claude Code (terminale)

```
/plugin marketplace add /percorso/di/plugin-avvocato
/plugin install avvocato-italia@studio-legale
```

Poi `/mcp` deve mostrare `fonti-giuridiche-it` connesso. Prova: `/cerca-sentenze responsabilità del custode ex art. 2051 c.c.`

Test tecnico facoltativo: `python3 tests/test_server.py`.

## Collaudo sui siti reali (29 novembre 2026)

Verificati aprendo i link costruiti dal plugin: Normattiva (codice civile, penale, procedura civile e penale, Costituzione, leggi con data o solo anno), scheda pronuncia della Corte costituzionale, EUR-Lex per CELEX, CURIA/InfoCuria per numero di causa, SentenzeWeb raggiungibile. Unico link che non apre l'articolo: c.p.a. (si apre l'atto, poi va scelto l'allegato 1).

## Limiti onesti

- **Non esiste un archivio pubblico di "ogni sentenza"**. Gran parte delle sentenze di merito (tribunali, Corti d'appello, giudici di pace) non viene pubblicata; SentenzeWeb copre solo gli ultimi anni della Cassazione; gli archivi completi e le massime ufficiali sono in banche dati a pagamento.
- SentenzeWeb e il portale della Giustizia amministrativa funzionano con moduli di ricerca senza API pubblica: il plugin li raggiunge tramite ricerca web e, quando non basta, ti dice esattamente cosa inserire nel modulo.
- I link Normattiva vengono costruiti dagli estremi: se manca la data completa dell'atto il link potrebbe non aprirsi; il plugin lo segnala.
- Il plugin aiuta, non sostituisce il controllo professionale: rileggi sempre la pronuncia prima di citarla in un atto.
- Rispetta le condizioni d'uso dei siti: una richiesta ogni 2 secondi per sito, nessun accesso a contenuti riservati.

## Prossimi passi proposti

1. Connettore alle banche dati in abbonamento dello studio (DeJure, One Legale, Leggi d'Italia), se l'editore offre un'API o un accesso autorizzato.
2. Indice locale degli open data della Corte costituzionale e di EUR-Lex (SPARQL) per ricerche per parola chiave senza passare dal motore di ricerca.
3. Archivio personale dello studio: indicizzazione delle sentenze di merito che lo studio già possiede (PDF), così diventano ricercabili insieme alle fonti pubbliche.
4. Controllo automatico della vigenza: avviso se un articolo citato è stato modificato o dichiarato illegittimo dopo una certa data.
5. Estensione ad altri paesi UE tramite ECLI ed e-Justice.
