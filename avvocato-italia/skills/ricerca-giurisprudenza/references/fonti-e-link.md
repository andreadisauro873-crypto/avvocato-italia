# Fonti ufficiali e come costruire i link (collaudati il 29/11/2026)

## Livelli di affidabilità

- **A, ufficiale**: normattiva.it, gazzettaufficiale.it, italgiure.giustizia.it e cortedicassazione.it, cortecostituzionale.it, giustizia-amministrativa.it, corteconti.it, def.finanze.it e giustiziatributaria.gov.it, garanteprivacy.it, agcm.it, anticorruzione.it, agenziaentrate.gov.it, giustizia.it, senato.it, camera.it, eur-lex.europa.eu, curia.europa.eu (infocuria), hudoc.echr.coe.int, e-justice.europa.eu, bollettini e consigli regionali.
- **B, istituzionale non ufficiale**: siti dei singoli tribunali e Corti d'appello, altri siti .gov.it.
- **C, editoria giuridica**: DeJure, One Legale, Leggi d'Italia, Altalex, Diritto.it, Il Caso.it, Giurisprudenza Penale, Sistema Penale, Questione Giustizia, Brocardi, Il Sole 24 Ore. Utili per scoprire gli estremi; la citazione va riscontrata sulla fonte A. Non aggirare paywall.
- **D, non verificabile**: blog, forum, siti commerciali, testi generati da AI. Non citare.

## Normattiva (link URN)

Formato: `https://www.normattiva.it/uri-res/N2Ls?urn:nir:stato:<tipo>:<AAAA-MM-GG>;<numero>~art<N>`

Tipi: `legge`, `decreto.legislativo`, `decreto.legge`, `decreto.del.presidente.della.repubblica`, `regio.decreto`. Articoli con suffisso: `~art21octies`, `~art360bis`. Se manca la data completa, `...:legge:1990;241` apre l'atto (non l'articolo).

Codici (attenzione all'allegato, verificato):

| Codice | URN |
|---|---|
| Codice civile | `urn:nir:stato:regio.decreto:1942-03-16;262:2~artN` |
| Codice penale | `urn:nir:stato:regio.decreto:1930-10-19;1398:1~artN` |
| Codice di procedura civile | `urn:nir:stato:regio.decreto:1940-10-28;1443:1~artN` |
| Codice di procedura penale | `urn:nir:stato:decreto.del.presidente.della.repubblica:1988-09-22;447~artN` |
| Costituzione | `urn:nir:stato:costituzione:1947-12-27~artN` |
| Codice del processo amministrativo | `urn:nir:stato:decreto.legislativo:2010-07-02;104` (il link all'articolo non funziona: aprire l'atto e scegliere l'allegato 1) |
| Codice del consumo | `urn:nir:stato:decreto.legislativo:2005-09-06;206~artN` |
| Codice della strada | `urn:nir:stato:decreto.legislativo:1992-04-30;285~artN` |
| Codice privacy | `urn:nir:stato:decreto.legislativo:2003-06-30;196~artN` |
| Codice della crisi d'impresa | `urn:nir:stato:decreto.legislativo:2019-01-12;14~artN` |
| Codice dei contratti pubblici 2023 | `urn:nir:stato:decreto.legislativo:2023-03-31;36~artN` |
| TUIR | `urn:nir:stato:decreto.del.presidente.della.repubblica:1986-12-22;917~artN` |
| Statuto dei lavoratori | `urn:nir:stato:legge:1970-05-20;300~artN` |

## Giurisprudenza

- **Corte costituzionale**: `https://www.cortecostituzionale.it/scheda-pronuncia/<anno>/<numero>` (testo, massime, ECLI). ECLI: `ECLI:IT:COST:<anno>:<numero>`.
- **Cassazione**: SentenzeWeb `https://www.italgiure.giustizia.it/sncass/` (gratuito, ultimi anni, ricerca con modulo). Ricerca web: `site:italgiure.giustizia.it "<numero>" <anno>`. ECLI: `ECLI:IT:CASS:<anno>:<numero>CIV` oppure `PEN`. Distinguere numero di sentenza e numero di massima (Rv.), data di deposito e di udienza, civile e penale.
- **Consiglio di Stato, TAR, CGARS**: `https://www.giustizia-amministrativa.it/` (ricerca provvedimenti). Ricerca web: `site:giustizia-amministrativa.it "<numero>/<anno>"`. Per i TAR indicare sede e sezione.
- **CGUE / Tribunale UE**: CURIA `https://curia.europa.eu/juris/liste.jsf?num=C-<n>/<aa>&language=it`; EUR-Avvocato Italia sentenza `https://eur-lex.europa.eu/legal-content/IT/TXT/?uri=CELEX:6<AAAA>CJ<nnnn>` (es. C-311/18 → 62018CJ0311; Tribunale: TJ). Ordinanze e conclusioni hanno codici diversi.
- **ECLI in generale**: `https://eur-lex.europa.eu/legal-content/IT/TXT/?uri=ecli:<ECLI>` per l'UE; e-Justice per gli altri paesi.
- **CEDU**: HUDOC `https://hudoc.echr.coe.int/`.

## Ricerca web limitata ai siti ufficiali

Usare la ricerca web con `site:` sui domini di livello A, per esempio `site:cortecostituzionale.it <tema>`, `site:italgiure.giustizia.it <tema>`, `site:giustizia-amministrativa.it <tema>`, `site:eur-lex.europa.eu <tema>`. Aprire i risultati con lo strumento di lettura web; i PDF con la lettura PDF.

## Limiti da dichiarare

Non esiste un archivio pubblico completo delle sentenze: molte decisioni di merito non sono pubblicate; SentenzeWeb copre solo gli ultimi anni; gli archivi completi (Italgiure Web, DeJure, One Legale, Leggi d'Italia) sono a pagamento; i provvedimenti sono anonimizzati.
