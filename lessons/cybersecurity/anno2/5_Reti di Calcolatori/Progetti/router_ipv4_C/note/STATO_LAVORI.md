# Stato dei lavori

Ultimo aggiornamento: **7 dicembre 2026, sera** (versione pubblicata su GitHub). Orale: **lunedì 14 dicembre 2026, ore 8:40**.

## Da dove iniziare

| Che cosa | Dove |
|---|---|
| Relazione (Markdown) | [`relazione/relazione.md`](../relazione/relazione.md) |
| Relazione (PDF, 18 pagine A4) | [`relazione/relazione.pdf`](../relazione/relazione.pdf) |
| Scaletta orale | [`wiki/10-orale.md`](../wiki/10-orale.md) |
| Wiki (indice, grafo dei prerequisiti, piano di sette giorni) | [`wiki/README.md`](../wiki/README.md) |
| Evidenze della demo | [`relazione/cattura/`](../relazione/cattura/run1/riepilogo.txt): `run1/`, `run2/`, `misure_guasto.txt`, `statico.txt`, `robustezza.txt` |
| Audit (con lo stato delle correzioni in testa) | [`AUDIT.md`](AUDIT.md) |

## Wiki di studio in undici capitoli

La sequenza 00–10 parte dai fondamenti, passa per protocolli, C ed esercizi e arriva alla prova orale. L’indice raccoglie il grafo dei prerequisiti, le fonti nel corso e il piano di sette giorni. I capitoli 03 e 08 contengono rispettivamente esercizi sui byte e il confronto tra le prove WSL e IMUNES. Le spiegazioni riprendono i materiali di Reti e Sistemi Operativi, la wiki precedente, il codice e le catture del laboratorio.

Per riprendere lo studio, aprire [l’indice](../wiki/README.md) e iniziare da [Fondamenti di reti](../wiki/00-fondamenti-reti.md). I dati del collaudo provengono dalle catture indicate nella relazione.

## Punti con il docente

1. **Ammissibilità della variante** — chiuso. La scheda ufficiale dell'insegnamento ammette progetti «proposti dal docente o dallo studente», e il perimetro era già stato discusso con il docente. Nella relazione crouter è descritto come variante in userspace con interoperabilità FRRouting.
2. **Incontro di lunedì 14/12 alle 8:40** — chiuso. È una discussione concordata direttamente con il docente: **non è prevista alcuna consegna**, né caricamento né invio di file. Il progetto si mostra dal PC: sorgenti, demo in WSL, relazione PDF e wiki, tutto anche nel repository GitHub.

## Modifiche fatte (7/12 pomeriggio-sera, con via libera)

| File | Modifica | Verifica |
|---|---|---|
| `conf/frr/r4/ripd.conf` | `access-list ALL permit any` + `offset-list ALL out 1`: R4 è il percorso di riserva | 2 esecuzioni complete di `demo.sh` da zero con lo stesso percorso via R2 |
| `test/lib.sh` (nuovo) | funzioni comuni: `wait_for`, `rib_dump`/`rib_via`, `now`/`elapsed` | usato da tutti gli script sotto |
| `test/demo.sh` | riscritto: compila, ricrea la topologia, **attende** la rotta via R2 e il ritorno via R2 su R3, demo principale + approfondimenti, output in `relazione/cattura/<dir>`, smonta il laboratorio (`--keep` per lasciarlo) | run1, run2 |
| `test/scenari/guasto_link.sh` | riscritto: verifica il percorso iniziale, ping ogni 0,2 s con orari, misura cambio rotta e interruzione, ripristina il link e attende il ritorno a R2 | run1, run2, serie da 8 |
| `test/scenari/misura_guasto.sh` (nuovo) | ripete il guasto N volte e tabula i tempi | `cattura/misure_guasto.txt` |
| `test/run_static.sh` (nuovo) | modalità statica con rotte di ritorno su R2/R3/R4 solo lì | `cattura/statico.txt` (statico ok, poi `run_rip.sh` → `proto rip`) |
| `relazione/relazione.md` | riscritta attorno a una dimostrazione principale; corretti poisoned reverse, precedenza delle rotte, tempi del guasto, fuzzing, Valgrind; spiegato che cosa fanno crouter e FRR; appendice IMUNES aggiornata con il collaudo del 7/12 sera | ogni riga di output citata confrontata in automatico con `cattura/` (0 differenze); ogni riga di codice C confrontata con `src/` |
| `relazione/render_img.sh` (nuovo), `relazione/img/demo_0*.png` | figure generate dalle catture autentiche; tolti i vecchi screenshot 01–05 (esecuzione non deterministica) | ispezione visiva |
| `relazione/topologia.dot`, `img/00_topologia.png` | R4 indicato come riserva | ispezione visiva |
| `relazione/relazione.pdf` | rigenerato con `build_pdf.sh` (pandoc 2.9 + wkhtmltopdf 0.12.6, in WSL) | pagine renderizzate e controllate; tutti i titoli e i valori chiave presenti nel testo del PDF |
| `README.md` | comandi definitivi, demo, modalità statica, evidenze; nessun link esterno al progetto | — |
| `imunes/deploy_crouter.sh`, `imunes/README.md` | deploy: crouter statico (container con glibc 2.41), rotte di default, `offset-list` su R4 via `vtysh`; README con risultati e differenze rispetto a WSL | collaudo end-to-end in IMUNES (vedi sotto) |
| `wiki/` | riquadri «Prima lettura» + esercizio lampo nelle lezioni 1, 3, 5, 6, 7; lezioni 2, 6, 7 allineate a P1 e ai nuovi script; lezione 8 riscritta | controllo automatico di link e ancore |

