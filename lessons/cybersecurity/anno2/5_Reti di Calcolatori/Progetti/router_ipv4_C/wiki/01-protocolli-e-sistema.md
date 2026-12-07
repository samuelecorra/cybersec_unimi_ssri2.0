# Capitolo 01 — Dai fondamenti ai protocolli di rete

[← Indice](README.md) · Prerequisiti: [capitolo 00](00-fondamenti-reti.md) · Capitolo successivo: [02 — C per le reti](02-c-per-reti.md)

> [!warning] Capitolo in costruzione
> Questa è la prima parte del capitolo 01: raccoglie i dettagli di IPv4 e ICMP che prima stavano nella lezione «Ethernet e IPv4 a partire da un solo ping». Le sezioni su livelli e incapsulamento, ARP, UDP, TCP, routing statico e dinamico, RIP, FRRouting e sistema operativo vengono aggiunte nel prossimo blocco di lavoro (vedi [`note/STATO_LAVORI.md`](../note/STATO_LAVORI.md)). Fino ad allora, per RIP usa il [capitolo 07](07-rip-e-frr.md) e per l'ambiente il [capitolo 04](04-laboratorio.md).

---

## L'header IPv4 campo per campo

> [!info] Dal corso
> [M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.3 e §1.3.1; riepilogo in [RECAP 02](../../../M6_Recaps/RECAP_02_M2_IP_routing_ARP_DHCP.md), §2.

Dentro il frame del ping c'è il **pacchetto IPv4**, con un header di 20 byte (senza opzioni). Questi sono i byte reali dell'Echo Request di pc1, letti in esadecimale con `tcpdump -x` sull'interfaccia `eth1` di R1 (*reale*, [`relazione/cattura/run1/02_pacchetto.txt`](../relazione/cattura/run1/02_pacchetto.txt)):

```text
4500 0054 f89e 4000 4001 2843 0a00 0164 0a00 0464
```

| Byte | Valore | Campo | Significato |
|---|---|---|---|
| 0 | `45` | versione e IHL | versione **4**; header lungo **5** parole da 4 byte, cioè 20 byte |
| 1 | `00` | TOS | priorità normale |
| 2–3 | `0054` | lunghezza totale | 0x54 = **84** byte (20 di IP + 64 di ICMP) |
| 4–5 | `f89e` | identificativo | 63646; serve alla frammentazione |
| 6–7 | `4000` | flag e offset | flag **DF** (*Don't Fragment*), offset 0 |
| 8 | `40` | **TTL** | 0x40 = **64** |
| 9 | `01` | protocollo | **1 = ICMP** |
| 10–11 | `2843` | **checksum** | controllo dell'header |
| 12–15 | `0a00 0164` | origine | 10.0.1.100 |
| 16–19 | `0a00 0464` | destinazione | 10.0.4.100 |

In C questa struttura è `struct ipv4_hdr` in [`common.h`](../src/common.h). Come si leggono senza errori i campi lunghi più di un byte è l'argomento del [capitolo 02](02-c-per-reti.md#Byte%20order).

## Il TTL

Il **TTL** (*Time To Live*) è un contatore. Ogni router che inoltra il pacchetto lo diminuisce di 1. Se un router riceve un pacchetto con TTL 1 non può inoltrarlo, perché arriverebbe a 0: lo scarta e avvisa il mittente con un messaggio **ICMP Time Exceeded**. Serve a impedire che un pacchetto giri per sempre se nelle tabelle di routing c'è un ciclo.

Nella cattura in uscita da crouter lo stesso byte vale `3f` = 63 (*reale*, run1).

## Il checksum Internet

Il **checksum** dell'header IPv4 è un numero di controllo calcolato su tutti i 20 byte dell'header con l'algoritmo «Internet checksum» (RFC 1071): somma delle parole di 16 bit in complemento a uno, poi negata. Chi riceve rifà il calcolo e, se il risultato non torna, scarta il pacchetto come corrotto.

**Poiché il TTL fa parte dell'header, ogni router che cambia il TTL deve anche aggiornare il checksum.** Nella demo passa da `2843` a `2943`. In crouter la verifica è in [`ipv4_valid`](../src/parse.c) e l'aggiornamento in [`ipv4_ttl_dec`](../src/parse.c), spiegati nel [capitolo 06](06-inoltro.md).

## ICMP

> [!info] Dal corso
> [M2 UD3 L2 — ICMP](../../../M2_Protocolli_rete_TCP_IP/UD3/L2%20-%20ICMP%20%28Internet%20Control%20Message%20Protocol%29.md), §1–§7; riepilogo in [RECAP 02](../../../M6_Recaps/RECAP_02_M2_IP_routing_ARP_DHCP.md), §8.

Dentro il pacchetto IP del ping (protocollo 1) c'è un messaggio **ICMP** (*Internet Control Message Protocol*). Ha un header di 8 byte: tipo, codice, checksum e 4 byte che dipendono dal tipo. I tipi che incontrerai nel progetto:

| Tipo | Nome | Chi lo genera nella demo |
|---|---|---|
| 8 | Echo Request | `ping` |
| 0 | Echo Reply | pc2, oppure crouter se fai ping a un suo indirizzo |
| 11 | Time Exceeded | crouter quando il TTL è ≤ 1 (lo usa `traceroute`) |
| 3 | Destination Unreachable | crouter se non ha la rotta (codice 0) o se la porta UDP è chiusa (codice 3) |

## Quando il TTL scade, un esempio reale

Se pc1 spedisce un ping con TTL 1 (`ping -t 1`), crouter non può inoltrarlo e risponde con un Time Exceeded. Cattura reale su `r1/eth1` (mattina del 7/12/2026):

```text
02:00:00:0a:00:01 > 02:00:00:01:00:01 … (ttl 1, id 14409, … proto ICMP (1), length 84)
    10.0.1.100 > 10.0.4.100: ICMP echo request, id 45043, seq 1, length 64
02:00:00:01:00:01 > 02:00:00:0a:00:01 … (ttl 64, id 1, … proto ICMP (1), length 56)
    10.0.1.1 > 10.0.1.100: ICMP time exceeded in-transit, length 36
        (ttl 1, id 14409, … ) 10.0.1.100 > 10.0.4.100: ICMP echo request …
```

Si notano tre cose:

1. il mittente dell'errore è `10.0.1.1`, cioè crouter;
2. il messaggio **cita** l'header IP originale e i primi 8 byte del suo contenuto (le righe rientrate): così pc1 capisce quale dei suoi pacchetti è stato scartato;
3. `ping` lo mostra come `From 10.0.1.1 icmp_seq=1 Time to live exceeded`.

È lo stesso meccanismo che usa `traceroute`: manda pacchetti con TTL 1, 2, 3… e ogni router che li scarta si rivela con il proprio Time Exceeded. Per questo crouter compare come **primo hop**.
