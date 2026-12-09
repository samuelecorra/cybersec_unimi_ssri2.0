# Capitolo 06 — Come il router decide e inoltra

I nomi delle porte e i MAC degli esempi di questo capitolo appartengono alla demo con namespace Linux (WSL o Lima). In IMUNES i link e gli IPv4 sono gli stessi, mentre R1 usa `eth0` verso pc1, `eth1` verso R2 ed `eth2` verso R4. Vedi [R1-crouter in IMUNES e WSL](r1-imunes-e-wsl.md).

[← Indice](README.md) · Prerequisiti: [capitolo 00](00-fondamenti-reti.md), [capitolo 05](05-avvio-e-frame.md) · Tempo: ~120 min · Prossimo capitolo [RIPv2 nel codice](07-rip-e-frr.md)

### **Indice del capitolo**

- [La tabella di routing](#La%20tabella%20di%20routing)
- [Tre origini delle rotte](#Tre%20origini%20delle%20rotte)
- [Longest prefix match](#Longest%20prefix%20match)
- [Esempio con due prefissi candidati](#Esempio%20con%20due%20prefissi%20candidati)
- [La distanza amministrativa — dove agisce davvero](#La%20distanza%20amministrativa%20%E2%80%94%20dove%20agisce%20davvero)
- [Perché un array e non un albero](#Perch%C3%A9%20un%20array%20e%20non%20un%20albero)
- [Il percorso di forward_ip](#Il%20percorso%20di%20forward_ip)
- [Scelta del next hop](#Scelta%20del%20next%20hop)
- [TTL e checksum incrementale](#TTL%20e%20checksum%20incrementale)
- [Il conto a mano sui byte veri](#Il%20conto%20a%20mano%20sui%20byte%20veri)
- [La riscrittura dei MAC](#La%20riscrittura%20dei%20MAC)
- [ARP — dal next hop al MAC](#ARP%20%E2%80%94%20dal%20next%20hop%20al%20MAC)
- [Da dove impara i MAC](#Da%20dove%20impara%20i%20MAC)
- [Esempio con la cache inizialmente vuota (reale)](#Esempio%20con%20la%20cache%20inizialmente%20vuota%20%28reale%29)
- [Se nessuno risponde](#Se%20nessuno%20risponde)
- [I messaggi ICMP](#I%20messaggi%20ICMP)
- [Echo Reply — il ping verso il router](#Echo%20Reply%20%E2%80%94%20il%20ping%20verso%20il%20router)
- [Errori — Time Exceeded, Net Unreachable, Port Unreachable](#Errori%20%E2%80%94%20Time%20Exceeded%2C%20Net%20Unreachable%2C%20Port%20Unreachable)
- [Riepilogo](#Riepilogo)
- [Domande di autoverifica](#Domande%20di%20autoverifica)
- [Risposte ragionate](#Risposte%20ragionate)

> **Prima lettura (40 minuti):** [Longest prefix match](#Longest%20prefix%20match) → [Il percorso di `forward_ip`](#Il%20percorso%20di%20forward_ip) → [Scelta del next hop](#Scelta%20del%20next%20hop) → [TTL e checksum incrementale](#TTL%20e%20checksum%20incrementale) → [ARP: dal next hop al MAC](#ARP%20—%20dal%20next%20hop%20al%20MAC). Distanza amministrativa e ICMP alla seconda lettura.
>
> **Esercizio lampo.** Pacchetto da pc1 per `10.0.4.100`. Con la tabella della demo, scrivi: la rotta scelta, il next hop, l'interfaccia di uscita, il MAC sorgente e il MAC di destinazione del frame in uscita, e la funzione che scrive ciascuno dei due MAC.

> [!success] Soluzione
> Rotta `10.0.4.0/24 via 10.0.12.2 dev eth2` (metrica 3, R); next hop `10.0.12.2` (R2); uscita `eth2`. MAC sorgente `02:00:00:01:00:02` (`eth2` di R1), scritto da `forward_ip` con `memcpy(eh->src, out->mac, 6)`. MAC di destinazione `02:00:00:02:00:00` (R2), scritto da `arp_output` dopo `arp_lookup`.

`handle_frame` ha stabilito che il pacchetto **non** è per noi e l'ha passato a `forward_ip`. Questa lezione spiega che cosa succede da lì in poi: come crouter sceglie la rotta, come trova il MAC del prossimo nodo e quando invece risponde con un errore ICMP. È il cuore del «router» nel titolo del progetto.

---

## La tabella di routing

La **tabella di routing**, chiamata RIB (*Routing Information Base*), è l'elenco delle reti che il router sa raggiungere. Per ogni rete dice **da quale interfaccia** uscire e **a chi** consegnare. In crouter è un array di 128 posti ([`rib.c`](../src/rib.c)):

```c
static struct rib_entry tab[RIB_MAX];   /* RIB_MAX = 128 */
```

Ogni voce è una `struct rib_entry` ([`rib.h`](../src/rib.h)):

```c
struct rib_entry {
    bool     in_use;      /* slot occupato?                                  */
    uint32_t prefix;      /* rete di destinazione, network order, mascherata */
    uint8_t  prefix_len;  /* lunghezza del prefisso (per l'LPM)              */
    uint32_t next_hop;    /* IP del prossimo hop; 0 = rete connessa          */
    int      ifidx;       /* interfaccia di uscita (indice in router.ifaces) */
    uint8_t  metric;      /* hop count RIP; 16 = infinito                    */
    uint8_t  origin;      /* ORIG_CONNECTED | ORIG_STATIC | ORIG_RIP         */
    time_t   last_update; /* ultimo aggiornamento (clock monotono) -> timeout */
    time_t   garbage_at;  /* 0 = viva; >0 = in cancellazione da quell'istante */
    bool     changed;     /* da annunciare nel prossimo triggered update     */
};
```

Gli ultimi tre campi servono a RIP ([capitolo 07](07-rip-e-frr.md)). Per l'inoltro contano `prefix`, `prefix_len`, `next_hop`, `ifidx` e `metric`.

La tabella reale dopo la convergenza (dump con `SIGUSR1`, 7/12/2026, percorso via R2):

```
================== RIB (tabella di routing) ==================
destinazione         next-hop        dev    met  org  eta'
10.0.1.0/24          -               eth1   1    C    -
10.0.12.0/30         -               eth2   1    C    -
10.0.14.0/30         -               eth3   1    C    -
10.0.4.0/24          10.0.12.2       eth2   3    R    14s
10.0.23.0/30         10.0.12.2       eth2   2    R    14s
10.0.34.0/30         10.0.14.2       eth3   2    R    10s
===============================================================
```

## Tre origini delle rotte

| Lettera | Origine | Da dove arriva | Next hop |
|---|---|---|---|
| `C` | **connessa** | dalla configurazione delle interfacce, all'avvio ([capitolo 05](05-avvio-e-frame.md#%2A%2A5.%20Le%20rotte%20iniziali%20e%20l%27avvio%20di%20RIP%2A%2A)) | `-` (0): la destinazione è sul cavo |
| `S` | **statica** | dalle righe `static … via …` della configurazione | il gateway scritto a mano |
| `R` | **RIP** | dagli annunci dei vicini ([capitolo 07](07-rip-e-frr.md)) | il vicino che l'ha annunciata |

Le funzioni che modificano la tabella sono due:

- [`rib_set(prefix, len, next_hop, ifidx, metric, origin)`](../src/rib.c#L74) inserisce una rotta nuova (log `RIB: +`) o aggiorna quella con lo **stesso** prefisso e la **stessa** lunghezza (log `RIB: ~`). Restituisce il puntatore alla voce, oppure `NULL` se la tabella è piena (log `RIB piena`). Cerca prima con `rib_find`, quindi **non possono esistere due voci con la stessa coppia (prefisso, lunghezza)**. Questo fatto diventerà importante fra poco.
- [`rib_delete(e)`](../src/rib.c#L110) libera lo slot (log `RIB: -`).

---

## Longest prefix match

Il pacchetto è diretto a un indirizzo, non a una rete. Bisogna capire quale rete lo contiene. Può capitare che più reti lo contengano: per esempio `10.0.4.0/24` e una ipotetica rotta di default `0.0.0.0/0` contengono entrambe `10.0.4.100`. La regola universale dei router IP è il **longest prefix match (LPM)**: **vince la rotta con il prefisso più lungo**, cioè la più specifica.

[`rib_lookup`](../src/rib.c#L30) scorre tutta la tabella:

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

- **Riceve**: l'indirizzo di destinazione, in network byte order.
- **Restituisce**: un puntatore alla voce migliore, oppure `NULL` se nessuna rotta contiene la destinazione.
- **Salta**: gli slot vuoti e le rotte a metrica 16 (in cancellazione RIP: esistono ancora in tabella ma non si usano per inoltrare).
- **Test di appartenenza**: `dst & maschera == prefisso`, lo stesso AND della [capitolo 00](00-fondamenti-reti.md#%2A%2A5.%20Le%20sottoreti,%20prefisso%20e%20maschera%2A%2A).

### Esempio con due prefissi candidati

> *Esempio illustrativo: la configurazione della demo non contiene rotte che si sovrappongono, quindi qui ne aggiungiamo una a mano.*

Supponiamo di aggiungere a `conf/r1.conf` una rotta statica «grossolana» verso tutto `10.0.0.0/8` via R4:

```
static 10.0.0.0/8 via 10.0.14.2
```

Pacchetto per `10.0.4.100`:

| Voce | `dst & maschera` | uguale al prefisso? | lunghezza |
|---|---|---|---|
| `10.0.1.0/24` | 10.0.4.0 | no | — |
| `10.0.4.0/24` (R) | 10.0.4.0 | **sì** | **24** |
| `10.0.0.0/8` (S) | 10.0.0.0 | **sì** | 8 |
| `10.0.12.0/30` | 10.0.4.100 & 255.255.255.252 = 10.0.4.100 | no | — |

Vince `10.0.4.0/24` via R2: è più specifica, anche se la statica è «più fidata». Un pacchetto per `10.0.99.1`, invece, è contenuto solo da `10.0.0.0/8` e quindi va verso R4. **La lunghezza del prefisso conta più dell'origine.**

## La distanza amministrativa — dove agisce davvero

Il codice contiene anche due criteri di spareggio a parità di lunghezza: la **distanza amministrativa** (tabella `dist[] = {0, 1, 120}` per connessa, statica, RIP, valori in stile Cisco) e poi la metrica. Qui c'è un punto sottile, da capire bene perché è una domanda trabocchetto possibile.

**Questi spareggi, in crouter, non scattano mai.** Due rotte della stessa lunghezza che contengono lo stesso indirizzo hanno per forza lo **stesso prefisso** (il prefisso è proprio `dst & maschera`). Ma `rib_set` garantisce una sola voce per coppia (prefisso, lunghezza). Quindi quando il confronto arriva al secondo criterio, `e` e `best` hanno lunghezze diverse e il primo criterio ha già deciso.

Allora dove si applica la regola «le connesse e le statiche battono RIP»? **Prima**, al momento dell'inserimento, in [`process_entry`](../src/ripd.c#L222):

```c
struct rib_entry *e = rib_find(prefix, plen);
...
if (e->origin != ORIG_RIP)
    return;   /* le rotte connesse/statiche vincono: RIP non le tocca    */
```

Quando un vicino annuncia una rete che crouter ha già come connessa o statica, l'annuncio viene ignorato. Il risultato pratico è identico a «distanza amministrativa minore vince», ma il meccanismo è **una sola voce per prefisso più un filtro all'ingresso**, non un confronto nel lookup.

> **Risposta pronta per l'orale.** «La distanza amministrativa è implementata nel filtro di `process_entry`: RIP non può sovrascrivere una rotta connessa o statica. Il confronto in `rib_lookup` è una generalizzazione difensiva che, con una voce per prefisso, non scatta mai. Lo terrei solo se un giorno permettessi più voci per lo stesso prefisso.» (Audit, problema P6.)

### Perché un array e non un albero

Il lookup è **lineare**: 128 confronti per pacchetto. Con le 6 rotte della demo è irrilevante. I router veri usano strutture ad albero (*trie*) per avere un costo proporzionale ai 32 bit dell'indirizzo invece che al numero di rotte. Per crouter è una possibile estensione, non un difetto: la scelta privilegia la leggibilità.

---

## Il percorso di forward_ip

[`forward_ip`](../src/forward.c#L16) riceve il router, l'interfaccia d'ingresso, il frame e la sua lunghezza. Il pacchetto è già stato validato da `ipv4_valid`. Non restituisce nulla: alla fine il pacchetto è stato trasmesso, accodato oppure scartato con un ICMP d'errore.

```c
if (ih->ttl <= 1) {                                       /* (1) TTL      */
    icmp_send_error(rt, in_ifidx, frame, len, ICMP_TIME_EXCEEDED, 0);
    return;
}
struct rib_entry *e = rib_lookup(ih->daddr);              /* (2) lookup   */
if (!e) {
    icmp_send_error(rt, in_ifidx, frame, len,
                    ICMP_DEST_UNREACH, ICMP_CODE_NET_UNREACH);
    return;
}
ipv4_ttl_dec(ih);                                         /* (3) TTL−1    */
struct iface *out = &rt->ifaces[e->ifidx];
uint32_t next_hop = e->next_hop ? e->next_hop : ih->daddr;/* (4) next hop */
struct eth_hdr *eh = (struct eth_hdr *)frame;
memcpy(eh->src, out->mac, 6);                             /* (5) MAC src  */
size_t flen = ETH_HDR_LEN + ntohs(ih->tot_len);           /* (6) lunghezza*/
arp_output(rt, e->ifidx, next_hop, frame, flen);          /* (7) MAC dst + invio */
```

Due dettagli sull'ordine:

- Il TTL si controlla **prima** del lookup: un pacchetto con TTL 1 riceve Time Exceeded anche se la destinazione non esiste in tabella.
- Il TTL si decrementa **dopo** il lookup: se non c'è rotta, l'errore ICMP cita il pacchetto così com'era arrivato.

Il frame viene modificato **in loco**, nello stesso buffer in cui è arrivato. Non si fanno copie, salvo nella coda ARP.

## Scelta del next hop

```c
uint32_t next_hop = e->next_hop ? e->next_hop : ih->daddr;
```

- Se la rotta ha un gateway (rotte `R` e `S`), il next hop è il gateway: per `10.0.4.100` è `10.0.12.2` (R2).
- Se la rotta è **connessa** (`next_hop == 0`), la destinazione è sul cavo e il next hop è la destinazione stessa: per la risposta diretta a `10.0.1.100` il next hop è `10.0.1.100` (pc1).

È esattamente ciò che stampa il log con `-v`:

```
inoltro 10.0.1.100 -> 10.0.4.100 via 10.0.12.2 dev eth2 ttl=63
inoltro 10.0.4.100 -> 10.0.1.100 via diretto dev eth1 ttl=61
```

## TTL e checksum incrementale

Decrementare il TTL cambia un byte dell'header, quindi il checksum va aggiornato. Si potrebbe anche ricalcolarlo sull’intera lunghezza dell’header indicata da IHL. La **RFC 1624** mostra però come aggiornarlo conoscendo solo il vecchio checksum e la parola di 16 bit che è cambiata:

> HC' = ~( ~HC + ~m + m' )

dove HC è il vecchio checksum, m la vecchia parola, m' la nuova, `~` il complemento a uno (inversione di tutti i bit), e le somme sono in aritmetica a complemento a uno (i riporti oltre il 16° bit si risommano in fondo).

Il TTL (byte 8) sta nella stessa parola di 16 bit del campo protocollo (byte 9): la parola è `TTL|proto`. Il codice ([`ipv4_ttl_dec`](../src/parse.c#L93)):

```c
uint16_t m = ((uint16_t)ih->ttl << 8) | ih->proto;   /* m  = TTL|proto (prima) */
ih->ttl--;
uint16_t m1 = ((uint16_t)ih->ttl << 8) | ih->proto;  /* m' = TTL|proto (dopo)  */

uint32_t sum = (uint16_t)~ntohs(ih->checksum);  /* ~HC in host order         */
sum += (uint16_t)~m;                            /* + ~m                       */
sum += m1;                                      /* + m'                       */
sum = (sum & 0xFFFF) + (sum >> 16);             /* ripiega i riporti...       */
sum = (sum & 0xFFFF) + (sum >> 16);             /* ...(due giri bastano)      */
ih->checksum = htons((uint16_t)~sum);           /* complementa e riscrivi     */
```

### Il conto a mano sui byte veri

Per lo stesso Echo Request del [capitolo 01](01-protocolli-e-sistema.md), la [cattura](../relazione/cattura/run1/02_pacchetto.txt) mostra `4001 2843` in ingresso e `3f01 2943` in uscita.

| Passaggio | Operazione | Risultato |
|---|---|---|
| Vecchio checksum complementato | `~0x2843` su 16 bit | `0xd7bc` |
| Vecchia parola complementata | `~0x4001` su 16 bit | `0xbffe` |
| Somma con la nuova parola TTL/protocollo | `0xd7bc + 0xbffe + 0x3f01` | `0x1d6bb` |
| Ripiegamento del riporto | `0xd6bb + 1` | `0xd6bc` |
| Complemento su 16 bit | `~0xd6bc` | `0x2943` |

Nei namespace il frame entra in `eth1` ed esce verso R2 da `eth2`. Il valore del checksum dipende dall’intero header del pacchetto misurato.

Ogni router decrementa il TTL, e per farlo il pacchetto deve avere un checksum valido all'arrivo (lo verifica `ipv4_valid`). Se il conto fosse sbagliato, R2 scarterebbe il pacchetto e il ping non funzionerebbe. Il fatto che funzioni è già una prova; `tcpdump -v` sul nodo successivo non segnala `bad cksum`.

## La riscrittura dei MAC

- **MAC sorgente**: diventa quello dell'interfaccia di **uscita** (`out->mac`), scritto da `forward_ip`.
- **MAC destinazione**: diventa quello del **next hop**, scritto da `arp_output` quando lo conosce.

Si scrivono in due momenti diversi perché il secondo potrebbe non essere ancora noto: è il caso della coda ARP.

**Il padding.** Ethernet impone frame di almeno 60 byte. Un pacchetto IP piccolo arriva quindi con byte di riempimento in coda. `flen = 14 + tot_len` fa ritrasmettere solo i byte utili: sul mezzo fisico l’eventuale padding dipende dal dispositivo di uscita. La cattura sulla veth può mostrare un frame più corto del minimo sul cavo.

---

## ARP — dal next hop al MAC

[`arp_output`](../src/arp.c#L179) riceve il frame già pronto (manca solo il MAC di destinazione), l'interfaccia di uscita e l'IP del next hop:

```c
if (arp_lookup(next_hop, mac)) {          /* caso veloce: MAC in cache */
    memcpy(((struct eth_hdr *)frame)->dst, mac, 6);
    netio_send(&rt->ifaces[ifidx], frame, len);
    return;
}
/* MAC ignoto: accoda il pacchetto e avvia la risoluzione */
...
memcpy(slot->frame, frame, len);          /* conserva una COPIA del frame */
if (!requested)                           /* una sola richiesta per IP   */
    send_request(rt, ifidx, next_hop);
```

Lo stato ARP ([`arp.c`](../src/arp.c)) è fatto di due tabelle statiche:

| Tabella | Dimensione | Contenuto | Scadenza |
|---|---|---|---|
| `cache[]` | 64 | IP → MAC, istante dell'ultimo avvistamento | 300 s (`ARP_CACHE_TTL`) |
| `pend[]` | 16 | frame interi in attesa, IP atteso, porta di uscita, tentativi | contatore per frame, limite 3 e intervallo di almeno un secondo del timer |

La cache è indicizzata solo per IPv4. La coda conserva la porta di uscita per ciascun frame. Alla prima accodatura crouter evita di ripetere una richiesta già pendente per lo stesso IP. I retry sono per slot, quindi più frame accodati per lo stesso IP possono provocare richieste ripetute.

### Da dove impara i MAC

- [`arp_input`](../src/arp.c#L137): dopo i controlli sul formato Ethernet/IPv4, impara la coppia del mittente (`spa → sha`) se l’IP sorgente è diverso da zero. Se il target di una richiesta coincide con l’IP dell’interfaccia di ingresso, risponde riscrivendo lo stesso frame (scambia mittente e destinatario, `oper = 2`). Se è una risposta, chiama `flush_pending` per spedire i pacchetti in coda.
- [`ripd_input`](../src/ripd.c#L323): può imparare l’associazione IP–MAC dal mittente sulla rete della porta, purché non sia un indirizzo proprio. Perciò il MAC di R2 può essere già disponibile al primo inoltro. Con cache vuota o scaduta entra in gioco la risoluzione ARP.

### Esempio con la cache inizialmente vuota (reale)

Il caso più pulito per vedere la coda: si riavvia crouter (cache vuota) e si fa partire un ping **da pc2 verso pc1**. Così pc1 non ha ancora parlato e crouter non conosce il suo MAC. Cattura reale su `r1/eth1` (7/12/2026):

```
02:00:00:01:00:01 > ff:ff:ff:ff:ff:ff, ethertype ARP, Request who-has 10.0.1.100 tell 10.0.1.1
02:00:00:0a:00:01 > 02:00:00:01:00:01, ethertype ARP, Reply 10.0.1.100 is-at 02:00:00:0a:00:01
02:00:00:01:00:01 > 02:00:00:0a:00:01, ethertype IPv4, 10.0.4.100 > 10.0.1.100: ICMP echo request
02:00:00:0a:00:01 > 02:00:00:01:00:01, ethertype IPv4, 10.0.1.100 > 10.0.4.100: ICMP echo reply
```

E nel log di crouter (`-v`):

```
inoltro 10.0.4.100 -> 10.0.1.100 via diretto dev eth1 ttl=61
ARP: who-has 10.0.1.100 su eth1
ARP: appresa associazione 10.0.1.100 -> 02:00:00:0a:00:01
ARP: inoltrato pacchetto in coda verso 10.0.1.100
```

Passo per passo:

1. `forward_ip` sceglie la rotta connessa `10.0.1.0/24`: next hop = `10.0.1.100`.
2. `arp_output` non trova `10.0.1.100` in cache: copia il frame in `pend[]` e trasmette un **who‑has** in broadcast.
3. pc1 risponde con un **is‑at**. `arp_input` impara la coppia e, poiché è una reply, chiama `flush_pending`.
4. `flush_pending` completa il MAC di destinazione del frame in coda e lo trasmette. Lo slot torna libero.

Il ping non perde neanche un pacchetto: l'attesa dura meno di un millisecondo.

### Se nessuno risponde

[`arp_tick`](../src/arp.c#L220), chiamata a ogni giro del ciclo, ritrasmette la richiesta dopo almeno 1 s. Dopo 3 tentativi scarta il pacchetto con `ARP: … non risolto dopo 3 tentativi, scarto`. Un router reale a quel punto manderebbe un ICMP **Host Unreachable** al mittente; crouter non lo fa ed è scritto nel commento (audit P11). Se la coda è piena (16 frame), il nuovo pacchetto è scartato con un `WARN`.

---

## I messaggi ICMP

### Echo Reply — il ping verso il router

[`icmp_input`](../src/icmp.c#L11) gestisce un Echo Request diretto a un IP di crouter. Verifica il checksum ICMP e poi costruisce la risposta **riscrivendo lo stesso frame**:

1. scambia i MAC sorgente e destinazione;
2. scambia gli IP, mette TTL 64, ricalcola il checksum IP da zero;
3. cambia il tipo da 8 a 0 e ricalcola il checksum ICMP;
4. trasmette sulla stessa interfaccia da cui è arrivato.

Il contenuto (identificatore, numero di sequenza, dati) resta identico, come vuole la RFC 792: è così che `ping` abbina risposta e richiesta. Nella demo: `ping 10.0.1.1` → `64 bytes from 10.0.1.1: icmp_seq=1 ttl=64`.

### Errori — Time Exceeded, Net Unreachable, Port Unreachable

[`icmp_send_error`](../src/icmp.c#L62) costruisce un messaggio **nuovo** in un buffer locale:

```
Ethernet: dst = MAC di chi ci ha mandato il pacchetto, src = nostro MAC d'ingresso
IP:       src = nostro IP d'ingresso, dst = sorgente originale, TTL 64, proto 1
ICMP:     tipo, codice, 4 byte a zero, poi CITAZIONE: header IP originale + 8 byte
```

| Situazione | Tipo / codice | Chi la chiama | Come la vedi |
|---|---|---|---|
| TTL ≤ 1 | 11 / 0 Time Exceeded | `forward_ip` | `ping -t1` → `Time to live exceeded`; `traceroute` → crouter al primo hop |
| nessuna rotta | 3 / 0 Net Unreachable | `forward_ip` | `ping 10.9.9.9` → `From 10.0.1.1 … Destination Net Unreachable` |
| UDP verso un nostro IP, porta ≠ 520 | 3 / 3 Port Unreachable | `handle_frame` | `traceroute 10.0.1.1` termina al primo hop |

Tutti e tre sono stati **osservati** il 7/12/2026.

**Quando NON rispondere** (RFC 1122 §3.2.2), all'inizio di `icmp_send_error`:

- frammenti diversi dal primo;
- sorgente non unicast: 0.0.0.0, broadcast o multicast;
- pacchetti che sono a loro volta errori ICMP. Rispondere a un errore con un errore potrebbe generare valanghe di messaggi fra due router.

**Una semplificazione da dichiarare** (audit P12). L'errore torna **all'indietro sullo stesso cavo**, al MAC di chi ci ha consegnato il pacchetto, senza consultare la tabella di routing. Funziona perché quel nodo, avendoci mandato il pacchetto, sa sicuramente come raggiungere la sorgente. Un router completo farebbe un lookup sulla sorgente come per qualsiasi altro pacchetto.

---

## Riepilogo

- La RIB è un array di 128 voci con una sola voce per coppia (prefisso, lunghezza). Le origini sono **C**, **S** e **R**.
- `rib_lookup` applica il **longest prefix match**. La precedenza connessa/statica su RIP è applicata in `process_entry`, all'ingresso degli annunci.
- `forward_ip`: TTL → lookup → TTL−1 con **checksum incrementale RFC 1624** → next hop → MAC sorgente → `arp_output`.
- `arp_output` trasmette subito se conosce il MAC; altrimenti **accoda il frame** e manda un who‑has. La risposta sblocca la coda.
- crouter genera Echo Reply, Time Exceeded, Net Unreachable e Port Unreachable, e sa quando **non** generarli.

## Domande di autoverifica

1. Pacchetto per `10.0.12.2`: quale rotta sceglie crouter e qual è il next hop?
2. Perché il checksum aumenta di `0x0100` quando il TTL diminuisce di 1?
3. Con la cache ARP vuota, il primo ping va perso? Che cosa lo trattiene e dove?
4. Se il next hop non risponde all'ARP, che cosa vede il mittente?
5. Una statica `10.0.4.0/24 via 10.0.14.2` e un annuncio RIP della stessa rete via R2: quale rotta usa crouter e quale riga di codice lo decide?
6. Perché crouter non risponde con un ICMP a un pacchetto con il checksum IP sbagliato?
7. Quale MAC di destinazione scrive crouter nel frame in uscita verso pc2? E verso pc1 nella risposta?
8. Perché si ritrasmettono `14 + tot_len` byte e non `len`?

## Risposte ragionate

1. La connessa `10.0.12.0/30` (dev `eth2`): `10.0.12.2 & 255.255.255.252 = 10.0.12.0`. Essendo connessa, `next_hop == 0`, quindi il next hop è la destinazione stessa, `10.0.12.2`.
2. Il TTL è il byte alto della parola `TTL|proto`: −1 sul TTL è −`0x0100` sulla parola. Il checksum è il complemento a uno della somma, quindi se la somma cala di `0x0100` il checksum cresce di `0x0100`. Nella cattura: `2843 → 2943`. In generale servono anche i riporti; la formula della RFC 1624 li gestisce.
3. No. `arp_output` copia il frame nella coda `pend[]` e invia un who‑has. Quando arriva la risposta, `arp_input` → `flush_pending` completa il frame e lo spedisce. Lo abbiamo osservato con il ping da pc2 a pc1 subito dopo il riavvio: 0% di perdita.
4. Niente: dopo 3 richieste a un secondo di distanza il pacchetto viene scartato (`non risolto dopo 3 tentativi`) e il mittente non riceve nessun ICMP. Vedrà solo un timeout. È un limite dichiarato: servirebbe un Host Unreachable.
5. La statica: viene installata all'avvio, prima di qualunque annuncio. Quando arriva l'annuncio RIP, `process_entry` trova una voce esistente con `origin != ORIG_RIP` e fa `return`. La riga decisiva è `if (e->origin != ORIG_RIP) return;` in `ripd.c`, non lo spareggio di `rib_lookup`.
6. Perché un header corrotto potrebbe avere anche l'indirizzo sorgente corrotto: risponderemmo a un host a caso. Le RFC chiedono di scartare in silenzio. Il controllo è in `ipv4_valid`, chiamata da `handle_frame` prima di ogni altra decisione.
7. Verso pc2, crouter non scrive il MAC di pc2 (che non è sul suo cavo) ma quello del **next hop** R2, `02:00:00:02:00:00`. Nella risposta verso pc1 la rotta è connessa, quindi scrive il MAC di pc1, `02:00:00:0a:00:01`. Entrambi sono visibili nelle catture.
8. `len` comprende l'eventuale padding Ethernet dei frame corti. `tot_len` è la lunghezza vera del pacchetto IP dichiarata nell'header (già verificata da `ipv4_valid`), quindi `14 + tot_len` sono esattamente i byte utili.


### **Ripercorri un frame senza guardare il codice**

Considera un ping da pc1 a pc2. La tabella indica R2 come prossimo salto, la cache ARP è vuota e il TTL in ingresso è 64. Prima disegna su un foglio due colonne, una per il pacchetto IPv4 e una per il frame Ethernet. Annota in ciascuna gli indirizzi in ingresso e in uscita. Poi spiega perché i primi ping possono aspettare ARP e in quale punto si conserva un frame in attesa.

> [!success] Soluzione
> Gli indirizzi IPv4 di origine e destinazione restano quelli di pc1 e pc2. Il TTL nel pacchetto inoltrato diventa 63 e cambia il checksum dell'header. Nel frame in uscita il MAC sorgente è quello dell'interfaccia di uscita di R1. Il MAC di destinazione sarà quello di R2. Se manca, il router chiede il MAC del prossimo salto e conserva una copia del frame nella coda ARP. Con la risposta ARP può completare il frame e inviarlo. Il prossimo salto si ricava dalla RIB prima della consultazione della cache ARP.

Ora cambia una sola condizione. Il TTL è 1. In quel caso il pacchetto non viene inoltrato sul percorso verso pc2. Il router prova a generare un ICMP Time Exceeded per il mittente. Spiega perché anche questo nuovo pacchetto ha bisogno di un percorso di ritorno.
