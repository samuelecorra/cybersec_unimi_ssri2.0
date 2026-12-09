# R1-crouter in IMUNES e WSL

[Indice della wiki](README.md) · [Laboratorio](04-laboratorio.md) · [Avvio e ricezione dei frame](05-avvio-e-frame.md) · [Inoltro](06-inoltro.md)

## Leggere il disegno

| Collegamento | IPv4 lato R1 | Interfaccia R1 in IMUNES | Interfaccia R1 in WSL/Lima (namespace) | Altro capo |
|---|---|---|---|---|
| LAN di pc1 | `10.0.1.1/24` | `eth0` | `eth1` | pc1 `eth0`, `10.0.1.100/24` |
| R1–R2 | `10.0.12.1/30` | `eth1` | `eth2` | R2 `eth0`, `10.0.12.2/30` |
| R1–R4 | `10.0.14.1/30` | `eth2` | `eth3` | R4 `eth0`, `10.0.14.2/30` |

Il nome dell'interfaccia è locale al nodo e all'ambiente. Il collegamento R1–R2 mantiene la rete `10.0.12.0/30` e il broadcast `10.0.12.3` in entrambi. Nel disegno sotto ogni freccia indica un collegamento. Le etichette riportano i nomi **IMUNES** e gli IP logici di crouter.

```mermaid
flowchart TB
    PC1["pc1"] ---|"eth0 · 10.0.1.1/24"| R1["R1-crouter"]
    R1 ---|"eth1 · 10.0.12.1/30"| R2["R2"]
    R1 ---|"eth2 · 10.0.14.1/30"| R4["R4"]
    R2 --- R3["R3"]
    R4 --- R3
    R3 --- PC2["pc2"]
```

Il [file della topologia](../imunes/topo-v2.imn) dichiara `n1` come nodo `pc`, da cui l'icona del computer. Le tre porte del nodo partecipano ai link, con campi `ipv4_addrs` assenti. Il [file legacy](../imunes/topo.imn) esprime la stessa scelta. Il nodo ospita il processo, mentre la funzione di router emerge quando parte crouter. I nodi R2–R4 sono di tipo `router`, modello `frr`, e hanno gli indirizzi delle porte dichiarati nella topologia. La GUI mostra quegli indirizzi configurati, mentre gli IPv4 scritti in [`imunes/r1.conf`](../imunes/r1.conf) appartengono all'applicazione e restano fuori dal modello IP della GUI.

Il diagramma annotato qui sopra offre una vista didattica accanto alla topologia eseguibile. Impostare quegli IP nei campi di IMUNES servirebbe a configurarli anche nel kernel del nodo. Linux potrebbe rispondere ad ARP per gli stessi IP e consegnarsi localmente le richieste ICMP. Con forwarding e rotte di transito impostati potrebbe anche inoltrare traffico in parallelo. Una prova di ping perderebbe così la capacità di attribuire il risultato a crouter. Lasciare separate le configurazioni è una scelta di questo laboratorio. `AF_PACKET` in sé funziona anche su una scheda con IPv4 nel kernel.

## Dove sono IPv4, MAC e tabella delle rotte

1. [Il deploy IMUNES](../imunes/deploy_crouter.sh) copia il binario e il file di configurazione nel nodo R1. Al lancio `/crouter -c /r1.conf -v`, [`config_load`](../src/config.c) legge le righe `interface`. `inet_pton` converte l'IPv4 in ordine di rete. Il programma conserva IP, lunghezza del prefisso, maschera e flag RIP nella propria [`struct iface`](../src/common.h).
2. [`netio_open`](../src/netio.c) apre una socket Linux `AF_PACKET/SOCK_RAW` per porta. Chiede a Linux l'indice dell'interfaccia con `SIOCGIFINDEX` e il MAC con `SIOCGIFHWADDR`, poi salva entrambi e fa il bind sull'indice. I MAC sono già proprietà delle interfacce Ethernet virtuali. Nella demo a namespace [`test/topo.sh`](../test/topo.sh) li imposta deliberatamente. Nel file IMUNES non sono fissati e il valore da citare è quello letto dal nodo di quella sessione.
3. [`main`](../src/main.c) calcola il prefisso con `ip & mask` e installa le connesse nella [RIB privata](../src/rib.c). Anche le statiche e le rotte imparate da RIP finiscono lì. `ip route` mostra la tabella del kernel Linux. Il dump via `SIGUSR1` mostra la tabella di crouter. Analogamente, `ip neigh` mostra i vicini del kernel, mentre [`arp.c`](../src/arp.c) conserva una cache IP→MAC e una coda proprie.

