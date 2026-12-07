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

## Ricostruzione della wiki come corso completo (in corso dal 7/12 sera)

**Obiettivo.** Trasformare la wiki in un corso di sette giorni che parte dalle basi di reti e arriva alla codebase, ricucendo le lezioni di Reti e di Sistemi Operativi già presenti nel repository. Il codice, la topologia, la demo e la relazione **non** cambiano: sono fonti da leggere.

**Branch:** `reti/crouter-wiki-corso`, da `main` a `1d797ea`. Ogni blocco coerente viene salvato con commit e push, poi PR con il check «Build and validate» e squash merge. Dopo ogni merge il branch si ricrea da `origin/main`.

### Nuova struttura e corrispondenza con i vecchi file

| Nuovo file | Origine | Stato |
|---|---|---|
| `00-fondamenti-reti.md` | nuovo; assorbe la parte concettuale di `02-ethernet-ipv4.md` e le definizioni utili di `00-glossario.md` | **completo** (blocco 1) |
| `01-protocolli-e-sistema.md` | nuovo; ingloba header IPv4, TTL, checksum, ICMP e TTL scaduto dalla vecchia lezione 2 | **completo** (blocco 2) |
| `02-c-per-reti.md` | `03-c-per-reti.md` rinominato | da ampliare |
| `03-esercizi-byte.md` | — | da scrivere |
| `04-laboratorio.md` | `01-ambiente.md` rinominato | da ampliare (IMUNES nella VM) |
| `05-avvio-e-frame.md` | `04-avvio-e-frame.md` | da rivedere |
| `06-inoltro.md` | `05-inoltro.md` | da rivedere |
| `07-rip-e-frr.md` | `06-rip.md` | da rivedere |
| `08-demo-e-guasto.md` | — (oggi il guasto è in `07`, la demo narrata in `10`) | da scrivere |
| `09-codebase.md` | `07-codebase.md` | da rivedere |
| `10-orale.md` | `08-orale.md` | da rivedere; il vecchio piano di studio rimanda ora a quello dell'indice |
| `README.md` | riscritto: capitoli e stato, tronco e rami, **grafo dei prerequisiti** (tabelle F, P, S, C, E, L, R con link alle sezioni), mappa delle fonti, piano di sette giorni, percorso essenziale, codice → capitolo | completo per la struttura attuale |

`00-glossario.md` e `02-ethernet-ipv4.md` sono stati rimossi; tutti i link che vi puntavano sono stati reindirizzati alla sezione che ora introduce il concetto.

### Decisioni

