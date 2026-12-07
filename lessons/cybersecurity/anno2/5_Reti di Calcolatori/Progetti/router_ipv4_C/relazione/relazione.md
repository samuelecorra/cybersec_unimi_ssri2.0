# **crouter — Router IPv4 userspace in C con RIPv2**

## **Relazione del progetto integrativo di Reti di Calcolatori**

_SSRI — Università degli Studi di Milano — discussione del 14 dicembre 2026_

---

### **0. Preambolo — Prerequisiti teorici e riferimenti**

Questo preambolo raccoglie in forma sintetica i **concetti**, gli **acronimi** e gli **strumenti software** che ricorrono nella relazione. Chi ha già dimestichezza con le reti può usarlo solo come glossario.

#### **0.1. Infarinatura teorica**

**I tre livelli in gioco.** Un pacchetto attraversa più livelli della pila di rete:

- il **livello 2** (collegamento, _Ethernet_) muove _frame_ fra dispositivi adiacenti identificati dal **MAC**;
- il **livello 3** (rete, _IP_) muove _pacchetti_ fra reti diverse tramite l'**instradamento**;
- il **livello 4** (trasporto, _UDP/TCP_) offre un canale fra applicazioni.

`crouter` opera soprattutto al livello 3, ma riceve e costruisce anche i frame di livello 2.

**Frame Ethernet ed EtherType.** Ogni frame ha un MAC di destinazione, un MAC sorgente e un campo _EtherType_ che dice cosa trasporta: `0x0800` = IPv4, `0x0806` = ARP.

