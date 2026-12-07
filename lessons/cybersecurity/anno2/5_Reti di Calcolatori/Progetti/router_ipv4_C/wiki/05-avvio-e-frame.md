# Capitolo 05 — Dalla configurazione al frame in ingresso

[← Indice](README.md) · Prerequisiti: [capitolo 00](00-fondamenti-reti.md), [capitolo 02](02-c-per-reti.md) · Tempo: ~90 min

Seguiamo crouter dal momento in cui premi Invio fino al momento in cui un frame appena arrivato viene smistato. Alla fine dovresti saper rispondere a tre domande: **chi chiama chi**, **quale stato tiene in memoria il programma** e **come si riconosce ogni passo nel log**.

---

## Il comando di avvio

Nella demo, dentro WSL come root e nella cartella del progetto:

```sh
ip netns exec r1 ./build/crouter -c conf/r1.conf -v
```

- `ip netns exec r1` esegue il programma **dentro** il namespace `r1`, quindi crouter vede solo le interfacce di R1 (`eth1`, `eth2`, `eth3`) — [capitolo 04](04-laboratorio.md#Network%20namespace%20e%20veth);
- `-c conf/r1.conf` indica il file di configurazione (obbligatorio);
- `-v` attiva i messaggi di livello DEBUG (facoltativo, ma utilissimo per studiare).

Le prime righe di log reali (7/12/2026):

```
13:08:23.741 [INFO] crouter in avvio: 3 interfacce, 0 rotte statiche (pid 4476)
13:08:23.754 [INFO] interfaccia eth1: ifindex=51 mac=02:00:00:01:00:01 ip=10.0.1.1/24 [rip]
13:08:23.766 [INFO] interfaccia eth2: ifindex=54 mac=02:00:00:01:00:02 ip=10.0.12.1/30 [rip]
13:08:23.786 [INFO] interfaccia eth3: ifindex=56 mac=02:00:00:01:00:03 ip=10.0.14.1/30 [rip]
13:08:23.786 [INFO] RIB: + 10.0.1.0/24 via - dev eth1 metrica 1 [C]
13:08:23.786 [INFO] RIB: + 10.0.12.0/30 via - dev eth2 metrica 1 [C]
13:08:23.786 [INFO] RIB: + 10.0.14.0/30 via - dev eth3 metrica 1 [C]
13:08:23.786 [INFO] RIP: request iniziale su eth1
13:08:23.786 [INFO] RIP: request iniziale su eth2
13:08:23.786 [INFO] RIP: request iniziale su eth3
```

Ogni riga corrisponde a un passo di `main()`. Li vediamo uno per uno.

---

## La mappa delle chiamate all'avvio

```
main()                                   src/main.c
 ├─ parsing di argv (-c, -v)             → log_set_level()          src/log.c
 ├─ srand(time ^ pid)                    seme per il jitter di RIP
 ├─ config_load()                        src/config.c  → riempie rt.ifaces[] e st[]
 ├─ per ogni interfaccia: netio_open()   src/netio.c   → socket, ifindex, MAC, bind, promiscua
 ├─ rib_init(), arp_init()               azzera le tabelle
 ├─ rib_set(..., ORIG_CONNECTED)         una rotta connessa per interfaccia
 ├─ rib_set(..., ORIG_STATIC)            eventuali rotte statiche
 ├─ ripd_init()                          src/ripd.c    → Request iniziali, timer periodico
 ├─ rib_dump()                           stampa la tabella iniziale
 ├─ signal(SIGINT/SIGTERM/SIGUSR1)
 └─ while (!g_stop) { select … handle_frame … arp_tick … ripd_tick … }
```

---

## Il file di configurazione

[`conf/r1.conf`](../conf/r1.conf):

```
# interface <nome> <ip>/<prefisso> [rip]
interface eth1 10.0.1.1/24 rip
interface eth2 10.0.12.1/30 rip
interface eth3 10.0.14.1/30 rip
```

Il formato è inventato per il progetto ed è volutamente semplice: una direttiva per riga, `#` per i commenti. Esistono due direttive:

- `interface <nome> <ip>/<prefisso> [rip]`: «gestisci questa interfaccia, con questo IP; se c'è `rip`, parla RIP lì»;
- `static <rete>/<prefisso> via <gateway>`: una rotta statica (usata in [`conf/r1_static.conf`](../conf/r1_static.conf)).

> **Concetto chiave.** Questi IP **non** sono assegnati al kernel di R1. Esistono solo nella memoria di crouter. Per questo è crouter a dover rispondere ad ARP e ping per `10.0.1.1`: se non lo facesse, nessuno lo farebbe.

### config_load()

Firma ([`config.c`](../src/config.c#L43)):

```c
int config_load(const char *path, struct router *rt,
                struct static_route *statics, int *n_statics);
```

- **Riceve**: il percorso del file; un puntatore alla struttura del router da riempire; un array di rotte statiche e un puntatore al loro contatore.
- **Modifica**: `rt->ifaces[]` e `rt->n_ifaces`, `statics[]` e `*n_statics`.
- **Restituisce**: `0` se va tutto bene, `-1` in caso di errore.
- **Cosa può andare storto**: file assente (`impossibile aprire la configurazione …`), una riga non valida (`conf/r1.conf:3: direttiva non valida`), più di `MAX_IFACES` (8) interfacce o più di `MAX_STATIC` (32) rotte, nessuna interfaccia. In tutti questi casi `main()` termina con codice 1.

Il ciclo legge una riga alla volta con `fgets`, taglia il commento al primo `#` e spezza la riga in parole con `strtok`:

```c
char *tok = strtok(line, " \t\r\n");
if (!tok)               /* riga vuota o solo commento: salta          */
    continue;

if (strcmp(tok, "interface") == 0) {
    char *name = strtok(NULL, " \t\r\n");
    char *cidr = strtok(NULL, " \t\r\n");
    char *opt  = strtok(NULL, " \t\r\n");
    ...
    if (parse_cidr(cidr, &ifc->ip, &ifc->prefix_len) < 0)
        goto err;
    ifc->mask = prefix_to_mask(ifc->prefix_len);
    ifc->rip  = opt && strcmp(opt, "rip") == 0;
    ifc->fd   = -1;
    rt->n_ifaces++;
}
```

`parse_cidr` ([`config.c`](../src/config.c#L20)) trasforma `"10.0.1.1/24"` in due valori: l'indirizzo in *network byte order* (tramite `inet_pton`, [capitolo 02](02-c-per-reti.md#htons,%20ntohs,%20htonl,%20ntohl)) e la lunghezza `24`. `prefix_to_mask(24)` ([`common.h`](../src/common.h#L146)) produce la maschera `255.255.255.0`.

Un dettaglio da saper spiegare: il `\r` fra i separatori. Se il file viene salvato su Windows, ogni riga finisce con `\r\n`; includere `\r` fra i separatori evita che `"rip\r"` non venga riconosciuto come `"rip"`.

L'unico `goto` del progetto è qui: tutte le condizioni d'errore saltano a un'unica etichetta `err:` che stampa il numero di riga, chiude il file e ritorna `-1`. È l'uso «pulito» del `goto` in C, cioè una sola uscita d'errore.

### Lo stato che ne risulta

Dopo `config_load`, la variabile `rt` (una `struct router`, [`common.h`](../src/common.h)) contiene:

| `ifaces[i]` | `name` | `ip` | `prefix_len` | `mask` | `rip` | `fd` |
|---|---|---|---|---|---|---|
| 0 | `eth1` | 10.0.1.1 | 24 | 255.255.255.0 | true | -1 |
| 1 | `eth2` | 10.0.12.1 | 30 | 255.255.255.252 | true | -1 |
| 2 | `eth3` | 10.0.14.1 | 30 | 255.255.255.252 | true | -1 |

Attenzione a due numerazioni diverse:

- l'**indice interno** `ifidx` (0, 1, 2) è la posizione nell'array, e tutto il codice di crouter usa questo;
- il **`sys_ifindex`** (51, 54, 56 nel log) è il numero che il kernel assegna all'interfaccia e serve solo per legare il socket.

`rt` è dichiarata `static` dentro `main()`: vive per tutto il programma e sta nel segmento dati, non nello stack.

---

## netio_open — apertura di un'interfaccia

Per ogni interfaccia, `main()` chiama `netio_open(&rt.ifaces[i])` ([`netio.c`](../src/netio.c#L16)). La funzione fa cinque cose, ognuna con una chiamata di sistema spiegata nella [capitolo 02](02-c-per-reti.md#Socket%20AF_PACKET%20e%20SOCK_RAW):

1. **Crea il socket**: `socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL))`. Ottiene un canale che consegna frame Ethernet completi, di qualunque EtherType.
2. **Chiede al kernel l'indice dell'interfaccia** (`ioctl(fd, SIOCGIFINDEX, &ifr)`), dato il nome `"eth1"`.
3. **Chiede il MAC** (`ioctl(fd, SIOCGIFHWADDR, &ifr)`) e lo copia in `ifc->mac`: servirà come MAC sorgente di tutto ciò che crouter trasmette da lì.
4. **Lega il socket a quella sola interfaccia** con `bind()` su una `struct sockaddr_ll` con `sll_ifindex`. Senza questo passo, il socket riceverebbe i frame di tutte le interfacce del namespace.
5. **Attiva la modalità promiscua** con `setsockopt(..., PACKET_ADD_MEMBERSHIP, PACKET_MR_PROMISC)`. Così l'interfaccia consegna anche frame il cui MAC di destinazione non è il suo, in particolare i multicast RIP (`01:00:5e:00:00:09`). Se fallisce, crouter stampa solo un `WARN` e prosegue.

- **Restituisce**: il file descriptor, oppure `-1`.
- **Modifica**: `ifc->fd`, `ifc->sys_ifindex`, `ifc->mac`.
- **Cosa può andare storto**:
  - senza privilegi di root, `socket()` fallisce con `socket(eth1): Operation not permitted`;
  - se il nome non esiste nel namespace (per esempio hai lanciato crouter **fuori** da `ip netns exec r1`), fallisce `SIOCGIFINDEX(eth1): No such device`.

  In entrambi i casi `main()` esce con codice 1.
- **Come lo riconosco nella demo**: la riga `interfaccia eth1: ifindex=51 mac=02:00:00:01:00:01 ip=10.0.1.1/24 [rip]`. Il MAC coincide con quello fissato da `topo.sh`.

---

## Le rotte iniziali

Subito dopo, `main()` popola la tabella di routing ([`main.c`](../src/main.c#L172)):

```c
rib_init(&rt);
arp_init();

/* Rotte CONNESSE: una per interfaccia (la sua rete è a distanza 0). */
for (int i = 0; i < rt.n_ifaces; i++) {
    struct iface *ifc = &rt.ifaces[i];
    rib_set(ifc->ip & ifc->mask, ifc->prefix_len, 0, i, 1, ORIG_CONNECTED);
}
```

Per ogni interfaccia si calcola la rete (`ip & mask`: `10.0.1.1 & 255.255.255.0 = 10.0.1.0`) e la si installa con next hop `0` («nessun gateway: è qui sul cavo»), interfaccia `i`, metrica 1 e origine «connessa». Da qui vengono le tre righe `RIB: + … [C]` del log.

Il commento nel codice dice «a distanza 0», ma la metrica passata è **1**. Le due cose non si contraddicono: 0 è la *distanza amministrativa* delle connesse (lezione 5), mentre 1 è la *metrica RIP* con cui RIP annuncia una rete collegata direttamente (RFC 2453).

Per le rotte statiche si cerca su quale interfaccia sta il gateway: deve appartenere a una rete connessa, altrimenti crouter non saprebbe come raggiungerlo. In quel caso termina con `rotta statica …: next-hop … non su una rete connessa`.

Infine `ripd_init(&rt)` ([`ripd.c`](../src/ripd.c#L201)) controlla se almeno un'interfaccia ha `rip`. Se sì, spedisce una **Request** RIP su ognuna (le righe `RIP: request iniziale su eth…`) e programma il primo annuncio periodico fra 3 e 5 secondi. I dettagli sono nella [capitolo 07](07-rip-e-frr.md).

---

## I segnali

```c
signal(SIGINT, on_signal);    /* Ctrl-C                                  */
signal(SIGTERM, on_signal);   /* kill "gentile"                          */
signal(SIGUSR1, on_signal);   /* dump della RIB su richiesta             */
```

Un **segnale** è una notifica asincrona che il kernel consegna a un processo: Ctrl‑C invia `SIGINT`, `kill <pid>` invia `SIGTERM`, `kill -USR1 <pid>` invia `SIGUSR1`. Il gestore [`on_signal`](../src/main.c#L42) non fa nulla di pesante: imposta un flag (`g_stop` o `g_dump`). È l'event loop, al giro successivo, a leggere il flag e a fare il lavoro vero (uscire, oppure stampare la RIB). Questo perché dentro un gestore di segnale si possono chiamare in sicurezza pochissime funzioni (per esempio non `printf`). I flag sono di tipo `volatile sig_atomic_t` (vedi [capitolo 02](02-c-per-reti.md)).

**Nella demo:** `kill -USR1 $(pgrep -x crouter)` (o `pkill -USR1 -x crouter`) fa comparire la tabella `RIB (tabella di routing)` nel terminale di crouter.

---

## Il ciclo degli eventi

Da qui in poi crouter non fa altro che ripetere questo ciclo ([`main.c`](../src/main.c#L212)):

```c
while (!g_stop) {
    fd_set rfds;
    FD_ZERO(&rfds);
    int maxfd = -1;
    for (int i = 0; i < rt.n_ifaces; i++) {
        FD_SET(rt.ifaces[i].fd, &rfds);
        if (rt.ifaces[i].fd > maxfd)
            maxfd = rt.ifaces[i].fd;
    }
    struct timeval tv = { 0, 500 * 1000 };
    int rc = select(maxfd + 1, &rfds, NULL, NULL, &tv);
    if (rc < 0 && errno != EINTR) { … break; }
    if (rc > 0)
        for (int i = 0; i < rt.n_ifaces; i++)
            if (FD_ISSET(rt.ifaces[i].fd, &rfds)) {
                ssize_t n;
                while ((n = netio_recv(&rt.ifaces[i], frame, sizeof frame)) > 0)
                    handle_frame(&rt, i, frame, (size_t)n);
            }

    arp_tick(&rt, mono_now());
    ripd_tick(&rt);

    if (g_dump) { rib_dump(); g_dump = 0; }
}
```

A parole:

1. **Prepara l'elenco dei socket da sorvegliare** (`FD_ZERO`, `FD_SET`) e calcola il più grande, perché `select()` vuole «massimo + 1».
2. **Si addormenta** in `select()` finché arriva un frame su almeno un socket **oppure** passano 500 ms.
3. Se `select` è stata interrotta da un segnale (`errno == EINTR`, per esempio Ctrl‑C), non è un errore: si prosegue e il ciclo controllerà `g_stop`.
4. Per ogni socket pronto, **svuota** la coda: chiama `netio_recv` finché restituisce 0 e passa ogni frame a `handle_frame`.
5. **Fa avanzare i timer**: `arp_tick` (ritrasmissioni ARP, scadenza cache) e `ripd_tick` (timeout delle rotte, annunci). Il timeout di 500 ms garantisce che questi timer girino almeno due volte al secondo anche se la rete è silenziosa.
6. Se è arrivato `SIGUSR1`, stampa la RIB.

**Perché un solo thread?** Tutto lo stato (tabelle, cache, timer) viene toccato da un solo flusso di esecuzione, quindi non servono lock e non ci sono *race condition*. Il prezzo è che, se un'elaborazione fosse lenta, bloccherebbe tutto. Qui ogni elaborazione dura microsecondi.

**Perché `select()` e non un `recvfrom` bloccante?** Perché le interfacce sono tre: un `recvfrom` bloccante su `eth1` non si accorgerebbe dei frame su `eth2`. `select()` sorveglia tutti i socket insieme e in più offre il timeout che fa da «orologio» per i timer.

---

## netio_recv — che cosa scarta prima ancora di guardare

[`netio_recv`](../src/netio.c#L93) legge un frame con `recvfrom(..., MSG_DONTWAIT, ...)`, cioè **senza bloccarsi**: se non c'è nulla torna subito e la funzione restituisce 0. Prima di consegnare il frame, ne scarta due tipi, usando il campo `sll_pkttype` che il kernel compila:

| `sll_pkttype` | Significato | Perché si scarta |
|---|---|---|
| `PACKET_OUTGOING` | è un frame che **crouter stesso** ha appena trasmesso, e il socket raw ce lo rimostra | altrimenti lo rielaboreremmo all'infinito |
| `PACKET_OTHERHOST` | è un frame per il MAC di un altro host, visto solo grazie alla promiscua | non ci riguarda |

Passano invece `PACKET_HOST` (unicast al nostro MAC), `PACKET_BROADCAST` (ARP who‑has) e `PACKET_MULTICAST` (annunci RIP).

---

## handle_frame — lo smistamento

[`handle_frame`](../src/main.c#L55) è il «centralino». Riceve il router, l'indice dell'interfaccia di arrivo, il buffer e la sua lunghezza. Non restituisce nulla: ogni ramo termina chiamando il modulo competente oppure scartando il frame.

```
handle_frame(rt, ifidx, frame, len)
 │
 ├─ len < 14 ─────────────────────────────────────────────► scarto
 ├─ EtherType 0x0806 (ARP) ───────────────────────────────► arp_input()          (cap. 06)
 ├─ EtherType ≠ 0x0800 ───────────────────────────────────► scarto
 ├─ !ipv4_valid() ────────────────────────────────────────► scarto silenzioso    (cap. 06)
 │
 ├─ to_us || rip_mcast || bcast ?
 │    ├─ frammento non iniziale ─────────────────────────► scarto
 │    ├─ UDP, porta 520 ─────────────────────────────────► ripd_input()          (cap. 07)
 │    ├─ UDP, altra porta, unicast a noi ────────────────► ICMP Port Unreachable
 │    ├─ ICMP a noi ─────────────────────────────────────► icmp_input()          (Echo Reply)
 │    └─ altro ──────────────────────────────────────────► scarto
 │
 ├─ multicast (non RIP) ──────────────────────────────────► scarto
 └─ tutto il resto ───────────────────────────────────────► forward_ip()          (cap. 06)
```

Le tre condizioni di «consegna locale»:

```c
bool to_us      = ip_is_ours(rt, d);                              /* uno dei nostri IP */
bool rip_mcast  = (d == htonl(RIP_MCAST_HOST));                  /* 224.0.0.9         */
bool bcast      = (d == 0xFFFFFFFFu) || (d == (ifc->ip | ~ifc->mask));
bool first_frag = (ntohs(ih->frag_off) & 0x1FFF) == 0;
```

- `ip_is_ours` ([`common.h`](../src/common.h#L198)) confronta la destinazione con gli IP di **tutte** le interfacce. Un ping da pc1 a `10.0.14.1` (l'IP di `eth3`) entra da `eth1` ed è comunque «per noi».
- `ifc->ip | ~ifc->mask` è il broadcast della rete d'ingresso: per `eth1` vale `10.0.1.255`.
- `frag_off & 0x1FFF` estrae i 13 bit dell'offset di frammento: solo il primo frammento contiene l'header UDP o ICMP. Crouter non riassembla.

**Una scelta da saper motivare: lo scarto silenzioso.** Se l'header IP è malformato, crouter non risponde con nessun ICMP. Rispondere a pacchetti corrotti potrebbe amplificare errori o attacchi, e il mittente stesso potrebbe essere un indirizzo falso.

---

## Chi possiede quale stato

| Modulo | Stato | Chi lo scrive | Chi lo legge |
|---|---|---|---|
| `main.c` | `rt` (interfacce), `frame[2048]`, `g_stop`, `g_dump` | `config_load`, `netio_open`, gestore segnali | tutti |
| `rib.c` | `tab[128]` | `rib_set`, `rib_delete`, `ripd_tick` | `rib_lookup` (inoltro), `send_update` (RIP) |
| `arp.c` | `cache[64]`, `pend[16]` | `arp_learn`, `arp_output`, `arp_tick` | `arp_lookup`, `flush_pending` |
| `ripd.c` | `enabled`, `t_periodic`, `t_trigger` | `ripd_init`, `ripd_tick`, `schedule_trigger` | `ripd_tick` |
| `log.c` | `g_level`, `g_color` | `log_set_level` | `log_msg` |

Tutto è a dimensione fissa e allocato staticamente: nel programma non c'è nessuna `malloc`. Per questo Valgrind dice `All heap blocks were freed -- no leaks are possible` (verificato il 7/12/2026).

---

## Arresto

Ctrl‑C → `SIGINT` → `g_stop = 1` → il ciclo termina → `main()` stampa `crouter: arresto`, fa un ultimo `rib_dump()` e chiude i socket. Chiudendo il socket il kernel disattiva da solo la modalità promiscua.

---

## Riepilogo

- `main()` legge la configurazione, apre un socket raw per interfaccia, installa le rotte connesse e statiche, avvia RIP ed entra nel ciclo.
- Gli IP di R1 esistono **solo** dentro crouter ([`conf/r1.conf`](../conf/r1.conf)).
- Il ciclo `select()` con timeout di 500 ms fa due lavori: riceve frame da tutte le interfacce e fa avanzare i timer di ARP e RIP.
- `netio_recv` scarta i frame trasmessi da noi stessi e quelli per altri host; `handle_frame` smista fra ARP, RIP, ICMP locale e inoltro.
- Un solo thread, nessuna allocazione dinamica.

## Domande di autoverifica

1. Che differenza c'è tra `ifidx` e `sys_ifindex`?
2. Che cosa succede se lanci crouter senza `ip netns exec r1`?
3. Perché `netio_recv` deve scartare `PACKET_OUTGOING`?
4. Perché il timeout di `select()` è necessario anche se arrivano pacchetti in continuazione?
5. Un ping da pc1 a `10.0.14.1` entra da `eth1`. Quale ramo di `handle_frame` lo gestisce?
6. Che cosa fa crouter con un pacchetto UDP verso `10.0.1.1` porta 33434?
7. Perché il gestore di segnale si limita a impostare un flag?
8. Perché serve la modalità promiscua?

## Risposte ragionate

1. `ifidx` è la posizione dell'interfaccia nell'array `rt.ifaces[]` (0, 1, 2) ed è il riferimento che usano RIB, ARP e RIP. `sys_ifindex` è il numero del kernel (51, 54, 56 nel log) e serve solo a `bind()` per legare il socket all'interfaccia giusta.
2. crouter gira nel namespace principale di WSL, dove `eth1` probabilmente non esiste: `ioctl(SIOCGIFINDEX)` fallisce con `No such device` e il programma termina. Anche se un'interfaccia con quel nome esistesse, sarebbe quella sbagliata.
3. Un socket `AF_PACKET` vede anche i frame trasmessi dalla propria macchina. Senza il filtro, crouter riceverebbe ogni pacchetto che inoltra e lo rielaborerebbe come se fosse appena arrivato.
4. Perché i timer (ritrasmissioni ARP, timeout RIP, annunci periodici) devono avanzare anche quando la rete è silenziosa. Nel caso opposto, con traffico continuo, `select` ritorna subito e i timer vengono comunque chiamati a ogni giro, dopo lo svuotamento delle code.
5. Il ramo «consegna locale»: `to_us` è vero perché `ip_is_ours` controlla tutti gli IP del router, non solo quello di `eth1`. Il protocollo è ICMP, quindi va a `icmp_input`, che risponde con un Echo Reply (verificato: `64 bytes from 10.0.14.1`).
6. È UDP verso un nostro IP ma non sulla porta 520: crouter risponde con **ICMP Port Unreachable** (tipo 3, codice 3). È proprio ciò che fa terminare un `traceroute` UDP verso `10.0.1.1` (verificato).
7. Un segnale può arrivare in qualunque istante, anche a metà di una `printf` o di un aggiornamento della RIB. Le funzioni chiamate dal gestore devono essere *async‑signal‑safe*, e la maggior parte non lo è. Impostare una variabile `volatile sig_atomic_t` è sempre sicuro; il lavoro vero lo fa il ciclo in un momento controllato.
8. Gli annunci RIP sono spediti al MAC multicast `01:00:5e:00:00:09`, che non è il MAC dell'interfaccia. Senza promiscua (o un'iscrizione esplicita al gruppo multicast) la scheda potrebbe non consegnarli al socket, e crouter non imparerebbe nessuna rotta.
