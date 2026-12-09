# **Capitolo 09 — Lettura guidata dell'intera codebase**

Per seguire gli indirizzi dalla configurazione alle strutture C e distinguere i MAC della demo da quelli del guest, vedi [R1-crouter in IMUNES e WSL](r1-imunes-e-wsl.md).

[← Indice](README.md) · Prerequisiti: capitoli [05](05-avvio-e-frame.md), [06](06-inoltro.md) e [07](07-rip-e-frr.md) · Tempo: ~120 min, con i sorgenti aperti accanto

> 💡 **Prima lettura (30 minuti).** [Visione d'insieme](#%2A%2A1.%20Visione%20d'insieme%2A%2A), poi le schede di [`forward.c/h`](#%2A%2A9.%20forward.c%2Fh%20—%20il%20motore%20di%20inoltro%2A%2A), [`arp.c/h`](#%2A%2A7.%20arp.c%2Fh%20—%20da%20IP%20a%20MAC%2A%2A) e [`ripd.c/h`](#%2A%2A11.%20ripd.c%2Fh%20—%20RIPv2%2A%2A). Gli altri moduli (log, config, parse, icmp) alla seconda lettura.

**Esercizio lampo.** Senza guardare il capitolo, disegna su carta la catena di chiamate da `select()` fino a `netio_send()` per un pacchetto da inoltrare, indicando per ogni funzione il file. Poi controlla con la [Visione d'insieme](#%2A%2A1.%20Visione%20d'insieme%2A%2A).

> [!success] Soluzione
> `main` (`main.c`) → `select` → `netio_recv` (`netio.c`) → `handle_frame` (`main.c`) → `ipv4_valid` (`parse.c`) → `forward_ip` (`forward.c`) → `rib_lookup` (`rib.c`) → `ipv4_ttl_dec` (`parse.c`) → `arp_output` (`arp.c`) → `netio_send` (`netio.c`).

Questo capitolo è una **mappa**. Per ogni modulo trovi responsabilità, stato, chiamanti, effetti, errori e legame con la demo. Per ogni funzione significativa trovi il punto della wiki in cui è spiegata a fondo. Usala così: apri il file sorgente, leggi la scheda qui, poi leggi il codice dall'alto in basso. Tutti gli esempi usano la stessa topologia e gli stessi indirizzi degli altri capitoli ([capitolo 00](00-fondamenti-reti.md#%2A%2A7.1.%20La%20topologia%20della%20demo%2A%2A)).

---

### **Indice del capitolo**

1. [Visione d'insieme](#%2A%2A1.%20Visione%20d'insieme%2A%2A)
2. [common.h — il vocabolario comune](#%2A%2A2.%20common.h%20—%20il%20vocabolario%20comune%2A%2A)
3. [log.c/h — i messaggi a schermo](#%2A%2A3.%20log.c%2Fh%20—%20i%20messaggi%20a%20schermo%2A%2A)
4. [config.c/h — la configurazione](#%2A%2A4.%20config.c%2Fh%20—%20la%20configurazione%2A%2A)
5. [netio.c/h — il confine con il kernel](#%2A%2A5.%20netio.c%2Fh%20—%20il%20confine%20con%20il%20kernel%2A%2A)
6. [parse.c/h — l'aritmetica dei checksum](#%2A%2A6.%20parse.c%2Fh%20—%20l'aritmetica%20dei%20checksum%2A%2A)
7. [arp.c/h — da IP a MAC](#%2A%2A7.%20arp.c%2Fh%20—%20da%20IP%20a%20MAC%2A%2A)
8. [rib.c/h — la tabella di routing](#%2A%2A8.%20rib.c%2Fh%20—%20la%20tabella%20di%20routing%2A%2A)
9. [forward.c/h — il motore di inoltro](#%2A%2A9.%20forward.c%2Fh%20—%20il%20motore%20di%20inoltro%2A%2A)
10. [icmp.c/h — risposte ed errori](#%2A%2A10.%20icmp.c%2Fh%20—%20risposte%20ed%20errori%2A%2A)
11. [ripd.c/h — RIPv2](#%2A%2A11.%20ripd.c%2Fh%20—%20RIPv2%2A%2A)
12. [main.c — l'orchestratore](#%2A%2A12.%20main.c%20—%20l'orchestratore%2A%2A)
13. [Il materiale intorno al codice](#%2A%2A13.%20Il%20materiale%20intorno%20al%20codice%2A%2A)
14. [Riepilogo](#%2A%2A14.%20Riepilogo%2A%2A)
15. [Domande di autoverifica](#%2A%2A15.%20Domande%20di%20autoverifica%2A%2A)
16. [Risposte ragionate](#%2A%2A16.%20Risposte%20ragionate%2A%2A)

---

### **1. Visione d'insieme**

```
                  ┌─────────────────────────── main.c ───────────────────────────┐
  conf/r1.conf ──►│ config_load ─► netio_open ─► rib_set(C/S) ─► ripd_init        │
                  │                                                               │
                  │  loop: select ─► netio_recv ─► handle_frame ─┬─► arp_input    │
                  │                                              ├─► ripd_input   │
                  │                                              ├─► icmp_input   │
                  │                                              └─► forward_ip   │
                  │        arp_tick, ripd_tick (timer)                            │
                  └───────────────────────────────────────────────────────────────┘
  forward_ip ─► rib_lookup ─► ipv4_ttl_dec ─► arp_output ─► netio_send
  ripd_input ─► process_entry ─► rib_set / rib_find ─► schedule_trigger
  ripd_tick  ─► send_update ─► send_packet ─► netio_send
```

| File | Righe | Ruolo in una frase |
|---|---|---|
| [`common.h`](../src/common.h) | 206 | header di protocollo, stato del router, piccole utilità |
| [`log.c/h`](../src/log.c) | 70+33 | stampa con orario e livello |
| [`config.c/h`](../src/config.c) | 130+31 | legge il file di configurazione |
| [`netio.c/h`](../src/netio.c) | 133+28 | socket raw: apri, ricevi, trasmetti |
| [`parse.c/h`](../src/parse.c) | 112+33 | checksum e validazione IPv4 |
| [`arp.c/h`](../src/arp.c) | 245+35 | cache ARP, risposte, coda di attesa |
| [`rib.c/h`](../src/rib.c) | 157+61 | tabella di routing e longest prefix match |
| [`forward.c/h`](../src/forward.c) | 68+19 | il motore di inoltro |
| [`icmp.c/h`](../src/icmp.c) | 137+35 | Echo Reply ed errori ICMP |
| [`ripd.c/h`](../src/ripd.c) | 442+32 | RIPv2 |
| [`main.c`](../src/main.c) | 260 | avvio, smistamento, ciclo degli eventi |

Totale circa 2.270 righe, commenti compresi (molto abbondanti). Le uniche dipendenze sono la libc e gli header Linux.

---

### **2. common.h — il vocabolario comune**

**Responsabilità.** Definisce ciò che tutti i moduli condividono:

- le costanti `MAX_IFACES = 8`, `FRAME_BUF_SZ = 2048`, `ETH_HDR_LEN = 14`, `ETHERTYPE_IPV4`, `ETHERTYPE_ARP`;
- le struct degli header di protocollo `eth_hdr`, `arp_pkt`, `ipv4_hdr`, `icmp_hdr`, `udp_hdr`, tutte `packed` ([capitolo 02](02-c-per-reti.md));
- lo stato `struct iface` e `struct router`;
- cinque funzioni `static inline`.

| Funzione | Cosa fa | Usata da | Spiegata in |
|---|---|---|---|
| [`prefix_to_mask(len)`](../src/common.h#L146) | 24 → `255.255.255.0` in network order; caso `len == 0` gestito a parte (lo shift di 32 bit sarebbe indefinito) | `config_load`, `rib_lookup`, `send_update` | [cap. 02](02-c-per-reti.md) |
| [`mono_now()`](../src/common.h#L155) | secondi da un orologio **monotono** (`CLOCK_MONOTONIC`), immune ai cambi d'ora | ARP, RIB, RIP | sotto |
| [`ip_str(ip)`](../src/common.h#L173) | IP → testo con `inet_ntop`, 4 buffer a rotazione | log | [cap. 02](02-c-per-reti.md#%2A%2A7.3.%20Le%20quattro%20funzioni%2C%20scheda%20di%20riferimento%2A%2A) |
| [`mac_str(m)`](../src/common.h#L185) | MAC → `aa:bb:…`, 2 buffer a rotazione | log | [cap. 02](02-c-per-reti.md) |
| [`ip_is_ours(rt, ip)`](../src/common.h#L198) | vero se `ip` è di una nostra interfaccia | `handle_frame`, `ripd_input`, `process_entry` | [cap. 05](05-avvio-e-frame.md#%2A%2A9.%20handle_frame%2C%20lo%20smistamento%2A%2A) |

**Perché `CLOCK_MONOTONIC`.** I timer di RIP e ARP misurano **intervalli**. Se qualcuno spostasse l'ora di sistema indietro di un'ora, con `time()` tutte le rotte sembrerebbero «del futuro»; con l'orologio monotono non succede.

**Perché i buffer a rotazione.** `printf("%s -> %s", ip_str(a), ip_str(b))` chiama `ip_str` due volte prima di stampare. Con un solo buffer statico la seconda chiamata sovrascriverebbe la prima e vedresti due volte lo stesso IP.

---

### **3. log.c/h — i messaggi a schermo**

**Responsabilità.** `log_msg(livello, formato, ...)` stampa `HH:MM:SS.mmm [LIV] messaggio`, colorato solo se l'uscita è un terminale (`isatty`). Le macro `LOG_ERR`, `LOG_WARN`, `LOG_INFO` e `LOG_DEBUG` evitano di passare il livello a mano. `-v` abbassa la soglia a DEBUG.

**Stato.** `g_level` (soglia) e `g_color` (−1 = «da decidere» al primo messaggio).

**Dettagli da saper spiegare.**

- `__attribute__((format(printf, 2, 3)))` fa controllare a gcc che i `%d` e i `%s` corrispondano agli argomenti, come per `printf`.
- `fflush(stdout)` dopo ogni riga: se l'uscita va su file (come in `demo.sh`, `> /tmp/crouter.log`), senza flush le ultime righe resterebbero nel buffer. `demo.sh` le legge mentre crouter gira.

**Legame con la demo.** Ogni riga del log citata nei capitoli passa da qui. Le righe `[DBG ]` compaiono solo con `-v`.

---

### **4. config.c/h — la configurazione**

**Responsabilità.** [`config_load`](../src/config.c#L43) legge le righe `interface` e `static`; [`parse_cidr`](../src/config.c#L20) converte `"a.b.c.d/len"` con `sscanf("%15[0-9.]/%u")` e `inet_pton`.

**Stato prodotto.** `rt->ifaces[]` (nome, IP, prefisso, maschera, flag `rip`, `fd = -1`) e l'array `static_route[]` con il prefisso già normalizzato (bit host azzerati: `10.0.4.5/24` diventa `10.0.4.0/24`).

**Chiamanti.** Solo `main()`.

**Errori.** File assente, direttiva sconosciuta, CIDR malformato, prefisso > 32, troppe interfacce o rotte: `LOG_ERR` con file e riga, ritorno `-1`, `main` esce con 1.

**Limite minore.** Un'opzione diversa da `rip` dopo l'indirizzo (per esempio `RIP` in maiuscolo) viene ignorata in silenzio.

**Spiegazione completa:** [capitolo 05](05-avvio-e-frame.md#%2A%2A3.%20config_load%2C%20dal%20file%20di%20testo%20allo%20stato%2A%2A).

---

### **5. netio.c/h — il confine con il kernel**

**Responsabilità.** È l'unico modulo che tocca i socket.

| Funzione | Cosa fa | Chiamanti | Spiegata in |
|---|---|---|---|
| [`netio_open`](../src/netio.c#L16) | `socket(AF_PACKET, SOCK_RAW)` + ifindex + MAC + `bind` + promiscua | `main` | [cap. 05](05-avvio-e-frame.md#%2A%2A4.%20netio_open%2C%20un%20socket%20per%20interfaccia%2A%2A) |
| [`netio_recv`](../src/netio.c#L93) | `recvfrom` non bloccante; scarta `PACKET_OUTGOING` e `PACKET_OTHERHOST` | `main` (ciclo) | [cap. 05](05-avvio-e-frame.md#%2A%2A8.%20netio_recv%2C%20che%20cosa%20arriva%20a%20crouter%2A%2A) |
| [`netio_send`](../src/netio.c#L127) | `send()` del frame completo | ARP, ICMP, RIP | — |

**Errori.** All'apertura sono fatali (uscita). In ricezione `EAGAIN` è normale (coda vuota), `EINTR` fa ritentare, altri errori danno un `WARN`. In trasmissione un fallimento dà un `WARN` e il frame è perso.

**Legame con la demo.** Le righe `interfaccia ethX: ifindex=… mac=…`. Se lanci crouter senza root: `socket(eth1): Operation not permitted`.

---

### **6. parse.c/h — l'aritmetica dei checksum**

**Responsabilità.** Funzioni «matematiche» senza stato.

| Funzione | Cosa fa | Chiamanti | Spiegata in |
|---|---|---|---|
| `sum_bytes` (static) | somma a 16 bit big‑endian su 32 bit; byte dispari in coda come metà alta | `inet_cksum`, `udp_cksum` | sotto |
| `fold` (static) | ripiega i riporti e complementa | idem | sotto |
| [`inet_cksum`](../src/parse.c#L40) | checksum Internet, RFC 1071 | `ipv4_valid`, ICMP, `send_packet` | [cap. 01](01-protocolli-e-sistema.md#%2A%2A4.4.%20Il%20checksum%20Internet%2A%2A) |
| [`udp_cksum`](../src/parse.c#L47) | checksum UDP con pseudo‑header; 0 → `0xFFFF` | `send_packet` (RIP) | [cap. 07](07-rip-e-frr.md#%2A%2A3.%20Costruire%20e%20inviare%20i%20messaggi%2A%2A) |
| [`ipv4_valid`](../src/parse.c#L68) | 5 controlli: ≥ 20 byte, versione 4, IHL in [20, avail], `tot_len` in [IHL, avail], checksum = 0 | `handle_frame` | [cap. 05](05-avvio-e-frame.md#%2A%2A9.%20handle_frame%2C%20lo%20smistamento%2A%2A) |
| [`ipv4_ttl_dec`](../src/parse.c#L93) | TTL−1 con checksum incrementale RFC 1624 | `forward_ip` | [cap. 06](06-inoltro.md#TTL%20e%20checksum%20incrementale) |

**Come si verifica un checksum.** Si somma tutto, campo checksum compreso: se il risultato complementato è 0, l'header è integro. Per questo `ipv4_valid` controlla `inet_cksum(p, ihl) != 0`.

**Perché `sum_bytes` legge `p[0] << 8 | p[1]`.** Legge i byte a coppie come numeri big‑endian, indipendentemente dalla CPU. Il risultato è in ordine host; `inet_cksum` lo riconverte con `htons` per scriverlo nel pacchetto.

**Perché `udp_cksum` sostituisce 0 con `0xFFFF`.** In UDP il valore 0 nel campo significa «checksum assente». In complemento a uno `0x0000` e `0xFFFF` rappresentano lo stesso numero, quindi si trasmette il secondo.

---

### **7. arp.c/h — da IP a MAC**

**Responsabilità.** Rispondere alle richieste ARP per i nostri IP, mantenere la cache, risolvere i next hop con una coda di attesa.

**Stato.** `cache[64]` (IP, MAC, ultimo avvistamento) e `pend[16]` (frame interi da 2.048 byte in attesa). Sono `static`, a dimensione fissa e senza `malloc`.

| Funzione | Cosa fa | Chiamanti | Spiegata in |
|---|---|---|---|
| [`arp_init`](../src/arp.c#L42) | azzera tutto | `main` | — |
| [`arp_learn`](../src/arp.c#L48) | aggiorna o inserisce; se piena rimpiazza la più vecchia | `arp_input`, `ripd_input` | [cap. 06](06-inoltro.md#Da%20dove%20impara%20i%20MAC) |
| [`arp_lookup`](../src/arp.c#L77) | cerca un IP | `arp_output`, `flush_pending` | [cap. 06](06-inoltro.md#ARP%20—%20dal%20next%20hop%20al%20MAC) |
| `send_request` (static) | who‑has in broadcast | `arp_output`, `arp_tick` | [cap. 06](06-inoltro.md#Esempio%20con%20la%20cache%20inizialmente%20vuota%20%28reale%29) |
| `flush_pending` (static) | spedisce i frame in coda per un IP appena risolto | `arp_input` | idem |
| [`arp_input`](../src/arp.c#L137) | valida, impara il mittente, risponde alle request per noi, sblocca la coda sulle reply | `handle_frame` | [cap. 00](00-fondamenti-reti.md#%2A%2A6.5.%20Dal%20next%20hop%20al%20MAC,%20ARP%20in%20breve%2A%2A), [cap. 06](06-inoltro.md#Da%20dove%20impara%20i%20MAC) |
| [`arp_output`](../src/arp.c#L179) | trasmette subito o accoda + who‑has | `forward_ip` | [cap. 06](06-inoltro.md#ARP%20—%20dal%20next%20hop%20al%20MAC) |
| [`arp_tick`](../src/arp.c#L220) | ritrasmissioni (≥ 1 s, max 3), scadenza cache (300 s) | `main` (ciclo) | [cap. 06](06-inoltro.md#Se%20nessuno%20risponde) |

Nota: esistono **due** funzioni chiamate `send_request`, una in `arp.c` (ARP who‑has) e una in `ripd.c` (RIP Request). Non si scontrano perché sono entrambe `static`, cioè visibili solo dentro il proprio file.

**Errori ed effetti.** Coda piena → `WARN` e pacchetto scartato. Risoluzione fallita → `WARN` e scarto, senza Host Unreachable.

**Limiti (audit P11).**

- Impara da qualunque ARP visto, anche non diretto a noi; la RFC 826 aggiungerebbe una voce solo se siamo il destinatario.
- Più pacchetti in coda per lo stesso IP ritrasmettono ciascuno la propria richiesta.

**Legame con la demo.** Righe `ARP: …` con `-v`. Lo scenario che mostra la coda è il ping pc2 → pc1 subito dopo il riavvio di crouter.

---

### **8. rib.c/h — la tabella di routing**

**Responsabilità.** Conservare le rotte e rispondere a «dove mando questo indirizzo?».

**Stato.** `tab[128]` di `struct rib_entry`; `g_rt` (puntatore al router, solo per stampare i nomi delle interfacce); `dist[] = {0, 1, 120}` e `origin_ch[] = {'C', 'S', 'R'}`, indicizzati dall'`enum` delle origini.

| Funzione | Cosa fa | Chiamanti | Spiegata in |
|---|---|---|---|
| [`rib_init`](../src/rib.c#L24) | azzera e memorizza il router | `main` | — |
| [`rib_lookup`](../src/rib.c#L30) | longest prefix match, ignora metrica ≥ 16 | `forward_ip` | [cap. 06](06-inoltro.md#Longest%20prefix%20match) |
| [`rib_find`](../src/rib.c#L59) | ricerca esatta (prefisso, lunghezza) | `rib_set`, `process_entry` | [cap. 06](06-inoltro.md#Tre%20origini%20delle%20rotte) |
| [`rib_set`](../src/rib.c#L74) | inserisce o aggiorna, imposta `changed`, log `+`/`~` | `main`, `process_entry` | idem |
| [`rib_delete`](../src/rib.c#L110) | libera lo slot, log `-` | `ripd_tick` | [cap. 07](07-rip-e-frr.md#%2A%2A7.%20I%20tempi%20di%20RIP%20nel%20codice%2A%2A) |
| `rib_size` / `rib_slot` | accesso grezzo per le scansioni di RIP | `ripd.c` | — |
| [`rib_dump`](../src/rib.c#L129) | stampa la tabella (età e `(gc)` per le rotte RIP) | `main` (avvio, `SIGUSR1`, uscita) | [cap. 06](06-inoltro.md#La%20tabella%20di%20routing) |

**Errori.** Tabella piena → `LOG_ERR` e `NULL`.

**Punto delicato.** Gli spareggi per distanza amministrativa e per metrica in `rib_lookup` non scattano mai; la precedenza vera sta in `process_entry`. Vedi [cap. 06](06-inoltro.md#La%20distanza%20amministrativa%20—%20dove%20agisce%20davvero) (audit P6).

---

### **9. forward.c/h — il motore di inoltro**

**Responsabilità.** Una sola funzione, [`forward_ip`](../src/forward.c#L16): TTL → lookup → TTL−1 → next hop → MAC sorgente → `arp_output`. Non ha stato proprio.

**Chiamanti.** `handle_frame`.

**Effetti.** Modifica il frame in loco (TTL, checksum, MAC sorgente) e lo consegna ad ARP. In alternativa genera Time Exceeded o Net Unreachable.

**Limiti (audit P13).** Nessuna frammentazione né gestione MTU/DF, nessun ICMP Redirect.

**Spiegazione completa:** [capitolo 06](06-inoltro.md#Il%20percorso%20di%20forward_ip).

---

### **10. icmp.c/h — risposte ed errori**

| Funzione | Cosa fa | Chiamanti | Spiegata in |
|---|---|---|---|
| [`icmp_input`](../src/icmp.c#L11) | verifica il checksum ICMP; Echo Request → Echo Reply riscrivendo il frame | `handle_frame` | [cap. 06](06-inoltro.md#Echo%20Reply%20—%20il%20ping%20verso%20il%20router) |
| [`icmp_send_error`](../src/icmp.c#L62) | costruisce Time Exceeded o Unreachable citando header + 8 byte; rispetta i casi «non rispondere» della RFC 1122 | `forward_ip`, `handle_frame` | [cap. 06](06-inoltro.md#Errori%20—%20Time%20Exceeded,%20Net%20Unreachable,%20Port%20Unreachable) |

**Stato.** Un contatore `static uint16_t ip_id` per il campo identificativo dei pacchetti d'errore (nella cattura del Time Exceeded: `id 1`).

**Semplificazione (audit P12).** L'errore torna al MAC del nodo precedente sull'interfaccia d'ingresso, senza lookup.

---

### **11. ripd.c/h — RIPv2**

**Responsabilità.** Il control plane: Request all'avvio, risposta alle Request, elaborazione dei Response, timer, annunci periodici e triggered.

**Stato.** `enabled`, `t_periodic` (prossimo periodico), `t_trigger` (prossimo triggered, 0 = nessuno), più i campi RIP dentro ogni `rib_entry` (`last_update`, `garbage_at`, `changed`).

| Funzione | Cosa fa | Chiamanti | Spiegata in |
|---|---|---|---|
| `clear_changed` (static) | azzera i flag `changed` dopo un annuncio | `ripd_tick` | [cap. 07](07-rip-e-frr.md#%2A%2A7.%20I%20tempi%20di%20RIP%20nel%20codice%2A%2A) |
| `schedule_trigger` (static) | programma un triggered fra 1 e 4 s | `process_entry`, `ripd_tick` | idem |
| [`send_packet`](../src/ripd.c#L83) (static) | costruisce Ethernet + IP + UDP e trasmette | `send_update`, `send_request` | [cap. 07](07-rip-e-frr.md#%2A%2A3.%20Costruire%20e%20inviare%20i%20messaggi%2A%2A) |
| [`send_update`](../src/ripd.c#L132) (static) | Response con poisoned reverse, a blocchi di 25 voci | `ripd_input`, `ripd_tick` | [cap. 07](07-rip-e-frr.md#%2A%2A6.%20Perch%C3%A9%20si%20usa%20il%20poisoned%20reverse%2A%2A) |
| [`send_request`](../src/ripd.c#L184) (static) | Request «tutta la tabella» | `ripd_init` | [cap. 07](07-rip-e-frr.md#%2A%2A2.2.%20Una%20Request%20reale%2A%2A) |
| [`ripd_init`](../src/ripd.c#L201) | attiva RIP se serve, Request, primo periodico fra 3 e 5 s | `main` | [cap. 05](05-avvio-e-frame.md#%2A%2A5.%20Le%20rotte%20iniziali%20e%20l%27avvio%20di%20RIP%2A%2A) |
| [`process_entry`](../src/ripd.c#L222) (static) | il cuore distance vector | `ripd_input` | [cap. 07](07-rip-e-frr.md#%2A%2A5.%20Da%20una%20voce%20alla%20tabella%2A%2A) |
| [`ripd_input`](../src/ripd.c#L323) | validazioni, impara il MAC, smista Request e Response | `handle_frame` | idem |
| [`ripd_tick`](../src/ripd.c#L392) | timeout 180 s, garbage 120 s, triggered, periodico 25–35 s | `main` (ciclo) | [cap. 07](07-rip-e-frr.md#%2A%2A7.%20I%20tempi%20di%20RIP%20nel%20codice%2A%2A) |

**Errori ed effetti.** Ogni messaggio non conforme viene scartato in silenzio (alcuni casi con un `DEBUG`).

**Limiti.**

- Nessuna autenticazione (audit P10).
- Checksum UDP non verificato in ingresso.
- Nessuna rilevazione dei link (P9).
- Si risponde solo alle Request «tutta la tabella».
- Tutte le rotte in tabella (anche connesse e statiche) vengono annunciate su ogni interfaccia RIP: è come un «redistribute connected/static» sempre attivo.

---

### **12. main.c — l'orchestratore**

| Funzione | Cosa fa | Spiegata in |
|---|---|---|
| [`on_signal`](../src/main.c#L42) | imposta `g_stop` o `g_dump` | [cap. 05](05-avvio-e-frame.md#%2A%2A6.%20I%20segnali%2A%2A) |
| [`handle_frame`](../src/main.c#L55) | smistamento ARP / RIP / ICMP locale / inoltro | [cap. 05](05-avvio-e-frame.md#%2A%2A9.%20handle_frame%2C%20lo%20smistamento%2A%2A) |
| [`main`](../src/main.c#L132) | argomenti, inizializzazione, ciclo, arresto | [cap. 05](05-avvio-e-frame.md#%2A%2A1.2.%20La%20mappa%20delle%20chiamate%20all%27avvio%2A%2A) |

**Stato.** `rt`, `st[]` (rotte statiche lette), `frame[2048]` (unico buffer di ricezione, riusato a ogni frame), flag dei segnali.

**Errori fatali.** Argomenti sbagliati (stampa `uso: …`), configurazione, apertura delle interfacce, statica con gateway non raggiungibile. Errore di `select` diverso da `EINTR`: esce dal ciclo e termina in modo pulito.

---

### **13. Il materiale intorno al codice**

| File | Che cosa fa | Quando serve |
|---|---|---|
| [`Makefile`](../Makefile) | `make` (ottimizzato), `make debug` (`-O0 -g` per gdb e Valgrind), `make clean` | sempre, prima della demo |
| [`test/topo.sh`](../test/topo.sh) | `up` / `down` / `status` / `vtysh` della topologia a namespaces con FRR | demo |
| [`test/offload.sh`](../test/offload.sh) | spegne il checksum offload e il GRO sui veth (chiamato da `topo.sh up`) | automatico |
| [`test/demo.sh`](../test/demo.sh) | compila, rifà la topologia da zero, attende le rotte (via R2), esegue demo principale e approfondimenti, salva in `relazione/cattura/ultima/` (o `OUT=…`), smonta tutto (`--keep` per lasciarlo attivo). Circa 3 min | prova completa, catture per la relazione |
| [`test/lib.sh`](../test/lib.sh) | funzioni comuni: `ns`, `wait_for` (attesa con timeout), `rib_dump`/`rib_via` (RIB via `SIGUSR1`), misura dei tempi | usato dagli altri script |
| [`test/scenari/guasto_link.sh`](../test/scenari/guasto_link.sh) | verifica la rotta via R2, ping continuo con orari, spegne il link R2–R3, attende la rotta via R4, misura interruzione e tempi, ripristina il link e attende il ritorno a R2 | approfondimento «guasto» |
| [`test/scenari/misura_guasto.sh`](../test/scenari/misura_guasto.sh) | ripete N volte `guasto_link.sh` e tabula i tempi | misure della relazione §4.1 |
| [`test/run_static.sh`](../test/run_static.sh) | modalità statica: rotte di ritorno su R2/R3/R4 **solo qui** + crouter con `r1_static.conf` | approfondimento «statico» |
| [`test/run_rip.sh`](../test/run_rip.sh) | rimuove le rotte statiche di ritorno e (ri)avvia crouter con RIP | ritorno dalla modalità statica |
| [`test/scenari/fuzz.py`](../test/scenari/fuzz.py) | 2.200 frame malformati da pc1 | robustezza (non raggiunge il parser RIP: vedi relazione §5) |
| [`conf/frr/*/ripd.conf`](../conf/frr/r2/ripd.conf) | `router rip`, `version 2`, `network ethX`, timer 30/180/120; su R4 anche `offset-list ALL out 1` (percorso di riserva) | FRR su R2, R3, R4 |
| [`relazione/render_img.sh`](../relazione/render_img.sh), [`build_pdf.sh`](../relazione/build_pdf.sh) | figure dalle catture autentiche; PDF dal Markdown | relazione |
| [`imunes/`](../imunes/README.md) | topologia `.imn` e `deploy_crouter.sh` (copia un crouter statico in R1, rotte di default, `offset-list` su R4 via `vtysh`) | appendice, collaudata il 7/12/2026 nella VM |

**Perché `offload.sh` è necessario.** Sui veth il kernel può lasciare il checksum TCP/UDP «da completare» all'hardware (offload). crouter inoltra i byte come sono, e pc2 scarterebbe i segmenti. Spegnendo l'offload, il kernel calcola il checksum subito. È un dettaglio dell'emulazione, non di crouter.

---

### **14. Riepilogo**

- Undici file, ognuno con una responsabilità netta. Tutto lo stato è `static` e a dimensione fissa.
- Il flusso dei dati è `netio → handle_frame → {arp, ripd, icmp, forward} → arp_output → netio`.
- Il control plane (`ripd`) scrive nella RIB; il data plane (`forward`) la legge.
- Gli errori d'avvio sono fatali; quelli a regime vengono registrati nel log e il pacchetto si scarta.

### **15. Domande di autoverifica**

1. Quale funzione legge la RIB e quali la scrivono?
2. Perché ci sono due `send_request` e il linker non protesta?
3. Dove vive il frame mentre aspetta la risposta ARP? E perché non basta un puntatore al buffer di `main`?
4. Quali moduli trasmettono frame? Passano tutti dallo stesso punto?
5. Che cosa succede se arrivano 200 rotte RIP?
6. Perché `mono_now()` e non `time(NULL)`?
7. Quale file modificheresti per aggiungere l'ICMP Host Unreachable quando ARP fallisce?

### **16. Risposte ragionate**

1. La **legge** `rib_lookup` (chiamata da `forward_ip`), e la scorre anche `send_update` per gli annunci. La **scrivono** `rib_set` (da `main` per connesse e statiche, da `process_entry` per RIP), `rib_delete` (da `ripd_tick`) e direttamente `process_entry`/`ripd_tick` quando cambiano metrica e timer di una voce esistente.
2. Sono entrambe `static`: il loro nome è visibile solo dentro il proprio file (`arp.c` e `ripd.c`), quindi per il linker sono due simboli privati distinti.
3. In `pend[i].frame`, una **copia** dentro `arp.c`. Il buffer `frame` di `main` viene riusato per il frame successivo appena `handle_frame` ritorna: un puntatore lo vedrebbe sovrascritto prima che arrivi la risposta ARP.
4. ARP (who‑has, risposte, coda), ICMP (reply ed errori), RIP (`send_packet`) e l'inoltro tramite `arp_output`. Passano tutti da `netio_send`, l'unico punto che chiama `send()`.
5. La RIB ha 128 posti: oltre quel numero `rib_set` stampa `RIB piena, impossibile aggiungere …` e la rotta viene ignorata. Nella demo le rotte sono 6.
6. L'orologio monotono non torna mai indietro e non risente di NTP o di cambi manuali dell'ora, quindi gli intervalli di 180 s, 120 s e 300 s restano corretti.
7. `arp.c`, in `arp_tick`, dove il pacchetto viene scartato dopo 3 tentativi: lì si chiamerebbe `icmp_send_error(..., ICMP_DEST_UNREACH, ICMP_CODE_HOST_UNREACH)`. Il codice `ICMP_CODE_HOST_UNREACH` è già definito in `icmp.h`. Servirebbe però conservare anche l'interfaccia d'ingresso del pacchetto originale. È un'estensione, non un intervento da fare prima dell'orale.