**ARP (Address Resolution Protocol).** Per consegnare un pacchetto IP a un vicino sulla stessa LAN serve il suo MAC. ARP lo scopre con una _request_ in broadcast («chi ha l'IP X?») a cui il titolare risponde con una _reply_.

**IPv4.** L'header contiene gli indirizzi sorgente e destinazione (32 bit), un **TTL** (_Time To Live_) decrementato a ogni router — quando non può più essere decrementato il pacchetto è scartato, difesa contro i cicli — e un **checksum** che protegge l'header.

**ICMP.** Messaggi di controllo e diagnostica:

- l'**Echo Request/Reply** sta dietro al _ping_;
- il **Time Exceeded** è generato da un router che scarta un pacchetto per TTL esaurito, ed è ciò che rende i router visibili al _traceroute_;
- il **Destination Unreachable** segnala una rete o una porta irraggiungibile.

**Piano dati e piano di controllo.** Il **piano dati** (_data plane_) inoltra i singoli pacchetti verso il _next hop_. Il **piano di controllo** (_control plane_) costruisce la tabella di routing che il piano dati consulta. `crouter` implementa entrambi.

**Longest Prefix Match (LPM).** Fra tutte le rotte che contengono l'indirizzo di destinazione si sceglie la più **specifica**, cioè quella con il prefisso più lungo.

**RIP.** Il **Routing Information Protocol** è un protocollo _distance vector_. Ogni router annuncia periodicamente ai vicini le reti che sa raggiungere con una **metrica** (numero di _hop_); chi ascolta somma 1 e tiene il percorso più corto. La metrica massima utile è 15; **16 significa infinito**. **RIPv2** (RFC 2453) aggiunge a ogni voce la _subnet mask_ e il _next hop_, permettendo reti _classless_.

**FRR (FRRouting).** Suite open source di demoni di routing, erede di _Quagga_. Nella demo i router di riferimento R2, R3 e R4 eseguono FRR.

**Socket raw e router in spazio utente.** Di norma l'inoltro avviene nel _kernel_. `crouter` invece apre un **socket raw** (`AF_PACKET`) su ogni interfaccia, che gli consegna i frame Ethernet completi e gli permette di trasmetterne di costruiti a mano: l'intero lavoro di livello 2 e 3 è svolto dal programma, in **spazio utente**.

#### **0.2. Glossario degli acronimi**

| Acronimo        | Per esteso                                           | In breve                                                                     |
| --------------- | ---------------------------------------------------- | ---------------------------------------------------------------------------- |
| **ARP**         | Address Resolution Protocol                          | Trova il MAC associato a un IP nella LAN                                     |
| **RIP / RIPv2** | Routing Information Protocol (v2)                    | Routing dinamico _distance vector_; la v2 aggiunge subnet mask e next hop    |
| **FRR**         | FRRouting                                            | Suite di routing (erede di Quagga) usata dai router di riferimento           |
| **RFC**         | Request For Comments                                 | Documento che definisce uno standard di Internet                             |
| **ICMP**        | Internet Control Message Protocol                    | Messaggi di errore e diagnostica (ping, traceroute)                          |
| **UDP / TCP**   | User Datagram / Transmission Control Protocol        | Trasporto senza / con connessione; RIP viaggia su UDP porta 520              |
| **TTL**         | Time To Live                                         | Contatore decrementato a ogni hop (anti-ciclo)                               |
| **MAC**         | Media Access Control (address)                       | Indirizzo di livello 2 a 48 bit                                              |
| **MTU**         | Maximum Transmission Unit                            | Dimensione massima del contenuto di un frame (1500 byte su Ethernet)         |
| **LPM**         | Longest Prefix Match                                 | Scelta della rotta più specifica                                             |
| **RIB**         | Routing Information Base                             | La tabella di routing                                                        |
| **CIDR / VLSM** | Classless Inter-Domain Routing / Variable Length Subnet Mask | Notazione `rete/prefisso`; subnet di lunghezza diversa nella stessa rete |
| **AFI**         | Address Family Identifier                            | Campo RIP che indica il tipo di indirizzo (2 = IPv4)                         |
| **DF / MF**     | Don't Fragment / More Fragments                      | Flag di frammentazione dell'header IP                                        |
| **TOS / DSCP**  | Type of Service / Differentiated Services Code Point | Campo di priorità dell'header IP                                             |
| **veth**        | Virtual Ethernet (pair)                              | Coppia di interfacce virtuali collegate come i capi di un cavo               |
| **WSL**         | Windows Subsystem for Linux                          | Ambiente Linux integrato in Windows, usato per la demo                       |
| **IMUNES**      | Integrated Multiprotocol Network Emulator/Simulator  | Emulatore di rete con GUI usato nel corso (Appendice A)                      |
| **OVS**         | Open vSwitch                                         | Switch virtuale che collega i nodi in IMUNES                                 |

#### **0.3. Librerie, macro e funzioni di rete usate**

Il programma dipende **solo dalla libreria standard C e dagli header di Linux**.

| Header                       | Fornisce (usato per…)                                                              |
| ---------------------------- | ---------------------------------------------------------------------------------- |
| `<sys/socket.h>`             | `socket`, `bind`, `send`, `recvfrom`, `setsockopt`                                 |
| `<linux/if_packet.h>`        | `struct sockaddr_ll`, `struct packet_mreq`, costanti `PACKET_*` (socket raw Linux) |
| `<net/ethernet.h>`           | `ETH_P_ALL`                                                                        |
| `<arpa/inet.h>`              | `htons`/`htonl`/`ntohs`/`ntohl`, `inet_pton`/`inet_ntop`                           |
| `<netinet/in.h>`             | `struct in_addr`, `IPPROTO_*`, `IN_MULTICAST`                                      |
| `<net/if.h>` / `<sys/ioctl.h>` | `struct ifreq`, `ioctl` con `SIOCGIFINDEX` / `SIOCGIFHWADDR`                     |
| `<sys/select.h>`             | `select`, `fd_set`, `FD_ZERO`/`FD_SET`/`FD_ISSET`                                  |
| `<signal.h>`                 | `signal`, `sig_atomic_t`, `SIGINT`/`SIGTERM`/`SIGUSR1`                             |
| `<time.h>`                   | `clock_gettime(CLOCK_MONOTONIC)` per i timer                                       |
| `<stdint.h>` / `<stdbool.h>` | interi a larghezza fissa (`uint8_t`…), tipo `bool`                                 |

#### **0.4. Nota per chi apre il codice su Windows**

`crouter` è un programma **specifico per Linux**: usa i socket `AF_PACKET` e header come `linux/if_packet.h`, che su Windows non esistono. Aprendo il progetto in Visual Studio Code su Windows, l'analizzatore segnala errori del tipo _«cannot open source file "linux/if_packet.h"»_: è atteso e innocuo. Il progetto si compila ed esegue in Linux o in **WSL2** con `make`, senza warning (`gcc -Wall -Wextra`, verificato il 7/12/2026 con gcc 11.4).

---

### **1. Descrizione del progetto**

#### **1.1. Obiettivi**

Il progetto realizza da zero, in C, un **router IPv4 funzionante interamente in spazio utente**, chiamato **`crouter`**. Il programma riceve i frame Ethernet grezzi dalle interfacce, li analizza byte per byte, decide come inoltrarli e apprende dinamicamente le rotte dialogando con altri router tramite **RIPv2 (RFC 2453)**.

Come un apparato reale, il router ha due piani:

- il **piano dati**: ricezione e validazione dei frame, ARP con coda di attesa, longest prefix match, decremento del TTL con checksum incrementale, riscrittura dei MAC, messaggi ICMP;
- il **piano di controllo**: un demone RIPv2 che costruisce e aggiorna la tabella di routing scambiando annunci con i vicini.

La correttezza del protocollo è verificata facendo dialogare `crouter` con **FRRouting** (FRR, successore di Quagga): i router vicini eseguono il `ripd` standard di FRR, imparano le reti annunciate da `crouter` e gli forniscono le proprie.

> 📌 La traccia del progetto recita: _«Implementation of a router in c — funzionalità/protocolli di routing — modulo kernel space o quagga»_. Il progetto ne realizza una **variante**: il router non è un modulo del kernel né una configurazione di Quagga, ma un programma in **spazio utente su socket raw** che implementa sia l'inoltro sia RIPv2, mentre FRR (erede di Quagga) è usato come **controparte di interoperabilità**. Rispetto al modulo kernel evita i rischi di blocco del sistema e consente un debugging ordinario; rispetto alla sola configurazione di Quagga richiede di scrivere davvero parser, tabella di inoltro e macchina a stati del protocollo.

#### **1.2. Chi fa che cosa nella topologia**

Nel nodo R1, che esegue `crouter`, le interfacce **non hanno indirizzi IP a livello kernel** (si veda il §3.3): gli indirizzi `10.0.1.1`, `10.0.12.1` e `10.0.14.1` esistono solo nella configurazione di `crouter`. È quindi il programma, e non il sistema operativo, a rispondere ad ARP e ping e a inoltrare i pacchetti.

| Componente | Dove | Che cosa fa |
|---|---|---|
| **`crouter`** (questo progetto) | R1 | Tutto il livello 2–3 di R1: riceve i frame, risponde ad ARP, valida IPv4, sceglie la rotta, decrementa il TTL e aggiorna il checksum, risolve il MAC del next hop, ritrasmette, genera ICMP. Implementa RIPv2: request, response, annunci periodici e _triggered_, timer, poisoned reverse |
| Kernel Linux di R1 | R1 | Solo il trasporto dei frame da e verso i socket `AF_PACKET`. Nessun IP, nessuna rotta, `ip_forward = 0` |
| **FRRouting** (`zebra` + `ripd`) | R2, R3, R4 | Il protocollo RIPv2 dei router di riferimento; `zebra` installa le rotte apprese nel kernel |
| Kernel Linux | R2, R3, R4 | L'inoltro dei pacchetti su quei router (`ip_forward = 1`) |
| Kernel Linux | pc1, pc2 | Normali host con rotta di default verso il proprio router |
| Script `test/` | WSL2 | Creano la topologia (namespace, veth, MAC fissi), avviano FRR, eseguono e registrano la demo |

> 💡 Il progetto tocca l'intero programma del corso: livello 2 (Ethernet, ARP), livello 3 (IPv4, ICMP, inoltro, routing dinamico), livello 4 (UDP come trasporto di RIP), programmazione con socket e `select()`, emulazione di rete.

#### **1.3. Architettura a moduli**

Il codice (circa 2.270 righe di C, commenti compresi) è organizzato in moduli con responsabilità nette, ognuno in una coppia `.c/.h`:

```
                    ┌──────────────────────────────────────┐
                    │               crouter                │
  eth1 ◄──────────► │ netio ──► main/handle_frame          │
  eth2 ◄──────────► │             │   │    │      │        │
  eth3 ◄──────────► │            arp ripd icmp  forward    │
                    │             ▲    │           │       │
                    │             │    ▼           ▼       │
                    │             └── rib (LPM) ◄──┘       │
                    │  timer: timeout di select() → arp_tick, ripd_tick
                    └──────────────────────────────────────┘
```

| Modulo    | File          | Responsabilità                                                                                       |
| --------- | ------------- | ---------------------------------------------------------------------------------------------------- |
| `netio`   | `netio.c/h`   | Un socket `AF_PACKET/SOCK_RAW` per interfaccia; ricezione e trasmissione dei frame                    |
| `parse`   | `parse.c/h`   | Checksum Internet, checksum UDP, validazione dell'header IPv4, decremento del TTL (RFC 1624)          |
| `arp`     | `arp.c/h`     | Cache ARP con scadenza, risposte per i nostri IP, risoluzione del next hop con coda dei pacchetti     |
| `rib`     | `rib.c/h`     | Tabella di routing (rotte connesse, statiche, RIP) e longest prefix match                             |
| `forward` | `forward.c/h` | Motore di inoltro: TTL, lookup, next hop, riscrittura del MAC sorgente, consegna ad ARP               |
| `icmp`    | `icmp.c/h`    | Echo Reply, Time Exceeded, Destination Unreachable (rete e porta)                                    |
| `ripd`    | `ripd.c/h`    | RIPv2: request/response, update periodici e triggered, poisoned reverse, timer 180/120 s              |
| `config`  | `config.c/h`  | Lettura del file di configurazione (interfacce, rotte statiche, abilitazione di RIP)                  |
| `main`    | `main.c`      | Avvio, smistamento dei frame (`handle_frame`) ed event loop unico basato su `select()`               |

Tutte le strutture (tabella di routing da 128 voci, cache ARP da 64, coda ARP da 16 frame) sono statiche e a dimensione fissa: il codice di `crouter` non chiama mai `malloc`.

#### **1.4. Il piano dati, passo per passo**

Per ogni frame ricevuto, `handle_frame()` in `main.c` esegue questa sequenza:

1. **Demultiplexing Ethernet**: ARP al modulo `arp`; IPv4 prosegue; il resto si scarta.
2. **Validazione IPv4** (`parse.c:ipv4_valid`): versione 4, IHL, lunghezza totale coerente con i byte ricevuti, checksum. Un pacchetto malformato viene **scartato in silenzio**.
3. **Consegna locale**, se la destinazione è un IP di `crouter`, il multicast RIP `224.0.0.9` o un broadcast:
   - UDP porta 520 → `ripd`;
   - Echo Request → `icmp`, che risponde;
   - UDP verso un'altra porta → ICMP Port Unreachable.
4. **Inoltro** (`forward.c:forward_ip`):
   - se il TTL è ≤ 1, ICMP **Time Exceeded**;
   - altrimenti longest prefix match; senza rotta, ICMP **Net Unreachable**;
   - con la rotta: TTL − 1 con aggiornamento **incrementale** del checksum, scelta del next hop, MAC sorgente dell'interfaccia di uscita.
5. **Risoluzione ARP e trasmissione** (`arp.c:arp_output`): se il MAC del next hop è in cache il frame parte subito; altrimenti viene accodato e si invia una richiesta ARP.

#### **1.5. Il piano di controllo: RIPv2**

- **Trasporto**: UDP porta 520, annunci in multicast verso `224.0.0.9` (MAC `01:00:5e:00:00:09`), con TTL 1.
- **Messaggi**: una _Request_ «tutta la tabella» all'avvio su ogni interfaccia RIP; _Response_ periodiche (ogni 25–35 s, cioè 30 s con jitter casuale), _triggered_ (1–4 s dopo un cambiamento, con le sole rotte cambiate) e in risposta alle Request.
- **Metrica**: hop count, metrica ricevuta + 1; 16 = infinito.
- **Anti-ciclo**: **poisoned reverse** (§2.4), triggered update, tetto a 16.
- **Timer per rotta**: **timeout 180 s** (la rotta va a metrica 16) e **garbage collection 120 s** (poi viene cancellata).
- **Precedenza fra origini**: un annuncio RIP non sostituisce mai una rotta connessa o statica (§2.1).

---

### **2. Brani di codice significativi**

#### **2.1. Longest Prefix Match e precedenza delle rotte**

La tabella è un array di `struct rib_entry`. Per un indirizzo di destinazione, `rib_lookup()` sceglie fra le rotte che lo contengono quella con il **prefisso più lungo**, saltando le rotte a metrica 16 (in cancellazione):

```c
struct rib_entry *rib_lookup(uint32_t dst)
{
    struct rib_entry *best = NULL;
    for (int i = 0; i < RIB_MAX; i++) {
        struct rib_entry *e = &tab[i];
        if (!e->in_use || e->metric >= RIP_INFINITY)
            continue;
        if ((dst & prefix_to_mask(e->prefix_len)) != e->prefix)
            continue;
        if (!best ||
            e->prefix_len > best->prefix_len ||
            (e->prefix_len == best->prefix_len &&
             dist[e->origin] < dist[best->origin]) ||
            (e->prefix_len == best->prefix_len &&
             dist[e->origin] == dist[best->origin] &&
             e->metric < best->metric))
            best = e;
    }
    return best;
}
```

Il confronto contiene anche due criteri di spareggio a parità di lunghezza: la distanza amministrativa (`dist[]`, connessa 0, statica 1, RIP 120) e la metrica. **Nell'implementazione attuale questi spareggi non entrano mai in gioco.** `rib_set()` conserva una sola voce per ogni coppia (prefisso, lunghezza), e due rotte della stessa lunghezza che contengono lo stesso indirizzo hanno necessariamente lo stesso prefisso. La precedenza delle rotte connesse e statiche su quelle RIP è decisa **prima**, quando arriva un annuncio, in `ripd.c:process_entry()`:

```c
struct rib_entry *e = rib_find(prefix, plen);
...
if (e->origin != ORIG_RIP)
    return;   /* le rotte connesse/statiche vincono: RIP non le tocca    */
```

Le rotte connesse e statiche sono installate all'avvio, prima di qualunque annuncio: un vicino che annuncia una di quelle reti viene quindi ignorato. Il confronto in `rib_lookup()` resta una generalizzazione difensiva per un'eventuale tabella con più voci per prefisso.

> 💡 La scansione è lineare (128 voci). Con le sei rotte della demo il costo è trascurabile; per tabelle grandi la struttura naturale sarebbe un trie binario.

#### **2.2. Scelta del next hop e risoluzione ARP**

Il cuore di `forward_ip()` è breve:

```c
if (ih->ttl <= 1) {
    icmp_send_error(rt, in_ifidx, frame, len,
                    ICMP_TIME_EXCEEDED, 0);
    return;
}
struct rib_entry *e = rib_lookup(ih->daddr);
if (!e) {
    icmp_send_error(rt, in_ifidx, frame, len,
                    ICMP_DEST_UNREACH, ICMP_CODE_NET_UNREACH);
    return;
}
ipv4_ttl_dec(ih);
struct iface *out = &rt->ifaces[e->ifidx];
uint32_t next_hop = e->next_hop ? e->next_hop : ih->daddr;
struct eth_hdr *eh = (struct eth_hdr *)frame;
memcpy(eh->src, out->mac, 6);
size_t flen = ETH_HDR_LEN + ntohs(ih->tot_len);
arp_output(rt, e->ifidx, next_hop, frame, flen);
```

- Il **next hop** è il gateway della rotta (per `10.0.4.0/24` è R2, `10.0.12.2`). Per una rotta connessa, che ha `next_hop` uguale a 0, è la destinazione stessa.
- Il **MAC sorgente** diventa quello dell'interfaccia di uscita. Il **MAC di destinazione** lo scrive `arp_output()`:

```c
if (arp_lookup(next_hop, mac)) {              /* MAC noto: invio immediato */
    memcpy(((struct eth_hdr *)frame)->dst, mac, 6);
    netio_send(&rt->ifaces[ifidx], frame, len);
    return;
}
/* MAC ignoto: si conserva una COPIA del frame in pend[] e, se non è già
 * in corso una richiesta per lo stesso IP, si invia un who-has */
...
memcpy(slot->frame, frame, len);
if (!requested)
    send_request(rt, ifidx, next_hop);
```

Quando arriva la risposta, `arp_input()` aggiorna la cache e `flush_pending()` completa e trasmette i frame in coda. Se nessuno risponde, `arp_tick()` ritrasmette la richiesta una volta al secondo e dopo tre tentativi scarta il pacchetto. `crouter` impara i MAC anche dagli annunci RIP ricevuti (`ripd_input()` chiama `arp_learn()`): per questo, nella demo, il MAC di R2 è già noto prima del primo pacchetto da inoltrare.

#### **2.3. TTL e checksum incrementale (RFC 1624)**

Decrementare il TTL modifica l'header, quindi va aggiornato anche il checksum. Invece di ricalcolarlo su tutto l'header, `ipv4_ttl_dec()` applica la formula della RFC 1624, HC' = ~(~HC + ~m + m'), dove m è la parola a 16 bit che contiene TTL e protocollo:

