# Wiki di studio — crouter, dalle basi di reti al codice

Questa wiki serve a prepararti alla discussione del progetto con il prof. Ardagna, **lunedì 14 dicembre 2026 alle 8:40**. Parte da zero, da che cosa vuol dire collegare due computer, e arriva a seguire e spiegare ogni funzione di crouter, il router IPv4 in C che hai scritto. Il percorso è pensato per **sette giorni** di studio.

Le lezioni del corso di Reti e di Sistemi Operativi già presenti nel repository restano la base teorica: ogni capitolo indica da quali lezioni parte e le ricuce intorno al progetto. Per i dettagli del router le fonti sono i sorgenti in [`src/`](../src/main.c), le configurazioni in [`conf/`](../conf/r1.conf), gli script in [`test/`](../test/demo.sh) e le catture reali in [`relazione/cattura/`](../relazione/cattura/run1/riepilogo.txt).

Documenti collegati: [relazione](../relazione/relazione.md) · [audit del progetto](../note/AUDIT.md) · [stato dei lavori](../note/STATO_LAVORI.md)

---

## Come leggere questa wiki

- **Un concetto, un posto.** Ogni concetto viene spiegato con calma in **una sola sezione**. Gli altri capitoli ci rimandano con un link invece di ripeterlo. Il [grafo dei prerequisiti](#Grafo%20dei%20prerequisiti) qui sotto dice dove sta ogni concetto e che cosa serve sapere prima.
- **Reale o illustrativo.** Gli output di terminale sono **reali** (catture del 7/12/2026) dove è scritto *reale*; dove è scritto *esempio* o *[atteso]* sono ricostruiti a scopo didattico.
- **Dal corso e integrazioni.** Ogni sezione si apre con una riga **Dal corso** che indica le lezioni da cui parte. Quando un dettaglio non compare nel corso, è segnato come «💡 **Integrazione**» con la fonte (RFC, pagina di manuale, sorgente).
- **Riquadri.** Seguono la convenzione del repository: 📌 concetto chiave o frase da dire all'orale, ⚠️ errore frequente, 💡 intuizione o integrazione, ✅ punto di sosta con ciò che devi saper fare prima di proseguire.
- **Esercizi.** Ogni esercizio è un paragrafo «**Esercizio**»; la soluzione è nel riquadro «Soluzione» subito sotto e spiega come ci si arriva. Prova a rispondere prima di leggerla.
- **Obsidian e sito.** I link alle sezioni usano il testo del titolo (`capitolo.md#Titolo%20della%20sezione`), il formato che Obsidian sa seguire. Nel sito del repository il link apre il capitolo giusto, ma non scorre fino alla sezione: in quel caso usa l'indice in testa al capitolo.

---

## I capitoli

Per confrontare IMUNES con WSL e spiegare all’orale perché gli IPv4 di R1 non compaiono nel canvas, leggi [R1-crouter in IMUNES e WSL](r1-imunes-e-wsl.md).

| # | Capitolo | Di che cosa parla | Tempo | Stato |
|---|---|---|---|---|
| 00 | [Fondamenti di reti](00-fondamenti-reti.md) | collegamento e bit, binario ed esadecimale, LAN, frame, MAC, switch, IPv4, sottoreti con esempi /24 e /30, gateway e next hop, il viaggio di un ping | 4–5 h | completo |
| 01 | [Dai fondamenti ai protocolli di rete](01-protocolli-e-sistema.md) | livelli e incapsulamento, Ethernet, IPv4, ARP, ICMP, UDP, TCP, multicast, tabella di routing e longest prefix match, routing statico e dinamico, distance vector, RIP e RIPv2, FRRouting; processi, kernel, system call, socket, router in userspace | 4–5 h | completo |
| 02 | [C per le reti](02-c-per-reti.md) | come un programma C vede i byte di un frame: tipi a larghezza fissa, puntatori, struct, padding, byte order, `htons`, socket `AF_PACKET`, `select` | 3–4 h | completo |
| 03 | [Dal frame ai byte, esercizi di lettura](03-esercizi-byte.md) | lettura a mano di campi, offset e conversioni su frammenti reali | 1,5 h | completo |
| 04 | [Il laboratorio crouter su Windows e Mac](04-laboratorio.md) | WSL2, Lima su Apple Silicon, build, namespace e `veth`, FRR, demo e IMUNES | 2–3 h | completo |
| 05 | [Dall'avvio al frame in ingresso](05-avvio-e-frame.md) | `main`, configurazione, apertura delle interfacce, ciclo degli eventi, ricezione e smistamento | 1,5 h | completo |
| 06 | [Come il router decide e inoltra](06-inoltro.md) | tabella di routing, longest prefix match, precedenza fra rotte, next hop, TTL e checksum, riscrittura dei MAC, cache e coda ARP, ICMP | 2 h | completo |
| 07 | [RIPv2 nel codice e con FRRouting](07-rip-e-frr.md) | formato dei messaggi, da un annuncio alla tabella, poisoned reverse, timer, percorsi a costo uguale | 2 h | completo |
| 08 | [La demo e il cambio di percorso](08-demo-e-guasto.md) | la demo principale, il guasto del collegamento R2–R3, le misure, WSL e IMUNES a confronto | 1,5 h | completo |
| 09 | [Lettura guidata della codebase](09-codebase.md) | scheda per ogni modulo e funzione | 2 h | completo |
| 10 | [Prova generale e orale](10-orale.md) | apertura, demo narrata, tre passaggi da spiegare a voce, versione con le figure, domande di approfondimento | 2–3 sedute | completo |

---

## Percorso principale e rami

Il **tronco** è la sequenza dei capitoli: ognuno usa solo concetti introdotti nei precedenti. I **rami** sono approfondimenti facoltativi che si aprono man mano; nessun capitolo del tronco li richiede.

1. **00 Fondamenti di reti** → saper leggere un indirizzo, una maschera e il viaggio di un ping.
   - Ramo *progettazione di sottoreti* (FLSM e VLSM): [M2 UD2 L4 — Progetto di inter-reti](../../../M2_Protocolli_rete_TCP_IP/UD2/L4%20-%20Progetto%20di%20inter-reti.md). Utile per l'esame scritto, non per il progetto.
2. **01 Protocolli e sistema** → sapere che cosa trasporta ogni protocollo e che cosa fa il kernel.
   - Ramo *routing oltre RIP* (OSPF e BGP): [M2 UD7 L3 — Da RIP a OSPF](../../../M2_Protocolli_rete_TCP_IP/UD7/L3%20-%20Da%20RIP%20a%20OSPF.md) e seguenti. Serve se il docente chiede perché RIP e non OSPF.
   - Ramo *sistemi operativi*: [SO1 M3 UD1 L1 — Concetto di processo](../../../../2_Sistemi%20Operativi%201/M3_Gestione_Processore/UD1/L1%20-%20Concetto%20di%20processo.md) e [SO1 M2 UD1 L4 — Interfacce dei sistemi operativi](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L4%20-%20Interfacce%20dei%20Sistemi%20Operativi.md) per processi, trap e system call.
3. **02 C per le reti** → saper leggere sulla carta il C di crouter.
   - Ramo *socket TCP e UDP del corso*: [M4 UD1 — Interfaccia di programmazione di TCP/IP](../../../M4_Tecniche_programmazione_distribuita/UD1/L1%20-%20Interfaccia%20di%20programmazione%20di%20TCP%20IP.md) e lezioni successive, per confrontare i socket «normali» con `AF_PACKET`.
4. **03 Esercizi sui byte** → saper trovare un campo in un buffer e seguirne il valore.
5. **04 Laboratorio** → saper avviare da solo la demo su WSL.
   - Ramo *IMUNES nella VM VirtualBox*: la stessa topologia nell'emulatore del corso, collaudata il 7/12/2026 ([`imunes/README.md`](../imunes/README.md)).
6. **05 → 06 → 07** → saper seguire il codice dall'avvio all'inoltro e all'aggiornamento RIP.
7. **08 Demo e guasto** → saper raccontare il cambio di percorso con le misure reali.
8. **09 Codebase** e **10 Orale** → saper rispondere su ogni modulo e reggere la prova generale.

---

## Grafo dei prerequisiti

Ogni riga è un concetto. La colonna **Richiede** elenca i concetti da conoscere prima, con il loro codice; la colonna **Dove** porta alla sezione che lo introduce. Leggendo le tabelle dall'alto verso il basso non si incontra mai un concetto che richiede qualcosa non ancora visto.

### Fondamenti (capitolo 00)

| Codice | Concetto | Richiede | Dove |
|---|---|---|---|
| F1 | collegamento, mezzo trasmissivo, segnale | — | [Che cosa vuol dire collegare](00-fondamenti-reti.md#%2A%2A1.1.%20Che%20cosa%20vuol%20dire%20collegare%2A%2A) |
| F2 | bit, bit rate, protocollo | F1 | [Dal segnale al bit](00-fondamenti-reti.md#%2A%2A1.2.%20Dal%20segnale%20al%20bit%2A%2A), [Le regole comuni](00-fondamenti-reti.md#%2A%2A1.3.%20Le%20regole%20comuni,%20cioè%20i%20protocolli%2A%2A) |
| F3 | byte, binario e decimale | F2 | [Bit, byte e numeri binari](00-fondamenti-reti.md#%2A%2A2.%20Bit,%20byte%20e%20numeri%20binari%2A%2A) |
| F4 | esadecimale | F3 | [L'esadecimale](00-fondamenti-reti.md#%2A%2A2.5.%20L'esadecimale,%20una%20scrittura%20compatta%20del%20binario%2A%2A) |
| F5 | rete locale ed Ethernet | F2 | [Che cos'è una rete locale](00-fondamenti-reti.md#%2A%2A3.1.%20Che%20cos'è%20una%20rete%20locale%2A%2A) |
| F6 | frame ed EtherType | F3, F5 | [Il frame](00-fondamenti-reti.md#%2A%2A3.2.%20Il%20frame,%20la%20busta%20di%20livello%202%2A%2A) |
| F7 | indirizzo MAC, broadcast | F4, F6 | [L'indirizzo MAC](00-fondamenti-reti.md#%2A%2A3.3.%20L'indirizzo%20MAC%2A%2A) |
| F8 | switch e dominio di broadcast | F7 | [Lo switch](00-fondamenti-reti.md#%2A%2A3.5.%20Lo%20switch%2A%2A), [Dove finisce una LAN](00-fondamenti-reti.md#%2A%2A3.6.%20Dove%20finisce%20una%20LAN%2A%2A) |
| F9 | indirizzo IPv4 e ottetti | F3, F8 | [Leggere un indirizzo IPv4](00-fondamenti-reti.md#%2A%2A4.2.%20Leggere%20un%20indirizzo%20IPv4%2A%2A) |
| F10 | rete e host, indirizzi privati e riservati | F9 | [Rete e host](00-fondamenti-reti.md#%2A%2A4.3.%20Rete%20e%20host,%20la%20prima%20intuizione%2A%2A), [Classi e indirizzi speciali](00-fondamenti-reti.md#%2A%2A4.4.%20Classi,%20indirizzi%20privati%20e%20indirizzi%20speciali%2A%2A) |
| F11 | prefisso, CIDR e maschera | F3, F10 | [Prefisso e notazione CIDR](00-fondamenti-reti.md#%2A%2A5.1.%20Prefisso%20e%20notazione%20CIDR%2A%2A), [La maschera](00-fondamenti-reti.md#%2A%2A5.2.%20La%20maschera%2A%2A) |
| F12 | AND bit a bit e indirizzo di rete | F11 | [L'AND bit a bit](00-fondamenti-reti.md#%2A%2A5.3.%20L'AND%20bit%20a%20bit%2A%2A), esempi [/24](00-fondamenti-reti.md#%2A%2A5.4.%20Esempio%20svolto%20con%20una%20%2F24%2A%2A) e [/30](00-fondamenti-reti.md#%2A%2A5.5.%20Esempio%20svolto%20con%20una%20%2F30%2A%2A) |
| F13 | stessa sottorete o no | F12 | [Il procedimento generale](00-fondamenti-reti.md#%2A%2A5.6.%20Stessa%20sottorete%20o%20no,%20il%20procedimento%20generale%2A%2A) |
| F14 | consegna diretta e indiretta | F8, F13 | [Consegna diretta e indiretta](00-fondamenti-reti.md#%2A%2A6.1.%20Consegna%20diretta%20e%20indiretta%2A%2A) |
| F15 | router e default gateway | F14 | [Il router e il default gateway](00-fondamenti-reti.md#%2A%2A6.2.%20Il%20router%20e%20il%20default%20gateway%2A%2A) |
| F16 | tabella di routing, prima intuizione | F15 | [La tabella di routing](00-fondamenti-reti.md#%2A%2A6.3.%20La%20tabella%20di%20routing,%20prima%20intuizione%2A%2A) |
| F17 | next hop | F16 | [Il next hop](00-fondamenti-reti.md#%2A%2A6.4.%20Il%20next%20hop%2A%2A) |
| F18 | ARP, intuizione | F7, F17 | [Dal next hop al MAC](00-fondamenti-reti.md#%2A%2A6.5.%20Dal%20next%20hop%20al%20MAC,%20ARP%20in%20breve%2A%2A) |
| F19 | TTL e checksum, intuizione | F9 | [Tappa 3](00-fondamenti-reti.md#%2A%2A7.4.%20Tappa%203,%20il%20frame%20sul%20cavo%20pc1–R1%2A%2A) |
| F20 | il viaggio di un pacchetto, che cosa cambia a ogni router | F14–F19 | [Il viaggio di un ping](00-fondamenti-reti.md#%2A%2A7.%20Il%20viaggio%20di%20un%20ping%20da%20pc1%20a%20pc2%2A%2A), [Che cosa cambia e che cosa resta](00-fondamenti-reti.md#%2A%2A7.9.%20Che%20cosa%20cambia%20e%20che%20cosa%20resta%2A%2A) |

### Protocolli e sistema (capitolo 01)

| Codice | Concetto | Richiede | Dove |
|---|---|---|---|
| P1 | livelli, ISO/OSI e TCP/IP | F20 | [Perché la rete si organizza a livelli](01-protocolli-e-sistema.md#%2A%2A1.%20Perché%20la%20rete%20si%20organizza%20a%20livelli%2A%2A) |
| P2 | incapsulamento | P1 | [L'incapsulamento](01-protocolli-e-sistema.md#%2A%2A2.%20L'incapsulamento,%20un%20messaggio%20che%20cambia%20forma%2A%2A) |
| P3 | Ethernet II nel dettaglio | P2, F6 | [Ethernet nel dettaglio](01-protocolli-e-sistema.md#%2A%2A3.%20Ethernet%20nel%20dettaglio%2A%2A) |
| P4 | header IPv4 | P2, F9 | [L'header IPv4 campo per campo](01-protocolli-e-sistema.md#%2A%2A4.2.%20L'header%20IPv4%20campo%20per%20campo%2A%2A) |
| P5 | TTL | P4 | [Il TTL](01-protocolli-e-sistema.md#%2A%2A4.3.%20Il%20TTL%2A%2A) |
| P6 | checksum Internet | F4, P4 | [Il checksum Internet](01-protocolli-e-sistema.md#%2A%2A4.4.%20Il%20checksum%20Internet%2A%2A) |
| P7 | ARP, messaggi e cache | F18, P3 | [ARP nel dettaglio](01-protocolli-e-sistema.md#%2A%2A5.%20ARP%20nel%20dettaglio%2A%2A) |
| P8 | ICMP, ping e traceroute | P4, P5 | [ICMP, ping e traceroute](01-protocolli-e-sistema.md#%2A%2A6.%20ICMP,%20ping%20e%20traceroute%2A%2A), [Come funziona traceroute](01-protocolli-e-sistema.md#%2A%2A6.4.%20Come%20funziona%20traceroute%2A%2A) |
| P9 | UDP e porte | P4 | [UDP e le porte](01-protocolli-e-sistema.md#%2A%2A7.%20UDP%20e%20le%20porte%2A%2A), [Perché RIPv2 usa UDP](01-protocolli-e-sistema.md#%2A%2A7.3.%20Perché%20RIPv2%20usa%20UDP%2A%2A) |
| P10 | TCP | P9 | [TCP](01-protocolli-e-sistema.md#%2A%2A8.%20TCP,%20quando%20serve%20affidabilità%2A%2A), [TCP nel progetto, solo traffico inoltrato](01-protocolli-e-sistema.md#%2A%2A8.2.%20TCP%20nel%20progetto,%20solo%20traffico%20inoltrato%2A%2A) |
| P11 | multicast | F7, P9 | [Multicast](01-protocolli-e-sistema.md#%2A%2A9.%20Multicast,%20un%20messaggio%20per%20un%20gruppo%2A%2A) |
| P12 | longest prefix match | F13, F16 | [Longest prefix match](01-protocolli-e-sistema.md#%2A%2A10.2.%20Longest%20prefix%20match%2A%2A) |
| P13 | rotte connesse, statiche e dinamiche | P12 | [Rotte connesse, statiche e dinamiche](01-protocolli-e-sistema.md#%2A%2A10.3.%20Rotte%20connesse,%20statiche%20e%20dinamiche%2A%2A) |
| P14 | distance vector, metrica, conteggio all'infinito | P13 | [Il routing distance vector](01-protocolli-e-sistema.md#%2A%2A11.%20Il%20routing%20dinamico%20distance%20vector%2A%2A), [Il conteggio all'infinito](01-protocolli-e-sistema.md#%2A%2A11.4.%20Il%20conteggio%20all'infinito%2A%2A) |
| P15 | split horizon e poisoned reverse | P14 | [Split horizon e poisoned reverse](01-protocolli-e-sistema.md#%2A%2A11.5.%20Split%20horizon%20e%20poisoned%20reverse%2A%2A); nel codice: [capitolo 07](07-rip-e-frr.md#%2A%2A6.%20Perch%C3%A9%20si%20usa%20il%20poisoned%20reverse%2A%2A) |
| P16 | RIP e RIPv2 | P9, P11, P14 | [RIP e RIPv2](01-protocolli-e-sistema.md#%2A%2A12.%20RIP%20e%20RIPv2%2A%2A), [I tempi di RIP](01-protocolli-e-sistema.md#%2A%2A12.3.%20I%20tempi%20di%20RIP%2A%2A) |
| P17 | FRRouting e il suo ruolo nella topologia | P16 | [FRRouting e il suo ruolo](01-protocolli-e-sistema.md#%2A%2A13.%20FRRouting%20e%20il%20suo%20ruolo%20nel%20laboratorio%2A%2A) |
| S1 | processo e memoria di un processo | — | [Programma e processo](01-protocolli-e-sistema.md#%2A%2A14.1.%20Programma%20e%20processo%2A%2A), [La memoria di un processo](01-protocolli-e-sistema.md#%2A%2A14.2.%20La%20memoria%20di%20un%20processo%2A%2A) |
| S2 | kernel, userspace e system call | S1 | [Kernel e userspace](01-protocolli-e-sistema.md#%2A%2A14.3.%20Kernel%20e%20userspace%2A%2A), [Le chiamate di sistema](01-protocolli-e-sistema.md#%2A%2A14.4.%20Le%20chiamate%20di%20sistema%2A%2A) |
| S3 | file descriptor e socket | S2 | [File descriptor e socket](01-protocolli-e-sistema.md#%2A%2A14.5.%20File%20descriptor%20e%20socket%2A%2A) |
| S4 | router in userspace, che cosa resta al kernel | P3, S3 | [Che cosa significa un router in userspace](01-protocolli-e-sistema.md#%2A%2A14.6.%20Che%20cosa%20significa%20un%20router%20in%20userspace%2A%2A) |

### C per le reti ed esercizi (capitoli 02 e 03)

| Codice | Concetto | Richiede | Dove |
|---|---|---|---|
| C1 | tipi interi a larghezza fissa | F3 | [Interi a larghezza fissa e bool](02-c-per-reti.md#%2A%2A2.%20Tipi%20interi%20a%20larghezza%20fissa%2A%2A) |
| C2 | buffer, puntatori e lunghezze | C1 | [Buffer e puntatori](02-c-per-reti.md#%2A%2A4.%20Puntatori%2C%20buffer%20e%20lunghezze%2A%2A) |
| C3 | struct sovrapposta ai byte | C2, P4 | [Sovrapporre una struct ai byte](02-c-per-reti.md#%2A%2A5.%20Strutture%20sovrapposte%20ai%20byte%2A%2A) |
| C4 | padding, allineamento, `packed` | C3 | [Allineamento, padding e packed](02-c-per-reti.md#%2A%2A6.%20Padding%2C%20allineamento%20e%20cautele%2A%2A) |
| C5 | byte order | C1, F4 | [Byte order](02-c-per-reti.md#%2A%2A7.%20Byte%20order%20e%20le%20funzioni%20di%20conversione%2A%2A) |
| C6 | `htons`, `ntohs`, `htonl`, `ntohl` | C5 | [htons, ntohs, htonl, ntohl](02-c-per-reti.md#%2A%2A7.3.%20Le%20quattro%20funzioni%2C%20scheda%20di%20riferimento%2A%2A) |
| C7 | operatori bit a bit in C | C1, F12 | [Operatori bit a bit](02-c-per-reti.md#%2A%2A8.%20Operatori%20bit%20a%20bit%2A%2A) |
| C8 | socket `AF_PACKET`, `ioctl`, `bind`, `recvfrom`, `send` | C2, P3, S3 | [Socket AF_PACKET e SOCK_RAW](02-c-per-reti.md#%2A%2A14.%20Creare%20e%20configurare%20le%20socket%2A%2A) |
| C9 | attesa degli eventi con `select` | S3 | [select](02-c-per-reti.md#%2A%2A16.%20Attendere%20gli%20eventi%20con%20select%2A%2A) |
| E1 | trovare i byte di un campo, seguire un valore fino al risultato | C3–C6 | [Esercizi sui byte](03-esercizi-byte.md) |

### Laboratorio (capitolo 04)

| Codice | Concetto | Richiede | Dove |
|---|---|---|---|
| L1 | host e guest, macchina virtuale, WSL2 | S2 | [Che cos'è WSL2](04-laboratorio.md#%2A%2A2.3.%20WSL2%2C%20una%20macchina%20virtuale%20leggera%20dentro%20Windows%2A%2A) |
| L2 | PowerShell e bash, percorsi Windows e Linux | L1 | [Due terminali diversi](04-laboratorio.md#%2A%2A4.%20Le%20shell%2C%20PowerShell%20e%20bash%2A%2A), [Percorsi](04-laboratorio.md#%2A%2A5.%20Percorsi%20Windows%20e%20percorsi%20Linux%2A%2A) |
| L3 | compilare con `gcc` e `make` | L2 | [Compilare](04-laboratorio.md#%2A%2A6.%20Compilare%20con%20gcc%20e%20make%2A%2A) |
| L4 | processi, PID e segnali in pratica | S1, L2 | [Processi, PID e segnali](04-laboratorio.md#%2A%2A7.%20Processi%20e%20privilegi%20in%20pratica%2A%2A) |
| L5 | permessi e root | L2 | [Permessi e root](04-laboratorio.md#%2A%2A7.%20Processi%20e%20privilegi%20in%20pratica%2A%2A) |
| L6 | network namespace e `veth` | F8, L5 | [Network namespace e veth](04-laboratorio.md#%2A%2A8.%20Network%20namespace%20e%20veth%20in%20pratica%2A%2A) |
| L7 | FRR e IMUNES in pratica | P17, L6 | [FRRouting e IMUNES](04-laboratorio.md#%2A%2A9.%20FRRouting%20nel%20laboratorio%20WSL%2A%2A) |
| L8 | la demo passo per passo | L6, L7 | [La demo passo per passo](04-laboratorio.md#%2A%2A10.%20La%20demo%20su%20WSL%20passo%20per%20passo%2A%2A) |

### Il progetto (capitoli 05–10)

| Codice | Concetto | Richiede | Dove |
|---|---|---|---|
| R1 | avvio e configurazione | L8 | [La mappa delle chiamate all'avvio](05-avvio-e-frame.md#%2A%2A1.2.%20La%20mappa%20delle%20chiamate%20all%27avvio%2A%2A), [Il file di configurazione](05-avvio-e-frame.md#%2A%2A3.%20config_load%2C%20dal%20file%20di%20testo%20allo%20stato%2A%2A) |
| R2 | apertura delle interfacce | C8, R1 | [netio_open](05-avvio-e-frame.md#%2A%2A4.%20netio_open%2C%20un%20socket%20per%20interfaccia%2A%2A) |
| R3 | ciclo degli eventi | C9, R2 | [Il ciclo degli eventi](05-avvio-e-frame.md#%2A%2A7.%20Il%20ciclo%20degli%20eventi%2A%2A) |
| R4 | ricezione, validazione e smistamento | P3, R3 | [netio_recv](05-avvio-e-frame.md#%2A%2A8.%20netio_recv%2C%20che%20cosa%20arriva%20a%20crouter%2A%2A), [handle_frame](05-avvio-e-frame.md#%2A%2A9.%20handle_frame%2C%20lo%20smistamento%2A%2A) |
| R5 | RIB e longest prefix match nel codice | C7, P12 | [La tabella di routing](06-inoltro.md#La%20tabella%20di%20routing), [Longest prefix match](06-inoltro.md#Longest%20prefix%20match) |
| R6 | precedenza fra rotte | P13, R5 | [La distanza amministrativa](06-inoltro.md#La%20distanza%20amministrativa%20—%20dove%20agisce%20davvero) |
| R7 | `forward_ip` e scelta del next hop | R4, R5 | [Il percorso di forward_ip](06-inoltro.md#Il%20percorso%20di%20forward_ip), [Scelta del next hop](06-inoltro.md#Scelta%20del%20next%20hop) |
| R8 | TTL e checksum incrementale | C5, P5, P6 | [TTL e checksum incrementale](06-inoltro.md#TTL%20e%20checksum%20incrementale) |
| R9 | riscrittura dei MAC | R7 | [La riscrittura dei MAC](06-inoltro.md#La%20riscrittura%20dei%20MAC) |
| R10 | cache e coda ARP | P7, R7 | [ARP, dal next hop al MAC](06-inoltro.md#ARP%20—%20dal%20next%20hop%20al%20MAC) |
| R11 | ICMP generati da crouter | P8, R7 | [I messaggi ICMP](06-inoltro.md#I%20messaggi%20ICMP) |
| R12 | formato dei messaggi RIPv2 | C6, P16 | [Il formato dei messaggi](07-rip-e-frr.md#%2A%2A2.%20Il%20formato%20dei%20messaggi%2C%20byte%20per%20byte%2A%2A) |
| R13 | da un annuncio alla tabella | R5, R12 | [Da un annuncio alla tabella](07-rip-e-frr.md#%2A%2A5.%20Da%20una%20voce%20alla%20tabella%2A%2A) |
| R14 | poisoned reverse nel codice | P15, R13 | [Split horizon e poisoned reverse](07-rip-e-frr.md#%2A%2A6.%20Perch%C3%A9%20si%20usa%20il%20poisoned%20reverse%2A%2A) |
| R15 | annunci e timer | R13 | [Annunci periodici e triggered](07-rip-e-frr.md#%2A%2A7.%20I%20tempi%20di%20RIP%20nel%20codice%2A%2A), [I timer](07-rip-e-frr.md#%2A%2A7.%20I%20tempi%20di%20RIP%20nel%20codice%2A%2A) |
| R16 | percorsi a costo uguale e `offset-list` | R13 | [Percorsi a costo uguale](07-rip-e-frr.md#%2A%2A8.%20Percorsi%20a%20costo%20uguale%20e%20offset-list%20di%20R4%2A%2A) |
| R17 | guasto e ripresa, misure | R15, R16 | [Demo e misure](08-demo-e-guasto.md) |
| R18 | lettura modulo per modulo | R1–R17 | [Lettura guidata della codebase](09-codebase.md) |
| R19 | apertura, demo narrata e domande | R18 | [Prova generale e orale](10-orale.md) |

---

## Mappa delle fonti per capitolo

| Capitolo | Lezioni del corso da cui parte |
|---|---|
| 00 | [M1 UD1 L1 Segnali](../../../M1_Tecniche_comunicazione_digitale/UD1/L1%20-%20Segnali.md) §1, §9 · [M1 UD2 L3 Ethernet](../../../M1_Tecniche_comunicazione_digitale/UD2/L3%20-%20Introduzione%20a%20Ethernet.md) §1, §6 · [M1 UD2 L4 Frame](../../../M1_Tecniche_comunicazione_digitale/UD2/L4%20-%20Ethernet%20–%20Frame%20e%20CSMA-CD.md) §1–§7 · [M1 UD2 L6 Switched Ethernet](../../../M1_Tecniche_comunicazione_digitale/UD2/L6%20-%20Switched%20Ethernet.md) §2, §4 · [M1 UD3 L1 ISO/OSI](../../../M1_Tecniche_comunicazione_digitale/UD3/L1%20-%20Data%20Link%20e%20Modello%20ISO%20OSI.md) §4 · [M1 UD4 L10 Router](../../../M1_Tecniche_comunicazione_digitale/UD4/L10%20-%20I%20router.md) §2–§5 · [M2 UD1 L2](../../../M2_Protocolli_rete_TCP_IP/UD1/L2%20-%20Protocolli%20del%20livello%20di%20rete.md) §4–§8 · [M2 UD2 L1 IP](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md) §1.4–§1.11 · [M2 UD2 L2](../../../M2_Protocolli_rete_TCP_IP/UD2/L2%20-%20Introduzione%20alla%20configurazione%20IP.md) §6 · [M2 UD2 L3 Complementi di IP](../../../M2_Protocolli_rete_TCP_IP/UD2/L3%20-%20Complementi%20di%20IP.md) §1–§5 · [M2 UD3 L1 Instradamento](../../../M2_Protocolli_rete_TCP_IP/UD3/L1%20-%20Introduzione%20all’instradamento%20IP.md) §1–§7 · recap [01](../../../M6_Recaps/RECAP_01_M1_Fisico_DataLink.md) e [02](../../../M6_Recaps/RECAP_02_M2_IP_routing_ARP_DHCP.md) |
| 01 | [M1 UD3 L1](../../../M1_Tecniche_comunicazione_digitale/UD3/L1%20-%20Data%20Link%20e%20Modello%20ISO%20OSI.md) e [L2](../../../M1_Tecniche_comunicazione_digitale/UD3/L2%20-%20Il%20modello%20OSI%20semplificato.md) · [M2 UD1 L1](../../../M2_Protocolli_rete_TCP_IP/UD1/L1%20-%20Introduzione%20al%20livello%20di%20rete.md) · [M2 UD2 L1](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md) §1.1–§1.3 · [M2 UD3 L2 ICMP](../../../M2_Protocolli_rete_TCP_IP/UD3/L2%20-%20ICMP%20%28Internet%20Control%20Message%20Protocol%29.md) · [M2 UD3 L3 ARP](../../../M2_Protocolli_rete_TCP_IP/UD3/L3%20-%20Address%20Resolution%20Protocol%20%28ARP%29.md) · [M2 UD6 L1 UDP](../../../M2_Protocolli_rete_TCP_IP/UD6/L1%20-%20User%20Datagram%20Protocol%20%28UDP%29.md) e [L2](../../../M2_Protocolli_rete_TCP_IP/UD6/L2%20-%20UDP%20e%20TCP%20a%20confronto.md) · [M2 UD7 L1](../../../M2_Protocolli_rete_TCP_IP/UD7/L1%20-%20Richiami%20di%20instradamento%20statico.md), [L2](../../../M2_Protocolli_rete_TCP_IP/UD7/L2%20-%20Instradamento%20intradominio.md), [L3](../../../M2_Protocolli_rete_TCP_IP/UD7/L3%20-%20Da%20RIP%20a%20OSPF.md) · recap [03](../../../M6_Recaps/RECAP_03_M2_TCP_UDP.md) e [04](../../../M6_Recaps/RECAP_04_Routing_dinamico_IPv6_IPsec.md) · Sistemi Operativi: [SO1 M2 UD1 L1](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L1%20-%20Funzioni%20di%20un%20sistema%20operativo.md), [L2](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L2%20-%20Architetture%20dei%20sistemi%20operativi.md) §2, §12, [L4](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L4%20-%20Interfacce%20dei%20Sistemi%20Operativi.md) §5–§7 · [SO1 M3 UD1 L1](../../../../2_Sistemi%20Operativi%201/M3_Gestione_Processore/UD1/L1%20-%20Concetto%20di%20processo.md) §3–§4 · [SO1 M3 UD4 L7](../../../../2_Sistemi%20Operativi%201/M3_Gestione_Processore/UD4/L7%20-%20Comunicazione%20con%20socket.md) · [SO2 M1 UD3 L1](../../../../3_Sistemi%20Operativi%202/M1_Gestione_memoria_centrale/UD3/L1%20-%20Concetti%20e%20tecniche%20fondamentali%20della%20memoria%20virtuale.md) |
| 02 | [M4 UD1 L1](../../../M4_Tecniche_programmazione_distribuita/UD1/L1%20-%20Interfaccia%20di%20programmazione%20di%20TCP%20IP.md), [L2](../../../M4_Tecniche_programmazione_distribuita/UD1/L2%20-%20Creazione%20di%20un%20socket.md), [L4](../../../M4_Tecniche_programmazione_distribuita/UD1/L4%20-%20Funzioni%20di%20comunicazione%20via%20socket.md), [L5](../../../M4_Tecniche_programmazione_distribuita/UD1/L5/L5%20-%20Codifica%20degli%20indirizzi.md), [L6 Select](../../../M4_Tecniche_programmazione_distribuita/UD1/L6/L6%20-%20Select.md) · sorgenti `src/` e pagine di manuale Linux |
| 03 | catture in [`relazione/cattura/`](../relazione/cattura/run1/02_pacchetto.txt) e sorgenti `src/parse.c`, `src/common.h` |
| 04 | [SO1 M2 UD1 L2](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L2%20-%20Architetture%20dei%20sistemi%20operativi.md) §8 (macchine virtuali) · [SO1 M2 UD1 L4](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L4%20-%20Interfacce%20dei%20Sistemi%20Operativi.md) §3 (shell) · script `test/`, [`imunes/README.md`](../imunes/README.md) |
| 05–09 | sorgenti, configurazioni e catture del progetto; per RIP anche [M2 UD7 L2](../../../M2_Protocolli_rete_TCP_IP/UD7/L2%20-%20Instradamento%20intradominio.md) e [L3](../../../M2_Protocolli_rete_TCP_IP/UD7/L3%20-%20Da%20RIP%20a%20OSPF.md) |
| 10 | tutta la wiki e la [relazione](../relazione/relazione.md) |

---

## Piano di studio in sette giorni

Ogni giorno ha un obiettivo **verificabile**: alla fine della giornata devi saper fare la cosa indicata senza appunti. Se non ci riesci, il giorno dopo riparti da lì prima di andare avanti. Il piano assume tre o quattro ore al giorno; l'ultimo giorno è dedicato alla prova generale.

| Giorno | Che cosa studiare | Obiettivo verificabile |
|---|---|---|
| 1 (lun 7 o mar 8) | [00](00-fondamenti-reti.md), sezioni 1–4, esercizi 2.1 e 3.1 | converti a mente `10.0.14.2` in binario; spieghi che cosa sono frame, MAC e switch e perché serve l'IP |
| 2 | [00](00-fondamenti-reti.md), sezioni 5–8, tutte le domande finali | calcoli rete, broadcast e host di `10.0.34.2/30` su un foglio; racconti il viaggio del ping con la tabella «che cosa cambia» |
| 3 | [01](01-protocolli-e-sistema.md) per intero | dici a voce, per Ethernet, IPv4, ARP, ICMP, UDP e TCP, che problema risolvono e dove compaiono nella demo; spieghi che cosa fa il kernel per crouter |
| 4 | [02](02-c-per-reti.md) e capitolo 03 | dato `4500 0054 f89e 4000 4001 2843 …`, trovi a mano TTL, protocollo e lunghezza e scrivi la riga C che legge `tot_len` |
| 5 | [04](04-laboratorio.md) con il laboratorio aperto, poi [05](05-avvio-e-frame.md) | avvii da solo la demo su WSL o su Lima, mostri la RIB con `SIGUSR1` e indichi in `main.c` dove nasce ogni riga del log di avvio |
| 6 | [06](06-inoltro.md), [07](07-rip-e-frr.md) e il guasto | segui su `forward.c` il ping dalla ricezione alla trasmissione; spieghi su `ripd.c` come la rotta via R2 entra nella tabella e perché R4 subentra |
| 7 (dom 13) | [09](09-codebase.md) e [10](10-orale.md), due prove generali cronometrate | apertura in 90 secondi, demo narrata in 5 minuti, i tre passaggi A, B e C a voce con i file aperti |

Lunedì mattina: solo la checklist del [capitolo 10](10-orale.md#%2A%2A8.%20Che%20cosa%20avere%20pronto%20lunedì%20mattina%2A%2A) e un'ultima esecuzione della demo.

---

## Percorso essenziale per l'orale

Se il tempo stringe, queste sono le sezioni da non saltare, nell'ordine:

1. **Il viaggio del pacchetto**: [00 §5](00-fondamenti-reti.md#%2A%2A5.%20Le%20sottoreti,%20prefisso%20e%20maschera%2A%2A), [00 §6](00-fondamenti-reti.md#%2A%2A6.%20Consegna%20diretta,%20gateway%20e%20next%20hop%2A%2A), [00 §7](00-fondamenti-reti.md#%2A%2A7.%20Il%20viaggio%20di%20un%20ping%20da%20pc1%20a%20pc2%2A%2A).
2. **Il minimo di C**: [Byte order](02-c-per-reti.md#%2A%2A7.%20Byte%20order%20e%20le%20funzioni%20di%20conversione%2A%2A), [htons e ntohs](02-c-per-reti.md#%2A%2A7.3.%20Le%20quattro%20funzioni%2C%20scheda%20di%20riferimento%2A%2A), [Socket AF_PACKET](02-c-per-reti.md#%2A%2A14.%20Creare%20e%20configurare%20le%20socket%2A%2A), [select](02-c-per-reti.md#%2A%2A16.%20Attendere%20gli%20eventi%20con%20select%2A%2A).
3. **Avviare la demo**: [GUI IMUNES su Mac e Windows](04-laboratorio.md#%2A%2A15.8.%20Interfaccia%20grafica%20IMUNES%20sui%20due%20portatili%2A%2A), [avvio rapido su Mac](04-laboratorio.md#%2A%2A15.3.%20Avvio%20della%20VM%20gi%C3%A0%20preparata%2A%2A), [Network namespace e veth](04-laboratorio.md#%2A%2A8.%20Network%20namespace%20e%20veth%20in%20pratica%2A%2A), [preparazione del laboratorio](10-orale.md#%2A%2A2.%20Preparazione%20del%20laboratorio%20%28prima%20che%20entri%20il%20docente%29%2A%2A).
4. **Avvio e smistamento**: [La mappa delle chiamate](05-avvio-e-frame.md#%2A%2A1.2.%20La%20mappa%20delle%20chiamate%20all%27avvio%2A%2A), [Il ciclo degli eventi](05-avvio-e-frame.md#%2A%2A7.%20Il%20ciclo%20degli%20eventi%2A%2A), [handle_frame](05-avvio-e-frame.md#%2A%2A9.%20handle_frame%2C%20lo%20smistamento%2A%2A).
5. **L'inoltro**: [Longest prefix match](06-inoltro.md#Longest%20prefix%20match), [La distanza amministrativa](06-inoltro.md#La%20distanza%20amministrativa%20—%20dove%20agisce%20davvero), [Il percorso di forward_ip](06-inoltro.md#Il%20percorso%20di%20forward_ip), [TTL e checksum](06-inoltro.md#TTL%20e%20checksum%20incrementale), [la cache ARP vuota](06-inoltro.md#Esempio%20con%20la%20cache%20inizialmente%20vuota%20%28reale%29).
6. **RIP**: [L'idea distance vector](07-rip-e-frr.md#%2A%2A1.%20Da%20dove%20partiamo%2C%20i%20richiami%20dal%20capitolo%2001%2A%2A), [Da un annuncio alla tabella](07-rip-e-frr.md#%2A%2A5.%20Da%20una%20voce%20alla%20tabella%2A%2A), [Poisoned reverse](07-rip-e-frr.md#%2A%2A6.%20Perch%C3%A9%20si%20usa%20il%20poisoned%20reverse%2A%2A), [I timer](07-rip-e-frr.md#%2A%2A7.%20I%20tempi%20di%20RIP%20nel%20codice%2A%2A), [Percorsi a costo uguale](07-rip-e-frr.md#%2A%2A8.%20Percorsi%20a%20costo%20uguale%20e%20offset-list%20di%20R4%2A%2A).
7. **Orale**: [apertura](10-orale.md#%2A%2A1.%20Apertura%20%2860–90%20secondi%29%2A%2A), [demo narrata](10-orale.md#%2A%2A3.%20La%20demo%20narrata%20%285%20minuti%29%2A%2A), [i tre passaggi](10-orale.md#%2A%2A4.%20I%20tre%20passaggi%20da%20spiegare%20a%20voce%2A%2A), [versione con le figure](10-orale.md#%2A%2A5.%20Versione%20con%20le%20figure%20%28se%20il%20laboratorio%20non%20parte%29%2A%2A), [domande](10-orale.md#%2A%2A6.%20Domande%20di%20approfondimento%2A%2A).

---

## Dal codice al capitolo

| Sorgente | Capitolo principale |
|---|---|
| [`main.c`](../src/main.c) | [05](05-avvio-e-frame.md), [09](09-codebase.md#%2A%2A12.%20main.c%20—%20l'orchestratore%2A%2A) |
| [`config.c`](../src/config.c) | [05](05-avvio-e-frame.md#%2A%2A3.%20config_load%2C%20dal%20file%20di%20testo%20allo%20stato%2A%2A) |
| [`netio.c`](../src/netio.c) | [02](02-c-per-reti.md#%2A%2A14.%20Creare%20e%20configurare%20le%20socket%2A%2A), [05](05-avvio-e-frame.md#%2A%2A4.%20netio_open%2C%20un%20socket%20per%20interfaccia%2A%2A) |
| [`common.h`](../src/common.h) | [02](02-c-per-reti.md#%2A%2A5.%20Strutture%20sovrapposte%20ai%20byte%2A%2A), [09](09-codebase.md#%2A%2A2.%20common.h%20—%20il%20vocabolario%20comune%2A%2A) |
| [`parse.c`](../src/parse.c) | [01](01-protocolli-e-sistema.md#%2A%2A4.4.%20Il%20checksum%20Internet%2A%2A), [06](06-inoltro.md#TTL%20e%20checksum%20incrementale) |
| [`rib.c`](../src/rib.c) | [06](06-inoltro.md#La%20tabella%20di%20routing) |
| [`forward.c`](../src/forward.c) | [06](06-inoltro.md#Il%20percorso%20di%20forward_ip) |
| [`arp.c`](../src/arp.c) | [06](06-inoltro.md#ARP%20—%20dal%20next%20hop%20al%20MAC) |
| [`icmp.c`](../src/icmp.c) | [06](06-inoltro.md#I%20messaggi%20ICMP) |
| [`ripd.c`](../src/ripd.c) | [07](07-rip-e-frr.md) |
| [`log.c`](../src/log.c) | [09](09-codebase.md#%2A%2A3.%20log.c%2Fh%20—%20i%20messaggi%20a%20schermo%2A%2A) |
| [`test/`](../test/topo.sh), [`Makefile`](../Makefile) | [04](04-laboratorio.md), [09](09-codebase.md#%2A%2A13.%20Il%20materiale%20intorno%20al%20codice%2A%2A) |

---

## Stato della ricostruzione

Il percorso comprende tutti i capitoli, dalle basi alla prova orale. Per le verifiche e il riepilogo della ricostruzione consulta lo [stato dei lavori](../note/STATO_LAVORI.md).
