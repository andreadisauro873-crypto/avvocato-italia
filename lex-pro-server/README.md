# Lex Pro – server

Server MCP online di Lex Pro: abbonamenti con chiave, archivio di pronunce ufficiali indicizzato, controllo della vigenza, archivio privato per studio, pagamenti Stripe. Solo Python standard, nessuna dipendenza.

## Provarlo sul proprio computer

```
python3 lex_pro_server.py nuova-chiave --email tu@studio.it --piano studio --studio "Studio Prova"
python3 lex_pro_server.py --port 8080
python3 test_lex_pro.py        # test automatici
```

## Metterlo online

Dalla cartella principale del repository: `docker build -f lex-pro-server/Dockerfile -t lex-pro .`, poi pubblicare l'immagine su un hosting in UE con HTTPS e un volume persistente su `/data`. Variabili: `STRIPE_WEBHOOK_SECRET` (dal pannello Stripe), `PORT`.

## Pagamenti Stripe

1. Creare i prodotti "Lex Pro" e "Lex Pro Studio" con prezzo ricorrente e un Payment Link per ciascuno, con metadata `piano=pro` o `piano=studio`.
2. Come pagina di conferma del Payment Link usare `https://INDIRIZZO/benvenuto?session_id={CHECKOUT_SESSION_ID}`: lì il cliente vede la sua chiave, una sola volta.
3. Aggiungere un webhook verso `https://INDIRIZZO/stripe/webhook` con gli eventi `checkout.session.completed`, `customer.subscription.updated`, `customer.subscription.deleted`, `invoice.paid`, `invoice.payment_failed`.

## Archivio

`python3 lex_pro_server.py indicizza-cost --anno 2023 --a 250` indicizza le pronunce della Corte costituzionale di un anno (una richiesta ogni 2 secondi). Altre fonti da aggiungere: EUR-Lex, SentenzeWeb, giustizia amministrativa, sempre nel rispetto delle condizioni d'uso.

## Plugin

`plugin-lex-pro/` è il plugin da distribuire: dopo la messa online sostituire `INDIRIZZO-DEL-SERVER` in `.mcp.json`. L'utente imposta la variabile `LEX_PRO_KEY` con la sua chiave.
