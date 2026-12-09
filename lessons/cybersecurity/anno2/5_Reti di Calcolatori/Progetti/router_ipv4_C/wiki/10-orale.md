# **Capitolo 10 — Prova generale e preparazione all'orale**

I nomi delle porte e i MAC degli esempi di questo capitolo appartengono alla demo con namespace Linux (WSL o Lima). In IMUNES i link e gli IPv4 sono gli stessi, mentre R1 usa `eth0` verso pc1, `eth1` verso R2 ed `eth2` verso R4. Vedi [R1-crouter in IMUNES e WSL](r1-imunes-e-wsl.md).

[← Indice](README.md) · Prerequisiti: il percorso essenziale dell'indice · Tempo: 2–3 sessioni da 45 min, **ad alta voce**

L'orale consiste nella sola discussione del progetto. Il docente vuole vedere che **sai che cosa fa il tuo programma e perché**. Questa scaletta contiene:

- un'apertura;
- la demo narrata con i comandi definitivi;
- una versione da raccontare con le figure, se il laboratorio non parte;
- tre passaggi tecnici da saper spiegare indicando file e funzioni;
- domande di approfondimento con risposta breve.

Esercitati **a voce**, con i sorgenti aperti, senza leggere.

Tutti i comandi e gli output qui riportati sono gli stessi della relazione (§3) e provengono da `relazione/cattura/run1/`, cioè dalla demo definitiva del 7/12/2026. Una seconda esecuzione da zero (`run2/`) ha dato lo stesso percorso e le stesse tabelle.

---

### **Indice del capitolo**

