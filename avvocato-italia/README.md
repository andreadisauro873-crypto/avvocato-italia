# Avvocato Italia – ricerca giuridica italiana su fonti ufficiali

Avvocato Italia aiuta avvocati e giuristi a cercare giurisprudenza e normativa italiana ed europea **solo su fonti ufficiali** (Normattiva, Gazzetta Ufficiale, Cassazione, Corte costituzionale, Giustizia amministrativa, Corte dei conti, giustizia tributaria, EUR-Avvocato Italia, CURIA, HUDOC) e a verificare le citazioni. Ogni citazione esce con il link alla fonte, il livello di affidabilità e uno stato: VERIFICATA, DA RISCONTRARE o NON VERIFICATA. Avvocato Italia non inventa sentenze e lo dice quando una fonte non è accessibile.

## Comandi

- `/cerca-sentenze <tema>`: orientamento prevalente, contrasti, Sezioni Unite, con citazioni verificate.
- `/verifica-citazioni <testo o file>`: controlla che sentenze e norme citate in un atto esistano e siano corrette.
- `/norma <riferimento>`: testo ufficiale e vigente di una norma.
- `/fonti`: fonti consultate, livelli di affidabilità e limiti.

Le skill si attivano anche da sole quando fai domande giuridiche.

## Esempi

1. `/cerca-sentenze responsabilità del custode ex art. 2051 c.c. per caduta su marciapiede`
2. `/verifica-citazioni` incollando un paragrafo di un atto con "Cass. civ., sez. III, n. 12345/2020" e "art. 2043 c.c."
3. `/norma legge 241/1990 art. 21-octies, versione vigente`

## Requisiti

Avvocato Italia usa la ricerca web e la lettura di pagine di Claude: devono essere attive. Non servono chiavi né installazioni.

## Avvertenze

Avvocato Italia è uno strumento di ricerca e non sostituisce il parere né il controllo dell'avvocato: rileggi sempre la pronuncia prima di citarla. Non esiste un archivio pubblico completo delle sentenze (molte decisioni di merito non sono pubblicate e gli archivi completi sono a pagamento). Avvocato Italia non accede a banche dati a pagamento e rispetta le condizioni d'uso dei siti.

## la versione Plus

Nella stessa raccolta c'è `lex-plus`, con un server locale di strumenti (riconoscimento automatico delle citazioni, link Normattiva, lettura dei testi ufficiali). Richiede Python 3 e si installa da GitHub con "Aggiungi marketplace".

Licenza MIT.
