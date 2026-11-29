---
name: verifica-citazioni
description: Usare quando l'utente chiede di controllare, verificare o validare le citazioni di un atto, parere, ricorso, sentenza o bozza (es. "controlla che queste sentenze esistano", "verifica le citazioni"), oppure prima di consegnare qualsiasi testo giuridico che contiene riferimenti a sentenze o norme.
version: 0.2.0
---

# Verifica delle citazioni giuridiche

Scopo: dire per ogni citazione se è **esistente, corretta e pertinente**, con prova (link alla fonte ufficiale).

## Procedura

1. Passa l'intero testo a `analizza_citazione` (server `fonti-giuridiche-it`). Ottieni l'elenco delle citazioni riconosciute con estremi e link di verifica. Leggi comunque il testo: se ci sono citazioni scritte in forma insolita che lo strumento non ha riconosciuto, aggiungile a mano.
2. Per ogni citazione:
   - apri i link con `leggi_fonte_ufficiale` (pagine HTML) o con la lettura web/PDF di Claude;
   - se il link porta a un modulo di ricerca (SentenzeWeb, giustizia amministrativa), usa le query `site:` suggerite con la ricerca web; se non trovi nulla, indica all'utente i campi da compilare nel modulo (numero, anno, sezione);
   - confronta: organo, sezione, tipo di provvedimento, numero, anno, data, e **il principio attribuito** alla pronuncia.
   - per le norme: verifica che l'articolo esista, che il contenuto corrisponda e che la versione sia **vigente alla data rilevante** (abrogazioni, modifiche, sentenze di illegittimità costituzionale).
3. Assegna l'esito.

## Esiti

| Esito | Quando |
|---|---|
| ✅ VERIFICATA | Trovata su fonte A, estremi e contenuto coincidono |
| ⚠️ ESTREMI DA CORREGGERE | Esiste ma con un errore (sezione, data, numero, civile/penale) – indicare la correzione |
| ⚠️ CONTENUTO NON CORRISPONDENTE | Esiste ma non afferma ciò che il testo le attribuisce |
| ⚠️ NORMA MODIFICATA/ABROGATA | Testo cambiato o non più vigente |
| ❓ NON RISCONTRABILE | Non trovata sulle fonti accessibili (può essere non pubblicata o in banca dati a pagamento) |
| ❌ PROBABILMENTE INESISTENTE | Nessuna traccia su fonti ufficiali e indizi di incoerenza (es. numero fuori serie per l'anno, sezione inesistente) |

Non usare ❌ alla leggera: se l'archivio non copre quell'anno o quell'organo, l'esito corretto è ❓.

## Formato

Una tabella con: n., citazione come scritta, esito, correzione o nota, link fonte. Poi un riepilogo: quante verificate, quante da correggere, quante non riscontrabili. Mai riscrivere l'atto dell'utente senza che lo chieda: proponi le correzioni.
