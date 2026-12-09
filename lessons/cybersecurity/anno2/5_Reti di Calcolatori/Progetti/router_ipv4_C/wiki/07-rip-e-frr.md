# **Capitolo 07 — RIPv2 nel codice e con FRRouting**

I nomi delle porte e i MAC degli esempi di questo capitolo appartengono alla demo con namespace Linux (WSL o Lima). In IMUNES i link e gli IPv4 sono gli stessi, mentre R1 usa `eth0` verso pc1, `eth1` verso R2 ed `eth2` verso R4. Vedi [R1-crouter in IMUNES e WSL](r1-imunes-e-wsl.md).

[← Indice](README.md) · Prerequisiti: [capitolo 01, sezioni 10–13](01-protocolli-e-sistema.md#%2A%2A10.%20La%20tabella%20di%20routing%20e%20il%20longest%20prefix%20match%2A%2A), [capitolo 02](02-c-per-reti.md), [capitolo 06](06-inoltro.md) · Tempo: 3–3,5 ore, in due sedute · Capitolo successivo: [08 — La demo e il cambio di percorso](08-demo-e-guasto.md)

> 💡 **Come usare questo capitolo.** Nel capitolo 01 hai visto **che cosa** fa RIP: ogni router racconta ai vicini le reti che raggiunge, chi ascolta somma 1 e tiene la strada migliore. Qui vediamo **come lo fa crouter**, riga per riga, e come i suoi messaggi vengono capiti da FRRouting. Per ogni passaggio importante trovi gli argomenti della funzione con valori d'esempio, che cosa cambia nello stato del programma e chi usa il risultato.
>
> - **Prima seduta (1,5 ore):** sezioni 1–4, cioè il formato dei messaggi sui byte catturati, la costruzione dei pacchetti e i controlli all'ingresso.
> - **Seconda seduta (1,5–2 ore):** sezioni 5–9, cioè l'aggiornamento della tabella, il poisoned reverse, i timer, i percorsi a costo uguale e la collaborazione con FRR.
>
> Gli output marcati *reale* vengono dai file di cattura del 7/12/2026, con il link al file. Quelli marcati *illustrativo* sono esempi costruiti per spiegare, e lo dicono. Il guasto del collegamento R2–R3 e le misure dei tempi sono nel [capitolo 08](08-demo-e-guasto.md).

**Esercizio lampo.** Prova a rispondere prima di leggere: se ci riesci, il capitolo ti servirà come ripasso. R4 annuncia a crouter `10.0.4.0/24` con metrica 3 (cioè 2 più l'`offset-list`), mentre crouter ha già la rotta via R2 a metrica 3. Che cosa fa `process_entry`? E se un secondo dopo R2 annunciasse la stessa rete con metrica 16?

> [!success] Soluzione dell'esercizio lampo
> Annuncio di R4: la metrica diventa 3 + 1 = 4; il gateway è diverso da quello attuale e 4 non è migliore di 3, quindi la rotta resta via R2 e non cambia nulla ([sezione 5.5](#%2A%2A5.5.%20Le%20regole%20di%20aggiornamento%20complete%2A%2A)). Annuncio di R2 con 16: stesso gateway e metrica infinita, quindi parte la cancellazione: metrica 16, `garbage_at` impostato, `changed` a vero e triggered update. Da quel momento `rib_lookup` ignora la rotta, e chi la usa riceve *Destination Net Unreachable*, finché il successivo annuncio di R4 (metrica 4 < 16) non la sostituisce. È esattamente la sequenza registrata nel guasto della demo, raccontata nel [capitolo 08](08-demo-e-guasto.md#%2A%2A3.%20Dal%20guasto%20alla%20ripresa%2A%2A).

### **Indice del capitolo**

1. [Da dove partiamo, i richiami dal capitolo 01](#%2A%2A1.%20Da%20dove%20partiamo,%20i%20richiami%20dal%20capitolo%2001%2A%2A)
2. [Il formato dei messaggi, byte per byte](#%2A%2A2.%20Il%20formato%20dei%20messaggi,%20byte%20per%20byte%2A%2A)
3. [Come crouter costruisce i pacchetti](#%2A%2A3.%20Costruire%20e%20inviare%20i%20messaggi%2A%2A)
4. [ripd_input, i controlli su un messaggio ricevuto](#%2A%2A4.%20I%20controlli%20all%27ingresso%2A%2A)
5. [process_entry, da una voce alla tabella](#%2A%2A5.%20Da%20una%20voce%20alla%20tabella%2A%2A)
6. [Il poisoned reverse sull'interfaccia di uscita](#%2A%2A6.%20Perch%C3%A9%20si%20usa%20il%20poisoned%20reverse%2A%2A)
7. [I tempi di RIP nel codice](#%2A%2A7.%20I%20tempi%20di%20RIP%20nel%20codice%2A%2A)
8. [Percorsi a costo uguale e offset-list di R4](#%2A%2A8.%20Percorsi%20a%20costo%20uguale%20e%20offset-list%20di%20R4%2A%2A)
9. [Come FRR e crouter collaborano](#%2A%2A9.%20Come%20FRR%20e%20crouter%20collaborano%2A%2A)
10. [Riepilogo, domande e soluzioni](#%2A%2A10.%20Riepilogo,%20domande%20e%20soluzioni%2A%2A)

---

### **1. Da dove partiamo, i richiami dal capitolo 01**

**Dal corso:** [M2 UD7 L2 — Instradamento intradominio](../../../M2_Protocolli_rete_TCP_IP/UD7/L2%20-%20Instradamento%20intradominio.md), §2–§6; [M2 UD7 L3 — Da RIP a OSPF](../../../M2_Protocolli_rete_TCP_IP/UD7/L3%20-%20Da%20RIP%20a%20OSPF.md), §1–§3. Riepilogo: [RECAP 04](../../../M6_Recaps/RECAP_04_Routing_dinamico_IPv6_IPsec.md), §2. Fonte normativa: RFC 2453.

#### **1.1. Che cosa devi già sapere**

I concetti di RIP sono spiegati una volta sola, nel capitolo 01. Prima di proseguire controlla di saperli raccontare; se uno ti manca, segui il link.

| Concetto | In una riga | Dove è spiegato |
|---|---|---|
| perché servono rotte dinamiche | le statiche vanno scritte su ogni router, in entrambe le direzioni, e non reagiscono ai guasti | [01 §10.3](01-protocolli-e-sistema.md#%2A%2A10.3.%20Rotte%20connesse,%20statiche%20e%20dinamiche%2A%2A) |
| distance vector | ogni router annuncia ai vicini «rete, distanza»; nessuno conosce la mappa intera | [01 §11.1](01-protocolli-e-sistema.md#%2A%2A11.1.%20L'idea,%20ogni%20router%20racconta%20ai%20vicini%2A%2A) |
| regola di aggiornamento | metrica ricevuta + 1; si tiene la migliore (Bellman-Ford distribuito) | [01 §11.2](01-protocolli-e-sistema.md#%2A%2A11.2.%20La%20regola%20di%20aggiornamento%2A%2A) |
| metrica e infinito | numero di salti; 16 vuol dire irraggiungibile | [01 §11.3](01-protocolli-e-sistema.md#%2A%2A11.3.%20La%20metrica%20di%20RIP%20e%20l'infinito%20a%2016%2A%2A) |
| conteggio all'infinito | due router si rimbalzano una rete scomparsa, +1 a ogni scambio | [01 §11.4](01-protocolli-e-sistema.md#%2A%2A11.4.%20Il%20conteggio%20all'infinito%2A%2A) |
| split horizon e poisoned reverse | non dire al vicino la rotta che passa da lui, oppure dirgliela a 16 | [01 §11.5](01-protocolli-e-sistema.md#%2A%2A11.5.%20Split%20horizon%20e%20poisoned%20reverse%2A%2A) |
| RIPv1 e RIPv2 | v2 aggiunge maschera, next hop, multicast `224.0.0.9` | [01 §12.1](01-protocolli-e-sistema.md#%2A%2A12.1.%20RIPv1%20e%20RIPv2%2A%2A) |
| Request e Response | «mandami la tabella» e «ecco la mia tabella» | [01 §12.2](01-protocolli-e-sistema.md#%2A%2A12.2.%20I%20messaggi,%20Request%20e%20Response%2A%2A) |
| timer 30/180/120 | periodico, scadenza, cancellazione | [01 §12.3](01-protocolli-e-sistema.md#%2A%2A12.3.%20I%20tempi%20di%20RIP%2A%2A) |
| `offset-list` | R4 si annuncia più caro di 1 e diventa la riserva | [01 §12.4](01-protocolli-e-sistema.md#%2A%2A12.4.%20RIP%20nella%20demo%2A%2A) |
| FRR, `zebra`, `ripd`, `metric 20` | i demoni sugli altri router e la tabella del kernel | [01 §13](01-protocolli-e-sistema.md#%2A%2A13.%20FRRouting%20e%20il%20suo%20ruolo%20nel%20laboratorio%2A%2A) |
| UDP, porta 520, pseudo-header | il trasporto di RIP | [01 §7.2](01-protocolli-e-sistema.md#%2A%2A7.2.%20L'header%20UDP%2A%2A) |
| multicast e MAC `01:00:5e:00:00:09` | il gruppo di tutti i router RIPv2 | [01 §9](01-protocolli-e-sistema.md#%2A%2A9.%20Multicast,%20un%20messaggio%20per%20un%20gruppo%2A%2A) |

Servono anche due strumenti del C: le struct sovrapposte ai byte e le conversioni `htons`/`ntohl` fra ordine di rete e ordine dell'host. Sono nel [capitolo 02](02-c-per-reti.md). La tabella di routing di crouter (`struct rib_entry`, `rib_set`, `rib_lookup`) è nel [capitolo 06](06-inoltro.md).

#### **1.2. La mappa del modulo ripd.c**

Tutto RIP sta in [`ripd.c`](../src/ripd.c), circa 440 righe. Il resto del programma lo tocca in tre punti soltanto:

| Chi chiama | Funzione di `ripd.c` | Quando | Che cosa fa |
|---|---|---|---|
| `main`, all'avvio | [`ripd_init`](../src/ripd.c#L201) | una volta | decide se RIP è attivo, manda le Request, programma il primo periodico |
| `handle_frame`, per ogni frame UDP/520 per noi | [`ripd_input`](../src/ripd.c#L323) | a ogni messaggio ricevuto | controlla il messaggio; risponde alle Request; passa ogni voce delle Response a `process_entry` |
| il ciclo degli eventi di `main` | [`ripd_tick`](../src/ripd.c#L392) | a ogni giro, almeno ogni 500 ms | timer delle rotte, triggered update, periodico |

Dentro il modulo lavorano altre funzioni, tutte `static`, cioè visibili solo in `ripd.c`:

| Funzione | Ruolo | Chiamata da |
|---|---|---|
| [`send_packet`](../src/ripd.c#L83) | costruisce Ethernet + IP + UDP intorno a un messaggio RIP e lo trasmette | `send_update`, `send_request` |
| [`send_update`](../src/ripd.c#L132) | costruisce una Response dalla tabella, con il poisoned reverse | `ripd_input`, `ripd_tick` |
| [`send_request`](../src/ripd.c#L184) | costruisce la Request «tutta la tabella» | `ripd_init` |
| [`process_entry`](../src/ripd.c#L222) | applica una voce ricevuta alla tabella | `ripd_input` |
| [`schedule_trigger`](../src/ripd.c#L75) | programma un triggered update fra 1 e 4 s | `process_entry`, `ripd_tick` |
| [`clear_changed`](../src/ripd.c#L66) | azzera i flag `changed` dopo un annuncio | `ripd_tick` |

Lo **stato** di RIP è di due tipi:

- tre variabili globali del modulo: `enabled` (RIP attivo su almeno un'interfaccia), `t_periodic` (istante del prossimo periodico), `t_trigger` (istante del prossimo triggered update, 0 se nessuno);
- tre campi di ogni rotta, in `struct rib_entry` ([`rib.h`](../src/rib.h)), usati solo da RIP: `last_update` (ultimo annuncio che l'ha confermata), `garbage_at` (0 se viva, altrimenti l'istante in cui è entrata in cancellazione) e `changed` (da annunciare nel prossimo triggered update).

---

### **2. Il formato dei messaggi, byte per byte**

**Dal corso:** [M2 UD7 L3](../../../M2_Protocolli_rete_TCP_IP/UD7/L3%20-%20Da%20RIP%20a%20OSPF.md), §3 (maschera e next hop in RIP2); [M2 UD6 L1 — User Datagram Protocol](../../../M2_Protocolli_rete_TCP_IP/UD6/L1%20-%20User%20Datagram%20Protocol%20%28UDP%29.md), §2–§4.

> 💡 **Integrazione.** Il corso descrive che cosa contiene un messaggio RIPv2, ma non la disposizione dei byte. Offset e lunghezze dei campi vengono dalla RFC 2453, §4, e sono verificati qui sotto sui byte catturati.

#### **2.1. Header e voci, le due struct**

Gli annunci periodici di crouter usano UDP/520 come sorgente e destinazione. Nella risposta unicast a una Request, la porta di destinazione è la porta sorgente del richiedente. Un messaggio ha un **header** di 4 byte e **voci** (*entry*) di 20 byte. crouter limita a 25 le voci di ogni pacchetto in uscita. In crouter le due parti sono due struct ([`ripd.c`](../src/ripd.c)):

```c
/* Header RIP (4 byte), seguito da 0..25 entry. */
struct rip_hdr {
    uint8_t  command;   /* 1 request, 2 response                            */
    uint8_t  version;   /* 2 per RIPv2                                       */
    uint16_t zero;      /* deve essere 0 (must be zero)                     */
} __attribute__((packed));

/* Una entry RIPv2 (20 byte). I campi mask/next_hop sono la novità di v2
 * rispetto a v1 e sono ciò che permette il classless (VLSM) e l'interop. */
struct rip_entry {
    uint16_t af;        /* Address Family: 2 = IPv4 (0 = "tutta la tabella") */
    uint16_t tag;       /* Route Tag (per marcare rotte esterne; noi 0)     */
    uint32_t ip;        /* indirizzo della rete                             */
    uint32_t mask;      /* subnet mask (RIPv2)                              */
    uint32_t next_hop;  /* next-hop suggerito (0 = "usa me come next-hop")  */
    uint32_t metric;    /* metrica 1..16                                    */
} __attribute__((packed));
```

`__attribute__((packed))` impedisce al compilatore di inserire byte di riempimento: la struct ha esattamente la forma dei byte sul cavo ([capitolo 02](02-c-per-reti.md)). Tradotto in offset:

| Parte | Offset | Byte | Campo | Valori nella demo |
|---|---|---|---|---|
| header | 0 | 1 | comando | 1 Request, 2 Response |
| header | 1 | 1 | versione | 2 |
| header | 2 | 2 | zero | `0000` |
| voce | 0 | 2 | famiglia di indirizzi (AFI) | 2 = IPv4; 0 nella Request «tutta la tabella» |
| voce | 2 | 2 | etichetta (*route tag*) | 0 |
| voce | 4 | 4 | rete | per esempio `0a00 0400` = 10.0.4.0 |
| voce | 8 | 4 | maschera | per esempio `ffff ff00` = /24 |
| voce | 12 | 4 | next hop | 0 = «usa me, cioè il mittente» |
| voce | 16 | 4 | metrica | da 1 a 16, su 4 byte |

La lunghezza di un messaggio è quindi sempre $4 + 20 \cdot n$ byte, con $n$ voci. Con il massimo di 25 voci sono $4 + 500 = 504$ byte. La metrica occupa 4 byte anche se non supera mai 16: è una scelta del formato, e per leggerla serve `ntohl`.

#### **2.2. Una Request reale**

Questa è la cattura fatta su R2, interfaccia `eth0` (verso crouter), durante la demo (*reale*, [`run1/03_rip_tcpdump.txt`](../relazione/cattura/run1/03_rip_tcpdump.txt)). La prima riga è l'header IP, decodificato da `tcpdump -vv`:

```text
17:17:30.733225 IP (tos 0xc0, ttl 1, id 47542, offset 0, flags [DF], proto UDP (17), length 52)
    10.0.12.2.520 > 224.0.0.9.520: [udp sum ok]
	RIPv2, Request, length: 24, routes: 1 or less
	  AFI 0,         0.0.0.0/0 , tag 0x0000, metric: 16, next-hop: self
	0x0000:  0102 0000 0000 0000 0000 0000 0000 0000
	0x0010:  0000 0000 0000 0010
```

Qui è R2 (FRR) che chiede la tabella ai vicini. Il blocco esadecimale contiene solo il messaggio RIP, 24 byte:

| Byte | Valore | Campo | Significato |
|---|---|---|---|
| 0 | `01` | comando | Request |
| 1 | `02` | versione | RIPv2 |
| 2–3 | `0000` | zero | |
| 4–5 | `0000` | AFI | 0: «non una rete in particolare» |
| 6–7 | `0000` | tag | |
| 8–19 | tutti `00` | rete, maschera, next hop | zero |
| 20–23 | `0000 0010` | metrica | 16 |

Una sola voce con AFI 0 e metrica 16 è la forma convenzionale per dire «mandami **tutta** la tabella» (RFC 2453, §3.9.1). Torna la lunghezza: 4 + 20 = 24 byte di RIP, più 8 di UDP fanno 32, più 20 di IP fanno **52** (`length 52`). Destinazione `224.0.0.9`, TTL 1 e TOS `0xc0` sono quelli di un annuncio multicast ([01 §9](01-protocolli-e-sistema.md#%2A%2A9.%20Multicast,%20un%20messaggio%20per%20un%20gruppo%2A%2A)). crouter costruisce all'avvio una Request identica, come vedrai nella [sezione 3.3](#%2A%2A3.%20Costruire%20e%20inviare%20i%20messaggi%2A%2A).

#### **2.3. La Response di crouter**

Un decimo di millisecondo dopo, crouter risponde (*reale*, stesso file):

```text
17:17:30.733318 IP (tos 0xc0, ttl 64, id 4105, offset 0, flags [none], proto UDP (17), length 152)
    10.0.12.1.520 > 10.0.12.2.520: [udp sum ok]
	RIPv2, Response, length: 124, routes: 6 or less
	  AFI IPv4,        10.0.1.0/24, tag 0x0000, metric: 1, next-hop: self
	  AFI IPv4,       10.0.12.0/30, tag 0x0000, metric: 16, next-hop: self
	  AFI IPv4,       10.0.14.0/30, tag 0x0000, metric: 1, next-hop: self
	  AFI IPv4,        10.0.4.0/24, tag 0x0000, metric: 16, next-hop: self
	  AFI IPv4,       10.0.23.0/30, tag 0x0000, metric: 16, next-hop: self
	  AFI IPv4,       10.0.34.0/30, tag 0x0000, metric: 16, next-hop: self
	0x0000:  0202 0000 0002 0000 0a00 0100 ffff ff00
	0x0010:  0000 0000 0000 0001 0002 0000 0a00 0c00
	0x0020:  ffff fffc 0000 0000 0000 0010 0002 0000
	0x0030:  0a00 0e00 ffff fffc 0000 0000 0000 0001
	0x0040:  0002 0000 0a00 0400 ffff ff00 0000 0000
	0x0050:  0000 0010 0002 0000 0a00 1700 ffff fffc
	0x0060:  0000 0000 0000 0010 0002 0000 0a00 2200
	0x0070:  ffff fffc 0000 0000 0000 0010
```

**Esempio guidato.** Leggiamo i primi 44 byte, cioè l'header e le prime due voci:

| Byte | Valore | Campo | Significato |
|---|---|---|---|
| 0–3 | `02 02 0000` | header | Response, versione 2 |
| 4–5 | `0002` | AFI | IPv4 |
| 6–7 | `0000` | tag | |
| 8–11 | `0a00 0100` | rete | 10.0.1.0 |
| 12–15 | `ffff ff00` | maschera | 255.255.255.0, cioè /24 |
| 16–19 | `0000 0000` | next hop | «usa me» |
| 20–23 | `0000 0001` | metrica | **1**: è la LAN di pc1, connessa a crouter |
| 24–27 | `0002 0000` | AFI e tag | IPv4 |
| 28–31 | `0a00 0c00` | rete | 10.0.12.0 |
| 32–35 | `ffff fffc` | maschera | 255.255.255.252, cioè /30 |
| 36–39 | `0000 0000` | next hop | «usa me» |
| 40–43 | `0000 0010` | metrica | **16**: è il poisoned reverse, spiegato nella [sezione 6](#%2A%2A6.%20Perch%C3%A9%20si%20usa%20il%20poisoned%20reverse%2A%2A) |

Anche l'header IP racconta qualcosa del codice che l'ha prodotto, come vedrai nella [sezione 3.1](#%2A%2A3.%20Costruire%20e%20inviare%20i%20messaggi%2A%2A):

- `length 152` = 20 di IP + 8 di UDP + 124 di RIP, e $124 = 4 + 6 \cdot 20$;
- `ttl 64`, perché la destinazione è **unicast** (`10.0.12.2`): è la risposta a chi ha chiesto, non un annuncio a tutti;
- `tos 0xc0`, lo stesso valore usato da FRR nella Request;
- `flags [none]`: crouter non mette il bit DF, mentre FRR lo mette;
- `id 4105`: è il decimo pacchetto RIP spedito da crouter dall'avvio, come ricostruiamo nella sezione 3.1;
- `[udp sum ok]`: è `tcpdump`, cioè un programma indipendente, a dire che il checksum UDP calcolato da crouter è corretto.

#### **2.4. La Response periodica di R2**

Dieci secondi dopo R2 manda il suo annuncio periodico in multicast (*reale*, stesso file):

```text
17:17:40.737530 IP (tos 0xc0, ttl 1, id 48724, offset 0, flags [DF], proto UDP (17), length 92)
    10.0.12.2.520 > 224.0.0.9.520: [udp sum ok]
	RIPv2, Response, length: 64, routes: 3 or less
	  AFI IPv4,        10.0.4.0/24, tag 0x0000, metric: 2, next-hop: self
	  AFI IPv4,       10.0.23.0/30, tag 0x0000, metric: 1, next-hop: self
	  AFI IPv4,       10.0.34.0/30, tag 0x0000, metric: 2, next-hop: self
	0x0000:  0202 0000 0002 0000 0a00 0400 ffff ff00
	0x0010:  0000 0000 0000 0002 0002 0000 0a00 1700
	0x0020:  ffff fffc 0000 0000 0000 0001 0002 0000
	0x0030:  0a00 2200 ffff fffc 0000 0000 0000 0002
```

Le voci sono solo **tre**, e la lunghezza torna: $4 + 3 \cdot 20 = 64$. Mancano tutte le reti che R2 raggiunge passando da crouter (`10.0.1.0/24`, `10.0.14.0/30`) e la rete del collegamento stesso (`10.0.12.0/30`): FRR usa lo split horizon semplice e **omette** ciò che crouter invece **avvelena**. Il confronto completo è nella [sezione 6.3](#%2A%2A9.%20Come%20FRR%20e%20crouter%20collaborano%2A%2A). Questa è la Response da cui crouter impara la LAN di pc2: la seguiremo nel codice nelle sezioni 4 e 5.

**Esercizio 2.1.**

1. Nella Response di crouter, decodifica la voce che inizia all'offset `0x0040`: `0002 0000 0a00 0400 ffff ff00 0000 0000 0000 0010`.
2. Quanti byte occupa, a livello IP, una Response con 25 voci? E quanti messaggi servono per annunciare 30 rotte?
3. Perché la Request di R2 ha TTL 1 e la Response di crouter TTL 64?

> [!success] Soluzione 2.1
> 1. Si legge a gruppi secondo la tabella della sezione 2.1: `0002` AFI IPv4, `0000` tag, `0a00 0400` rete 10.0.4.0, `ffff ff00` maschera /24, `0000 0000` next hop «usa me», `0000 0010` metrica 16. È `10.0.4.0/24` a metrica 16: crouter usa quella rete passando da R2, e la avvelena proprio verso R2.
> 2. RIP: $4 + 25 \cdot 20 = 504$ byte; con UDP $504 + 8 = 512$; con IP $512 + 20 = 532$ byte. Poiché un messaggio contiene al massimo 25 voci, 30 rotte richiedono due messaggi, uno da 25 e uno da 5: è il ciclo a blocchi di `send_update` ([sezione 3.2](#%2A%2A3.2.%20send_update,%20dalla%20tabella%20alle%20voci%2A%2A)).
> 3. La Request va a `224.0.0.9`, cioè a tutti i router RIP del collegamento, e non deve superare il primo router: TTL 1. La Response di crouter è una risposta **unicast** diretta a `10.0.12.2`, e crouter usa TTL 1 solo quando la destinazione è il gruppo multicast; negli altri casi usa 64.

### **3. Costruire e inviare i messaggi**

In [ripd.c](../src/ripd.c), `send_request` chiede la tabella completa all'avvio sulle interfacce RIP. `send_update` visita la RIB e prepara voci della dimensione vista nella sezione 2. Divide l'output in gruppi di al massimo 25 voci. `send_packet` prepara Ethernet, IPv4 e UDP e invia il frame sulla relativa interfaccia. Al momento di serializzare gli interi multibyte, i campi numerici vanno rappresentati in network order. Ripassa la costruzione degli header dal [capitolo sul C](02-c-per-reti.md).

#### **3.2. send_update, dalla tabella alle voci**

Il parametro `changed_only` decide se includere le sole rotte cambiate. Se crouter ha appreso la rotta via un'interfaccia, quando la annuncia su quella stessa interfaccia imposta la metrica a 16. Un aggiornamento periodico visita la tabella anche quando non è cambiato nulla. Una risposta a una Request può invece essere inviata in unicast al mittente.

### **4. I controlli all'ingresso**

`ripd_input` viene chiamata dal percorso di consegna locale. Verifica che RIP sia abilitato sull'interfaccia e usa l'IHL per trovare UDP. Controlla che la lunghezza UDP consenta di leggere i due header e che le voci occupino un numero intero di blocchi. Una Response deve avere versione almeno 2, porta sorgente 520, mittente sulla rete locale e indirizzo diverso da quello di crouter. La Request canonica per l'intera tabella segue un ramo separato e produce una risposta unicast.

### **5. Da una voce alla tabella**

`process_entry` esamina una voce alla volta. Controlla famiglia, metrica e maschera, normalizza il prefisso con AND, poi somma uno alla metrica con un massimo di 16. Un next hop esplicito deve essere sul collegamento e diverso dagli IP propri, altrimenti si usa il mittente. Per esempio, un annuncio raggiungibile da R2 per `10.0.4.0/24` con metrica 2 può diventare una rotta via `10.0.12.2` a metrica 3.

#### **5.5. Le regole di aggiornamento complete**

Una rete nuova entra nella tabella solo se raggiungibile. Una rotta connessa o statica dello stesso prefisso rimane prioritaria. Dallo stesso gateway un annuncio valido può rinfrescare il timer anche quando la metrica resta uguale. Se la metrica cambia, lo stesso gateway può anche peggiorarla o invalidarla. Un gateway diverso sostituisce la rotta se ha un costo minore. A parità di metrica finita, il codice prevede anche il caso in cui la rotta in uso sia ancora valida ma abbia già raggiunto metà del timeout.

### **6. Perché si usa il poisoned reverse**

Se R1 raggiunge una rete via R2, R2 rischierebbe di interpretare un annuncio di R1 per quella rete come una via alternativa, creando un ciclo. Sull'interfaccia da cui l'ha appresa, R1 annuncia la voce con costo 16. Sulle altre interfacce può annunciare la metrica reale. Il costo 16 è applicato al messaggio in uscita su quel link. La rotta nella RIB può continuare a essere raggiungibile e utilizzata. Questa regola limita in particolare il ciclo a due router. In `send_update` il criterio effettivo è `e->ifidx == ifidx` senza filtro sull’origine. Su una porta può quindi annunciare a 16 anche una rotta connessa o statica che usa quella stessa porta. La Response catturata con `10.0.12.0/30` a metrica 16 mostra proprio il caso di una connessa.

### **7. I tempi di RIP nel codice**

`ripd_tick` visita le rotte RIP e le invalida dopo 180 secondi senza aggiornamenti. Le conserva a metrica 16 per 120 secondi di garbage collection, durante i quali il forwarding già le ignora. Il codice controlla anche gli annunci su cambiamento e quelli periodici. Dopo un periodico ricalcola l'intervallo in 25–35 s. La [cattura del guasto](08-demo-e-guasto.md) mostra perché queste costanti da sole non determinano il tempo di ripresa di un ping.

### **8. Percorsi a costo uguale e offset-list di R4**

Una rotta fresca a pari costo rimane in tabella. In origine questo rendeva il percorso iniziale dipendente dall'ordine degli annunci. L'offset di R4 rende invece il suo percorso più costoso di un'unità nei messaggi della topologia di prova. Una volta convergente, R1 preferisce R2. Se R2 non offre più una via valida, il costo di R4 è ancora finito e può diventare il migliore.

### **9. Come FRR e crouter collaborano**

R2, R3 e R4 parlano RIPv2 con FRR. R1 parla RIPv2 con la propria implementazione. In laboratorio R1 apprende la rete di pc2, mentre R2 apprende la LAN di pc1 da R1. Leggi la [cattura di interoperabilità](../relazione/cattura/run1/03_rip_interop.txt) e identifica rete, provenienza e costo nei due versi.

### **10. Riepilogo, domande e soluzioni**

**Qual è la differenza tra metrica annunciata e installata?** Il ricevente aggiunge un hop fino a un massimo di 16. **Perché un annuncio a metrica 16 può comparire mentre il forwarding va bene?** Può essere il poisoned reverse applicato sulla porta di uscita della rotta, anche se la voce è connessa. **Quando sparisce dalla tabella una rotta scaduta?** Dopo la fase di garbage collection. Smette di essere utile al forwarding appena viene invalidata.