```c
void ipv4_ttl_dec(struct ipv4_hdr *ih)
{
    uint16_t m = ((uint16_t)ih->ttl << 8) | ih->proto;   /* m  = TTL|proto (prima) */
    ih->ttl--;
    uint16_t m1 = ((uint16_t)ih->ttl << 8) | ih->proto;  /* m' = TTL|proto (dopo)  */

    uint32_t sum = (uint16_t)~ntohs(ih->checksum);
    sum += (uint16_t)~m;
    sum += m1;
    sum = (sum & 0xFFFF) + (sum >> 16);
    sum = (sum & 0xFFFF) + (sum >> 16);
    ih->checksum = htons((uint16_t)~sum);
}
```

Nella cattura della demo (§3.5) lo stesso pacchetto entra con la parola `4001` (TTL 64, protocollo 1) e checksum `2843`, ed esce con `3f01` e `2943`. Il conto a mano dà lo stesso risultato: ~`2843` = `d7bc`; `d7bc` + ~`4001` (`bffe`) + `3f01` = `0x1d6bb`; ripiegando il riporto si ottiene `d6bc`, e ~`d6bc` = **`2943`**. Il router successivo (R2) accetta il pacchetto, e il ping va a buon fine.

#### **2.4. Elaborazione di un annuncio RIP e poisoned reverse**