## Cosa passa comunque dal kernel

Linux crea e gestisce le porte virtuali, riceve i frame e li espone alla socket a livello Ethernet. La socket riceve anche frame diretti al broadcast o al multicast e può chiedere la modalità promiscua per vedere il multicast RIP. Ricevere una copia su `AF_PACKET` lascia allo stack del kernel il suo normale percorso di ricezione. Il programma scarta le proprie trasmissioni segnalate come `PACKET_OUTGOING` e gli unicast per altri host segnalati come `PACKET_OTHERHOST`. In trasmissione `netio_send` chiama `send` sulla socket già legata alla porta. Il frame è composto da crouter, header Ethernet incluso.

Se pc1 cerca il gateway `10.0.1.1`, manda una richiesta ARP in broadcast. Il kernel del nodo R1 non possiede quell'IPv4 sulle porte del laboratorio. Con la configurazione della demo la risposta a quella richiesta arriva da `arp_input`, che risponde per l'IPv4 della porta di ingresso usando il suo MAC. Da quel momento pc1 può inviare un frame unicast al MAC di R1. La destinazione IPv4 può essere **pc2**, se R1 è il prossimo salto, oppure uno degli IP di **R1**, se R1 è la destinazione finale.

Nel primo caso `forward_ip` controlla il TTL, cerca la rotta a prefisso più lungo e aggiorna TTL e checksum quando inoltra. Sceglie il MAC sorgente della porta di uscita e risolve il MAC del next hop. L'inoltro passa dalla socket Ethernet, quindi la decisione di routing non dipende da `net.ipv4.ip_forward`. Con una destinazione locale, `ip_is_ours` confronta l'IPv4 con **tutte** le porte di crouter. Un Echo Request per `10.0.14.1` può quindi arrivare dalla LAN di pc1. `icmp_input` restituisce l'Echo Reply dall'interfaccia di ingresso, scambiando indirizzi e MAC del frame ricevuto. Un errore ICMP generato durante l'inoltro usa invece l'indirizzo della porta di ingresso come sorgente e il MAC del salto precedente come destinazione. UDP/520 ha un ramo dedicato a RIP. Il programma implementa solo i servizi locali descritti nel sorgente, quindi un ping verso un IP di R1 non implica la presenza di uno stack TCP generalista.

Su R2–R4, `ripd` scambia gli annunci e `zebra` installa le rotte nel kernel. Le porte numerate, ARP e l'inoltro del traffico sono gestiti dallo stack del nodo Linux. In WSL lo script configura `ip_forward=1` per questi tre nodi. In IMUNES il modello FRR e il setup dell'esperimento realizzano questa architettura. Il [README del laboratorio](../imunes/README.md) mostra come osservare la rotta RIP e la rotta di ritorno.

## Indirizzo di porta, loopback e identificativo

Un IPv4 come `10.0.12.1/30` rappresenta un punto raggiungibile su un collegamento. `R1-crouter` è il nome del nodo nel disegno. `n1` è il suo identificativo dentro il file IMUNES. Nessuno dei due è un IPv4. La topologia ha un loopback locale `127.0.0.1/8` per ciascun nodo, verificabile con `ip -br addr`. Quell'indirizzo si riferisce ogni volta al nodo stesso. Una loopback di gestione annunciata in rete, spesso con prefisso /32, sarebbe un'aggiunta separata. Il laboratorio non ne configura una. Un identificativo di protocollo, per esempio il router ID di OSPF, è ancora un altro concetto. Il RIP di questo progetto riconosce il vicino che annuncia la rotta dall'IP sorgente sul link.

## Controlli da mostrare all'orale

Con l'esperimento attivo, apri la console di R1 e confronta `cat /r1.conf`, `ip -br -4 addr`, `ip -br link` e `ip -4 route`. Il primo mostra gli IP applicativi; il secondo distingue il loopback dalle tre porte; il terzo mostra i MAC effettivi. Avvia crouter una sola volta e osserva le tre rotte connesse nel log. Dalla console di pc1 prova prima `ping -c 4 10.0.1.1` e poi `ping -c 4 10.0.4.100`. Il primo esercita ARP e consegna locale su R1; il secondo attraversa il piano dati e richiede anche il percorso di ritorno. Segui [la procedura IMUNES](../imunes/README.md) per i tre stati via R2, via R4 e di nuovo via R2.

Riferimenti di sistema: [Linux packet(7)](https://man7.org/linux/man-pages/man7/packet.7.html) e [Linux IP sysctl](https://docs.kernel.org/networking/ip-sysctl.html).
