# **Capitolo 00 — Fondamenti di reti, da zero al viaggio di un pacchetto**

[← Indice](README.md) · Prerequisiti: nessuno · Tempo: 4–5 ore, in due sedute · Capitolo successivo: [01 — Dai fondamenti ai protocolli](01-protocolli-e-sistema.md)

Gli esempi con catture e MAC usano i namespace Linux. La [mappa delle porte](r1-imunes-e-wsl.md) mostra come leggerli anche in IMUNES.

> 💡 **Come usare questo capitolo.** Questo capitolo parte da zero. Non presuppone che tu sappia che cos'è un indirizzo IP, una maschera o un gateway. Alla fine saprai seguire, tratto per tratto, il ping che pc1 manda a pc2 nella demo di crouter e dire che cosa cambia a ogni passaggio.
>
> - **Prima seduta (2 ore):** sezioni 1–4, fino al punto di sosta 2 in fondo alla [sezione 4](#%2A%2A4.%20Gli%20indirizzi%20IPv4%2A%2A).
> - **Seconda seduta (2–3 ore):** sezioni 5–7, con gli esercizi a penna.
>
> Ogni sezione segue lo stesso schema: un'idea intuitiva, un esempio guidato, il dettaglio tecnico e un esercizio. I numeri e gli indirizzi vengono tutti dalla topologia reale del progetto. Gli output di terminale sono **reali** (catture del 7/12/2026) dove è scritto *reale*, e **illustrativi** dove è scritto *esempio*.

### **Indice del capitolo**

1. [Collegare due dispositivi](#%2A%2A1.%20Collegare%20due%20dispositivi%2A%2A)
2. [Bit, byte e numeri binari](#%2A%2A2.%20Bit,%20byte%20e%20numeri%20binari%2A%2A)
3. [La rete locale, Ethernet, frame e indirizzi MAC](#%2A%2A3.%20La%20rete%20locale,%20Ethernet,%20frame%20e%20indirizzi%20MAC%2A%2A)
4. [Gli indirizzi IPv4](#%2A%2A4.%20Gli%20indirizzi%20IPv4%2A%2A)
5. [Le sottoreti, prefisso e maschera](#%2A%2A5.%20Le%20sottoreti,%20prefisso%20e%20maschera%2A%2A)
6. [Consegna diretta, gateway e next hop](#%2A%2A6.%20Consegna%20diretta,%20gateway%20e%20next%20hop%2A%2A)
7. [Il viaggio di un ping da pc1 a pc2](#%2A%2A7.%20Il%20viaggio%20di%20un%20ping%20da%20pc1%20a%20pc2%2A%2A)
8. [Riepilogo, domande e soluzioni](#%2A%2A8.%20Riepilogo,%20domande%20e%20soluzioni%2A%2A)

---

### **1. Collegare due dispositivi**

**Dal corso:** [M1 UD1 L1 — Segnali](../../../M1_Tecniche_comunicazione_digitale/UD1/L1%20-%20Segnali.md), §1 «Cosa si intende per segnale» e §9 «Larghezza di banda»; [M1 UD2 L1 — Introduzione al livello Data Link](../../../M1_Tecniche_comunicazione_digitale/UD2/L1%20-%20Introduzione%20al%20livello%20Data%20Link.md), §1 «Perché servono gli standard». Riepilogo: [RECAP 01](../../../M6_Recaps/RECAP_01_M1_Fisico_DataLink.md), §1.

#### **1.1. Che cosa vuol dire collegare**

Immagina due computer sulla stessa scrivania. Finché non sono collegati, ognuno vive per conto suo: quello che succede nella memoria del primo non ha nessun effetto sul secondo. **Collegarli** significa creare un percorso fisico lungo il quale un cambiamento provocato dal primo possa essere osservato dal secondo.

Questo percorso si chiama **mezzo trasmissivo**. Può essere un cavo di rame, in cui si fa variare una tensione elettrica; una fibra ottica, in cui si accende e si spegne una luce; l'aria, in cui viaggia un'onda radio. Il dispositivo che provoca la variazione è il **trasmettitore**, quello che la osserva è il **ricevitore**. Una scheda di rete fa entrambe le cose.

La variazione che viaggia sul mezzo è il **segnale**: una grandezza fisica che cambia nel tempo. Il corso dedica a questo tema l'intera prima unità del modulo M1 (forme d'onda, frequenza, spettro, banda). Per il progetto ti basta l'idea chiave: un segnale può essere letto come una successione di **simboli** distinguibili, per esempio «tensione alta» e «tensione bassa».

#### **1.2. Dal segnale al bit**

Se il ricevitore sa distinguere due stati del segnale, possiamo associare a uno stato la cifra 1 e all'altro la cifra 0. Ogni cifra di questo tipo si chiama **bit** (*binary digit*, cifra binaria). È la quantità più piccola di informazione: una risposta sì/no.

Trasmettere un'informazione significa quindi tre cose:

1. **concordare un codice**, cioè come trasformare l'informazione (una lettera, un numero, un'immagine) in una sequenza di bit;
2. **trasmettere i bit** uno dopo l'altro sul mezzo, a una certa velocità, il **bit rate**, misurato in bit al secondo (un collegamento da 1 Gbit/s trasmette un miliardo di bit al secondo);
3. **sapere dove inizia e dove finisce** ogni messaggio, altrimenti il ricevitore vede solo un flusso continuo di 0 e 1.

Il punto 3 è il motivo per cui i dati non viaggiano mai «sciolti», ma sempre in blocchi con un inizio e una fine riconoscibili. Nella sezione 3 vedrai che su Ethernet il blocco si chiama **frame**.

#### **1.3. Le regole comuni, cioè i protocolli**

Due dispositivi possono scambiarsi bit solo se seguono le **stesse regole**: quanti bit per secondo, dove inizia un messaggio, in che ordine stanno le informazioni, che cosa fare in caso di errore. Un insieme di regole di questo tipo si chiama **protocollo**.

Un'analogia utile è la lettera spedita per posta. Perché arrivi, tutti devono rispettare le stesse convenzioni: il destinatario si scrive al centro della busta, il mittente in alto a sinistra, il francobollo in alto a destra. Nessuno impone che le convenzioni siano quelle e non altre, ma devono essere **le stesse per tutti**. Per questo esistono gli **standard** (IEEE per Ethernet, IETF per i protocolli di Internet, che pubblica le sue regole nei documenti chiamati **RFC**).

#### **1.4. Da due dispositivi a molti**

Con due soli dispositivi tutto è semplice: quello che trasmette uno, lo riceve l'altro. Ma appena i dispositivi diventano tre o più, nasce una domanda nuova: **a chi è destinato questo messaggio?** Serve un modo per **identificare** ogni dispositivo, cioè un **indirizzo**.

E appena le reti diventano più di una, ne nasce una seconda: **da che parte devo mandarlo perché arrivi?** Serve un modo per **scegliere la strada**, cioè l'**instradamento** (*routing*).

Tutto il resto del capitolo, e in fondo tutto il progetto crouter, è la risposta a queste due domande.

> ✅ **Punto di sosta 1.** Prima di proseguire dovresti saper dire con parole tue: che cos'è un mezzo trasmissivo, che cos'è un bit, perché i dati viaggiano a blocchi e perché servono indirizzi e instradamento appena i dispositivi sono più di due.

---

### **2. Bit, byte e numeri binari**

**Dal corso:** Il corso dà per acquisita la numerazione binaria e la usa in [M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.8 e §1.10, e in [M2 UD2 L3 — Complementi di IP](../../../M2_Protocolli_rete_TCP_IP/UD2/L3%20-%20Complementi%20di%20IP.md), §2. Questa sezione è un'**integrazione** che ricostruisce i passaggi da zero. Il lato C (esadecimale nel codice, operatori bit a bit) è nel [capitolo 02](02-c-per-reti.md).

#### **2.1. Bit e byte**

Un bit da solo dice poco. Mettendone in fila diversi si possono rappresentare molti valori diversi:

| Bit in fila | Combinazioni possibili | Esempio |
|---|---|---|
| 1 | 2 (0, 1) | acceso/spento |
| 2 | 4 (00, 01, 10, 11) | |
| 3 | 8 | |
| 8 | 256 | un **byte** |
| 16 | 65 536 | un numero di porta |
| 32 | 4 294 967 296 | un indirizzo IPv4 |
| 48 | circa 281 mila miliardi | un indirizzo MAC |

La regola è sempre la stessa: **ogni bit in più raddoppia le combinazioni**, quindi con *n* bit si ottengono $2^n$ combinazioni. Un gruppo di **8 bit** si chiama **byte** e può rappresentare i numeri interi da 0 a 255. Il byte è l'unità con cui si misurano memoria e pacchetti: quando leggerai «header di 20 byte», sono 160 bit.

#### **2.2. Il sistema posizionale**

Il sistema decimale che usi tutti i giorni è **posizionale**: nel numero 253 la cifra 2 vale duecento perché sta nella posizione delle centinaia. Ogni posizione vale dieci volte quella alla sua destra:

$$253 = 2 \cdot 100 + 5 \cdot 10 + 3 \cdot 1 = 2 \cdot 10^2 + 5 \cdot 10^1 + 3 \cdot 10^0$$

Il sistema **binario** funziona allo stesso modo, ma con base 2: ci sono solo le cifre 0 e 1, e ogni posizione vale **il doppio** di quella alla sua destra. Per un byte le otto posizioni valgono, da sinistra a destra:

| Posizione (bit) | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|---|---|---|---|---|---|---|---|---|
| Peso | 128 | 64 | 32 | 16 | 8 | 4 | 2 | 1 |

Questa riga di pesi è lo strumento principale di tutto il capitolo. Conviene impararla a memoria: 128, 64, 32, 16, 8, 4, 2, 1.

#### **2.3. Dal binario al decimale**

**Procedimento:** scrivi i pesi sopra le cifre, poi somma i pesi delle posizioni in cui c'è un 1.

**Esempio guidato 1.** Quanto vale `01100100`?

| Peso | 128 | 64 | 32 | 16 | 8 | 4 | 2 | 1 |
|---|---|---|---|---|---|---|---|---|
| Bit | 0 | 1 | 1 | 0 | 0 | 1 | 0 | 0 |

I bit a 1 stanno sotto 64, 32 e 4: $64 + 32 + 4 = 100$. Quindi `01100100` = 100. Ricorda questo numero: è l'ultimo ottetto dell'indirizzo di pc1, `10.0.1.100`.

**Esempio guidato 2.** Quanto vale `11111100`?

I bit a 1 stanno sotto 128, 64, 32, 16, 8 e 4: $128 + 64 + 32 + 16 + 8 + 4 = 252$. Una scorciatoia: `11111111` vale 255, e qui mancano i bit da 2 e da 1, quindi $255 - 2 - 1 = 252$. Questo numero comparirà nella maschera dei collegamenti fra router.

#### **2.4. Dal decimale al binario**

Ci sono due metodi equivalenti. Il primo è più rapido a mente per i numeri fino a 255.

**Metodo delle sottrazioni.** Parti dal peso più grande (128). Se il numero è almeno grande quanto il peso, scrivi 1 e sottrai il peso; altrimenti scrivi 0. Passa al peso successivo.

**Esempio guidato 3.** Convertiamo 100.

| Peso | Il resto è ≥ peso? | Bit | Nuovo resto |
|---|---|---|---|
| 128 | 100 ≥ 128? no | 0 | 100 |
| 64 | 100 ≥ 64? sì | 1 | 36 |
| 32 | 36 ≥ 32? sì | 1 | 4 |
| 16 | 4 ≥ 16? no | 0 | 4 |
| 8 | no | 0 | 4 |
| 4 | 4 ≥ 4? sì | 1 | 0 |
| 2 | no | 0 | 0 |
| 1 | no | 0 | 0 |

Leggendo la colonna «Bit» dall'alto: `01100100`. È lo stesso numero dell'esempio 1, come deve essere.

**Metodo delle divisioni.** Dividi ripetutamente per 2 e annota i resti; il numero binario si legge **dal basso verso l'alto**. Per 100: $100/2 = 50$ resto 0; $50/2 = 25$ resto 0; $25/2 = 12$ resto 1; $12/2 = 6$ resto 0; $6/2 = 3$ resto 0; $3/2 = 1$ resto 1; $1/2 = 0$ resto 1. Dal basso: `1100100`, che con uno zero davanti per arrivare a 8 bit diventa `01100100`.

> ⚠️ **Sempre 8 bit per ottetto.** Negli indirizzi IP ogni numero occupa esattamente 8 bit. Il numero 4 non si scrive `100` ma `00000100`. Dimenticare gli zeri iniziali è l'errore più comune nei calcoli sulle maschere: sposta tutti i bit e rende sbagliato l'AND.

#### **2.5. L'esadecimale, una scrittura compatta del binario**

Scrivere lunghe file di 0 e 1 è scomodo. Per questo i tecnici usano spesso la **base 16**, l'**esadecimale**, che ha sedici cifre: da 0 a 9 e poi A (10), B (11), C (12), D (13), E (14), F (15).

Il motivo per cui si usa proprio la base 16 è che **4 bit corrispondono esattamente a una cifra esadecimale** (con 4 bit ci sono $2^4 = 16$ combinazioni). Un byte si scrive quindi sempre con **due** cifre esadecimali: si taglia in due metà da 4 bit e si converte ciascuna.

**Esempio guidato 4.** Il byte `01100100` (100 decimale) si divide in `0110` e `0100`. `0110` = 4 + 2 = 6; `0100` = 4. Quindi 100 = `0x64`. Il prefisso `0x` indica, per convenzione, che il numero è esadecimale.

Il passaggio inverso: `0x3f` = `0011` `1111` = `00111111` = 32 + 16 + 8 + 4 + 2 + 1 = 63. Lo rivedrai nel viaggio del ping: è il TTL (sezione 7) dopo il primo router, scritto in esadecimale nella cattura.

| Esadecimale | Binario | Decimale |
|---|---|---|
| `0x0a` | `00001010` | 10 |
| `0x40` | `01000000` | 64 |
| `0x3f` | `00111111` | 63 |
| `0x64` | `01100100` | 100 |
| `0xff` | `11111111` | 255 |

Gli indirizzi MAC (sezione 3) e i byte dei pacchetti stampati da `tcpdump` sono sempre scritti in esadecimale.

**Esercizio 2.1.**

1. Converti in binario 10, 12 e 255.
2. Converti in decimale `00001100` e `11111111`.
3. Scrivi in esadecimale il decimale 64 e il binario `00001011`.

> [!success] Soluzione 2.1
> 1. 10: 8 + 2, quindi bit a 1 sotto 8 e 2: `00001010`. 12: 8 + 4: `00001100`. 255: tutti i pesi sommati danno 255, quindi `11111111`.
> 2. `00001100`: 8 + 4 = 12. `11111111`: 128 + 64 + 32 + 16 + 8 + 4 + 2 + 1 = 255.
> 3. 64 = `01000000`, metà `0100` = 4 e `0000` = 0, quindi `0x40`. `00001011` = metà `0000` = 0 e `1011` = 8 + 2 + 1 = 11 = B, quindi `0x0b`. È il numero con cui gli indirizzi MAC della demo identificano pc2.

---

### **3. La rete locale, Ethernet, frame e indirizzi MAC**

**Dal corso:** [M1 UD2 L3 — Introduzione a Ethernet](../../../M1_Tecniche_comunicazione_digitale/UD2/L3%20-%20Introduzione%20a%20Ethernet.md), §1 e §6; [M1 UD2 L4 — Ethernet, frame e CSMA/CD](../../../M1_Tecniche_comunicazione_digitale/UD2/L4%20-%20Ethernet%20–%20Frame%20e%20CSMA-CD.md), §1–§7; [M1 UD2 L6 — Switched Ethernet](../../../M1_Tecniche_comunicazione_digitale/UD2/L6%20-%20Switched%20Ethernet.md), §2 e §4; [M1 UD4 L8 — Gli switch](../../../M1_Tecniche_comunicazione_digitale/UD4/L8%20-%20Gli%20switch.md). Riepilogo: [RECAP 01](../../../M6_Recaps/RECAP_01_M1_Fisico_DataLink.md), §5–§7.

#### **3.1. Che cos'è una rete locale**

Una **rete locale** o **LAN** (*Local Area Network*) è un insieme di dispositivi collegati direttamente fra loro, per esempio i computer di un ufficio o di casa. La caratteristica che conta per noi è questa: **in una LAN un dispositivo può consegnare un messaggio a un altro senza che nessuno lo debba instradare**. Il messaggio va dal mittente al destinatario attraverso cavi e, se ci sono, switch, ma nessun router.

La tecnologia di gran lunga più diffusa per le LAN cablate è **Ethernet**. Nata negli anni Settanta come cavo condiviso fra tutti i computer, oggi è quasi sempre una **stella** di cavi che convergono in uno switch (il corso racconta questa evoluzione in M1 UD2 L3, §6). Le regole di Ethernet appartengono a quello che il modello a livelli chiama **livello 2**, o **livello di collegamento** (*data link*). I livelli li vedremo con calma nel [capitolo 01](01-protocolli-e-sistema.md); per ora ti basta sapere che il livello 2 si occupa di far arrivare i dati **da un dispositivo al successivo sullo stesso collegamento**.

#### **3.2. Il frame, la busta di livello 2**

Come anticipato nella sezione 1, i bit non viaggiano sciolti. Ethernet li raggruppa in blocchi chiamati **frame** (in italiano a volte *trama*). Un frame è come una **busta**: fuori ci sono le informazioni per consegnarla, dentro c'è il contenuto.

I campi del frame Ethernet che contano per il progetto sono questi:

| Campo | Dimensione | A che cosa serve |
|---|---|---|
| MAC di destinazione | 6 byte | a chi è destinato il frame |
| MAC di origine | 6 byte | chi lo ha spedito |
| Tipo (*EtherType*) | 2 byte | che cosa c'è dentro: `0x0800` è un pacchetto IPv4, `0x0806` un messaggio ARP |
| Dati (*payload*) | da 46 a 1500 byte | il contenuto vero e proprio |
| FCS (CRC) | 4 byte | controllo d'errore su tutto il frame |

Questi primi tre campi, 14 byte in tutto, formano l'**header** (intestazione) Ethernet. Il corso descrive anche il **preambolo** che precede il frame sul cavo (serve a sincronizzare il ricevitore) e il **CRC** finale; sono gestiti dalla scheda di rete, e crouter non li vede mai: quando un programma legge un frame dal sistema operativo, riceve i byte a partire dal MAC di destinazione.

> 💡 **Integrazione.** Il fatto che preambolo e CRC non arrivino al programma è una caratteristica dei socket Linux `AF_PACKET` usati da crouter (pagina di manuale `packet(7)`). Lo vedrai nel [capitolo 02](02-c-per-reti.md) e nel codice di [`netio.c`](../src/netio.c).

#### **3.3. L'indirizzo MAC**

Ogni scheda di rete Ethernet ha un indirizzo di **48 bit** (6 byte), chiamato **indirizzo MAC** (*Media Access Control*) o indirizzo fisico. Si scrive come sei coppie di cifre esadecimali separate da due punti (o da trattini su Windows), per esempio `02:00:00:01:00:01`.

Nelle schede reali l'indirizzo è scritto dal produttore: i primi tre byte identificano il produttore (*OUI*), gli ultimi tre la singola scheda. Il risultato è un indirizzo pensato per essere **unico al mondo**. Un indirizzo speciale è il **broadcast** `ff:ff:ff:ff:ff:ff` (tutti i 48 bit a 1): un frame indirizzato lì viene consegnato a **tutti** i dispositivi della LAN.

Nella demo i MAC non vengono da un produttore: li fissa lo script [`test/topo.sh`](../test/topo.sh) con uno schema leggibile, `02:00:00:<nodo>:00:<interfaccia>`. Il nodo `0a` è pc1, `0b` è pc2, `01` è R1, `02` è R2 e così via.

> 💡 **Integrazione — perché i MAC della demo iniziano con 02.** Nel primo byte di un MAC due bit hanno un significato speciale (standard IEEE 802). Il bit meno significativo, se vale 1, indica un indirizzo di **gruppo** (multicast o broadcast). Il bit subito a sinistra, se vale 1, indica un indirizzo **amministrato localmente**, cioè scelto da chi gestisce la rete invece che dal produttore. `0x02` = `00000010`: bit di gruppo a 0 (indirizzo di un singolo dispositivo) e bit «locale» a 1. È il modo corretto di inventare MAC per un laboratorio senza rischiare di copiare quello di una scheda vera.

**Esempio guidato 5.** Che cosa dice il MAC `02:00:00:0a:00:01`? Il primo byte `02` dice «indirizzo singolo, scelto localmente». Il quarto byte `0a` (10 in decimale) dice, secondo lo schema della demo, «nodo pc1». L'ultimo byte `01` dice «interfaccia 1» (nel caso di pc1, la sua unica scheda `eth0`).

#### **3.4. Il frame in una cattura reale**

Questo è il primo frame del ping dell'ultima demo, catturato con il programma `tcpdump` sul cavo fra pc1 e R1 (*reale*, [`relazione/cattura/run1/02_pacchetto.txt`](../relazione/cattura/run1/02_pacchetto.txt)):

```text
02:00:00:0a:00:01 > 02:00:00:01:00:01, ethertype IPv4 (0x0800), length 98
```

Si legge così: il frame va **da** `02:00:00:0a:00:01` (pc1) **a** `02:00:00:01:00:01` (la scheda `eth1` di R1); dentro c'è un pacchetto IPv4 (`0x0800`); in tutto sono 98 byte, cioè 14 di header Ethernet più 84 di contenuto. Nota già una cosa importante: il ping è destinato a pc2, ma il frame è indirizzato a **R1**. Il motivo è il cuore della sezione 6.

#### **3.5. Lo switch**

Se in una LAN ci sono più di due dispositivi, i cavi non possono collegare tutti con tutti. Si collegano invece a uno **switch**, un dispositivo con molte porte che riceve un frame da una porta e lo ritrasmette sulla porta giusta.

Lo switch sceglie la porta guardando il **MAC di destinazione** del frame. Per sapere dove si trova ogni MAC, **impara** osservando il traffico: quando riceve un frame dalla porta 3 con MAC di origine `X`, annota nella sua tabella «`X` sta dietro la porta 3». Se deve inoltrare un frame verso un MAC che non conosce ancora, o verso il broadcast, lo copia su tutte le porte (*flooding*). Il corso chiama questa tabella **CAM** (M1 UD2 L6, §4).

Uno switch **non guarda dentro** il frame e non conosce gli indirizzi IP: lavora solo al livello 2.

> 💡 **Nella demo non ci sono switch.** Ogni LAN della demo ha esattamente due capi, quindi basta un «cavo» virtuale che collega direttamente le due schede (una coppia *veth*, che vedrai nel [capitolo 04](04-laboratorio.md)). La LAN A è il cavo fra pc1 e R1, la LAN B quello fra R3 e pc2, e ogni collegamento fra due router è un cavo a sé.

#### **3.6. Dove finisce una LAN**

Il broadcast `ff:ff:ff:ff:ff:ff` raggiunge tutti i dispositivi collegati a livello 2: l'insieme di questi dispositivi si chiama **dominio di broadcast** e coincide con la LAN. Un frame **non esce mai dalla propria LAN**: arriva al più fino all'ultima scheda raggiungibile senza attraversare router.

Questo è il limite del livello 2, e il corso lo mette in evidenza in [M1 UD3 L1 — Data Link e modello ISO/OSI](../../../M1_Tecniche_comunicazione_digitale/UD3/L1%20-%20Data%20Link%20e%20Modello%20ISO%20OSI.md), §4 «Il limite del Data Link». Per far comunicare due LAN diverse serve qualcosa che stia **sopra** il livello 2: gli indirizzi IP e i router.

**Esercizio 3.1.**

1. Nella cattura qui sopra, perché la lunghezza è 98 e non 84?
2. Il MAC `02:00:00:03:00:01`, secondo lo schema della demo, a quale nodo e a quale interfaccia appartiene?
3. Uno switch riceve un frame con destinazione `ff:ff:ff:ff:ff:ff`. Su quali porte lo ritrasmette?

> [!success] Soluzione 3.1
> 1. Perché `tcpdump` conta anche i 14 byte dell'header Ethernet (6 + 6 + 2). Il pacchetto IP contenuto dentro è lungo 84 byte; 84 + 14 = 98.
> 2. Il quarto byte è `03`, quindi il nodo è R3; l'ultimo è `01`, quindi l'interfaccia è `eth1`. È la scheda di R3 verso la LAN di pc2, come confermano la tabella della [sezione 7](#%2A%2A7.%20Il%20viaggio%20di%20un%20ping%20da%20pc1%20a%20pc2%2A%2A) e `test/topo.sh`.
> 3. Su tutte tranne quella da cui è arrivato. Il broadcast è destinato a tutti i dispositivi del dominio di broadcast, e rimandarlo indietro non servirebbe.

---

### **4. Gli indirizzi IPv4**

**Dal corso:** [M2 UD1 L2 — Protocolli del livello di rete](../../../M2_Protocolli_rete_TCP_IP/UD1/L2%20-%20Protocolli%20del%20livello%20di%20rete.md), §4–§8 (indirizzi software, proprietà del prefisso); [M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.8; [M2 UD2 L2 — Introduzione alla configurazione IP](../../../M2_Protocolli_rete_TCP_IP/UD2/L2%20-%20Introduzione%20alla%20configurazione%20IP.md), §6 (indirizzi privati). Riepilogo: [RECAP 02](../../../M6_Recaps/RECAP_02_M2_IP_routing_ARP_DHCP.md), §3.

#### **4.1. Perché serve un secondo indirizzo**

Il MAC basterebbe a identificare ogni scheda del mondo. Perché allora inventare un secondo indirizzo?

Perché il MAC è **piatto**: dal valore `02:00:00:0b:00:01` non si capisce **dove** si trovi quella scheda. È come un codice fiscale: identifica una persona, ma non dice in che città abita. Un router che volesse instradare in base al MAC dovrebbe conoscere, uno per uno, tutti i MAC del mondo.

L'indirizzo **IP** (*Internet Protocol*) risolve il problema con un'idea semplice: è un indirizzo **gerarchico**, come un indirizzo postale. Una parte dice **in quale rete** si trova il dispositivo, l'altra **quale dispositivo** è dentro quella rete. Un router che deve consegnare a «via Roma 10, Milano» non ha bisogno di conoscere tutti gli abitanti di Milano: gli basta sapere da che parte sta Milano. Il corso chiama questa caratteristica **proprietà del prefisso** (M2 UD1 L2, §8): tutti gli indirizzi di una stessa rete iniziano con gli stessi bit.

Un dispositivo ha quindi, per ogni scheda, **due** indirizzi con ruoli diversi:

| | Indirizzo MAC | Indirizzo IP |
|---|---|---|
| Livello | 2 (collegamento) | 3 (rete) |
| Lunghezza | 48 bit | 32 bit (IPv4) |
| Struttura | piatta | gerarchica: rete + host |
| Chi lo sceglie | il produttore (o la configurazione, come nella demo) | l'amministratore della rete |
| Dove vale | solo nella LAN | da un capo all'altro del percorso |
| Che cosa serve a fare | consegnare il frame al dispositivo **successivo** sul cavo | identificare la **destinazione finale** e scegliere la strada |

Questa tabella è una delle cose più importanti del capitolo. La riprenderemo nella sezione 6.

#### **4.2. Leggere un indirizzo IPv4**

Un indirizzo **IPv4** è un numero di **32 bit**. Scritto in binario sarebbe illeggibile, per esempio:

`00001010000000000000000101100100`

Per comodità lo si taglia in **quattro gruppi da 8 bit**, chiamati **ottetti**, e si scrive ogni ottetto in decimale, separandoli con un punto. È la **notazione decimale puntata**.

**Esempio guidato 6.** Leggiamo l'indirizzo di pc1.

| Ottetto | 1° | 2° | 3° | 4° |
|---|---|---|---|---|
| Binario | `00001010` | `00000000` | `00000001` | `01100100` |
| Decimale | 10 | 0 | 1 | 100 |

L'indirizzo è quindi `10.0.1.100`. Ogni ottetto, essendo un byte, va da 0 a 255: un indirizzo come `10.0.1.300` **non esiste**, perché 300 non sta in 8 bit.

**Esempio guidato 7.** Il percorso inverso, con l'indirizzo di pc2 `10.0.4.100`: 10 = `00001010`, 0 = `00000000`, 4 = `00000100`, 100 = `01100100`. Confrontalo con pc1: i due indirizzi differiscono solo nel terzo ottetto, `00000001` contro `00000100`.

#### **4.3. Rete e host, la prima intuizione**

Un indirizzo IP si divide in due parti:

- la **parte di rete** (*net ID*), i bit iniziali, comune a tutti i dispositivi della stessa rete;
- la **parte host** (*host ID*), i bit finali, che distingue un dispositivo dall'altro dentro la rete.

Nella LAN di pc1, la rete è `10.0.1` e i dispositivi si distinguono con l'ultimo ottetto: `10.0.1.100` è pc1, `10.0.1.1` è crouter. Nella LAN di pc2 la rete è `10.0.4`: `10.0.4.100` è pc2, `10.0.4.1` è R3.

Ma **quanti** bit sono di rete e quanti di host? Dall'indirizzo da solo non si può sapere. Serve un'informazione in più, la **maschera**, che è l'argomento della sezione 5.

#### **4.4. Classi, indirizzi privati e indirizzi speciali**

Storicamente il confine fra rete e host era deciso dal primo ottetto: le **classi** A, B e C (M2 UD2 L1, §1.8). Una classe A, che inizia con un bit 0 (primo ottetto da 0 a 127), aveva 8 bit di rete; una classe B 16; una classe C 24. Il sistema era rigido e sprecava indirizzi, per questo oggi si usa il **CIDR** (sezione 5), dove il confine può stare in qualunque punto. Le classi restano utili per riconoscere a colpo d'occhio alcuni blocchi.

Gli indirizzi della demo iniziano tutti con **10**. Il blocco `10.0.0.0/8` è uno dei tre blocchi di indirizzi **privati** (RFC 1918, M2 UD2 L2 §6): si possono usare liberamente in una rete interna, ma non vengono instradati su Internet. Sono la scelta naturale per un laboratorio.

Due indirizzi di ogni rete sono riservati:

- quello con **tutti i bit host a 0** è l'**indirizzo di rete** e identifica la rete stessa (`10.0.1.0` per la LAN di pc1);
- quello con **tutti i bit host a 1** è l'**indirizzo di broadcast** della rete (`10.0.1.255`).

Esiste infine il blocco `127.0.0.0/8`, il **loopback**: un indirizzo come `127.0.0.1` indica il dispositivo stesso. Lo incontrerai nell'output di `ip addr`.

> ✅ **Punto di sosta 2.** Fermati qui se stai facendo la prima seduta. Devi saper: convertire un byte da decimale a binario e viceversa; dire che cosa sono frame, MAC, switch e broadcast; spiegare perché oltre al MAC serve un indirizzo IP; leggere un indirizzo IPv4 come quattro ottetti. Se esiti su uno di questi punti, rifai gli esercizi 2.1 e 3.1 prima di andare avanti.

---

### **5. Le sottoreti, prefisso e maschera**

**Dal corso:** [M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.10 «Maschere di sottorete» e §1.11 «Subnetting»; [M2 UD2 L3 — Complementi di IP](../../../M2_Protocolli_rete_TCP_IP/UD2/L3%20-%20Complementi%20di%20IP.md), §1–§5 e la dispensa §1.3 «Tabella delle maschere»; [M2 UD2 L4 — Progetto di inter-reti](../../../M2_Protocolli_rete_TCP_IP/UD2/L4%20-%20Progetto%20di%20inter-reti.md) per la progettazione. Riepilogo e formule: [RECAP 02](../../../M6_Recaps/RECAP_02_M2_IP_routing_ARP_DHCP.md), §4.

#### **5.1. Prefisso e notazione CIDR**

Una **sottorete** (*subnet*) è un insieme di indirizzi che condividono gli stessi bit iniziali. Per dire quanti sono questi bit si scrive, dopo l'indirizzo, una barra e un numero: la **lunghezza del prefisso**.

`10.0.1.0/24` significa: «la rete formata da tutti gli indirizzi i cui **primi 24 bit** sono uguali a quelli di `10.0.1.0`». Questa scrittura si chiama **notazione CIDR** (*Classless Inter-Domain Routing*). Con 24 bit di rete restano $32 - 24 = 8$ bit di host.

Nella demo compaiono due lunghezze di prefisso:

- **/24** per le due LAN con i PC (`10.0.1.0/24`, `10.0.4.0/24`);
- **/30** per i quattro collegamenti fra router (`10.0.12.0/30`, `10.0.14.0/30`, `10.0.23.0/30`, `10.0.34.0/30`).

#### **5.2. La maschera**

La stessa informazione si può scrivere come un indirizzo di 32 bit, la **maschera di sottorete** (*subnet mask*): ha **tanti 1 iniziali quanti sono i bit di rete**, e poi tutti 0.

Per `/24`: 24 bit a 1 e 8 a 0.

| | 1° ottetto | 2° ottetto | 3° ottetto | 4° ottetto |
|---|---|---|---|---|
| Binario | `11111111` | `11111111` | `11111111` | `00000000` |
| Decimale | 255 | 255 | 255 | 0 |

La maschera `/24` è quindi `255.255.255.0`.

Per `/30`: 30 bit a 1 e 2 a 0. I primi tre ottetti sono pieni (`255.255.255`); nel quarto ci sono 6 bit a 1 e 2 a 0: `11111100` = 252 (esempio guidato 2). La maschera `/30` è `255.255.255.252`.

Un ottetto di maschera può avere solo nove valori, perché gli 1 stanno sempre tutti a sinistra:

| Bit a 1 nell'ottetto | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|---|
| Valore | 0 | 128 | 192 | 224 | 240 | 248 | 252 | 254 | 255 |

Ogni valore si ottiene dal precedente aggiungendo il peso successivo: 128, poi 128 + 64 = 192, poi 192 + 32 = 224, e così via. Una maschera come `255.255.0.255` non è valida, perché gli 1 non sono contigui; crouter rifiuta maschere di questo tipo quando legge un annuncio RIP (lo vedrai nel [capitolo 07](07-rip-e-frr.md)).

#### **5.3. L'AND bit a bit**

Per sapere a quale rete appartiene un indirizzo si usa un'operazione logica, l'**AND**, applicata **bit per bit** all'indirizzo e alla maschera. La regola dell'AND fra due bit è: il risultato è 1 **solo se entrambi** sono 1.

| a | b | a AND b |
|---|---|---|
| 0 | 0 | 0 |
| 0 | 1 | 0 |
| 1 | 0 | 0 |
| 1 | 1 | 1 |

L'effetto pratico è facile da ricordare: dove la maschera ha 1, il bit dell'indirizzo **passa invariato**; dove la maschera ha 0, il bit viene **azzerato**. L'AND con la maschera, quindi, **cancella la parte host** e lascia solo la parte di rete. Il risultato è l'**indirizzo di rete**:

$$\text{indirizzo di rete} = \text{indirizzo IP} \ \text{AND} \ \text{maschera}$$

Con ottetti pieni il calcolo è immediato: un ottetto di maschera 255 lascia passare tutto l'ottetto dell'indirizzo, un ottetto 0 lo azzera. Il lavoro vero serve solo nell'ottetto in cui la maschera non è né 255 né 0.

#### **5.4. Esempio svolto con una /24**

**Problema.** pc1 ha indirizzo `10.0.1.100/24`. Trova l'indirizzo di rete, l'indirizzo di broadcast, il primo e l'ultimo indirizzo utilizzabile e quanti host può contenere la rete. Poi stabilisci se `10.0.1.1` e `10.0.4.100` stanno nella stessa rete di pc1.

**Passo 1 — la maschera.** `/24` = `255.255.255.0`.

**Passo 2 — l'AND, ottetto per ottetto.**

| | 1° | 2° | 3° | 4° |
|---|---|---|---|---|
| Indirizzo | 10 | 0 | 1 | 100 = `01100100` |
| Maschera | 255 | 255 | 255 | 0 = `00000000` |
| AND | 10 | 0 | 1 | `00000000` = 0 |

L'indirizzo di rete è `10.0.1.0`. I primi tre ottetti passano invariati perché la maschera vale 255; il quarto viene azzerato perché la maschera vale 0.

**Passo 3 — il broadcast.** Si mettono a 1 tutti i bit host, cioè tutto il quarto ottetto: `11111111` = 255. Il broadcast è `10.0.1.255`.

**Passo 4 — gli indirizzi utilizzabili.** Sono tutti quelli compresi fra rete e broadcast: da `10.0.1.1` a `10.0.1.254`. Con 8 bit di host ci sono $2^8 = 256$ indirizzi, meno i due riservati: **254 host**. In generale, con un prefisso di lunghezza *p*:

$$\text{host utilizzabili} = 2^{32-p} - 2$$

**Passo 5 — `10.0.1.1` è nella stessa rete?** Rifacciamo l'AND con la **stessa maschera**: `10.0.1.1 AND 255.255.255.0 = 10.0.1.0`. È uguale all'indirizzo di rete di pc1, quindi **sì**: crouter, con l'indirizzo `10.0.1.1`, sta nella LAN di pc1.

**Passo 6 — `10.0.4.100` è nella stessa rete?** `10.0.4.100 AND 255.255.255.0 = 10.0.4.0`. È diverso da `10.0.1.0` (il terzo ottetto vale 4 invece di 1), quindi **no**: pc2 sta in un'altra rete, e pc1 non può consegnargli direttamente il pacchetto.

#### **5.5. Esempio svolto con una /30**

**Problema.** La porta di R1 verso R2 ha indirizzo `10.0.12.1/30`. Si chiama **`eth1` in IMUNES** e **`eth2` nel laboratorio con namespace** ([confronto delle porte](r1-imunes-e-wsl.md)). Trova rete, broadcast e indirizzi utilizzabili. Poi verifica se `10.0.12.2` e `10.0.12.5` stanno nella stessa rete.

**Passo 1 — la maschera.** `/30` = `255.255.255.252`. Solo il quarto ottetto richiede lavoro, perché i primi tre valgono 255.

**Passo 2 — il quarto ottetto in binario.**

| Peso | 128 | 64 | 32 | 16 | 8 | 4 | 2 | 1 |
|---|---|---|---|---|---|---|---|---|
| Indirizzo, 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 |
| Maschera, 252 | 1 | 1 | 1 | 1 | 1 | 1 | 0 | 0 |
| AND | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

Il quarto ottetto della rete vale 0, quindi la rete è `10.0.12.0/30`. Gli ultimi due bit, sotto i pesi 2 e 1, sono la **parte host**: la maschera li azzera.

**Passo 3 — broadcast e host.** Con 2 bit di host ci sono $2^2 = 4$ indirizzi:

| Ultimi 2 bit | Quarto ottetto | Indirizzo | Ruolo |
|---|---|---|---|
| `00` | 0 | `10.0.12.0` | rete |
| `01` | 1 | `10.0.12.1` | R1 verso R2, `eth1` in IMUNES / `eth2` nei namespace |
| `10` | 2 | `10.0.12.2` | R2, `eth0` |
| `11` | 3 | `10.0.12.3` | broadcast |

Gli host utilizzabili sono $2^2 - 2 = 2$: esattamente i due capi del collegamento. È il motivo per cui le `/30` si usano per i collegamenti **punto-punto** fra due router: non si spreca nessun indirizzo oltre ai due riservati.

**Passo 4 — `10.0.12.2`.** Quarto ottetto 2 = `00000010`; AND con `11111100` dà `00000000` = 0. Rete `10.0.12.0`: **stessa rete**. R1 e R2 possono parlarsi direttamente.

**Passo 5 — `10.0.12.5`.** Quarto ottetto 5 = `00000101`; AND con `11111100` dà `00000100` = 4. Rete `10.0.12.4`: **rete diversa**, anche se i primi tre ottetti sono identici. È la differenza con l'esempio /24: con una `/30` il confine fra rete e host cade **dentro** il quarto ottetto, e due indirizzi molto vicini possono stare in reti diverse.

> ⚠️ **Lo stesso indirizzo, maschere diverse.** Il risultato dipende sempre dalla maschera. Con una `/24`, `10.0.12.1` e `10.0.12.5` starebbero nella stessa rete `10.0.12.0/24`; con una `/30` no. Un indirizzo senza maschera non dice a quale rete appartiene.

#### **5.6. Stessa sottorete o no, il procedimento generale**

Riassumendo, per decidere se due indirizzi *A* e *B* stanno nella stessa sottorete:

1. prendi la maschera della rete di cui stai parlando, quella configurata sull'interfaccia del mittente;
2. calcola *A* AND maschera e *B* AND maschera;
3. se i due risultati sono uguali, *A* e *B* stanno nella stessa sottorete; altrimenti no.

Nel codice di crouter questo è esattamente il controllo che decide se una rotta contiene una destinazione. In [`rib_lookup`](../src/rib.c) compare l'espressione `(dst & prefix_to_mask(e->prefix_len)) != e->prefix`: `dst` è l'indirizzo di destinazione, `prefix_to_mask` trasforma una lunghezza di prefisso nella maschera corrispondente, `&` è l'AND bit a bit del C. Lo rileggerai riga per riga nel [capitolo 06](06-inoltro.md).

**Esercizio 5.1.**

1. Scrivi la maschera di `/28` in decimale puntato e calcola quanti host contiene.
2. Trova rete e broadcast di `10.0.34.2/30`.
3. `10.0.23.1/30` e `10.0.23.2` sono nella stessa rete? E `10.0.23.1/30` e `10.0.34.1`?
4. Perché `10.0.1.0` non può essere l'indirizzo di pc1?

> [!success] Soluzione 5.1
> 1. 28 bit a 1: tre ottetti pieni (24 bit) più 4 bit nel quarto ottetto. Quattro bit a 1 da sinistra: 128 + 64 + 32 + 16 = 240. Maschera `255.255.255.240`. Restano $32 - 28 = 4$ bit di host: $2^4 - 2 = 14$ host.
> 2. Quarto ottetto 2 = `00000010`, maschera 252 = `11111100`, AND = 0. Rete `10.0.34.0`; broadcast con i due bit host a 1: `00000011` = 3, cioè `10.0.34.3`. È il collegamento fra R4 (`.1`) e R3 (`.2`).
> 3. `10.0.23.2`: quarto ottetto 2, AND 252 = 0, rete `10.0.23.0`, uguale a quella di `10.0.23.1`: **sì**, sono R2 e R3. `10.0.34.1`: il terzo ottetto è già diverso (34 contro 23) e la maschera lì vale 255, quindi l'AND lo lascia invariato: reti diverse, **no**.
> 4. Perché ha tutti i bit host a 0: è l'indirizzo che identifica la rete `10.0.1.0/24`, non un dispositivo.

---

### **6. Consegna diretta, gateway e next hop**

**Dal corso:** [M2 UD3 L1 — Introduzione all'instradamento IP](../../../M2_Protocolli_rete_TCP_IP/UD3/L1%20-%20Introduzione%20all’instradamento%20IP.md), §1–§7 (diretto e indiretto, tabella, tipi di rotte); [M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.4–§1.5 e §1.9; [M1 UD4 L10 — I router](../../../M1_Tecniche_comunicazione_digitale/UD4/L10%20-%20I%20router.md), §2–§5. Riepilogo: [RECAP 02](../../../M6_Recaps/RECAP_02_M2_IP_routing_ARP_DHCP.md), §9–§10.

#### **6.1. Consegna diretta e indiretta**

Ora possiamo rispondere alla domanda lasciata aperta nella sezione 3: perché il frame del ping verso pc2 è indirizzato a R1?

Quando un dispositivo deve spedire un pacchetto IP, la prima cosa che fa è confrontare la destinazione con la propria rete, con il procedimento della sezione 5:

- se la destinazione sta **nella sua stessa sottorete**, può consegnarle il pacchetto **direttamente**: lo mette in un frame indirizzato al MAC della destinazione. È la **consegna diretta** (il corso dice *instradamento diretto*);
- se la destinazione sta **in un'altra rete**, il frame non può raggiungerla, perché un frame non esce dalla LAN. Il dispositivo consegna allora il pacchetto a un **router** della propria LAN, che si incaricherà di portarlo avanti. È la **consegna indiretta**.

Il corso lo scrive in forma compatta (M2 UD3 L1, §4):

$$(IP_{dest} \ \text{AND} \ \text{maschera}) = (IP_{mio} \ \text{AND} \ \text{maschera}) \Rightarrow \text{consegna diretta, altrimenti indiretta}$$

Per pc1 che pinga pc2 abbiamo già fatto il conto nell'esempio /24: `10.0.4.0 ≠ 10.0.1.0`, quindi **consegna indiretta**.

#### **6.2. Il router e il default gateway**

Un **router** è un dispositivo con schede in **più reti** diverse, capace di ricevere un pacchetto da una rete e ritrasmetterlo in un'altra. A differenza dello switch, guarda **dentro** il frame: estrae il pacchetto IP, legge l'indirizzo di destinazione e decide su quale scheda farlo uscire.

| Dispositivo | Livello | Che cosa legge | Che cosa fa |
|---|---|---|---|
| hub | 1 | niente, solo il segnale | ripete il segnale su tutte le porte |
| switch | 2 | il MAC di destinazione | inoltra il frame sulla porta giusta della stessa LAN |
| router | 3 | l'indirizzo IP di destinazione | sceglie la rete successiva e costruisce un **nuovo** frame |

Un PC normalmente conosce un solo router, quello della propria LAN, che usa per tutte le destinazioni esterne. Questo router si chiama **default gateway** (gateway predefinito). Per pc1 il default gateway è `10.0.1.1`, cioè **crouter**. È configurato da `test/topo.sh` con il comando `ip route add default via 10.0.1.1`.

#### **6.3. La tabella di routing, prima intuizione**

Le decisioni di consegna stanno scritte in una **tabella di routing**: una lista di righe del tipo «per questa rete, passa da qui». Ecco quella di pc1 (*reale*, catturata il 7/12/2026 con `ip netns exec pc1 ip route`):

```text
default via 10.0.1.1 dev eth0
10.0.1.0/24 dev eth0 proto kernel scope link src 10.0.1.100
```

Si legge dal basso:

- `10.0.1.0/24 dev eth0`: la rete `10.0.1.0/24` è **collegata direttamente** alla scheda `eth0`. Per queste destinazioni la consegna è diretta. Il kernel l'ha aggiunta da solo (`proto kernel`) quando è stato assegnato l'indirizzo `10.0.1.100/24`;
- `default via 10.0.1.1`: per **tutto il resto** (`default`, cioè la rete `0.0.0.0/0`, che contiene ogni indirizzo), consegna a `10.0.1.1`.

Quando più righe sono valide per la stessa destinazione, vince la più **specifica**, cioè quella con il prefisso più lungo: si chiama **longest prefix match**. Per `10.0.1.1` valgono sia `/24` sia `default` (`/0`), e vince `/24`. Lo approfondiremo nel [capitolo 01](01-protocolli-e-sistema.md), e nel [capitolo 06](06-inoltro.md) leggerai il codice con cui crouter lo implementa.

#### **6.4. Il next hop**

Il **next hop** (prossimo salto) è il dispositivo a cui consegno il pacchetto **adesso**, sul collegamento su cui sto trasmettendo:

- per una consegna diretta, il next hop è la **destinazione stessa**;
- per una consegna indiretta, è il **router** indicato dalla tabella.

Per pc1 che pinga pc2 il next hop è `10.0.1.1`. Per crouter, che riceve quel pacchetto, il next hop sarà `10.0.12.2` (R2). Per R3, che consegna a pc2 nella sua LAN, il next hop sarà pc2 stesso.

> 📌 **Destinazione e next hop non sono la stessa cosa.** L'indirizzo IP di destinazione scritto nel pacchetto resta `10.0.4.100` per tutto il viaggio. Il next hop cambia a ogni passaggio e **non è scritto da nessuna parte nel pacchetto IP**: si traduce soltanto nel **MAC di destinazione** del frame che trasporta il pacchetto su quel tratto.

#### **6.5. Dal next hop al MAC, ARP in breve**

C'è un ultimo problema: la tabella di routing dà a pc1 l'**indirizzo IP** del next hop (`10.0.1.1`), ma per costruire il frame serve il suo **MAC**. Chi glielo dice?

Lo dice **ARP** (*Address Resolution Protocol*). pc1 manda in broadcast, a tutta la LAN, una domanda: «Chi ha l'indirizzo 10.0.1.1? Lo dica a 10.0.1.100». Il dispositivo che ha quell'indirizzo risponde, direttamente a pc1, con il proprio MAC. pc1 annota la coppia IP–MAC in una tabella, la **cache ARP**, per non dover ripetere la domanda a ogni pacchetto.

Questa è solo l'intuizione. Il formato dei messaggi ARP, la cache e la coda di pacchetti in attesa che crouter gestisce mentre aspetta una risposta sono nel [capitolo 01](01-protocolli-e-sistema.md) e nel [capitolo 06](06-inoltro.md).

#### **6.6. IP e MAC, due ruoli che lavorano insieme**

Ora la tabella della sezione 4 dovrebbe avere un senso completo:

- l'**indirizzo IP di destinazione** dice **dove deve arrivare** il pacchetto e resta lo stesso per tutto il viaggio;
- la **tabella di routing** trasforma la destinazione in un **next hop**;
- **ARP** trasforma il next hop in un **MAC**;
- il **frame** porta il pacchetto fino al next hop, e lì viene buttato via. Il router successivo ne costruisce uno nuovo per il tratto dopo.

È lo stesso meccanismo della posta: l'indirizzo sulla lettera resta quello del destinatario finale, ma il furgone che la porta da un centro di smistamento all'altro cambia a ogni tappa.

**Esercizio 6.1.**

1. crouter riceve un pacchetto per `10.0.1.100`. È una consegna diretta o indiretta? Qual è il next hop?
2. pc2 vuole rispondere a pc1. Quale MAC di destinazione mette nel frame?
3. Perché un PC non usa ARP per scoprire direttamente il MAC di una destinazione in un'altra rete?

> [!success] Soluzione 6.1
> 1. crouter ha un'interfaccia `10.0.1.1/24`. `10.0.1.100 AND 255.255.255.0 = 10.0.1.0`, la sua rete: consegna **diretta**, il next hop è pc1 stesso. Lo conferma la riga reale del log di crouter `inoltro 10.0.4.100 -> 10.0.1.100 via diretto dev eth1 ttl=61`.
> 2. pc2 ha come default gateway `10.0.4.1`, cioè R3 (`ip route add default via 10.0.4.1` in `topo.sh`). pc1 sta in un'altra rete, quindi pc2 consegna a R3 e mette nel frame il MAC di R3 `eth1`, `02:00:00:03:00:01`.
> 3. Perché la domanda ARP viaggia in broadcast, e il broadcast non esce dalla LAN. Nessuno nell'altra rete la riceverebbe. Il PC chiede invece il MAC del gateway, che sta nella sua LAN.

---

### **7. Il viaggio di un ping da pc1 a pc2**

**Fonti:** Questo è il racconto conclusivo del capitolo. Ricompone in ordine la vecchia lezione «Ethernet e IPv4 a partire da un solo ping» usando le catture finali della demo ([`relazione/cattura/run1/`](../relazione/cattura/run1/riepilogo.txt)) e le configurazioni ([`test/topo.sh`](../test/topo.sh), [`conf/r1.conf`](../conf/r1.conf)). Nella relazione corrisponde al §3, la dimostrazione principale.

#### **7.1. La topologia della demo**

La demo è fatta di sei nodi: due PC e quattro router. Uno solo dei router, **R1**, è il nostro **crouter**; gli altri tre usano **FRRouting**, un software di routing diffuso che presenteremo nel [capitolo 01](01-protocolli-e-sistema.md).

![Topologia della demo: percorso principale R1–R2–R3 e percorso di riserva R1–R4–R3](../relazione/img/00_topologia.png)

I nomi delle porte e i MAC degli esempi di questo capitolo appartengono alla demo con namespace Linux (WSL o Lima). In IMUNES i link e gli IPv4 sono gli stessi, mentre R1 usa `eth0` verso pc1, `eth1` verso R2 ed `eth2` verso R4. Vedi [R1-crouter in IMUNES e WSL](r1-imunes-e-wsl.md).

| Nodo | Interfaccia nei namespace | Indirizzo IP | MAC nella demo a namespace | Chi gestisce l'IP |
|---|---|---|---|---|
| pc1 | eth0 | 10.0.1.100/24 | 02:00:00:0a:00:01 | il sistema operativo di pc1 |
| R1 | eth1 | 10.0.1.1/24 | 02:00:00:01:00:01 | **crouter** ([`conf/r1.conf`](../conf/r1.conf)) |
| R1 | eth2 | 10.0.12.1/30 | 02:00:00:01:00:02 | **crouter** |
| R1 | eth3 | 10.0.14.1/30 | 02:00:00:01:00:03 | **crouter** |
| R2 | eth0, eth1 | 10.0.12.2/30, 10.0.23.1/30 | 02:00:00:02:00:00, 02:00:00:02:00:01 | sistema operativo + FRR |
| R3 | eth0, eth1, eth2 | 10.0.23.2/30, 10.0.4.1/24, 10.0.34.2/30 | 02:00:00:03:00:00, 02:00:00:03:00:01, 02:00:00:03:00:02 | sistema operativo + FRR |
| R4 | eth0, eth1 | 10.0.14.2/30, 10.0.34.1/30 | 02:00:00:04:00:00, 02:00:00:04:00:01 | sistema operativo + FRR |
| pc2 | eth0 | 10.0.4.100/24 | 02:00:00:0b:00:01 | il sistema operativo di pc2 |

Da R1 alla LAN di pc2 ci sono due strade: via R2 (R1 → R2 → R3) e via R4 (R1 → R4 → R3). Le due strade hanno lo stesso numero di router, ma R4 è configurato per annunciarsi come **più costoso** di un passo, così il percorso principale è **via R2** e quello via R4 resta di **riserva**. Perché sia necessario e come funziona lo vedrai nel [capitolo 07](07-rip-e-frr.md); qui conta solo sapere che il ping passa da R2.

#### **7.2. Tappa 1, pc1 decide a chi consegnare**

Lanci, nella shell del laboratorio, `ip netns exec pc1 ping -c 4 10.0.4.100`. Il programma `ping` chiede al sistema operativo di pc1 di spedire a `10.0.4.100` un messaggio di tipo **Echo Request** («rispondimi, se ci sei») e di attendere un **Echo Reply**. Questi messaggi appartengono al protocollo **ICMP**, che approfondirai nel capitolo 01.

pc1 confronta la destinazione con la propria rete (sezione 5): `10.0.4.0 ≠ 10.0.1.0`, consegna indiretta. Consulta la tabella di routing (sezione 6): l'unica riga valida è `default via 10.0.1.1`. **Next hop: `10.0.1.1`**.

#### **7.3. Tappa 2, ARP verso il gateway**

Per costruire il frame serve il MAC di `10.0.1.1`. Se la cache ARP di pc1 è vuota, pc1 chiede in broadcast «chi ha 10.0.1.1?». A rispondere è **crouter**: sul nodo R1 l'indirizzo `10.0.1.1` non è configurato nel sistema operativo, esiste soltanto nel file di configurazione di crouter. Lo dimostra lo stato iniziale della demo (*reale*, [`00_stato_iniziale.txt`](../relazione/cattura/run1/00_stato_iniziale.txt)):

```text
$ ip netns exec r1 ip -br addr        # le porte Ethernet di R1 non hanno IPv4 nel kernel
lo               UNKNOWN        127.0.0.1/8
eth1@if40        UP
eth2@if41        UP
eth3@if43        UP
```

E lo conferma il log di crouter avviato con l'opzione `-v` (*reale*, catturato la mattina del 7/12/2026):

```text
12:59:48.609 [DBG ] ARP: appresa associazione 10.0.1.100 -> 02:00:00:0a:00:01
12:59:48.609 [DBG ] ARP: rispondo a 10.0.1.100 (10.0.1.1 is-at 02:00:00:01:00:01)
```

La prima riga mostra un dettaglio: dalla domanda di pc1 crouter **impara** anche il MAC di pc1, che gli servirà per la risposta del ping. Dopo lo scambio, nella cache di pc1 c'è la coppia (*reale*):

```text
$ ip netns exec pc1 ip neigh
10.0.1.1 dev eth0 lladdr 02:00:00:01:00:01 REACHABLE
```

#### **7.4. Tappa 3, il frame sul cavo pc1–R1**

Ora pc1 può trasmettere. Questo è il frame, catturato in ingresso sulla scheda `eth1` di R1 (*reale*, [`02_pacchetto.txt`](../relazione/cattura/run1/02_pacchetto.txt)):

```text
02:00:00:0a:00:01 > 02:00:00:01:00:01, ethertype IPv4 (0x0800), length 98:
  (tos 0x0, ttl 64, id 63646, offset 0, flags [DF], proto ICMP (1), length 84)
  10.0.1.100 > 10.0.4.100: ICMP echo request, id 24607, seq 1, length 64
```

Leggiamolo con quello che sai già:

- **busta** (livello 2): da pc1 (`…0a:00:01`) a R1 `eth1` (`…01:00:01`), contenuto IPv4;
- **lettera** (livello 3): da `10.0.1.100` a `10.0.4.100`. La destinazione è pc2, anche se il frame va a R1;
- `ttl 64`: il **TTL** (*Time To Live*) è un contatore che ogni router diminuisce di 1. Se arriva al limite il pacchetto viene scartato. Serve a evitare che un pacchetto giri per sempre in caso di errori nelle tabelle. pc1 parte da 64;
- `proto ICMP (1)`: il contenuto del pacchetto IP è un messaggio ICMP, l'Echo Request.

L'header IP contiene anche un **checksum**, un numero di controllo calcolato su tutti i suoi byte: chi riceve lo ricalcola e, se non torna, scarta il pacchetto come corrotto. Nella cattura non è stampato in chiaro, ma compare nei byte esadecimali (`2843` nella prima riga del dump che trovi nel file). Lo studierai campo per campo nel capitolo 01.

#### **7.5. Tappa 4, dentro crouter**

crouter riceve il frame e prende una serie di decisioni, che sono il contenuto dei capitoli 05 e 06. In ordine:

1. guarda il tipo del frame: `0x0800`, è IPv4;
2. controlla che il pacchetto sia valido (versione, lunghezze, checksum);
3. guarda la destinazione: `10.0.4.100` non è un indirizzo di crouter, quindi va **inoltrato**;
4. controlla il TTL: 64 è più di 1, si può inoltrare;
5. cerca nella propria tabella di routing la rotta per `10.0.4.100` e trova `10.0.4.0/24 via 10.0.12.2 dev eth2`, imparata da R2 con il protocollo **RIP**: **next hop `10.0.12.2`**, scheda di uscita `eth2`;
6. diminuisce il TTL a 63 e aggiorna il checksum, dopo il lookup e prima di consegnare il frame ad ARP;
7. riscrive il MAC sorgente con quello di `eth2`. In questa cattura il MAC di `10.0.12.2` è già noto nella cache ARP;
8. trasmette il frame su `eth2`.

Il log di crouter riassume tutto in una riga (*reale*, run1):

```text
17:17:26.699 [DBG ] inoltro 10.0.1.100 -> 10.0.4.100 via 10.0.12.2 dev eth2 ttl=63
```

Questa è la tabella di routing di crouter in quel momento (*reale*, [`01_convergenza.txt`](../relazione/cattura/run1/01_convergenza.txt)). Le righe `C` sono le reti collegate direttamente, le righe `R` quelle imparate con RIP:

```text
destinazione         next-hop        dev    met  org  eta'
10.0.1.0/24          -               eth1   1    C    -
10.0.12.0/30         -               eth2   1    C    -
10.0.14.0/30         -               eth3   1    C    -
10.0.4.0/24          10.0.12.2       eth2   3    R    1s
10.0.23.0/30         10.0.12.2       eth2   2    R    1s
10.0.34.0/30         10.0.12.2       eth2   3    R    1s
```

#### **7.6. Tappa 5, il frame sul cavo R1–R2**

Lo stesso pacchetto, catturato in uscita da `eth2` di R1 (*reale*, run1):

```text
02:00:00:01:00:02 > 02:00:00:02:00:00, ethertype IPv4 (0x0800), length 98:
  (tos 0x0, ttl 63, id 63646, offset 0, flags [DF], proto ICMP (1), length 84)
  10.0.1.100 > 10.0.4.100: ICMP echo request, id 24607, seq 1, length 64
```

Confrontalo con la tappa 3: **i due MAC sono cambiati** (ora vanno da R1 `eth2` a R2 `eth0`), **il TTL è sceso da 64 a 63**, e nei byte esadecimali il checksum è passato da `2843` a `2943`. Tutto il resto è identico: indirizzi IP, identificativo `id 63646`, contenuto del ping.

#### **7.7. Tappa 6 e 7, R2, R3 e l'arrivo a pc2**

R2 e R3 ripetono lo stesso procedimento con il loro software. R2 trova la rotta per `10.0.4.0/24` via `10.0.23.2` (R3) e inoltra con TTL 62. R3 ha la LAN di pc2 collegata direttamente: consegna **diretta**, chiede con ARP il MAC di pc2 se non lo conosce già, e inoltra con TTL 61. Su questi due tratti non abbiamo catture dei frame; i valori seguono dalle regole appena viste.

pc2 riceve l'Echo Request, riconosce il proprio indirizzo e risponde con un **Echo Reply** destinato a `10.0.1.100`. La risposta fa il viaggio inverso: pc2 la consegna al suo gateway R3, R3 a R2, R2 a crouter, crouter la consegna direttamente a pc1 (la riga di log `via diretto dev eth1 ttl=61` dell'esercizio 6.1).

#### **7.8. Il risultato visto da pc1**

```text
$ ip netns exec pc1 ping -c 4 10.0.4.100
64 bytes from 10.0.4.100: icmp_seq=1 ttl=61 time=0.185 ms
...
$ ip netns exec pc1 traceroute -n 10.0.4.100
 1  10.0.1.1  0.138 ms
 2  10.0.12.2  0.210 ms
 3  10.0.23.2  0.200 ms
 4  10.0.4.100  0.198 ms
```

(*reale*, [`02_dataplane.txt`](../relazione/cattura/run1/02_dataplane.txt)). Due conferme:

- `ttl=61` è il TTL con cui la **risposta** è arrivata a pc1. pc2 l'ha spedita con 64, e tre router (R3, R2, crouter) l'hanno diminuito di 1 ciascuno: $64 - 3 = 61$. È anche la prova che crouter diminuisce davvero il TTL;
- `traceroute` elenca i router attraversati: il primo è `10.0.1.1`, crouter, e il secondo `10.0.12.2`, cioè R2. Il pacchetto ha preso il percorso principale. Come faccia `traceroute` a scoprire i router lo vedrai con ICMP nel capitolo 01.

#### **7.9. Che cosa cambia e che cosa resta**

| Campo | Cambia a ogni router? | Perché |
|---|---|---|
| MAC di destinazione | **sì** | è il MAC del next hop sul tratto successivo |
| MAC di origine | **sì** | è il MAC della scheda da cui il router trasmette |
| TTL | **sì**, −1 | protezione contro i cicli |
| Checksum dell'header IP | **sì** | è calcolato anche sul TTL, che è cambiato |
| IP di origine e di destinazione | no | identificano i due estremi della comunicazione |
| Contenuto (il messaggio ICMP) | no | il router non lo modifica |

> 📌 **In una frase, per l'orale.** «A ogni passaggio il router butta la busta di livello 2 e ne costruisce una nuova con i MAC del tratto successivo. Nel pacchetto IP tocca solo due campi: diminuisce il TTL e, di conseguenza, aggiorna il checksum. Gli indirizzi IP restano quelli dei due estremi.»

---

### **8. Riepilogo, domande e soluzioni**

#### **8.1. Riepilogo**

- Un collegamento trasporta un **segnale**, che si interpreta come una sequenza di **bit**. I bit viaggiano raggruppati in blocchi secondo regole comuni, i **protocolli**.
- Un **byte** è fatto di 8 bit e vale da 0 a 255. Si converte fra binario e decimale con i pesi 128, 64, 32, 16, 8, 4, 2, 1; l'**esadecimale** scrive ogni gruppo di 4 bit con una cifra.
- In una **LAN** Ethernet i dati viaggiano in **frame** con MAC di destinazione, MAC di origine e tipo. Il **MAC** (48 bit) è piatto e vale solo nella LAN; lo **switch** inoltra i frame in base al MAC.
- L'indirizzo **IPv4** (32 bit, quattro ottetti) è gerarchico: **rete** + **host**. Il confine lo dà il **prefisso** (`/24`, `/30`), scritto anche come **maschera** (`255.255.255.0`, `255.255.255.252`).
- **Indirizzo di rete = IP AND maschera.** Due indirizzi stanno nella stessa sottorete se l'AND con la stessa maschera dà lo stesso risultato.
- Se la destinazione è nella propria sottorete la consegna è **diretta**, altrimenti si passa dal **gateway**. La **tabella di routing** dà il **next hop**, **ARP** ne trova il MAC.
- A ogni router cambiano i due MAC, il TTL (−1) e il checksum IP; gli indirizzi IP restano gli stessi.

#### **8.2. Domande di autoverifica**

1. Converti `10.0.14.2` in binario, ottetto per ottetto.
2. Qual è la maschera di `/30` e perché si usa per i collegamenti fra due router?
3. pc1 vuole pingare crouter all'indirizzo `10.0.1.1`. La consegna è diretta o indiretta? Quale MAC c'è nel frame?
4. Che differenza c'è tra la destinazione di un pacchetto e il suo next hop? Dove è scritto ciascuno dei due?
5. Perché il ping da pc1 a pc2 mostra `ttl=61`?
6. Un collega dice: «Il router cambia l'indirizzo IP di destinazione con quello del router successivo». Dov'è l'errore?
7. Nella tabella di routing di crouter, perché `10.0.4.0/24` ha next hop `10.0.12.2` e `10.0.1.0/24` non ne ha nessuno?
8. Se nel `traceroute` il secondo router fosse `10.0.14.2`, quale percorso avrebbe preso il pacchetto?

#### **8.3. Soluzioni ragionate**

> [!success] Soluzione 1
> Si converte ogni ottetto separatamente con il metodo delle sottrazioni. 10 = 8 + 2 = `00001010`. 0 = `00000000`. 14 = 8 + 4 + 2 = `00001110`. 2 = `00000010`. Risultato: `00001010.00000000.00001110.00000010`.

> [!success] Soluzione 2
> 30 bit a 1: tre ottetti a 255 e nel quarto sei bit a 1, cioè 128 + 64 + 32 + 16 + 8 + 4 = 252. Maschera `255.255.255.252`. Restano 2 bit di host, quindi 4 indirizzi: rete, due host, broadcast. Un collegamento fra due router ha esattamente due capi, quindi la `/30` non spreca indirizzi utilizzabili.

> [!success] Soluzione 3
> `10.0.1.1 AND 255.255.255.0 = 10.0.1.0`, la stessa rete di pc1: consegna **diretta**. Il next hop è la destinazione stessa, quindi il MAC di destinazione è quello di `10.0.1.1`, cioè R1 `eth1`, `02:00:00:01:00:01`. In questo caso il MAC del next hop e quello della destinazione coincidono.

> [!success] Soluzione 4
> La **destinazione** è dove il pacchetto deve arrivare: è scritta nell'header IP e non cambia mai. Il **next hop** è il dispositivo a cui lo si consegna sul tratto corrente: si ricava dalla tabella di routing e non è scritto nel pacchetto, ma compare solo indirettamente come **MAC di destinazione** del frame, dopo la risoluzione ARP.

> [!success] Soluzione 5
> `ttl=61` è il TTL della **risposta** arrivata a pc1. pc2 la spedisce con TTL 64; R3, R2 e crouter lo diminuiscono di 1 ciascuno: $64 - 3 = 61$. Un valore diverso, per esempio 62, indicherebbe un router in meno sul percorso, oppure un router che non diminuisce il TTL.

> [!success] Soluzione 6
> L'indirizzo IP di destinazione **non cambia mai**: se cambiasse, il router successivo non saprebbe più dove deve arrivare il pacchetto. Il router cambia invece il **MAC** di destinazione del frame, mettendo quello del next hop. Il collega confonde i due livelli.

> [!success] Soluzione 7
> `10.0.1.0/24` è una rete **collegata direttamente** a crouter (riga `C`, scheda `eth1`): per le sue destinazioni la consegna è diretta e il next hop è la destinazione stessa, quindi la colonna resta vuota (`-`). `10.0.4.0/24` invece non è collegata a crouter: crouter l'ha imparata con RIP da R2 (riga `R`), e per raggiungerla deve consegnare i pacchetti a R2, cioè a `10.0.12.2`.

> [!success] Soluzione 8
> `10.0.14.2` è R4 sul collegamento `10.0.14.0/30` con crouter: il pacchetto avrebbe preso il percorso di **riserva**, R1 → R4 → R3. Con la configurazione attuale succede solo quando la strada via R2 non è disponibile, per esempio durante la prova del guasto del collegamento R2–R3, che vedrai nel [capitolo 07](08-demo-e-guasto.md).

---

Prossimo capitolo: [01 — Dai fondamenti ai protocolli di rete](01-protocolli-e-sistema.md), dove i livelli, ARP, ICMP, UDP, TCP, il routing dinamico e il ruolo del sistema operativo vengono ripresi in dettaglio.
