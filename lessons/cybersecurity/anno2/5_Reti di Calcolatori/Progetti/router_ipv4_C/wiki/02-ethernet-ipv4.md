# Lezione 2 — Ethernet e IPv4 a partire da un solo ping

[← Indice](README.md) · Prerequisiti: [lezione 1](01-ambiente.md) (sapere cos'è un namespace) · Tempo: ~75 min

In questa lezione seguiamo **un solo pacchetto**: il primo `ping` che pc1 manda a pc2. Introduciamo un concetto alla volta, solo quando serve per capire il passo successivo del viaggio. Alla fine saprai dire, per ogni tratto di cavo, quali campi del pacchetto cambiano e quali restano uguali. È una delle domande più probabili all'orale.

Tutte le uscite di terminale riportate qui sono **autentiche**, catturate il 7/12/2026 nella topologia della demo, salvo dove è scritto *[atteso]*.

---

## La topologia della demo

Prima di partire ci serve la mappa. Sono sei «macchine», ognuna un *network namespace* (vedi [lezione 1](01-ambiente.md#network-namespace-e-veth)), collegate da cavi virtuali:

```
            LAN A 10.0.1.0/24                                                       LAN B 10.0.4.0/24
  pc1 eth0 ──────────────── eth1 R1 eth2 ── 10.0.12.0/30 ── eth0 R2 eth1 ── 10.0.23.0/30 ── eth0 R3 eth1 ──────────── eth0 pc2
 10.0.1.100               10.0.1.1 (crouter) 10.0.12.1    10.0.12.2   10.0.23.1         10.0.23.2   10.0.4.1           10.0.4.100
                                  eth3 10.0.14.1                                              eth2 10.0.34.2
                                   └──── 10.0.14.0/30 ──── eth0 R4 eth1 ──── 10.0.34.0/30 ──────┘
                                                        10.0.14.2  10.0.34.1
```

| Nodo | Interfaccia | IP | MAC (fissato da [`topo.sh`](../test/topo.sh)) | Chi gestisce l'IP |
|---|---|---|---|---|
| pc1 | eth0 | 10.0.1.100/24 | 02:00:00:0a:00:01 | kernel di pc1 |
| R1 | eth1 | 10.0.1.1/24 | 02:00:00:01:00:01 | **crouter** ([`conf/r1.conf`](../conf/r1.conf)) |
| R1 | eth2 | 10.0.12.1/30 | 02:00:00:01:00:02 | **crouter** |
| R1 | eth3 | 10.0.14.1/30 | 02:00:00:01:00:03 | **crouter** |
| R2 | eth0 / eth1 | 10.0.12.2 / 10.0.23.1 | 02:00:00:02:00:00 / …:02:00:01 | kernel + FRR |
| R3 | eth0 / eth1 / eth2 | 10.0.23.2 / 10.0.4.1 / 10.0.34.2 | 02:00:00:03:00:00 / …:01 / …:02 | kernel + FRR |
| R4 | eth0 / eth1 | 10.0.14.2 / 10.0.34.1 | 02:00:00:04:00:00 / …:01 | kernel + FRR |
| pc2 | eth0 | 10.0.4.100/24 | 02:00:00:0b:00:01 | kernel di pc2 |

Lo schema dei MAC è `02:00:00:<nodo>:00:<interfaccia>`: `0a` è pc1, `0b` è pc2, `01` è R1 e così via. Il primo byte `02` significa «indirizzo amministrato localmente», cioè scelto da noi e non assegnato da un produttore.

> **Nota importante sul percorso.** Da R1 alla LAN B ci sono due strade: via R2 e via R4. Fino al 7/12/2026 le due strade avevano lo stesso costo e crouter sceglieva quella che **rispondeva per prima** all'avvio: l'ordine non era garantito (problema P1 dell'[audit](../note/AUDIT.md)). Ora R4 è configurato come percorso di **riserva** (`offset-list` in [`conf/frr/r4/ripd.conf`](../conf/frr/r4/ripd.conf)), quindi la LAN B costa 3 via R2 e 4 via R4 e il pacchetto passa sempre **via R2**. Lo hanno confermato due esecuzioni complete da zero di `test/demo.sh`. Le catture di questa lezione sono state fatte la mattina del 7/12, quando il percorso era casualmente via R2. Le catture finali della demo, con valori diversi di `id` e checksum ma la stessa struttura, sono in [`relazione/cattura/run1/02_pacchetto.txt`](../relazione/cattura/run1/02_pacchetto.txt).

---

## La situazione di partenza

Sei dentro pc1 e scrivi:

```sh
ip netns exec pc1 ping -c 1 10.0.4.100
```

`ping` chiede al kernel di pc1 di spedire un messaggio **ICMP Echo Request** (lo definiamo più avanti) all'indirizzo `10.0.4.100` e aspetta un **Echo Reply**. Che cosa deve sapere pc1 per far uscire questo messaggio dal suo cavo?

---

## Indirizzi IP, subnet e prefissi

Un **indirizzo IPv4** è un numero di 32 bit, scritto come quattro numeri da 0 a 255 separati da punti: `10.0.4.100`. Identifica un'interfaccia di rete a livello 3, cioè «in tutta Internet», non solo nella stanza.

Gli indirizzi sono raggruppati in **reti** (o *subnet*). Una rete si scrive in notazione **CIDR**: `10.0.1.0/24`. Il numero dopo la barra è la **lunghezza del prefisso** e dice quanti bit iniziali sono comuni a tutti gli indirizzi della rete:

```
10.0.1.0/24   →  00001010.00000000.00000001 | xxxxxxxx
                 └────── 24 bit di rete ─────┘ └ 8 bit host ┘
```

Tutti gli indirizzi da `10.0.1.0` a `10.0.1.255` stanno in questa rete. La **maschera** (*subnet mask*) è lo stesso concetto scritto come indirizzo: 24 bit a 1 e il resto a 0, cioè `255.255.255.0`.

Per sapere se un indirizzo appartiene a una rete si fa un **AND bit a bit** con la maschera e si confronta il risultato con l'indirizzo di rete:

```
10.0.4.100 AND 255.255.255.0 = 10.0.4.0   ≠ 10.0.1.0  → NON è nella LAN di pc1
10.0.1.1   AND 255.255.255.0 = 10.0.1.0   = 10.0.1.0  → è nella LAN di pc1
```

È esattamente l'operazione che crouter fa nel codice, per esempio in [`rib_lookup`](../src/rib.c): `(dst & prefix_to_mask(e->prefix_len)) != e->prefix`.

I link fra router usano `/30`: 30 bit di rete e 2 di host, quindi 4 indirizzi, di cui 2 utilizzabili (in `10.0.12.0/30` sono `.1` per R1 e `.2` per R2; `.0` è la rete e `.3` il broadcast). È il minimo per un collegamento punto‑punto.

### Gateway e next hop

pc1 ha due rotte (output reale):

```
$ ip netns exec pc1 ip route
default via 10.0.1.1 dev eth0
10.0.1.0/24 dev eth0 proto kernel scope link src 10.0.1.100
```

La seconda riga dice: «la rete `10.0.1.0/24` è attaccata direttamente al mio `eth0`». La prima dice: «per tutto il resto, consegna a `10.0.1.1`». Quell'indirizzo è il **default gateway** di pc1, e cioè **crouter**.

Il **next hop** è «il prossimo nodo a cui consegno fisicamente il pacchetto». Per pc1, che spedisce a `10.0.4.100`, il next hop è `10.0.1.1`. Attenzione: il pacchetto IP continua ad avere come destinazione `10.0.4.100`. Il next hop decide solo **a chi lo passo adesso**, non dove deve arrivare.

---

## ARP: chi ha questo IP?

Per consegnare fisicamente qualcosa a `10.0.1.1` sul cavo, pc1 non può usare l'indirizzo IP: sul cavo Ethernet i dispositivi si riconoscono con l'indirizzo **MAC** (6 byte, per esempio `02:00:00:01:00:01`). Serve una traduzione IP → MAC.

Questa traduzione la fa **ARP** (*Address Resolution Protocol*). pc1 grida a tutta la LAN, cioè in **broadcast** con MAC destinazione `ff:ff:ff:ff:ff:ff`: «chi ha 10.0.1.1? Lo dica a 10.0.1.100». Solo il titolare risponde con il proprio MAC. La risposta finisce nella **cache ARP** di pc1, così la domanda non va ripetuta a ogni pacchetto:

```
$ ip netns exec pc1 ip neigh
10.0.1.1 dev eth0 lladdr 02:00:00:01:00:01 REACHABLE
```

Questo MAC, `02:00:00:01:00:01`, è quello di `eth1` di R1. Chi ha risposto alla domanda ARP? **crouter**, non il kernel di R1, che su quell'interfaccia non ha nessun IP. Lo si vede nel log di crouter avviato con `-v`:

```
12:59:48.609 [DBG ] ARP: appresa associazione 10.0.1.100 -> 02:00:00:0a:00:01
12:59:48.609 [DBG ] ARP: rispondo a 10.0.1.100 (10.0.1.1 is-at 02:00:00:01:00:01)
```

La prima riga mostra un dettaglio furbo: dalla domanda di pc1, crouter **impara** anche il MAC di pc1 (il mittente della domanda). Il codice è in [`arp_input`](../src/arp.c), ed è spiegato nella [lezione 5](05-inoltro.md#arp-dal-next-hop-al-mac).

---

## Il frame Ethernet

Ora pc1 può costruire il **frame**, l'unità di trasmissione di livello 2 (*collegamento*). Un frame Ethernet II ha un header di 14 byte seguito dai dati:

```
 0                6                12      14
 ┌────────────────┬────────────────┬───────┬──────────────────────────┐
 │ MAC destinaz.  │ MAC sorgente   │ Ether │ dati (qui: pacchetto IP) │
 │    6 byte      │    6 byte      │ Type  │                          │
 └────────────────┴────────────────┴───────┴──────────────────────────┘
```

L'**EtherType** dice che cosa c'è dentro: `0x0800` è IPv4, `0x0806` è ARP. In crouter questa struttura è `struct eth_hdr` in [`common.h`](../src/common.h), e la decisione «ARP o IPv4?» è il primo passo di [`handle_frame`](../src/main.c).

Il frame del nostro ping, catturato **sul cavo pc1–R1** (lato R1, interfaccia `eth1`):

```
02:00:00:0a:00:01 > 02:00:00:01:00:01, ethertype IPv4 (0x0800), length 98:
  (tos 0x0, ttl 64, id 13570, offset 0, flags [DF], proto ICMP (1), length 84)
  10.0.1.100 > 10.0.4.100: ICMP echo request, id 30474, seq 1, length 64
```

Leggiamolo:

- `02:00:00:0a:00:01 > 02:00:00:01:00:01`: MAC di pc1 → MAC di R1 `eth1`. Il frame è indirizzato **al next hop**, non a pc2;
- `ethertype IPv4 (0x0800)`: dentro c'è un pacchetto IPv4;
- `length 98`: 14 byte di Ethernet + 84 di IP.

> **Frame e pacchetto.** Il *frame* è la busta di livello 2 e vale solo su un cavo. Il *pacchetto* (o datagramma) IP è la lettera di livello 3 dentro la busta e viaggia da pc1 a pc2. A ogni router la busta viene buttata e se ne fa una nuova; la lettera resta la stessa, salvo pochi campi.

---

## L'header IPv4

Dentro il frame c'è il **pacchetto IPv4**, con un header di 20 byte (senza opzioni). Ecco i byte reali del nostro ping, letti in esadecimale con `tcpdump -x` su `r1/eth1`:

```
4500 0054 56dc 4000 4001 ca05 0a00 0164 0a00 0464
```

| Byte | Valore | Campo | Significato |
|---|---|---|---|
| 0 | `45` | versione + IHL | versione **4**, header lungo **5** parole da 4 byte = 20 byte |
| 1 | `00` | TOS | priorità normale |
| 2–3 | `0054` | lunghezza totale | 0x54 = **84** byte (20 di IP + 64 di ICMP) |
| 4–5 | `56dc` | identificativo | serve alla frammentazione |
| 6–7 | `4000` | flag + offset | flag **DF** (*Don't Fragment*), offset 0 |
| 8 | `40` | **TTL** | 0x40 = **64** |
| 9 | `01` | protocollo | **1 = ICMP** |
| 10–11 | `ca05` | **checksum** | controllo dell'header |
| 12–15 | `0a00 0164` | sorgente | 10.0.1.100 |
| 16–19 | `0a00 0464` | destinazione | 10.0.4.100 |

In C questa stessa struttura è `struct ipv4_hdr` in [`common.h`](../src/common.h). Come si leggono i campi a più byte senza sbagliare l'ordine è l'argomento della [lezione 3](03-c-per-reti.md#byte-order).

### TTL

Il **TTL** (*Time To Live*) è un contatore. Ogni router che inoltra il pacchetto lo diminuisce di 1. Se un router riceve un pacchetto con TTL 1, non può inoltrarlo (arriverebbe a 0): lo scarta e avvisa il mittente con un messaggio **ICMP Time Exceeded**. Serve a impedire che un pacchetto giri per sempre se c'è un ciclo nelle rotte.

### Checksum

Il **checksum** è un numero di controllo calcolato su tutti i byte dell'header (algoritmo «Internet checksum», RFC 1071: somma a parole di 16 bit in complemento a uno, poi negata). Chi riceve rifà il calcolo: se il risultato non torna, l'header è stato corrotto e il pacchetto si scarta. **Poiché il TTL fa parte dell'header, ogni router che cambia il TTL deve anche aggiornare il checksum.** In crouter la verifica è in [`ipv4_valid`](../src/parse.c) e l'aggiornamento in [`ipv4_ttl_dec`](../src/parse.c) ([lezione 5](05-inoltro.md#ttl-e-checksum-incrementale)).

---

## ICMP: il contenuto del ping

Dentro il pacchetto IP (protocollo 1) c'è un messaggio **ICMP** (*Internet Control Message Protocol*). Ha un header di 8 byte: tipo, codice, checksum e 4 byte che dipendono dal tipo. I tipi che incontrerai:

| Tipo | Nome | Chi lo genera nella demo |
|---|---|---|
| 8 | Echo Request | `ping` |
| 0 | Echo Reply | pc2, oppure crouter se fai ping a un suo IP |
| 11 | Time Exceeded | crouter quando TTL ≤ 1 (lo vede `traceroute`) |
| 3 | Destination Unreachable | crouter se non ha la rotta (codice 0) o la porta UDP è chiusa (codice 3) |

---

## Il viaggio, tratto per tratto

Ora possiamo seguire il pacchetto. Per ogni cavo indico la «busta» (MAC) e i campi IP che cambiano.

**Tratto 1: pc1 → R1** (rete `10.0.1.0/24`) — *[osservato su r1/eth1]*

```
MAC 02:00:00:0a:00:01 (pc1) → 02:00:00:01:00:01 (R1 eth1)   TTL 64   checksum 0xca05
IP  10.0.1.100 → 10.0.4.100                                   id 13570  DF
```

**Dentro crouter** succede, in ordine, quanto segue (dettagli nelle lezioni 4 e 5):

1. il frame arriva al socket di `eth1`; l'EtherType è IPv4;
2. l'header è valido (versione 4, lunghezze coerenti, checksum giusto);
3. `10.0.4.100` non è un IP di crouter → va **inoltrato**;
4. TTL 64 > 1 → si può inoltrare;
5. cerca nella tabella di routing: `10.0.4.0/24 via 10.0.12.2 dev eth2`;
6. TTL ← 63 e checksum aggiornato;
7. MAC sorgente ← MAC di `eth2`; MAC destinazione ← MAC di `10.0.12.2`, preso dalla cache ARP;
8. trasmette su `eth2`.

Il log di crouter con `-v` lo riassume in una riga:

```
12:59:48.621 [DBG ] inoltro 10.0.1.100 -> 10.0.4.100 via 10.0.12.2 dev eth2 ttl=63
```

**Tratto 2: R1 → R2** (rete `10.0.12.0/30`) — *[osservato su r1/eth2]*

```
MAC 02:00:00:01:00:02 (R1 eth2) → 02:00:00:02:00:00 (R2 eth0)   TTL 63   checksum 0xcb05
IP  10.0.1.100 → 10.0.4.100                                       id 13570  DF
```

**Tratto 3: R2 → R3** (rete `10.0.23.0/30`) — *[atteso]*: MAC `02:00:00:02:00:01 → 02:00:00:03:00:00`, TTL 62.

**Tratto 4: R3 → pc2** (rete `10.0.4.0/24`) — *[atteso]*: MAC `02:00:00:03:00:01 → 02:00:00:0b:00:01`, TTL 61.

La risposta di pc2 fa il percorso inverso. Arriva a pc1 con TTL 61, ed è esattamente il `ttl=61` che stampa il ping:

```
64 bytes from 10.0.4.100: icmp_seq=1 ttl=61 time=0.266 ms
```

pc2 l'ha spedita con TTL 64; R3, R2 e crouter l'hanno decrementata una volta ciascuno: 64 − 3 = 61.

### Che cosa cambia e che cosa resta

| Campo | Cambia a ogni hop? | Chi lo cambia | Perché |
|---|---|---|---|
| MAC destinazione | **sì** | ogni router | è il MAC del *prossimo* nodo sul cavo |
| MAC sorgente | **sì** | ogni router | è il MAC dell'interfaccia da cui il router trasmette |
| TTL | **sì**, −1 | ogni router | anti‑loop |
| Checksum IP | **sì** | ogni router | dipende dal TTL |
| IP sorgente / destinazione | no | — | identificano i due estremi della comunicazione |
| Identificativo, flag DF, lunghezza | no | — | crouter non frammenta e non tocca il contenuto |
| Messaggio ICMP (tipo, id, seq, dati) | no | — | il router non guarda dentro il payload |

> **In una frase per l'orale.** «Il router riscrive la busta di livello 2 (entrambi i MAC) e tocca solo due campi dell'header IP: decrementa il TTL e di conseguenza aggiorna il checksum. Gli indirizzi IP restano quelli dei due estremi.»

---

## Quando il TTL scade: un esempio reale

Se pc1 spedisce un ping con TTL 1 (`ping -t 1`), crouter non può inoltrarlo e risponde con un Time Exceeded. Cattura reale su `r1/eth1`:

```
02:00:00:0a:00:01 > 02:00:00:01:00:01 … (ttl 1, id 14409, … proto ICMP (1), length 84)
    10.0.1.100 > 10.0.4.100: ICMP echo request, id 45043, seq 1, length 64
02:00:00:01:00:01 > 02:00:00:0a:00:01 … (ttl 64, id 1, … proto ICMP (1), length 56)
    10.0.1.1 > 10.0.1.100: ICMP time exceeded in-transit, length 36
        (ttl 1, id 14409, … ) 10.0.1.100 > 10.0.4.100: ICMP echo request …
```

Si notano tre cose:

1. il mittente dell'errore è `10.0.1.1`, cioè crouter;
2. il messaggio **cita** l'header IP originale più i primi 8 byte del suo contenuto (le righe rientrate): così pc1 capisce quale suo pacchetto è stato scartato;
3. `ping` lo mostra come `From 10.0.1.1 icmp_seq=1 Time to live exceeded`.

È lo stesso meccanismo che usa `traceroute`: manda pacchetti con TTL 1, 2, 3… e ogni router che li scarta si rivela con il proprio Time Exceeded. Per questo crouter compare come **primo hop**.

---

## Riepilogo

- Un **frame** (livello 2) vale su un solo cavo e porta i MAC del tratto; un **pacchetto IP** (livello 3) attraversa tutta la rete con gli IP degli estremi.
- pc1 usa la propria tabella di routing per scegliere il **next hop** (il gateway `10.0.1.1`) e ARP per trovarne il **MAC**.
- A ogni router: nuovi MAC, **TTL − 1**, **checksum** aggiornato; IP sorgente e destinazione invariati.
- `ttl=61` nel ping significa «tre router attraversati». Un TTL che arriva a 1 produce un **ICMP Time Exceeded** dal router che lo scarta.
- Su R1 è **crouter**, non il kernel, a rispondere ad ARP, a inoltrare e a generare gli ICMP.

## Domande di autoverifica

1. Che differenza c'è tra la destinazione IP di un pacchetto e il suo next hop?
2. Quale MAC di destinazione mette pc1 nel frame del ping verso pc2? Perché non il MAC di pc2?
3. Quali campi dell'header IP cambia crouter e perché deve cambiarli entrambi?
4. Perché il ping mostra `ttl=61`?
5. Che cosa contiene un ICMP Time Exceeded oltre a tipo e codice?
6. `10.0.12.1` e `10.0.12.2` stanno nella stessa rete `/30`? Fai il conto con la maschera.
7. Chi risponde alla richiesta ARP «chi ha 10.0.1.1?» e come fai a dimostrarlo?
8. Se nel traceroute vedi `10.0.14.2` al secondo hop, che cosa è successo?

## Risposte ragionate

1. La **destinazione** (`10.0.4.100`) è dove il pacchetto deve arrivare e resta scritta nell'header per tutto il viaggio. Il **next hop** è il nodo successivo a cui lo si consegna sul cavo attuale (`10.0.1.1` per pc1, `10.0.12.2` per crouter). Il next hop non compare nell'header IP: si traduce soltanto nel MAC di destinazione del frame.
2. `02:00:00:01:00:01`, il MAC di R1 `eth1`. pc2 non è sul cavo di pc1: un frame vale solo nella propria LAN. pc1 lo consegna al gateway, che costruirà un nuovo frame per il tratto successivo.
3. Il **TTL** (−1, anti‑loop) e il **checksum**, perché il checksum è calcolato su tutti i byte dell'header, TTL compreso: se cambia il TTL e non il checksum, il router successivo scarterebbe il pacchetto come corrotto.
4. pc2 risponde con TTL 64; la risposta attraversa R3, R2 e R1 (crouter), ognuno toglie 1: 64 − 3 = 61. È anche la prova che crouter decrementa davvero il TTL.
5. L'header IP del pacchetto scartato e i primi 8 byte del suo contenuto (per ICMP: tipo, codice, checksum, id, seq; per UDP/TCP: le porte). Il mittente così sa quale flusso è stato colpito.
6. Sì. Maschera `/30` = `255.255.255.252`. `10.0.12.1 AND 255.255.255.252 = 10.0.12.0` e `10.0.12.2 AND 255.255.255.252 = 10.0.12.0`: stesso risultato, stessa rete.
7. crouter. Sul nodo R1 l'interfaccia `eth1` non ha nessun IP nel kernel ([`topo.sh`](../test/topo.sh) non lo assegna); l'IP `10.0.1.1` esiste solo in [`conf/r1.conf`](../conf/r1.conf). Il log `-v` di crouter mostra `ARP: rispondo a 10.0.1.100 (10.0.1.1 is-at 02:00:00:01:00:01)`.
8. Il pacchetto sta usando il percorso di **riserva** via R4. Con la configurazione attuale succede solo se la strada via R2 è indisponibile, per esempio durante lo scenario di guasto del link R2–R3: R4 annuncia le sue reti con metrica aumentata di 1 e viene scelto solo quando R2 non offre di meglio. Prima della correzione P1 poteva succedere anche a caso, perché i due percorsi costavano uguale. La [lezione 6](06-rip.md#percorsi-a-costo-uguale) spiega il meccanismo.
