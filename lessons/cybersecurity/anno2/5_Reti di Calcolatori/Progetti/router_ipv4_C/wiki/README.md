# Wiki di studio — `crouter`

Questa wiki serve a imparare a spiegare **tutto** il progetto: dall'ambiente di lavoro fino all'ultima funzione di `ripd.c`. Parte da ciò che sai già (che cos'è un indirizzo IP, la sintassi base del C) e arriva fino alle domande dell'orale del **14 dicembre 2026, ore 8:40**.

Ogni spiegazione esiste in **un solo punto**. I percorsi di studio qui sotto puntano a sezioni precise invece di ripeterle. Gli esempi usano sempre la stessa topologia e gli stessi indirizzi, presi dalle configurazioni reali ([`conf/r1.conf`](../conf/r1.conf), [`test/topo.sh`](../test/topo.sh)). Gli output mostrati sono autentici (7/12/2026), salvo dove è scritto *[atteso]*.

Documenti collegati: [audit del progetto](../note/AUDIT.md) · [stato dei lavori](../note/STATO_LAVORI.md) · [relazione](../relazione/relazione.md) · [glossario](00-glossario.md)

---

## Le lezioni

| # | Lezione | Di che cosa parla | Tempo |
|---|---|---|---|
| 0 | [Glossario](00-glossario.md) | definizioni brevi, ognuna con il link alla spiegazione completa | consultazione |
| 1 | [Orientarsi nel progetto e nell'ambiente](01-ambiente.md) | WSL2, PowerShell e bash, percorsi, `make`, root, namespace, veth, FRR, IMUNES | ~60 min |
| 2 | [Ethernet e IPv4 a partire da un solo ping](02-ethernet-ipv4.md) | frame, MAC, IP, subnet, gateway, next hop, TTL, checksum, ARP, ICMP; che cosa cambia a ogni hop | ~75 min |
| 3 | [C per la programmazione di rete](03-c-per-reti.md) | byte, esadecimale, `uint8_t`, puntatori, struct `packed`, byte order, `htons`, socket `AF_PACKET`, `select()` | ~90 min |
| 4 | [Dalla configurazione al frame in ingresso](04-avvio-e-frame.md) | `main`, `config_load`, `netio_open`, event loop, `handle_frame` | ~90 min |
| 5 | [Come il router decide e inoltra](05-inoltro.md) | RIB, longest prefix match, next hop, TTL e checksum RFC 1624, coda ARP, ICMP | ~120 min |
| 6 | [RIP e RIPv2 dalle fondamenta](06-rip.md) | distance vector, metrica, messaggi, poisoned reverse, timer, guasto, percorsi a costo uguale | ~120 min |
| 7 | [Lettura guidata dell'intera codebase](07-codebase.md) | scheda per ogni modulo e funzione, con il link alla spiegazione | ~120 min |
| 8 | [Prova generale e preparazione all'orale](08-orale.md) | apertura, preparazione del laboratorio, demo narrata con i comandi definitivi, tre passaggi da spiegare (RIP → RIB, next hop e MAC, modifiche al frame), versione con le figure, domande di approfondimento | 2–3 sessioni |

Ogni lezione si chiude con un **riepilogo**, **domande di autoverifica** e **risposte ragionate**.

---

## Percorso essenziale (per arrivare pronto al 14 dicembre)

Circa 8–9 ore distribuite su una settimana, nell'ordine indicato. Il calendario giorno per giorno è nella [lezione 8](08-orale.md#7-piano-di-studio-fino-al-14-dicembre). Ogni lezione lunga (1, 3, 5, 6, 7) si apre con un riquadro **«Prima lettura»** che indica le sezioni da leggere subito e propone un esercizio lampo.

1. **Saper avviare la demo da solo**
   - [Che cos'è WSL2](01-ambiente.md#che-cosè-wsl2)
   - [Network namespace e veth](01-ambiente.md#network-namespace-e-veth)
   - [Preparazione del laboratorio](08-orale.md#2-preparazione-del-laboratorio-prima-che-entri-il-docente)
2. **Il viaggio di un pacchetto**: tutta la [lezione 2](02-ethernet-ipv4.md), soprattutto [Il viaggio, tratto per tratto](02-ethernet-ipv4.md#il-viaggio-tratto-per-tratto) e [Che cosa cambia e che cosa resta](02-ethernet-ipv4.md#che-cosa-cambia-e-che-cosa-resta).
3. **Il minimo di C per leggere il codice**
   - [Byte order](03-c-per-reti.md#byte-order)
   - [htons, ntohs, htonl, ntohl](03-c-per-reti.md#htons-ntohs-htonl-ntohl)
   - [Socket AF_PACKET e SOCK_RAW](03-c-per-reti.md#socket-af_packet-e-sock_raw)
   - [select](03-c-per-reti.md#select)
4. **Avvio e smistamento**
   - [La mappa delle chiamate all'avvio](04-avvio-e-frame.md#la-mappa-delle-chiamate-allavvio)
   - [Il ciclo degli eventi](04-avvio-e-frame.md#il-ciclo-degli-eventi)
   - [`handle_frame`: lo smistamento](04-avvio-e-frame.md#handle_frame-lo-smistamento)
5. **L'inoltro**
   - [Longest prefix match](05-inoltro.md#longest-prefix-match)
   - [La distanza amministrativa: dove agisce davvero](05-inoltro.md#la-distanza-amministrativa-dove-agisce-davvero)
   - [Il percorso di `forward_ip`](05-inoltro.md#il-percorso-di-forward_ip)
   - [TTL e checksum incrementale](05-inoltro.md#ttl-e-checksum-incrementale)
   - [Esempio con la cache ARP vuota](05-inoltro.md#esempio-con-la-cache-inizialmente-vuota-reale)
6. **RIP**
   - [L'idea distance vector](06-rip.md#lidea-distance-vector)
   - [Da un annuncio alla tabella](06-rip.md#da-un-annuncio-alla-tabella-un-aggiornamento-reale)
   - [Split horizon e poisoned reverse](06-rip.md#split-horizon-e-poisoned-reverse)
   - [I timer](06-rip.md#i-timer-180-e-120-secondi)
   - [Percorsi a costo uguale](06-rip.md#percorsi-a-costo-uguale)
7. **Orale**: [apertura](08-orale.md#1-apertura-6090-secondi), [demo narrata](08-orale.md#3-la-demo-narrata-5-minuti), [i tre passaggi da spiegare a voce](08-orale.md#4-i-tre-passaggi-da-spiegare-a-voce), [versione con le figure](08-orale.md#5-versione-con-le-figure-se-il-laboratorio-non-parte), [domande di approfondimento](08-orale.md#6-domande-di-approfondimento).

## Percorso completo (per padroneggiare tutti i moduli)

Lezioni da 1 a 8 nell'ordine, per intero. Poi rileggi la [lezione 7](07-codebase.md) con ogni sorgente aperto accanto e, per ogni funzione della tabella, prova a spiegare a voce: che cosa riceve, che cosa modifica, chi la chiama, che cosa può andare storto e dove la vedi nella demo. Infine ripercorri l'[audit](../note/AUDIT.md) e verifica di saper spiegare ogni problema P1–P15 e la relativa correzione.

---

## Mappa rapida: dal codice alla lezione

| Sorgente | Lezione principale |
|---|---|
| [`main.c`](../src/main.c) | [4](04-avvio-e-frame.md) |
| [`config.c`](../src/config.c) | [4](04-avvio-e-frame.md#il-file-di-configurazione) |
| [`netio.c`](../src/netio.c) | [3](03-c-per-reti.md#socket-af_packet-e-sock_raw), [4](04-avvio-e-frame.md#netio_open-apertura-di-uninterfaccia) |
| [`common.h`](../src/common.h) | [3](03-c-per-reti.md), [7](07-codebase.md#commonh--il-vocabolario-comune) |
| [`parse.c`](../src/parse.c) | [2](02-ethernet-ipv4.md#checksum), [5](05-inoltro.md#ttl-e-checksum-incrementale) |
| [`rib.c`](../src/rib.c) | [5](05-inoltro.md#la-tabella-di-routing) |
| [`forward.c`](../src/forward.c) | [5](05-inoltro.md#il-percorso-di-forward_ip) |
| [`arp.c`](../src/arp.c) | [5](05-inoltro.md#arp-dal-next-hop-al-mac) |
| [`icmp.c`](../src/icmp.c) | [5](05-inoltro.md#i-messaggi-icmp) |
| [`ripd.c`](../src/ripd.c) | [6](06-rip.md) |
| [`log.c`](../src/log.c) | [7](07-codebase.md#logch--i-messaggi-a-schermo) |
| [`test/`](../test/topo.sh), [`Makefile`](../Makefile) | [1](01-ambiente.md), [7](07-codebase.md#il-materiale-intorno-al-codice) |

> **Nota sullo stato del progetto (7/12/2026, sera).** Le correzioni dell'audit sono state applicate: R4 è il percorso di riserva (`offset-list`), la demo è stata ripetuta due volte da zero con lo stesso risultato e le evidenze sono in [`relazione/cattura/`](../relazione/cattura/run1/riepilogo.txt). Le lezioni 2, 6 e 8 sono allineate a questi risultati. Alcune catture delle lezioni 2–5 risalgono alla mattina del 7/12 (stesso percorso via R2, valori di `id` e checksum diversi): sono autentiche e restano valide come esempi. Stato e punti aperti in [`note/STATO_LAVORI.md`](../note/STATO_LAVORI.md).
