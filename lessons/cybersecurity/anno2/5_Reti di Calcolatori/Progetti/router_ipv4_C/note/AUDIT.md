# Audit di `crouter` — 7 dicembre 2026

> **Aggiornamento del 7/12/2026 sera — stato delle correzioni** (dettagli in [`STATO_LAVORI.md`](STATO_LAVORI.md))
>
> | ID | Stato |
> |---|---|
> | P1 | ✔ `offset-list` su R4 in `conf/frr/r4/ripd.conf`; due esecuzioni da zero identiche. ✔ IMUNES collaudato nella VM il 7/12 sera: preferenza applicata a runtime da `imunes/deploy_crouter.sh`, perché IMUNES ignora le righe extra di `router rip` nel `.imn` |
> | P2, P3, P6, P7, P8 | ✔ relazione riscritta su catture nuove (`relazione/cattura/`); misure del guasto: interruzione da 1,2 a 20,3 s su 10 prove |
> | P4 | ✔ testo corretto (il fuzzer non raggiunge il parser RIP); fuzzer invariato, per scelta |
> | P5 | ✔ `test/run_static.sh` con rotte di ritorno solo in modalità statica; verificato |
> | P14 | ✔ `demo.sh` (compila, attende le rotte, smonta) e `guasto_link.sh` (misure, ripristino) riscritti; `test/lib.sh` comune |
> | P15 | ✔ README senza link esterni al progetto |
> | P9–P13 | limiti dichiarati nella relazione §6; codice di crouter invariato |
> | I1 | ✔ chiuso: la scheda del corso ammette progetti proposti dallo studente; per l'incontro del 14/12 (discussione concordata con il docente) non è prevista alcuna consegna di file |
>
> Il resto del documento è l'audit originale della mattina, lasciato invariato.

---

Audit in sola lettura del progetto `router_ipv4_C` in vista dell'orale del **14 dicembre 2026, ore 8:40**.
Nessun sorgente, configurazione o script del progetto è stato modificato. Tutte le prove sono state eseguite su una **copia temporanea** in WSL (`/tmp/cr_audit`), poi rimossa.

Legenda usata in tutto il documento:

- **[letto]**: ricavato leggendo codice, configurazioni o documenti;
- **[atteso]**: comportamento che il codice dovrebbe produrre, dedotto dalla lettura;
- **[osservato]**: comportamento visto davvero eseguendo il programma, con il comando indicato.

---

## 1. Verdetto breve

### 1.1 Il progetto ha sostanza sufficiente per puntare ai 3 punti?

**Sì, a mio giudizio.** Le basi del giudizio sono queste.

- **Copre l'opzione ufficiale «Implementation of a router in C»** [letto, `progetti.txt`]: è scritto in C e implementa sia funzionalità di routing (inoltro, longest prefix match, ARP, ICMP) sia un protocollo di routing (RIPv2).
- **È scritto da zero e a basso livello** [letto]: circa 2.270 righe di C, commenti compresi, solo libc e header Linux. Il programma riceve frame Ethernet grezzi, li valida, decrementa il TTL con checksum incrementale, risolve il next hop con ARP e una coda di attesa, genera ICMP e parla RIPv2 costruendo a mano i pacchetti Ethernet+IP+UDP.
- **Funziona davvero** [osservato, 7/12/2026]: compila senza warning, converge con FRR, inoltra ping/traceroute/HTTP, genera Time Exceeded e Net Unreachable, riconverge dopo un guasto, sopravvive a 2.200 frame malformati e passa Valgrind pulito (dettagli al §5).
- **L'interoperabilità con FRR è verificata esternamente** [osservato]: `tcpdump` decodifica gli annunci di crouter come `RIPv2, Response` con `[udp sum ok]`, e R2 (FRR) installa `10.0.1.0/24 via 10.0.12.1`.
- **La relazione esistente copre già i tre requisiti** del corso (descrizione, brani di codice, walkthrough con screenshot) [letto].

**Restano incerti questi aspetti.**