Ogni voce di una Response passa da `process_entry()`, che implementa la logica della RFC 2453 §3.9.2. La parte essenziale è il calcolo della nuova metrica e del next hop, seguito dall'inserimento:

```c
uint8_t metric = (uint8_t)(metric_in + 1 > RIP_INFINITY ? RIP_INFINITY
                                                        : metric_in + 1);
...
uint32_t nh = re->next_hop;
if (nh == 0 || (nh & ifc->mask) != (ifc->ip & ifc->mask) || ip_is_ours(rt, nh))
    nh = from;

struct rib_entry *e = rib_find(prefix, plen);
if (!e) {
    if (metric < RIP_INFINITY) {
        rib_set(prefix, plen, nh, ifidx, metric, ORIG_RIP);
        schedule_trigger();
    }
    return;
}
```

Se la rotta esiste già, la funzione distingue tre casi:

- l'annuncio viene dallo **stesso** gateway: rinfresca il timer; se la metrica è 16, avvia la cancellazione; se è cambiata, la accetta;
- l'annuncio viene da un gateway **diverso** con metrica **migliore**: cambia percorso;
- l'annuncio viene da un gateway diverso con metrica **uguale** e la rotta attuale non riceve aggiornamenti da oltre 90 s: cambia percorso anche in questo caso.

Il **poisoned reverse** è applicato in `send_update()` con una sola riga:

```c
uint8_t metric = (e->ifidx == ifidx) ? RIP_INFINITY : e->metric;
```

La condizione confronta l'**interfaccia di uscita della rotta** (`e->ifidx`) con l'interfaccia su cui si sta annunciando (`ifidx`). Ogni rotta che esce da quell'interfaccia viene annunciata lì con metrica 16. Ne fanno parte le rotte apprese dal vicino su quel collegamento, ma anche la **rete connessa** del collegamento stesso. Nella cattura del §3.6 l'annuncio di `crouter` verso R2 contiene a metrica 16 `10.0.4.0/24`, `10.0.23.0/30` e `10.0.34.0/30`, apprese via R2, e anche `10.0.12.0/30`, che è la rete connessa di `eth2`. Quest'ultima è innocua, perché R2 ha quella rete come connessa e non la sostituisce. FRR adotta invece lo _split horizon_ semplice: nel suo annuncio verso `crouter` **omette** le rotte apprese da `crouter` invece di avvelenarle.

#### **2.5. L'event loop unico con `select()`**

Tutto il router gira in **un solo processo a thread singolo**. `select()` attende contemporaneamente su tutti i socket con un timeout di 500 ms, che fa anche da «orologio» per i timer di ARP e RIP:

```c
struct timeval tv = { 0, 500 * 1000 };
int rc = select(maxfd + 1, &rfds, NULL, NULL, &tv);
...
if (rc > 0)
    for (int i = 0; i < rt.n_ifaces; i++)
        if (FD_ISSET(rt.ifaces[i].fd, &rfds)) {
            ssize_t n;
            while ((n = netio_recv(&rt.ifaces[i], frame, sizeof frame)) > 0)
                handle_frame(&rt, i, frame, (size_t)n);
        }

arp_tick(&rt, mono_now());
ripd_tick(&rt);
```

Il segnale `SIGUSR1` fa stampare la tabella di routing (`kill -USR1 <pid>`). Il gestore si limita a impostare un flag che l'event loop controlla a ogni giro.

---

### **3. Walkthrough: la dimostrazione principale**

La dimostrazione principale mostra due cose: **una rotta appresa via RIPv2** e **un pacchetto inoltrato da `crouter`**, con le osservazioni che provano che l'inoltro è opera del programma. Tutti gli output di questa sezione sono **autentici**, prodotti da `test/demo.sh` il 7 dicembre 2026 su WSL2 (Ubuntu 22.04, kernel 6.6.87.2, gcc 11.4.0, FRR 8.1) e salvati in `relazione/cattura/run1/`. Una seconda esecuzione completa da zero (`cattura/run2/`) ha dato lo stesso percorso e la stessa tabella.

> 📌 Le figure di questa sezione sono gli stessi file di testo catturati, impaginati come una finestra di terminale da `relazione/render_img.sh`: il contenuto non è modificato. Il titolo di ogni figura indica il file di origine.

#### **3.1. Ambiente e topologia**

La demo gira su **network namespace Linux** in WSL2: ogni nodo è uno stack di rete isolato, i collegamenti sono coppie `veth`. Lo script `test/topo.sh` crea la topologia, assegna MAC fissi (schema `02:00:00:<nodo>:00:<interfaccia>`) e avvia FRR su R2, R3 e R4. Agli host e ai router FRR assegna gli indirizzi; a R1 **no**.

```
 pc1 ──(10.0.1.0/24)── R1[crouter] ══(10.0.12.0/30)══ R2[FRR] ══(10.0.23.0/30)══ R3[FRR] ──(10.0.4.0/24)── pc2
                            ║                                                      ║
                            ╚═════════(10.0.14.0/30)══ R4[FRR] ══(10.0.34.0/30)════╝
                                              (percorso di riserva)
```

R4 è configurato come **percorso di riserva**. In `conf/frr/r4/ripd.conf` la direttiva `offset-list ALL out 1` aggiunge 1 alla metrica di tutto ciò che R4 annuncia: la LAN di pc2 costa 3 via R2 e 4 via R4. Senza questa direttiva i due percorsi avrebbero lo stesso costo e la scelta dipenderebbe da quale annuncio arriva per primo. In prove precedenti questo rendeva la demo non ripetibile: lo stesso comando passava a volte da R2 e a volte da R4.

![**Figura 1** — Topologia della demo: percorso principale R1–R2–R3 e percorso di riserva R1–R4–R3.](img/00_topologia.png)

