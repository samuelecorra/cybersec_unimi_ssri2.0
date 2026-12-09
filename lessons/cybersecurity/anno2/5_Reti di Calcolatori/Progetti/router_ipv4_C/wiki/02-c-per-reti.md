# **Capitolo 02 — C per le reti, dai byte di un frame alle chiamate di sistema**

I nomi delle porte e i MAC degli esempi di questo capitolo appartengono alla demo con namespace Linux (WSL o Lima). In IMUNES i link e gli IPv4 sono gli stessi, mentre R1 usa `eth0` verso pc1, `eth1` verso R2 ed `eth2` verso R4. Vedi [R1-crouter in IMUNES e WSL](r1-imunes-e-wsl.md).

[← Indice](README.md) · Prerequisiti: [capitolo 00](00-fondamenti-reti.md), [capitolo 01](01-protocolli-e-sistema.md) · Tempo: 4–5 ore, in tre sedute, più la consultazione · Capitolo successivo: [03 — Dal frame ai byte, esercizi di lettura](03-esercizi-byte.md)

> 💡 **Come usare questo capitolo.** Qui si legge il C **sulla carta**: non serve compilare nulla né avviare il laboratorio. Si parte da come un programma vede i byte di un frame e si arriva alle chiamate di sistema con cui crouter riceve, trasmette e aspetta i frame. Ogni gruppo di argomenti segue lo stesso schema: prima un esempio piccolo e autonomo, poi la riga reale di crouter, citata dal suo file in `src/`.
>
> - **Prima seduta (1,5–2 ore):** sezioni 1–7, cioè byte, tipi, esadecimale, puntatori, struct, padding, cautele e byte order, fino al punto di sosta 1.
> - **Seconda seduta (1–1,5 ore):** sezioni 8–13, cioè operatori bit a bit, memoria, testo, file, organizzazione del codice ed errori, fino al punto di sosta 2.
> - **Terza seduta (1,5 ore):** sezioni 14–17, cioè socket, ricezione e trasmissione, `select`, segnali e tempo, fino al punto di sosta 3.
> - **Consultazione:** la [sezione 19](#%2A%2A19.%20Indice%20dei%20simboli%2A%2A) è un indice che, dal simbolo letto nel codice, porta alla sua spiegazione.
>
> Gli output marcati *reale* vengono dalle catture della demo oppure da piccoli programmi di prova compilati il 7/12/2026 con gcc 11.4 su WSL2 (Ubuntu 22.04, x86_64); quelli marcati *esempio* sono illustrativi. Le informazioni prese dalle pagine di manuale Linux sono segnate come **integrazione**, con il nome della pagina: `packet(7)` è la pagina `packet` della sezione 7 del manuale, che si legge con `man 7 packet`.

### **Indice del capitolo**

1. [Come un programma C vede un frame](#%2A%2A1.%20Come%20un%20programma%20C%20vede%20un%20frame%2A%2A)
2. [Tipi interi a larghezza fissa](#%2A%2A2.%20Tipi%20interi%20a%20larghezza%20fissa%2A%2A)
3. [L'esadecimale nel codice](#%2A%2A3.%20L'esadecimale%20nel%20codice%2A%2A)
4. [Puntatori, buffer e lunghezze](#%2A%2A4.%20Puntatori,%20buffer%20e%20lunghezze%2A%2A)
5. [Strutture sovrapposte ai byte](#%2A%2A5.%20Strutture%20sovrapposte%20ai%20byte%2A%2A)
6. [Padding, allineamento e cautele](#%2A%2A6.%20Padding,%20allineamento%20e%20cautele%2A%2A)
7. [Byte order e le funzioni di conversione](#%2A%2A7.%20Byte%20order%20e%20le%20funzioni%20di%20conversione%2A%2A)
8. [Operatori bit a bit](#%2A%2A8.%20Operatori%20bit%20a%20bit%2A%2A)
9. [Blocchi di memoria, memcpy, memset e memcmp](#%2A%2A9.%20Blocchi%20di%20memoria,%20memcpy,%20memset%20e%20memcmp%2A%2A)
10. [Testo e indirizzi](#%2A%2A10.%20Testo%20e%20indirizzi%2A%2A)
11. [File di configurazione e log](#%2A%2A11.%20File%20di%20configurazione%20e%20log%2A%2A)
12. [Come è organizzato il codice](#%2A%2A12.%20Come%20è%20organizzato%20il%20codice%2A%2A)
13. [Errori delle chiamate di sistema](#%2A%2A13.%20Errori%20delle%20chiamate%20di%20sistema%2A%2A)
14. [Creare e configurare le socket](#%2A%2A14.%20Creare%20e%20configurare%20le%20socket%2A%2A)
15. [Ricevere e trasmettere frame](#%2A%2A15.%20Ricevere%20e%20trasmettere%20frame%2A%2A)
16. [Attendere gli eventi con select](#%2A%2A16.%20Attendere%20gli%20eventi%20con%20select%2A%2A)
17. [Segnali, tempo e numeri casuali](#%2A%2A17.%20Segnali,%20tempo%20e%20numeri%20casuali%2A%2A)
18. [Riepilogo, domande e soluzioni](#%2A%2A18.%20Riepilogo,%20domande%20e%20soluzioni%2A%2A)
19. [Indice dei simboli](#%2A%2A19.%20Indice%20dei%20simboli%2A%2A)

---

### **1. Come un programma C vede un frame**

**Dal corso:** [M4 UD1 L1 — Interfaccia di programmazione di TCP/IP](../../../M4_Tecniche_programmazione_distribuita/UD1/L1%20-%20Interfaccia%20di%20programmazione%20di%20TCP%20IP.md), §3 «Cos'è un socket» e §4 «Una interfaccia a basso livello». I campi del frame sono in [capitolo 01, sezione 2.2](01-protocolli-e-sistema.md#%2A%2A2.2.%20Il%20ping%20incapsulato,%20byte%20per%20byte%2A%2A) e [sezione 3.1](01-protocolli-e-sistema.md#%2A%2A3.1.%20I%20campi%20che%20crouter%20legge%20e%20scrive%2A%2A).

#### **1.1. Una fila di numeri da 0 a 255**

Su pc1 lanci `ping 10.0.4.100`. Il pacchetto arriva sull'interfaccia `eth1` di R1, dove gira crouter. Per il programma quel pacchetto è soltanto una **fila di 98 numeri**, ognuno fra 0 e 255: i primi 14 sono l'header Ethernet, i successivi 20 l'header IPv4, poi vengono gli 8 byte dell'header ICMP e i 56 byte di dati del ping. crouter deve chiedersi: «È IPv4 o ARP?», «A chi è destinato?», «Quanto vale il TTL?». Per rispondere deve guardare dentro quella fila **nel punto giusto** e **nel modo giusto**.

La memoria di un processo è anch'essa una lunga fila di byte, ognuno con il suo **indirizzo**, cioè il numero della casella. Quando il kernel consegna un frame a crouter, copia i 98 byte in 98 caselle consecutive di un array. Da quel momento «leggere il TTL» significa «leggere la casella numero 22 dell'array»; «leggere l'EtherType» significa «leggere le caselle 12 e 13 e combinarle in un numero a 16 bit».

Le due domande di tutto il capitolo sono quindi:

1. **dove** sta un campo, cioè a quale offset del frame e quanti byte occupa;
2. **come** si interpretano quei byte, cioè di che tipo è il numero e in quale ordine stanno i byte.

#### **1.2. Dalla cattura agli indici dell'array**

Questo è l'Echo Request di pc1 catturato in ingresso su `eth1` di R1 (*reale*, [`relazione/cattura/run1/02_pacchetto.txt`](../relazione/cattura/run1/02_pacchetto.txt)):

```text
17:17:26.699476 02:00:00:0a:00:01 > 02:00:00:01:00:01, ethertype IPv4 (0x0800), length 98: (tos 0x0, ttl 64, id 63646, offset 0, flags [DF], proto ICMP (1), length 84)
    10.0.1.100 > 10.0.4.100: ICMP echo request, id 24607, seq 1, length 64
	0x0000:  4500 0054 f89e 4000 4001 2843 0a00 0164
	0x0010:  0a00 0464 0800 5919 601f 0001 16dc 166b
```

Con l'opzione `-x`, `tcpdump` stampa i byte **a partire dall'header IP**: l'header Ethernet non compare nel dump, ma i suoi tre campi sono scritti in chiaro nella prima riga (i due MAC e `0x0800`). I numeri a sinistra (`0x0000`, `0x0010`) sono l'offset in esadecimale dall'inizio dell'IP; ogni gruppo di quattro cifre sono due byte. Per passare dall'offset del dump all'indice nell'array del frame si somma 14:

| Indice nel frame | Byte | Campo | Da dove viene |
|---|---|---|---|
| 0–5 | `02 00 00 01 00 01` | MAC di destinazione, R1 `eth1` | prima riga |
| 6–11 | `02 00 00 0a 00 01` | MAC di origine, pc1 | prima riga |
| 12–13 | `08 00` | EtherType IPv4 | prima riga |
| 14 | `45` | versione e IHL | dump, offset `0x00` |
| 16–17 | `00 54` | lunghezza totale | dump, offset `0x02` |
| 22 | `40` | TTL | dump, offset `0x08` |
| 23 | `01` | protocollo | dump, offset `0x09` |
| 24–25 | `28 43` | checksum | dump, offset `0x0a` |
| 26–29 | `0a 00 01 64` | IP di origine | dump, offset `0x0c` |
| 30–33 | `0a 00 04 64` | IP di destinazione | dump, offset `0x10` |
| 34 | `08` | tipo ICMP, 8 = Echo Request | dump, offset `0x14` |

Il significato dei campi è spiegato nel [capitolo 01, sezione 4.2](01-protocolli-e-sistema.md#%2A%2A4.2.%20L'header%20IPv4%20campo%20per%20campo%2A%2A). Qui ci interessa come il C arriva a quei byte. Esercizi di lettura su questo frame e su un messaggio RIP sono nel [capitolo 03](03-esercizi-byte.md).

#### **1.3. Il viaggio del frame dentro crouter**

Ecco, in ordine, che cosa succede a quei 98 byte e in quale sezione trovi il C che serve per capirlo:

1. il kernel sveglia crouter, che stava aspettando in `select`, perché sulla socket di `eth1` c'è un frame ([sezione 16](#%2A%2A16.%20Attendere%20gli%20eventi%20con%20select%2A%2A));
2. `recvfrom` copia il frame nell'array `frame` e restituisce la lunghezza 98 ([sezione 15](#%2A%2A15.%20Ricevere%20e%20trasmettere%20frame%2A%2A));
3. `handle_frame` controlla che i byte bastino, legge l'EtherType e lo converte con `ntohs` ([sezioni 4](#%2A%2A4.%20Puntatori,%20buffer%20e%20lunghezze%2A%2A), [6](#%2A%2A6.%20Padding,%20allineamento%20e%20cautele%2A%2A) e [7](#%2A%2A7.%20Byte%20order%20e%20le%20funzioni%20di%20conversione%2A%2A));
4. sovrappone una `struct ipv4_hdr` ai byte 14–33 e ne legge i campi ([sezione 5](#%2A%2A5.%20Strutture%20sovrapposte%20ai%20byte%2A%2A)), anche con gli operatori bit a bit ([sezione 8](#%2A%2A8.%20Operatori%20bit%20a%20bit%2A%2A));
5. `forward_ip` modifica TTL, checksum e MAC **dentro lo stesso array**, con `memcpy` per i MAC ([sezione 9](#%2A%2A9.%20Blocchi%20di%20memoria,%20memcpy,%20memset%20e%20memcmp%2A%2A));
6. `send` passa l'array al kernel, che lo trasmette su `eth2` ([sezione 15](#%2A%2A15.%20Ricevere%20e%20trasmettere%20frame%2A%2A)).

Il percorso completo nel codice di crouter, funzione per funzione, è l'argomento dei capitoli [05](05-avvio-e-frame.md) e [06](06-inoltro.md). Qui imparerai a leggere ogni singola riga.

#### **1.4. Come leggere un prototipo**

Il riferimento di ogni funzione è dato con il suo **prototipo**, cioè la dichiarazione che ne indica nome, tipo dei parametri e tipo del valore restituito. Per esempio:

```c
ssize_t recvfrom(int sockfd, void *buf, size_t len, int flags,
                 struct sockaddr *src_addr, socklen_t *addrlen);
```

Si legge così: `recvfrom` restituisce un `ssize_t` (un intero con segno, sezione 2) e riceve sei argomenti. I parametri sono di tre generi diversi, e riconoscerli è metà del lavoro:

- **di ingresso**: il chiamante dà un valore che la funzione usa, come `sockfd`, `len` e `flags`;
- **di uscita**: il chiamante passa l'**indirizzo** di una sua variabile o di un suo buffer, e la funzione ci scrive il risultato, come `buf` (i byte ricevuti) e `src_addr` (da dove sono arrivati);
- **valore-risultato**: in ingresso dicono qualcosa alla funzione e in uscita vengono aggiornati, come `addrlen`, che prima della chiamata contiene la dimensione della struttura e dopo la dimensione effettivamente scritta.

Ogni scheda di questo capitolo indica: l'**header** da includere, il **prototipo**, il significato di **ogni argomento**, il **valore restituito**, gli **effetti** (che cosa cambia in memoria, nel kernel o fuori dal processo), gli **errori pertinenti** a crouter e il punto di **crouter** in cui la funzione è usata.

**Esercizio 1.1.** Nella cattura della demo il pacchetto esce da crouter con i primi byte `4500 0054 f89e 4000 3f01 2943`. Quanto valgono TTL, protocollo e checksum? E che cosa leggerebbe il programma nel campo «lunghezza totale» **senza** conversione, su una CPU x86?

> [!success] Soluzione 1.1
> Si contano i byte dall'inizio dell'header IP: il TTL è il byte 8 (`3f`), il protocollo il byte 9 (`01`), il checksum i byte 10–11 (`29 43`). Quindi TTL `0x3f` = 3 × 16 + 15 = 63, protocollo 1 = ICMP, checksum `0x2943`. La lunghezza totale in memoria è la coppia di byte `00 54`: letta direttamente come intero a 16 bit su una CPU little-endian vale `0x5400` = 21504 invece di `0x0054` = 84. È per questo che il codice scrive `ntohs(ih->tot_len)`; il motivo preciso è nella [sezione 7](#%2A%2A7.%20Byte%20order%20e%20le%20funzioni%20di%20conversione%2A%2A).

---

### **2. Tipi interi a larghezza fissa**

**Dal corso:** Il corso di Reti dà per acquisito il C. [M4 UD1 L5 — Codifica degli indirizzi](../../../M4_Tecniche_programmazione_distribuita/UD1/L5/L5%20-%20Codifica%20degli%20indirizzi.md), §3, osserva però che la porta di `sockaddr_in` è un intero **di 16 bit senza segno**, «esattamente lo spazio disponibile nei 16 bit dell'header TCP e UDP»: è la stessa esigenza di questa sezione. Il resto è un'**integrazione** basata sullo standard C99 (`<stdint.h>`, `<stdbool.h>`).

#### **2.1. Perché int non basta**

Il tipo `int` del C ha la dimensione «comoda per la macchina»: lo standard garantisce solo che abbia almeno 16 bit (su x86_64 ne ha 32), e ha il segno. Per un pacchetto è inaccettabile: il TTL è **esattamente un byte senza segno**, una porta UDP **esattamente 16 bit**. Con un tipo che cambia dimensione da una macchina all'altra la struct non combacerebbe più con i byte.

Anche il segno conta. Un byte con il bit più alto a 1 vale 128 o più se letto **senza segno**, ma diventa negativo se letto **con segno**. Prova reale:

```c
int8_t  sc = (int8_t)0xC0;
uint8_t uc = 0xC0;
printf("0xC0: int8_t %d uint8_t %u\n", sc, uc);
```

```text
0xC0: int8_t -64 uint8_t 192
```

`0xC0` è proprio il TOS che crouter mette negli annunci RIP. Letto come `int8_t` sarebbe -64: un valore senza senso per un campo di protocollo.

#### **2.2. uint8_t, uint16_t, uint32_t**

L'header `<stdint.h>` (C99) fornisce gli **interi a larghezza fissa**, ed è per questo che [`common.h`](../src/common.h) lo include:

```c
#include <stdint.h>      /* interi a larghezza fissa: uint8_t/uint16_t/...   */
```

| Tipo | Bit | Valori | Esempi in crouter |
|---|---:|---|---|
| `uint8_t` | 8 | 0 … 255 | `ttl`, `proto`, `uint8_t mac[6]`, l'array `frame` |
| `uint16_t` | 16 | 0 … 65535 | `ethertype`, `tot_len`, porte UDP, checksum |
| `uint32_t` | 32 | 0 … 4294967295 | `saddr`, `daddr`, maschere, metriche RIP |
| `int8_t` | 8 | −128 … 127 | non usato: solo nell'esempio qui sopra |

Il nome si legge così: `u` = *unsigned*, senza segno; il numero è la larghezza in bit; `_t` è il suffisso convenzionale dei tipi definiti con `typedef`. Il nome del tipo **promette** la dimensione: un `uint16_t` occupa 2 byte su qualunque macchina.

#### **2.3. bool, size_t, ssize_t, socklen_t e time_t**

Accanto agli interi a larghezza fissa, crouter usa alcuni tipi con un **significato**. Le dimensioni sono state misurate con `sizeof` su x86_64 (*reale*):

| Tipo | Header | Dimensione | Che cosa rappresenta | Dove lo usa crouter |
|---|---|---:|---|---|
| `bool`, `true`, `false` | `<stdbool.h>` | 1 | vero o falso | `bool rip;` in `struct iface`, `in_use` delle tabelle, `to_us`, `bcast` in `handle_frame`, il risultato di `ipv4_valid` |
| `size_t` | `<stddef.h>`, `<string.h>`, `<stdio.h>` | 8 | una dimensione o una lunghezza in byte, senza segno; è il tipo di `sizeof` | ogni `len`, `ihl`, `plen` |
| `ssize_t` | `<sys/types.h>`, `<unistd.h>` | 8 | come `size_t`, ma **con segno**, per le funzioni che restituiscono -1 in caso di errore | il risultato di `recvfrom` e di `netio_recv` |
| `socklen_t` | `<sys/socket.h>` | 4 | la dimensione di una struttura indirizzo | `socklen_t fl = sizeof from;` in `netio_recv` |
| `time_t` | `<time.h>` | 8 | un istante o una durata in secondi | `mono_now`, i timer di RIP e ARP |
| `int` | nessuno | 4 | intero con segno «naturale» | file descriptor, indici di interfaccia, codici di ritorno |

Prima di C99 il vero e il falso si scrivevano con gli interi: 0 è falso, qualunque altro valore è vero. Le condizioni del C funzionano ancora così: `if (!tok)` è vero quando il puntatore `tok` vale `NULL`, cioè 0.

#### **2.4. Conversioni implicite, cast e promozione a int**

Quando un'espressione mescola tipi diversi, il C li **converte** secondo regole fisse. Due regole contano per crouter.

**Il cast esplicito.** Un **cast** è il nome di un tipo fra parentesi davanti a un valore: `(size_t)x` dice «tratta `x` come `size_t`». In crouter i cast sui valori servono a rendere esplicito un cambio di tipo:

```c
    size_t   ihl = (size_t)(ih->ver_ihl & 0x0F) * 4;
```

(da `handle_frame` in [`main.c`](../src/main.c)): il nibble letto da un `uint8_t` diventa una lunghezza `size_t`. In `send_packet` di [`ripd.c`](../src/ripd.c) succede il contrario:

```c
    ih->tot_len  = htons((uint16_t)(20 + 8 + plen));
```

`plen` è un `size_t` a 64 bit, `htons` vuole un `uint16_t`: il cast dichiara che il valore viene **troncato** a 16 bit. Qui è sicuro, perché un messaggio RIP è lungo al massimo 4 + 25 × 20 = 504 byte.

**La promozione a int.** Prima di quasi ogni operazione aritmetica o bit a bit, i tipi più piccoli di `int` (come `uint8_t` e `uint16_t`) vengono **promossi** a `int`. Di solito non si nota, ma con l'operatore `~` (che inverte tutti i bit, sezione 8) sì. Prova reale con il valore che compare in `ipv4_ttl_dec`:

```c
uint16_t m = 0x4001;
printf("~m come int = %d (0x%08x); (uint16_t)~m = 0x%04x\n", ~m, (unsigned)~m, (uint16_t)~m);
```

```text
~m come int = -16386 (0xffffbffe); (uint16_t)~m = 0xbffe
```

`~m` non è `0xbffe`: `m` è stato promosso a `int` a 32 bit, e l'inversione ha acceso anche i 16 bit alti. Per questo [`parse.c`](../src/parse.c) riporta esplicitamente il risultato a 16 bit:

```c
    sum += (uint16_t)~m;                            /* + ~m                       */
```

Senza quel cast la somma del checksum riceverebbe `0xffffbffe` e il risultato sarebbe sbagliato. Il conto completo di questa funzione è nel [capitolo 03](03-esercizi-byte.md).

**Esercizio 2.1.**

1. Quale tipo useresti per una lunghezza calcolata in byte, per il valore restituito da `recvfrom` e per un indirizzo MAC?
2. Perché `netio_recv` restituisce `ssize_t` e non `size_t`?
3. Che cosa vale `(uint8_t)300`?

> [!success] Soluzione 2.1
> 1. Una lunghezza è un `size_t` (è il tipo di `sizeof` e di tutti i parametri `len` delle funzioni di libreria). Il risultato di `recvfrom` è un `ssize_t`, perché può essere -1. Un MAC è un array di sei byte senza segno, `uint8_t mac[6]`.
> 2. Perché la funzione deve poter segnalare un errore con un numero negativo, come la `recvfrom` che chiama. In crouter in realtà `netio_recv` restituisce 0 quando non c'è nulla da leggere e non restituisce mai -1, ma mantiene il tipo per coerenza con `recvfrom`.
> 3. Un `uint8_t` tiene solo gli 8 bit bassi: 300 = 256 + 44, quindi `(uint8_t)300` = 44. È la stessa perdita che il cast `(uint16_t)` dichiara in `send_packet`, dove però il valore sta comodamente in 16 bit.

---

### **3. L'esadecimale nel codice**

**Dal corso:** Il binario e l'esadecimale di base sono nel [capitolo 00, sezione 2.5](00-fondamenti-reti.md#%2A%2A2.5.%20L'esadecimale,%20una%20scrittura%20compatta%20del%20binario%2A%2A). Questa sezione aggiunge solo come si scrivono e si stampano nel C.

#### **3.1. Una cifra, quattro bit**

Nelle reti i byte si scrivono in **esadecimale** (base 16), con le cifre `0`–`9` e `a` = 10 … `f` = 15; in C si usa il prefisso `0x`, maiuscole e minuscole sono equivalenti (`0x3f` = `0x3F`). Il vantaggio: **una cifra esadecimale corrisponde a 4 bit** (un *nibble*), quindi un byte sono sempre due cifre.

| Esa | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | a | b | c | d | e | f |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Bit | 0000 | 0001 | 0010 | 0011 | 0100 | 0101 | 0110 | 0111 | 1000 | 1001 | 1010 | 1011 | 1100 | 1101 | 1110 | 1111 |

#### **3.2. Conversioni a mano**

- **Esa → decimale, un byte:** prima cifra × 16 + seconda. `0x54` = 5 × 16 + 4 = **84**; `0x40` = **64**; `0x3f` = 3 × 16 + 15 = **63**.
- **Esa → decimale, due byte:** byte alto × 256 + byte basso. `0x0802` = 8 × 256 + 2 = **2050**; `0xf89e` = 248 × 256 + 158 = **63646** (l'`id` del ping della cattura).
- **Decimale → esa:** si divide per 256. 520 = 2 × 256 + 8 → **`0x0208`**. 2048 = 8 × 256 + 0 → **`0x0800`**.
- **Esa → binario:** si sostituisce ogni cifra. `0x45` → `0100 0101` (nibble alto 4, basso 5: il primo byte di ogni header IPv4). `0x1FFF` → `0001 1111 1111 1111` (13 bit bassi a 1).

#### **3.3. Costanti esadecimali in crouter**

Una costante scritta in esadecimale è un numero come un altro: `0x0800` e `2048` sono lo stesso valore. Si sceglie l'esadecimale quando conta **la forma dei bit**, non la quantità. Le costanti che incontrerai:

| Costante | Dove | Significato |
|---|---|---|
| `0x0800`, `0x0806` | `ETHERTYPE_IPV4`, `ETHERTYPE_ARP` in [`common.h`](../src/common.h) | EtherType di IPv4 e ARP, in host order |
| `0x45` | `ih->ver_ihl = 0x45;` in `send_packet` e `icmp_send_error` | versione 4, IHL 5 |
| `0xC0` | `ih->tos = 0xC0;` in `send_packet` | TOS degli annunci RIP |
| `0x0F`, `0x1FFF` | `handle_frame`, `ipv4_valid` | maschere: 4 bit bassi, 13 bit bassi |
| `0xFF` | `memset(eh->dst, 0xFF, 6);` in `send_request` di [`arp.c`](../src/arp.c) | ogni byte del MAC broadcast |
| `0xFFFFFFFFu` | `handle_frame`, `process_entry` | 32 bit a 1: broadcast `255.255.255.255`, maschera piena |
| `0xE0000000u` | `process_entry` | `224.0.0.0`, inizio del multicast |
| `0xE0000009u` | `RIP_MCAST_HOST` in [`ripd.h`](../src/ripd.h) | `224.0.0.9` in host order |
| `{ 0x01, 0x00, 0x5e, 0x00, 0x00, 0x09 }` | `RIP_MCAST_MAC` in [`ripd.c`](../src/ripd.c) | il MAC multicast di `224.0.0.9` |

Il suffisso `u` (`0xFFFFFFFFu`) rende la costante **senza segno** (`unsigned int`): i confronti con un `uint32_t` restano fra valori senza segno e non ci sono avvisi del compilatore.

#### **3.4. Stampare in esadecimale**

La funzione `printf` (sezione 11) stampa in esadecimale con la conversione `%x`. Fra `%` e `x` si può indicare la larghezza minima, e uno `0` iniziale chiede di riempire con zeri: `%02x` stampa sempre due cifre (`0a`, non `a`), `%04x` quattro, `%08x` otto. È il formato di `mac_str` in [`common.h`](../src/common.h):

```c
    snprintf(buf[i], sizeof buf[i], "%02x:%02x:%02x:%02x:%02x:%02x",
             m[0], m[1], m[2], m[3], m[4], m[5]);
```

Due MAC della demo formattati da `mac_str` in una prova (*reale*):

```text
mac 02:00:00:01:00:01 02:00:00:0a:00:01
```

Con `%x` senza larghezza il secondo MAC sarebbe diventato `2:0:0:a:0:1`: corretto, ma illeggibile e diverso da come lo stampa `tcpdump`.

**Esercizio 3.1.**

1. Scrivi in esadecimale 63, 64 e 520.
2. Che cosa stampa `printf("%02x %04x", 10, 520)`?
3. Perché `RIP_MCAST_HOST` si scrive `0xE0000009u` e non `3758096393u`, che è lo stesso numero?

> [!success] Soluzione 3.1
> 1. 63 = 3 × 16 + 15 = `0x3f`; 64 = 4 × 16 = `0x40`; 520 = 2 × 256 + 8 = `0x0208`.
> 2. `0a 0208`: 10 in esadecimale è `a`, riempito a due cifre; 520 è `208`, riempito a quattro cifre.
> 3. Perché in esadecimale si leggono i quattro ottetti: `E0` = 224, `00`, `00`, `09` = 9, cioè `224.0.0.9`. Il decimale `3758096393` è lo stesso valore ma non dice nulla a chi legge il codice.

---

### **4. Puntatori, buffer e lunghezze**

**Dal corso:** Dove vivono le variabili locali di una funzione è spiegato in Sistemi Operativi 1, [M1 UD1 L2 — Chiamate di procedura e risposta alle interruzioni](../../../../2_Sistemi%20Operativi%201/M1_Architettura_del_calcolatore/UD1/L2%20-%20Chiamate%20di%20procedura%20e%20risposta%20alle%20interruzioni.md), §4 «Gestione del contesto e dello stack». Le zone di memoria di un processo sono nel [capitolo 01, sezione 14.2](01-protocolli-e-sistema.md#%2A%2A14.2.%20La%20memoria%20di%20un%20processo%2A%2A). Puntatori e aritmetica dei puntatori sono un'**integrazione** di C di base.

#### **4.1. Il buffer del frame**

Un **buffer** è una zona di memoria in cui depositare dati; per un frame è un array di byte. In [`main.c`](../src/main.c):

```c
    static uint8_t frame[FRAME_BUF_SZ];
```

con le costanti di [`common.h`](../src/common.h):

```c
#define FRAME_BUF_SZ 2048  /* buffer di un frame: > MTU 1500 + header, con margine */
#define ETH_HDR_LEN  14    /* dimensione dell'header Ethernet: 6+6+2 byte    */
```

Il frame più grande atteso è 1500 + 14 = 1514 byte; 2048 lascia margine. Il buffer è unico e **riusato** per ogni frame: `netio_recv` ci scrive, `handle_frame` lo legge e a volte lo modifica sul posto. `sizeof frame` vale 2048 (*reale*): applicato a un array, `sizeof` dà la dimensione in byte dell'intero array. Per questo il buffer si passa sempre insieme alla sua dimensione:

```c
                    while ((n = netio_recv(&rt.ifaces[i], frame, sizeof frame)) > 0)
```

#### **4.2. Il puntatore**

Un **puntatore** è una variabile che contiene un **indirizzo di memoria**. Il suo tipo dice che cosa ci si aspetta di trovare a quell'indirizzo: `uint8_t *` punta a un byte, `struct ipv4_hdr *` a un header IPv4. Tre operatori:

- `&x` è l'indirizzo di `x`; serve a passare una variabile a una funzione che la deve riempire, come in `ioctl(fd, SIOCGIFINDEX, &ifr)`;
- `*p` è il contenuto all'indirizzo `p`;
- `p->campo` è il campo della struct puntata da `p`, cioè un modo breve di scrivere `(*p).campo`.

Il nome di un array, usato in un'espressione, diventa il puntatore al suo primo elemento: `frame` vale quanto `&frame[0]`. Un esempio piccolo (*esempio*):

```c
uint8_t buf[4] = { 0x0a, 0x00, 0x01, 0x64 };   /* 10.0.1.100 */
uint8_t *p = buf;          /* p punta a buf[0]                        */
uint8_t *q = buf + 3;      /* q punta a buf[3]                        */
/* *p vale 0x0a, *q vale 0x64, q - p vale 3, p[3] è lo stesso di *q   */
```

Il puntatore speciale `NULL` non punta a nulla: le funzioni lo restituiscono per dire «non trovato» o «errore» (`fopen`, `strtok`, `rib_lookup`).

#### **4.3. L'aritmetica dei puntatori**

Sommare `n` a un puntatore lo sposta in avanti di **`n` elementi del tipo puntato**. Con `uint8_t *` un elemento è un byte, quindi `frame + ETH_HDR_LEN` è l'indirizzo del primo byte dopo l'header Ethernet, cioè l'inizio di IPv4. In `handle_frame` di [`main.c`](../src/main.c):

```c
    if (!ipv4_valid(frame + ETH_HDR_LEN, len - ETH_HDR_LEN)) {
```

Il passo dipende dal tipo. Se `uh` è uno `struct udp_hdr *`, e la struct è lunga 8 byte, `uh + 8` avanza di 8 struct, cioè di 64 byte. Misura reale:

```text
uh+8 -> +64 byte, (uint8_t*)uh+8 -> +8 byte
```

Per questo `ripd_input` in [`ripd.c`](../src/ripd.c) converte prima a puntatore a byte:

```c
    struct rip_hdr   *rh = (struct rip_hdr *)((uint8_t *)uh + 8);
    struct rip_entry *re = (struct rip_entry *)((uint8_t *)rh + 4);
```

Quando il passo per elemento è proprio quello che serve, è comodo: `re[i]` è la i-esima voce RIP, 20 byte dopo la precedente, perché `re` è un puntatore a `struct rip_entry`, lunga 20 byte.

#### **4.4. Due lunghezze diverse, capienza e dati validi**

Con un buffer ci sono sempre **due** lunghezze, e confonderle è l'errore più comune:

- la **capienza**, cioè quanti byte il buffer può contenere: 2048, il `sz` passato a `netio_recv`;
- la lunghezza dei **dati validi**, cioè quanti byte sono stati davvero scritti: il numero restituito da `recvfrom`, che `handle_frame` riceve come `len`.

Dentro i dati validi ci sono poi le lunghezze **dichiarate dagli header**: `tot_len` di IP, `len` di UDP, IHL. Per il ping della cattura:

| Grandezza | Valore | Chi la stabilisce |
|---|---:|---|
| capienza di `frame` | 2048 | crouter, `FRAME_BUF_SZ` |
| `len`, byte ricevuti | 98 | il kernel, valore restituito da `recvfrom` |
| `tot_len`, lunghezza IP dichiarata | 84 | il mittente, nell'header IP |
| `ihl`, lunghezza dell'header IP | 20 | il mittente, nel nibble basso di `ver_ihl` |

Si legge solo dentro i dati validi, e ci si fida di una lunghezza dichiarata solo dopo averla confrontata con quella dei dati validi: è la regola della [sezione 6](#%2A%2A6.%20Padding,%20allineamento%20e%20cautele%2A%2A). Per questo quasi tutte le funzioni di crouter che lavorano su un frame ricevono la **coppia** puntatore e lunghezza, per esempio `handle_frame(struct router *rt, int ifidx, uint8_t *frame, size_t len)`.

#### **4.5. Il trabocchetto di size_t**

`size_t` è senza segno: non può diventare negativo. Se si sottrae un numero più grande, il risultato **gira intorno** e diventa enorme. Prova reale:

```c
size_t len = 10;
printf("len - 14 con len=10 -> %zu\n", len - 14);
```

```text
len - 14 con len=10 -> 18446744073709551612
```

È il motivo per cui `handle_frame` controlla la lunghezza **prima** di sottrarre:

```c
    if (len < ETH_HDR_LEN)                   /* nemmeno un header Ethernet   */
        return;
```

Senza quel controllo, un frame di 10 byte farebbe chiamare `ipv4_valid(frame + 14, 18446744073709551612)`: la funzione crederebbe di avere a disposizione miliardi di byte e leggerebbe oltre il buffer. Lo stesso schema torna in `ripd_input`, dove `(plen - 4)` è sicuro solo perché prima si è verificato `udp_len < 8 + 4`, e in `icmp_input`, dove `ntohs(ih->tot_len) - ihl` è sicuro perché `ipv4_valid` ha già garantito `tot >= ihl`.

**Esercizio 4.1.**

1. Se `p` è un `uint8_t *` che vale `frame` e `ih` è `(struct ipv4_hdr *)(frame + 14)`, quanto vale `(uint8_t *)(ih + 1) - frame`?
2. Perché `handle_frame` riceve `len` e non usa `sizeof frame`?
3. In `ripd_input`, perché non si può spostare il controllo `udp_len < 8 + 4` dopo il calcolo di `plen - 4`?

> [!success] Soluzione 4.1
> 1. `ih + 1` avanza di una `struct ipv4_hdr`, cioè di 20 byte, a partire dall'offset 14: l'indirizzo risultante è `frame + 34`, quindi la differenza vale 34. È l'inizio dell'header ICMP o UDP quando IHL vale 5.
> 2. Perché `sizeof frame` è la capienza (2048), non la quantità di dati validi. Il frame del ping è lungo 98 byte: dal byte 98 in poi il buffer contiene i resti di frame precedenti.
> 3. Perché `plen` è un `size_t`: con `udp_len` minore di 12, `plen` sarebbe minore di 4 e `plen - 4` girerebbe intorno a un numero enorme. Il controllo deve venire prima, per escludere i valori che renderebbero la sottrazione insensata.

---

### **5. Strutture sovrapposte ai byte**

**Dal corso:** [M4 UD1 L5 — Codifica degli indirizzi](../../../M4_Tecniche_programmazione_distribuita/UD1/L5/L5%20-%20Codifica%20degli%20indirizzi.md), §2–§3: la Socket Library descrive gli indirizzi con le struct `sockaddr` e `sockaddr_in` e passa dall'una all'altra con un cast. crouter usa la stessa tecnica sui byte dei pacchetti. I campi dei protocolli sono nel [capitolo 01](01-protocolli-e-sistema.md#%2A%2A4.2.%20L'header%20IPv4%20campo%20per%20campo%2A%2A).

#### **5.1. Una struct è una mappa di offset**

Leggere il TTL come «il byte 22 del frame» funziona, ma è illeggibile. Una `struct` raggruppa più campi con un nome ciascuno; il compilatore assegna a ogni campo un **offset** fisso dall'inizio della struct. Se si dichiara una struct con **gli stessi campi, nello stesso ordine e della stessa dimensione** di un header, la struct diventa una mappa leggibile dei suoi byte.

La macro `offsetof(tipo, campo)` di `<stddef.h>` restituisce l'offset di un campo. crouter non la usa, ma è comoda per verificare la mappa. Prova reale su `struct ipv4_hdr`:

```text
offsetof ipv4: tot_len 2 ttl 8 proto 9 checksum 10 saddr 12 daddr 16
```

Sono esattamente gli offset dell'header IPv4 del [capitolo 01](01-protocolli-e-sistema.md#%2A%2A4.2.%20L'header%20IPv4%20campo%20per%20campo%2A%2A): la struct combacia con il pacchetto.

#### **5.2. Il cast, guardare la stessa memoria con un altro tipo**

Il C permette di dire «tratta i byte a questo indirizzo come se fossero questa struct». È un **cast** di puntatore. In `handle_frame` di [`main.c`](../src/main.c):

```c
    struct ipv4_hdr *ih = (struct ipv4_hdr *)(frame + ETH_HDR_LEN);
    size_t   ihl = (size_t)(ih->ver_ihl & 0x0F) * 4;
    uint32_t d   = ih->daddr;
```

**Nessun byte viene copiato**: `ih` è un altro modo di guardare la stessa memoria. `ih->ttl` è il byte all'offset 8 dell'header IP, cioè `frame[22]`; scrivere `ih->ttl--` modifica direttamente il frame. È così che `forward_ip` in [`forward.c`](../src/forward.c) inoltra senza ricostruire nulla.

Che cosa può andare storto: se il frame è più corto della struct, si leggono byte che non fanno parte dei dati validi. Per questo prima di ogni cast c'è un controllo di lunghezza ([sezione 6.3](#%2A%2A6.3.%20Prima%20la%20lunghezza,%20poi%20il%20cast%2A%2A)). In `ipv4_valid` il puntatore è `const struct ipv4_hdr *`: `const` promette che la funzione legge senza modificare.

#### **5.3. struct ipv4_hdr e le altre struct di protocollo**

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

Il C non ha campi più piccoli di un byte che si possano sovrapporre in modo portabile ai pacchetti, quindi versione e IHL stanno insieme in `ver_ihl` e si separano con gli operatori bit a bit ([sezione 8](#%2A%2A8.%20Operatori%20bit%20a%20bit%2A%2A)). Lo stesso vale per flag e offset del frammento in `frag_off`.

Le altre struct di protocollo, con la dimensione misurata con `sizeof` (*reale*):

| Struct | File | Byte | Header descritto |
|---|---|---:|---|
| `struct eth_hdr` | [`common.h`](../src/common.h) | 14 | Ethernet: `dst[6]`, `src[6]`, `ethertype` |
| `struct arp_pkt` | `common.h` | 28 | messaggio ARP ([capitolo 01, sezione 5.2](01-protocolli-e-sistema.md#%2A%2A5.2.%20Il%20messaggio%20ARP%2A%2A)) |
| `struct ipv4_hdr` | `common.h` | 20 | IPv4 senza opzioni |
| `struct icmp_hdr` | `common.h` | 8 | ICMP: `type`, `code`, `checksum`, `rest` |
| `struct udp_hdr` | `common.h` | 8 | UDP ([capitolo 01, sezione 7.2](01-protocolli-e-sistema.md#%2A%2A7.2.%20L'header%20UDP%2A%2A)) |
| `struct rip_hdr` | [`ripd.c`](../src/ripd.c) | 4 | intestazione RIP: `command`, `version`, `zero` |
| `struct rip_entry` | `ripd.c` | 20 | una voce RIPv2: `af`, `tag`, `ip`, `mask`, `next_hop`, `metric` |

`struct ipv4_hdr` descrive solo i 20 byte fissi. Se il pacchetto ha opzioni, l'header è più lungo e ciò che segue comincia più avanti: il codice usa sempre `ihl` calcolato dal campo, per esempio `(struct udp_hdr *)(frame + ETH_HDR_LEN + ihl)`, e mai un 20 fisso quando legge.

#### **5.4. Scrivere attraverso la struct**

La sovrapposizione funziona anche in scrittura. Per **costruire** un pacchetto si prende un buffer vuoto, gli si sovrappongono le struct agli offset giusti e se ne riempiono i campi. È ciò che fa `send_packet` in [`ripd.c`](../src/ripd.c), su un buffer locale:

```c
    uint8_t buf[FRAME_BUF_SZ];
    /* I tre header si sovrappongono al buffer a offset fissi:
     * Ethernet(14) | IP(20) | UDP(8) | RIP payload. */
    struct eth_hdr  *eh = (struct eth_hdr *)buf;
    struct ipv4_hdr *ih = (struct ipv4_hdr *)(buf + ETH_HDR_LEN);
    struct udp_hdr  *uh = (struct udp_hdr *)(buf + ETH_HDR_LEN + 20);
```

Qui il 20 fisso è corretto, perché il pacchetto lo costruisce crouter senza opzioni (`ih->ver_ihl = 0x45;`). I campi vengono poi riempiti uno per uno; quelli a 16 e 32 bit passano da `htons` e `htonl` ([sezione 7](#%2A%2A7.%20Byte%20order%20e%20le%20funzioni%20di%20conversione%2A%2A)). Il checksum si calcola per ultimo, dopo averlo azzerato:

```c
    ih->checksum = 0;
    ih->saddr    = ifc->ip;
    ih->daddr    = dst_ip;
    ih->checksum = inet_cksum(ih, 20);
```

**Esercizio 5.1.** In `handle_frame` c'è `struct udp_hdr *uh = (struct udp_hdr *)(frame + ETH_HDR_LEN + ihl);`. Con IHL uguale a 5, quali indici del frame contengono `uh->dport`? E se il pacchetto avesse 4 byte di opzioni IP?

> [!success] Soluzione 5.1
> L'header UDP comincia a `14 + ihl`. Con IHL 5 l'header IP è lungo 5 × 4 = 20 byte, quindi UDP comincia all'indice 34; `dport` è il secondo campo a 16 bit, all'offset 2 della struct, cioè agli indici 36 e 37. Con 4 byte di opzioni, IHL vale 6 e l'header IP è lungo 24 byte: UDP comincia a 38 e `dport` sta agli indici 40 e 41. È il motivo per cui il codice usa `ihl` e non 20.

---

### **6. Padding, allineamento e cautele**

**Dal corso:** [M4 UD1 L5](../../../M4_Tecniche_programmazione_distribuita/UD1/L5/L5%20-%20Codifica%20degli%20indirizzi.md), §3, mostra un caso di riempimento voluto: i `sin_zero[8]` di `sockaddr_in`, «presenti solo per mantenere `sockaddr_in` della stessa dimensione di `sockaddr`». Il padding inserito dal compilatore e l'attributo `packed` sono un'**integrazione** basata sul manuale di GCC.

#### **6.1. Allineamento e padding**

Una CPU legge più in fretta un `uint32_t` se il suo indirizzo è multiplo di 4: si dice che il dato è **allineato**. Per questo il compilatore, quando dispone i campi di una struct, può inserire fra un campo e l'altro dei **byte vuoti di riempimento**, il **padding**, in modo che ogni campo cada su un indirizzo comodo. Per una struct che deve combaciare con un pacchetto è un disastro.

L'esempio è `struct arp_pkt`. Compilata con e senza `packed`, con `offsetof` per leggere la posizione dei campi (*reale*):

| Campo | Offset con `packed` | Offset senza |
|---|---:|---:|
| `htype`, `ptype`, `hlen`, `plen`, `oper`, `sha[6]` | 0 … 13 | 0 … 13 |
| `spa` (`uint32_t`) | **14** | **16** (2 byte di padding) |
| `tha[6]` | 18 | 20 |
| `tpa` (`uint32_t`) | **24** | **28** (2 byte di padding) |
| `sizeof` | **28** | **32** |

Senza `packed`, `spa` scivola all'offset 16 perché 14 non è multiplo di 4, e tutto ciò che segue si sposta. `arp_input` in [`arp.c`](../src/arp.c) leggerebbe l'IP del mittente a cavallo fra l'IP vero e il MAC cercato: la cache si riempirebbe di indirizzi assurdi, `ap->tpa == ifc->ip` non riconoscerebbe le richieste per crouter, e pc1 non troverebbe il suo gateway.

#### **6.2. L'attributo packed**

`__attribute__((packed))` è un'estensione di GCC (la capiscono anche Clang e altri compilatori) che, scritta dopo la chiusura di una struct, dice: **niente padding**, ogni campo subito dopo il precedente. Tutte le struct di protocollo di crouter la usano, e il commento in [`common.h`](../src/common.h) ne spiega il motivo:

```c
 * __attribute__((packed)) è FONDAMENTALE: dice al compilatore di NON
 * inserire byte di allineamento fra i campi.
```

Nelle altre struct i campi capitano già allineati (in `ipv4_hdr` gli indirizzi stanno a 12 e 16), ma `packed` resta per garanzia e per chiarezza: dichiara che quella struct è un formato di rete, non una struttura dati qualsiasi.

> 💡 **Integrazione.** Secondo il manuale di GCC («Common Type Attributes»), `packed` fa anche un'altra cosa: abbassa a 1 byte l'**allineamento** della struct e dei suoi campi. Il compilatore sa quindi che `ih->saddr` può stare a un indirizzo qualsiasi e, sulle CPU che non accettano letture non allineate, genera accessi byte per byte. È ciò che rende sicura la sezione 6.5.

#### **6.3. Prima la lunghezza, poi il cast**

Un cast non controlla nulla: se il frame ha 10 byte e ci si sovrappone una struct da 20, la struct si estende oltre i dati validi. La regola di crouter è che **ogni cast su dati ricevuti è preceduto da un controllo di lunghezza**. Ecco tutti i controlli, nell'ordine in cui un frame li incontra:

| Funzione e file | Controllo | Che cosa protegge |
|---|---|---|
| `handle_frame`, [`main.c`](../src/main.c) | `if (len < ETH_HDR_LEN)` | la lettura di `struct eth_hdr` |
| `arp_input`, [`arp.c`](../src/arp.c) | `if (len < ETH_HDR_LEN + sizeof(struct arp_pkt))` | la lettura di `struct arp_pkt` |
| `ipv4_valid`, [`parse.c`](../src/parse.c) | `if (avail < sizeof(struct ipv4_hdr))` | i 20 byte fissi dell'header IP |
| `ipv4_valid` | `if (ihl < 20 \|\| ihl > avail)` | le opzioni IP, cioè l'header completo |
| `ipv4_valid` | `if (tot < ihl \|\| tot > avail)` | il contenuto dichiarato del pacchetto |
| `handle_frame` | `if (ntohs(ih->tot_len) < ihl + sizeof(struct udp_hdr))` | la lettura di `struct udp_hdr` |
| `ripd_input`, [`ripd.c`](../src/ripd.c) | `if (udp_len < 8 + 4 \|\| ihl + udp_len > ntohs(ih->tot_len))` | l'intestazione RIP dentro il datagramma |
| `ripd_input` | `if ((plen - 4) % sizeof(struct rip_entry) != 0)` | che le voci RIP siano intere |
| `icmp_input`, [`icmp.c`](../src/icmp.c) | `if (icmp_len < sizeof(struct icmp_hdr))` | la lettura di `struct icmp_hdr` |
| `icmp_send_error`, `icmp.c` | `orig_len >= ETH_HDR_LEN + oihl + 1` | la lettura del tipo ICMP del pacchetto originale |
| `arp_output`, `arp.c` | `if (len > FRAME_BUF_SZ)` | la copia del frame nella coda ARP |

Si noti come i controlli si appoggiano l'uno sull'altro: `ripd_input` si fida di `ntohs(ih->tot_len)` perché `ipv4_valid` ha già verificato che non supera i byte ricevuti. È anche il motivo del commento in testa a `ripd_input`:

```c
    (void)len;   /* i limiti sono già garantiti da ipv4_valid() sul tot_len */
```

#### **6.4. Valori dichiarati e byte ricevuti**

Un campo come `tot_len` è ciò che il **mittente dichiara**; il numero restituito da `recvfrom` è ciò che è **davvero arrivato**. Un pacchetto malformato, o costruito apposta, può dichiarare 1500 byte e contenerne 30. `ipv4_valid` confronta sempre le due cose. Prova reale con l'header della cattura, il cui `tot_len` vale 84, chiamando la vera `ipv4_valid` di [`parse.c`](../src/parse.c) con diverse quantità di byte disponibili:

```text
inet_cksum(hdr)=0x0000 ipv4_valid(20)=0 ipv4_valid(19)=0
ipv4_valid(full,84)=1 ipv4_valid(full,83)=0
```

Con 19 byte manca perfino l'header minimo; con 20 l'header è completo ma `tot_len` (84) supera i byte disponibili; con 84 tutto torna; con 83 manca un byte. La prima riga mostra anche che il checksum dell'header reale «verifica a zero», come richiede l'algoritmo ([capitolo 01, sezione 4.4](01-protocolli-e-sistema.md#%2A%2A4.4.%20Il%20checksum%20Internet%2A%2A)).

Il confronto vale anche nell'altro verso. Un frame Ethernet minimo è lungo 60 byte: un pacchetto IP piccolo arriva con dei byte di **riempimento** in coda, contati in `len` ma non in `tot_len`. Per questo `forward_ip` ritrasmette solo i byte dichiarati:

```c
    size_t flen = ETH_HDR_LEN + ntohs(ih->tot_len);
```

#### **6.5. Accessi non allineati**

L'header IP comincia all'indice 14 del frame. Il campo `saddr` sta quindi all'indice 26 e `daddr` al 30: non sono multipli di 4, e la lettura di `ih->saddr` è una lettura **non allineata** di 32 bit. Le CPU x86 la eseguono senza problemi; altre architetture la vietano o la rallentano molto. Con le struct `packed` il compilatore lo sa (vedi l'integrazione della sezione 6.2) e genera il codice adatto. Senza `packed`, sovrapporre struct a indirizzi qualsiasi sarebbe corretto solo per caso.

L'alternativa portabile, usata da molti programmi di rete, è copiare il campo in una variabile con `memcpy` (sezione 9) prima di usarlo. crouter si affida a `packed`, che rende il codice più leggibile.

> 📌 **In una frase, per l'orale.** «Le struct di protocollo sono `packed`, così combaciano byte per byte con il pacchetto; prima di sovrapporne una ai dati ricevuti controllo sempre che i byte bastino, e mi fido delle lunghezze scritte negli header solo dopo averle confrontate con i byte arrivati davvero.»

**Esercizio 6.1.**

1. Arriva un frame di 30 byte con EtherType `0x0800`. Fino a dove arriva il codice?
2. Perché `ipv4_valid` controlla anche `ihl > avail`, se ha già controllato `avail < 20`?
3. Senza `packed`, quanto varrebbe `sizeof(struct arp_pkt)` e quale sarebbe il primo campo letto male?

> [!success] Soluzione 6.1
> 1. `len` = 30 supera 14, quindi `handle_frame` legge l'EtherType e chiama `ipv4_valid(frame + 14, 16)`. Il primo controllo trova `avail` = 16 < 20 e restituisce `false`: il frame viene scartato in silenzio con il log di debug `IPv4 non valido su eth1, scarto silenzioso`. Nessuna struct viene letta oltre i 30 byte.
> 2. Perché IHL può valere fino a 15, cioè 60 byte di header. Un pacchetto di 24 byte che dichiarasse IHL 15 supererebbe il primo controllo, ma il checksum verrebbe calcolato su 60 byte, oltre i dati validi. Il secondo controllo lo impedisce.
> 3. 32 byte invece di 28. Il primo campo letto male sarebbe `spa`, l'IP del mittente, che il compilatore sposterebbe dall'offset 14 al 16.

---

### **7. Byte order e le funzioni di conversione**

**Dal corso:** [M4 UD1 L5 — Codifica degli indirizzi](../../../M4_Tecniche_programmazione_distribuita/UD1/L5/L5%20-%20Codifica%20degli%20indirizzi.md), §4 «Il problema dell'ordinamento dei byte», §5 «Il formato standard di rete: sempre big-endian» e §6 «Le funzioni di conversione della Socket Library». Riferimento: pagina di manuale `byteorder(3)`.

#### **7.1. Big-endian e little-endian**

Il numero 520 = `0x0208` occupa 2 byte: `0x02`, la parte alta, che vale 2 × 256, e `0x08`. Quale dei due si mette per primo, all'indirizzo più basso?

- **big-endian**: prima il byte più significativo, quindi in memoria `02 08`;
- **little-endian**: prima il meno significativo, quindi in memoria `08 02`.

Le CPU x86 sono little-endian; i protocolli di Internet hanno scelto il big-endian, detto **network byte order**. L'ordine nativo della CPU si chiama **host byte order**. Il corso (L5, §4) mostra l'effetto con un indirizzo: `128.119.40.12` scritto da una macchina big-endian e letto da una little-endian diventa `12.40.119.128`, un'altra macchina.

L'idea chiave: **i byte in memoria sono la verità, l'intero è solo un modo di leggerli**. Gli stessi due byte `02 08` letti come `uint16_t` su x86 danno `0x0802` = **2050**. Per questo il commento in testa a [`common.h`](../src/common.h) stabilisce una regola per tutto il programma:

```c
 * marcati "network order" NON vanno mai confrontati/stampati senza
 * conversione.
```

Anche `ip` e `mask` di `struct iface` sono tenuti in network order, così si confrontano direttamente con i campi dei pacchetti.

#### **7.2. htons visto da vicino**

Vediamo che cosa fa davvero `htons` (*host to network short*) con il valore 520, la porta di RIP. Programma di prova, con una funzione `dump` che stampa i byte di una variabile nell'ordine in cui stanno in memoria:

```c
static void dump(const char *t, const void *p, size_t n)
{
    const uint8_t *b = p;
    printf("%s:", t);
    for (size_t i = 0; i < n; i++) printf(" %02x", b[i]);
    printf("\n");
}
...
uint16_t a = 520, n16 = htons(520);
printf("520 = 0x%04x\n", a);
dump("520 in memoria (host)", &a, 2);
printf("htons(520) = 0x%04x (letto come intero host)\n", n16);
dump("htons(520) in memoria", &n16, 2);
```

Output (*reale*, x86_64):

```text
520 = 0x0208
520 in memoria (host): 08 02
htons(520) = 0x0802 (letto come intero host)
htons(520) in memoria: 02 08
```

Si legge in quattro passi:

1. il valore è 520, in esadecimale `0x0208`;
2. in memoria, su x86, la variabile `a` contiene `08 02`: prima il byte basso;
3. `htons` restituisce un altro `uint16_t`, i cui byte in memoria sono `02 08`: l'ordine di rete;
4. se lo si stampa come numero, x86 lo legge al contrario e vede `0x0802`: un valore che **non** va usato come numero, ma solo scritto nel pacchetto.

`htons` **scambia i due byte** su una CPU little-endian e non fa nulla su una big-endian. Il valore che restituisce ha senso solo come sequenza di byte da mettere in un campo di header.

Lo stesso a 32 bit con `htonl`, per l'indirizzo `10.0.1.1` = `0x0A000101` (*reale*):

```text
0x0A000101 host: 01 01 00 0a
htonl(0x0A000101): 0a 00 01 01
htonl(0x0A000101) letto come intero host = 0x0101000a
```

In network order i quattro byte si leggono «a occhio» nell'ordine dei quattro ottetti: `0a 00 01 01` = 10.0.1.1. È il bello del big-endian.

Il viaggio inverso, con `ntohs`, sui byte `00 54` della lunghezza totale del ping (*reale*):

```text
byte 00 54 letti come uint16_t = 0x5400 = 21504; ntohs = 0x0054 = 84
```

#### **7.3. Le quattro funzioni, scheda di riferimento**

- **Header:** `<arpa/inet.h>` (crouter lo include in [`common.h`](../src/common.h), quindi le funzioni sono disponibili in tutti i file).
- **Prototipi:**

  ```c
  uint16_t htons(uint16_t hostshort);
  uint16_t ntohs(uint16_t netshort);
  uint32_t htonl(uint32_t hostlong);
  uint32_t ntohl(uint32_t netlong);
  ```

- **Il nome:** `h` = host, `n` = network, `to` = verso, `s` = *short* (16 bit), `l` = *long* (32 bit, nome storico: oggi un `long` su x86_64 ha 64 bit, ma queste funzioni lavorano sempre su 32).
- **Argomento:** il valore da convertire, nell'ordine di partenza.
- **Restituiscono:** il valore convertito. Non modificano l'argomento, non hanno effetti collaterali e **non possono fallire**: non esistono codici di errore.
- **Su che CPU fanno qualcosa:** su little-endian scambiano l'ordine dei byte; su big-endian restituiscono il valore invariato. Il codice che le usa resta quindi portabile (L5, §6).
- **Quando:** `htons`/`htonl` prima di **scrivere** un campo a 16 o 32 bit in un pacchetto; `ntohs`/`ntohl` dopo averlo **letto**, prima di usarlo come numero.
- **In crouter:** ovunque si scrive o legge un campo multi-byte. Le sezioni seguenti mostrano i casi tipici.

> 💡 **Integrazione.** La pagina `byteorder(3)` dichiara le quattro funzioni *MT-Safe*, cioè utilizzabili anche da più thread insieme. crouter ha un solo thread, ma è un'informazione utile se ti chiedono «hanno stato interno?»: no.

#### **7.4. Scrivere un campo, la porta RIP**

In `send_packet` di [`ripd.c`](../src/ripd.c), con `dport` = 520 (`RIP_PORT` in [`ripd.h`](../src/ripd.h)):

```c
    uh->sport    = htons(RIP_PORT);
    uh->dport    = htons(dport);
```

1. `dport` vale 520 = `0x0208`;
2. `htons(520)` produce un valore i cui byte in memoria sono `02 08`;
3. l'assegnamento li scrive agli offset 2–3 dell'header UDP;
4. FRR su R2 legge `02 08` in big-endian, cioè 520, e consegna il datagramma al suo `ripd`.

**Il bug senza `htons`.** `uh->dport = dport;` scriverebbe 520 nell'ordine della CPU, `08 02`; chi riceve legge `0x0802` = **2050**. Gli annunci andrebbero a una porta dove nessuno ascolta e FRR non imparerebbe mai le reti di R1. Il compilatore non avvisa: è C valido. In `tcpdump` vedresti `.2050` al posto di `.520`. La prova inversa, i byte `02 08` letti come intero su x86 senza conversione (*reale*):

```text
byte 02 08 -> raw 0x0802 = 2050
```

#### **7.5. Leggere un campo, l'EtherType**

In `handle_frame` di [`main.c`](../src/main.c):

```c
    struct eth_hdr *eh = (struct eth_hdr *)frame;
    uint16_t et = ntohs(eh->ethertype);
```

e poi `if (et == ETHERTYPE_ARP)` e `if (et != ETHERTYPE_IPV4) return;`, con le costanti `0x0806` e `0x0800` scritte in host order. Un frame IPv4 ha nei byte 12–13 `08 00` (*reale*):

```text
byte 08 00 -> raw 0x0008, ntohs 0x0800
```

- con `ntohs`: `0x0800`, uguale a `ETHERTYPE_IPV4`;
- senza: x86 legge `0x0008` = 8, il confronto fallisce e **ogni** pacchetto IPv4 viene scartato in silenzio. Il router sembrerebbe spento, senza un solo log.

In scrittura lo schema è rovesciato: `eh->ethertype = htons(ETHERTYPE_ARP);` in `send_request` di [`arp.c`](../src/arp.c).

#### **7.6. Quando la conversione serve e quando no**

Non serve:

- per i **campi di un byte** (`ttl`, `proto`, `ver_ihl`, i byte dei MAC): un byte solo non ha ordine;
- per l'**uguaglianza fra due valori entrambi in network order**: `ip_is_ours` fa `rt->ifaces[i].ip == ip`;
- per **AND, OR e NOT** fra valori nello stesso ordine: `ifc->ip & ifc->mask` lavora bit per bit e il risultato resta in network order;
- per valori **simmetrici** come `0xFFFFFFFFu` e `0`, che hanno tutti i byte uguali.

Serve per i confronti d'ordine (`<`, `>=`), l'aritmetica, le costanti scritte nel codice e la stampa. In `process_entry` di [`ripd.c`](../src/ripd.c):

```c
    uint32_t ph     = ntohl(prefix);
    /* Rifiuta reti impossibili da annunciare: loopback (127/8) e classe
     * D/E (>= 224.0.0.0). */
    if ((ph >> 24) == 127 || ph >= 0xE0000000u)
        return;
```

e in `handle_frame`: `if (IN_MULTICAST(ntohl(d)))`. `IN_MULTICAST` è una macro di `<netinet/in.h>`; nella glibc è definita così:

```c
#define	IN_CLASSD(a)		((((in_addr_t)(a)) & 0xf0000000) == 0xe0000000)
#define	IN_MULTICAST(a)		IN_CLASSD(a)
```

Controlla i 4 bit **più significativi dell'intero**, quindi vuole l'host order. Prova reale:

```text
224.0.0.9: s_addr 0x090000e0 IN_MULTICAST(ntohl)=1 IN_MULTICAST(raw)=0
10.0.0.224: s_addr 0xe000000a IN_MULTICAST(ntohl)=0 IN_MULTICAST(raw)=1
```

Senza `ntohl`, `224.0.0.9` risulta *non* multicast, mentre l'unicast `10.0.0.224` (byte `0a 00 00 e0`, letti da x86 come `0xe000000a`) risulta multicast. Per lo stesso motivo `RIP_MCAST_HOST` (`0xE0000009u`, 224.0.0.9 in host order) si usa sempre come `htonl(RIP_MCAST_HOST)` quando la si confronta con `daddr` o la si scrive nel pacchetto (*reale*: `htonl(RIP_MCAST_HOST 0xE0000009) == s_addr(224.0.0.9)? 1`).

#### **7.7. Esercizio guidato, l'header IPv4 visto dal C**

Riprendiamo l'header reale del ping in ingresso, `4500 0054 f89e 4000 4001 2843 0a00 0164 0a00 0464`, e chiediamoci che cosa legge il C. Programma di prova che sovrappone `struct ipv4_hdr` ai 20 byte (*reale*):

```c
struct ipv4_hdr *ih = (struct ipv4_hdr *)hdr;
printf("ver %u ihl %u tot_len raw 0x%04x ntohs %u id %u frag 0x%04x ttl %u proto %u "
       "cks raw 0x%04x ntohs 0x%04x saddr %s daddr %s\n",
       ih->ver_ihl >> 4, (ih->ver_ihl & 0x0F) * 4, ih->tot_len, ntohs(ih->tot_len),
       ntohs(ih->id), ntohs(ih->frag_off), ih->ttl, ih->proto, ih->checksum,
       ntohs(ih->checksum), ip_str(ih->saddr), ip_str(ih->daddr));
printf("frag & 0x1FFF = %u ; raw frag & 0x1FFF = 0x%04x\n",
       ntohs(ih->frag_off) & 0x1FFF, ih->frag_off & 0x1FFF);
```

```text
ver 4 ihl 20 tot_len raw 0x5400 ntohs 84 id 63646 frag 0x4000 ttl 64 proto 1 cks raw 0x4328 ntohs 0x2843 saddr 10.0.1.100 daddr 10.0.4.100
frag & 0x1FFF = 0 ; raw frag & 0x1FFF = 0x0040
```

| Espressione C | Byte | Valore | Commento |
|---|---|---|---|
| `ih->ver_ihl >> 4` | `45` | 4 | un byte, nessuna conversione |
| `(ih->ver_ihl & 0x0F) * 4` | `45` | 20 | |
| `ih->tot_len` | `00 54` | `0x5400` | **sbagliato**: manca `ntohs` |
| `ntohs(ih->tot_len)` | `00 54` | 84 | |
| `ntohs(ih->frag_off) & 0x1FFF` | `40 00` | 0 | offset del frammento |
| `ih->frag_off & 0x1FFF` | `40 00` | `0x0040` | **sbagliato**: la maschera è in host order, il campo no |
| `ih->ttl` | `40` | 64 | |
| `ntohs(ih->checksum)` | `28 43` | `0x2843` | il campo letto senza conversione sarebbe `0x4328` |
| `ip_str(ih->saddr)` | `0a 00 01 64` | `10.0.1.100` | `ip_str` vuole il network order ([sezione 10](#%2A%2A10.%20Testo%20e%20indirizzi%2A%2A)) |

La riga con `raw frag & 0x1FFF` mostra un errore sottile: senza `ntohs` la maschera dei 13 bit bassi cade sui byte sbagliati e restituisce `0x0040`, un offset diverso da zero. Il codice concluderebbe che il pacchetto è un frammento successivo al primo e ignorerebbe ogni messaggio RIP.

Dopo l'inoltro, `ipv4_ttl_dec` di [`parse.c`](../src/parse.c) cambia due soli byte. La funzione vera, applicata all'header (*reale*):

```text
dopo ipv4_ttl_dec: 45 00 00 54 f8 9e 40 00 3f 01 29 43 0a 00 01 64 0a 00 04 64
ttl 63 cks ntohs 0x2943 verifica 0000
```

Sono proprio i byte della cattura in uscita su `eth2`. Il conto del checksum passo per passo è un esercizio del [capitolo 03](03-esercizi-byte.md); la formula è spiegata nel [capitolo 06](06-inoltro.md).

**Esercizio 7.1.** Scrivi la riga C che legge l'identificativo del pacchetto come numero, e dì quale valore otterresti su x86 dimenticando la conversione.

> [!success] Soluzione 7.1
> `uint16_t id = ntohs(ih->id);` dà `0xf89e` = 63646, il valore che `tcpdump` stampa come `id 63646`. Senza `ntohs`, x86 legge i byte `f8 9e` con il primo come byte basso: `0x9ef8` = 40696.

> ✅ **Punto di sosta 1.** Prima di proseguire devi saper: trovare l'indice nel frame di un campo dato il suo offset nell'header; dire perché si usano `uint8_t`, `uint16_t` e `uint32_t`; spiegare che cosa fa `frame + ETH_HDR_LEN` e che cosa fa un cast a `struct ipv4_hdr *`; dire a che cosa serve `packed` e perché ogni cast è preceduto da un controllo di lunghezza; mostrare i byte di `htons(520)` e spiegare quando la conversione serve e quando no.

---

### **8. Operatori bit a bit**

**Dal corso:** L'AND fra indirizzo e maschera è nel [capitolo 00, sezione 5.3](00-fondamenti-reti.md#%2A%2A5.3.%20L'AND%20bit%20a%20bit%2A%2A), che rimanda a [M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.10 «Maschere di sottorete». Gli operatori del C sono un'**integrazione**.

#### **8.1. Gli operatori**

Gli operatori bit a bit lavorano **bit per bit** sugli interi: servono a leggere campi più piccoli di un byte, a costruire maschere e a controllarle.

| Operatore | Nome | Regola | Esempio |
|---|---|---|---|
| `a & b` | AND | 1 se entrambi sono 1 | `0x45 & 0x0F` = `0x05` |
| `a \| b` | OR | 1 se almeno uno è 1 | `0xFF00 \| 0x00FF` = `0xFFFF` |
| `a ^ b` | XOR | 1 se sono diversi | `1 ^ 1` = 0 |
| `~a` | NOT | inverte ogni bit | `~0u` = `0xFFFFFFFF` |
| `a << n` | shift a sinistra | sposta a sinistra, entrano zeri a destra | `1 << 4` = 16 |
| `a >> n` | shift a destra | sposta a destra, i bit bassi escono | `0x45 >> 4` = 4 |

Il simbolo `&` con un solo operando è invece «indirizzo di» (sezione 4.2): decide il contesto. Attenzione anche a non confondere `&` e `|`, che lavorano sui bit, con `&&` e `||`, che sono gli operatori logici e restituiscono 0 o 1. Ricorda infine la promozione a `int` della [sezione 2.4](#%2A%2A2.4.%20Conversioni%20implicite,%20cast%20e%20promozione%20a%20int%2A%2A): `~` su un `uint16_t` accende anche i bit alti.

#### **8.2. Estrarre i nibble di ver_ihl**

`0x45` = `0100 0101`. `>> 4` fa cadere il nibble basso e lascia 4, la versione. `& 0x0F` (`0000 1111`, una **maschera**) tiene solo i 4 bit bassi e dà 5, l'IHL. In `ipv4_valid` di [`parse.c`](../src/parse.c):

```c
    if ((ih->ver_ihl >> 4) != 4)
        return false;
    /* 3) IHL (nibble basso) è in parole da 32 bit: *4 dà i byte. Deve
     *    essere >= 20 (header minimo) e non oltre i byte disponibili. */
    size_t ihl = (size_t)(ih->ver_ihl & 0x0F) * 4;
```

In scrittura si fa il contrario: `0x45` si ottiene come `(4 << 4) | 5`. crouter scrive direttamente la costante `0x45`.

#### **8.3. Flag e offset del frammento**

`frag_off` ha 3 bit di flag in alto e 13 di offset in basso; `0x1FFF` isola i 13 bassi. In `handle_frame`:

```c
    bool first_frag = (ntohs(ih->frag_off) & 0x1FFF) == 0;
```

Nel ping della cattura `0x4000 & 0x1FFF` = 0: il flag DF sparisce, l'offset è 0, è il primo (e unico) frammento. L'ordine conta: **prima** `ntohs`, **poi** la maschera, perché `0x1FFF` è una costante in host order. La [sezione 7.7](#%2A%2A7.7.%20Esercizio%20guidato,%20l'header%20IPv4%20visto%20dal%20C%2A%2A) mostra che cosa succede invertendo i due passi.

#### **8.4. prefix_to_mask e lo shift di 32**

In [`common.h`](../src/common.h):

```c
static inline uint32_t prefix_to_mask(uint8_t len)
{
    return len == 0 ? 0 : htonl(~0u << (32 - len));
}
```

`~0u` ha 32 bit a 1; lo shift a sinistra di `32 - len` lascia `len` uni in alto. Per 24: shift di 8, cioè `0xFFFFFF00`, poi `htonl` lo porta in network order. Prova reale con la funzione vera:

```text
prefix_to_mask(24): ff ff ff 00
prefix_to_mask(30): ff ff ff fc
prefix_to_mask(0): 00 00 00 00
```

Per `len` = 0 sarebbe uno shift di 32 posizioni su un tipo a 32 bit: per lo standard C è **comportamento indefinito** (*undefined behavior*), cioè il compilatore può produrre qualsiasi risultato. In una prova con lo shift calcolato a tempo di esecuzione:

```text
~0u << 32 (runtime) = 0xffffffff
```

La CPU x86 usa solo i 5 bit bassi del conteggio, quindi 32 diventa 0 e il valore resta tutto a 1: la rotta di default `0.0.0.0/0` avrebbe maschera `255.255.255.255` e non conterrebbe più nessun indirizzo. Da qui il caso a parte `len == 0 ? 0 : …`, scritto con l'**operatore ternario** `condizione ? se_vero : se_falso`.

#### **8.5. Broadcast di rete e maschere contigue**

**Broadcast di rete.** In `handle_frame`:

```c
    bool bcast      = (d == 0xFFFFFFFFu) || (d == (ifc->ip | ~ifc->mask));
```

`~mask` ha a 1 i bit di host; l'OR li accende nell'IP dell'interfaccia. Per `10.0.1.1/24` il risultato è `10.0.1.255` (*reale*: `bcast 10.0.1.1/24 = 10.0.1.255`). Tutto in network order, senza conversioni, perché si lavora bit per bit su valori nello stesso ordine.

**Maschere contigue, il trucco `m | (m - 1)`.** Un annuncio RIP porta una maschera dalla rete, che potrebbe avere dei «buchi». In `process_entry` di [`ripd.c`](../src/ripd.c):

```c
    uint32_t maskh = ntohl(re->mask);
    if (maskh != 0 && ((maskh | (maskh - 1)) != 0xFFFFFFFFu))
        return;
    /* __builtin_popcount = numero di bit a 1: su una maschera contigua è
     * proprio la lunghezza del prefisso (es. 255.255.255.0 -> 24). */
    uint8_t  plen   = (uint8_t)__builtin_popcount(maskh);
```

Sottrarre 1 spegne l'1 più basso e accende tutti gli zeri alla sua destra. In una maschera contigua quegli zeri sono tutti in fondo, quindi l'OR dà tutti 1. Con un buco no. Prova reale:

```text
contig: 0xffffff00 -> 0xffffffff, 0xffff00ff -> 0xffff00ff; popcount 24 24 30
```

`0xFFFFFF00 | 0xFFFFFEFF` = `0xFFFFFFFF`: valida. `0xFFFF00FF | 0xFFFF00FE` = `0xFFFF00FF`: scartata. `__builtin_popcount`, funzione interna di GCC che non richiede header, conta i bit a 1: `0xFFFFFF00` dà 24, `0xFFFFFFFC` dà 30. Ma anche `0xFFFF00FF` ha 24 bit a 1: per questo il controllo di contiguità viene **prima** del conteggio. Il `ntohl` serve perché «il bit più basso» ha senso solo sull'intero in host order.

#### **8.6. Comporre parole a 16 bit**

Lo shift e l'OR servono anche a **costruire** un numero da più byte, in modo indipendente dalla CPU. `sum_bytes` in [`parse.c`](../src/parse.c) legge due byte come una parola big-endian:

```c
        sum += ((uint32_t)p[0] << 8) | p[1];
```

`ipv4_ttl_dec` fa lo stesso con TTL e protocollo, che nell'header sono due byte vicini:

```c
    uint16_t m = ((uint16_t)ih->ttl << 8) | ih->proto;   /* m  = TTL|proto (prima) */
```

Con TTL 64 (`0x40`) e protocollo 1 si ottiene `0x4001` (*reale*: `TTL|proto = 0x4001`), la quinta parola dell'header nel conto del checksum.

Altri usi: `i ^= 1;` in `mac_str` alterna l'indice fra 0 e 1, perché `0 ^ 1` = 1 e `1 ^ 1` = 0; `time(NULL) ^ getpid()` in `main` mescola ora e PID per il seme di `rand` ([sezione 17.4](#%2A%2A17.%20Segnali%2C%20tempo%20e%20numeri%20casuali%2A%2A)).

**Esercizio 8.1.**

1. Che cosa danno `0x45 >> 4`, `0x46 & 0x0F` e `(6 & 0x0F) * 4`?
2. La maschera `255.255.254.0` è contigua? Quale `plen` le assegna `process_entry`?
3. Perché `ifc->ip & ifc->mask` non ha bisogno di `ntohl`, mentre `ph >= 0xE0000000u` sì?

> [!success] Soluzione 8.1
> 1. `0x45 >> 4` = 4. `0x46 & 0x0F` = 6, cioè un IHL di 6 parole. `(6 & 0x0F) * 4` = 24 byte di header, 4 dei quali di opzioni.
> 2. In host order è `0xFFFFFE00`. Sottraendo 1 si ottiene `0xFFFFFDFF`; l'OR dà `0xFFFFFFFF`: è contigua. I bit a 1 sono 8 + 8 + 7 = 23, quindi `plen` = 23.
> 3. L'AND lavora bit per bit e due valori nello stesso ordine danno un risultato nello stesso ordine, qualunque esso sia. Il confronto `>=` invece dipende da quale byte è il più significativo: su x86 un `uint32_t` in network order ha il primo ottetto nella parte **bassa** dell'intero, quindi va prima riportato in host order.

---

### **9. Blocchi di memoria, memcpy, memset e memcmp**

**Dal corso:** [M4 UD1 L6 — La chiamata select](../../../M4_Tecniche_programmazione_distribuita/UD1/L6/L6%20-%20Select.md), §9 «Altre funzioni utili della Socket Library», presenta `bzero(c, n)`, «equivalente a `memset(c, 0, n)`», usata per azzerare le strutture prima di riempirle. crouter usa le funzioni standard di `<string.h>`. Riferimento: pagine `memcpy(3)`, `memset(3)`, `memcmp(3)`.

In C un array non si copia con `=` e non si confronta con `==`: `eh->dst = mac;` non compila, e `a == b` fra due array confronta gli indirizzi, non il contenuto. Un MAC è un `uint8_t[6]`, quindi per copiarlo, riempirlo o confrontarlo servono funzioni che lavorano su **blocchi di byte**.

#### **9.1. memcpy**

- **Header:** `<string.h>`.
- **Prototipo:** `void *memcpy(void *dest, const void *src, size_t n);`
- **Argomenti:** `dest` è l'indirizzo di destinazione; `src` quello di origine; `n` il numero di byte da copiare.
- **Restituisce:** `dest`. crouter non usa il valore restituito.
- **Effetti:** copia `n` byte da `src` a `dest`. Le due zone **non devono sovrapporsi**; per zone sovrapposte esiste `memmove`.
- **Errori:** nessun codice di errore. Se `n` supera lo spazio di `dest` la funzione scrive oltre il buffer (*buffer overflow*): il controllo spetta al chiamante.
- **In crouter:** copia di MAC e di frame. In `send_request` di [`arp.c`](../src/arp.c): `memcpy(eh->src, ifc->mac, 6);`. In `netio_open` di [`netio.c`](../src/netio.c), il MAC restituito da `ioctl`: `memcpy(ifc->mac, ifr.ifr_hwaddr.sa_data, 6);`. In `arp_output`, la copia del frame nella coda, protetta da `if (len > FRAME_BUF_SZ)`:

  ```c
    memcpy(slot->frame, frame, len);     /* conserva il frame da spedire dopo  */
  ```

L'uso più istruttivo è lo scambio dei MAC in `icmp_input` di [`icmp.c`](../src/icmp.c), che trasforma un Echo Request in un Echo Reply:

```c
    uint8_t tmp[6];
    memcpy(tmp, eh->dst, 6);
    memcpy(eh->dst, eh->src, 6);
    memcpy(eh->src, tmp, 6);
```

Serve una variabile d'appoggio `tmp`, come per scambiare due numeri.

#### **9.2. memset**

- **Header:** `<string.h>`.
- **Prototipo:** `void *memset(void *s, int c, size_t n);`
- **Argomenti:** `s` è l'indirizzo del blocco; `c` il valore da scrivere, usato come byte (`0xFF`, `0`); `n` il numero di byte.
- **Restituisce:** `s`.
- **Effetti:** scrive il byte `c` in ciascuno degli `n` byte.
- **Errori:** nessuno; vale la stessa cautela di `memcpy` su `n`.
- **In crouter:** il MAC broadcast in `send_request`, `memset(eh->dst, 0xFF, 6);`; il MAC cercato a zero, `memset(ap->tha, 0, 6);`; l'azzeramento delle strutture prima di riempirle, `memset(&ifr, 0, sizeof ifr);` in `netio_open` e `memset(ifc, 0, sizeof *ifc);` in `config_load`; l'azzeramento delle tabelle all'avvio, `memset(cache, 0, sizeof cache);` in `arp_init`.

Prima di riempire una struttura che si passa al kernel la si azzera sempre: i campi non usati devono valere 0, non i resti di ciò che c'era prima in quella memoria. La pagina `packet(7)` lo chiede espressamente per `sockaddr_ll`: «The other fields should be 0».

> ⚠️ **sizeof ifc e sizeof *ifc.** In `config_load` `ifc` è un **puntatore** a `struct iface`. `sizeof ifc` vale 8, la dimensione di un puntatore; `sizeof *ifc` vale 48, la dimensione della struct puntata (*reale*). `memset(ifc, 0, sizeof ifc)` compilerebbe e azzererebbe solo i primi 8 byte. Con un array la questione non si pone: `sizeof cache` è già la dimensione dell'intero array.

#### **9.3. memcmp**

- **Header:** `<string.h>`.
- **Prototipo:** `int memcmp(const void *s1, const void *s2, size_t n);`
- **Argomenti:** i due blocchi da confrontare e il numero di byte.
- **Restituisce:** 0 se i primi `n` byte sono uguali; un numero negativo o positivo se il primo byte diverso è minore o maggiore in `s1`.
- **Effetti:** nessuno, legge soltanto.
- **In crouter:** in `arp_learn` di [`arp.c`](../src/arp.c), per accorgersi che un IP ha cambiato MAC:

  ```c
            if (memcmp(cache[i].mac, mac, 6) != 0)   /* il MAC è cambiato?     */
  ```

**Esercizio 9.1.** Un collega «semplifica» lo scambio dei MAC in `icmp_input` così: `memcpy(eh->dst, eh->src, 6); memcpy(eh->src, eh->dst, 6);`. Che cosa contengono i due campi alla fine? E perché `memset(eh->dst, 0xFF, 6)` produce `ff:ff:ff:ff:ff:ff`?

> [!success] Soluzione 9.1
> La prima `memcpy` sovrascrive `dst` con `src`; la seconda copia in `src` il nuovo `dst`, che è già uguale a `src`. Alla fine entrambi i campi contengono il MAC del mittente originale: la risposta tornerebbe al mittente con il **suo** MAC come origine, e il MAC di crouter andrebbe perso. Serve la copia d'appoggio in `tmp`. `memset` scrive il byte `0xFF`, cioè 255, in ciascuno dei 6 byte: è il MAC broadcast.

---

### **10. Testo e indirizzi**

**Dal corso:** [M4 UD1 L5](../../../M4_Tecniche_programmazione_distribuita/UD1/L5/L5%20-%20Codifica%20degli%20indirizzi.md), §3, e [M4 UD1 L6](../../../M4_Tecniche_programmazione_distribuita/UD1/L6/L6%20-%20Select.md), §9, presentano `inet_addr` e `inet_ntoa` per passare dalla notazione puntata ai 32 bit e viceversa. crouter usa le versioni più recenti e più sicure, `inet_pton` e `inet_ntop` (**integrazione**: pagine `inet_pton(3)` e `inet_ntop(3)`).

Gli umani scrivono `"10.0.1.1"`, il pacchetto contiene 4 byte. Le funzioni di questa sezione fanno da ponte, in un senso e nell'altro. La struttura di appoggio è `struct in_addr` di `<netinet/in.h>`: ha un solo campo, `s_addr`, un intero a 32 bit **in network order**.

#### **10.1. inet_pton**

- **Header:** `<arpa/inet.h>`.
- **Prototipo:** `int inet_pton(int af, const char *src, void *dst);` (*presentation to network*).
- **Argomenti:** `af` è la famiglia di indirizzi, `AF_INET` per IPv4; `src` la stringa in notazione puntata; `dst` l'indirizzo di una `struct in_addr` da riempire.
- **Restituisce:** **1** se la conversione è riuscita; **0** se la stringa non è un indirizzo valido; **-1** se la famiglia non è supportata, con `errno` = `EAFNOSUPPORT`.
- **Effetti:** scrive in `dst` i 4 byte dell'indirizzo, in network order.

Prova reale:

```text
inet_pton(10.0.1.1)=1 s_addr=0x0101000a
  byte: 0a 00 01 01
inet_pton(999.0.0.1)=0 inet_pton(10.0.1)=0
inet_pton(af=12345) = -1 errno 97 (Address family not supported by protocol)
```

`s_addr` stampato come intero su x86 sembra «al contrario» (`0x0101000a`), ma i byte in memoria sono quelli giusti, `0a 00 01 01`. Una stringa malformata restituisce **0**, non -1: per questo crouter controlla `!= 1` e non `< 0`. In `parse_cidr` di [`config.c`](../src/config.c):

```c
    if (inet_pton(AF_INET, ip, &a) != 1)
        return -1;
    *addr = a.s_addr;
```

Lo stesso controllo c'è per il gateway delle rotte statiche, `if (inet_pton(AF_INET, gw, &a) != 1)`.

#### **10.2. inet_ntop e ip_str**

- **Header:** `<arpa/inet.h>`.
- **Prototipo:** `const char *inet_ntop(int af, const void *src, char *dst, socklen_t size);` (*network to presentation*).
- **Argomenti:** `af` la famiglia; `src` l'indirizzo binario (per IPv4 una `struct in_addr`); `dst` il buffer di testo da riempire; `size` la sua capienza.
- **Restituisce:** `dst` se riesce; `NULL` in caso di errore, con `errno` = `EAFNOSUPPORT` (famiglia sconosciuta) o `ENOSPC` (buffer troppo piccolo).
- **Effetti:** scrive la stringa, terminatore compreso.
- **Costante utile:** `INET_ADDRSTRLEN` (16, da `<netinet/in.h>`) basta per `"255.255.255.255"` più il terminatore.

Prova reale con un buffer di 8 byte, troppo piccolo:

```text
inet_ntop su buffer 8 -> (nil) errno=No space left on device
```

In crouter `inet_ntop` sta dentro `ip_str` di [`common.h`](../src/common.h), presente in quasi tutti i log:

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

Perché **quattro buffer a rotazione**? `ip_str` restituisce un puntatore a un suo buffer `static`, che sopravvive al `return` ([sezione 12.4](#%2A%2A12.4.%20static%20fuori%20e%20dentro%20le%20funzioni%2A%2A)). In `forward_ip` c'è

```c
    LOG_DEBUG("inoltro %s -> %s via %s dev %s ttl=%u",
              ip_str(ih->saddr), ip_str(ih->daddr),
              e->next_hop ? ip_str(next_hop) : "diretto", out->name, ih->ttl);
```

con tre chiamate nella stessa stampa: con un solo buffer ogni chiamata sovrascriverebbe la precedente prima della stampa, e vedresti tre volte lo stesso indirizzo. Con l'indice che gira 1, 2, 3, 0, 1… (`& 3` equivale al resto della divisione per 4) fino a quattro risultati restano validi insieme. Il limite è reale: una prova con **cinque** chiamate nella stessa `printf`, `ip_str` di `224.0.0.9`, `10.0.0.224`, `10.0.4.100`, `0.0.0.0` e `255.255.255.255`:

```text
ip_str: 224.0.0.9 10.0.0.224 10.0.4.100 0.0.0.0 224.0.0.9
```

L'ultimo indirizzo dovrebbe essere `255.255.255.255`. gcc ha valutato gli argomenti da destra a sinistra (lo standard non fissa l'ordine), quindi `255.255.255.255` è finito nel primo buffer usato, e la quinta chiamata, quella per `224.0.0.9`, ha riusato proprio quel buffer. Nel codice di crouter le chiamate per stampa sono al massimo tre. `mac_str` fa lo stesso con 2 buffer, perché una stampa contiene al massimo due MAC.

La riga `struct in_addr a = { .s_addr = ip_net };` usa un **inizializzatore designato** del C99: crea la struct e ne imposta il campo indicato per nome, azzerando gli altri.

#### **10.3. snprintf e mac_str**

Una stringa C è un array di `char` chiuso dal carattere `'\0'`. `strcpy(dst, src)` copia fino al terminatore **senza sapere quanto è grande `dst`**: con un nome troppo lungo scriverebbe oltre il buffer.

- **Header:** `<stdio.h>`.
- **Prototipo:** `int snprintf(char *str, size_t size, const char *format, ...);`
- **Argomenti:** `str` il buffer di destinazione; `size` la sua capienza; `format` il formato, come in `printf` (sezione 11.3); poi i valori da formattare.
- **Restituisce:** il numero di caratteri che **avrebbe** scritto con spazio illimitato, senza contare il terminatore; un numero negativo in caso di errore di formato. Un valore restituito maggiore o uguale a `size` indica che la stringa è stata troncata.
- **Effetti:** scrive al massimo `size - 1` caratteri e mette **sempre** il terminatore (se `size` > 0).

Prova reale con un buffer di 16 byte (`IF_NAMESIZE`) e un nome di 24 caratteri:

```text
snprintf ret 24 buf [interfaccia_lun] strlen 15
```

In `config_load` di [`config.c`](../src/config.c):

```c
            snprintf(ifc->name, sizeof ifc->name, "%s", name);
```

`ifc->name` è `char name[IF_NAMESIZE]`, 16 byte. `IF_NAMESIZE`, da `<net/if.h>`, è il limite Linux dei nomi di interfaccia, terminatore compreso. In `netio_open` c'è lo stesso schema con `IFNAMSIZ`, sinonimo che vale anch'esso 16:

```c
    snprintf(ifr.ifr_name, IFNAMSIZ, "%s", ifc->name);   /* nome interfaccia   */
```

Il formato `"%s"` è importante: `snprintf(dst, n, name)` interpreterebbe come formato il testo scritto dall'utente nel file di configurazione, e un nome come `eth%s` produrrebbe letture di argomenti inesistenti. Gli altri usi di `snprintf` sono `mac_str` ([sezione 3.4](#%2A%2A3.4.%20Stampare%20in%20esadecimale%2A%2A)) e le colonne di `rib_dump` in [`rib.c`](../src/rib.c).

#### **10.4. sscanf e parse_cidr**

- **Header:** `<stdio.h>`.
- **Prototipo:** `int sscanf(const char *str, const char *format, ...);`
- **Argomenti:** `str` la stringa da analizzare; `format` il modello atteso; poi gli **indirizzi** delle variabili in cui scrivere i campi letti.
- **Restituisce:** il numero di campi letti e assegnati, che può essere minore di quelli richiesti se la stringa smette di corrispondere al modello; `EOF` se l'ingresso finisce prima della prima conversione.
- **Effetti:** scrive nelle variabili indicate.

In `parse_cidr` di [`config.c`](../src/config.c):

```c
static int parse_cidr(const char *s, uint32_t *addr, uint8_t *len)
{
    char ip[INET_ADDRSTRLEN];
    unsigned l;
    if (sscanf(s, "%15[0-9.]/%u", ip, &l) != 2 || l > 32)
        return -1;
```

Il formato si legge a pezzi: `%15[0-9.]` legge al massimo 15 caratteri presi solo fra cifre e punto e li mette in `ip` (16 byte con il terminatore); `/` vuole una barra letterale; `%u` legge un intero senza segno in `l`. Prova reale:

```text
sscanf 10.0.12.1/30 -> 2 [10.0.12.1] 30
sscanf 10.0.1.1 -> 1
sscanf eth1 -> 0
```

Solo la prima stringa ha la forma attesa. La seconda si ferma dopo l'indirizzo perché manca la barra; la terza non comincia nemmeno con una cifra. `sscanf` controlla soltanto la **forma**: che `ip` sia un indirizzo valido lo decide subito dopo `inet_pton`.

**Esercizio 10.1.**

1. Che cosa restituisce `parse_cidr` per `"10.0.1.300/24"`, e quale delle due funzioni lo rifiuta?
2. Perché `ip_str` restituisce un puntatore a un array `static` e non a un array locale?
3. Con quale formato stamperesti un MAC se `mac_str` non esistesse?

> [!success] Soluzione 10.1
> 1. `sscanf` trova la forma giusta: `ip` = `"10.0.1.300"`, `l` = 24, e restituisce 2. Poi `inet_pton` restituisce 0, perché 300 non sta in un ottetto, e `parse_cidr` restituisce -1. `config_load` stampa `direttiva non valida` con il numero di riga.
> 2. Un array locale vive nello stack della funzione e muore al `return`: il puntatore restituito punterebbe a memoria che verrà riusata dalla chiamata successiva. Un array `static` esiste per tutta la vita del processo.
> 3. `"%02x:%02x:%02x:%02x:%02x:%02x"`, passando i sei byte del MAC: è esattamente il formato di `mac_str`.

---

### **11. File di configurazione e log**

**Dal corso:** Il corso non tratta la libreria standard del C; questa sezione è un'**integrazione** basata sulle pagine `fopen(3)`, `fgets(3)`, `strtok(3)`, `printf(3)`, `stdarg(3)`, `gettimeofday(2)`, `localtime(3)`, `isatty(3)`. Il formato del file di configurazione è descritto in [`config.h`](../src/config.h).

#### **11.1. fopen, fgets e fclose**

Il file `conf/r1.conf` della demo contiene tre righe utili e due di commento:

```text
# crouter — configurazione di R1 (demo con RIP dinamico)
# interface <nome> <ip>/<prefisso> [rip]
interface eth1 10.0.1.1/24 rip
interface eth2 10.0.12.1/30 rip
interface eth3 10.0.14.1/30 rip
```

`config_load` lo legge con tre funzioni di `<stdio.h>`.

- **`fopen`:** `FILE *fopen(const char *pathname, const char *mode);`. Apre il file `pathname`; `mode` `"r"` significa sola lettura. Restituisce un puntatore a `FILE`, la struttura con cui la libreria gestisce il file aperto, oppure `NULL` con `errno` impostato: `ENOENT` se il file non esiste (*reale*: `fopen = (nil) errno No such file or directory`), `EACCES` se mancano i permessi.
- **`fgets`:** `char *fgets(char *s, int size, FILE *stream);`. Legge una riga da `stream` in `s`: si ferma dopo il carattere a capo `'\n'`, che **resta** nella stringa, oppure dopo `size - 1` caratteri, e aggiunge il terminatore. Restituisce `s`, oppure `NULL` alla fine del file o in caso di errore. Una riga più lunga di `size - 1` arriva spezzata in più chiamate.
- **`fclose`:** `int fclose(FILE *stream);`. Chiude il file; restituisce 0 oppure `EOF` in caso di errore.

```c
    FILE *f = fopen(path, "r");
    if (!f) {
        LOG_ERR("impossibile aprire la configurazione %s", path);
        return -1;
    }

    char line[256];
    ...
    while (fgets(line, sizeof line, f)) {
```

Il ciclo `while (fgets(…))` termina quando `fgets` restituisce `NULL`, cioè a fine file. Ogni uscita dalla funzione passa da `fclose(f)`, anche quella per errore (sezione 12.6).

#### **11.2. strchr, strtok e strcmp**

Tre funzioni di `<string.h>` riducono ogni riga a parole.

- **`strchr`:** `char *strchr(const char *s, int c);`. Restituisce il puntatore alla prima occorrenza del carattere `c` in `s`, oppure `NULL`. crouter la usa per tagliare i commenti: dove trova `#` scrive il terminatore.
- **`strtok`:** `char *strtok(char *str, const char *delim);`. Spezza una stringa in **token**, pezzi separati da uno qualunque dei caratteri di `delim`. La **prima** chiamata riceve la stringa, le successive ricevono `NULL` per continuare sulla stessa. Restituisce il prossimo token, oppure `NULL` quando non ce ne sono altri. **Modifica** la stringa (scrive `'\0'` al posto dei separatori) e tiene uno stato interno nascosto: non si possono spezzare due stringhe alternando le chiamate, e la funzione non è sicura con più thread (esiste `strtok_r` per questi casi).
- **`strcmp`:** `int strcmp(const char *s1, const char *s2);`. Restituisce 0 se le due stringhe sono uguali, un valore negativo o positivo altrimenti. Si scrive quindi `strcmp(tok, "interface") == 0`, mai `tok == "interface"`, che confronterebbe due indirizzi.

Prova reale sulla riga `"interface eth1 10.0.1.1/24 rip   # LAN di pc1\n"`, con il commento tagliato da `strchr` e i separatori `" \t\r\n"`:

```text
tok [interface]
tok [eth1]
tok [10.0.1.1/24]
tok [rip]
```

Il codice in [`config.c`](../src/config.c):

```c
        char *hash = strchr(line, '#');
        if (hash)
            *hash = '\0';
        ...
        char *tok = strtok(line, " \t\r\n");
        if (!tok)               /* riga vuota o solo commento: salta          */
            continue;

        if (strcmp(tok, "interface") == 0) {
            /* Attesi: <nome> <cidr> [rip] */
            char *name = strtok(NULL, " \t\r\n");
            char *cidr = strtok(NULL, " \t\r\n");
            char *opt  = strtok(NULL, " \t\r\n");
```

Mettere `\r` e `\n` fra i separatori ha un effetto pratico: anche un file scritto su Windows, con le righe chiuse da `\r\n`, viene letto correttamente. `strcmp` torna anche in `main` per gli argomenti della riga di comando: `strcmp(argv[i], "-c") == 0`.

#### **11.3. printf, fprintf, vprintf e gli argomenti variabili**

- **`printf`:** `int printf(const char *format, ...);`. Scrive su `stdout`, l'uscita standard del processo, il testo di `format` sostituendo ogni conversione (`%d` intero, `%u` senza segno, `%s` stringa, `%c` carattere, `%x` esadecimale, `%ld` long, `%zu` `size_t`) con il valore corrispondente. Restituisce il numero di caratteri scritti, oppure un valore negativo. Larghezza e allineamento si indicano fra `%` e la lettera: `%-20s` allinea a sinistra su 20 colonne, ed è il trucco di `rib_dump` per la tabella incolonnata.
- **`fprintf`:** `int fprintf(FILE *stream, const char *format, ...);`. Come `printf`, ma sul file indicato. In `usage` di [`main.c`](../src/main.c) scrive su `stderr`, il canale degli errori: `fprintf(stderr, "uso: %s -c <file di configurazione> [-v]\n", argv0);`.
- **`vprintf`:** `int vprintf(const char *format, va_list ap);`. Come `printf`, ma riceve gli argomenti già raccolti in una `va_list`.
- **`putchar`:** `int putchar(int c);`. Scrive un carattere su `stdout`.

`log_msg` in [`log.c`](../src/log.c) è una funzione **variadica**, cioè con un numero variabile di argomenti, come `printf`. Lo si vede dai tre puntini nel prototipo di [`log.h`](../src/log.h):

```c
void log_msg(int lvl, const char *fmt, ...) __attribute__((format(printf, 2, 3)));
```

Per inoltrare a `vprintf` gli argomenti ricevuti si usano le macro di `<stdarg.h>`: `va_list` è il tipo della lista, `va_start(ap, fmt)` la apre a partire dall'ultimo parametro con nome, `va_end(ap)` la chiude.

```c
    va_list ap;
    va_start(ap, fmt);
    vprintf(fmt, ap);
    va_end(ap);
    putchar('\n');
```

L'attributo `format(printf, 2, 3)` è un'estensione di GCC: dice che il parametro 2 è un formato alla `printf` e che i valori cominciano dal parametro 3. Così `-Wall` controlla che ogni `%d` e `%s` dei log corrisponda al tipo dell'argomento, come farebbe con `printf`.

#### **11.4. Ora del log, gettimeofday e localtime_r**

Ogni riga di log comincia con l'ora al millisecondo, per esempio `17:17:26.699 [DBG ]`.

- **`gettimeofday`:** `int gettimeofday(struct timeval *tv, struct timezone *tz);`, da `<sys/time.h>`. Scrive in `tv` l'ora corrente come secondi (`tv_sec`) e microsecondi (`tv_usec`) dal 1° gennaio 1970; `tz` è obsoleto e si passa `NULL`. Restituisce 0 oppure -1. È l'ora **di calendario**: può saltare avanti o indietro se qualcuno regola l'orologio.
- **`localtime_r`:** `struct tm *localtime_r(const time_t *timep, struct tm *result);`, da `<time.h>`. Spezza un istante in secondi in ore, minuti, secondi, giorno… del fuso locale, dentro la `struct tm` fornita dal chiamante. Restituisce `result`, oppure `NULL` in caso di errore. La variante senza `_r`, `localtime`, usa invece un buffer statico condiviso: `_r` sta per *reentrant*.

```c
    struct timeval tv;
    struct tm tm;
    gettimeofday(&tv, NULL);
    localtime_r(&tv.tv_sec, &tm);
```

e poi `printf("%02d:%02d:%02d.%03ld [%s] ", tm.tm_hour, tm.tm_min, tm.tm_sec, tv.tv_usec / 1000, tag[lvl]);`. I timer di RIP e ARP **non** usano questo orologio ma quello monotono della [sezione 17.3](#%2A%2A17.%20Segnali%2C%20tempo%20e%20numeri%20casuali%2A%2A).

#### **11.5. isatty, fileno, putchar e fflush**

- **`fileno`:** `int fileno(FILE *stream);`, da `<stdio.h>`. Restituisce il file descriptor (sezione 14.1) di un `FILE`; per `stdout` è 1.
- **`isatty`:** `int isatty(int fd);`, da `<unistd.h>`. Restituisce 1 se `fd` è un terminale, 0 altrimenti (con `errno` = `ENOTTY`).
- **`fflush`:** `int fflush(FILE *stream);`. Scrive subito ciò che la libreria tiene ancora nel suo buffer. Restituisce 0 oppure `EOF`.

`log_msg` colora i livelli con le sequenze ANSI (`"\033[1;31m"` è grassetto rosso) solo se `isatty(fileno(stdout))` è vero: quando l'uscita è rediretta su un file, come nei log della demo, i codici di colore sarebbero caratteri sporchi. Per lo stesso motivo serve `fflush(stdout)` alla fine di ogni messaggio: verso un terminale la libreria svuota il buffer a ogni a capo, ma verso un file lo svuota solo quando è pieno. Senza `fflush`, se crouter terminasse in modo anomalo, le ultime righe di log, proprio quelle che servono, andrebbero perse.

**Esercizio 11.1.** Che cosa fa `config_load` con queste tre righe? `interface eth1 10.0.1.1/24 rip # LAN`, `interface eth4`, `   # solo commento`.

> [!success] Soluzione 11.1
> Prima riga: `strchr` trova `#` e tronca la riga; `strtok` produce `interface`, `eth1`, `10.0.1.1/24`, `rip`; `parse_cidr` riesce e l'interfaccia viene aggiunta con RIP attivo. Seconda riga: dopo `interface` e `eth4` il terzo `strtok` restituisce `NULL`, quindi `cidr` è nullo e il codice salta a `err`: log `<file>:<riga>: direttiva non valida`, `fclose` e -1, e `main` termina con codice 1. Terza riga: dopo il taglio restano solo spazi, il primo `strtok` restituisce `NULL` e la riga viene saltata con `continue`.

---

### **12. Come è organizzato il codice**

**Dal corso:** Stack e chiamate di funzione in Sistemi Operativi 1, [M1 UD1 L2](../../../../2_Sistemi%20Operativi%201/M1_Architettura_del_calcolatore/UD1/L2%20-%20Chiamate%20di%20procedura%20e%20risposta%20alle%20interruzioni.md), §4; zone di memoria di un processo nel [capitolo 01, sezione 14.2](01-protocolli-e-sistema.md#%2A%2A14.2.%20La%20memoria%20di%20un%20processo%2A%2A). Preprocessore, `static` ed estensioni di GCC sono un'**integrazione**.

#### **12.1. Include guard**

`#include` copia alla lettera il contenuto di un file nel punto in cui compare; lo fa il **preprocessore**, un passaggio che precede la compilazione vera. `main.c` riceve [`common.h`](../src/common.h) sia direttamente sia tramite `arp.h`, `netio.h` e gli altri: senza precauzioni le struct sarebbero definite più volte e la compilazione fallirebbe. Ogni header di crouter è quindi racchiuso in una **include guard**:

```c
#ifndef CROUTER_COMMON_H          /* include guard: evita doppie inclusioni */
#define CROUTER_COMMON_H
```

con `#endif /* CROUTER_COMMON_H */` in fondo. La prima volta la macro non esiste e il contenuto passa, definendola; le volte successive `#ifndef` è falso e il contenuto viene saltato. Le parentesi angolari (`#include <stdint.h>`) indicano un header di sistema, le virgolette (`#include "log.h"`) un header del progetto.

#### **12.2. Macro, costanti e macro variadiche**

**`#define`** è una sostituzione di testo fatta dal preprocessore: `FRAME_BUF_SZ` diventa `2048` ovunque compaia. Una macro non ha tipo né occupa memoria. Le costanti di crouter: `MAX_IFACES`, `FRAME_BUF_SZ`, `ETH_HDR_LEN`, `ETHERTYPE_IPV4`, `ETHERTYPE_ARP` in `common.h`; `RIB_MAX` e `RIP_INFINITY` in [`rib.h`](../src/rib.h); `RIP_PORT` e `RIP_MCAST_HOST` in [`ripd.h`](../src/ripd.h); `MAX_STATIC` in [`config.h`](../src/config.h); i tipi e codici ICMP in [`icmp.h`](../src/icmp.h); le dimensioni delle tabelle e i tempi ARP in [`arp.c`](../src/arp.c); i comandi e i timer RIP in [`ripd.c`](../src/ripd.c).

**Macro variadiche.** In [`log.h`](../src/log.h):

```c
#define LOG_ERR(...)   log_msg(LOG_L_ERR,   __VA_ARGS__)
#define LOG_WARN(...)  log_msg(LOG_L_WARN,  __VA_ARGS__)
#define LOG_INFO(...)  log_msg(LOG_L_INFO,  __VA_ARGS__)
#define LOG_DEBUG(...) log_msg(LOG_L_DEBUG, __VA_ARGS__)
```

`...` accetta un numero qualsiasi di argomenti, `__VA_ARGS__` li reinserisce. `LOG_ERR("socket(%s): %s", ifc->name, strerror(errno));` diventa `log_msg(LOG_L_ERR, "socket(%s): %s", ifc->name, strerror(errno));`.

Anche molte costanti di sistema di questo capitolo sono macro: `AF_PACKET`, `SIOCGIFINDEX`, `FD_SETSIZE`, `IN_MULTICAST` (che è una macro con parametro). Il loro «header di origine» è quello in cui compare il `#define`.

#### **12.3. enum come indici**

Un **`enum`** dà nomi a interi consecutivi a partire da 0: `enum { LOG_L_ERR, LOG_L_WARN, LOG_L_INFO, LOG_L_DEBUG };` in `log.h` e `enum { ORIG_CONNECTED, ORIG_STATIC, ORIG_RIP };` in `rib.h`. crouter li usa come **indici di array**: `tag[lvl]` e `col[lvl]` in `log_msg`, `dist[e->origin]` e `origin_ch[e->origin]` in [`rib.c`](../src/rib.c):

```c
static const uint8_t dist[]      = { 0, 1, 120 };
/* Lettera mostrata nei log/dump per ciascuna origine. */
static const char    origin_ch[] = { 'C', 'S', 'R' };
```

Per questo l'ordine dei nomi nell'`enum` conta: spostare `ORIG_RIP` in testa cambierebbe le lettere `C`, `S`, `R` della tabella.

#### **12.4. static fuori e dentro le funzioni**

**`static` fuori dalle funzioni significa privato del file.** Le tabelle `static struct cache_entry cache[ARP_CACHE_SZ];` e `static struct pend_entry pend[ARP_PEND_SZ];` in [`arp.c`](../src/arp.c), `static struct rib_entry tab[RIB_MAX];` in [`rib.c`](../src/rib.c) sono invisibili agli altri moduli, che devono passare da `arp_lookup`, `rib_set` e così via. `arp.c` e `ripd.c` hanno entrambi una `static void send_request(...)`, con parametri diversi, senza conflitto. Sono tabelle a dimensione fissa: crouter non usa `malloc`, quindi non può avere perdite di memoria.

**`static` dentro una funzione significa che la variabile conserva il valore.** Una variabile locale normale nasce a ogni chiamata nello **stack** e muore all'uscita; una locale `static` nasce una volta sola, parte da 0 e sopravvive fra una chiamata e l'altra. Esempi: i contatori `static uint16_t ip_id` in `icmp_send_error` e `send_packet`, che numerano i pacchetti; `buf` e `i` di `ip_str` (il buffer deve esistere dopo il `return`). In `main` c'è anche un motivo di spazio, scritto nel commento:

```c
    /* 'static' per queste strutture grandi: vanno nel segmento dati, non
     * nello stack (che ha spazio limitato). */
    static struct router rt;
```

e lo stesso vale per `st[]` e per il buffer `frame[]`.

#### **12.5. static inline nelle header**

`prefix_to_mask`, `mono_now`, `ip_str`, `mac_str` e `ip_is_ours` sono definite con il corpo dentro `common.h`, incluso da tutti i `.c`. Senza `static`, il linker vedrebbe la stessa funzione definita in ogni file oggetto e segnalerebbe un errore; con `static` ogni file ha la sua copia privata. `inline` suggerisce al compilatore di copiare il corpo nel punto di chiamata invece di fare una chiamata vera: per funzioni di due righe è più veloce. Una conseguenza curiosa: ogni file `.c` ha i **suoi** quattro buffer di `ip_str`, perché ha la sua copia della funzione.

#### **12.6. const, goto err e il cast a void**

**`const`** davanti al tipo puntato promette che la funzione **non modificherà** quella memoria: `bool ipv4_valid(const uint8_t *p, size_t avail)` legge soltanto, `icmp_send_error(…, const uint8_t *orig, …)` cita il pacchetto originale senza toccarlo. Il compilatore rifiuta le scritture attraverso un puntatore `const`. Le tabelle `static const` di `rib.c` e `log.c` e il `RIP_MCAST_MAC` di `ripd.c` sono costanti in sola lettura.

**`goto err`.** In `config_load` ogni errore di sintassi salta a un'unica etichetta:

```c
err:
        LOG_ERR("%s:%d: direttiva non valida", path, ln);
        fclose(f);
        return -1;
```

Il commento del codice lo chiama «l'uso pulito del goto in C»: un solo punto di uscita per gli errori, che chiude il file in un posto solo invece di ripetere `fclose` in sei rami.

**Il cast a void.** `(void)len;` in `ripd_input` e in `icmp_input` non fa nulla: dichiara che il parametro `len` è volutamente inutilizzato, e così `-Wextra` non lo segnala. Il commento accanto spiega perché non serve: i limiti sono già stati verificati su `tot_len`.

#### **12.7. Estensioni di GCC**

Il [`Makefile`](../Makefile) compila con `-std=gnu11`, cioè C11 più le estensioni GNU, e con `-Wall -Wextra` per avere tutti gli avvisi ragionevoli. crouter usa tre estensioni di GCC, che non richiedono header:

| Estensione | Dove | A che cosa serve |
|---|---|---|
| `__attribute__((packed))` | struct di protocollo in `common.h` e `ripd.c` | niente padding ([sezione 6.2](#%2A%2A6.2.%20L'attributo%20packed%2A%2A)) |
| `__attribute__((format(printf, 2, 3)))` | `log_msg` in `log.h` | controllo dei formati dei log ([sezione 11.3](#%2A%2A11.3.%20printf,%20fprintf,%20vprintf%20e%20gli%20argomenti%20variabili%2A%2A)) |
| `__builtin_popcount(x)` | `process_entry` in `ripd.c` | conta i bit a 1 di un `unsigned int` ([sezione 8.5](#%2A%2A8.5.%20Broadcast%20di%20rete%20e%20maschere%20contigue%2A%2A)) |

**Esercizio 12.1.**

1. Perché `ip_is_ours` può stare in un header e `rib_lookup` no?
2. Che cosa succederebbe se `static uint16_t ip_id` in `send_packet` perdesse lo `static`?
3. Perché `ripd.c` può chiamare `send_request` senza confondersi con quella di `arp.c`?

> [!success] Soluzione 12.1
> 1. `ip_is_ours` è `static inline` e non ha stato proprio: ogni file può averne una copia senza problemi. `rib_lookup` lavora sulla tabella `tab`, che è `static` dentro `rib.c` e deve esistere una volta sola: la funzione deve stare in quel file, e gli altri ne conoscono solo il prototipo in `rib.h`.
> 2. Diventerebbe una variabile locale che rinasce a ogni chiamata con il valore iniziale `0x1000`: tutti gli annunci RIP avrebbero lo stesso identificativo IP. Con `static` il valore sopravvive e cresce di uno a ogni pacchetto, come si vede nella cattura (`id 4105`, poi `id 4107`).
> 3. Perché entrambe sono `static`, cioè private del proprio file: il linker non le vede e ogni file chiama la propria.

> ✅ **Punto di sosta 2.** Devi saper: estrarre versione e IHL da `ver_ihl` e l'offset da `frag_off`; spiegare `prefix_to_mask` e il caso `len == 0`; usare `memcpy` e `memset` sui MAC; dire che cosa restituiscono `inet_pton`, `inet_ntop` e `snprintf` e perché `ip_str` ha quattro buffer; seguire `config_load` su una riga del file; spiegare `static`, `static inline`, le include guard e le macro `LOG_*`.

---

### **13. Errori delle chiamate di sistema**

**Dal corso:** Sistemi Operativi 1, [M2 UD1 L4 — Interfacce dei sistemi operativi](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L4%20-%20Interfacce%20dei%20Sistemi%20Operativi.md), §5–§8 (interfaccia programmativa e trap); [capitolo 01, sezione 14.4](01-protocolli-e-sistema.md#%2A%2A14.4.%20Le%20chiamate%20di%20sistema%2A%2A). Riferimento: pagine `errno(3)` e `strerror(3)`.

#### **13.1. La convenzione del -1**

Una **chiamata di sistema** chiede un servizio al kernel ([capitolo 01, sezione 14.4](01-protocolli-e-sistema.md#%2A%2A14.4.%20Le%20chiamate%20di%20sistema%2A%2A)). Quasi tutte le funzioni di sistema di questo capitolo seguono la stessa convenzione per segnalare un fallimento: restituiscono **-1** (oppure `NULL` se restituiscono un puntatore, `SIG_ERR` nel caso di `signal`) e scrivono **il motivo** in una variabile globale, `errno`. Il valore restituito dice *se* è andata male; `errno` dice *perché*.

| Funzione | Successo | Fallimento |
|---|---|---|
| `socket` | un file descriptor ≥ 0 | -1 |
| `ioctl`, `bind`, `setsockopt`, `close` | 0 | -1 |
| `recvfrom`, `send` | numero di byte | -1 |
| `select` | numero di fd pronti, 0 al timeout | -1 |
| `fopen` | puntatore a `FILE` | `NULL` |
| `inet_ntop` | il buffer | `NULL` |
| `signal` | il gestore precedente | `SIG_ERR` |

Per questo il codice di crouter ha sempre la stessa forma: `if (chiamata(...) < 0) { LOG_...(..., strerror(errno)); ... }`.

#### **13.2. errno e strerror**

- **`errno`**, da `<errno.h>`: un intero (in realtà una macro che si comporta come una variabile, con una copia per thread) in cui le funzioni scrivono il codice dell'ultimo errore. Le chiamate riuscite **non** lo azzerano: ha senso leggerlo **solo subito dopo** una chiamata fallita, e prima di qualunque altra chiamata che potrebbe cambiarlo.
- **`strerror`**: `char *strerror(int errnum);`, da `<string.h>`. Restituisce un puntatore a una stringa leggibile che descrive il codice, nella lingua del sistema. La stringa non va modificata e può essere sovrascritta da una chiamata successiva.

In `netio_open` di [`netio.c`](../src/netio.c):

```c
    int fd = socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL));
    if (fd < 0) {                          /* socket() torna -1 su errore     */
        LOG_ERR("socket(%s): %s", ifc->name, strerror(errno));
        return -1;
    }
```

`strerror(errno)` è valutato come argomento di `LOG_ERR`, quindi prima di qualunque altra chiamata di sistema: il valore è ancora quello di `socket`.

#### **13.3. I codici che incontrerai**

I testi sono quelli restituiti da `strerror` sulla glibc della prova (*reale*):

| Codice | Valore | Testo di `strerror` | Dove si incontra in crouter |
|---|---:|---|---|
| `EPERM` | 1 | Operation not permitted | `socket(AF_PACKET, …)` senza privilegi |
| `ENOENT` | 2 | No such file or directory | `fopen` di un file di configurazione inesistente |
| `EINTR` | 4 | Interrupted system call | `select` o `recvfrom` interrotte da un segnale |
| `EBADF` | 9 | Bad file descriptor | un fd non aperto o già chiuso |
| `EAGAIN`, `EWOULDBLOCK` | 11 | Resource temporarily unavailable | `recvfrom` non bloccante a coda vuota |
| `ENODEV` | 19 | No such device | `ioctl(SIOCGIFINDEX)` con un nome di interfaccia sbagliato |
| `ENOSPC` | 28 | No space left on device | `inet_ntop` con buffer troppo piccolo |
| `EAFNOSUPPORT` | 97 | Address family not supported by protocol | `inet_pton` con famiglia sconosciuta |

Su Linux `EAGAIN` e `EWOULDBLOCK` hanno lo stesso valore; il codice li confronta entrambi perché POSIX permette che siano diversi su altri sistemi.

**Esercizio 13.1.** Uno studente avvia crouter senza `sudo`, poi con `sudo` ma con `interface eth9 …` nel file. Quali righe di log vede nei due casi, e quale codice di uscita?

> [!success] Soluzione 13.1
> Senza privilegi `socket` fallisce con `EPERM`: `netio_open` stampa `socket(eth1): Operation not permitted` e restituisce -1, e `main` termina con `return 1`. Con i privilegi ma un nome sbagliato, `socket` riesce e fallisce la prima `ioctl` con `ENODEV`: il log è `SIOCGIFINDEX(eth9): No such device`, la socket viene chiusa con `close(fd)` e `main` termina ancora con 1. I due codici sono stati verificati con programmi di prova, il primo da utente normale con una vera socket `AF_PACKET`, il secondo con `ioctl` su una socket UDP, perché la pagina `netdevice(7)` ammette queste richieste su qualunque socket.

---

### **14. Creare e configurare le socket**

Riparti dalla nozione di descrittore del capitolo 01. È un piccolo intero con cui il processo indica al kernel una risorsa, in questo caso un canale per ricevere e trasmettere frame. Segui [netio.c](../src/netio.c). La chiamata `socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL))` chiede un endpoint Linux a livello link (`AF_PACKET`), con l'header Ethernet incluso (`SOCK_RAW`), per tutti gli EtherType (`ETH_P_ALL`, da `<net/ethernet.h>`). Il terzo argomento va in network order. `socket`, dichiarata in `<sys/socket.h>`, restituisce il descrittore o -1 con `errno`.

Con `ioctl(fd, SIOCGIFINDEX, &ifr)` il kernel legge il nome già scritto in `ifr.ifr_name` e riempie l'indice dell'interfaccia. Con `SIOCGIFHWADDR` riempie invece l'indirizzo hardware, da cui il programma copia sei byte. L'argomento `&ifr` serve proprio perché la chiamata deve aggiornare l'oggetto. Un -1 in questa fase porta al log e alla chiusura del descrittore con `close` da `<unistd.h>`.

Per `bind(fd, (struct sockaddr *)&sll, sizeof sll)`, il primo argomento identifica la socket, il secondo contiene famiglia, protocollo e indice dell'interfaccia e il terzo dice al kernel quanti byte leggere. Il cast permette di usare l'interfaccia generica di `bind` con la struttura Linux `sockaddr_ll` di `<linux/if_packet.h>`. Infine `setsockopt(fd, SOL_PACKET, PACKET_ADD_MEMBERSHIP, &mr, sizeof mr)` chiede al livello packet una membership sull'interfaccia indicata da `mr_ifindex`, con `PACKET_MR_PROMISC` come tipo. Il progetto registra un avviso se questa opzione fallisce e può proseguire.

### **15. Ricevere e trasmettere frame**

In `recvfrom(fd, buf, sz, MSG_DONTWAIT, (struct sockaddr *)&from, &fl)`, `buf` è la memoria scrivibile, `sz` è la capacità, il flag richiede una lettura non bloccante e gli ultimi due argomenti permettono di ricevere i metadati con la loro dimensione. Il risultato è di tipo `ssize_t` proprio per rappresentare anche -1. In caso di successo usa la lunghezza restituita come confine del frame, anche se il buffer è più grande. Il codice riprova dopo `EINTR`, torna al ciclo principale se non c'è nulla da leggere con `EAGAIN` o `EWOULDBLOCK` e scarta le indicazioni `PACKET_OUTGOING` e `PACKET_OTHERHOST`.

`send(fd, frame, len, 0)` consegna al kernel i byte già preparati, dall'header Ethernet in poi. Il descrittore lega l'invio alla relativa interfaccia. `len` è il numero di byte da inviare e 0 indica l'assenza di flag aggiuntivi. Il wrapper `netio_send` scrive un avviso se `send` restituisce un valore negativo.

### **16. Attendere gli eventi con select**

Segui il ciclo in [main.c](../src/main.c). `fd_set`, `FD_ZERO`, `FD_SET` e `FD_ISSET` vengono da `<sys/select.h>`. Pensa al set come a una lista compatta di numeri di descrittore. Il programma la svuota e aggiunge le socket da sorvegliare. Il primo argomento di `select` è il descrittore più alto più uno. Gli altri indicano gli insiemi per lettura, scrittura ed eccezioni e un timeout. Il set di lettura in uscita contiene i descrittori pronti e per questo si ricostruisce al giro successivo. Il risultato positivo segnala descrittori pronti, zero un timeout e -1 un errore. Il timeout permette al programma di tornare ad aggiornare i timer anche quando la rete tace.

### **17. Segnali, tempo e numeri casuali**

I segnali sono notifiche asincrone del sistema operativo. In [main.c](../src/main.c) gli handler registrano richieste di arresto o di stampa della tabella, poi il ciclo principale esegue il lavoro. `SIGUSR1` consente di chiedere il dump osservato nella demo. Per gli intervalli del protocollo, un orologio monotono è adatto perché misura tempo trascorso senza i salti dell'orologio civile. Il jitter degli annunci RIP usa valori pseudocasuali per distribuire gli invii nel tempo. Il [capitolo 07](07-rip-e-frr.md) mostra come vengono usati.

### **18. Riepilogo, domande e soluzioni**

**Perché preparare di nuovo il set di lettura?** Perché dopo l'attesa contiene solo ciò che è risultato pronto. **Perché la capacità del buffer e la lunghezza ricevuta sono due valori diversi?** La capacità indica quanta memoria si può scrivere, la lunghezza indica quanta memoria contiene dati da interpretare. **Perché `bind` riceve `sizeof sll`?** Perché il puntatore generico non comunica da solo la dimensione della struttura.

### **19. Indice dei simboli**

Per `uint8_t`, `uint16_t`, `uint32_t`, consulta la sezione 2. Per `htons`, `ntohs`, `htonl`, `ntohl`, la sezione 7. Per `memcpy`, `memset` e `memcmp`, la sezione 9. Per `inet_pton` e `inet_ntop`, la sezione 10. Per `errno`, la sezione 13. Per `socket`, `bind`, `setsockopt`, `ioctl` e `sockaddr_ll`, la sezione 14. Per `recvfrom` e `send`, la sezione 15. Per `select` e `FD_*`, la sezione 16. Per il contesto completo di chiamata consulta la [mappa della codebase](09-codebase.md).