Il codice di crouter (`src/`) **non** è stato modificato.

## Prove eseguite su WSL (7/12/2026, WSL2 Ubuntu 22.04, kernel 6.6.87.2, gcc 11.4.0, FRR 8.1)

| Prova | Risultato |
|---|---|
| `make` | ✔ nessun warning |
| `demo.sh` run1 e run2 da zero | ✔ rotta `10.0.4.0/24 via 10.0.12.2` metrica 3 dopo 0,2 s; ritorno su R3 via R2 dopo 1,2 s / 3,1 s; ping TTL 61; traceroute `10.0.1.1 10.0.12.2 10.0.23.2 10.0.4.100` in entrambe |
| Guasto R2–R3 (run1, run2, serie da 8) | ✔ passaggio via R4 (metrica 4) e ritorno via R2 in tutte le prove; interruzione da 1,2 a 20,3 s (metodo nella relazione §4.1) |
| Modalità statica + ritorno a RIP | ✔ |
| Fuzzing nativo (2.200 frame) | ✔ crouter vivo e inoltra; 1.500 frame IPv4/UDP scartati da `ipv4_valid`; **non** raggiunge il parser RIP |
| Valgrind (ping, traceroute, fuzz) | ✔ 0 errori, nessun leak |
| Coda ARP (ping pc2→pc1 a cache vuota) | ✔ who-has → is-at → pacchetto accodato inviato |
| Pulizia | ✔ dopo ogni prova: nessun namespace e nessun processo crouter o ping residuo |

Nota: in un'esecuzione intermedia lo script è stato modificato mentre bash lo stava ancora leggendo, e sono comparsi errori spuri. Quella esecuzione è stata scartata e le catture definitive sono state rifatte.

## IMUNES — collaudato (7/12 sera)

- **Ambiente:** IMUNES git `1617d93`, FRR 10.5.2, nodi Docker Debian 13 (glibc 2.41).
- Il `topo.imn` del progetto è identico a quello di luglio; la copia di prova con l'`offset-list` è in `relazione/cattura/imunes/topo_test.imn`.
- **Risultati** (evidenze in [`relazione/cattura/imunes/`](../relazione/cattura/imunes/evidenze_imunes_e2e.txt)):
  - IMUNES **ignora** le righe extra del blocco `router rip` del `.imn` e genera da sé `network 0.0.0.0/0` + `redistribute` (`getRouterProtocolCfg`). Verificato con `topo_test.imn`: nessuna `offset-list` su R4. Per questo la preferenza è applicata a runtime da `deploy_crouter.sh`.
  - **End-to-end** con `topo.imn` + `deploy_crouter.sh`: rotta via R2 a metrica 3, ping TTL 61, traceroute `10.0.1.1 10.0.12.2 10.0.23.2 10.0.4.100`, R2 impara `10.0.1.0/24` da crouter.
  - **Guasto di un solo capo del link** (`eth1` di R2): crouter passa a R4 in 3,5 s, ma R3 tiene la rotta di ritorno via R2 fino al timeout e il traffico riprende dopo **180,6 s**. Il motivo è che con Open vSwitch l'altro capo non viene avvisato.
  - **Guasto di entrambi i capi** (cavo tagliato): traffico ripreso dopo 11,0 s e 27,0 s; ripristino via R2 regolare.
- **Pulizia:** esperimenti terminati (`sudo imunes -b -e …`, la pulizia può durare fino a 4 minuti), nessun container residuo. 

## Come riprendere

- **Copia di riferimento:** questa cartella nel clone `C:\Users\nabis\Developer\cybersec_unimi_ssri2.0`, workspace VS Code `C:\Users\nabis\Developer\router_ipv4_C.code-workspace`. La vecchia copia della Scrivania, che non era un repository Git, è archiviata fuori dalla Scrivania insieme allo ZIP estivo.
- **Ciclo per ogni aggiornamento:**
  1. modifica e verifica nel clone;
  2. riallinea relazione e wiki se coinvolte;
  3. fai commit su un branch e apri una PR;
  4. aspetta il check «Build and validate» e fai lo squash merge (`main` non accetta push diretti).

  Le immagini nuove o modificate vengono caricate su R2 dall'hook pre-commit. Il PDF della relazione va caricato su R2 a parte, perché l'hook gestisce solo le immagini.
- **Root in WSL:** `wsl -d Ubuntu-22.04 -u root` (`sudo` chiede una password).
- **Rifare le evidenze:** `OUT=relazione/cattura/run3 bash test/demo.sh`.
- **Rigenerare figure e PDF:** `cd relazione && bash render_img.sh && bash build_pdf.sh`. Le figure leggono da `cattura/run1`.
- **Ripulire:** `bash test/topo.sh down`.