> 💡 **Checksum offload.** Sui `veth` il kernel può lasciare il checksum TCP/UDP «da completare» a un hardware che in emulazione non esiste. Un router che inoltra i byte così come sono li consegnerebbe incompleti, e l'host finale li scarterebbe. `topo.sh` disattiva l'offload con `ethtool -K … tx off`. È un dettaglio dell'emulazione, non del router.

#### **3.2. Come riprodurla**

In WSL, come root, dalla cartella del progetto:

```sh
make                                                       # compila build/crouter
bash test/topo.sh up                                       # topologia + FRR su R2/R3/R4
ip netns exec r1 ./build/crouter -c conf/r1.conf -v        # crouter (terminale dedicato)
kill -USR1 $(pgrep -x crouter)                             # stampa la RIB
ip netns exec pc1 ping -c 4 10.0.4.100
ip netns exec pc1 traceroute -n 10.0.4.100
bash test/topo.sh vtysh r2 "show ip rip"                   # la tabella di FRR su R2
bash test/topo.sh down                                     # smonta tutto
```

Per eseguire tutto in automatico e salvare gli output: `bash test/demo.sh` (circa 3 minuti). Lo script compila, ricrea la topologia da zero, **attende esplicitamente** che `crouter` abbia la rotta via R2 e che R3 abbia la rotta di ritorno via R2, esegue i passi della demo e gli approfondimenti, scrive i file in `relazione/cattura/ultima/` e alla fine smonta il laboratorio.

#### **3.3. Passo 1 — Stato iniziale: il kernel di R1 non ha indirizzi**

Prima di avviare `crouter` (file `cattura/run1/00_stato_iniziale.txt`):

```
$ ip netns exec r1 ip -br addr        # il kernel di R1 NON ha indirizzi IPv4
lo               UNKNOWN        127.0.0.1/8
eth1@if40        UP
eth2@if41        UP
eth3@if43        UP

$ ip netns exec r2 ip route           # R2 non conosce ancora la LAN di pc1
10.0.4.0/24 nhid 6 via 10.0.23.2 dev eth1 proto rip metric 20
10.0.12.0/30 dev eth0 proto kernel scope link src 10.0.12.2
10.0.14.0/30 nhid 6 via 10.0.23.2 dev eth1 proto rip metric 20
10.0.23.0/30 dev eth1 proto kernel scope link src 10.0.23.1
10.0.34.0/30 nhid 6 via 10.0.23.2 dev eth1 proto rip metric 20
```

Le interfacce di R1 sono accese ma senza indirizzi. Inoltre R2 non ha alcuna rotta verso `10.0.1.0/24`: nessuno l'ha ancora annunciata.

#### **3.4. Passo 2 — Una rotta appresa via RIPv2**

`crouter` si avvia, apre le tre interfacce, installa le rotte connesse e invia una Request RIP su ciascuna. Le risposte dei vicini arrivano entro pochi millisecondi (`cattura/run1/01_convergenza.txt`):

```
17:17:20.928 [INFO] RIB: + 10.0.1.0/24 via - dev eth1 metrica 1 [C]
17:17:20.928 [INFO] RIB: + 10.0.12.0/30 via - dev eth2 metrica 1 [C]
17:17:20.928 [INFO] RIB: + 10.0.14.0/30 via - dev eth3 metrica 1 [C]
17:17:20.928 [INFO] RIP: request iniziale su eth1
17:17:20.928 [INFO] RIP: request iniziale su eth2
17:17:20.928 [INFO] RIP: request iniziale su eth3
17:17:20.928 [INFO] RIB: + 10.0.4.0/24 via 10.0.12.2 dev eth2 metrica 3 [R]
17:17:20.928 [INFO] RIB: + 10.0.23.0/30 via 10.0.12.2 dev eth2 metrica 2 [R]
17:17:20.928 [INFO] RIB: + 10.0.34.0/30 via 10.0.12.2 dev eth2 metrica 3 [R]
17:17:21.930 [INFO] RIP: triggered update inviato
```

R2 annuncia la LAN di pc2 (`10.0.4.0/24`) a metrica 2. `process_entry()` somma 1, prende R2 (`10.0.12.2`) come next hop e installa la rotta con origine `R`. La tabella completa, chiesta con `SIGUSR1`:

```
================== RIB (tabella di routing) ==================
destinazione         next-hop        dev    met  org  eta'
10.0.1.0/24          -               eth1   1    C    -
10.0.12.0/30         -               eth2   1    C    -
10.0.14.0/30         -               eth3   1    C    -
10.0.4.0/24          10.0.12.2       eth2   3    R    1s
10.0.23.0/30         10.0.12.2       eth2   2    R    1s
10.0.34.0/30         10.0.12.2       eth2   3    R    1s
===============================================================
```

Un secondo dopo `crouter` invia il proprio triggered update, e R2 impara la LAN di pc1 **da `crouter`**:

```
$ ip netns exec r2 ip route           # ora R2 conosce la LAN di pc1 grazie a crouter
10.0.1.0/24 nhid 9 via 10.0.12.1 dev eth0 proto rip metric 20
...
```

Nelle due esecuzioni la rotta verso `10.0.4.0/24` via R2 era presente 0,2 s dopo l'avvio. La rotta di ritorno via R2 su R3 è comparsa dopo 1,2 s (run1) e 3,1 s (run2).

> 📌 `10.0.34.0/30` (il collegamento R4–R3) costa 3 sia via R2 sia via R4, anche con l'`offset-list`. Per quella rete la scelta dipende ancora dall'ordine degli annunci, ma la rete non è coinvolta nella demo.

![**Figura 2** — Avvio di crouter e convergenza RIPv2: rotte connesse (C), rotte apprese da R2 (R) e la rotta verso la LAN di pc1 installata su R2 da FRR.](img/demo_01_convergenza.png)

#### **3.5. Passo 3 — Un pacchetto da pc1 a pc2 attraverso crouter**

Il ping da pc1 a pc2 riesce e arriva con **TTL 61**: pc2 risponde con TTL 64 e i tre router (R3, R2, `crouter`) lo decrementano di uno ciascuno. Il traceroute mostra `crouter` come primo hop grazie al Time Exceeded che genera quando riceve i probe con TTL 1 (`cattura/run1/02_dataplane.txt`):

```
$ ip netns exec pc1 ping -c 4 10.0.4.100
64 bytes from 10.0.4.100: icmp_seq=1 ttl=61 time=0.185 ms
...
4 packets transmitted, 4 received, 0% packet loss, time 3049ms

$ ip netns exec pc1 traceroute -n 10.0.4.100
 1  10.0.1.1  0.138 ms
 2  10.0.12.2  0.210 ms
 3  10.0.23.2  0.200 ms
 4  10.0.4.100  0.198 ms
```

Per vedere che cosa fa `crouter` al pacchetto, `demo.sh` cattura **lo stesso Echo Request** sulle due interfacce di R1: in ingresso su `eth1` e in uscita su `eth2` (`cattura/run1/02_pacchetto.txt`):

