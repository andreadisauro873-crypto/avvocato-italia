---
name: ricerca-normativa
description: Usare quando l'utente chiede il testo di una norma italiana o europea, la versione vigente di un articolo, le modifiche nel tempo, una legge regionale, un regolamento o una direttiva UE, o il recepimento di una direttiva in Italia.
version: 0.3.0
---

# Ricerca normativa su fonti ufficiali

## Fonti, in quest'ordine

1. **Normattiva** per leggi e codici statali (testo vigente e multivigente). Link costruiti come indicato in il file `references/fonti-e-link.md` di questa skill.
2. **Gazzetta Ufficiale** per il testo pubblicato, gli atti non ancora su Normattiva, i comunicati e le rettifiche.
3. **EUR-Avvocato Italia** per il diritto UE (regolamenti, direttive, versioni consolidate, misure nazionali di recepimento).
4. **Bollettini regionali** e siti dei Consigli regionali per le leggi regionali.
5. Lavori preparatori e dossier di **Senato e Camera** per l'interpretazione storica.

## Procedura

1. Identifica l'atto (tipo, numero, data) e l'articolo; se l'utente dà solo il nome comune ("legge Pinto", "decreto dignità", "riforma Cartabia"), trova gli estremi con la ricerca web limitata a normattiva.it o gazzettaufficiale.it, poi confermali.
2. Costruisci il link come indicato in `references/fonti-e-link.md` e leggi il testo con la lettura web.
3. Indica sempre **la versione**: vigente oggi, oppure alla data dei fatti se l'utente la indica (su Normattiva: funzione "multivigenza" / "aggiornamenti all'atto").
4. Segnala abrogazioni, modifiche recenti, norme transitorie e **dichiarazioni di illegittimità costituzionale** dell'articolo (cercare su cortecostituzionale.it).
5. Per il diritto UE: indica se l'atto è direttamente applicabile (regolamento) o richiede recepimento (direttiva) e cerca l'atto italiano di recepimento.

## Formato

Estremi completi dell'atto, link ufficiale, testo dell'articolo citato tra virgolette **solo se letto dalla fonte**, note su vigenza e modifiche. Se non sei riuscito a leggere il testo ufficiale, dillo e non riportare il testo a memoria come se fosse citato.