1. [Apertura (60–90 secondi)](#%2A%2A1.%20Apertura%20%2860–90%20secondi%29%2A%2A)
2. [Preparazione del laboratorio (prima che entri il docente)](#%2A%2A2.%20Preparazione%20del%20laboratorio%20%28prima%20che%20entri%20il%20docente%29%2A%2A)
3. [La demo narrata (5 minuti)](#%2A%2A3.%20La%20demo%20narrata%20%285%20minuti%29%2A%2A)
4. [I tre passaggi da spiegare a voce](#%2A%2A4.%20I%20tre%20passaggi%20da%20spiegare%20a%20voce%2A%2A)
5. [Versione con le figure (se il laboratorio non parte)](#%2A%2A5.%20Versione%20con%20le%20figure%20%28se%20il%20laboratorio%20non%20parte%29%2A%2A)
6. [Domande di approfondimento](#%2A%2A6.%20Domande%20di%20approfondimento%2A%2A)
7. [Piano di studio fino al 14 dicembre](#%2A%2A7.%20Piano%20di%20studio%20fino%20al%2014%20dicembre%2A%2A)
8. [Che cosa avere pronto lunedì mattina](#%2A%2A8.%20Che%20cosa%20avere%20pronto%20lunedì%20mattina%2A%2A)
9. [Riepilogo](#%2A%2A9.%20Riepilogo%2A%2A)
10. [Domande di autoverifica](#%2A%2A10.%20Domande%20di%20autoverifica%2A%2A)
11. [Risposte ragionate](#%2A%2A11.%20Risposte%20ragionate%2A%2A)

---

### **1. Apertura (60–90 secondi)**

Usa le tue parole. Questa è una traccia, non un copione.

> 📌 **Traccia dell'apertura.** «Il mio progetto è **crouter**, un router IPv4 scritto da zero in C che gira interamente in **spazio utente**. Su ogni interfaccia apre un socket raw `AF_PACKET`: riceve i frame Ethernet così come arrivano dal cavo e li ritrasmette costruiti a mano. Il kernel del nodo non ha nemmeno un indirizzo IP: tutto il livello 2 e 3 lo fa il mio programma.
>
> Ha due parti. Il **piano dati** valida i pacchetti, sceglie la rotta con il longest prefix match, risolve il MAC del next hop con ARP, decrementa il TTL aggiornando il checksum e genera gli ICMP, per esempio il Time Exceeded che lo fa comparire nel traceroute. Il **piano di controllo** implementa **RIPv2**: impara le rotte dai vicini e annuncia le proprie.
>
> Per dimostrare che parla il RIP vero l'ho messo in una rete di sei nodi Linux, insieme a tre router **FRRouting**, il successore di Quagga citato nella traccia. FRR impara le mie rotte e io le sue.
>
> Le faccio vedere tre cose: una rotta che crouter impara via RIP, un pacchetto da pc1 a pc2 che crouter inoltra, e la tabella di FRR che contiene la rotta annunciata da me.»

Se ti chiedono subito «perché non un modulo kernel o Quagga?», vai alla domanda **D1** del §6.

---

### **2. Preparazione del laboratorio (prima che entri il docente)**

**Dove:** su Windows apri WSL da PowerShell. Su Mac apri la VM Ubuntu da Terminale con [Lima](04-laboratorio.md#%2A%2A15.3.%20Avvio%20della%20VM%20gi%C3%A0%20preparata%2A%2A). Dopo l’ingresso in Linux, la demo narrata usa gli stessi comandi.

Apri **tre** finestre, A, B e C. Su **Windows** esegui in ciascuna:

```powershell
wsl -d Ubuntu-22.04 -u root
```

poi:

```sh
cd "/mnt/c/Users/nabis/Developer/cybersec_unimi_ssri2.0/lessons/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C"
```

Su **Mac**, apri tre sessioni della **stessa istanza Lima**. Dopo essere entrato in ciascuna shell Linux, esegui:

```bash
cd "$HOME/crouter" && sudo -s
```

Da qui i passaggi A, B e C valgono su entrambi i computer. Avvia la topologia una sola volta, dalla finestra A.

| Passo | Finestra | Comando | Che cosa ti aspetti |
|---|---|---|---|
| 0 | A | `bash test/topo.sh down` | `topologia rimossa.` (pulizia di eventuali residui) |
| 1 | A | `make` | `make: Nothing to be done for 'all'.` oppure le righe `gcc …` senza warning |
| 2 | A | `bash test/topo.sh up` | `FRR avviato in r2`, `r3`, `r4`; qualche riga `ZEBRA: … MPLS` è innocua |
| 3 | A | `sleep 6` | i tre FRR convergono fra loro |

**Controllo rapido che tutto funzioni** (la sera prima o la mattina): `bash test/demo.sh` esegue l'intera demo da zero in circa 3 minuti, salva gli output in `relazione/cattura/ultima/` e smonta tutto. Il riepilogo finale deve mostrare il traceroute `10.0.1.1 10.0.12.2 10.0.23.2 10.0.4.100`. Dopo il controllo, ripeti i passi 0–3.

**Se qualcosa va storto:**

| Messaggio | Causa | Rimedio |
|---|---|---|
| `namespace pc1 già esistente?` | topologia rimasta da prima | `bash test/topo.sh down`, poi `up` |
| `socket(eth1): Operation not permitted` | non sei root | entra come root in WSL o usa `sudo -s` dalla cartella del progetto nel guest Lima |
| `SIOCGIFINDEX(eth1): No such device` | manca `ip netns exec r1` | rilancia con il prefisso |
| nessuna riga `RIB: + … [R]` | FRR non avviato | `bash test/topo.sh status` per vedere le tabelle FRR |

---

**Se mostri anche IMUNES.** Apri `topo-v2.imn` e indica sul canvas i due percorsi. Premi **Execute** e aspetta che siano pronti i sei nodi. Dal guest fai deploy, verifica i gateway dei PC e avvia crouter una sola volta su R1. Mostra la console di pc1, fai ping e traceroute e controlla la RIB. Abbassa entrambi i capi R2–R3, aspetta anche la rotta di ritorno su R3 e mostra R4. Alza entrambi i capi e fai vedere il ritorno via R2. Chiudi con **Terminate**. I comandi sono nel [README IMUNES](../imunes/README.md) e nel [capitolo 04](04-laboratorio.md#%2A%2A15.8.%20Interfaccia%20grafica%20IMUNES%20sui%20due%20portatili%2A%2A).

---

### **3. La demo narrata (5 minuti)**

Ogni passo indica il comando da lanciare, che cosa indicare sullo schermo, che cosa dire e dove sta nel codice.

#### **3.1. Passo 1 — Gli IPv4 delle porte appartengono a crouter (30 s) · finestra C**

```sh
ip netns exec r1 ip -br addr
ip netns exec r2 ip route show 10.0.1.0/24
```

Output (relazione §3.3):

```
lo               UNKNOWN        127.0.0.1/8
eth1@if40        UP
eth2@if41        UP
eth3@if43        UP
```

Il secondo comando non stampa nulla: R2 non conosce ancora la LAN di pc1.

**Di':** «Linux mostra il loopback di R1 e tre porte Ethernet attive. I tre IPv4 usati nella demo sono caricati da crouter dal suo file di configurazione. E R2 non sa ancora come raggiungere la LAN di pc1, perché nessuno gliel'ha annunciata.»

#### **3.2. Passo 2 — La rotta appresa via RIPv2 (60 s) · finestra B**

```sh
ip netns exec r1 ./build/crouter -c conf/r1.conf -v
```

Indica nel log (relazione §3.4):

```
17:17:20.928 [INFO] RIP: request iniziale su eth2
17:17:20.928 [INFO] RIB: + 10.0.4.0/24 via 10.0.12.2 dev eth2 metrica 3 [R]
17:17:21.930 [INFO] RIP: triggered update inviato
```

**Di':** «All'avvio chiedo la tabella ai vicini con una Request. R2 risponde che raggiunge la LAN di pc2 a metrica 2: io sommo 1 e installo la rotta con next hop R2. La `R` significa appresa via RIP. Un secondo dopo mando il mio triggered update.» → **Passaggio A** (§4).

Poi nella finestra C:

```sh
kill -USR1 $(pgrep -x crouter)                     # la RIB compare nella finestra B
ip netns exec r2 ip route show 10.0.1.0/24
```

```
10.0.1.0/24 nhid 9 via 10.0.12.1 dev eth0 proto rip metric 20
```

**Di':** «Ora R2 conosce la LAN di pc1, `proto rip`, e la raggiunge tramite `10.0.12.1`, cioè tramite crouter: l'ha imparata dal mio annuncio.»

#### **3.3. Passo 3 — Un pacchetto da pc1 a pc2 (90 s) · finestra C**

```sh
ip netns exec pc1 ping -c 3 10.0.4.100
ip netns exec pc1 traceroute -n 10.0.4.100
```

Output (relazione §3.5):

```
64 bytes from 10.0.4.100: icmp_seq=1 ttl=61 time=0.185 ms
 1  10.0.1.1  0.138 ms
 2  10.0.12.2  0.210 ms
 3  10.0.23.2  0.200 ms
 4  10.0.4.100  0.198 ms
```

**Di':** «`ttl=61`: pc2 risponde con 64, e tre router, fra cui il mio, lo decrementano. Nel traceroute il primo hop sono io: quando ricevo un pacchetto con TTL 1 genero un ICMP Time Exceeded.»

Indica poi nella finestra B la riga di log del ping:

```
[DBG ] inoltro 10.0.1.100 -> 10.0.4.100 via 10.0.12.2 dev eth2 ttl=63
```

**Di':** «Questa riga la stampa `forward_ip` per ogni pacchetto che inoltro.» → **Passaggi B e C** (§4).

Se vuoi mostrare la cattura del pacchetto prima e dopo crouter, apri il file `relazione/cattura/run1/02_pacchetto.txt` o la Figura 4 della relazione: TTL `40→3f`, checksum `2843→2943`, MAC riscritti.

#### **3.4. Passo 4 — FRR ha imparato da me (45 s) · finestra C**

```sh
bash test/topo.sh vtysh r2 "show ip rip"
```

```
R(n) 10.0.1.0/24        10.0.12.1             2 10.0.12.1         0 02:45
```

**Di':** «Questo è FRR, un'implementazione indipendente: ha imparato la LAN di pc1 da `10.0.12.1`, cioè da me, a metrica 2. I miei annunci li costruisco a mano, Ethernet + IP + UDP + RIP, e FRR li accetta.»

Facoltativo: `ip netns exec r2 tcpdump -ni eth0 -vv udp port 520` per un annuncio dal vivo (aspetta al massimo ~35 s, poi Ctrl‑C), oppure il file `cattura/run1/03_rip_interop.txt`. Indica le voci `metric: 16`: è il poisoned reverse, compresa la rete connessa `10.0.12.0/30` (§6, D7).

#### **3.5. Chiusura (15 s)**

«Se fermo crouter il ping smette di funzionare: è il mio programma che fa il routing.» Ctrl‑C nella finestra B, poi `ip netns exec pc1 ping -c 2 10.0.4.100` va perso al 100% (osservato il 7/12/2026).

#### **3.6. Approfondimenti, solo se richiesti**

| Domanda del docente | Comando (finestra C, crouter attivo) | Che cosa mostra |
|---|---|---|
| «E se cade un link?» | `bash test/scenari/guasto_link.sh` (30–60 s) | rotta via R2, guasto, `irraggiungibile`, `percorso migliore … via 10.0.14.2 metrica 4`, tempo di interruzione, ripristino. Lo script legge il log in `/tmp/crouter.log`: per usarlo dal vivo avvia crouter con `… -v > /tmp/crouter.log` e guarda il log con `tail -f /tmp/crouter.log` |
| «E se la rotta non c'è?» | `ip netns exec pc1 ping -c 1 10.9.9.9` | `From 10.0.1.1 icmp_seq=1 Destination Net Unreachable` |
| «Mi faccia vedere il TTL che scade» | `ip netns exec pc1 ping -c 1 -t 1 10.0.4.100` | `From 10.0.1.1 icmp_seq=1 Time to live exceeded` |
| «Come funziona la coda ARP?» | Ctrl‑C e riavvio di crouter in B, poi `ip netns exec pc2 ping -c 1 10.0.1.100` | nel log: `who-has 10.0.1.100` → `appresa associazione` → `inoltrato pacchetto in coda` |
| «E senza RIP?» | `bash test/run_static.sh`, poi ping; `bash test/run_rip.sh` per tornare | rotte `[S]`, `RIP disabilitato`; rotte di ritorno aggiunte a mano solo in quella modalità |

**Alla fine:** Ctrl‑C nella finestra B, poi nella finestra A `bash test/topo.sh down`.

---

### **4. I tre passaggi da spiegare a voce**

Esercitati a raccontarli **indicando il file e la funzione sullo schermo**. Per ognuno ci sono una versione da 30 secondi e la catena delle chiamate.

#### **4.1. Passaggio A — Come arriva un aggiornamento RIPv2 e come la rotta entra nella tabella**

**In 30 secondi.** «L'annuncio di R2 arriva come frame UDP verso `224.0.0.9`, porta 520. `handle_frame` lo riconosce come destinato a me e lo passa a `ripd_input`. Lì controllo le lunghezze, che il mittente sia sulla rete dell'interfaccia e che la porta sia 520, e imparo il MAC di R2. Poi, per ogni voce, `process_entry` scarta le voci invalide, calcola metrica = annunciata + 1 e next hop = mittente. Se il campo next hop indica un altro indirizzo valido sulla rete d’ingresso, il codice può usarlo al posto del mittente. Se la rete è nuova e raggiungibile chiama `rib_set` con origine RIP e programma un triggered update. Se esiste ed è connessa o statica, la ignora.»

| Passo | File e funzione | Che cosa indicare |
|---|---|---|
| 1 | [`main.c` `handle_frame`](../src/main.c#L55) | `rip_mcast`, poi `if (ntohs(uh->dport) == RIP_PORT) ripd_input(...)` |
| 2 | [`ripd.c` `ripd_input`](../src/ripd.c#L323) | controlli di lunghezza, `arp_learn`, controlli su versione, porta 520, rete del mittente, ciclo su `process_entry` |
| 3 | [`ripd.c` `process_entry`](../src/ripd.c#L222) | `metric_in + 1`, `nh = from`, `rib_find`, `if (e->origin != ORIG_RIP) return;`, `rib_set(..., ORIG_RIP)`, `schedule_trigger()` |
| 4 | [`rib.c` `rib_set`](../src/rib.c#L74) | inserimento, `changed = true`, log `RIB: + …` |

**Evidenza:** riga `RIB: + 10.0.4.0/24 via 10.0.12.2 dev eth2 metrica 3 [R]` (relazione §3.4, Figura 2). **Ripasso:** [capitolo 07](07-rip-e-frr.md#%2A%2A5.%20Da%20una%20voce%20alla%20tabella%2A%2A).

#### **4.2. Passaggio B — Come il router sceglie il next hop e ne risolve il MAC**

**In 30 secondi.** «`forward_ip` controlla il TTL, poi chiama `rib_lookup`, che fa il longest prefix match: per `10.0.4.100` vince `10.0.4.0/24` via `10.0.12.2`. Il next hop è il gateway della rotta; se la rotta fosse connessa sarebbe la destinazione stessa. Il MAC lo trova `arp_output`: se `10.0.12.2` è in cache scrive il MAC di R2 e trasmette, altrimenti copia il frame nella coda e manda un who‑has. Quando arriva la risposta, `flush_pending` completa e spedisce. Il MAC di R2 nella demo è già noto perché l'ho imparato dal suo annuncio RIP.»

| Passo | File e funzione | Che cosa indicare |
|---|---|---|
| 1 | [`forward.c` `forward_ip`](../src/forward.c#L16) | `rib_lookup(ih->daddr)`, poi `next_hop = e->next_hop ? e->next_hop : ih->daddr` |
| 2 | [`rib.c` `rib_lookup`](../src/rib.c#L30) | `(dst & prefix_to_mask(len)) != prefix`, `prefix_len > best->prefix_len` |
| 3 | [`arp.c` `arp_output`](../src/arp.c#L179) | `arp_lookup` → invio; altrimenti `pend[]`, `memcpy(slot->frame, …)`, `send_request` |
| 4 | [`arp.c` `arp_input`](../src/arp.c#L137) | `arp_learn`, poi `flush_pending` sulle reply |

**Evidenza:** log `inoltro … via 10.0.12.2 dev eth2`; per la coda, Figura 7 della relazione (`cattura/run1/06_coda_arp.txt`). **Ripasso:** [capitolo 06](06-inoltro.md#Scelta%20del%20next%20hop) e [ARP](06-inoltro.md#ARP%20—%20dal%20next%20hop%20al%20MAC).

#### **4.3. Passaggio C — Che cosa cambia nel frame e nel pacchetto IPv4 prima della trasmissione**

**In 30 secondi.** «Cambio solo quattro cose:
- il **TTL** scende di 1;
- il **checksum IP**, che dipende dal TTL, lo aggiorno in modo incrementale con la RFC 1624;
- il **MAC sorgente** diventa quello dell'interfaccia di uscita;
- il **MAC di destinazione** diventa quello del next hop.

Tutto il resto resta invariato: IP sorgente e destinazione, identificativo, flag DF, contenuto ICMP. Ritrasmetto solo `14 + tot_len` byte, per togliere l'eventuale padding Ethernet.»

| Campo | Prima → dopo (cattura `run1/02_pacchetto.txt`) | File e funzione |
|---|---|---|
| TTL | `40` → `3f` | [`parse.c` `ipv4_ttl_dec`](../src/parse.c#L93) |
| Checksum IP | `2843` → `2943` | [`parse.c` `ipv4_ttl_dec`](../src/parse.c#L93) |
| MAC sorgente | `02:00:00:0a:00:01` → `02:00:00:01:00:02` | [`forward.c` `forward_ip`](../src/forward.c#L16): `memcpy(eh->src, out->mac, 6)` |
| MAC destinazione | `02:00:00:01:00:01` → `02:00:00:02:00:00` | [`arp.c` `arp_output`](../src/arp.c#L179) |
| Lunghezza trasmessa | `14 + tot_len` | `forward_ip`, poi [`netio_send`](../src/netio.c#L127) |

**Il conto del checksum da saper fare:**
1. ~`2843` = `d7bc`;
2. `d7bc` + ~`4001` (`bffe`) + `3f01` = `1d6bb`;
3. si ripiega il riporto: `d6bb + 1` = `d6bc`;
4. ~`d6bc` = `2943`.

Regola mnemonica: il TTL è il byte alto della parola, quindi −1 sul TTL vale +`0x0100` sul checksum (senza riporti).

**Ripasso:** [capitolo 06](06-inoltro.md#TTL%20e%20checksum%20incrementale), [capitolo 00](00-fondamenti-reti.md#%2A%2A7.9.%20Che%20cosa%20cambia%20e%20che%20cosa%20resta%2A%2A). **Evidenza:** Figura 4 e tabella della relazione §3.5.

---

### **5. Versione con le figure (se il laboratorio non parte)**

Apri `relazione/relazione.pdf` (o il Markdown) e racconta seguendo le figure. Sono gli stessi output autentici della demo del 7/12/2026, impaginati come terminale da `relazione/render_img.sh`. Dillo apertamente: «queste sono le catture della demo eseguita da zero con `test/demo.sh`; i file di testo originali sono in `relazione/cattura/run1/`».

| Figura | Che cosa indicare | Che cosa dire | Passaggio |
|---|---|---|---|
| **1** Topologia | percorso principale R1–R2–R3, riserva via R4 | «R4 annuncia con metrica +1 (`offset-list`): è il percorso di riserva, così la demo è deterministica.» | — |
| **2** Convergenza | `request iniziale`, `RIB: + 10.0.4.0/24 via 10.0.12.2 … metrica 3 [R]`, poi `10.0.1.0/24 … proto rip` su R2 | «Imparo la LAN di pc2 da R2 e R2 impara la LAN di pc1 da me.» | A |
| **3** Ping e traceroute | `ttl=61`, primo hop `10.0.1.1` | «Tre router decrementano il TTL; il primo hop sono io, grazie al Time Exceeded.» | — |
| **4** Pacchetto prima/dopo | MAC, `ttl 64 → 63`, `4001 2843 → 3f01 2943`, riga `inoltro` | «Cambiano solo i MAC, il TTL e il checksum.» | B, C |
| **5** Interop | `[udp sum ok]`, voci a 16, `10.0.1.0/24 … From 10.0.12.1` | «tcpdump valida il mio pacchetto, FRR usa la mia rotta, e le metriche 16 sono il poisoned reverse.» | A |
| **6** Guasto | prima via R2 (3), `irraggiungibile`, `+88 errors` di Net Unreachable, dopo via R4 (4), 18,2 s | «La riserva arriva con il periodico di R4: nelle misure da 1,2 a 20,3 s.» | A |
| **7** Coda ARP | who‑has → is‑at → pacchetto accodato | «Se non conosco il MAC accodo il frame e chiedo.» | B |

---

### **6. Domande di approfondimento**

Per ogni domanda trovi la risposta breve da orale e il punto dove ripassarla. Sono pensate per costringerti a **motivare le scelte**.

#### **6.1. Scelte di progetto**

**D1. Perché userspace e non un modulo kernel o Quagga, come dice la traccia?**
Volevo scrivere davvero sia l'inoltro sia il protocollo. Un modulo kernel rischia di bloccare il sistema e si debugga male. Configurare Quagga non mi avrebbe fatto scrivere né il parser né RIP. In userspace con socket raw scrivo tutto, da ARP a RIP, e uso FRR (l'erede di Quagga) come controparte per dimostrare l'interoperabilità. La scheda del corso ammette progetti proposti dallo studente: lo presento come **variante in userspace con interoperabilità FRRouting**. → relazione §1.1

**D2. Perché RIP e non OSPF?**
RIP si può implementare per intero in un progetto individuale: distance vector, due tipi di messaggio, pochi timer. OSPF richiederebbe adiacenze, database dello stato dei link e Dijkstra. Con RIP ho potuto coprire tutto: Request e Response, periodici, triggered, timer e poisoned reverse. → [cap. 07](07-rip-e-frr.md#%2A%2A1.%20Da%20dove%20partiamo%2C%20i%20richiami%20dal%20capitolo%2001%2A%2A)

**D3. Perché un solo thread con `select()`?**
Tutto lo stato (RIB, cache ARP, timer) è toccato da un solo flusso: niente lock e niente race condition. `select()` sorveglia i tre socket insieme e il suo timeout di 500 ms fa riprendere il ciclo anche con la rete inattiva. Il prezzo è che un’elaborazione lenta può ritardare il traffico e i timer. → [cap. 05](05-avvio-e-frame.md#%2A%2A7.%20Il%20ciclo%20degli%20eventi%2A%2A), [`main.c`](../src/main.c#L212)

**D4. Perché strutture statiche e niente `malloc`?**
Dimensioni note e piccole (128 rotte, 64 voci ARP, 16 frame in coda): limiti di memoria prevedibili, e il comportamento quando le tabelle sono piene è definito (log e scarto). Valgrind lo conferma: le uniche 11 allocazioni sono della libc, tutte liberate. → relazione §5

**D5. Perché la RIB è un array lineare e non un trie?**
Con 6 rotte la scansione di 128 posti costa niente ed è leggibilissima. Il trie servirebbe con migliaia di rotte: è un'estensione dichiarata. → [cap. 06](06-inoltro.md#Perché%20un%20array%20e%20non%20un%20albero)

**D6. Perché hai aggiunto l'`offset-list` su R4?**
Con due percorsi a costo uguale crouter teneva il primo annuncio arrivato: la demo non era ripetibile e il guasto R2–R3 a volte non mostrava nulla. L'`offset-list` rende R4 una riserva vera. È una modifica alla configurazione di FRR, non al mio codice. → [cap. 07](07-rip-e-frr.md#%2A%2A8.%20Percorsi%20a%20costo%20uguale%20e%20offset-list%20di%20R4%2A%2A)

#### **6.2. Comportamento del codice**

**D7. Perché nell'annuncio verso R2 anche la rete connessa `10.0.12.0/30` ha metrica 16?**
Il poisoned reverse in `send_update` guarda **da quale interfaccia esce la rotta**, non chi l'ha annunciata: `e->ifidx == ifidx`. La connessa `10.0.12.0/30` esce da `eth2`, quindi su `eth2` va a 16. È innocuo perché R2 ha quella rete come connessa. FRR invece usa lo split horizon semplice e omette quelle rotte. → [cap. 07](07-rip-e-frr.md#%2A%2A6.%20Perch%C3%A9%20si%20usa%20il%20poisoned%20reverse%2A%2A), [`ripd.c`](../src/ripd.c#L132)

**D8. Dove si decide che una rotta statica vince su una RIP?**
In `process_entry`: se esiste già una voce con lo stesso prefisso e `origin != ORIG_RIP`, l'annuncio è ignorato. Le connesse e le statiche sono installate all'avvio, quindi ci sono sempre prima. Lo spareggio per distanza amministrativa in `rib_lookup` non scatta mai, perché c'è una sola voce per prefisso. → [cap. 06](06-inoltro.md#La%20distanza%20amministrativa%20—%20dove%20agisce%20davvero)

**D9. Perché controlli il TTL prima del lookup e lo decrementi dopo?**
Prima: un pacchetto con TTL 1 deve ricevere Time Exceeded comunque, anche se la destinazione non esiste. Dopo: se manca la rotta, il Net Unreachable cita il pacchetto così com'era arrivato. → [cap. 06](06-inoltro.md#Il%20percorso%20di%20forward_ip)

**D10. Perché il checksum incrementale e non un ricalcolo completo?**
Cambia una sola parola a 16 bit: due somme invece di risommare tutto l'header. È la tecnica che la RFC 1624 descrive proprio per i router. Ricalcolare sarebbe corretto lo stesso, ma è un buon esempio di come si lavora a livello di byte. → [cap. 06](06-inoltro.md#TTL%20e%20checksum%20incrementale)

**D11. Che cosa succede ai pacchetti durante il guasto?**
Appena R2 annuncia metrica 16, `rib_lookup` ignora la rotta e crouter risponde ai pacchetti di pc1 con **Destination Net Unreachable**: 88 in run1. Appena arriva l'annuncio periodico di R4, il traffico riprende via R4. → relazione §4.1

**D12. Quanto dura l'interruzione? Perché varia?**
Nelle 10 misure del 7/12 è variata fra 1,2 e 20,3 s, e in una prova esplorativa è arrivata a circa 28 s. R2 avvisa subito, ma la rotta di riserva arriva solo con il prossimo annuncio **periodico** di R4, ogni 30 s circa: la durata dipende da quanto mancava a quell'annuncio. Il metodo: ping ogni 0,2 s con orari `-D`, e prendo il massimo intervallo fra due risposte. → relazione §4.1, `cattura/misure_guasto.txt`

**D13. Perché lo scenario abbatte R2–R3 e non R1–R2?**
crouter non controlla lo stato dei propri link: se cadesse R1–R2 se ne accorgerebbe solo dopo il timeout di 180 s. Con R2–R3 è FRR su R2 a vedere la caduta e ad avvisarmi subito. È un limite dichiarato. → [cap. 07](07-rip-e-frr.md#%2A%2A7.%20I%20tempi%20di%20RIP%20nel%20codice%2A%2A)

**D14. Come sai che è crouter a inoltrare e non il kernel di R1?**
Quattro prove:
1. le porte Ethernet di R1 non hanno gli IPv4 del progetto nel kernel. `ip -br -4 addr` mostra comunque il loopback;
2. il log `-v` mostra una riga `inoltro …` per ogni pacchetto;
3. la cattura prima e dopo R1 mostra le modifiche fatte dal mio codice;
4. se fermo crouter il ping muore.

→ relazione §1.2 e §3.3

#### **6.3. Verifiche e limiti**

**D15. Che cosa ha verificato il fuzzing, e che cosa no?**
2.200 frame malformati: tutti i 1.500 IPv4/UDP sono stati scartati da `ipv4_valid`, gli ARP corti dal controllo di lunghezza, gli EtherType sconosciuti dal demultiplexing, e crouter ha continuato a inoltrare. **Non** ha verificato il parser RIP: i pacchetti UDP/520 del fuzzer hanno checksum IP zero e destinazione pc2, quindi non arrivano mai a `ripd_input`. → relazione §5

**D16. Che cosa dice Valgrind, esattamente?**
In un'esecuzione con ping, traceroute e fuzzer: 0 errori, 0 leak. Non copre lo scenario di guasto né la modalità statica. Sotto Valgrind crouter è lento e molti frame del fuzzer si sono persi prima di arrivargli: la robustezza al fuzzing la dimostro con l'esecuzione nativa. → relazione §5

**D17. Un host della LAN può iniettare rotte?**
Sì: RIP non è autenticato e accetto Response da chiunque sia sulla rete di un'interfaccia con `rip`, LAN di pc1 compresa. Le soluzioni sono l'autenticazione RIPv2 o non attivare RIP verso le LAN degli host. → relazione §6

**D18. Che cosa succede se ARP non riceve risposta?**
Tre richieste a un secondo l'una dall'altra, poi il pacchetto è scartato senza ICMP Host Unreachable. Lo dichiaro come limite. → [cap. 06](06-inoltro.md#Se%20nessuno%20risponde)

**D19. Perché la demo principale usa i namespace Linux?**
Uso la stessa demo a namespace in WSL su Windows e in Lima sul Mac. Si può automatizzare: `demo.sh` ricrea tutto da zero e conserva le evidenze. Il porting su IMUNES l'ho ricollaudato il 7/12 nella VM di laboratorio, con lo stesso risultato. Ho scoperto due differenze. IMUNES rigenera la configurazione RIP di FRR e ignora l'`offset-list` scritta nel file `.imn`, quindi la applico a runtime con lo script di deploy. Inoltre spegnere un solo capo di un link non avvisa l'altro capo (Open vSwitch): R3 se ne accorgeva solo dopo il timeout di 180 s. → relazione Appendice A, [`imunes/README.md`](../imunes/README.md)

**D20. Che cosa faresti con più tempo?**
- autenticazione RIPv2;
- rilevazione dello stato dei link;
- ICMP Host Unreachable;
- un fuzzer che arrivi al parser RIP;
- trie per l'LPM;
- rilevazione del guasto più rapida anche quando cade un solo capo del link (in IMUNES).

#### **6.4. Domande sulle basi**

Il docente può partire da una domanda generale e poi scendere nel codice. Rispondi con la regola, poi con l'esempio della demo.

**D21. Perché i collegamenti fra router sono `/30`?**
Una `/30` ha 2 bit di host, quindi 4 indirizzi: rete, due host e broadcast. Un collegamento punto-punto ha esattamente due capi, e non si spreca nessun indirizzo utilizzabile. Per esempio `10.0.12.0/30`: `.1` è crouter, `.2` è R2, `.3` il broadcast. → [cap. 00 §5.5](00-fondamenti-reti.md#%2A%2A5.5.%20Esempio%20svolto%20con%20una%20%2F30%2A%2A)

**D22. Come decide pc1 che deve passare dal gateway per raggiungere pc2?**
Fa l'AND della destinazione con la propria maschera: `10.0.4.100 AND 255.255.255.0 = 10.0.4.0`, diverso dalla sua rete `10.0.1.0`. Quindi la consegna è indiretta, il next hop è il default gateway `10.0.1.1` e ARP ne trova il MAC. → [cap. 00 §6](00-fondamenti-reti.md#%2A%2A6.%20Consegna%20diretta,%20gateway%20e%20next%20hop%2A%2A)

**D23. Che differenza c'è fra destinazione e next hop? Dove sono scritti?**
La destinazione è nell'header IP e non cambia mai. Il next hop lo dà la tabella di routing, cambia a ogni router e nel pacchetto non compare: diventa solo il MAC di destinazione del frame. → [cap. 00 §6.4](00-fondamenti-reti.md#%2A%2A6.4.%20Il%20next%20hop%2A%2A)

**D24. Perché il router deve ricalcolare il checksum IP ma non quello TCP o UDP?**
Il checksum IP copre l'header, che contiene il TTL appena diminuito. Il checksum TCP o UDP copre il segmento e uno pseudo-header con indirizzi, protocollo e lunghezza, ma non il TTL: il router non lo tocca. → [cap. 01 §7.2](01-protocolli-e-sistema.md#%2A%2A7.2.%20L'header%20UDP%2A%2A)

**D25. Perché RIP viaggia su UDP e in multicast?**
Gli annunci sono piccoli e periodici: se uno si perde arriva il successivo, quindi l'affidabilità di TCP non serve. Il multicast `224.0.0.9`, con TTL 1, raggiunge con un solo invio tutti i router RIP del collegamento, e TCP non lo permette. → [cap. 01 §7.3](01-protocolli-e-sistema.md#%2A%2A7.3.%20Perché%20RIPv2%20usa%20UDP%2A%2A)

**D26. Che cos'è il conteggio all'infinito e come lo limita RIP?**
Dopo un guasto due router possono continuare a rimandarsi una rotta che non esiste più, aumentando la metrica di 1 a ogni scambio. RIP lo limita con l'infinito a 16, lo split horizon, il poisoned reverse e i triggered update. → [cap. 01 §11.4](01-protocolli-e-sistema.md#%2A%2A11.4.%20Il%20conteggio%20all'infinito%2A%2A)

**D27. Su R2 chi inoltra i pacchetti, FRR o il kernel?**
Il kernel Linux, abilitato con `ip_forward=1`. FRR è il piano di controllo: `ripd` scambia gli annunci, `zebra` installa le rotte nel kernel (`proto rip metric 20`, dove 20 non è la metrica RIP). Su R1 invece crouter fa entrambe le cose. → [cap. 01 §13.2](01-protocolli-e-sistema.md#%2A%2A13.2.%20Chi%20fa%20che%20cosa%20su%20R2,%20R3%20e%20R4%2A%2A)

**D28. Che cosa fa ancora il kernel per un router in userspace?**
Gestisce le interfacce `veth` e il namespace, copia i frame ricevuti nei socket `AF_PACKET` e trasmette quelli passati con `send`, sospende e risveglia crouter in `select`, consegna i segnali e protegge la memoria. Non inoltra e non ha IP sulle interfacce di R1. → [cap. 01 §14.6](01-protocolli-e-sistema.md#%2A%2A14.6.%20Che%20cosa%20significa%20un%20router%20in%20userspace%2A%2A)

---

### **7. Piano di studio fino al 14 dicembre**

Il calendario giorno per giorno, con un obiettivo verificabile per ogni giornata, è ora nell'indice: [Piano di studio in sette giorni](README.md#Piano%20di%20studio%20in%20sette%20giorni). Gli ultimi due giorni usano questo capitolo: domenica 13 due prove generali cronometrate (apertura, demo narrata, passaggi A, B e C, domande del §6) e una sola esecuzione di `bash test/demo.sh` come controllo; lunedì 14 alle 7:30 accendi il PC e prepara le tre finestre e la topologia come al §2.

---

### **8. Che cosa avere pronto lunedì mattina**

Per l'incontro del 14/12 non si carica e non si invia nulla: si mostra il progetto dal tuo PC.

- [ ] PC carico e collegato. Le tre finestre Bash come root, in WSL o nel guest Lima, aperte nella cartella del progetto (§2).
- [ ] `bash test/topo.sh up` già lanciato. crouter **non** ancora avviato: lo avvii davanti al docente (passo 2 della demo).
- [ ] Aperti in VS Code:
  - `relazione/relazione.pdf`;
  - questa scaletta;
  - `src/ripd.c`, `src/forward.c`, `src/arp.c` e `src/parse.c`, per i tre passaggi del §4.
- [ ] Piano B: le figure 1–7 della relazione (§5) e i file in `relazione/cattura/run1/`.
- [ ] Il repository GitHub aperto nel browser, se vuoi mostrare la cronologia del lavoro.

---

### **9. Riepilogo**

- Apertura: userspace e socket raw, piano dati, RIPv2, interoperabilità con FRR.
- Demo in 4 passi: porte Ethernet di R1 senza IPv4 nel kernel → rotta appresa → pacchetto inoltrato → FRR ha imparato da me.
- Tre passaggi da spiegare con file e funzioni: **A** RIP → RIB, **B** next hop e MAC, **C** modifiche al frame.
- Se il laboratorio non parte: le stesse evidenze nelle figure 1–7 della relazione.

### **10. Domande di autoverifica**

1. Riesci a fare l'apertura in meno di 90 secondi senza leggere?
2. Sai fare il Passaggio C partendo dai byte `4001 2843` e arrivando a `3f01 2943`?
3. Che cosa rispondi se il docente indica una voce `metric: 16` e chiede da dove viene?
4. Che cosa fai se all'avvio crouter dice `No such device`?

### **11. Risposte ragionate**

1. Cronometrati. Se sfori, taglia i dettagli del piano dati e tieni: userspace, socket raw, RIPv2, interoperabilità con FRR.
2. TTL `40 → 3f` (parola `4001 → 3f01`); checksum con la RFC 1624: ~`2843` = `d7bc`, più `bffe` e `3f01` dà `1d6bb`, si ripiega in `d6bc`, e il complemento è `2943`. Le funzioni sono `forward_ip` → `ipv4_ttl_dec` in `parse.c`.
3. È il poisoned reverse di `send_update`: quella rotta esce dall'interfaccia su cui sto annunciando (`e->ifidx == ifidx`), quindi la annuncio lì come irraggiungibile. Vale anche per la rete connessa del collegamento.
4. Ho lanciato crouter fuori dal namespace: rilancialo con `ip netns exec r1 ./build/crouter -c conf/r1.conf -v`.