```
--- in ingresso su eth1 (da pc1) ---
02:00:00:0a:00:01 > 02:00:00:01:00:01, ethertype IPv4 (0x0800), length 98:
  (tos 0x0, ttl 64, id 63646, offset 0, flags [DF], proto ICMP (1), length 84)
    10.0.1.100 > 10.0.4.100: ICMP echo request, id 24607, seq 1, length 64
	0x0000:  4500 0054 f89e 4000 4001 2843 0a00 0164
--- in uscita su eth2 (verso R2) ---
02:00:00:01:00:02 > 02:00:00:02:00:00, ethertype IPv4 (0x0800), length 98:
  (tos 0x0, ttl 63, id 63646, offset 0, flags [DF], proto ICMP (1), length 84)
    10.0.1.100 > 10.0.4.100: ICMP echo request, id 24607, seq 1, length 64
	0x0000:  4500 0054 f89e 4000 3f01 2943 0a00 0164

17:17:26.699 [DBG ] inoltro 10.0.1.100 -> 10.0.4.100 via 10.0.12.2 dev eth2 ttl=63
```

| Campo | Ingresso (`eth1`) | Uscita (`eth2`) | Dove nel codice |
|---|---|---|---|
| MAC sorgente | `02:00:00:0a:00:01` (pc1) | `02:00:00:01:00:02` (R1 `eth2`) | `forward_ip`: `memcpy(eh->src, out->mac, 6)` |
| MAC destinazione | `02:00:00:01:00:01` (R1 `eth1`) | `02:00:00:02:00:00` (R2, next hop) | `arp_output`: MAC del next hop dalla cache |
| TTL | 64 (`40`) | 63 (`3f`) | `ipv4_ttl_dec` |
| Checksum IP | `2843` | `2943` | `ipv4_ttl_dec` (RFC 1624, §2.3) |
| IP sorgente / destinazione, id, DF, contenuto ICMP | invariati | invariati | non toccati |

Il frame esce dall'interfaccia scelta dal longest prefix match (`eth2`). Cambiano la «busta» di livello 2 (entrambi i MAC) e i due soli campi dell'header IP che un router deve modificare. Il MAC di R2 era già in cache perché `crouter` l'aveva imparato dal suo annuncio RIP.

![**Figura 3** — Ping e traceroute da pc1: TTL 61 e crouter (10.0.1.1) come primo hop.](img/demo_02_dataplane.png)

![**Figura 4** — Lo stesso Echo Request catturato in ingresso e in uscita da R1: MAC riscritti, TTL 40→3f, checksum 2843→2943; sotto, la riga di log di crouter per quel pacchetto.](img/demo_03_pacchetto.png)

#### **3.6. Passo 4 — Interoperabilità RIPv2 con FRR**

Il tcpdump eseguito su R2 decodifica un annuncio periodico di `crouter`. È il decoder di `tcpdump`, non il nostro codice, a riconoscere un `RIPv2, Response` ben formato con checksum UDP corretto (`cattura/run1/03_rip_interop.txt`):

```
10.0.12.1.520 > 224.0.0.9.520: [udp sum ok]
	RIPv2, Response, length: 124, routes: 6 or less
	  AFI IPv4,        10.0.1.0/24, tag 0x0000, metric: 1, next-hop: self
	  AFI IPv4,       10.0.12.0/30, tag 0x0000, metric: 16, next-hop: self
	  AFI IPv4,       10.0.14.0/30, tag 0x0000, metric: 1, next-hop: self
	  AFI IPv4,        10.0.4.0/24, tag 0x0000, metric: 16, next-hop: self
	  AFI IPv4,       10.0.23.0/30, tag 0x0000, metric: 16, next-hop: self
	  AFI IPv4,       10.0.34.0/30, tag 0x0000, metric: 16, next-hop: self
```

Le quattro voci a metrica 16 sono il poisoned reverse descritto nel §2.4: sono **tutte le rotte che escono da `eth2`**, cioè le tre apprese via R2 e la rete connessa `10.0.12.0/30`. FRR accetta gli annunci: nella sua tabella la LAN di pc1 risulta appresa **da `10.0.12.1`**, cioè da `crouter`, a metrica 2:

```
$ vtysh -N r2 -c 'show ip rip'
     Network            Next Hop         Metric From            Tag Time
R(n) 10.0.1.0/24        10.0.12.1             2 10.0.12.1         0 02:45
R(n) 10.0.4.0/24        10.0.23.2             2 10.0.23.2         0 02:33
C(i) 10.0.12.0/30       0.0.0.0               1 self              0
R(n) 10.0.14.0/30       10.0.12.1             2 10.0.12.1         0 02:45
C(i) 10.0.23.0/30       0.0.0.0               1 self              0
R(n) 10.0.34.0/30       10.0.23.2             2 10.0.23.2         0 02:33
```

![**Figura 5** — Annuncio RIPv2 di crouter decodificato da tcpdump su R2 (le metriche 16 sono il poisoned reverse) e tabella RIP di FRR, che ha appreso 10.0.1.0/24 e 10.0.14.0/30 da crouter.](img/demo_04_interop.png)

> ✅ In sintesi: la rotta verso pc2 nasce da un annuncio RIP di FRR elaborato da `process_entry()`; il pacchetto di pc1 viene inoltrato dal codice di `forward_ip()` e `arp_output()`, con le modifiche visibili nella cattura; FRR a sua volta impara la LAN di pc1 dagli annunci costruiti da `send_update()`.

---

### **4. Approfondimenti**

#### **4.1. Guasto del link R2–R3 e passaggio al percorso di riserva**

`test/scenari/guasto_link.sh` lancia un ping continuo da pc1 a pc2 (uno ogni 0,2 s), poi spegne l'interfaccia di R2 verso R3. Aspetta quindi che `crouter` installi la rotta via R4, misura i tempi, ripristina il link e aspetta che la rotta torni via R2. Estratto di `cattura/run1/04_guasto.txt`:

```
[1] RIB prima del guasto:
...
    -> 10.0.4.0/24 via 10.0.12.2 3   (next-hop, metrica)
[3] 17:18:09.912 - GIU' il link R2<->R3 (ip link set eth1 down su R2)
[4] attendo che crouter passi al percorso di riserva via R4 (max 60 s)...
    17:18:27.918 - nuova rotta installata dopo 18.0 s dal guasto
[5] traffico durante il guasto:
    118 packets transmitted, 30 received, +88 errors, 74.5763% packet loss, time 23918ms
    risposte 'Destination Net Unreachable' ricevute da crouter: 88
    interruzione del traffico (massimo intervallo fra due risposte): 18.2 s

    eventi RIP registrati da crouter dopo il guasto:
    17:18:09.914 [INFO] RIP: 10.0.4.0/24 irraggiungibile (annuncio di 10.0.12.2)
    17:18:10.984 [INFO] RIP: triggered update inviato
    17:18:27.861 [INFO] RIP: percorso migliore per 10.0.4.0/24 via 10.0.14.2 metrica 4 (era 16 via 10.0.12.2)
...
[6] 17:18:30.946 - ripristino del link R2<->R3 (ip link set eth1 up su R2)
    rotta di nuovo via R2 dopo 16.9 s
```

**RIB prima e dopo** (estratto):

```
prima:
10.0.4.0/24          10.0.12.2       eth2   3    R    27s
dopo:
10.0.4.0/24          10.0.14.2       eth3   4    R    3s
10.0.23.0/30         10.0.12.2       eth2   16   R    24s (gc)
```

Che cosa succede, passo per passo:

