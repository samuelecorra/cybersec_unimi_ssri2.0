# Capitolo 07 — RIP e RIPv2 dalle fondamenta

[← Indice](README.md) · Prerequisiti: [capitolo 06](06-inoltro.md) · Tempo: ~120 min

> **Prima lettura (40 minuti):** [L'idea distance vector](#L'idea%20distance%20vector) → [Metrica e infinito](#Metrica%20e%20infinito) → [Da un annuncio alla tabella](#Da%20un%20annuncio%20alla%20tabella%20—%20un%20aggiornamento%20reale) → [Split horizon e poisoned reverse](#Split%20horizon%20e%20poisoned%20reverse) → [Percorsi a costo uguale](#Percorsi%20a%20costo%20uguale). Formato byte per byte, timer e guasto alla seconda lettura.
>
> **Esercizio lampo.** R4 annuncia a crouter `10.0.4.0/24` con metrica 3 (cioè 2 più l'`offset-list`), mentre crouter ha già la rotta via R2 a metrica 3. Che cosa fa `process_entry`? E se un secondo dopo R2 annunciasse la stessa rete con metrica 16?

> [!success] Soluzione
> Annuncio di R4: metrica 3 + 1 = 4, gateway diverso e non migliore di 3, quindi la rotta resta via R2. Annuncio di R2 con 16: stesso gateway e metrica infinita, quindi parte la cancellazione: metrica 16, `garbage_at` impostato e triggered update. Da quel momento il lookup ignora la rotta, finché il prossimo annuncio di R4 (metrica 4 < 16) non la sostituisce.

RIP sta per **Routing Information Protocol**. È il protocollo con cui crouter scopre da solo che la LAN di pc2 esiste e da che parte si trova. Partiamo dal perché serve, poi vediamo l'algoritmo, il formato dei messaggi, i timer e le difese contro i cicli. Per ogni concetto seguiamo un annuncio **reale** catturato nella demo.

---

## Perché i router si scambiano rotte

Appena avviato, crouter conosce solo le sue tre reti connesse ([capitolo 05](05-avvio-e-frame.md#Le%20rotte%20iniziali)). Di `10.0.4.0/24` non sa nulla: un ping verso pc2 riceverebbe `Destination Net Unreachable`.

Ci sono due soluzioni:

1. **Rotte statiche**: le scrivi a mano ([`conf/r1_static.conf`](../conf/r1_static.conf)). Funziona, ma va fatto su **ogni** router e in **entrambe** le direzioni. Se un link si rompe, nessuno se ne accorge. Lo abbiamo verificato il 7/12/2026: con la configurazione statica il ping fallisce al 100% finché non si aggiungono a mano le rotte di ritorno su R2 e R3 (audit P5).
2. **Routing dinamico**: i router si raccontano a vicenda che cosa sanno raggiungere e costruiscono le tabelle da soli, adattandosi ai guasti. RIP è il protocollo dinamico più semplice.

## L'idea distance vector

RIP appartiene alla famiglia **distance vector**. L'idea si spiega con un'analogia. Ogni router tiene un elenco «destinazione → distanza → da chi passo». Periodicamente lo legge ad alta voce ai **soli vicini diretti**. Chi ascolta ragiona così:

> «R2 dice che raggiunge la LAN B a distanza 2. R2 è a un passo da me. Quindi, passando per R2, io la raggiungo a distanza 2 + 1 = 3. È meglio di quello che sapevo? Allora me lo segno.»

Nessun router conosce la mappa completa della rete: ognuno conosce solo **distanza** e **direzione** (il vettore di distanze, da cui il nome). È l'algoritmo di Bellman‑Ford, eseguito in modo distribuito.

## Metrica e infinito

In RIP la distanza, chiamata **metrica**, è il numero di router da attraversare (*hop count*):

- **1** = rete collegata direttamente;
- da 2 a 15 = reti remote;
- **16 = infinito** = irraggiungibile.

Il tetto a 16 sembra basso, e infatti limita RIP a reti piccole. Serve però a fermare il **conteggio all'infinito**: in certe situazioni di guasto due router possono convincersi a vicenda di raggiungere una rete scomparsa passando l'uno per l'altro, aumentando la metrica di 1 a ogni scambio. Con il tetto a 16 il ciclo si interrompe in pochi scambi.

In crouter ([`rib.h`](../src/rib.h)): `#define RIP_INFINITY 16`.

---

## Il formato dei messaggi

RIP viaggia su **UDP porta 520**. La versione 2 (RFC 2453) usa come destinazione l'indirizzo multicast **`224.0.0.9`**, cioè «tutti i router RIPv2 su questo cavo». Ogni messaggio ha un header di 4 byte e fino a 25 voci da 20 byte ([`ripd.c`](../src/ripd.c)):

```c
struct rip_hdr {
    uint8_t  command;   /* 1 request, 2 response                            */
    uint8_t  version;   /* 2 per RIPv2                                       */
    uint16_t zero;      /* deve essere 0 (must be zero)                     */
} __attribute__((packed));

struct rip_entry {
    uint16_t af;        /* Address Family: 2 = IPv4 (0 = "tutta la tabella") */
    uint16_t tag;       /* Route Tag (per marcare rotte esterne; noi 0)     */
    uint32_t ip;        /* indirizzo della rete                             */
    uint32_t mask;      /* subnet mask (RIPv2)                              */
    uint32_t next_hop;  /* next-hop suggerito (0 = "usa me come next-hop")  */
    uint32_t metric;    /* metrica 1..16                                    */
} __attribute__((packed));
```

`mask` e `next_hop` sono le novità della versione 2: RIPv1 non trasportava la maschera e quindi non poteva gestire reti di dimensioni diverse come `/24` e `/30` insieme.

Due tipi di messaggio:

- **Request** (`command = 1`): «mandatemi la vostra tabella». La forma «tutta la tabella» è **una sola voce** con `af = 0` e metrica 16.
- **Response** (`command = 2`): «ecco le mie rotte». È sia la risposta a una Request sia l'annuncio periodico.

### Un Request reale, byte per byte

Cattura del 7/12/2026 su R2 `eth0`, decodificata da `tcpdump`:

```
10.0.12.2.520 > 224.0.0.9.520: [udp sum ok]
    RIPv2, Request, length: 24, routes: 1 or less
      AFI 0,         0.0.0.0/0 , tag 0x0000, metric: 16, next-hop: self
    0x0000:  0102 0000 0000 0000 0000 0000 0000 0000
    0x0010:  0000 0000 0000 0010
```

`01` command = Request, `02` version 2, `0000` zero; poi una voce tutta a zero tranne la metrica finale `0000 0010` = 16. È la stessa forma che costruisce crouter all'avvio in [`send_request`](../src/ripd.c#L184).

### Un Response di crouter, byte per byte

Risposta di crouter (`10.0.12.1`) a quella Request:

```
10.0.12.1.520 > 10.0.12.2.520: [udp sum ok]
    RIPv2, Response, length: 124, routes: 6 or less
      AFI IPv4,        10.0.1.0/24, tag 0x0000, metric: 1, next-hop: self
      AFI IPv4,       10.0.12.0/30, tag 0x0000, metric: 16, next-hop: self
      AFI IPv4,       10.0.14.0/30, tag 0x0000, metric: 1, next-hop: self
      AFI IPv4,        10.0.4.0/24, tag 0x0000, metric: 3, next-hop: self
      AFI IPv4,       10.0.23.0/30, tag 0x0000, metric: 16, next-hop: self
      AFI IPv4,       10.0.34.0/30, tag 0x0000, metric: 2, next-hop: self
    0x0000:  0202 0000 0002 0000 0a00 0100 ffff ff00
    0x0010:  0000 0000 0000 0001 ...
```

- `02 02 0000`: Response, versione 2.
- Prima voce: `0002` AFI IPv4, `0000` tag, `0a00 0100` = 10.0.1.0, `ffff ff00` = /24, `0000 0000` next hop «me stesso», `0000 0001` metrica 1.
- `length: 124` = 4 di header + 6 × 20.
- `[udp sum ok]`: è `tcpdump`, non il nostro codice, a confermare che il checksum UDP (con pseudo‑header) calcolato da crouter è giusto.
- La destinazione è unicast (`10.0.12.2`) perché è la risposta a una Request: crouter risponde direttamente a chi ha chiesto.

Le metriche 16 sono il **poisoned reverse**, spiegato più sotto. In questa esecuzione `10.0.4.0/24` era stata appresa via R4, per questo verso R2 viene annunciata con 3 e non con 16.

### Come crouter costruisce il pacchetto

crouter **non** usa un socket UDP del kernel: costruisce a mano l'intero frame Ethernet + IP + UDP + RIP in [`send_packet`](../src/ripd.c#L83) e lo spedisce sul socket raw. Scelte da saper motivare:

| Campo | Valore | Perché |
|---|---|---|
| MAC destinazione | `01:00:5e:00:00:09` (multicast) o MAC del richiedente | mappatura multicast IP→MAC: `01:00:5e` + 23 bit bassi di `224.0.0.9` |
| TOS | `0xC0` | marca il traffico come «controllo di rete» (stesso valore usato da FRR) |
| TTL | **1** per il multicast, 64 per l'unicast | gli annunci non devono uscire dal cavo: i vicini sono a un hop |
| porte UDP | sorgente 520, destinazione 520 (o la porta del richiedente) | RFC 2453 |
| checksum UDP | calcolato con [`udp_cksum`](../src/parse.c#L47) | include lo pseudo‑header IP |

---

## Da un annuncio alla tabella — un aggiornamento reale

Log di crouter all'avvio con `-v` (7/12/2026):

```
13:08:23.786 [INFO] RIP: request iniziale su eth2
...
13:08:23.786 [DBG ] ARP: appresa associazione 10.0.12.2 -> 02:00:00:02:00:00
13:08:23.786 [DBG ] RIP: response da 10.0.12.2 con 3 entry
13:08:23.786 [INFO] RIB: + 10.0.4.0/24 via 10.0.12.2 dev eth2 metrica 3 [R]
13:08:23.786 [INFO] RIB: + 10.0.23.0/30 via 10.0.12.2 dev eth2 metrica 2 [R]
13:08:23.786 [INFO] RIB: + 10.0.34.0/30 via 10.0.12.2 dev eth2 metrica 3 [R]
```

Il Response di R2 conteneva (dalla cattura `tcpdump` della stessa demo):

```
AFI IPv4,  10.0.4.0/24,  metric: 2
AFI IPv4, 10.0.23.0/30,  metric: 1
AFI IPv4, 10.0.34.0/30,  metric: 2
```

Seguiamo la prima voce dentro il codice.

**1. [`ripd_input`](../src/ripd.c#L323)** riceve il frame da `handle_frame` (UDP porta 520, destinazione `224.0.0.9`):

- ignora tutto se RIP è spento o se l'interfaccia non ha l'opzione `rip`;
- controlla che la lunghezza UDP sia coerente e che il payload sia `4 + n·20` byte;
- impara il MAC di R2 (`arp_learn`, prima riga di log);
- è un Response: controlla versione ≥ 2, porta sorgente 520, mittente nella rete di `eth2` (`10.0.12.0/30`) e mittente diverso da noi;
- chiama `process_entry` per ognuna delle 3 voci.

**2. [`process_entry`](../src/ripd.c#L222)**, voce `10.0.4.0/24 metric 2`:

```c
if (ntohs(re->af) != 2) return;                       /* solo IPv4            */
uint32_t metric_in = ntohl(re->metric);               /* 2                    */
if (metric_in < 1 || metric_in > RIP_INFINITY) return;
uint32_t maskh = ntohl(re->mask);                     /* 0xFFFFFF00           */
if (maskh != 0 && ((maskh | (maskh - 1)) != 0xFFFFFFFFu)) return;  /* contigua? sì */
uint8_t  plen   = (uint8_t)__builtin_popcount(maskh); /* 24                   */
uint32_t prefix = re->ip & re->mask;                  /* 10.0.4.0             */
... scarta 127/8 e da 224.0.0.0 in su ...
uint8_t metric = metric_in + 1 > 16 ? 16 : metric_in + 1;   /* 3              */
uint32_t nh = re->next_hop;                           /* 0 → usa il mittente  */
if (nh == 0 || …) nh = from;                          /* 10.0.12.2            */
struct rib_entry *e = rib_find(prefix, plen);         /* non c'è              */
if (!e) {
    if (metric < RIP_INFINITY) {
        rib_set(prefix, plen, nh, ifidx, metric, ORIG_RIP);   /* RIB: + …      */
        schedule_trigger();
    }
    return;
}
```

Il cuore dell'algoritmo è una riga: **metrica ricevuta + 1**. R2 dice 2, crouter scrive 3.

Il trucco `(m | (m-1)) == 0xFFFFFFFF` verifica che la maschera sia «contigua», cioè una fila di 1 seguita da una fila di 0. Per `0xFFFFFF00`: `m-1 = 0xFFFFFEFF`, e l'OR dà `0xFFFFFFFF`. Una maschera «bucata» come `0xFF00FF00` non lo darebbe. `__builtin_popcount` conta i bit a 1: 24.

**3.** Dalla parte di FRR, lo stesso meccanismo produce la rotta inversa. Su R2 (`show ip rip`, 7/12/2026):

```
     Network            Next Hop         Metric From            Tag Time
R(n) 10.0.1.0/24        10.0.12.1             2 10.0.12.1         0 02:45
R(n) 10.0.14.0/30       10.0.12.1             2 10.0.12.1         0 02:45
```

crouter annuncia `10.0.1.0/24` con metrica 1; R2 la installa con metrica 2 e next hop `10.0.12.1`. È la prova d'interoperabilità: un'implementazione indipendente e diffusa accetta i messaggi di crouter.

### Le regole di aggiornamento complete

Quando la rotta **esiste già**, `process_entry` distingue:

| Caso | Che cosa fa | Log |
|---|---|---|
| La rotta esistente è connessa o statica | ignora l'annuncio | — |
| Annuncio dallo **stesso** gateway, metrica < 16 | rinfresca `last_update` (azzera il timer di 180 s) | — |
| … con metrica uguale | nient'altro | — |
| … con metrica 16 | avvia la **cancellazione**: metrica 16, `garbage_at = ora`, triggered | `RIP: … irraggiungibile (annuncio di …)` |
| … con metrica diversa | la accetta: il gateway attuale è l'unica fonte | `RIP: metrica di … aggiornata x -> y` |
| Annuncio da un gateway **diverso** con metrica **migliore** | cambia percorso | `RIP: percorso migliore per … via …` |
| … con metrica uguale, ma la rotta attuale non si aggiorna da oltre 90 s | cambia percorso (euristica RFC 2453 §3.9.2) | idem |
| … con metrica uguale o peggiore e rotta fresca | tiene quella che ha | — |

La regola «dallo stesso gateway accetto anche un peggioramento» è fondamentale. Se R2 mi dice che la sua distanza è salita, la mia distanza passando per R2 è salita davvero: ignorarlo vorrebbe dire credere a un'informazione vecchia.

---

## Split horizon e poisoned reverse

Immagina che R2 perda la LAN B. Se crouter, nel frattempo, avesse annunciato a R2 «io raggiungo la LAN B a distanza 3», R2 potrebbe pensare: «allora ci passo tramite crouter, a distanza 4». Ma crouter ci arrivava proprio tramite R2. È un ciclo, l'inizio del conteggio all'infinito.

- **Split horizon**: non dire a un vicino le rotte per cui usi proprio lui.
- **Poisoned reverse**: diglielo, ma con metrica **16**. È un «da me non passare» esplicito, più robusto perché sovrascrive subito una eventuale informazione vecchia nel vicino.

crouter fa poisoned reverse in [`send_update`](../src/ripd.c#L132) con **una riga**:

```c
uint8_t metric = (e->ifidx == ifidx) ? RIP_INFINITY : e->metric;
```

«Se la rotta **esce** dall'interfaccia su cui sto annunciando, annunciala con 16.»

### Un dettaglio da non sbagliare — conta l'interfaccia di uscita

La condizione guarda l'**interfaccia di uscita** della rotta, non chi l'ha annunciata. Per questo anche la rete **connessa** `10.0.12.0/30`, che esce da `eth2`, viene annunciata con 16 proprio su `eth2`, come si vede nella cattura sopra. Nella demo definitiva ([`cattura/run1/03_rip_interop.txt`](../relazione/cattura/run1/03_rip_interop.txt)) le voci a 16 verso R2 sono quattro: `10.0.12.0/30` (connessa) e `10.0.4.0/24`, `10.0.23.0/30`, `10.0.34.0/30` (apprese via R2). La voce della connessa è innocua, perché R2 ha quella rete come connessa e non la sostituirà mai. La vecchia relazione diceva che le reti a 16 erano «esattamente quelle apprese da R2»: era inesatto (audit P2), e la relazione è stata corretta.

### FRR fa diversamente, e si vede

FRR usa per default lo **split horizon semplice**: omette le rotte invece di avvelenarle. Il Response di R2 verso crouter conteneva solo 3 voci (`10.0.4.0/24`, `10.0.23.0/30`, `10.0.34.0/30`) e **non** `10.0.1.0/24` né `10.0.14.0/30` (apprese da crouter), né `10.0.12.0/30` (connessa su quel cavo). Due implementazioni con due varianti della stessa regola continuano a capirsi: è un bel punto da mostrare all'orale.

---

## Annunci periodici e triggered

[`ripd_tick`](../src/ripd.c#L392) viene chiamata a ogni giro dell'event loop (almeno ogni 500 ms) e fa tre cose:

1. **Timer delle rotte** (sezione successiva).
2. **Triggered update**: quando una rotta cambia, `schedule_trigger` programma un annuncio fra 1 e 4 secondi (`1 + rand() % 4`). L'annuncio contiene **solo** le rotte con `changed = true`. Il ritardo casuale raggruppa più cambiamenti in un solo messaggio ed evita che tutti i router rispondano nello stesso istante. Log: `RIP: triggered update inviato`.
3. **Periodico**: ogni 25–35 secondi (`25 + rand() % 11`, cioè 30 ± 5) annuncia **tutta** la tabella su ogni interfaccia RIP, in multicast. Il primo parte 3–5 secondi dopo l'avvio.

Il **jitter** (casualità) evita la *sincronizzazione*: senza, router avviati insieme finirebbero per annunciare tutti nello stesso istante, a raffiche. Il seme `srand(time ^ pid)` in `main()` fa sì che due istanze avviate nello stesso secondo non producano la stessa sequenza.

## I timer — 180 e 120 secondi

Ogni rotta RIP ha due orologi, gestiti in `ripd_tick`:

```c
if (!e->garbage_at && now - e->last_update >= RIP_TIMEOUT) {      /* 180 s */
    e->metric     = RIP_INFINITY;
    e->garbage_at = now;
    e->changed    = true;
    schedule_trigger();
} else if (e->garbage_at && now - e->garbage_at >= RIP_GARBAGE) { /* 120 s */
    rib_delete(e);
}
```

- **Timeout (180 s)**: se il gateway non conferma la rotta per 180 s (sei annunci periodici persi), la rotta è considerata morta: metrica 16 e annuncio immediato.
- **Garbage collection (120 s)**: la rotta morta resta in tabella a metrica 16 per altri 120 s e viene annunciata così ai vicini, che possono propagare la notizia. Poi viene cancellata. Nel dump della RIB compare con `(gc)`.

Durante la fase di garbage collection `rib_lookup` la ignora (metrica ≥ 16), quindi il traffico verso quella rete riceve `Net Unreachable`.

**Limite da conoscere (audit P9):** crouter non controlla lo stato dei propri link. Se cadesse il cavo R1–R2, se ne accorgerebbe solo dopo **180 s** di silenzio. Per questo lo scenario di guasto della demo abbatte il link **R2–R3**: R2 (FRR, che vede il proprio link cadere) avvisa subito crouter con una metrica 16.

---

## Percorsi a costo uguale

Da R1 a `10.0.4.0/24` ci sono due strade. Con le configurazioni originali costavano entrambe 3:

```
R1 → R2 → R3 → LAN B      metrica 3
R1 → R4 → R3 → LAN B      metrica 3
```

All'avvio crouter manda le Request su `eth2` e `eth3`, e R2 e R4 rispondono quasi insieme. `process_entry` installa la **prima** risposta che arriva; alla seconda trova metrica uguale e rotta fresca, quindi tiene la prima. L'ordine di arrivo non è garantito: il 7/12/2026 mattina una volta ha vinto R4 e una volta R2. Le conseguenze (audit **P1**):

- il traceroute cambiava;
- nella cattura il poisoned reverse di `10.0.4.0/24` compariva su `eth2` oppure su `eth3`;
- lo scenario di guasto R2–R3 **non mostrava nulla** se crouter stava già usando R4 (osservato: 0% di perdita, nessun evento).

**Correzione applicata.** In [`conf/frr/r4/ripd.conf`](../conf/frr/r4/ripd.conf) R4 aggiunge 1 alla metrica di tutto ciò che annuncia, quindi il suo percorso diventa una vera **riserva**:

```
access-list ALL permit any
router rip
 ...
 offset-list ALL out 1
```

Ora la LAN B costa 3 via R2 e 4 via R4. Talvolta all'avvio arriva prima la risposta di R4: crouter installa la rotta via R4 a metrica 4 e, appena arriva quella di R2, applica la regola «gateway diverso, metrica migliore». Righe osservate in una prova preliminare del 7/12 alle 17:06, non conservata fra le catture finali (la stessa riga «era 4 via 10.0.14.2» compare però, al ripristino del link, in [`cattura/run1/crouter_log.txt`](../relazione/cattura/run1/crouter_log.txt)):

```
17:06:27.672 [INFO] RIB: + 10.0.4.0/24 via 10.0.14.2 dev eth3 metrica 4 [R]
17:06:27.672 [INFO] RIP: percorso migliore per 10.0.4.0/24 via 10.0.12.2 metrica 3 (era 4 via 10.0.14.2)
```

In due esecuzioni complete da zero di `test/demo.sh` il risultato finale è stato identico: rotta via R2 a metrica 3 e traceroute `10.0.1.1 → 10.0.12.2 → 10.0.23.2 → 10.0.4.100`. Lo script attende anche che **R3** abbia la rotta di ritorno via R2. Nei primi secondi, infatti, R3 può imparare la rotta di ritorno da R4, e in un traceroute lanciato troppo presto il terzo hop compare come `10.0.34.2` (osservato una volta). Resta a costo uguale solo `10.0.34.0/30`, il collegamento R4–R3, che non interessa la demo.

### Il guasto, con la configurazione definitiva

Estratto di [`relazione/cattura/run1/04_guasto.txt`](../relazione/cattura/run1/04_guasto.txt):

```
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
```

Lettura:

1. R2 perde il link verso R3 e manda subito un triggered update con metrica 16. crouter avvia la cancellazione (*stesso gateway, metrica 16*).
2. Finché la rotta è a 16, `rib_lookup` la ignora e crouter risponde ai ping di pc1 con **Destination Net Unreachable**: sono gli `+88 errors`.
3. crouter annuncia a sua volta la notizia (triggered).
4. Arriva l'annuncio **periodico** di R4: metrica 3 + 1 = 4 < 16, quindi *gateway diverso, metrica migliore*, e la strada cambia.

**Quanto dura?** R4 non ha subito alcun cambiamento per `10.0.4.0/24`, quindi non manda un triggered per quella rete: crouter deve aspettare il suo periodico, che arriva ogni 30 s circa. La durata dipende da quanto mancava a quell'annuncio. Valori misurati il 7/12/2026 (metodo nella [relazione §4.1](../relazione/relazione.md); serie in [`cattura/misure_guasto.txt`](../relazione/cattura/misure_guasto.txt)):

| Prova | Interruzione del traffico |
|---|---|
| `demo.sh` run1 / run2 | 18,2 s / 1,2 s |
| `misura_guasto.sh 8` (8 ripetizioni) | da 11,8 a 20,3 s |
| prove esplorative del mattino | fino a circa 28 s |

All'orale non va dato un numero fisso: «da circa 1 a circa 30 secondi, a seconda della fase del timer periodico del vicino».

---

## Riepilogo

- RIP è **distance vector**: ogni router annuncia ai vicini «rete, metrica»; chi riceve somma 1 e tiene il migliore.
- RIPv2: UDP 520, multicast `224.0.0.9`, maschera e next hop in ogni voce, metrica 1–15 e 16 = infinito.
- crouter: Request all'avvio; periodico ogni 25–35 s; triggered 1–4 s dopo un cambiamento; timeout 180 s e garbage 120 s.
- **Poisoned reverse** in una riga: metrica 16 sulle rotte che escono dall'interfaccia su cui si annuncia, connesse comprese.
- Con due percorsi a costo uguale vincerebbe il primo annuncio: l'`offset-list` su R4 rende R2 il percorso principale e R4 la riserva.

## Domande di autoverifica

1. R2 annuncia `10.0.4.0/24` con metrica 2. Quale metrica e quale next hop scrive crouter? In quale funzione?
2. Che cosa significa metrica 16 e perché proprio 16?
3. Perché nella cattura crouter annuncia `10.0.12.0/30` a 16 su `eth2`, anche se è una rotta connessa?
4. Qual è la differenza fra split horizon e poisoned reverse? Quale usa FRR e come si vede?
5. Che cosa succede a una rotta RIP se il suo gateway smette di parlare?
6. Perché il triggered update aspetta 1–4 s invece di partire subito?
7. Perché lo scenario di guasto abbatte R2–R3 e non R1–R2?
8. Perché, prima della correzione, il traceroute a volte passava da R4? E perché ora no?
9. Che cosa garantisce che RIP non sovrascriva una rotta statica?

## Risposte ragionate

1. Metrica 3 (2 + 1) e next hop `10.0.12.2`: il campo `next_hop` della voce è 0, quindi si usa il mittente `from`. Lo fa `process_entry`; la rotta nuova entra con `rib_set(..., ORIG_RIP)` e nel log compare `RIB: + 10.0.4.0/24 via 10.0.12.2 dev eth2 metrica 3 [R]`.
2. «Irraggiungibile». È un compromesso fissato dalla RFC: abbastanza grande per reti piccole (diametro fino a 15 hop) e abbastanza piccolo da fermare in fretta il conteggio all'infinito, che sale di 1 a ogni scambio.
3. Perché la condizione in `send_update` è `e->ifidx == ifidx`, cioè «la rotta esce da questa interfaccia», e la connessa `10.0.12.0/30` esce proprio da `eth2`. Non dipende da chi l'ha annunciata. È innocuo: R2 ha quella rete come connessa.
4. Lo split horizon **omette** le rotte verso il vicino da cui passano; il poisoned reverse le **annuncia con 16**. FRR usa per default lo split horizon semplice: il suo Response verso crouter ha 3 voci e omette `10.0.1.0/24`, `10.0.14.0/30` e `10.0.12.0/30`. crouter usa il poisoned reverse: nel suo Response verso R2 compaiono voci a metrica 16.
5. Dopo 180 s senza conferme `ripd_tick` la marca a 16, avvia la garbage collection e manda un triggered. Durante i 120 s successivi il lookup la ignora (`Net Unreachable`). Poi `rib_delete` la cancella. Se nel frattempo un altro vicino offre la rete a una metrica < 16, `process_entry` la riprende.
6. Per raggruppare più cambiamenti in un solo messaggio e per non sincronizzare i router. È la raccomandazione della RFC 2453 §3.10.1 contro le «tempeste» di aggiornamenti.
7. crouter non rileva la caduta dei propri link: se cadesse R1–R2 se ne accorgerebbe solo dopo 180 s. Abbattendo R2–R3, è FRR su R2 a notare subito la caduta e ad avvisare crouter con una metrica 16, e la riconvergenza si vede in decine di secondi.
8. Prima, R2 e R4 offrivano `10.0.4.0/24` alla stessa metrica 3 e crouter teneva la prima risposta arrivata, in un ordine non deterministico. Ora l'`offset-list` su R4 porta quel percorso a metrica 4: anche se la risposta di R4 arriva prima, quella di R2 (metrica 3) la sostituisce subito con la regola «gateway diverso, metrica migliore».
9. In `process_entry`, se esiste già una voce con lo stesso prefisso e `origin != ORIG_RIP`, la funzione esce senza toccarla. Le rotte connesse e statiche sono installate all'avvio, quindi ci sono sempre prima che arrivi qualunque annuncio.
