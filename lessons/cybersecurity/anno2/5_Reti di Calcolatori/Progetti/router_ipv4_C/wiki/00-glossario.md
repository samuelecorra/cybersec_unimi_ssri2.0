# Glossario

Ogni voce ha una definizione breve e il punto della wiki in cui il concetto viene spiegato con calma. Le voci sono in ordine alfabetico. Gli esempi usano sempre la topologia della demo (vedi [lezione 2](02-ethernet-ipv4.md#la-topologia-della-demo)).

[← Indice](README.md)

---

### AF_PACKET
Famiglia di socket specifica di Linux che dà accesso ai **frame Ethernet completi**, header di livello 2 compreso. Vale `17` (costante definita tramite `<sys/socket.h>`). → [Lezione 3](03-c-per-reti.md#socket-af_packet-e-sock_raw), [`netio.c`](../src/netio.c)

### ARP
*Address Resolution Protocol* (RFC 826). Serve a scoprire il MAC che corrisponde a un indirizzo IP nella stessa LAN: «chi ha 10.0.1.100? Lo dica a 10.0.1.1». → [Lezione 2](02-ethernet-ipv4.md#arp-chi-ha-questo-ip), [Lezione 5](05-inoltro.md#arp-dal-next-hop-al-mac)

### Big-endian / little-endian
Ordine dei byte di un numero in memoria. **Big-endian** mette per primo il byte più significativo ed è l'ordine usato in rete. **Little-endian** mette per primo il meno significativo ed è l'ordine delle CPU x86. → [Lezione 3](03-c-per-reti.md#byte-order)

### Broadcast
Invio a tutti gli host di una LAN. Il MAC broadcast è `ff:ff:ff:ff:ff:ff`; un IP broadcast ha tutti i bit della parte host a 1 (per esempio `10.0.1.255` per `10.0.1.0/24`).

### Checksum Internet
Somma in complemento a uno, a parole di 16 bit, poi complementata (RFC 1071). Protegge l'header IPv4 e i messaggi ICMP, UDP e TCP. → [Lezione 2](02-ethernet-ipv4.md#checksum), [Lezione 5](05-inoltro.md#ttl-e-checksum-incrementale)

### CIDR / prefisso
Notazione `indirizzo/lunghezza`, per esempio `10.0.1.0/24`: i primi 24 bit identificano la rete. La **lunghezza del prefisso** è il numero di bit a 1 della maschera. → [Lezione 2](02-ethernet-ipv4.md#indirizzi-ip-subnet-e-prefissi)

### Control plane / data plane
Il **data plane** (piano dati) sposta i singoli pacchetti: ricezione, decisione, inoltro. Il **control plane** (piano di controllo) costruisce la tabella che il data plane consulta, per esempio con RIP. → [Lezione 4](04-avvio-e-frame.md)

### Distance vector
Famiglia di protocolli di routing in cui ogni router comunica ai vicini «so raggiungere X a distanza m». RIP è distance vector. → [Lezione 6](06-rip.md#lidea-distance-vector)

### Distanza amministrativa
Grado di fiducia in una fonte di rotte: connessa 0, statica 1, RIP 120 (valori in stile Cisco, in `rib.c`). In crouter la regola «connesse e statiche vincono su RIP» è applicata in `process_entry`. → [Lezione 5](05-inoltro.md#la-distanza-amministrativa-dove-agisce-davvero)

### EtherType
Campo a 16 bit dell'header Ethernet che dice cosa trasporta il frame: `0x0800` IPv4, `0x0806` ARP.

### File descriptor (fd)
Numero intero che il kernel assegna a un file o a un socket aperto. `select()` lavora su insiemi di fd. → [Lezione 3](03-c-per-reti.md#select)

### Frame
Unità di livello 2 (Ethernet): MAC destinazione, MAC sorgente, EtherType, dati. → [Lezione 2](02-ethernet-ipv4.md#il-frame-ethernet)

### FRRouting (FRR)
Suite open source di demoni di routing, erede di Quagga. Nella demo gira su R2, R3 e R4 (demoni `zebra` e `ripd`). → [Lezione 1](01-ambiente.md#frrouting-e-imunes)

### Gateway / default gateway
Router a cui un host manda i pacchetti diretti fuori dalla propria LAN. Per pc1 è `10.0.1.1`, cioè crouter.

### Garbage collection (RIP)
Fase in cui una rotta già invalidata (metrica 16) resta in tabella per 120 s, così che la sua «morte» venga annunciata, e poi viene cancellata. → [Lezione 6](06-rip.md#i-timer-180-e-120-secondi)

### ICMP
*Internet Control Message Protocol* (RFC 792). Messaggi di diagnostica e di errore: Echo Request/Reply (ping), Time Exceeded, Destination Unreachable. → [Lezione 5](05-inoltro.md#i-messaggi-icmp)

### IHL
*Internet Header Length*: lunghezza dell'header IPv4 in parole da 4 byte. `5` significa 20 byte.

### IMUNES
Emulatore di rete con interfaccia grafica usato nel corso. Il progetto ha un porting in `imunes/` (appendice della relazione). → [Lezione 1](01-ambiente.md#frrouting-e-imunes)

### LPM (Longest Prefix Match)
Regola di scelta della rotta: fra quelle che contengono la destinazione vince la **più specifica**, cioè quella con il prefisso più lungo. → [Lezione 5](05-inoltro.md#longest-prefix-match)

### MAC
Indirizzo di livello 2, 6 byte, per esempio `02:00:00:01:00:01`. Cambia a ogni hop. → [Lezione 2](02-ethernet-ipv4.md#il-frame-ethernet)

### Metrica (RIP)
Numero di hop verso una rete. 1 significa rete direttamente collegata; 16 significa infinito, cioè irraggiungibile. → [Lezione 6](06-rip.md#metrica-e-infinito)

### Multicast
Invio a un gruppo di host. RIPv2 usa il gruppo `224.0.0.9`, mappato sul MAC `01:00:5e:00:00:09`. → [Lezione 6](06-rip.md#il-formato-dei-messaggi)

### Network byte order
Big-endian: l'ordine in cui i campi multi-byte viaggiano in rete. Si converte con `htons`/`htonl` e `ntohs`/`ntohl`. → [Lezione 3](03-c-per-reti.md#htons-ntohs-htonl-ntohl)

### Network namespace
Copia isolata dello stack di rete di Linux, con interfacce, rotte e ARP propri. Ogni nodo della demo (pc1, r1, …) è un namespace. → [Lezione 1](01-ambiente.md#network-namespace-e-veth)

### Next hop
Il prossimo router (o l'host finale) a cui consegnare il pacchetto. Per una rotta connessa il next hop è la destinazione stessa. → [Lezione 5](05-inoltro.md#scelta-del-next-hop)

### Poisoned reverse
Variante dello split horizon: una rotta viene riannunciata **sull'interfaccia da cui esce** con metrica 16. → [Lezione 6](06-rip.md#split-horizon-e-poisoned-reverse)

### Promiscua (modalità)
Stato in cui l'interfaccia consegna anche i frame non destinati al suo MAC. → [Lezione 4](04-avvio-e-frame.md#netio_open-apertura-di-uninterfaccia)

### RIB
*Routing Information Base*: la tabella di routing di crouter (`tab[]` in `rib.c`). → [Lezione 5](05-inoltro.md#la-tabella-di-routing)

### RIP / RIPv2
*Routing Information Protocol*. La versione 2 (RFC 2453) aggiunge la subnet mask e il next hop. Viaggia su UDP porta 520. → [Lezione 6](06-rip.md)

### Rotta connessa / statica / appresa
**Connessa**: la rete di una propria interfaccia. **Statica**: scritta a mano in configurazione. **Appresa**: ricevuta da un protocollo come RIP. Nel dump della RIB compaiono come `C`, `S`, `R`. → [Lezione 5](05-inoltro.md#tre-origini-delle-rotte)

### select()
Chiamata di sistema che attende finché uno fra più file descriptor è pronto o scade un timeout. È il cuore dell'event loop di crouter. → [Lezione 3](03-c-per-reti.md#select), [Lezione 4](04-avvio-e-frame.md#il-ciclo-degli-eventi)

### SOCK_RAW
Tipo di socket che consegna i dati «grezzi», con gli header. Con `AF_PACKET` include l'header Ethernet. → [Lezione 3](03-c-per-reti.md#socket-af_packet-e-sock_raw)

### Split horizon
Regola anti-loop: non annunciare a un vicino le rotte che si usano passando proprio da lui. → [Lezione 6](06-rip.md#split-horizon-e-poisoned-reverse)

### Subnet mask (maschera)
32 bit con tanti 1 iniziali quanti la lunghezza del prefisso: `/24` corrisponde a `255.255.255.0`. → [Lezione 2](02-ethernet-ipv4.md#indirizzi-ip-subnet-e-prefissi)

### Triggered update
Annuncio RIP inviato subito dopo un cambiamento (in crouter fra 1 e 4 s), senza aspettare il periodico. → [Lezione 6](06-rip.md#annunci-periodici-e-triggered)

### TTL
*Time To Live*: contatore nell'header IPv4 che ogni router decrementa. Quando arriverebbe a 0 il pacchetto viene scartato e si invia un ICMP Time Exceeded. → [Lezione 2](02-ethernet-ipv4.md#ttl), [Lezione 5](05-inoltro.md#ttl-e-checksum-incrementale)

### veth
Coppia di interfacce virtuali collegate come i due capi di un cavo. → [Lezione 1](01-ambiente.md#network-namespace-e-veth)

### WSL2
*Windows Subsystem for Linux*, versione 2: un vero kernel Linux che gira dentro Windows. → [Lezione 1](01-ambiente.md#che-cosè-wsl2)