1. R2 (FRR) si accorge subito del link spento e invia un aggiornamento con metrica 16.
2. `crouter` riceve metrica 16 dallo **stesso** gateway, quindi avvia la cancellazione della rotta: metrica 16, garbage collection e triggered update.
3. Finché la rotta è a 16, `rib_lookup()` la ignora e `crouter` risponde ai ping di pc1 con **Destination Net Unreachable** (88 risposte in questa prova).
4. La rotta di riserva arriva con il successivo annuncio **periodico** di R4 (metrica 3 + 1 = 4 < 16). Per R4 la rete `10.0.4.0/24` non è cambiata, quindi non c'è un suo triggered update da sfruttare.

**Tempi misurati.** La durata dipende da quanto manca al prossimo annuncio periodico di R4, che arriva ogni 30 s circa. Metodo di misura:

- **cambio rotta**: tempo fra `ip link set eth1 down` e la comparsa nel log di `crouter` della rotta via R4, controllata ogni 0,2 s;
- **interruzione**: massimo intervallo fra due risposte consecutive del ping continuo, con gli orari presi da `ping -D`;
- **ritorno a R2**: tempo fra il ripristino del link e la rotta di nuovo via R2.

| Prova | Cambio rotta | Interruzione del traffico | Ritorno a R2 |
|---|---|---|---|
| `demo.sh` run1 | 18,0 s | 18,2 s | 16,9 s |
| `demo.sh` run2 | 1,3 s | 1,2 s | 1,8 s |
| serie `misura_guasto.sh 8` (stessa topologia, 8 ripetizioni) | 11,6 – 20,2 s | 11,8 – 20,3 s | 2,3 – 29,4 s |

Nelle dieci misure l'interruzione è variata fra **1,2 e 20,3 s**. Il limite superiore atteso è dell'ordine di un periodo RIP, circa 30 s: in una prova esplorativa precedente sono stati osservati circa 28 s. Il risultato non è quindi un numero fisso, ma un intervallo che dipende dalla fase del timer periodico del vicino. I file completi sono `cattura/run1/04_guasto.txt`, `cattura/run2/04_guasto.txt` e `cattura/misure_guasto.txt`.

> ⚠️ Lo scenario abbatte il link **R2–R3** e non R1–R2 perché `crouter` non controlla lo stato dei propri collegamenti. Se cadesse un link di R1, `crouter` se ne accorgerebbe solo allo scadere del timeout di 180 s della rotta.

![**Figura 6** — Guasto del link R2–R3: rotta prima (via R2, metrica 3), eventi RIP, rotta dopo (via R4, metrica 4), misure e ripristino.](img/demo_05_guasto.png)

#### **4.2. La coda ARP**

Nella demo principale `crouter` conosce già i MAC dei vicini quando deve inoltrare: li impara dagli annunci RIP e dalla richiesta ARP di pc1. Per vedere la coda dei pacchetti in attesa, `demo.sh` riavvia `crouter` (cache vuota) e fa partire un ping **da pc2 verso pc1** (`cattura/run1/06_coda_arp.txt`):

```
02:00:00:01:00:01 > ff:ff:ff:ff:ff:ff, ethertype ARP (0x0806), length 42: Request who-has 10.0.1.100 tell 10.0.1.1
02:00:00:0a:00:01 > 02:00:00:01:00:01, ethertype ARP (0x0806), length 42: Reply 10.0.1.100 is-at 02:00:00:0a:00:01
02:00:00:01:00:01 > 02:00:00:0a:00:01, ethertype IPv4 (0x0800), length 98: 10.0.4.100 > 10.0.1.100: ICMP echo request
[DBG ] inoltro 10.0.4.100 -> 10.0.1.100 via diretto dev eth1 ttl=61
[DBG ] ARP: who-has 10.0.1.100 su eth1
[DBG ] ARP: appresa associazione 10.0.1.100 -> 02:00:00:0a:00:01
[DBG ] ARP: inoltrato pacchetto in coda verso 10.0.1.100
```

Le operazioni avvengono in quest'ordine:

1. La rotta verso pc1 è connessa, quindi il next hop è la destinazione stessa.
2. `arp_output()` non trova il MAC, conserva il frame e invia il _who-has_.
3. La risposta di pc1 sblocca `flush_pending()`, che completa e trasmette il pacchetto.

Il ping non perde alcun pacchetto.

![**Figura 7** — Coda ARP: richiesta, risposta e invio del pacchetto accodato, visti con tcpdump su R1 e nel log di crouter.](img/demo_06_coda_arp.png)

#### **4.3. Errori ICMP e traffico applicativo**

Da `cattura/run1/05_icmp_http.txt`:

```
$ ip netns exec pc1 ping -c 1 -t 1 10.0.4.100     # TTL che scade su crouter
From 10.0.1.1 icmp_seq=1 Time to live exceeded

$ ip netns exec pc1 ping -c 1 10.9.9.9            # rete senza rotta
From 10.0.1.1 icmp_seq=1 Destination Net Unreachable

$ ip netns exec pc1 curl -s -D - -o /dev/null http://10.0.4.100:8080/
HTTP/1.0 200 OK
Server: SimpleHTTP/0.6 Python/3.10.12
```

I primi due messaggi sono generati da `icmp_send_error()`. La sessione HTTP mostra che anche una connessione TCP (handshake, richiesta e risposta) attraversa correttamente `crouter` in entrambe le direzioni.

#### **4.4. Modalità a rotte statiche**

`conf/r1_static.conf` configura `crouter` senza RIP, con tre rotte statiche. In questa modalità i router FRR non imparano la LAN di pc1: `test/run_static.sh` aggiunge quindi a mano le rotte di ritorno nel kernel di R2, R3 e R4, e solo in questa modalità. `test/run_rip.sh` le rimuove e riavvia `crouter` con RIP. Verifica del 7/12/2026 (`cattura/statico.txt`):

- in modalità statica la RIB contiene le rotte `[S]`, il log riporta `RIP disabilitato`, il ping riesce e il traceroute passa da `10.0.1.1`, `10.0.12.2` e `10.0.23.2`;
- dopo `run_rip.sh` su R2 la rotta `10.0.1.0/24` torna `proto rip`, cioè di nuovo appresa da `crouter`.

Nella demo principale nessuna rotta di ritorno è configurata a mano: come mostrato nel §3.3, prima dell'avvio di `crouter` R2 non conosce `10.0.1.0/24`.

---

### **5. Robustezza: che cosa è stato verificato**

**Fuzzing** (`test/scenari/fuzz.py`, `cattura/robustezza.txt`). Lo script invia da pc1 2.200 frame malformati verso R1:

| Frame | Quantità |
|---|---|
| byte casuali con EtherType IPv4 | 500 |
| header IPv4 con un campo corrotto (versione/IHL, lunghezza, TTL 0, checksum, protocollo) | 500 |
| ARP troncati | 500 |
| UDP verso la porta 520 con lunghezze incoerenti | 500 |
| EtherType arbitrari | 200 |

Con `crouter` eseguito nativamente e il log `-v` attivo, tutti i 1.500 frame IPv4/UDP sono stati scartati da `ipv4_valid()` (`IPv4 non valido … scarto silenzioso`). Gli ARP troncati sono stati respinti dal controllo di lunghezza di `arp_input()`, e gli EtherType sconosciuti dal demultiplexing. `crouter` è rimasto in esecuzione e ha continuato a inoltrare (ping successivo senza perdite).