- **Ancore in formato Obsidian.** Obsidian risolve `file.md#ancora` confrontando l'ancora con il **testo letterale** del titolo, non con lo «slug» di GitHub (`#mio-titolo`). Quasi tutti i link della vecchia wiki erano slug e in Obsidian non portavano alla sezione. Ora i link usano il titolo con gli spazi codificati (`#Il%20next%20hop`, parentesi come `%28 %29`, barra come `%2F`). Nel sito del repository il link apre il capitolo giusto ma non scorre alla sezione, come già prima.
- **Titoli e riquadri secondo AGENTS.md** (richiesta della review Codex sulla PR #56): titoli dei capitoli riscritti `### **N. Titolo**` e `#### **N.M. Titolo**`, riquadri con i marcatori 📌 ⚠️ 💡 ✅. Le soluzioni degli esercizi restano callout `> [!success] Soluzione` (convenzione della PR #55, richiesta esplicitamente); «Dal corso» ed «Esercizio» sono paragrafi normali. Niente `<details>`. Applicato ai capitoli 00 e 01; gli altri si convertono quando vengono riscritti.
- **Ancore con il testo letterale del titolo, asterischi compresi** (`#%2A%2A1.%20Titolo%2A%2A`): funzionano sia se Obsidian confronta il titolo così com'è sia se ne toglie la formattazione. Niente apici inversi né «: » nei titoli. I titoli esistenti sono stati normalizzati (`` `handle_frame`: lo smistamento `` → `handle_frame — lo smistamento`).- **Figure al posto dei disegni ASCII** quando esistono: la topologia usa `../relazione/img/00_topologia.png`, servita da R2 sul sito.
- **Fonti del corso** linkate con `%20` (convenzione prevalente nel repository) e citate per paragrafo (§).
- **`manifest.json`** (radice del repository) non viene rigenerato: è un inventario fermo a settembre, il viewer non lo usa (l'albero è costruito al volo da `vite-plugin-lessons.js`) e rigenerarlo porterebbe nel diff mesi di modifiche estranee.
- I numeri nelle etichette dei link sono stati aggiornati («lezione 5» → «capitolo 06») in wiki, relazione e note.

### Fonti usate per il capitolo 00

M1 UD1 L1, M1 UD2 L3–L4–L6, M1 UD3 L1, M1 UD4 L8 e L10, M2 UD1 L2, M2 UD2 L1–L3, M2 UD3 L1, RECAP 01 e 02; catture `relazione/cattura/run1/` (`00_stato_iniziale`, `01_convergenza`, `02_dataplane`, `02_pacchetto`); `test/topo.sh`, `conf/r1.conf`. Integrazioni segnalate nel testo: bit «amministrato localmente» dei MAC (IEEE 802), preambolo e CRC invisibili ai socket `AF_PACKET` (`packet(7)`), numerazione binaria da zero.

### Verifiche del blocco 1

- `python note/verifica_wiki.py`: tutti i link relativi del progetto puntano a file esistenti (o a immagini e PDF registrati su R2 in `src/data/r2-assets.json`, così il controllo passa anche su un clone pulito) e tutte le ancore verso `.md` coincidono con un titolo del file di destinazione (0 problemi).
- Analisi di tutti i capitoli con i plugin del sito (remark-gfm, remark-math, remarkCallouts): 0 nodi HTML, callout riconosciuti, tabelle valide.
- Capitolo 00 aperto nel viewer del repository (`npx vite`, route `#/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C/wiki/00-fondamenti-reti.md`): titoli, callout, tabelle e figura della topologia mostrati correttamente.
- **Obsidian non verificato a vista** (Computer Use non disponibile in modalità autonoma). Prova manuale di 30 secondi: in Obsidian apri `wiki/README.md`, clicca nel grafo il link di F12 «L'AND bit a bit» e controlla che si apra il capitolo 00 alla sezione giusta.

### Fonti usate per il capitolo 01 (blocco 2)

M1 UD3 L1–L2, M2 UD1 L1, M2 UD2 L1 e L3, M2 UD3 L1–L4, M2 UD6 L1–L2, M2 UD7 L1–L3, RECAP 02–04; Sistemi Operativi 1 M2 UD1 L1, L2, L4, M3 UD1 L1, M3 UD4 L7; Sistemi Operativi 2 M1 UD3 L1. Codice: `main.c` (`handle_frame`), `ripd.c` (`send_packet`: TTL 1 in multicast, 64 in unicast; UDP 520), `netio.c`, `icmp.c` (eccezioni RFC 1122), `parse.c`, `common.h`; `test/topo.sh` (inoltro del kernel abilitato solo su R2–R4), `conf/frr/*`; catture `run1/01_convergenza`, `02_pacchetto`, `03_rip_tcpdump`, `05_icmp_http`, `06_coda_arp`. Integrazioni segnalate: pseudo-header UDP (RFC 768), MAC multicast `01:00:5e` (RFC 1112), FRR e la metrica 20 delle rotte installate da zebra (documentazione e issue FRR #4034, #14656).

Verificati prima di scriverli: checksum dell'header reale ricalcolato (`0x2843`, poi `0x2943` con TTL 63); `ip_forward` vale 0 in un namespace nuovo (prova in WSL); crouter **non** verifica il checksum UDP dei RIP ricevuti (lo calcola solo in uscita), e il testo lo dice.

### Prossimo passo preciso

Blocco 3: riscrivere e ampliare `02-c-per-reti.md` e scrivere `03-esercizi-byte.md`.

- **02:** applicare titoli `### **N. …**` e marcatori come in 00 e 01. Per ogni macro, costante, tipo, funzione di libreria o API di rete usata in `src/` servono: header di origine, scopo, argomenti, valore restituito, effetti ed errori pertinenti, con un esempio piccolo prima della chiamata reale del router. Inventario di partenza:
  - socket: `socket`, `bind`, `ioctl` (`SIOCGIFINDEX`, `SIOCGIFHWADDR`), `setsockopt` (`PACKET_ADD_MEMBERSHIP`), `recvfrom` (`MSG_DONTWAIT`, `PACKET_OUTGOING`), `send`, `select` con `FD_*`;
  - segnali e tempo: `signal`, `gettimeofday`, `localtime_r`, `time`, `srand`/`rand`, `clock_gettime`;
  - conversioni e stringhe: `htons`/`ntohs`/`htonl`/`ntohl`, `inet_pton`/`inet_ntop`, `memcpy`/`memset`/`memcmp`, `snprintf`, `strerror`/`errno`, `fopen`/`fgets`/`sscanf`;
  - macro: `IN_MULTICAST`.

  In fondo al capitolo va un indice dal simbolo alla sezione.
- **03:** due esercizi guidati, ragionamento prima della soluzione: (a) trovare i byte di un campo nel dump reale di `02_pacchetto.txt` e nel Response RIP di `03_rip_tcpdump.txt`; (b) seguire un valore in memoria fino al risultato di una funzione (per esempio `ipv4_ttl_dec` o `rib_lookup`).
- Poi aggiornare nel grafo dell'indice le righe C1–C9 ed E1 e la tabella dei capitoli; rieseguire `python note/verifica_wiki.py` e il controllo di resa.

Blocchi successivi: 4) `04-laboratorio` (host/guest, WSL2 contro VirtualBox, clone canonico, IMUNES con il collaudo del 7/12); 5) `05`–`07` rivisti in ordine causale, con le definizioni già date in 00 e 01 sostituite da rimandi; nuovo `08-demo-e-guasto`; 6) `09` e `10`, piano di sette giorni rifinito, verifica finale.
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

- **Accesso:** VM VirtualBox di laboratorio (Ubuntu 26.04). I dettagli di accesso sono in una nota privata fuori dal repository.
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
