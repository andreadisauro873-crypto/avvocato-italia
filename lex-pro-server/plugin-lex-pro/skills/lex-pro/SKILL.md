---
name: lex-pro
description: Usare con un abbonamento Lex Pro quando l'utente chiede ricerche di giurisprudenza nell'archivio indicizzato, il controllo della vigenza di un articolo citato, o di cercare o archiviare provvedimenti nell'archivio privato del suo studio.
version: 0.1.0
---

# Lex Pro

Valgono tutte le regole di Lex: mai inventare citazioni, ogni provvedimento con link ufficiale e stato di verifica (VERIFICATA, DA RISCONTRARE, NON VERIFICATA).

Strumenti del server `lex-pro`:
- `cerca_archivio`: prima fonte per le ricerche di giurisprudenza. Apri sempre il link del risultato prima di citarlo.
- `controlla_vigenza`: usalo per ogni articolo citato in un atto; se l'esito è DA CONTROLLARE, spiegalo all'utente.
- `aggiungi_documento_studio` e `cerca_documenti_studio`: archivio privato dello studio. Aggiungi un documento solo se l'utente lo chiede espressamente.
- Gli strumenti di Lex Plus (`analizza_citazione`, `link_norma`, `leggi_fonte_ufficiale`, ecc.) per verificare le citazioni.

Se il server risponde che la chiave manca, è scaduta o sospesa, dillo all'utente con quelle parole e non proseguire con gli strumenti Pro.
