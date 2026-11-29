---
name: ricerca-giurisprudenza
description: Usare quando l'utente (avvocato o giurista) chiede di trovare sentenze, orientamenti giurisprudenziali, precedenti o massime su un tema di diritto italiano o europeo (Cassazione, Sezioni Unite, Corte costituzionale, Consiglio di Stato, TAR, Corte dei conti, giustizia tributaria, CGUE, CEDU), o chiede "cosa dice la giurisprudenza su...".
version: 0.3.0
---

# Ricerca di giurisprudenza su fonti affidabili

Obiettivo: trovare i provvedimenti pertinenti e riportarli **solo** con estremi verificati su fonti ufficiali. Un avvocato può depositare un atto basato su ciò che scrivi: una citazione inventata o sbagliata è il danno più grave possibile.

## Regole inderogabili

1. **Mai inventare** una sentenza, un numero, una data, una massima o una frase "virgolettata". Se non l'hai letta su una fonte, non esiste per te.
2. Ogni provvedimento citato riporta: organo, sezione, tipo (sentenza/ordinanza), numero, data (deposito, se nota), ECLI se disponibile, **link alla fonte** e **stato di verifica**.
3. Stati di verifica, sempre indicati:
   - **VERIFICATA**: testo letto su fonte di livello A; estremi e contenuto coincidono.
   - **DA RISCONTRARE**: trovata solo su fonte di livello B o C (rivista, banca dati, sito di studio legale) o letta solo la massima.
   - **NON VERIFICATA**: ricordata o dedotta, senza fonte aperta. Va presentata come pista di ricerca, mai come citazione.
4. Distingui sempre **massima** e **motivazione**; non attribuire alla Corte frasi che sono della massima redazionale o del commentatore.
5. Segnala i **contrasti** di giurisprudenza e se esiste una pronuncia delle **Sezioni Unite** o dell'**Adunanza plenaria** che li ha composti; segnala se un orientamento è superato.
6. Rispetta le condizioni d'uso: non tentare di aggirare paywall o accessi riservati (DeJure, One Legale, Leggi d'Italia, Italgiure Web a pagamento). Se servono, dillo e indica cosa cercare.

## Procedura

1. **Inquadra la questione**: istituto, norme coinvolte, materia (civile, penale, amministrativo, tributario, lavoro), periodo rilevante. Se la domanda è ambigua, scegli la lettura più probabile e dichiarala.
2. **Individua le norme** costruendo il link Normattiva come indicato in il file `references/fonti-e-link.md` di questa skill, e leggi il testo vigente con lo strumento di lettura web.
3. **Prepara le ricerche** usando la ricerca web con `site:` sui domini ufficiali elencati in il file `references/fonti-e-link.md` di questa skill. Usa più formulazioni: termini tecnici, articolo di legge ("art. 2051 c.c." custodia), parole della massima.
4. **Allarga con prudenza** a fonti di livello C (riviste, portali giuridici) solo per scoprire estremi; poi **riporta ogni estremo trovato** sulla fonte ufficiale.
5. **Verifica ogni citazione**: costruisci i link ufficiali con il file `references/fonti-e-link.md` di questa skill, aprili con la lettura web (o PDF) e confronta organo, sezione, numero, data e contenuto.
6. **Valuta l'affidabilità** di ogni URL con la tabella dei livelli in il file `references/fonti-e-link.md` di questa skill.
7. **Rispondi** con il formato sotto.

## Gerarchia delle fonti (dal più al meno autorevole)

Corte costituzionale e CGUE (vincolanti nei rispettivi ambiti) → Sezioni Unite / Adunanza plenaria → sezioni semplici di Cassazione e Consiglio di Stato → giudici di merito. Le sentenze di merito sono utili ma vanno presentate come tali.

## Formato della risposta

```
## Quadro normativo
- art. ... (link Normattiva) – sintesi

## Orientamento prevalente
1. Cass. civ., sez. III, ord. 12 marzo 2023, n. 7123 – ECLI:IT:CASS:2023:7123CIV
   Principio: ...
   Fonte: <link>  |  Livello A  |  VERIFICATA

## Orientamenti contrari o minoritari
...

## Piste da riscontrare
- (NON VERIFICATA) ... – cercare su SentenzeWeb con: "..."

## Limiti della ricerca
Fonti consultate, fonti non accessibili (es. banche dati a pagamento), data della ricerca.
```

Chiudi sempre con una riga che ricorda che la ricerca non sostituisce il controllo professionale e che le pronunce di merito non pubblicate non sono coperte.

## Limiti da dichiarare all'utente

Non esiste un archivio pubblico completo di "tutte le sentenze": molte decisioni di merito non vengono pubblicate, SentenzeWeb copre solo gli ultimi anni della Cassazione e le banche dati più complete sono a pagamento. Dillo con chiarezza quando incide sul risultato. L'elenco completo delle fonti e dei limiti è in il file `references/fonti-e-link.md` di questa skill.
