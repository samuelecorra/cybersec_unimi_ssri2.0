# Capitolo 02 — Il C per la programmazione di rete

[← Indice](README.md)

Prerequisiti: [capitolo 00](00-fondamenti-reti.md) e [capitolo 01](01-protocolli-e-sistema.md) (frame, header, byte)
Tempo: ~90 min

> **Prima lettura (30 minuti).** Leggi solo queste sezioni, nell'ordine:
> 1. [Bit, byte ed esadecimale](#Bit,%20byte%20ed%20esadecimale)
> 2. [Sovrapporre una struct ai byte](#Sovrapporre%20una%20struct%20ai%20byte)
> 3. [Byte order](#Byte%20order)
> 4. [htons, ntohs, htonl, ntohl](#htons,%20ntohs,%20htonl,%20ntohl)
> 5. [Socket AF_PACKET e SOCK_RAW](#Socket%20AF_PACKET%20e%20SOCK_RAW)
> 6. [select](#select)
>
> Padding, operatori bit a bit, `static`, macro e il resto servono per rispondere a domande di dettaglio: riprendili alla seconda lettura.
>
> **Esercizio lampo.** Nella cattura della demo il pacchetto esce da crouter con i primi byte `4500 0054 f89e 4000 3f01 2943`. Quanto valgono TTL, protocollo e checksum? E che cosa leggerebbe il programma in `ih->tot_len` **senza** `ntohs`, su una CPU x86?

> [!success] Soluzione
> TTL `0x3f` = 63, protocollo `0x01` = ICMP, checksum `0x2943`. `tot_len` in memoria è la coppia di byte `00 54`: letta direttamente come `uint16_t` su una CPU little‑endian vale `0x5400` = 21504 invece di `0x0054` = 84. È per questo che il codice scrive `ntohs(ih->tot_len)`.

---

## Da dove partiamo

Su pc1 lanci `ping 10.0.4.100`. Il pacchetto arriva sull'interfaccia `eth1` di r1, dove gira crouter. Per il programma quel pacchetto è soltanto una **fila di 98 numeri**, ognuno fra 0 e 255: i primi 14 sono l'header Ethernet, i successivi 20 l'header IPv4, poi viene l'ICMP. crouter deve chiedersi: «È IPv4 o ARP?», «A chi è destinato?», «Quanto vale il TTL?». Per rispondere deve guardare dentro quella fila nel punto giusto e nel modo giusto.

Questa lezione dà gli attrezzi del C che servono a farlo, poi mostra come il programma riceve i frame dal kernel (i socket) e come li aspetta (`select`). Ogni concetto è collegato alla riga di codice reale.

---

## Bit, byte ed esadecimale

Un **bit** vale 0 o 1. Un **byte** è un gruppo di 8 bit: rappresenta 2⁸ = 256 valori, da 0 a 255. La memoria è una lunga fila di byte, ognuno con il suo **indirizzo** (numero di casella). Un campo a 16 bit come l'[EtherType](00-fondamenti-reti.md#%2A%2A3.2.%20Il%20frame,%20la%20busta%20di%20livello%202%2A%2A) occupa 2 byte consecutivi, un indirizzo IPv4 ne occupa 4.

Nelle reti i byte si scrivono in **esadecimale** (base 16), con le cifre `0`–`9` e `a`=10 … `f`=15; in C si usa il prefisso `0x`. Il vantaggio: **una cifra esadecimale corrisponde a 4 bit** (un *nibble*), quindi un byte sono sempre due cifre.

| esa | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | a | b | c | d | e | f |
|-----|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| bit | 0000 | 0001 | 0010 | 0011 | 0100 | 0101 | 0110 | 0111 | 1000 | 1001 | 1010 | 1011 | 1100 | 1101 | 1110 | 1111 |

**Conversioni a mano.**
- Esa → decimale, un byte: prima cifra × 16 + seconda. `0x54` = 5 × 16 + 4 = **84**; `0x40` = **64**; `0x3f` = 3 × 16 + 15 = **63**.
- Esa → decimale, due byte: byte alto × 256 + byte basso. `0x0802` = 8 × 256 + 2 = **2050**; `0x56dc` = 86 × 256 + 220 = **22236**.
- Decimale → esa: dividi per 256. 520 = 2 × 256 + 8 → **`0x0208`**. 2048 = 8 × 256 + 0 → **`0x0800`**.
- Esa → binario: sostituisci ogni cifra. `0x45` → `0100 0101` (nibble alto 4, basso 5: il primo byte di ogni header IPv4). `0x1FFF` → `0001 1111 1111 1111` (13 bit bassi a 1).

---

## Interi a larghezza fissa e bool

Il tipo `int` del C ha la dimensione «comoda per la macchina»: lo standard garantisce solo almeno 16 bit (su x86_64 sono 32), e ha il segno. Per un pacchetto è inaccettabile: il TTL è **esattamente un byte senza segno**, una porta UDP **esattamente 16 bit**. Con un tipo che cambia dimensione la struct non combacerebbe più con i byte, e un byte come `0xC0` (192) letto con segno diventerebbe -64.

`<stdint.h>` (C99) fornisce gli **interi a larghezza fissa**, ed è per questo che [`common.h`](../src/common.h) lo include:

| tipo | bit | valori | esempi in crouter |
|------|----:|--------|-------------------|
| `uint8_t` | 8 | 0 … 255 | `ttl`, `proto`, `uint8_t mac[6]` |
| `uint16_t` | 16 | 0 … 65535 | `ethertype`, `tot_len`, porte UDP |
| `uint32_t` | 32 | 0 … 4294967295 | `saddr`, `daddr`, maschere |

`u` = *unsigned*, il numero è la larghezza, `_t` indica un tipo. Altri tipi che incontrerai: `size_t` (lunghezze, è il tipo di `sizeof`), `ssize_t` (lo stesso con segno, per funzioni che possono restituire -1, come `netio_recv`), `time_t` (secondi).

`<stdbool.h>` aggiunge `bool`, `true`, `false` (prima si usavano interi: 0 falso, il resto vero). In crouter: `bool rip;` in `struct iface`, i flag `in_use` delle tabelle, `to_us`/`rip_mcast`/`bcast` in `handle_frame`, il risultato di `ipv4_valid`.

---

## Buffer, puntatori e aritmetica dei puntatori

### Il buffer

Un **buffer** è una zona di memoria in cui depositare dati; per un frame è un array di byte. In [`main.c`](../src/main.c) `static uint8_t frame[FRAME_BUF_SZ];`, con le costanti di [`common.h`](../src/common.h):

```c
#define FRAME_BUF_SZ 2048  /* buffer di un frame: > MTU 1500 + header, con margine */
#define ETH_HDR_LEN  14    /* dimensione dell'header Ethernet: 6+6+2 byte    */
```

Il frame più grande atteso è 1500 + 14 = 1514 byte; 2048 lascia margine. Il buffer è unico e **riusato** per ogni frame: `netio_recv` ci scrive, `handle_frame` lo legge (e a volte lo modifica sul posto). Insieme al buffer si passa sempre la sua dimensione (`sizeof frame`), così nessuno scrive oltre la fine.

### Il puntatore

Un **puntatore** è una variabile che contiene un **indirizzo di memoria**. Il suo tipo dice cosa ci si aspetta di trovare lì: `uint8_t *` punta a un byte, `struct ipv4_hdr *` a un header IPv4. Tre operatori:
- `&x` = l'indirizzo di `x` (per passare una variabile a una funzione che la riempie: `ioctl(fd, SIOCGIFINDEX, &ifr)`);
- `*p` = il contenuto all'indirizzo `p`;
- `p->campo` = il campo della struct puntata da `p`.

Il nome di un array usato in un'espressione diventa il puntatore al suo primo elemento: `frame` punta al byte 0.

### L'aritmetica dei puntatori

Sommare `n` a un puntatore lo sposta in avanti di **`n` elementi del tipo puntato**. Con `uint8_t *` un elemento è un byte, quindi `frame + ETH_HDR_LEN` è l'indirizzo del primo byte dopo l'header Ethernet, cioè l'inizio di IPv4. In `handle_frame`:

```c
    if (!ipv4_valid(frame + ETH_HDR_LEN, len - ETH_HDR_LEN)) {
```

Il passo dipende dal tipo: se `uh` è uno `struct udp_hdr *` (8 byte), `uh + 8` avanza di 64 byte. Per questo `ripd_input` in [`ripd.c`](../src/ripd.c) converte prima a puntatore a byte:

```c
    struct rip_hdr   *rh = (struct rip_hdr *)((uint8_t *)uh + 8);
    struct rip_entry *re = (struct rip_entry *)((uint8_t *)rh + 4);
```

Quando il passo per elemento è proprio quello che serve, è comodo: `re[i]` è la i-esima entry RIP, 20 byte dopo la precedente.

---

## Sovrapporre una struct ai byte

Leggere il TTL come «il byte 22 del frame» funziona ma è illeggibile. Il C permette di dichiarare una `struct` con **gli stessi campi, nello stesso ordine e della stessa dimensione** dell'header, e poi dire «tratta quei byte come questa struct». Questo «tratta come» è un **cast**: il tipo scritto fra parentesi. In `handle_frame` di [`main.c`](../src/main.c):

```c
    struct ipv4_hdr *ih = (struct ipv4_hdr *)(frame + ETH_HDR_LEN);
    size_t   ihl = (size_t)(ih->ver_ihl & 0x0F) * 4;
    uint32_t d   = ih->daddr;
```

Nessun byte viene copiato: `ih` è un altro modo di guardare la stessa memoria. `ih->ttl` è il byte all'offset 8 dell'header IP; scrivere `ih->ttl--` modifica direttamente il frame, ed è così che `forward_ip` in [`forward.c`](../src/forward.c) inoltra senza ricostruire nulla.

Cosa può andare storto: se il frame è più corto della struct, si legge oltre i dati validi. Per questo prima di ogni cast c'è un controllo di lunghezza (`if (len < ETH_HDR_LEN)`, `if (avail < sizeof(struct ipv4_hdr))` in `ipv4_valid`). In `ipv4_valid` il puntatore è `const struct ipv4_hdr *`: `const` promette che la funzione legge senza modificare.

La struct IPv4 di [`common.h`](../src/common.h):

```c
struct ipv4_hdr {
    uint8_t  ver_ihl;   /* 4 bit "version" (=4) | 4 bit "IHL" = lunghezza     */
                        /*  header in parole da 32 bit (5 => 20 byte).        */
                        /*  Si estraggono con (ver_ihl>>4) e (ver_ihl&0x0F).  */
    uint8_t  tos;       /* Type of Service / DSCP (priorità del pacchetto)    */
    uint16_t tot_len;   /* lunghezza totale del datagramma (header+dati)      */
    uint16_t id;        /* identificativo, usato per la frammentazione        */
    uint16_t frag_off;  /* 3 bit flag (DF/MF) | 13 bit offset del frammento   */
    uint8_t  ttl;       /* Time To Live: decrementato a ogni hop (anti-loop)  */
    uint8_t  proto;     /* protocollo incapsulato: 1 ICMP, 6 TCP, 17 UDP      */
    uint16_t checksum;  /* checksum del solo header (Internet checksum)       */
    uint32_t saddr;     /* indirizzo IP sorgente     (network order)          */
    uint32_t daddr;     /* indirizzo IP destinazione (network order)          */
} __attribute__((packed));
```

Le altre struct di protocollo: `eth_hdr` (14 byte), `arp_pkt` (28), `icmp_hdr` (8), `udp_hdr` (8) in `common.h`; `rip_hdr` (4) e `rip_entry` (20) in `ripd.c`. `ipv4_hdr` descrive solo i 20 byte fissi: se ci sono opzioni, il codice usa `ihl` calcolato dal campo, per esempio `(struct udp_hdr *)(frame + ETH_HDR_LEN + ihl)`.

---

## Allineamento, padding e packed

Una CPU legge più in fretta un `uint32_t` se il suo indirizzo è multiplo di 4 (è **allineato**). Per questo il compilatore può inserire **byte vuoti di padding** fra i campi di una struct. Per una struct che deve combaciare con un pacchetto è un disastro. `__attribute__((packed))`, estensione di GCC, dice: niente padding.

L'esempio è `struct arp_pkt`. Compilata con e senza `packed` (gcc 11.4, x86_64), con `offsetof` per leggere la posizione dei campi:

| campo | offset con `packed` | offset senza |
|-------|--------------------:|-------------:|
| `htype` … `oper`, `sha[6]` | 0 … 13 | 0 … 13 |
| `spa` (`uint32_t`) | **14** | **16** (2 byte di padding) |
| `tha[6]` | 20 | 20 |
| `tpa` (`uint32_t`) | **24** | **28** (2 byte di padding) |
| `sizeof` | **28** | **32** |

Senza `packed`, `arp_input` in [`arp.c`](../src/arp.c) leggerebbe l'IP del mittente a cavallo fra l'IP vero e il MAC target: la cache si riempirebbe di indirizzi assurdi, `ap->tpa == ifc->ip` non riconoscerebbe le richieste per crouter, e pc1 non troverebbe il suo gateway. Nelle altre struct i campi capitano già allineati, ma `packed` resta per garanzia e chiarezza.

---

## Byte order

Il numero 520 = `0x0208` occupa 2 byte: `0x02` (la parte alta, vale 2 × 256) e `0x08`. Quale si mette per primo, all'indirizzo più basso?

- **big-endian**: prima il byte più significativo → `02 08`;
- **little-endian**: prima il meno significativo → `08 02`.

(Voce di glossario: [Big-endian / little-endian](02-c-per-reti.md#Byte%20order).) Le CPU x86 sono little-endian; i protocolli di Internet hanno scelto il big-endian, detto **[network byte order](02-c-per-reti.md#htons,%20ntohs,%20htonl,%20ntohl)**. L'ordine nativo della CPU si chiama **host byte order**.

Valori misurati con gcc 11.4 su WSL2 x86_64:

| valore | in memoria come intero host | in network order |
|--------|-----------------------------|------------------|
| 520 (`0x0208`) | `08 02` | `02 08` (= `htons(520)`) |
| `0x0A000101` (10.0.1.1) | `01 01 00 0a` | `0a 00 01 01` (= `htonl(0x0A000101)`) |

L'idea chiave: **i byte in memoria sono la verità, l'intero è solo un modo di leggerli**. I byte `02 08` (520 in rete) letti come `uint16_t` su x86 danno `0x0802` = **2050**. Per questo il commento in testa a `common.h` stabilisce che i campi «network order» non si confrontano né si stampano senza conversione. Anche `ip` e `mask` di `struct iface` sono in network order, così si confrontano direttamente con i campi del pacchetto.

---

## htons, ntohs, htonl, ntohl

Quattro funzioni di `<arpa/inet.h>`. Il nome si legge: `h` = host, `n` = network, `to` = verso, `s` = *short* (16 bit), `l` = *long* (32 bit, nome storico).

| funzione | da → a | quando |
|----------|--------|--------|
| `htons(x)` | `uint16_t` host → network | prima di **scrivere** un campo a 16 bit |
| `ntohs(x)` | `uint16_t` network → host | dopo aver **letto** un campo a 16 bit |
| `htonl(x)` / `ntohl(x)` | lo stesso a 32 bit | indirizzi, maschere, metriche RIP |

Non modificano l'argomento: restituiscono un nuovo valore. Su CPU little-endian scambiano i byte, su big-endian non fanno nulla: il codice resta portabile.

### Esempio — la porta RIP in scrittura

In `send_packet` di [`ripd.c`](../src/ripd.c), con `dport` = 520 (`RIP_PORT` in [`ripd.h`](../src/ripd.h)):

```c
    uh->sport    = htons(RIP_PORT);
    uh->dport    = htons(dport);
```

1. `dport` vale 520 = `0x0208`;
2. `htons(520)` produce un valore i cui byte in memoria sono `02 08`;
3. l'assegnamento li scrive agli offset 2–3 dell'header UDP;
4. FRR su r2 legge `02 08` in big-endian → 520, e consegna a `ripd`.

**Il bug senza `htons`.** `uh->dport = dport;` scriverebbe 520 nell'ordine della CPU, `08 02`; chi riceve legge `0x0802` = **2050**. Gli annunci andrebbero a una porta dove nessuno ascolta e FRR non imparerebbe mai le reti di r1. Il compilatore non avvisa: è C valido. In `tcpdump` vedresti `.2050` al posto di `.520`.

### Esempio — l'EtherType in lettura

In `handle_frame` di [`main.c`](../src/main.c):

```c
    struct eth_hdr *eh = (struct eth_hdr *)frame;
    uint16_t et = ntohs(eh->ethertype);
```

e poi `if (et == ETHERTYPE_ARP)` / `if (et != ETHERTYPE_IPV4) return;`, con le costanti `0x0806` e `0x0800` scritte in host order. Un frame IPv4 ha nei byte 12–13 `08 00`:
- con `ntohs`: `0x0800`, uguale a `ETHERTYPE_IPV4`;
- senza: x86 legge `0x0008` = 8, il confronto fallisce e **ogni** pacchetto IPv4 viene scartato in silenzio. Il router sembrerebbe spento, senza un solo log.

In scrittura lo schema è rovesciato: `eh->ethertype = htons(ETHERTYPE_ARP);` in `send_request` di [`arp.c`](../src/arp.c).

### Quando la conversione non serve, e quando sì

Non serve:
- per i **campi di un byte** (`ttl`, `proto`, `ver_ihl`, i byte dei MAC): un byte solo non ha ordine;
- per l'**uguaglianza fra due valori entrambi in network order**: `ip_is_ours` fa `rt->ifaces[i].ip == ip`;
- per **AND/OR** fra valori nello stesso ordine: `ifc->ip & ifc->mask` lavora bit per bit e il risultato resta in network order;
- per valori **simmetrici** come `0xFFFFFFFFu` e `0`.

Serve per i confronti d'ordine (`<`, `>=`), l'aritmetica, le costanti scritte nel codice e la stampa. In `process_entry`:

```c
    uint32_t ph     = ntohl(prefix);
    /* Rifiuta reti impossibili da annunciare: loopback (127/8) e classe
     * D/E (>= 224.0.0.0). */
    if ((ph >> 24) == 127 || ph >= 0xE0000000u)
        return;
```

e in `handle_frame`: `if (IN_MULTICAST(ntohl(d)))`. `IN_MULTICAST` è una macro di `<netinet/in.h>`; nella glibc vale `IN_CLASSD(a)`, cioè `((((in_addr_t)(a)) & 0xf0000000) == 0xe0000000)`: controlla i 4 bit **più significativi dell'intero**, quindi vuole l'host order. Prova misurata: senza `ntohl`, 224.0.0.9 risulta *non* multicast, mentre l'unicast 10.0.0.224 (byte `0a 00 00 e0`, intero host `0xe000000a`) risulta multicast.

Per lo stesso motivo `RIP_MCAST_HOST` (`0xE0000009u`, 224.0.0.9 in host order) si usa sempre come `htonl(RIP_MCAST_HOST)` quando la si confronta con `daddr` o la si scrive nel pacchetto.

---

## Esercizio — leggere un header IPv4 in esadecimale

Cattura reale di un ping da pc1 (10.0.1.100) a pc4 (10.0.4.100) attraverso crouter: i 20 byte dell'header IPv4, come li mostra `tcpdump -x`.

Ingresso su r1/`eth1`:

```
4500 0054 56dc 4000 4001 ca05 0a00 0164 0a00 0464
```

Uscita su r1/`eth2`:

```
4500 0054 56dc 4000 3f01 cb05 0a00 0164 0a00 0464
```

| offset | byte | campo | lettura | valore |
|-------:|------|-------|---------|--------|
| 0 | `45` | `ver_ihl` | `>> 4` = 4, `& 0x0F` = 5 | IPv4, header 20 byte |
| 1 | `00` | `tos` | | 0 |
| 2–3 | `00 54` | `tot_len` | `ntohs` → 5 × 16 + 4 | 84 byte |
| 4–5 | `56 dc` | `id` | `0x56dc` | 22236 |
| 6–7 | `40 00` | `frag_off` | DF = `0x4000`; `& 0x1FFF` = 0 | non frammentare, offset 0 |
| 8 | `40` | `ttl` | | 64 |
| 9 | `01` | `proto` | `IPPROTO_ICMP` | ICMP |
| 10–11 | `ca 05` | `checksum` | | `0xca05` |
| 12–15 | `0a 00 01 64` | `saddr` | 10, 0, 1, 100 | 10.0.1.100 |
| 16–19 | `0a 00 04 64` | `daddr` | 10, 0, 4, 100 | 10.0.4.100 |

Gli IP in network order si leggono «a occhio» byte per byte: è il bello del big-endian. In uscita cambiano solo il TTL (`0x40` → `0x3f`, cioè 64 → 63) e il checksum (`0xca05` → `0xcb05`): è il lavoro di `ipv4_ttl_dec` in [`parse.c`](../src/parse.c), chiamata da `forward_ip`. Il perché del `+0x0100` sul checksum è in [capitolo 06](06-inoltro.md#TTL%20e%20checksum%20incrementale).

---

## inet_pton, inet_ntop e ip_str

Gli umani scrivono `"10.0.1.1"`, il pacchetto contiene 4 byte. `<arpa/inet.h>` fa da ponte, usando `struct in_addr` di `<netinet/in.h>` (un solo campo, `s_addr`, `uint32_t` in network order):

- **`inet_pton(AF_INET, testo, &dest)`** (*presentation to network*): testo → binario. Restituisce **1** se valido, **0** se la stringa non è un IPv4 (prova: `"999.0.0.1"` → 0), -1 per famiglia non supportata. `inet_pton("10.0.1.1")` scrive i byte `0a 00 01 01`; stampato come intero su x86, `s_addr` vale `0x0101000a`.
- **`inet_ntop(AF_INET, &src, buf, dim)`** (*network to presentation*): binario → testo in `buf`. `INET_ADDRSTRLEN` (16) basta per `"255.255.255.255"` più il terminatore.

`parse_cidr` in [`config.c`](../src/config.c) usa `if (inet_pton(AF_INET, ip, &a) != 1)`: il test è `!= 1`, perché una stringa malformata restituisce 0, non -1. `inet_ntop` sta dentro `ip_str` di [`common.h`](../src/common.h), presente in quasi tutti i log:

```c
static inline const char *ip_str(uint32_t ip_net)
{
    static char buf[4][INET_ADDRSTRLEN];   /* INET_ADDRSTRLEN = 16 ("255.255.255.255\0") */
    static int  i;
    struct in_addr a = { .s_addr = ip_net };
    i = (i + 1) & 3;                        /* i = (i+1) mod 4, ciclo sui 4 buffer */
    inet_ntop(AF_INET, &a, buf[i], sizeof buf[i]);
    return buf[i];
}
```

Perché **quattro buffer a rotazione**? `ip_str` restituisce un puntatore a un suo buffer. In `forward_ip` c'è `LOG_DEBUG("inoltro %s -> %s via %s ...", ip_str(ih->saddr), ip_str(ih->daddr), ... ip_str(next_hop) ...)`: con un solo buffer ogni chiamata sovrascriverebbe la precedente prima della stampa, e vedresti tre volte lo stesso indirizzo. Con l'indice che gira 1, 2, 3, 0, 1… fino a 4 risultati restano validi insieme. `mac_str` fa lo stesso con 2 buffer.

---

## Operatori bit a bit

Lavorano **bit per bit** sugli interi: servono a leggere campi più piccoli di un byte, costruire e controllare maschere.

| op | nome | regola | esempio |
|----|------|---------|---------|
| `a & b` | AND | 1 se entrambi 1 | `0x45 & 0x0F` = `0x05` |
| `a \| b` | OR | 1 se almeno uno è 1 | `0xFF00 \| 0x00FF` = `0xFFFF` |
| `a ^ b` | XOR | 1 se diversi | `1 ^ 1` = 0 |
| `~a` | NOT | inverte ogni bit | `~0u` = `0xFFFFFFFF` |
| `a << n` | shift sinistro | sposta a sinistra, entrano zeri a destra | `1 << 4` = 16 |
| `a >> n` | shift destro | sposta a destra, i bit bassi escono | `0x45 >> 4` = 4 |

(`&x` con un solo operando è invece «indirizzo di»: decide il contesto.)

**Nibble di `ver_ihl`.** `0x45` = `0100 0101`. `>> 4` fa cadere il nibble basso → 4 (versione). `& 0x0F` (`0000 1111`, una **maschera**) tiene solo i 4 bit bassi → 5 (IHL). In `ipv4_valid` di [`parse.c`](../src/parse.c):

```c
    if ((ih->ver_ihl >> 4) != 4)
        return false;
    /* 3) IHL (nibble basso) è in parole da 32 bit: *4 dà i byte. Deve
     *    essere >= 20 (header minimo) e non oltre i byte disponibili. */
    size_t ihl = (size_t)(ih->ver_ihl & 0x0F) * 4;
```

**Offset del frammento.** `frag_off` ha 3 bit di flag in alto e 13 di offset in basso; `0x1FFF` isola i 13 bassi. In `handle_frame`: `bool first_frag = (ntohs(ih->frag_off) & 0x1FFF) == 0;`. Nell'esercizio `0x4000 & 0x1FFF` = 0: DF sparisce, offset 0. Prima `ntohs`, poi la maschera, perché `0x1FFF` è una costante host.

**`prefix_to_mask` e l'undefined behavior.** In [`common.h`](../src/common.h):

```c
static inline uint32_t prefix_to_mask(uint8_t len)
{
    return len == 0 ? 0 : htonl(~0u << (32 - len));
}
```

`~0u` ha 32 bit a 1; lo shift a sinistra di `32 - len` lascia `len` uni in alto. Per 24: shift di 8 → `0xFFFFFF00`, `htonl` → byte `ff ff ff 00` = 255.255.255.0. Per `len` = 0 sarebbe uno shift di 32 su un tipo a 32 bit: per lo standard C è **undefined behavior**, il compilatore può produrre qualsiasi cosa. In una prova con gcc 11.4 su x86_64 (shift calcolato a runtime) `~0u << 32` ha dato `0xffffffff`, perché la CPU usa solo 5 bit del conteggio: la rotta di default `0.0.0.0/0` avrebbe maschera 255.255.255.255. Da qui il caso a parte.

**Broadcast di rete.** `bool bcast = (d == 0xFFFFFFFFu) || (d == (ifc->ip | ~ifc->mask));` — `~mask` ha a 1 i bit host, l'OR li accende nell'IP dell'interfaccia: per 10.0.1.1/24 dà 10.0.1.255 (verificato). Tutto in network order, senza conversioni.

**Maschere contigue: `m | (m-1)`.** Un annuncio RIP porta una maschera dalla rete, che potrebbe avere «buchi». In `process_entry` di [`ripd.c`](../src/ripd.c):

```c
    uint32_t maskh = ntohl(re->mask);
    if (maskh != 0 && ((maskh | (maskh - 1)) != 0xFFFFFFFFu))
        return;
    /* __builtin_popcount = numero di bit a 1: su una maschera contigua è
     * proprio la lunghezza del prefisso (es. 255.255.255.0 -> 24). */
    uint8_t  plen   = (uint8_t)__builtin_popcount(maskh);
```

Sottrarre 1 spegne l'1 più basso e accende tutti gli zeri alla sua destra. In una maschera contigua quegli zeri sono tutti in fondo, quindi l'OR dà tutti 1: `0xFFFFFF00 | 0xFFFFFEFF` = `0xFFFFFFFF`, valida. Con il buco: `0xFFFF00FF | 0xFFFF00FE` = `0xFFFF00FF`, scartata. `__builtin_popcount` (funzione interna di GCC, senza header) conta i bit a 1: `0xFFFFFF00` → 24. Ma anche `0xFFFF00FF` ha 24 bit a 1: per questo il controllo di contiguità viene **prima**. Il `ntohl` serve perché «più basso» ha senso solo sull'intero host.

**Altri usi.** `sum_bytes` in `parse.c` compone una parola big-endian a mano, `((uint32_t)p[0] << 8) | p[1]`, indipendente dalla CPU. `i ^= 1;` in `mac_str` alterna 0 e 1. `time(NULL) ^ getpid()` in `main` mescola ora e pid per il seme di `rand`.

---

## memcpy, memset, memcmp

Funzioni di `<string.h>` che lavorano su **blocchi di byte**. Servono perché in C un array (un MAC è `uint8_t[6]`) non si copia con `=`.

| funzione | effetto | esempio in crouter |
|----------|---------|--------------------|
| `memcpy(dst, src, n)` | copia `n` byte | `memcpy(eh->src, ifc->mac, 6);` in `send_request` di `arp.c`; tre `memcpy` per scambiare i MAC in `icmp_input` |
| `memset(p, v, n)` | scrive `v` in `n` byte | `memset(eh->dst, 0xFF, 6);` (MAC broadcast); `memset(&ifr, 0, sizeof ifr);` in `netio_open` |
| `memcmp(a, b, n)` | 0 se uguali | `memcmp(cache[i].mac, mac, 6) != 0` in `arp_learn`: il MAC è cambiato? |

Prima di riempire una struct di sistema la si azzera sempre: i campi non usati devono valere 0, non «sporcizia» rimasta in memoria. Il rischio di `memcpy` è un `n` più grande della destinazione (*buffer overflow*): per questo `arp_output` controlla `if (len > FRAME_BUF_SZ)` prima di copiare il frame nella coda.

---

## snprintf invece di strcpy

Una stringa C è un array di `char` chiuso da `'\0'`. `strcpy(dst, src)` copia fino al terminatore **senza sapere quanto è grande `dst`**. `snprintf(dst, dim, formato, …)` (`<stdio.h>`) scrive al massimo `dim - 1` caratteri, mette sempre il terminatore e, se serve, **tronca**. In `config_load` di [`config.c`](../src/config.c):

```c
            snprintf(ifc->name, sizeof ifc->name, "%s", name);
```

`ifc->name` è `char name[IF_NAMESIZE]`, 16 byte (`IF_NAMESIZE`, da `<net/if.h>`, è il limite Linux dei nomi di interfaccia). In `netio_open` c'è lo stesso schema con `IFNAMSIZ` (sinonimo, 16). Il formato `"%s"` impedisce che il testo dell'utente venga interpretato come formato.

---

## static, static inline e include guard

**`static` fuori dalle funzioni = privato del file.** Le tabelle `static struct cache_entry cache[ARP_CACHE_SZ];` e `static struct pend_entry pend[ARP_PEND_SZ];` in [`arp.c`](../src/arp.c), `static struct rib_entry tab[RIB_MAX];` in [`rib.c`](../src/rib.c) sono invisibili agli altri moduli, che devono passare da `arp_lookup`, `rib_set`… `arp.c` e `ripd.c` hanno entrambi una `static void send_request(...)`, con parametri diversi, senza conflitto. Sono tabelle a dimensione fissa: niente `malloc`, niente leak.

**`static` dentro una funzione = conserva il valore.** Una locale normale nasce a ogni chiamata nello **stack** e muore all'uscita; una locale `static` nasce una volta, parte da 0 e sopravvive. Esempi: i contatori `static uint16_t ip_id` in `icmp_send_error` e `send_packet`; `buf` e `i` di `ip_str` (il buffer deve esistere dopo il `return`, altrimenti il puntatore restituito punterebbe a memoria morta). In `main` c'è anche un motivo di spazio: «'static' per queste strutture grandi: vanno nel segmento dati, non nello stack (che ha spazio limitato)», per `rt`, `st[]` e `frame[]`.

**`static inline` nelle header.** `prefix_to_mask`, `mono_now`, `ip_str`, `mac_str`, `ip_is_ours` sono definite con il corpo in `common.h`, incluso da tutti i `.c`. Senza `static` il linker vedrebbe la stessa funzione definita più volte; con `static` ogni file ha la sua copia privata, e `inline` suggerisce di copiarne il corpo nel punto di chiamata.

**Include guard.**

```c
#ifndef CROUTER_COMMON_H          /* include guard: evita doppie inclusioni */
#define CROUTER_COMMON_H
```

con `#endif` in fondo. `#include` copia il file alla lettera, e `main.c` riceve `common.h` sia direttamente sia tramite `arp.h`, `netio.h`… La prima volta la macro non esiste e il contenuto passa; le successive viene saltato. Senza, le struct sarebbero definite due volte.

---

## Macro, enum e volatile sig_atomic_t

**`#define`** è una sostituzione di testo fatta dal preprocessore prima della compilazione: `FRAME_BUF_SZ` diventa `2048` ovunque. Non ha tipo né occupa memoria.

**Macro variadiche.** In [`log.h`](../src/log.h):

```c
#define LOG_ERR(...)   log_msg(LOG_L_ERR,   __VA_ARGS__)
#define LOG_WARN(...)  log_msg(LOG_L_WARN,  __VA_ARGS__)
#define LOG_INFO(...)  log_msg(LOG_L_INFO,  __VA_ARGS__)
#define LOG_DEBUG(...) log_msg(LOG_L_DEBUG, __VA_ARGS__)
```

`...` accetta un numero qualsiasi di argomenti, `__VA_ARGS__` li reinserisce. `LOG_ERR("socket(%s): %s", ifc->name, strerror(errno));` diventa `log_msg(LOG_L_ERR, "socket(%s): %s", ifc->name, strerror(errno));`. `log_msg` in [`log.c`](../src/log.c) usa `<stdarg.h>` e passa tutto a `vprintf`.

**`enum`** dà nomi a interi consecutivi da 0: `enum { LOG_L_ERR, LOG_L_WARN, LOG_L_INFO, LOG_L_DEBUG };` in `log.h` e `enum { ORIG_CONNECTED, ORIG_STATIC, ORIG_RIP };` in `rib.h`. crouter li usa come **indici di array** (`tag[lvl]`, `dist[e->origin]`, `origin_ch[e->origin]`): per questo l'ordine conta.

**`volatile sig_atomic_t`.** Un **segnale** è una notifica asincrona del kernel (`SIGINT` con Ctrl-C, `SIGTERM` con `kill`, `SIGUSR1` con `kill -USR1 <pid>`); il **gestore** registrato con `signal()` viene eseguito «in mezzo» a qualunque istruzione. In [`main.c`](../src/main.c):

```c
static volatile sig_atomic_t g_stop;   /* 1 = uscire dall'event loop         */
static volatile sig_atomic_t g_dump;   /* 1 = stampare la RIB                */
```

`sig_atomic_t` (`<signal.h>`) si legge e scrive in un colpo solo, quindi l'handler non può interrompere una scrittura a metà. `volatile` obbliga il compilatore a rileggerla sempre dalla memoria: senza, vedendo che dentro `while (!g_stop)` nessuno la modifica, potrebbe tenerla in un registro e il ciclo non terminerebbe mai. `on_signal` imposta solo il flag; il lavoro lo fa il ciclo. Nella demo, `kill -USR1` sul pid di crouter fa stampare la tabella `RIB (tabella di routing)`.

---

## Socket AF_PACKET e SOCK_RAW

### File descriptor e socket

Un **[file descriptor](02-c-per-reti.md#File%20descriptor%20e%20socket)** (fd) è un piccolo intero con cui il kernel identifica una risorsa aperta dal processo: file, terminale, socket. Il programma passa il numero al kernel (`send(fd, …)`, `close(fd)`) e il kernel sa di cosa si parla. 0, 1, 2 sono di solito occupati (input, output, errori), quindi il primo socket riceve spesso il 3. In crouter ogni `struct iface` ha il suo `int fd`, inizializzato a -1 («non aperto») da `config_load`.

Un **socket** è un punto di accesso alla rete fornito dal kernel. `socket()` (`<sys/socket.h>`) riceve **famiglia** (`AF_INET` = IPv4, `AF_PACKET` = livello 2), **tipo** (`SOCK_STREAM`, `SOCK_DGRAM`, `SOCK_RAW`) e **protocollo**, e restituisce un fd oppure -1. Un programma normale usa `AF_INET` e lascia al kernel IP, ARP ed Ethernet. Un router userspace fa quel lavoro da sé, quindi chiede i frame così come arrivano dal cavo. In `netio_open` di [`netio.c`](../src/netio.c):

```c
    int fd = socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL));
    if (fd < 0) {                          /* socket() torna -1 su errore     */
        LOG_ERR("socket(%s): %s", ifc->name, strerror(errno));
        return -1;
    }
```

- **[`AF_PACKET`](02-c-per-reti.md#Socket%20AF_PACKET%20e%20SOCK_RAW)** (17): famiglia Linux che dà accesso ai frame Ethernet.
- **[`SOCK_RAW`](02-c-per-reti.md#Socket%20AF_PACKET%20e%20SOCK_RAW)** (3): consegna il frame **completo**; con `SOCK_DGRAM` il kernel toglierebbe l'header Ethernet e non vedremmo MAC ed EtherType.
- **`ETH_P_ALL`** (`0x0003`, da `<net/ethernet.h>`): «tutti gli EtherType». Passa da `htons` perché il kernel lo confronta con il campo del frame, in network order.

`errno` (`<errno.h>`) contiene il codice dell'ultimo errore, `strerror(errno)` lo traduce in testo; va letto subito, perché la chiamata successiva può cambiarlo. Errore tipico: `AF_PACKET` richiede privilegi (`CAP_NET_RAW`). Provato da utente normale: `socket()` → -1, `errno` = `EPERM`, log `socket(eth1): Operation not permitted`. Per questo nella demo crouter si avvia come root nel namespace di r1.

### ioctl — indice e MAC dell'interfaccia

Servono l'**ifindex** (il numero con cui il kernel identifica l'interfaccia) e il MAC. `ioctl` (`<sys/ioctl.h>`) è una chiamata «tuttofare»: riceve fd, codice di richiesta e puntatore a una struct da riempire. La struct è `struct ifreq` (`<net/if.h>`): si scrive il nome in `ifr_name` e il kernel risponde in un'area comune che si legge come `ifr_ifindex` o `ifr_hwaddr`.

```c
    struct ifreq ifr;
    memset(&ifr, 0, sizeof ifr);
    snprintf(ifr.ifr_name, IFNAMSIZ, "%s", ifc->name);   /* nome interfaccia   */

    /* SIOCGIFINDEX: "get interface index" — dal nome ("eth1") ottiene
     * l'indice numerico che il kernel usa per identificare l'interfaccia. */
    if (ioctl(fd, SIOCGIFINDEX, &ifr) < 0) {
        LOG_ERR("SIOCGIFINDEX(%s): %s", ifc->name, strerror(errno));
        close(fd);
        return -1;
    }
    ifc->sys_ifindex = ifr.ifr_ifindex;
```

- `SIOCGIFINDEX` (`0x8933`, *Get InterFace INDEX*) riempie `ifr.ifr_ifindex`.
- `SIOCGIFHWADDR` (`0x8927`, *Get HardWare ADDRess*) scrive il MAC nei primi 6 byte di `ifr.ifr_hwaddr.sa_data`, copiati con `memcpy(ifc->mac, ifr.ifr_hwaddr.sa_data, 6);`.

Restituiscono 0 o -1. Errore tipico: nome sbagliato nel file di configurazione; provato con `"eth9"`: `ENODEV`, cioè `SIOCGIFINDEX(eth9): No such device`. Il `close(fd)` evita di lasciare il socket aperto.

### bind — una sola interfaccia

`bind` (`<sys/socket.h>`) associa il socket a un indirizzo; per `AF_PACKET` è una **`struct sockaddr_ll`** (*link layer*, `<linux/if_packet.h>`, 20 byte):

```c
    struct sockaddr_ll sll;
    memset(&sll, 0, sizeof sll);
    sll.sll_family   = AF_PACKET;
    sll.sll_protocol = htons(ETH_P_ALL);
    sll.sll_ifindex  = ifc->sys_ifindex;
    if (bind(fd, (struct sockaddr *)&sll, sizeof sll) < 0) {
```

`bind` accetta indirizzi di ogni famiglia tramite il tipo generico `struct sockaddr *`: si passa la struct specifica con un cast, più la sua dimensione. Senza `bind` il socket riceverebbe i frame di tutte le interfacce e `send` non saprebbe da dove trasmettere.

### Promiscua con setsockopt

Una scheda scarta i frame il cui MAC di destinazione non è il suo né broadcast; gli annunci RIP vanno al MAC multicast `01:00:5e:00:00:09`. La **modalità promiscua** fa consegnare tutto. `setsockopt` (`<sys/socket.h>`) riceve fd, livello, nome dell'opzione, puntatore al valore e dimensione:

```c
    struct packet_mreq mr;
    memset(&mr, 0, sizeof mr);
    mr.mr_ifindex = ifc->sys_ifindex;
    mr.mr_type    = PACKET_MR_PROMISC;
    if (setsockopt(fd, SOL_PACKET, PACKET_ADD_MEMBERSHIP, &mr, sizeof mr) < 0)
        LOG_WARN("PACKET_MR_PROMISC(%s): %s", ifc->name, strerror(errno));
```

`SOL_PACKET` (263) è il livello delle opzioni di `AF_PACKET`; `PACKET_ADD_MEMBERSHIP` (1) con `struct packet_mreq` aggiunge un'iscrizione all'interfaccia; `PACKET_MR_PROMISC` (1) dice che è promiscua. Si spegne da sola alla chiusura del socket. Se fallisce, solo un avviso. Il prezzo: arrivano anche frame per altri host, scartati da `netio_recv`.

Nella demo, alla fine di `netio_open` ogni interfaccia stampa `interfaccia eth1: ifindex=… mac=… ip=10.0.1.1/24 [rip]`, con i valori ottenuti dalle ioctl. L'avvio completo è in [capitolo 05](05-avvio-e-frame.md#netio_open%20—%20apertura%20di%20un'interfaccia).

### recvfrom e send

`recvfrom` (`<sys/socket.h>`) riceve fd, buffer, dimensione, flag, una struct in cui il kernel scrive **da dove** arriva il frame e un puntatore alla sua dimensione; restituisce i byte letti o -1. In `netio_recv`:

```c
        ssize_t n = recvfrom(ifc->fd, buf, sz, MSG_DONTWAIT,
                             (struct sockaddr *)&from, &fl);
        if (n < 0) {
            if (errno == EINTR)          /* interrotta da un segnale: riprova  */
                continue;
            /* EAGAIN/EWOULDBLOCK = "niente da leggere ora": non è un errore,
             * torniamo 0. Ogni altro errno è anomalo e va segnalato. */
            if (errno != EAGAIN && errno != EWOULDBLOCK)
                LOG_WARN("recvfrom(%s): %s", ifc->name, strerror(errno));
            return 0;
        }
```

- **`MSG_DONTWAIT`** (`0x40`): lettura **non bloccante**. Se la coda è vuota torna subito -1 con `errno` = `EAGAIN` (su Linux uguale a `EWOULDBLOCK`): per crouter vuol dire «niente», e restituisce 0.
- **`EINTR`**: interrotta da un segnale prima di leggere; si riprova.

Poi si guarda `from.sll_pkttype`, il tipo di frame:

| costante | valore | significato | crouter |
|----------|-------:|-------------|---------|
| `PACKET_HOST` | 0 | per il nostro MAC | tiene |
| `PACKET_BROADCAST` | 1 | broadcast (es. ARP request) | tiene |
| `PACKET_MULTICAST` | 2 | multicast (annunci RIP) | tiene |
| `PACKET_OTHERHOST` | 3 | per un altro MAC, visto in promiscua | scarta |
| `PACKET_OUTGOING` | 4 | un frame che **noi** abbiamo trasmesso, riflesso | scarta |

Senza il filtro `PACKET_OUTGOING`, ogni frame inoltrato tornerebbe in ingresso e verrebbe riprocessato.

`send(ifc->fd, frame, len, 0)` in `netio_send` trasmette il frame così com'è (il socket è già legato con `bind`) e restituisce i byte inviati o -1. Il kernel non corregge nulla: un header sbagliato esce sbagliato.

---

## select

crouter ha un socket per interfaccia e deve far scorrere i timer di ARP e RIP. Una `recvfrom` bloccante su `eth1` lo fermerebbe lì mentre arrivano frame su `eth2`; leggere a vuoto in continuazione brucerebbe il 100% della CPU. **[`select()`](02-c-per-reti.md#select)** (`<sys/select.h>`) dice al kernel: «addormentami finché almeno uno di questi fd ha dati, oppure finché passa questo tempo».

Gli strumenti:
- **`fd_set`**: insieme di fd fatto come mappa di bit, al massimo `FD_SETSIZE` = 1024 fd (crouter ne usa al più `MAX_IFACES` = 8);
- **`FD_ZERO(&s)`** svuota, **`FD_SET(fd, &s)`** aggiunge, **`FD_ISSET(fd, &s)`** dopo `select` dice se `fd` è pronto;
- **`struct timeval`**: `{ secondi, microsecondi }`.

`select(nfds, &lettura, &scrittura, &eccezioni, &timeout)` restituisce il numero di fd pronti, **0** al timeout, **-1** su errore. `nfds` non è il numero di fd ma **il fd più alto + 1** (il kernel controlla i bit da 0 a `nfds - 1`). Gli insiemi non usati sono `NULL`. In `main` di [`main.c`](../src/main.c):

```c
        fd_set rfds;
        FD_ZERO(&rfds);
        int maxfd = -1;
        for (int i = 0; i < rt.n_ifaces; i++) {
            FD_SET(rt.ifaces[i].fd, &rfds);
            if (rt.ifaces[i].fd > maxfd)
                maxfd = rt.ifaces[i].fd;
        }
        /* Timeout di 500 ms: se non arriva nulla, select ritorna comunque e
         * andiamo lo stesso a far girare i timer sotto. */
        struct timeval tv = { 0, 500 * 1000 };
        int rc = select(maxfd + 1, &rfds, NULL, NULL, &tv);
        if (rc < 0 && errno != EINTR) {      /* errore vero (non un segnale) */
            LOG_ERR("select: %s", strerror(errno));
            break;
        }
        /* Se ci sono socket pronti, li svuotiamo tutti (netio_recv è non
         * bloccante e torna 0 quando l'interfaccia non ha altro). */
        if (rc > 0)
            for (int i = 0; i < rt.n_ifaces; i++)
                if (FD_ISSET(rt.ifaces[i].fd, &rfds)) {
                    ssize_t n;
                    while ((n = netio_recv(&rt.ifaces[i], frame, sizeof frame)) > 0)
                        handle_frame(&rt, i, frame, (size_t)n);
                }

        /* Timer: ritrasmissioni/scadenze ARP e macchina a stati RIP. */
        arp_tick(&rt, mono_now());
        ripd_tick(&rt);
```

Quattro osservazioni:

1. **`rfds` e `tv` si ricostruiscono a ogni giro** (sono dichiarati dentro il `while (!g_stop)`). `select` modifica l'insieme, lasciandoci solo i fd pronti, e su Linux scrive in `tv` il tempo residuo.
2. **Il timeout di 500 ms è il battito dei timer.** Anche a rete muta, almeno due volte al secondo si arriva a `arp_tick` e `ripd_tick`: partono gli annunci RIP periodici, scadono le rotte.
3. **`select` e `MSG_DONTWAIT` lavorano in coppia.** `select` dice «c'è almeno un frame»; il `while` su `netio_recv` li legge tutti finché la coda è vuota (ritorno 0). Con una lettura bloccante l'ultima chiamata si fermerebbe ad aspettare, e i timer con lei.
4. **`EINTR` non è un errore.** Se arriva Ctrl-C durante l'attesa, `select` torna -1 con `EINTR` (su Linux `select` non riparte mai da sola dopo un segnale). Il ciclo ricomincia, vede `g_stop` = 1 ed esce in modo pulito, con il dump finale della RIB.

Un processo, un thread: niente accessi concorrenti alle tabelle, niente lock. Il ciclo intero è descritto in [capitolo 05](05-avvio-e-frame.md#Il%20ciclo%20degli%20eventi).

---

## Tabella riassuntiva — header → cosa fornisce → dove lo usa crouter

| header | cosa fornisce | dove lo usa crouter |
|--------|---------------|---------------------|
| `<stdint.h>` | `uint8_t`, `uint16_t`, `uint32_t` | struct di [`common.h`](../src/common.h), ovunque |
| `<stdbool.h>` | `bool`, `true`, `false` | `common.h`, `rib.h`, `handle_frame` |
| `<string.h>` | `memcpy`, `memset`, `memcmp`, `strerror`, `strcmp`, `strtok`, `strchr` | `arp.c`, `icmp.c`, `netio.c`, `config.c`, `main.c` |
| `<stdio.h>` | `snprintf`, `printf`, `fopen`, `fgets`, `sscanf` | `mac_str`, `config.c`, `log.c`, `rib.c` |
| `<arpa/inet.h>` | `htons`/`ntohs`/`htonl`/`ntohl`, `inet_pton`, `inet_ntop` | `common.h` e quindi tutti; `parse_cidr` |
| `<netinet/in.h>` | `struct in_addr`, `IPPROTO_ICMP` (1), `IPPROTO_UDP` (17), `INET_ADDRSTRLEN` (16), `IN_MULTICAST` | `ip_str`, `handle_frame`, `icmp_send_error`, `parse_cidr` |
| `<net/if.h>` | `IF_NAMESIZE`/`IFNAMSIZ` (16), `struct ifreq` | `struct iface`, `netio_open` |
| `<time.h>` | `clock_gettime`, `CLOCK_MONOTONIC`, `time` | `mono_now`, seme in `main` |
| `<sys/socket.h>` | `socket`, `bind`, `send`, `recvfrom`, `setsockopt`, `AF_PACKET`, `SOCK_RAW`, `SOL_PACKET`, `MSG_DONTWAIT` | [`netio.c`](../src/netio.c) |
| `<linux/if_packet.h>` | `struct sockaddr_ll`, `struct packet_mreq`, `PACKET_*` | `netio_open`, `netio_recv` |
| `<net/ethernet.h>` | `ETH_P_ALL` | `netio_open` |
| `<sys/ioctl.h>` | `ioctl`, `SIOCGIFINDEX`, `SIOCGIFHWADDR` | `netio_open` |
| `<errno.h>` | `errno`, `EAGAIN`, `EWOULDBLOCK`, `EINTR` | `netio_recv`, event loop |
| `<unistd.h>` | `close`, `getpid`, `isatty` | `netio.c`, `main.c`, `log.c` |
| `<sys/select.h>` | `select`, `fd_set`, `FD_ZERO`/`FD_SET`/`FD_ISSET`, `struct timeval` | event loop in [`main.c`](../src/main.c) |
| `<signal.h>` | `signal`, `sig_atomic_t`, `SIGINT`/`SIGTERM`/`SIGUSR1` | `main.c` |
| `<stdarg.h>` | `va_list`, `va_start`, `va_end` | `log_msg` in [`log.c`](../src/log.c) |
| `<stdlib.h>` | `rand`, `srand` | jitter RIP in `ripd.c`, seme in `main` |
| nessuno (GCC) | `__builtin_popcount`, `__attribute__((packed))` | `process_entry`; struct di protocollo |

---

## Riepilogo

- Un frame è una fila di byte; in esadecimale 2 cifre = 1 byte, 1 cifra = 4 bit.
- `uint8_t`/`uint16_t`/`uint32_t` hanno la stessa dimensione dei campi reali; `int` no.
- Il frame sta in `uint8_t frame[2048]`; con `frame + ETH_HDR_LEN` si arriva agli header e con un cast gli si sovrappone la struct (`struct ipv4_hdr *`). Prima di ogni cast, un controllo di lunghezza.
- `__attribute__((packed))` vieta il padding: senza, `struct arp_pkt` passerebbe da 28 a 32 byte.
- In rete i campi multi-byte sono big-endian, su x86 little-endian: `htons`/`htonl` prima di scrivere, `ntohs`/`ntohl` dopo aver letto. Dimenticarle compila lo stesso, ma manda RIP alla porta 2050 o scarta ogni pacchetto IPv4.
- Gli operatori bit a bit estraggono campi (`>> 4`, `& 0x0F`, `& 0x1FFF`), costruiscono maschere (`~0u << (32-len)`, con `len == 0` a parte) e le validano (`m | (m-1)`).
- `static` rende privati tabelle e funzioni e fa durare le locali; le include guard evitano doppie definizioni; `LOG_INFO(...)` è una macro variadica; `volatile sig_atomic_t` collega handler e ciclo.
- `socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL))` dà frame completi; `ioctl` fornisce ifindex e MAC, `bind` lega all'interfaccia, `setsockopt` attiva la promiscua, `recvfrom` con `MSG_DONTWAIT` legge senza bloccare, `send` trasmette.
- `select` attende su tutti i socket con un timeout di 500 ms che fa avanzare i timer.

---

## Domande di autoverifica

1. Converti `0x0054` in decimale e 520 in esadecimale. Cosa rappresenta `0x0054` nell'esercizio?
2. Perché le struct di `common.h` usano `uint16_t` e non `int`?
3. Se `uh` è uno `struct udp_hdr *`, che differenza c'è fra `uh + 8` e `(uint8_t *)uh + 8`?
4. Che cosa succederebbe ad `arp_input` se `struct arp_pkt` non fosse `packed`?
5. Con e senza `htons`, quali byte scrive `uh->dport = htons(dport);` per 520, e quale porta vedrebbe FRR?
6. Perché `ip_is_ours` confronta due IP senza conversioni, mentre `process_entry` fa `ntohl` prima di `ph >= 0xE0000000u`?
7. Come si estraggono versione e IHL da `0x45`? Perché `prefix_to_mask` tratta `len == 0` a parte?
8. Perché `ip_str` usa quattro buffer `static` a rotazione?
9. Perché `SOCK_RAW` e non `SOCK_DGRAM`, e perché scartare i frame `PACKET_OUTGOING`?
10. Perché `rfds` e `tv` sono dentro il `while`, e perché serve `MSG_DONTWAIT` se `select` ha già detto che il socket è pronto?

---

## Risposte ragionate

**1.** `0x0054` = 5 × 16 + 4 = **84**. 520 = 2 × 256 + 8 → **`0x0208`**. Nell'esercizio `00 54` è `tot_len`: il datagramma è di 84 byte, 20 di header IP e 64 di ICMP.

**2.** Il campo nel pacchetto è esattamente 16 bit senza segno. `int` ha dimensione dipendente dalla piattaforma e ha il segno: la struct non combacerebbe con i byte e i valori alti diventerebbero negativi. `uint16_t` è garantito da `<stdint.h>`.

**3.** L'aritmetica dei puntatori avanza di elementi del tipo puntato: `uh + 8` avanza di 8 × 8 = 64 byte, `(uint8_t *)uh + 8` di 8 byte, cioè subito dopo l'header UDP, dove `ripd_input` trova l'header RIP.

**4.** Il compilatore metterebbe 2 byte di padding prima di `spa` (offset 16 invece di 14) e 2 prima di `tpa` (28 invece di 24); `sizeof` passerebbe a 32. Gli IP verrebbero letti dai byte sbagliati: cache ARP assurda, richieste per crouter non riconosciute, nessuna risposta ARP, pc1 senza gateway.

**5.** Con `htons`: `02 08`, cioè 520. Senza: la CPU little-endian scrive `08 02`, che chi riceve legge in big-endian come `0x0802` = **2050**. FRR non riceve gli annunci, e il compilatore non segnala nulla.

**6.** L'uguaglianza non dipende dall'ordine dei byte se entrambi i valori sono nello stesso ordine. Un confronto `>=` invece dipende da quale byte è il più significativo: su x86 un `uint32_t` in network order ha il primo ottetto nella parte *bassa* dell'intero, quindi il confronto con una costante host non avrebbe senso.

**7.** `0x45 >> 4` = 4, `0x45 & 0x0F` = 5 (header di 20 byte). Con `len == 0` si avrebbe `~0u << 32`, undefined behavior in C; su x86_64 in prova ha dato `0xffffffff`, cioè la rotta di default con maschera /32. Il codice restituisce 0 esplicitamente.

**8.** `ip_str` restituisce un puntatore al proprio buffer. Con più chiamate nella stessa `printf` (sorgente, destinazione, next hop in `forward_ip`) un buffer unico verrebbe sovrascritto prima della stampa. Con 4 buffer a turno, `i = (i + 1) & 3`, fino a 4 risultati restano validi insieme.

**9.** `SOCK_DGRAM` toglierebbe l'header Ethernet, mentre crouter deve leggere EtherType e MAC e costruire da sé i frame in uscita. Un socket `AF_PACKET` vede anche i frame che lui stesso trasmette (`PACKET_OUTGOING`): senza scartarli, crouter rielaborerebbe i propri pacchetti inoltrati e i propri annunci RIP.

**10.** `select` modifica l'insieme (restano solo i fd pronti) e su Linux anche `tv` (tempo residuo): senza ricostruirli si osserverebbero sempre meno socket con un timeout sempre più breve. `MSG_DONTWAIT` serve perché il `while` svuota **tutta** la coda: quando è vuota l'ultima `recvfrom` deve tornare subito con `EAGAIN`; se fosse bloccante il programma resterebbe fermo su quel socket, ignorando le altre interfacce e i timer.