> ⚠️ **Limite della prova.** Il fuzzer non raggiunge il parser RIP. I pacchetti UDP/520 hanno il checksum IP a zero e sono indirizzati a pc2, quindi si fermano tutti alla validazione IPv4: nessuna riga di log RIP è stata generata da pacchetti del fuzzer. Per lo stesso motivo nessun pacchetto IP corrotto arriva a `forward_ip()`. La prova verifica quindi la validazione IPv4, l'ARP e il demultiplexing, non `ripd_input()` né `process_entry()`.

**Valgrind** (`cattura/robustezza.txt`). Prova eseguita il 7/12/2026 sulla build finale:

1. avvio di `crouter` sotto `valgrind --leak-check=full`;
2. convergenza RIP, ping e traceroute da pc1 a pc2, esecuzione del fuzzer, nuovo ping;
3. arresto con `SIGTERM`.

Risultato: `ERROR SUMMARY: 0 errors from 0 contexts` e `All heap blocks were freed -- no leaks are possible`. Le 11 allocazioni registrate sono interne alla libreria C (I/O su file e console) e sono tutte liberate. Il perimetro è quello di questa esecuzione: sotto Valgrind `crouter` è molto più lento e solo 376 dei frame del fuzzer sono arrivati al programma, mentre gli altri sono andati persi nel buffer del socket. La prova non copre lo scenario di guasto né la modalità statica.

---

### **6. Limiti e scelte consapevoli**

- **Stato dei link**: `crouter` non rileva la caduta dei propri collegamenti; una rotta dipendente da un link caduto scade dopo 180 s.
- **ARP**: impara da ogni pacchetto ARP visto. Se la risoluzione fallisce dopo tre tentativi, scarta il pacchetto senza generare ICMP Host Unreachable.
- **Errori ICMP**: tornano al MAC del nodo precedente sull'interfaccia d'ingresso, senza consultare la tabella. È una semplificazione corretta nella topologia della demo.
- **RIP**:
  - nessuna autenticazione;
  - il checksum UDP non è verificato in ingresso;
  - ogni host di una LAN con RIP abilitato potrebbe annunciare rotte;
  - si risponde solo alle Request «tutta la tabella»;
  - tutte le rotte della tabella, connesse e statiche comprese, vengono annunciate.
- **IPv4**: nessuna frammentazione e nessuna gestione dell'MTU (tutti i link hanno MTU 1500); i frammenti non iniziali diretti al router vengono ignorati.
- **LPM**: scansione lineare, adeguata alle dimensioni della demo.

---

### **7. Conclusioni ed estensioni**

`crouter` mostra, in circa 2.300 righe di C senza dipendenze esterne, l'intero percorso di un pacchetto in un router IPv4: dalla ricezione del frame grezzo alla scelta della rotta e del next hop, fino alla ritrasmissione con TTL, checksum e MAC aggiornati. Le rotte vengono apprese con un'implementazione di RIPv2 che interopera con FRR. La demo è ripetibile da zero con un comando e tutte le evidenze sono conservate in `relazione/cattura/`.

Le estensioni naturali, escluse per contenere il perimetro, sono:

- l'autenticazione RIPv2;
- la rilevazione dello stato dei link;
- l'ICMP Host Unreachable quando ARP fallisce;
- un fuzzer che costruisca pacchetti IP validi verso la porta 520 per stressare il parser RIP;
- un trie per l'LPM.

---

### **Appendice A — Porting su IMUNES**

La stessa topologia è stata portata su **IMUNES**, l'emulatore grafico usato nei progetti di _design_ del corso (`imunes/topo.imn`, `imunes/deploy_crouter.sh`, `imunes/README.md`). I nodi sono container Docker collegati da Open vSwitch; R2, R3 e R4 sono nodi _router_ con FRR; R1 è un nodo su cui si copia ed esegue `crouter`, con le interfacce senza IP a livello kernel.

Le figure A.1–A.3 sono screenshot dell'esecuzione di **luglio 2026**, nella VM VirtualBox del laboratorio. Il **7 dicembre 2026** la topologia è stata **ricollaudata** nella stessa VM (Ubuntu 26.04, IMUNES git `1617d93`, FRR 10.5.2), usando `imunes/topo.imn` del progetto, identico a quello di luglio, e lo script di deploy aggiornato. Le evidenze sono in `relazione/cattura/imunes/`. Estratto di `evidenze_imunes_e2e.txt`:

```
$ bash imunes/deploy_crouter.sh
R4: offset-list ALL out 1 attiva (percorso di riserva)
17:21:06.027 [INFO] RIB: + 10.0.4.0/24 via 10.0.12.2 dev eth1 metrica 3 [R]
 1  10.0.1.1  0.465 ms
 2  10.0.12.2  1.239 ms
 3  10.0.23.2  1.308 ms
 4  10.0.4.100  1.280 ms
crouter: rotta via R4 dopo 27,4 s | R3: ritorno via R4 dopo 27,4 s | prima risposta di pc2: 27,4 s
interruzione del traffico (massimo intervallo fra due risposte): 27,0 s
crouter: rotta di nuovo via R2
```

Il comportamento di `crouter` è lo stesso della demo WSL: rotta via R2, inoltro con TTL 61, `crouter` primo hop, passaggio a R4 durante il guasto e ritorno a R2. Il collaudo ha messo in luce due differenze dell'emulatore.

1. **La preferenza di percorso non si può scrivere nel file `.imn`.** IMUNES genera da sé la configurazione RIP dei router FRR (`network 0.0.0.0/0` più `redistribute`) e ignora le altre righe del blocco `router rip`: una copia di `topo.imn` con `offset-list` nel nodo R4 non ha prodotto alcuna `offset-list` in FRR. La preferenza viene quindi applicata a runtime da `imunes/deploy_crouter.sh`, con `vtysh` nel container di R4.
2. **Spegnere un solo capo di un collegamento non avvisa l'altro capo**, perché i nodi sono collegati tramite Open vSwitch. Spegnendo solo `eth1` di R2, `crouter` è passato a R4 dopo 3,5 s, ma R3 ha mantenuto la vecchia rotta di ritorno fino al timeout RIP e il traffico è ripreso dopo **180,6 s**. Spegnendo entrambi i capi, come se il cavo fosse tagliato, `crouter` e R3 cambiano strada allo stesso annuncio periodico di R4: traffico ripreso dopo 11,0 s e 27,0 s in due prove.

I nodi IMUNES sono container Debian 13 con glibc 2.41: per questo lo script copia un `crouter` compilato staticamente. La demo di riferimento per la discussione resta quella su WSL descritta nel §3.

![**Figura A.1** — La topologia in IMUNES (luglio 2026): R1 (crouter) e i router FRR R2/R3/R4.](img/imunes_1_topologia.png)

![**Figura A.2** — crouter in esecuzione nel nodo R1 di IMUNES (luglio 2026): convergenza RIP con le rotte apprese (righe [R]).](img/imunes_2_crouter.png)

![**Figura A.3** — Da pc1 in IMUNES (luglio 2026): ping verso pc2 e traceroute con crouter come primo hop.](img/imunes_3_ping.png)
