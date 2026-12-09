# **Capitolo 01 — Dai fondamenti ai protocolli di rete**

[← Indice](README.md) · Prerequisiti: [capitolo 00](00-fondamenti-reti.md) · Tempo: 4–5 ore, in due sedute · Capitolo successivo: [02 — C per le reti](02-c-per-reti.md)

> 💡 **Come usare questo capitolo.** Nel capitolo 00 hai seguito un ping usando i concetti minimi: frame, MAC, indirizzo IP, maschera, gateway. Qui riprendiamo ogni protocollo incontrato e lo guardiamo per intero: **quale problema risolve, che cosa trasporta e dove compare nel progetto**. Poi passiamo al routing, da quello scritto a mano a RIP, e al software che lo esegue: FRRouting sugli altri router e il sistema operativo sotto crouter.
>
> - **Prima seduta (2–2,5 ore):** sezioni 1–9, cioè livelli, incapsulamento, Ethernet, IPv4, ARP, ICMP, UDP, TCP e multicast.
> - **Seconda seduta (2–2,5 ore):** sezioni 10–14, cioè tabella di routing, distance vector, RIP, FRRouting e sistema operativo.
>
> I tre punti di sosta ti dicono che cosa devi saper fare prima di proseguire. Gli output sono **reali** (catture del 7/12/2026) dove è scritto *reale*.

### **Indice del capitolo**