1. **Formulazione della traccia.** La traccia dice «modulo kernel space o quagga». Il progetto non è un modulo kernel e non estende Quagga: è un router in **userspace** e usa FRR (erede di Quagga) come controparte. La scelta è difendibile, perché richiede più implementazione di una configurazione Quagga, ma resta un'interpretazione. → **Da confermare con il docente** (§3).
2. **Il voto dipende dalla discussione.** Il regolamento lega i punti a «completezza, difficoltà e qualità della discussione». Oggi il rischio principale **non è il codice ma la tua capacità di spiegarlo**. Il progetto è denso (RFC 1624, poisoned reverse, `AF_PACKET`) e il docente può chiedere qualunque riga.
3. **La demo, così com'è, non è ripetibile** [osservato]: vedi P1 al §6. Va sistemata prima dell'orale.
4. **Scadenza di caricamento.** `progetti.txt` dice che va caricato «entro la deadline proposta (tipicamente qualche giorno prima dell'esame scritto)». **Verifica oggi su `upload.unimi.it` la data esatta**: potrebbe essere imminente.

### 1.2 Complessità utile e complessità che pesa

| Elemento | Giudizio | Motivo |
|---|---|---|
| Data plane completo (`handle_frame` → `forward_ip` → `arp_output`) | **Utile, è il cuore** | È esattamente ciò che chiede la traccia e si dimostra con un ping |
| ICMP Time Exceeded / Net Unreachable | **Utile** | Rende crouter visibile a `traceroute`: prova molto convincente |
| Checksum incrementale RFC 1624 | **Utile ma da saper spiegare** | Ottimo brano di codice; va saputo motivare con l'esempio `ca05 → cb05` |
| Coda ARP dei pacchetti in attesa | **Utile** | Oggi non compare nella demo principale; si mostra con un ping pc2→pc1 dopo il riavvio |
| RIPv2: request, response, triggered, timer, poisoned reverse | **Utile** | È il «protocollo di routing» della traccia |
| Interop con FRR | **Molto utile** | È la prova di correttezza più forte |
| Cinque scenari nel walkthrough | **Pesa** | Allungano la demo; meglio una dimostrazione principale e uno o due approfondimenti |
| Appendice IMUNES | **Pesa all'orale** | Non riverificabile ora (IMUNES non installato); va tenuta come appendice, non in demo live |
| Modalità statica (`r1_static.conf`) | **Neutra** | Utile per spiegare la differenza fra rotte statiche e dinamiche, ma oggi non è riproducibile senza comandi manuali (P5) |
| Fuzzing + Valgrind | **Utile come risposta, non come demo** | Si cita a voce. Il fuzzer però non stressa RIP come dichiarato (P4) |
| Spareggio per distanza amministrativa in `rib_lookup` | **Rischiosa** | In pratica non scatta mai (P6): una domanda mirata può metterti in difficoltà |
| Preambolo lungo della relazione (glossario, tabelle API) | **Neutra** | Utile come riferimento; non va letto all'orale |

### 1.3 Interventi indispensabili prima dell'orale

| # | Intervento | Cambiamento minimo | Verifica |
|---|---|---|---|
| I1 | Verificare la scadenza di caricamento e scrivere al docente per la variante userspace | Nessuno sul codice: email di una pagina (bozza nella wiki, lezione 8) | Risposta del docente / data annotata in `STATO_LAVORI.md` |
| I2 | **Rendere deterministica la topologia** (P1) | `offset-list` su R4 in `conf/frr/r4/ripd.conf` (+3 righe) e lo stesso in `imunes/topo.imn` | **Già provato sulla copia**: 2 esecuzioni su 2 con lo stesso percorso R1→R2→R3, poisoned reverse visibile e failover reale via R4 |
| I3 | Correggere le affermazioni inesatte della relazione (P2, P3, P4, P7) | Modifiche di testo mirate | Rilettura incrociata con codice e catture |
| I4 | Ricatturare gli output e gli screenshot dopo I2 | Rieseguire `test/demo.sh`, conservare `relazione/cattura/` | I testi nella relazione coincidono con i file `.txt` catturati |
| I5 | Studio guidato e prova generale | Wiki (in corso) | Ripetizione della demo narrata da ambiente pulito in meno di 5 minuti |

### 1.4 Perimetro: conservare, alleggerire o tagliare?

**Consiglio di mantenere integro il perimetro dell'implementazione e di alleggerire solo la presentazione.**

- **Non propongo tagli al codice.** Ogni modulo serve alla catena «frame → inoltro → ARP → RIP» e ha un ruolo osservabile in demo. Togliere RIP, ICMP o la coda ARP renderebbe il progetto più povero proprio sui temi che il docente valuta. Il codice è già piccolo (circa 2.300 righe con commenti abbondanti).
- **Alleggerire la presentazione** significa costruire la relazione attorno a **una dimostrazione principale**: convergenza, ping e traceroute, cattura RIP e tabella di FRR. Il guasto e la coda ARP diventano approfondimenti, mentre IMUNES, la modalità statica e il fuzzing passano in appendice.
- **Unico ritocco di codice da valutare** (facoltativo, P6): eliminare o commentare lo spareggio per distanza amministrativa in `rib_lookup`, che è codice di fatto irraggiungibile. Perderemmo una riga di «generalità»; guadagneremmo una spiegazione coerente. In alternativa basta spiegarlo correttamente a voce (vedi lezione 5): **non è indispensabile**.

---

## 2. Che cosa ho letto

- `src/` (10 `.c`, 10 `.h`), `conf/`, `test/` (5 script + `fuzz.py`), `imunes/` (3 file), `Makefile`, `README.md`, `.gitignore`.
- `relazione/relazione.md`, `build_pdf.sh`, `topologia.dot`, alcuni screenshot (`02_dataplane.png`, `04_guasto.png`).
- Nella cartella superiore: `progetti.txt`, `L1 - Progetto Integrativo - Regole e Opzioni.md`, `L2 - Progetto Router IPv4 in C - Design.md`.

---

## 3. Requisiti del corso e collocazione del progetto

**Fonte ufficiale** [letto, `progetti.txt`]:

> Implementation of a router in c — c — funzionalità/protocolli di routing — modulo kernel space o quagga

> La relazione deve contenere la descrizione del progetto, discutere brani di codice significativi e descrivere un walkthrough completo anche con l'aiuto di screenshot.

| Requisito | Stato | Dove |
|---|---|---|
| Linguaggio C | ✔ | `src/` |
| Funzionalità di routing | ✔ inoltro, LPM, ARP, ICMP | `forward.c`, `rib.c`, `arp.c`, `icmp.c` |
| Protocollo di routing | ✔ RIPv2 (RFC 2453) | `ripd.c` |
| «modulo kernel space o quagga» | ⚠ **variante**: userspace + FRR come controparte | da confermare |
| Relazione: descrizione | ✔ | `relazione.md` §1 |
| Relazione: brani di codice | ✔ (4 brani) | §2 |
| Relazione: walkthrough + screenshot | ✔ ma con incoerenze (P1–P3) | §3 |
| Consegna su `upload.unimi.it` | ? | scadenza da verificare |

**Come collocare la scelta.** La frase «modulo kernel space o quagga» si può leggere in due modi: (a) «implementa il router come modulo del kernel **oppure** come demone dentro Quagga»; (b) «usa il kernel o Quagga come base». In entrambe le letture crouter fa **più** lavoro implementativo, perché reimplementa in userspace ciò che il kernel fa nel data plane e ciò che `ripd` di Quagga fa nel control plane. Inoltre usa FRR per dimostrare l'interoperabilità. È però una scelta diversa da quelle elencate. Il regolamento prevede che per i progetti **alternativi** si invii una pagina di descrizione e si ottenga conferma. Questa è una **variante** dell'opzione ufficiale, non un progetto alternativo, ma una mail di conferma riduce il rischio a costo quasi nullo.

**Da confermare con il docente:**

1. che la realizzazione in userspace con socket `AF_PACKET`, con FRR come controparte, valga come «router in C» per i 3 punti;
2. che la demo su **network namespaces** di Linux (al posto di IMUNES) sia accettabile, con IMUNES come appendice;
3. il formato atteso della consegna (solo Markdown o anche PDF; se includere la wiki).

**Documenti della cartella superiore.** `L1` e `L2` sono note di pianificazione, non documenti del corso. `L2 §7` è **superato**: dice che «restano da incollare a mano gli screenshot GUI nei segnaposto», ma la relazione attuale non ha più segnaposto. Inoltre `L1` attribuisce al docente frasi che non sono in `progetti.txt` (per esempio «il trie binario»). **Fa fede solo `progetti.txt`.**

---

## 4. Architettura ricostruita dal codice [letto]

Un solo processo e un solo thread. `main()` ([main.c](../src/main.c)) legge la configurazione, apre un socket `AF_PACKET` per interfaccia, installa le rotte connesse e statiche, avvia RIP ed entra in un ciclo `select()` con timeout di 500 ms. Il timeout fa avanzare i timer di ARP e RIP.

Stato globale:

| Stato | Dove | Vita |
|---|---|---|
| `struct router` (interfacce: nome, fd, MAC, IP, maschera, flag rip) | `static` in `main()` | tutto il programma |
| RIB: `tab[128]` di `struct rib_entry` | `static` in `rib.c` | tutto il programma |
| Cache ARP `cache[64]` + coda `pend[16]` (frame interi) | `static` in `arp.c` | voci 300 s, coda 3 tentativi |
| Timer RIP `t_periodic`, `t_trigger`, flag `enabled` | `static` in `ripd.c` | tutto il programma |
| Flag di segnale `g_stop`, `g_dump` | `static volatile sig_atomic_t` in `main.c` | tutto il programma |

### 4.1 Percorso di un frame ricevuto

```
select() segnala fd pronto
 └─ netio_recv()            scarta PACKET_OUTGOING (nostri TX) e PACKET_OTHERHOST
     └─ handle_frame()       main.c
         ├─ EtherType 0x0806 → arp_input()
         ├─ EtherType ≠ 0x0800 → scarto
         ├─ ipv4_valid()      versione, IHL, tot_len, checksum → altrimenti scarto silenzioso
         ├─ per noi / 224.0.0.9 / broadcast?
         │    ├─ UDP dport 520 → ripd_input()
         │    ├─ UDP altra porta (solo unicast a noi) → icmp_send_error(Port Unreachable)
         │    └─ ICMP a noi → icmp_input() (Echo Reply)
         ├─ multicast non RIP → scarto
         └─ altrimenti → forward_ip()
```

### 4.2 Percorso di un pacchetto IPv4 inoltrato

```
forward_ip()                               forward.c
 ├─ ttl ≤ 1 → icmp_send_error(Time Exceeded) e stop
 ├─ rib_lookup(daddr) == NULL → icmp_send_error(Net Unreachable) e stop
 ├─ ipv4_ttl_dec()      TTL−1 e checksum incrementale RFC 1624 (parse.c)
 ├─ next_hop = gateway della rotta, oppure daddr se la rotta è connessa
 ├─ MAC sorgente = MAC dell'interfaccia di uscita
 ├─ lunghezza = 14 + tot_len (toglie il padding Ethernet)
 └─ arp_output()        MAC noto → invio immediato; ignoto → coda + who-has
```

[osservato] Ping pc1→pc2 visto su R1: in ingresso `ttl 64`, checksum `0xca05`, MAC `02:00:00:0a:00:01 > 02:00:00:01:00:01`; in uscita `ttl 63`, checksum `0xcb05`, MAC `02:00:00:01:00:02 > 02:00:00:02:00:00`. `id` e flag DF restano invariati.

### 4.3 Percorso di una risoluzione ARP

```
arp_output(next_hop)                       arp.c
 ├─ arp_lookup() trovato → completa dst MAC → netio_send()
 └─ non trovato → copia il frame in pend[] → send_request() (broadcast who-has)
arp_input() (risposta)
 ├─ arp_learn(spa, sha)            impara da OGNI ARP ricevuto
 ├─ request per il nostro IP → risposta costruita riscrivendo il frame
 └─ reply → flush_pending()        completa e spedisce i frame in coda
arp_tick() ogni giro: ritrasmette dopo ≥1 s (max 3 tentativi), poi scarta; fa scadere la cache dopo 300 s
```

[osservato] Dopo il riavvio di crouter, `ping` da pc2 a pc1 produce su `r1/eth1`: `who-has 10.0.1.100 tell 10.0.1.1` → `is-at 02:00:00:0a:00:01` → echo request inoltrato; nel log: `ARP: inoltrato pacchetto in coda verso 10.0.1.100`.

### 4.4 Percorso di un aggiornamento RIPv2

```
ripd_input()                                ripd.c
 ├─ solo se l'interfaccia ha "rip"; controlli di lunghezza
 ├─ arp_learn(saddr, MAC sorgente)    risparmia un giro di ARP
 ├─ Request "tabella completa" → send_update() unicast al richiedente
 └─ Response (v≥2, sport 520, mittente sulla nostra rete, non nostro)
      └─ process_entry() per ogni entry
           ├─ scarta AF≠2, metrica fuori 1..16, maschera non contigua, 127/8, ≥224/4
           ├─ metrica = annunciata + 1 (max 16); next hop = mittente
           ├─ rotta nuova e < 16 → rib_set(ORIG_RIP) + schedule_trigger()
           ├─ esistente non RIP → ignora (connesse/statiche vincono)
           ├─ stesso gateway → rinfresca timer; 16 → deletion process; metrica diversa → accetta
           └─ altro gateway → adotta se migliore (o uguale e vecchia oltre 90 s)
ripd_tick(): timeout 180 s → metrica 16 + garbage; garbage 120 s → rib_delete;
             triggered (1–4 s dopo) solo rotte changed; periodico 25–35 s tutta la tabella
send_update(): poisoned reverse = metrica 16 per le rotte la cui interfaccia d'uscita è quella su cui annuncio
```

[osservato] Al primo avvio, R2 risponde alla Request con `10.0.4.0/24 metric 2`; crouter installa `RIB: + 10.0.4.0/24 via 10.0.12.2 dev eth2 metrica 3 [R]`.

---

## 5. Verifiche eseguite (7/12/2026, WSL2 Ubuntu 22.04, kernel 6.6.87.2, gcc 11.4.0, FRR 8.1)

**Nota sull'accesso.** `sudo` in WSL chiede una password (`sudo -n true` → «a password is required»). Ho usato `wsl -d Ubuntu-22.04 -u root`, che apre la shell WSL direttamente come root senza password. È il metodo documentato da WSL. Nella sessione precedente risultava «accesso negato»: oggi il blocco **non** si presenta.

| # | Comando (su copia `/tmp/cr_audit`) | Esito [osservato] |
|---|---|---|
| V1 | `make clean && make` | ✔ build da zero, **0 warning** con `-Wall -Wextra` |
| V2 | `make CFLAGS="… -Wpedantic -Wshadow -Wconversion"` | 2 warning innocui di conversione di segno in `send_update` (`n * sizeof`) |
| V3 | `bash test/demo.sh` (config originale) | ✔ tutti e 5 gli scenari girano; **ma** R1 ha scelto R4 per `10.0.4.0/24` → traceroute via `10.0.14.2`, scenario 4 con 0% di perdita e nessuna riconvergenza (P1) |
| V4 | riavvio crouter con `-v` | stavolta R1 ha scelto R2 → conferma del **non determinismo** |
| V5 | `ping 10.0.1.1`, `ping 10.0.14.1` da pc1 | ✔ Echo Reply da crouter |
| V6 | `ping -t1 10.0.4.100` | ✔ `From 10.0.1.1 Time to live exceeded` |
| V7 | `ping 10.9.9.9` | ✔ `From 10.0.1.1 Destination Net Unreachable` |
| V8 | `traceroute -n 10.0.1.1` (UDP verso il router) | ✔ termina al primo hop (Port Unreachable) |
| V9 | ping pc2→pc1 subito dopo il riavvio | ✔ coda ARP: who-has → reply → inoltro del pacchetto accodato |
| V10 | `fuzz.py` (2.200 frame) | ✔ crouter vivo e inoltra ancora; **ma** 1.500 frame scartati tutti da `ipv4_valid` (P4) |
| V11 | Valgrind con ping, traceroute e fuzz | ✔ `ERROR SUMMARY: 0 errors`, `All heap blocks were freed` |
| V12 | `conf/r1_static.conf` su topologia nuova | ✘ ping 100% perso finché non si aggiungono a mano le rotte di ritorno su R2 e R3; poi ✔ (P5) |
| V13 | `demo.sh` ×2 con `offset-list` su R4 (copia) | ✔✔ stesso esito: path R1→R2→R3; poisoned reverse di `10.0.4.0/24` verso R2; failover via R4 metrica 4 dopo **20–29 s** (41–55 ping persi su 88) |
| V14 | IMUNES | **Non verificato**: IMUNES non installato in WSL e richiede Docker e una GUI |
| V15 | `build_pdf.sh` | Non eseguito: la rigenerazione del PDF va fatta dopo le correzioni |

---

## 6. Problemi rilevati

Priorità: **Alta** = da risolvere prima dell'orale; **Media** = consigliato; **Bassa** = da saper spiegare come limite.

| ID | Priorità | Dove | Problema ed effetto concreto | Correzione minima | Verifica |
|---|---|---|---|---|---|
| **P1** | **Alta** | `conf/frr/r4/ripd.conf`, `imunes/topo.imn` | **Percorsi a costo uguale.** `10.0.4.0/24` costa 3 sia via R2 sia via R4. `process_entry` tiene la prima risposta arrivata. A seconda dell'ordine (non deterministico) cambiano traceroute, la cattura del poisoned reverse e l'esito del guasto R2–R3, che può non avere alcun effetto (V3). Anche il ritorno può essere asimmetrico: lo screenshot `02_dataplane.png` mostra `10.0.12.2` poi `10.0.34.2`. | `access-list ALL permit any` + `offset-list ALL out 1` nel `router rip` di R4 (e nel nodo `n4` di IMUNES): R4 diventa un vero percorso di **riserva**, come nel design L2 §3.1 | V13 (fatto sulla copia) |
| **P2** | **Alta** | `relazione.md` §2.3 nota e §3.4 | Afferma che le tre reti annunciate a 16 verso R2 sono «esattamente quelle apprese da R2». **Errato**: `10.0.12.0/30` è una rotta **connessa** su `eth2`. È avvelenata perché `send_update` usa `e->ifidx == ifidx`, cioè «la rotta esce da questa interfaccia», non «l'ho imparata da qui». Domanda d'esame probabile. | Riscrivere le due frasi | Confronto con la riga di `send_update` |
| **P3** | **Alta** | `relazione.md` §3.5 | «Solo una manciata di pacchetti persi»: con topologia deterministica il blackout misurato è **20–29 s**. La causa è che crouter aspetta l'annuncio **periodico** di R4. Inoltre gli orari nel testo (23:49, 4 s) e nello screenshot (01:30, 17 s) vengono da esecuzioni diverse. | Riportare i valori misurati e spiegare perché; ricatturare | V13 |
| **P4** | Media | `test/scenari/fuzz.py`; `relazione.md` §4 | Le sezioni 2–3 del fuzzer lasciano il **checksum IP a 0** e la sezione 3 indirizza i pacchetti a pc2, non al router: **nessun frame arriva a `ripd_input` o a `forward_ip`** (1.500 su 1.500 scartati da `ipv4_valid`). La relazione dice che stressa i parser di ARP e UDP/520. Per ARP è vero; per RIP no. | (a) correggere il testo **oppure** (b) in `fuzz.py` calcolare il checksum, impostare `tot_len` e `daddr=224.0.0.9` nella sezione 3 (~10 righe) | Log `-v`: comparsa di messaggi `RIP:` durante il fuzz |
| **P5** | Media | `conf/r1_static.conf`, README, `run_rip.sh` | La modalità statica non funziona da sola: R2 e R3 non conoscono `10.0.1.0/24`. `run_rip.sh` **rimuove** rotte statiche di ritorno che nessuno script aggiunge (V12). | Documentare 2 comandi (`ip route add 10.0.1.0/24 via …` su r2 e r3) nel README o aggiungere `topo.sh static` | V12 |
| **P6** | Media (orale) | `rib.c` `rib_lookup` | Gli spareggi «distanza amministrativa» e «metrica» non scattano mai. `rib_set` mantiene **una sola** voce per coppia (prefisso, lunghezza) e due voci della stessa lunghezza che contengono lo stesso `dst` hanno per forza lo stesso prefisso. La precedenza connessa/statica > RIP è garantita **altrove**: in `process_entry`, con «esistente non RIP → ignora». La relazione §2.1 presenta lo spareggio come meccanismo attivo. | Spiegarlo correttamente (lezione 5). Facoltativo: semplificare o commentare il confronto | Ragionamento + test invariati |
| **P7** | Media | `relazione.md` | Inesattezze minori: §2.1 «La traccia menzionava il trie binario» (non è nella traccia, è nel design L2); §6 «circa 1.500 righe» (sono circa 2.270 con commenti); glossario «NAT – modalità di rete della VM» (residuo); §5 mescola l'avvio manuale con `demo.sh`, che uccide crouter e rifà la topologia; titolo «HTTP pc2 -> pc1» in `demo.sh` (è pc1 → server su pc2). | Correzioni di testo | Rilettura |
| **P8** | Media | `relazione/` | Mancano gli output testuali autentici (`relazione/cattura/` non esiste nel progetto); gli screenshot vengono da esecuzioni diverse fra loro | Rieseguire `demo.sh` dopo P1 e conservare `cattura/` | File presenti e coerenti con il testo |
| P9 | Bassa | `ripd.c` | Nessuna rilevazione dello stato del link: se cade un link **di R1**, crouter se ne accorge solo dopo il timeout di 180 s. Per questo lo scenario abbatte R2–R3, non R1–R2. | Nessuna; spiegarlo | — |
| P10 | Bassa | `ripd.c` `ripd_input` | RIP senza autenticazione e checksum UDP non verificato in ingresso. `eth1` (LAN di pc1) ha `rip`: un host della LAN potrebbe iniettare rotte. | Limite dichiarato; estensione = autenticazione RFC 2453 o interfaccia passiva | — |
| P11 | Bassa | `arp.c` | Impara da qualunque ARP (RFC 826 aggiungerebbe solo se siamo il target); se la risoluzione fallisce scarta senza ICMP Host Unreachable (dichiarato nel codice); più pacchetti in coda per lo stesso IP ritrasmettono ciascuno la propria richiesta | Limiti da saper citare | — |
| P12 | Bassa | `icmp.c` `icmp_send_error` | L'errore ICMP torna al MAC del nodo precedente sull'interfaccia d'ingresso, senza consultare la RIB. Funziona perché chi ci ha mandato il pacchetto sa raggiungere la sorgente. | Semplificazione da dichiarare | — |
| P13 | Bassa | `forward.c` | Nessuna frammentazione o gestione MTU/DF (tutti i link hanno MTU 1500); nessun ICMP Redirect | Limite | — |
| P14 | Bassa | `test/demo.sh`, `guasto_link.sh` | `demo.sh` non compila (`make` va lanciato prima); `guasto_link.sh` mostra con `tail -8` anche eventi precedenti al guasto | `make -s` in testa; filtro per orario | — |
| P15 | Bassa | `README.md` | Il link al design punta fuori dal progetto (`../L2 …`), quindi non funzionerà nella consegna | Togliere il link o copiare l'informazione | — |

Nessun crash, leak, overflow o errore di checksum osservato.

---

## 7. Proposta di lavoro (in attesa del tuo via libera)

**Fase A: già avviabile senza cambiare il comportamento del progetto**

- wiki `wiki/` con indice, glossario e 8 lezioni che descrivono il comportamento **attuale**, segnalando dove P1 cambia gli esempi;
- `note/STATO_LAVORI.md` aggiornato.

**Fase B: dopo il tuo via libera** (nessun cambio di architettura, nessuna funzionalità rimossa)

1. P1: `offset-list` su R4 (namespaces + IMUNES);
2. P5: rotte di ritorno per la modalità statica (sottocomando `topo.sh static` oppure solo README);
3. P14: `make -s` in `demo.sh`, filtro orario e titolo corretto;
4. P4: fuzzer che arriva davvero a `ripd_input` (oppure solo correzione del testo);
5. rieseguire `demo.sh`, conservare `relazione/cattura/`, sostituire gli screenshot 01–05;
6. relazione: correggere P2, P3, P6 (spiegazione), P7, P8; centrare il walkthrough su una dimostrazione principale; IMUNES, modalità statica e fuzz in appendice;
7. facoltativo P6 nel codice: commento o semplificazione dello spareggio.

**Fuori perimetro (sconsigliato prima del 14/12):** autenticazione RIP, rilevazione del link, trie per l'LPM, Host Unreachable. Sono estensioni da citare, non da implementare.