1. [Perché la rete si organizza a livelli](#%2A%2A1.%20Perché%20la%20rete%20si%20organizza%20a%20livelli%2A%2A)
2. [L'incapsulamento, un messaggio che cambia forma](#%2A%2A2.%20L'incapsulamento,%20un%20messaggio%20che%20cambia%20forma%2A%2A)
3. [Ethernet nel dettaglio](#%2A%2A3.%20Ethernet%20nel%20dettaglio%2A%2A)
4. [IPv4 nel dettaglio](#%2A%2A4.%20IPv4%20nel%20dettaglio%2A%2A)
5. [ARP nel dettaglio](#%2A%2A5.%20ARP%20nel%20dettaglio%2A%2A)
6. [ICMP, ping e traceroute](#%2A%2A6.%20ICMP,%20ping%20e%20traceroute%2A%2A)
7. [UDP e le porte](#%2A%2A7.%20UDP%20e%20le%20porte%2A%2A)
8. [TCP, quando serve affidabilità](#%2A%2A8.%20TCP,%20quando%20serve%20affidabilità%2A%2A)
9. [Multicast, un messaggio per un gruppo](#%2A%2A9.%20Multicast,%20un%20messaggio%20per%20un%20gruppo%2A%2A)
10. [La tabella di routing e il longest prefix match](#%2A%2A10.%20La%20tabella%20di%20routing%20e%20il%20longest%20prefix%20match%2A%2A)
11. [Il routing dinamico distance vector](#%2A%2A11.%20Il%20routing%20dinamico%20distance%20vector%2A%2A)
12. [RIP e RIPv2](#%2A%2A12.%20RIP%20e%20RIPv2%2A%2A)
13. [FRRouting e il suo ruolo nel laboratorio](#%2A%2A13.%20FRRouting%20e%20il%20suo%20ruolo%20nel%20laboratorio%2A%2A)
14. [Il sistema operativo sotto il router](#%2A%2A14.%20Il%20sistema%20operativo%20sotto%20il%20router%2A%2A)
15. [Riepilogo, domande e soluzioni](#%2A%2A15.%20Riepilogo,%20domande%20e%20soluzioni%2A%2A)

---

### **1. Perché la rete si organizza a livelli**

**Dal corso:** [M1 UD3 L1 — Data Link e modello ISO/OSI](../../../M1_Tecniche_comunicazione_digitale/UD3/L1%20-%20Data%20Link%20e%20Modello%20ISO%20OSI.md), §1–§8; [M1 UD3 L2 — Il modello OSI semplificato](../../../M1_Tecniche_comunicazione_digitale/UD3/L2%20-%20Il%20modello%20OSI%20semplificato.md), §3–§6; [M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.1. Riepilogo: [RECAP 01](../../../M6_Recaps/RECAP_01_M1_Fisico_DataLink.md), §4.

#### **1.1. L'idea dei livelli**

Nel capitolo 00 hai visto che, per far arrivare un ping da pc1 a pc2, servono molte cose diverse: un segnale sul cavo, un frame con i MAC giusti, un indirizzo IP, una tabella di routing, un messaggio che dica «rispondimi». Se un unico programma dovesse occuparsi di tutto, ogni modifica (un cavo nuovo, un tipo diverso di rete, un'applicazione nuova) costringerebbe a riscriverlo da capo.

La soluzione adottata da tutte le reti è **dividere il lavoro in livelli** (*layer*). Ogni livello:

- risolve **un solo problema**;
- usa i servizi del livello **sotto** di sé, senza sapere come sono realizzati;
- offre un servizio al livello **sopra** di sé.

Il livello Ethernet, per esempio, sa consegnare un blocco di byte alla scheda accanto. Il livello IP lo usa per far arrivare un pacchetto attraverso più reti, senza preoccuparsi se sotto c'è un cavo di rame, una fibra o un'onda radio. Le regole con cui **due entità dello stesso livello** su macchine diverse si parlano formano un **protocollo**: IP su pc1 «parla» con IP su crouter, Ethernet di pc1 con Ethernet di crouter.

#### **1.2. Il modello ISO/OSI**

Il modello di riferimento classico è **ISO/OSI**, con sette livelli. Il corso li descrive uno per uno in M1 UD3 L1:

| Livello | Nome | Problema che risolve | Unità di dati |
|---|---|---|---|
| 7 | applicazione | il servizio per l'utente (web, posta) | messaggio |
| 6 | presentazione | rappresentazione dei dati (codifiche, cifratura) | |
| 5 | sessione | dialogo fra applicazioni | |
| 4 | trasporto | da processo a processo, eventualmente in modo affidabile | segmento (TCP), datagramma (UDP) |
| 3 | rete | da host a host attraverso più reti: indirizzi IP e instradamento | pacchetto |
| 2 | collegamento | da una scheda alla successiva sullo stesso collegamento | frame |
| 1 | fisico | bit come segnali sul mezzo | bit |

#### **1.3. Il modello TCP/IP e quello a cinque livelli del corso**

Internet non segue OSI alla lettera. Il modello **TCP/IP** accorpa i livelli 5–7 in un unico livello di **applicazione** e non distingue nettamente fisico e collegamento. Il corso (M1 UD3 L2) usa una via di mezzo, il **modello a cinque livelli**: fisico, collegamento, rete, trasporto, applicazione. È quello che useremo in tutta la wiki.

#### **1.4. Dove sta ogni pezzo della demo**

| Livello | Protocollo nella demo | Su R1 lo gestisce | Su R2, R3, R4 lo gestisce |
|---|---|---|---|
| 5 applicazione | RIP (è un'applicazione che viaggia su UDP), HTTP nella prova con `curl` | **crouter** (RIP) | FRRouting (`ripd`) |
| 4 trasporto | UDP (porta 520 per RIP), TCP (HTTP, solo inoltrato) | **crouter** costruisce e legge gli header UDP di RIP | il kernel Linux |
| 3 rete | IPv4, ICMP, ARP (a cavallo fra 2 e 3) | **crouter** | il kernel Linux |
| 2 collegamento | Ethernet | **crouter** legge e scrive gli header; il kernel consegna e trasmette i frame | il kernel Linux |
| 1 fisico | il «cavo» virtuale `veth` | il kernel Linux | il kernel Linux |

Questa tabella è il cuore della differenza fra crouter e un router normale: su R1 quasi tutto, dal livello 2 in su, è scritto da te. La [sezione 14](#%2A%2A14.%20Il%20sistema%20operativo%20sotto%20il%20router%2A%2A) spiega che cosa resta comunque al kernel.

---

### **2. L'incapsulamento, un messaggio che cambia forma**

**Dal corso:** [M2 UD1 L1 — Introduzione al livello di rete](../../../M2_Protocolli_rete_TCP_IP/UD1/L1%20-%20Introduzione%20al%20livello%20di%20rete.md), §3 «Pacchetti e frame» e §5–§7 «Header e protocolli»; [M2 UD2 L1](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.2.

#### **2.1. Un messaggio quotidiano**

Pensa a quando apri una pagina web. Il browser scrive una richiesta di testo, qualcosa come `GET / HTTP/1.1`. Questo testo deve attraversare la rete, e lo fa cambiando forma a ogni livello che scende:

1. **Applicazione.** Il browser produce il messaggio HTTP: poche decine di byte di testo.
2. **Trasporto.** TCP gli mette davanti un **header** di 20 byte con, fra l'altro, la porta di origine e quella di destinazione (per esempio 8080). Messaggio + header TCP = **segmento**.
3. **Rete.** IP mette davanti al segmento il proprio header di 20 byte con gli indirizzi di origine e destinazione e il TTL. Segmento + header IP = **pacchetto**.
4. **Collegamento.** Ethernet mette davanti al pacchetto il proprio header di 14 byte con i MAC del tratto corrente. Pacchetto + header Ethernet = **frame**.
5. **Fisico.** I byte del frame diventano un segnale sul cavo.

Ogni livello tratta tutto ciò che riceve dall'alto come **dati opachi**, il suo *payload*, e ci aggiunge davanti le informazioni che servono al suo lavoro. Questo procedimento si chiama **incapsulamento**: è il meccanismo delle buste dentro buste che hai visto nel capitolo 00, generalizzato a tutti i livelli.

Nella demo questo scambio è avvenuto davvero: pc1 ha chiesto con `curl` una pagina al piccolo server web avviato su pc2, porta 8080, e la risposta è arrivata attraversando crouter (*reale*, [`05_icmp_http.txt`](../relazione/cattura/run1/05_icmp_http.txt)):

```text
$ ip netns exec pc1 curl -s -D - -o /dev/null http://10.0.4.100:8080/
HTTP/1.0 200 OK
Server: SimpleHTTP/0.6 Python/3.10.12
```

#### **2.2. Il ping incapsulato, byte per byte**

Il ping del capitolo 00 è un caso più semplice, perché non c'è un livello di trasporto: il messaggio ICMP viaggia direttamente dentro IP. I conti tornano con i numeri della cattura reale:

| Livello | Che cosa aggiunge | Byte | Totale |
|---|---|---|---|
| dati del ping | 56 byte di contenuto generato da `ping` | 56 | 56 |
| ICMP | header di 8 byte (tipo, codice, checksum, id, seq) | 8 | 64 |
| IPv4 | header di 20 byte | 20 | **84** (`length 84` in `tcpdump`) |
| Ethernet | header di 14 byte | 14 | **98** (`length 98`) |

`ping` stampa infatti `56(84) bytes of data`: 56 byte di dati, 84 byte di pacchetto IP.

#### **2.3. Demultiplexing, il viaggio all'indietro**

Chi riceve deve fare il percorso inverso: togliere una busta alla volta e capire **a chi passare il contenuto**. Per questo ogni header contiene un campo che dice che cosa c'è dentro:

| Header | Campo | Valori nella demo |
|---|---|---|
| Ethernet | EtherType (2 byte) | `0x0800` IPv4, `0x0806` ARP |
| IPv4 | protocollo (1 byte) | `1` ICMP, `6` TCP, `17` UDP |
| UDP e TCP | porta di destinazione (2 byte) | `520` RIP, `8080` il server web della prova |

Questo smistamento a cascata si chiama **demultiplexing**. È esattamente ciò che fa la funzione [`handle_frame`](../src/main.c) di crouter: guarda l'EtherType, poi il protocollo IP, poi la porta UDP, e consegna ad `arp_input`, `icmp_input`, `ripd_input` o `forward_ip`. La leggerai riga per riga nel [capitolo 05](05-avvio-e-frame.md#%2A%2A9.%20handle_frame%2C%20lo%20smistamento%2A%2A).

> 📌 **Un router lavora al livello 3.** Per **inoltrare** un pacchetto, crouter apre solo le prime due buste: Ethernet e IP. Non guarda dentro il segmento TCP della richiesta HTTP, né dentro il messaggio ICMP del ping. Apre le buste dei livelli superiori solo per i pacchetti destinati **a sé stesso**: i messaggi RIP, i ping verso i suoi indirizzi.

---

### **3. Ethernet nel dettaglio**

**Dal corso:** [M1 UD2 L4 — Ethernet, frame e CSMA/CD](../../../M1_Tecniche_comunicazione_digitale/UD2/L4%20-%20Ethernet%20–%20Frame%20e%20CSMA-CD.md), §2–§7. Il frame è stato introdotto in [capitolo 00, sezione 3](00-fondamenti-reti.md#%2A%2A3.%20La%20rete%20locale,%20Ethernet,%20frame%20e%20indirizzi%20MAC%2A%2A).

#### **3.1. I campi che crouter legge e scrive**

Dei campi del frame Ethernet, crouter vede e gestisce i tre dell'header, nei primi 14 byte:

| Offset | Lunghezza | Campo | In C (`struct eth_hdr`, [`common.h`](../src/common.h)) |
|---|---|---|---|
| 0 | 6 | MAC di destinazione | `dst[6]` |
| 6 | 6 | MAC di origine | `src[6]` |
| 12 | 2 | EtherType | `ethertype` |

L'**offset** è la posizione del primo byte del campo, contando da 0 dall'inizio del frame. È il modo in cui un programma trova un campo: «l'EtherType sta nei byte 12 e 13». Preambolo, SFD e CRC esistono sul cavo ma li gestisce la scheda di rete, e il programma non li vede.

#### **3.2. La dimensione dei frame e l'MTU**

Il campo dati di un frame Ethernet può contenere al massimo **1500 byte**. Questo limite si chiama **MTU** (*Maximum Transmission Unit*) ed è il pacchetto IP più grande che può stare in un frame. Con l'header di 14 byte, un frame letto da un programma è lungo al massimo 1514 byte. crouter riserva per ogni frame un buffer di 2048 byte (`FRAME_BUF_SZ` in [`common.h`](../src/common.h)), comodamente più grande.

#### **3.3. Unicast, broadcast e multicast al livello 2**

Un MAC di destinazione può indicare tre cose:

- **unicast**: una sola scheda, come `02:00:00:01:00:01`;
- **broadcast**: tutte le schede della LAN, `ff:ff:ff:ff:ff:ff`; lo usa la domanda ARP;
- **multicast**: un **gruppo** di schede interessate a un certo tipo di traffico, riconoscibile dal bit di gruppo del primo byte a 1. Gli annunci RIP usano il MAC multicast `01:00:5e:00:00:09`: lo spieghiamo nella [sezione 9](#%2A%2A9.%20Multicast,%20un%20messaggio%20per%20un%20gruppo%2A%2A).

Normalmente una scheda accetta solo i frame indirizzati al proprio MAC, al broadcast e ai gruppi multicast a cui è iscritta. crouter mette le sue schede in **modalità promiscua**, in cui la scheda consegna **tutti** i frame che arrivano: così riceve anche i frame multicast di RIP senza doversi iscrivere ai gruppi. Il codice è in [`netio_open`](../src/netio.c), spiegato nel [capitolo 05](05-avvio-e-frame.md#%2A%2A4.%20netio_open%2C%20un%20socket%20per%20interfaccia%2A%2A).

---

### **4. IPv4 nel dettaglio**

**Dal corso:** [M2 UD1 L1](../../../M2_Protocolli_rete_TCP_IP/UD1/L1%20-%20Introduzione%20al%20livello%20di%20rete.md), §4 (best effort); [M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.3 e §1.3.1; [M2 UD2 L3 — Complementi di IP](../../../M2_Protocolli_rete_TCP_IP/UD2/L3%20-%20Complementi%20di%20IP.md), §7 (frammentazione). Riepilogo: [RECAP 02](../../../M6_Recaps/RECAP_02_M2_IP_routing_ARP_DHCP.md), §2 e §12.

#### **4.1. Che cosa garantisce IP e che cosa no**

IP offre un servizio **best effort** (al meglio delle possibilità): ogni pacchetto viene instradato da solo, indipendentemente dagli altri, e **può andare perso, arrivare due volte o arrivare in ordine diverso** da quello di partenza. IP non avvisa nessuno se un pacchetto si perde, tranne nei casi di errore che segnala con ICMP. Questa semplicità è voluta: rende i router semplici e veloci, e lascia l'affidabilità a chi ne ha bisogno, cioè a TCP ([sezione 8](#%2A%2A8.%20TCP,%20quando%20serve%20affidabilità%2A%2A)).

Per crouter questo significa una cosa importante: **scartare un pacchetto è un comportamento lecito**. Se un pacchetto è malformato, se non c'è una rotta, se la coda ARP è piena, crouter lo scarta, eventualmente avvisando il mittente con ICMP.

#### **4.2. L'header IPv4 campo per campo**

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

Il primo byte contiene **due** campi da 4 bit: `4` (versione) nella metà alta e `5` (IHL) nella metà bassa. Il valore di IHL va moltiplicato per 4 per ottenere i byte: $5 \cdot 4 = 20$. Se ci fossero opzioni, IHL sarebbe più grande e il contenuto inizierebbe più avanti; per questo crouter calcola sempre `ihl = (ver_ihl & 0x0F) * 4` invece di assumere 20.

In C questa struttura è `struct ipv4_hdr` in [`common.h`](../src/common.h). Come si leggono senza errori i campi lunghi più di un byte è l'argomento del [capitolo 02](02-c-per-reti.md#%2A%2A7.%20Byte%20order%20e%20le%20funzioni%20di%20conversione%2A%2A).

#### **4.3. Il TTL**

Il **TTL** (*Time To Live*) è un contatore. Ogni router che inoltra il pacchetto consuma almeno un’unità di TTL. crouter sottrae esattamente 1. Se riceve un pacchetto di transito con TTL pari a 0 o 1, lo scarta e può generare **ICMP Time Exceeded** secondo i controlli in [icmp.c](../src/icmp.c). Serve a impedire che un pacchetto giri per sempre se nelle tabelle di routing c'è un ciclo.

Nella cattura in uscita da crouter lo stesso byte vale `3f` = 63 (*reale*, run1). Il valore iniziale lo sceglie il mittente: Linux usa 64. I messaggi RIP che crouter spedisce in multicast partono invece con TTL **1**, proprio perché non devono superare il primo router ([sezione 12](#%2A%2A12.%20RIP%20e%20RIPv2%2A%2A)).

#### **4.4. Il checksum Internet**

Il **checksum** dell'header IPv4 è un numero di controllo calcolato sull'intero header IPv4 (20 byte in questo esempio, fino a 60 con opzioni) con l'algoritmo «Internet checksum» (RFC 1071). Il procedimento è:

1. si mette a zero il campo checksum;
2. si sommano i 20 byte presi a **parole di 16 bit** (10 parole);
3. ogni riporto oltre i 16 bit si **riporta in fondo**, sommandolo di nuovo (somma «in complemento a uno»);
4. si **complementa** il risultato, cioè si invertono tutti i bit.

Chi riceve somma tutte le 10 parole, checksum compreso: se l'header è integro, il risultato (con i riporti ripiegati) è `0xffff`. Altrimenti il pacchetto si scarta come corrotto.

**Esempio guidato.** Rifacciamo il conto sull'header reale, con il campo checksum azzerato:

| Parola | Valore |
|---|---|
| 1 | `0x4500` |
| 2 | `0x0054` |
| 3 | `0xf89e` |
| 4 | `0x4000` |
| 5 | `0x4001` |
| 6 | `0x0000` (checksum azzerato) |
| 7 | `0x0a00` |
| 8 | `0x0164` |
| 9 | `0x0a00` |
| 10 | `0x0464` |

La somma è `0x1d7bb`: un numero di 17 bit. Il riporto (`0x1`) si somma alla parte bassa: `0xd7bb + 0x1 = 0xd7bc`. Il complemento di `0xd7bc` è $\texttt{0xffff} - \texttt{0xd7bc} = \texttt{0x2843}$. È proprio il valore che compare nella cattura.

**Poiché il TTL fa parte dell'header, ogni router che cambia il TTL deve anche aggiornare il checksum.** Quando crouter porta il TTL da 64 a 63, la quinta parola passa da `0x4001` a `0x3f01`: la somma cala di `0x100` e diventa `0xd6bc`, il cui complemento è `0x2943`. È il valore della cattura in uscita. crouter non rifà tutta la somma: applica una formula che aggiorna il checksum partendo dal vecchio valore e dalla sola parola cambiata (RFC 1624). La verifica è in [`ipv4_valid`](../src/parse.c) e l'aggiornamento in [`ipv4_ttl_dec`](../src/parse.c), spiegati nel [capitolo 06](06-inoltro.md#TTL%20e%20checksum%20incrementale).

#### **4.5. La frammentazione, solo l'idea**

Se un pacchetto è più grande dell'MTU del collegamento successivo, un router IPv4 può **frammentarlo**: dividerlo in pezzi più piccoli, ciascuno con un proprio header IP, che verranno riassemblati dalla destinazione finale. I campi identificativo, flag e offset servono a questo (M2 UD2 L3, §7). Se il flag **DF** è a 1, come nel nostro ping, il pacchetto non può essere frammentato.

Nella demo tutti i collegamenti hanno la stessa MTU di 1500 byte, quindi il problema non si presenta. crouter **non frammenta** i pacchetti che inoltra; dei pacchetti frammentati destinati a sé guarda solo il primo frammento, l'unico che contiene l'header UDP (il controllo `first_frag` in [`handle_frame`](../src/main.c)).

---

### **5. ARP nel dettaglio**

**Dal corso:** [M2 UD3 L3 — Address Resolution Protocol](../../../M2_Protocolli_rete_TCP_IP/UD3/L3%20-%20Address%20Resolution%20Protocol%20%28ARP%29.md), §1.2–§1.6; [M2 UD2 L1](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.9. Riepilogo: [RECAP 02](../../../M6_Recaps/RECAP_02_M2_IP_routing_ARP_DHCP.md), §9. L'intuizione è in [capitolo 00](00-fondamenti-reti.md#%2A%2A6.5.%20Dal%20next%20hop%20al%20MAC,%20ARP%20in%20breve%2A%2A).

#### **5.1. Il problema che risolve**

La tabella di routing dà l'indirizzo **IP** del next hop; per costruire il frame serve il suo **MAC**. ARP (RFC 826) traduce il primo nel secondo, ma **solo nella LAN**: la domanda viaggia in broadcast e il broadcast non attraversa i router. ARP non è un protocollo «sopra» IP: viaggia direttamente dentro un frame Ethernet, con EtherType `0x0806`.

#### **5.2. Il messaggio ARP**

Un messaggio ARP per IPv4 su Ethernet è lungo **28 byte**:

| Offset | Byte | Campo | Valore tipico |
|---|---|---|---|
| 0 | 2 | tipo di hardware | 1 = Ethernet |
| 2 | 2 | tipo di protocollo | `0x0800` = IPv4 |
| 4 | 1 | lunghezza dell'indirizzo hardware | 6 |
| 5 | 1 | lunghezza dell'indirizzo di protocollo | 4 |
| 6 | 2 | operazione | 1 = richiesta, 2 = risposta |
| 8 | 6 | MAC del mittente | |
| 14 | 4 | IP del mittente | |
| 18 | 6 | MAC cercato | zero nella richiesta |
| 24 | 4 | IP cercato | |

In C è `struct arp_pkt` in [`common.h`](../src/common.h). Un frame ARP è quindi lungo $14 + 28 = 42$ byte.

#### **5.3. Uno scambio reale**

Questo è uno scambio catturato su R1 subito dopo il riavvio di crouter, quando crouter doveva consegnare a pc1 un pacchetto ma non conosceva ancora il suo MAC (*reale*, [`06_coda_arp.txt`](../relazione/cattura/run1/06_coda_arp.txt)):

```text
02:00:00:01:00:01 > ff:ff:ff:ff:ff:ff, ethertype ARP (0x0806), length 42: Request who-has 10.0.1.100 tell 10.0.1.1, length 28
02:00:00:0a:00:01 > 02:00:00:01:00:01, ethertype ARP (0x0806), length 42: Reply 10.0.1.100 is-at 02:00:00:0a:00:01, length 28
02:00:00:01:00:01 > 02:00:00:0a:00:01, ethertype IPv4 (0x0800), length 98: 10.0.4.100 > 10.0.1.100: ICMP echo request, id 12027, seq 1, length 64
```

1. crouter chiede in **broadcast** (`ff:ff:ff:ff:ff:ff`): «chi ha 10.0.1.100? Lo dica a 10.0.1.1».
2. pc1 risponde in **unicast**, direttamente al MAC di crouter: «10.0.1.100 è a `02:00:00:0a:00:01`».
3. crouter trasmette subito il pacchetto che aspettava.

#### **5.4. La cache ARP**

Ogni dispositivo conserva le risposte in una **cache ARP**: una tabella di coppie IP–MAC, ognuna con una scadenza, così non deve chiedere a ogni pacchetto. Su Linux la vedi con `ip neigh`; crouter ha la sua, in [`arp.c`](../src/arp.c).

La RFC 826 suggerisce anche un comportamento furbo, che crouter adotta: quando si riceve una **richiesta**, si annota il MAC di chi la manda, perché molto probabilmente servirà per rispondergli. È la riga `ARP: appresa associazione 10.0.1.100 -> …` che hai visto nel capitolo 00.

#### **5.5. I pacchetti in attesa**

Fra la domanda e la risposta passa del tempo, e nel frattempo il pacchetto da spedire deve stare da qualche parte. Un router semplice lo scarterebbe; crouter lo mette in una piccola **coda** e lo trasmette appena arriva la risposta: è la terza riga della cattura qui sopra, nel log `ARP: inoltrato pacchetto in coda verso 10.0.1.100`. Come è fatta la coda e che cosa succede se nessuno risponde è spiegato nel [capitolo 06](06-inoltro.md#ARP%20—%20dal%20next%20hop%20al%20MAC).

> ✅ **Punto di sosta 1.** Devi saper: elencare i cinque livelli e dire che cosa fa ciascuno; spiegare l'incapsulamento con i numeri del ping (56, 64, 84, 98); trovare in un header IPv4 versione, IHL, TTL, protocollo, indirizzi; rifare a mano il checksum dell'esempio; raccontare uno scambio ARP con la cache.

---

### **6. ICMP, ping e traceroute**

**Dal corso:** [M2 UD3 L2 — ICMP](../../../M2_Protocolli_rete_TCP_IP/UD3/L2%20-%20ICMP%20%28Internet%20Control%20Message%20Protocol%29.md), §1–§7; [M2 UD3 L1](../../../M2_Protocolli_rete_TCP_IP/UD3/L1%20-%20Introduzione%20all’instradamento%20IP.md), §12 (TRACERT); riepilogo in [RECAP 02](../../../M6_Recaps/RECAP_02_M2_IP_routing_ARP_DHCP.md), §8.

#### **6.1. Il problema che risolve**

IP è best effort e non avvisa nessuno quando qualcosa va storto. Ma a volte serve sapere **perché** un pacchetto non è arrivato, o semplicemente se una destinazione risponde. **ICMP** (*Internet Control Message Protocol*, RFC 792) è il protocollo dei **messaggi di servizio**: errori e diagnostica. Viaggia dentro IP (protocollo 1), ma fa parte del livello di rete: ogni implementazione IP deve gestirlo.

#### **6.2. I messaggi ICMP che incontrerai**

Un messaggio ICMP ha un header di 8 byte: **tipo**, **codice**, checksum e 4 byte che dipendono dal tipo. I tipi che incontrerai nel progetto:

| Tipo | Nome | Chi lo genera nella demo |
|---|---|---|
| 8 | Echo Request | `ping` |
| 0 | Echo Reply | pc2, oppure crouter se fai ping a un suo indirizzo |
| 11 | Time Exceeded | crouter quando il TTL è ≤ 1 (lo usa `traceroute`) |
| 3 | Destination Unreachable | crouter se non ha la rotta (codice 0) o se la porta UDP è chiusa (codice 3) |

Ecco i due errori principali prodotti da crouter nella demo (*reale*, [`05_icmp_http.txt`](../relazione/cattura/run1/05_icmp_http.txt)):

```text
$ ip netns exec pc1 ping -c 1 -t 1 10.0.4.100     # TTL che scade su crouter
From 10.0.1.1 icmp_seq=1 Time to live exceeded

$ ip netns exec pc1 ping -c 1 10.9.9.9            # rete senza rotta
From 10.0.1.1 icmp_seq=1 Destination Net Unreachable
```

Una regola importante: **non si risponde con un errore a un errore**. Un router non genera un ICMP di errore in risposta a un altro ICMP di errore, a un frammento che non sia il primo o a un pacchetto con mittente non unicast (`0.0.0.0`, broadcast, multicast), altrimenti un guasto potrebbe produrre valanghe di messaggi (RFC 1122, §3.2.2). crouter applica queste eccezioni in [`icmp_send_error`](../src/icmp.c); i pacchetti malformati non arrivano nemmeno lì, perché vengono scartati in silenzio appena ricevuti ([capitolo 06](06-inoltro.md#I%20messaggi%20ICMP)).

#### **6.3. Quando il TTL scade, un esempio reale**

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
2. il messaggio **cita** l'header IP originale e i primi 8 byte del suo contenuto (le righe rientrate): così pc1 capisce quale dei suoi pacchetti è stato scartato. La lunghezza torna: 8 byte di header ICMP + 20 di header IP citato + 8 di contenuto citato = 36 (`length 36`), più 20 di header IP esterno = 56;
3. `ping` lo mostra come `From 10.0.1.1 icmp_seq=1 Time to live exceeded`.

#### **6.4. Come funziona traceroute**

`traceroute` sfrutta proprio il Time Exceeded. Manda pacchetti verso la destinazione con TTL 1, poi 2, poi 3, e così via. Il pacchetto con TTL 1 scade sul primo router, che si rivela rispondendo con il proprio Time Exceeded; quello con TTL 2 scade sul secondo; e così via, finché risponde la destinazione. Per questo nella demo crouter (`10.0.1.1`) compare come **primo hop**:

```text
 1  10.0.1.1  0.138 ms
 2  10.0.12.2  0.210 ms
 3  10.0.23.2  0.200 ms
 4  10.0.4.100  0.198 ms
```

Su Linux `traceroute` usa per default pacchetti **UDP** verso porte alte e improbabili: la destinazione finale, che non ha nessun programma su quelle porte, risponde con un Destination Unreachable codice 3 (*port unreachable*), ed è così che `traceroute` capisce di essere arrivato.

---

### **7. UDP e le porte**

**Dal corso:** [M2 UD6 L1 — User Datagram Protocol](../../../M2_Protocolli_rete_TCP_IP/UD6/L1%20-%20User%20Datagram%20Protocol%20%28UDP%29.md), §2–§4; riepilogo in [RECAP 03](../../../M6_Recaps/RECAP_03_M2_TCP_UDP.md), §2 e §11.

#### **7.1. Il problema delle porte**

IP porta un pacchetto **da un host a un altro host**. Ma su un host girano molti programmi contemporaneamente: un browser, un server web, un demone di routing. Quando arriva un pacchetto, a **quale programma** va consegnato? Il livello di trasporto risolve questo problema con le **porte**: numeri di 16 bit (da 0 a 65535) che identificano un punto di comunicazione dentro l'host. La coppia «indirizzo IP + porta» identifica un programma nella rete.

Alcune porte sono **ben note** (*well-known*) e associate per convenzione a un servizio: 80 per HTTP, 53 per DNS, **520 per RIP**.

#### **7.2. L'header UDP**

**UDP** (*User Datagram Protocol*, RFC 768) è il protocollo di trasporto più semplice: aggiunge alle funzioni di IP solo le porte e un controllo d'errore facoltativo. Il suo header è lungo **8 byte**:

| Offset | Byte | Campo |
|---|---|---|
| 0 | 2 | porta di origine |
| 2 | 2 | porta di destinazione |
| 4 | 2 | lunghezza (header + dati) |
| 6 | 2 | checksum |

Come IP, UDP è **senza connessione** e **non affidabile**: ogni datagramma viaggia da solo, senza conferma di ricezione, senza ritrasmissioni e senza garanzia d'ordine.

Il checksum UDP ha una particolarità: non è calcolato solo sull'header e sui dati, ma anche su uno **pseudo-header** con gli indirizzi IP di origine e destinazione, il protocollo e la lunghezza. Così un datagramma consegnato all'indirizzo sbagliato viene riconosciuto. Il TTL **non** fa parte dello pseudo-header: per questo un router che diminuisce il TTL deve aggiornare il checksum IP, ma non quello UDP o TCP.

> 💡 **Integrazione.** La composizione dello pseudo-header (indirizzi, zero, protocollo, lunghezza UDP) è nella RFC 768. crouter calcola il checksum UDP con `udp_cksum` ([`parse.c`](../src/parse.c)) quando costruisce i propri messaggi RIP. Sui messaggi RIP che riceve **non** lo verifica: controlla il checksum dell'header IP (in `ipv4_valid`), la porta di origine 520 e il contenuto, come vedrai nel capitolo 07.

#### **7.3. Perché RIPv2 usa UDP**

RIP è un'applicazione: un programma che parla con i programmi RIP dei router vicini. Usa **UDP sulla porta 520** per buone ragioni:

- i messaggi sono **piccoli** e **periodici**: ogni router ripete i propri annunci ogni 30 secondi circa, quindi se un messaggio si perde arriverà quello successivo. L'affidabilità di TCP non serve;
- i vicini sono a un solo salto e non serve aprire e mantenere una connessione con ciascuno;
- gli annunci vanno a **tutti** i router RIP del collegamento con un solo invio **multicast**, che si può fare solo con UDP: TCP è sempre fra due soli estremi.

Ecco l'header UDP di un vero messaggio RIP, decodificato da `tcpdump` su R2 (*reale*, [`03_rip_tcpdump.txt`](../relazione/cattura/run1/03_rip_tcpdump.txt)): porta di origine 520, destinazione 520, checksum corretto.

```text
10.0.12.1.520 > 10.0.12.2.520: [udp sum ok]
    RIPv2, Response, length: 124, routes: 6 or less
```

#### **7.4. Una porta chiusa**

Se a crouter arriva un datagramma UDP indirizzato a un suo indirizzo ma a una porta diversa dalla 520, nessun programma lo aspetta: crouter risponde con un ICMP Destination Unreachable codice 3 (*port unreachable*), come farebbe un host qualunque. È il ramo `icmp_send_error(…, ICMP_CODE_PORT_UNREACH)` in [`handle_frame`](../src/main.c).

---

### **8. TCP, quando serve affidabilità**

**Dal corso:** [M2 UD6 L2 — UDP e TCP a confronto](../../../M2_Protocolli_rete_TCP_IP/UD6/L2%20-%20UDP%20e%20TCP%20a%20confronto.md); M2 UD5 (controllo d'errore, di flusso e di congestione), riassunta in [RECAP 03](../../../M6_Recaps/RECAP_03_M2_TCP_UDP.md), §3–§8.

#### **8.1. Il problema che risolve**

Molte applicazioni non possono accettare perdite: una pagina web, un file, una mail devono arrivare interi e in ordine. **TCP** (*Transmission Control Protocol*) costruisce sopra IP, che è inaffidabile, un **flusso affidabile di byte** fra due programmi. Per farlo:

- apre una **connessione** con uno scambio iniziale di tre messaggi (*three-way handshake*: SYN, SYN-ACK, ACK);
- numera i byte con i **numeri di sequenza** e chiede al destinatario di **confermarli** (ACK);
- **ritrasmette** ciò che non viene confermato entro un tempo calcolato;
- regola la velocità per non sommergere il destinatario (controllo di flusso) né la rete (controllo di congestione).

Il corso dedica a TCP un'intera unità (M2 UD5). Per il progetto basta l'idea generale.

#### **8.2. TCP nel progetto, solo traffico inoltrato**

crouter **non implementa TCP**. Nella demo TCP compare solo come traffico **inoltrato**: la richiesta HTTP che pc1 fa con `curl` al server su pc2 ([sezione 2](#%2A%2A2.%20L'incapsulamento,%20un%20messaggio%20che%20cambia%20forma%2A%2A)). Per crouter quei pacchetti sono pacchetti IP come gli altri: legge l'header IP, trova la rotta, diminuisce il TTL, aggiorna il checksum IP e riscrive i MAC. Non apre il segmento TCP e non ne modifica nulla. Il checksum TCP resta valido perché, come quello UDP, dipende dagli indirizzi IP ma non dal TTL.

Che la richiesta HTTP vada a buon fine dimostra quindi che crouter inoltra correttamente **qualunque** protocollo sopra IP, non solo il ping.

#### **8.3. UDP e TCP a confronto**

| | UDP | TCP |
|---|---|---|
| Connessione | no | sì (handshake) |
| Affidabilità | no | sì (conferme e ritrasmissioni) |
| Ordine | non garantito | garantito |
| Header | 8 byte | almeno 20 byte |
| Multicast e broadcast | sì | no |
| Nella demo | RIP (porta 520), traceroute | HTTP della prova con `curl` |

---

### **9. Multicast, un messaggio per un gruppo**

**Dal corso:** [M2 UD2 L1](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.8 (classe D); [M2 UD6 L2](../../../M2_Protocolli_rete_TCP_IP/UD6/L2%20-%20UDP%20e%20TCP%20a%20confronto.md), §4; [M2 UD3 L4 — Instradamento IP multicast](../../../M2_Protocolli_rete_TCP_IP/UD3/L4%20-%20Introduzione%20all’instradamento%20IP%20Multicast.md) per approfondire.

Fra unicast (uno a uno) e broadcast (uno a tutti) esiste una terza possibilità: il **multicast**, cioè uno a un **gruppo** di interessati. Gli indirizzi IPv4 multicast sono quelli della vecchia **classe D**, da `224.0.0.0` a `239.255.255.255`. Il blocco `224.0.0.0/24` è riservato ai protocolli che parlano solo con i vicini sullo stesso collegamento: **`224.0.0.9`** è il gruppo di **tutti i router RIPv2**.

Un pacchetto IP multicast viaggia in un frame con un **MAC multicast** ricavato dall'indirizzo IP: i primi tre byte sono sempre `01:00:5e`, gli ultimi 23 bit sono gli ultimi 23 bit dell'indirizzo IP. Per `224.0.0.9` si ottiene `01:00:5e:00:00:09`. È la costante `RIP_MCAST_MAC` in [`ripd.c`](../src/ripd.c).

> 💡 **Integrazione.** La corrispondenza fra indirizzi IP multicast e MAC `01:00:5e:…` è definita nella RFC 1112, §6.4. Il corso la tratta in M2 UD3 L4.

Due conseguenze per il progetto:

- gli annunci RIP partono con **TTL 1**: sono destinati ai soli vicini, e un router che li ricevesse con l'intenzione di inoltrarli li scarterebbe subito;
- crouter **non inoltra** il traffico multicast che non sia RIP: un router multicast vero richiederebbe protocolli appositi, fuori dagli scopi del progetto. È il controllo `IN_MULTICAST` alla fine di [`handle_frame`](../src/main.c).

> ✅ **Punto di sosta 2.** Devi saper: spiegare a che cosa servono ICMP, UDP e TCP e dove compaiono nella demo; dire perché un ping usa ICMP, perché RIP usa UDP e perché TCP attraversa crouter senza che crouter lo implementi; spiegare come funziona `traceroute`; ricavare il MAC multicast di `224.0.0.9`.

---

### **10. La tabella di routing e il longest prefix match**

**Dal corso:** [M2 UD3 L1 — Introduzione all'instradamento IP](../../../M2_Protocolli_rete_TCP_IP/UD3/L1%20-%20Introduzione%20all’instradamento%20IP.md), §6–§10; [M2 UD7 L1 — Richiami di instradamento statico](../../../M2_Protocolli_rete_TCP_IP/UD7/L1%20-%20Richiami%20di%20instradamento%20statico.md), §2–§5; [M2 UD2 L3](../../../M2_Protocolli_rete_TCP_IP/UD2/L3%20-%20Complementi%20di%20IP.md), §6. Riepilogo: [RECAP 02](../../../M6_Recaps/RECAP_02_M2_IP_routing_ARP_DHCP.md), §10.

#### **10.1. Le colonne di una tabella di routing**

Nel capitolo 00 hai letto la tabella di pc1. Una tabella di routing, in qualunque router, ha almeno queste colonne:

| Colonna | Significato |
|---|---|
| destinazione e prefisso | la rete a cui si applica la riga, per esempio `10.0.4.0/24` |
| next hop (gateway) | a chi consegnare; vuoto se la rete è collegata direttamente |
| interfaccia | da quale scheda far uscire il pacchetto |
| metrica | quanto costa la strada (per RIP, il numero di salti) |
| origine | da dove viene la riga: collegata, statica, appresa da un protocollo |

Questa è la tabella di crouter durante la demo, stampata con il segnale `SIGUSR1` (*reale*, [`01_convergenza.txt`](../relazione/cattura/run1/01_convergenza.txt)):

```text
destinazione         next-hop        dev    met  org  eta'
10.0.1.0/24          -               eth1   1    C    -
10.0.12.0/30         -               eth2   1    C    -
10.0.14.0/30         -               eth3   1    C    -
10.0.4.0/24          10.0.12.2       eth2   3    R    1s
10.0.23.0/30         10.0.12.2       eth2   2    R    1s
10.0.34.0/30         10.0.12.2       eth2   3    R    1s
```

La colonna `eta'` è l'età della rotta appresa: quanti secondi sono passati dall'ultimo annuncio che l'ha confermata. Serve ai timer di RIP ([sezione 12](#%2A%2A12.%20RIP%20e%20RIPv2%2A%2A)).

#### **10.2. Longest prefix match**

Per ogni pacchetto il router cerca le righe che **contengono** la destinazione, con il test della maschera visto in [capitolo 00](00-fondamenti-reti.md#%2A%2A5.6.%20Stessa%20sottorete%20o%20no,%20il%20procedimento%20generale%2A%2A). Se ne trova più d'una, sceglie quella con il **prefisso più lungo**, cioè la più specifica. Questa regola si chiama **longest prefix match** (LPM).

**Esempio guidato.** Immagina di aggiungere a crouter una rotta di default `0.0.0.0/0 via 10.0.14.2` (R4). Dove va un pacchetto per `10.0.4.100`?

1. `10.0.1.0/24`: `10.0.4.100 AND 255.255.255.0 = 10.0.4.0 ≠ 10.0.1.0`, non contiene.
2. `10.0.12.0/30`, `10.0.14.0/30`, `10.0.23.0/30`, `10.0.34.0/30`: il terzo ottetto è diverso, non contengono.
3. `10.0.4.0/24`: `10.0.4.0 = 10.0.4.0`, **contiene**, prefisso 24.
4. `0.0.0.0/0`: la maschera `/0` è tutta a zero, l'AND dà sempre `0.0.0.0`, quindi **contiene sempre**, prefisso 0.

Vince `10.0.4.0/24` perché 24 > 0: il pacchetto va a R2. La rotta di default verrebbe usata solo per destinazioni non coperte da nessun'altra riga, come `10.9.9.9`. Il corso descrive anche come un router hardware valuta tutte le righe **in parallelo** (M2 UD3 L1, §9); crouter invece le scorre una per una, scelta discussa nel [capitolo 06](06-inoltro.md#Longest%20prefix%20match).

#### **10.3. Rotte connesse, statiche e dinamiche**

Le righe di una tabella possono avere tre origini:

- **connesse** (`C` nel dump di crouter): le reti delle proprie interfacce. Nascono dalla configurazione degli indirizzi e non hanno next hop;
- **statiche** (`S`): scritte a mano dall'amministratore. Il corso le chiama anche rotte **passive** (M2 UD7 L3, §1): restano in tabella anche se la strada si interrompe. Il progetto ha una modalità statica con [`conf/r1_static.conf`](../conf/r1_static.conf), usata come confronto;
- **dinamiche** (`R`): imparate da un **protocollo di routing** che le aggiorna da solo quando la rete cambia. Il corso le chiama rotte **attive**.

Il routing statico va bene per reti piccole e stabili, ma ha due difetti: va configurato su **ogni** router e in **entrambe** le direzioni, e non reagisce ai guasti. Nella demo, con il routing statico, se cade il collegamento R2–R3 il traffico si interrompe finché qualcuno non corregge a mano le tabelle. Il routing dinamico risolve entrambi i problemi.

Quando due origini propongono una rotta per la stessa rete, chi vince? La regola di crouter è che le rotte connesse e statiche non vengono mai sostituite da quelle apprese con RIP; dove è scritta davvero nel codice è spiegato nel [capitolo 06](06-inoltro.md#La%20distanza%20amministrativa%20—%20dove%20agisce%20davvero).

---

### **11. Il routing dinamico distance vector**

**Dal corso:** [M2 UD7 L2 — Instradamento intradominio](../../../M2_Protocolli_rete_TCP_IP/UD7/L2%20-%20Instradamento%20intradominio.md), §2–§7; [M2 UD3 L2](../../../M2_Protocolli_rete_TCP_IP/UD3/L2%20-%20ICMP%20%28Internet%20Control%20Message%20Protocol%29.md), §8–§9 (limiti dello statico). Riepilogo: [RECAP 04](../../../M6_Recaps/RECAP_04_Routing_dinamico_IPv6_IPsec.md), §1–§2.

#### **11.1. L'idea, ogni router racconta ai vicini**

Nei protocolli **distance vector** ogni router conosce solo due cose: le reti a cui è collegato e ciò che gli raccontano i **vicini**. Periodicamente ogni router manda ai vicini il proprio **vettore delle distanze**: «raggiungo la rete X a distanza 1, la rete Y a distanza 2…». Nessun router conosce la mappa completa della rete: ognuno sa solo **da che parte** mandare i pacchetti e **quanto costa**.

#### **11.2. La regola di aggiornamento**

Quando un router riceve da un vicino l'annuncio «raggiungo la rete P a distanza $m$», calcola quanto costerebbe a lui passare da quel vicino:

$$\text{distanza tramite il vicino} = m + \text{costo del collegamento verso il vicino}$$

In RIP il costo di un collegamento vale sempre 1, quindi la regola diventa **metrica ricevuta + 1**. Se il risultato è **migliore** di ciò che il router conosce già, aggiorna la riga: nuova distanza e, come next hop, quel vicino. È l'algoritmo di **Bellman-Ford** eseguito in modo distribuito.

**Esempio guidato con la demo.** Seguiamo la rete `10.0.4.0/24` (la LAN di pc2) da R3 fino a crouter:

1. R3 è collegato alla LAN: la sua metrica è **1** e la annuncia a R2.
2. R2 riceve «1», calcola $1 + 1 = 2$, installa `10.0.4.0/24 via 10.0.23.2` (R3) a metrica **2** e la annuncia a crouter.
3. crouter riceve «2», calcola $2 + 1 = 3$ e installa `10.0.4.0/24 via 10.0.12.2` (R2) a metrica **3**. È la riga `R` del dump.

Lo stesso succede in senso inverso per la LAN di pc1: crouter la annuncia a metrica 1, R2 la installa a metrica 2, R3 a metrica 3. Così si formano sia la strada di andata sia quella di ritorno, senza che nessuno le abbia scritte a mano.

#### **11.3. La metrica di RIP e l'infinito a 16**

RIP usa come metrica il **numero di salti** (*hop count*) e considera **16** come **infinito**: una rete a metrica 16 è irraggiungibile. Il diametro massimo di una rete RIP è quindi 15 salti (M2 UD7 L3, §2). Il valore 16 serve anche a **cancellare** una rotta: annunciare una rete a metrica 16 significa dire «da me non la raggiungi più». In crouter è la costante `RIP_INFINITY` in [`rib.h`](../src/rib.h).

#### **11.4. Il conteggio all'infinito**

Il punto debole del distance vector è la lentezza con cui si diffondono le **cattive notizie**. Il corso lo spiega con il **count-to-infinity** (M2 UD7 L2, §5). Un esempio minimo con tre router in fila, A — B — C, e una rete X collegata ad A:

1. B raggiunge X a distanza 2 (via A), C a distanza 3 (via B).
2. Il collegamento fra A e X cade. A non raggiunge più X.
3. Prima che A riesca ad avvisare B, B riceve da C l'annuncio «X a distanza 3». B non sa che quella strada passa proprio da lui, calcola $3 + 1 = 4$ e installa «X via C, distanza 4».
4. C, ricevuto «X a 4» da B, passa a 5; B passa a 6; e così via, un salto per ogni scambio, finché la distanza arriva a 16 e la rete viene finalmente dichiarata irraggiungibile.

Nel frattempo i pacchetti per X rimbalzano fra B e C finché il loro TTL non si esaurisce.

#### **11.5. Split horizon e poisoned reverse**

Le contromisure classiche, descritte nel corso in M2 UD7 L2 §6 e M2 UD7 L3 §3, sono due varianti della stessa idea:

- **split horizon** (orizzonte diviso): un router **non annuncia** una rotta sull'interfaccia attraverso la quale la usa. Nell'esempio, C non racconterebbe a B la rotta per X che passa proprio da B;
- **split horizon con poisoned reverse** (inversione avvelenata): invece di tacere, il router annuncia quella rotta **con metrica 16** sull'interfaccia attraverso cui la usa. È un modo esplicito di dire «non passare da me per X».

Il poisoned reverse rende i messaggi più lunghi, ma spezza subito i cicli fra due router. crouter lo applica con una regola precisa, basata sull'**interfaccia di uscita** della rotta: lo vedrai nella cattura reale del [capitolo 07](07-rip-e-frr.md#%2A%2A6.%20Perch%C3%A9%20si%20usa%20il%20poisoned%20reverse%2A%2A), dove le metriche 16 sono più numerose di quanto ci si aspetterebbe a prima vista.

Nessuna delle due tecniche elimina del tutto il problema nelle topologie con cicli più lunghi; per questo le reti grandi usano protocolli **link state** come OSPF (ramo facoltativo: [M2 UD7 L3](../../../M2_Protocolli_rete_TCP_IP/UD7/L3%20-%20Da%20RIP%20a%20OSPF.md), §4–§8).

---

### **12. RIP e RIPv2**

**Dal corso:** [M2 UD7 L2](../../../M2_Protocolli_rete_TCP_IP/UD7/L2%20-%20Instradamento%20intradominio.md), §2; [M2 UD7 L3 — Da RIP a OSPF](../../../M2_Protocolli_rete_TCP_IP/UD7/L3%20-%20Da%20RIP%20a%20OSPF.md), §1–§3. Riepilogo: [RECAP 04](../../../M6_Recaps/RECAP_04_Routing_dinamico_IPv6_IPsec.md), §2. Fonte normativa: RFC 2453.

#### **12.1. RIPv1 e RIPv2**

**RIP** (*Routing Information Protocol*) è il protocollo distance vector più antico e semplice. La prima versione era **classful**: gli annunci non contenevano la maschera, e il destinatario la deduceva dalla classe dell'indirizzo. Con il CIDR questo non funziona più: `10.0.12.0` è un indirizzo di classe A, ma nella demo è una `/30`.

**RIPv2** (RFC 2453) aggiunge ciò che serve a una rete moderna (M2 UD7 L3, §3):

- la **maschera** in ogni voce, quindi supporta il CIDR;
- un campo **next hop**;
- l'invio degli annunci al gruppo multicast **`224.0.0.9`** invece che in broadcast;
- un'autenticazione facoltativa, che crouter non implementa.

#### **12.2. I messaggi, Request e Response**

RIPv2 ha due tipi di messaggio, entrambi in UDP sulla porta 520:

- **Request**: «mandami la tua tabella». Un router la invia all'avvio per non dover aspettare il primo annuncio periodico dei vicini;
- **Response**: l'annuncio vero e proprio, con fino a **25 voci** per messaggio. Ogni voce contiene rete, maschera, next hop e metrica.

Il formato byte per byte, con i messaggi reali catturati nella demo, è nel [capitolo 07](07-rip-e-frr.md#%2A%2A2.%20Il%20formato%20dei%20messaggi%2C%20byte%20per%20byte%2A%2A).

#### **12.3. I tempi di RIP**

RIP è governato da pochi timer, che spiegano i tempi di reazione osservati nella demo:

| Timer | Valore | Che cosa fa |
|---|---|---|
| aggiornamento periodico | 30 s | ogni router manda tutta la propria tabella ai vicini (crouter usa un intervallo casuale fra 25 e 35 s, per non sincronizzarsi con gli altri) |
| triggered update | subito | dopo un cambiamento il router lo annuncia senza aspettare il periodico (crouter dopo 1–4 s) |
| timeout | 180 s | se una rotta appresa non viene riconfermata per 180 s, diventa irraggiungibile (metrica 16) |
| garbage collection | 120 s | la rotta irraggiungibile resta in tabella altri 120 s, per annunciarne la scomparsa ai vicini, poi viene cancellata |

Gli stessi valori sono configurati su FRR con `timers basic 30 180 120` in [`conf/frr/r2/ripd.conf`](../conf/frr/r2/ripd.conf).

#### **12.4. RIP nella demo**

Nella demo parlano RIPv2 quattro router: crouter su R1 e FRRouting su R2, R3 e R4. C'è però un dettaglio: da R1 alla LAN di pc2 esistono **due strade della stessa lunghezza**, via R2 e via R4. Con RIP puro avrebbero la stessa metrica, e crouter sceglierebbe quella il cui annuncio arriva per primo: un comportamento corretto ma non ripetibile. Per rendere la demo deterministica, R4 aggiunge 1 alla metrica di tutto ciò che annuncia (`offset-list ALL out 1` in [`conf/frr/r4/ripd.conf`](../conf/frr/r4/ripd.conf)): la strada via R4 costa 4 invece di 3 e diventa la **riserva**, usata solo se quella via R2 si interrompe. I dettagli sono nel [capitolo 07](07-rip-e-frr.md#%2A%2A8.%20Percorsi%20a%20costo%20uguale%20e%20offset-list%20di%20R4%2A%2A).

> ✅ **Punto di sosta 3.** Devi saper: leggere una riga della tabella di crouter; applicare il longest prefix match con una rotta di default; spiegare la regola «metrica ricevuta + 1» con la catena R3 → R2 → crouter; raccontare il conteggio all'infinito e le due contromisure; dire che cosa aggiunge RIPv2 a RIPv1 e quali timer governano RIP.

---

### **13. FRRouting e il suo ruolo nel laboratorio**

> 💡 **Integrazione.** FRRouting non è trattato nel corso. Le informazioni vengono dalla documentazione ufficiale di FRR (docs.frrouting.org), dalle configurazioni in [`conf/frr/`](../conf/frr/r2/ripd.conf) e dalle catture della demo.

#### **13.1. Che cos'è FRRouting**

**FRRouting** (FRR) è una suite open source di programmi di routing per Linux, erede di Quagga, usata anche in prodotti commerciali. Non è un unico programma ma un insieme di **demoni**, cioè processi che girano in sottofondo, uno per protocollo:

- **`zebra`**: il gestore della tabella di routing. Raccoglie le rotte proposte dagli altri demoni, sceglie le migliori e le **installa nel kernel Linux**;
- **`ripd`**: il demone RIP. Parla RIP con i vicini e passa a `zebra` le rotte imparate;
- altri demoni (`ospfd`, `bgpd`…), non usati nella demo.

Si configura e si interroga con **`vtysh`**, una shell con comandi simili a quelli dei router Cisco: per esempio `show ip rip` mostra la tabella RIP del demone.

#### **13.2. Chi fa che cosa su R2, R3 e R4**

Sui router FRR il lavoro è diviso fra due attori:

- il **piano di controllo** (*control plane*), che decide le rotte, è FRR: `ripd` scambia gli annunci e `zebra` installa le rotte;
- il **piano dati** (*data plane*), che inoltra i singoli pacchetti, è il **kernel Linux**, abilitato a inoltrare con `net.ipv4.ip_forward=1` da [`test/topo.sh`](../test/topo.sh).

Lo si vede nella tabella del kernel di R2 dopo la convergenza (*reale*, [`01_convergenza.txt`](../relazione/cattura/run1/01_convergenza.txt)):

```text
$ ip netns exec r2 ip route
10.0.1.0/24 nhid 9 via 10.0.12.1 dev eth0 proto rip metric 20
10.0.4.0/24 nhid 6 via 10.0.23.2 dev eth1 proto rip metric 20
10.0.12.0/30 dev eth0 proto kernel scope link src 10.0.12.2
```

`proto rip` dice che la rotta è stata installata da FRR in seguito a RIP. Attenzione al `metric 20`: **non** è la metrica RIP (che per `10.0.1.0/24` vale 2), ma il valore di priorità Linux esposto per queste rotte nella cattura.

> 💡 **Integrazione.** Il valore costante 20 per le rotte installate da `zebra` è documentato nelle discussioni del progetto FRR (issue GitHub FRRouting/frr #4034 e #14656). La metrica RIP vera si legge con `vtysh -c "show ip rip"`.

#### **13.3. Come FRR e crouter collaborano**

crouter e FRR non condividono nulla: né codice né configurazione. Si parlano **solo con messaggi RIPv2 sul cavo**, come due router di produttori diversi. Il fatto che R2 installi `10.0.1.0/24 via 10.0.12.1`, cioè la LAN di pc1 imparata da crouter, è la prova dell'**interoperabilità**: un'implementazione indipendente e diffusa accetta i messaggi costruiti byte per byte da crouter. Viceversa, crouter impara da R2 la LAN di pc2.

| | R1 (crouter) | R2, R3, R4 (FRR) |
|---|---|---|
| Piano di controllo (RIP) | crouter, modulo [`ripd.c`](../src/ripd.c) | `ripd` + `zebra` |
| Piano dati (inoltro) | crouter, modulo [`forward.c`](../src/forward.c) | kernel Linux |
| ARP e ICMP | crouter ([`arp.c`](../src/arp.c), [`icmp.c`](../src/icmp.c)) | kernel Linux |
| Indirizzi IP delle interfacce | [`conf/r1.conf`](../conf/r1.conf) nei namespace o [`imunes/r1.conf`](../imunes/r1.conf) in IMUNES, caricati nella memoria del processo | configurati nel kernel da `topo.sh` |

---

### **14. Il sistema operativo sotto il router**

**Dal corso:** Sistemi Operativi 1: [M2 UD1 L1 — Funzioni di un sistema operativo](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L1%20-%20Funzioni%20di%20un%20sistema%20operativo.md), §2–§4; [M2 UD1 L2 — Architetture dei sistemi operativi](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L2%20-%20Architetture%20dei%20sistemi%20operativi.md), §2 e §12.3 (Linux monolitico modulare); [M2 UD1 L4 — Interfacce dei sistemi operativi](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L4%20-%20Interfacce%20dei%20Sistemi%20Operativi.md), §5–§8 (interfaccia programmativa e trap); [M3 UD1 L1 — Concetto di processo](../../../../2_Sistemi%20Operativi%201/M3_Gestione_Processore/UD1/L1%20-%20Concetto%20di%20processo.md), §3–§4; [M3 UD4 L7 — Comunicazione con socket](../../../../2_Sistemi%20Operativi%201/M3_Gestione_Processore/UD4/L7%20-%20Comunicazione%20con%20socket.md). Sistemi Operativi 2: [M1 UD3 L1 — Memoria virtuale](../../../../3_Sistemi%20Operativi%202/M1_Gestione_memoria_centrale/UD3/L1%20-%20Concetti%20e%20tecniche%20fondamentali%20della%20memoria%20virtuale.md).

#### **14.1. Programma e processo**

Un **programma** è un file: le istruzioni compilate, ferme sul disco. Il file `build/crouter` è un programma. Un **processo** è un programma **in esecuzione**: il sistema operativo lo carica in memoria, gli assegna un identificativo numerico (**PID**) e il tempo del processore, e ne tiene traccia (SO1 M3 UD1 L1, §3). Quando lanci `ip netns exec r1 ./build/crouter -c conf/r1.conf -v` nasce un processo crouter; quando premi Ctrl-C, quel processo termina.

#### **14.2. La memoria di un processo**

Ogni processo vede uno **spazio di indirizzamento** tutto suo, diviso in zone (SO1 M3 UD1 L1, §4):

- il **codice**, le istruzioni del programma;
- i **dati globali**, le variabili che esistono per tutta la vita del processo. In crouter ci sono qui la tabella di routing, la cache ARP e le strutture delle interfacce;
- lo **heap**, la memoria chiesta durante l'esecuzione con `malloc`. crouter non la usa mai: tutte le sue tabelle hanno dimensione fissa (per esempio `RIB_MAX` = 128 rotte), una scelta che elimina in partenza perdite e doppie liberazioni di memoria;
- lo **stack**, dove vivono le variabili locali delle funzioni, compresi i buffer di 2048 byte in cui crouter costruisce i frame da spedire.

Grazie alla **memoria virtuale** (SO2 M1 UD3 L1) gli indirizzi che il processo usa non sono quelli fisici della RAM: il sistema operativo li traduce, e un processo non può leggere o scrivere la memoria di un altro processo né quella del kernel.

#### **14.3. Kernel e userspace**

Il **kernel** è la parte del sistema operativo che controlla direttamente l'hardware e gira con i **privilegi massimi** del processore. Tutto il resto, cioè i programmi normali, gira in **userspace** (spazio utente), con privilegi ridotti: un processo in userspace non può accedere direttamente a una scheda di rete, alla memoria di altri processi o alle tabelle del kernel. Linux ha un kernel **monolitico modulare** (SO1 M2 UD1 L2, §12.3): driver, stack di rete e gestione dei processi stanno tutti nel kernel.

Su un sistema Linux normale l'**inoltro dei pacchetti avviene nel kernel**: è quello che succede su R2, R3 e R4.

#### **14.4. Le chiamate di sistema**

Se un programma in userspace non può toccare l'hardware, come fa crouter a ricevere e spedire frame? **Chiede al kernel**, con una **chiamata di sistema** (*system call*). Il corso spiega perché non basta una normale chiamata di funzione: il programma esegue un'istruzione speciale, una **trap** (interruzione software), che porta il processore in modalità privilegiata ed esegue il codice del kernel corrispondente; al termine il controllo torna al programma con il risultato (SO1 M2 UD1 L4, §6–§7).

Le chiamate di sistema principali che crouter usa, che leggerai nel [capitolo 02](02-c-per-reti.md):

| Chiamata | Che cosa chiede al kernel |
|---|---|
| `socket` | apri un canale per ricevere e spedire frame |
| `ioctl` | dimmi l'indice e il MAC di un'interfaccia |
| `bind` | collega il canale a una sola interfaccia |
| `setsockopt` | metti l'interfaccia in modalità promiscua |
| `select` | sospendimi finché arriva un frame o scade un tempo |
| `recvfrom` | copiami un frame ricevuto |
| `send` | trasmetti questo frame |

#### **14.5. File descriptor e socket**

Quando un processo apre un file, il kernel gli restituisce un piccolo numero intero, il **file descriptor** (fd), con cui il processo indicherà quel file nelle chiamate successive. Su Unix lo stesso meccanismo vale per molte altre risorse, comprese le comunicazioni di rete.

Un **socket** è il punto di accesso che il kernel offre a un processo per comunicare in rete (SO1 M3 UD4 L7). I socket che il corso usa negli esercizi di programmazione (M4 UD1) sono **TCP o UDP**: il kernel fa tutto il lavoro di rete, e il programma riceve e spedisce solo il contenuto applicativo. crouter usa invece un tipo di socket specifico di Linux, **`AF_PACKET`** con **`SOCK_RAW`**, che consegna e accetta **frame Ethernet completi**, header compresi: il programma riceve una copia a livello Ethernet e interpreta direttamente i protocolli che implementa. La socket lascia attivo il normale percorso di ricezione del kernel. crouter ne apre uno per ogni interfaccia, quindi tre file descriptor. I dettagli sono nel [capitolo 02](02-c-per-reti.md#%2A%2A14.%20Creare%20e%20configurare%20le%20socket%2A%2A).

#### **14.6. Che cosa significa un router in userspace**

Mettendo insieme i pezzi: crouter è un **router in userspace** perché la logica del router (decidere, riscrivere, rispondere ad ARP e ICMP, parlare RIP) sta in un processo normale, non nel kernel. Le tre porte di R1 sono attive e hanno un MAC Linux. I tre IPv4 usati nella demo sono nello stato di crouter. Il loopback del nodo resta disponibile. Il forwarding di crouter usa frame Ethernet in uscita e funziona indipendentemente da `ip_forward`. Se il processo si ferma, il percorso di transito progettato attraverso R1 viene meno. Vedi [R1-crouter in IMUNES e WSL](r1-imunes-e-wsl.md).

Il kernel però continua a fornire servizi indispensabili:

| Servizio | Che cosa fa il kernel per crouter |
|---|---|
| interfacce e driver | crea e gestisce le schede `veth` e il collegamento fra i due capi |
| namespace | isola R1 dagli altri nodi della demo ([capitolo 04](04-laboratorio.md#%2A%2A8.%20Network%20namespace%20e%20veth%20in%20pratica%2A%2A)) |
| consegna dei frame | copia ogni frame ricevuto su un'interfaccia nel socket di crouter |
| trasmissione | prende il frame passato con `send` e lo trasmette sulla scheda |
| attesa e tempo | sospende crouter in `select` e lo risveglia all'arrivo di un frame o allo scadere di un timeout |
| processi e segnali | esegue crouter, gli consegna i segnali (Ctrl-C, `SIGUSR1`) |
| memoria | gli fornisce lo spazio di indirizzamento e lo protegge dagli altri processi |

Il prezzo di questa scelta è la velocità: ogni frame viene copiato dal kernel al processo e poi dal processo al kernel, con due chiamate di sistema per pacchetto. Un router nel kernel, o in hardware, evita queste copie. Per un progetto didattico il vantaggio vale il costo: **tutto il comportamento del router è codice C leggibile**, che si può seguire riga per riga e osservare con i log, e un errore di crouter fa terminare un processo invece di bloccare il sistema.

> 📌 **In una frase, per l'orale.** «crouter implementa in userspace tutto ciò che un router fa dal livello 2 in su: legge e scrive i frame Ethernet, valida IPv4, sceglie la rotta, gestisce ARP e ICMP, inoltra e parla RIPv2. Il kernel gli fornisce soltanto le interfacce, la consegna e la trasmissione dei frame grezzi, i timer e i processi. Sugli altri router, invece, FRRouting decide le rotte e il kernel Linux inoltra i pacchetti.»

---

### **15. Riepilogo, domande e soluzioni**

#### **15.1. Riepilogo**

- La rete è organizzata a **livelli**: fisico, collegamento, rete, trasporto, applicazione. Ogni livello aggiunge il proprio header (**incapsulamento**) e chi riceve smista il contenuto con EtherType, protocollo e porta (**demultiplexing**).
- **Ethernet** porta i frame fra schede vicine; **IPv4** porta i pacchetti fra host, in modo best effort, con TTL e checksum dell'header; **ARP** traduce un IP del next hop in un MAC.
- **ICMP** porta errori e diagnostica: Echo per il ping, Time Exceeded per `traceroute`, Destination Unreachable.
- **UDP** aggiunge le porte; **TCP** aggiunge anche connessione e affidabilità. RIP usa UDP sulla porta 520 e il multicast `224.0.0.9`; TCP attraversa crouter senza essere interpretato.
- La **tabella di routing** sceglie con il **longest prefix match**. Le rotte sono connesse, statiche o dinamiche.
- **RIP** è distance vector: metrica ricevuta + 1, infinito a 16, split horizon e poisoned reverse contro i cicli, timer 30/180/120 s. RIPv2 aggiunge maschera, next hop e multicast.
- Su R2, R3 e R4 **FRR** decide le rotte e il **kernel** inoltra; su R1 **crouter** fa entrambe le cose in **userspace**, e il kernel gli fornisce interfacce, frame grezzi, timer e processi.

#### **15.2. Domande di autoverifica**

1. Perché il ping è lungo 84 byte a livello IP e 98 a livello Ethernet?
2. Che cosa significa il byte `45` all'inizio dell'header IPv4? Perché crouter non assume che l'header sia lungo 20 byte?
3. Dopo il decremento del TTL da 64 a 63 il checksum passa da `0x2843` a `0x2943`. Perché cambia proprio di `0x100`?
4. Perché RIP usa UDP e non TCP?
5. crouter inoltra una richiesta HTTP. Deve aggiornare il checksum TCP? Perché?
6. Con le rotte `10.0.0.0/8 via A` e `10.0.4.0/24 via B`, dove va un pacchetto per `10.0.4.7`? E uno per `10.0.5.7`?
7. R3 annuncia `10.0.4.0/24` a metrica 1. Con quale metrica arriva in crouter passando da R2? E passando da R4, con l'`offset-list`?
8. Che cosa sono `zebra` e `ripd`, e chi inoltra davvero i pacchetti su R2?
9. Elenca tre cose che il kernel fa per crouter e tre cose che crouter fa al posto del kernel.

#### **15.3. Soluzioni ragionate**

> [!success] Soluzione 1
> Si parte dal contenuto e si aggiungono gli header: 56 byte di dati del ping, più 8 di header ICMP fanno 64; più 20 di header IP fanno **84**, la lunghezza del pacchetto IP; più 14 di header Ethernet fanno **98**, la lunghezza del frame.

> [!success] Soluzione 2
> Il byte contiene due campi da 4 bit: la metà alta `4` è la versione (IPv4), la metà bassa `5` è l'IHL, la lunghezza dell'header in parole da 4 byte, quindi 20 byte. crouter calcola la lunghezza da IHL (`(ver_ihl & 0x0F) * 4`) perché un header con opzioni è più lungo di 20 byte: assumendo 20, leggerebbe le opzioni come se fossero l'inizio dei dati.

> [!success] Soluzione 3
> Il TTL sta nel byte alto della quinta parola di 16 bit (`0x4001`, con il protocollo nel byte basso). Passando da `0x40` a `0x3f`, la parola diventa `0x3f01`: cala di `0x100`. La somma delle parole cala dello stesso valore, da `0xd7bc` a `0xd6bc`, e il suo complemento cresce di `0x100`: da `0x2843` a `0x2943`.

> [!success] Soluzione 4
> Gli annunci RIP sono piccoli e periodici: se uno si perde, arriva il successivo dopo circa 30 s, quindi l'affidabilità di TCP non serve. Inoltre vanno a tutti i router del collegamento con un solo invio multicast, e il multicast si può fare solo con UDP: TCP collega sempre due soli estremi e richiederebbe una connessione per ogni vicino.

> [!success] Soluzione 5
> No. Il checksum TCP si calcola sul segmento e su uno pseudo-header con indirizzi IP, protocollo e lunghezza. crouter non cambia nessuno di questi valori: modifica solo il TTL e il checksum dell'header IP, che non fanno parte dello pseudo-header.

> [!success] Soluzione 6
> `10.0.4.7` è contenuto in entrambe le rotte: AND con `/8` dà `10.0.0.0`, AND con `/24` dà `10.0.4.0`. Vince il prefisso più lungo, `/24`: va a **B**. `10.0.5.7` con `/24` dà `10.0.5.0 ≠ 10.0.4.0`, quindi solo `10.0.0.0/8` lo contiene: va ad **A**.

> [!success] Soluzione 7
> Via R2: R3 annuncia 1, R2 installa e annuncia 2, crouter installa $2 + 1 = 3$. Via R4: R3 annuncia 1 a R4, R4 installa 2, ma con `offset-list ALL out 1` lo annuncia a crouter come $2 + 1 = 3$, e crouter installa $3 + 1 = 4$. Poiché 3 < 4, crouter sceglie R2; R4 resta la riserva.

> [!success] Soluzione 8
> Sono due demoni di FRRouting. `ripd` scambia gli annunci RIP con i vicini e calcola le rotte; `zebra` raccoglie le rotte dei demoni e le installa nella tabella del kernel (`proto rip`). Su R2 i pacchetti li inoltra il **kernel Linux**, abilitato con `net.ipv4.ip_forward=1`: FRR è solo il piano di controllo.

> [!success] Soluzione 9
> Il kernel: gestisce le interfacce `veth` e il namespace di R1; copia i frame ricevuti nei socket di crouter e trasmette quelli che crouter gli passa con `send`; sospende e risveglia crouter in `select` e gli consegna i segnali. crouter, al posto del kernel: risponde alle richieste ARP per i propri indirizzi; sceglie la rotta, diminuisce il TTL, aggiorna il checksum e riscrive i MAC; genera i messaggi ICMP e parla RIPv2.

---

Prossimo capitolo: [02 — C per le reti](02-c-per-reti.md), dove impari a leggere nel codice i byte che qui hai letto nelle catture.
