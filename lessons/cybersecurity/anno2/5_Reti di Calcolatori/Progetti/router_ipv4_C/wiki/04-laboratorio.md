# Capitolo 04 — Orientarsi nel progetto e nell'ambiente

[← Indice](README.md)

Prerequisiti: nessuno

Tempo: ~60 min

> **Prima lettura (20 minuti).** Leggi solo queste sezioni, nell'ordine:
> 1. [Che cos'è WSL2](#Che%20cos'è%20WSL2)
> 2. [Percorsi Windows e percorsi Linux](#Percorsi%20Windows%20e%20percorsi%20Linux)
> 3. [Dove eseguo cosa](#Dove%20eseguo%20cosa)
> 4. [Network namespace e veth](#Network%20namespace%20e%20veth)
> 5. [La demo passo per passo](#La%20demo%20passo%20per%20passo)
>
> Il resto (comandi essenziali, `make`, permessi, FRR e IMUNES) lo riprendi alla seconda lettura.
>
> **Esercizio lampo.** Sei in PowerShell. Scrivi i tre comandi che ti portano in una shell WSL come root, dentro la cartella del progetto, e che fanno partire crouter nel namespace di R1. Poi di' a voce perché senza `ip netns exec r1` crouter non trova `eth1`.

> [!success] Soluzione
> `wsl -d Ubuntu-22.04 -u root` → `cd "/mnt/c/Users/nabis/Developer/cybersec_unimi_ssri2.0/lessons/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C"` → `ip netns exec r1 ./build/crouter -c conf/r1.conf -v` (con la topologia già creata da `bash test/topo.sh up`). `eth1`, `eth2` ed `eth3` di R1 esistono solo dentro il namespace `r1`: fuori, `ioctl(SIOCGIFINDEX)` fallisce con «No such device».

---

## La situazione di partenza

All'orale il docente dice «Mi faccia vedere il router che funziona». Hai un portatile **Windows** e il progetto sta in `C:\Users\nabis\Developer\cybersec_unimi_ssri2.0\lessons\cybersecurity\anno2\5_Reti di Calcolatori\Progetti\router_ipv4_C`: sorgenti C (`src/`), script (`test/`), configurazioni (`conf/`), relazione e questa wiki. Il programma si chiama **crouter**: è un *router*, cioè un programma che riceve pacchetti da una rete e li ritrasmette verso un'altra scegliendo la strada giusta (anche grazie al protocollo RIP, che vedremo).

Il problema: crouter **non gira su Windows**, gira su Linux. Questa lezione spiega come passare a Linux senza cambiare computer, come muoversi nel terminale, come compilare e come costruire la rete virtuale della demo. I protocolli veri arrivano dalla [capitolo 00](00-fondamenti-reti.md): qui impariamo a muoverci nell'officina prima di toccare il motore.

---

## Che cos'è WSL2

Tre parole prima di tutto. Il **sistema operativo** è il software che gestisce il computer (Windows, Linux, macOS). Il **kernel** ne è il cuore: parla con l'hardware e offre ai programmi le *chiamate di sistema* (*system call*), funzioni come «apri un file» o «crea un socket». Una **distribuzione** è il kernel Linux più i programmi di contorno (terminale, compilatore, comandi): *Ubuntu* è una distribuzione.

**WSL** sta per *Windows Subsystem for Linux*. La **versione 2** fa girare dentro Windows un **vero kernel Linux**, in una macchina virtuale leggerissima gestita da Windows stesso (niente VirtualBox, niente riavvii). Sopra gira la distribuzione **Ubuntu 22.04**. Glossario: [WSL2](04-laboratorio.md#Che%20cos'è%20WSL2).

Per verificarlo apri **PowerShell** (il terminale di Windows, dal menu Start) e scrivi `wsl -l -v` (`-l` = *list*, elenca le distribuzioni; `-v` = *verbose*, aggiunge stato e versione). Il 7/12/2026 l'output era:

```
  NAME              STATE           VERSION
* Ubuntu-22.04      Running         2
  docker-desktop    Stopped         2
```

L'asterisco indica la distribuzione **predefinita** (quella che parte con un semplice `wsl`); `docker-desktop` è interna a Docker Desktop e non ci serve. Dentro Ubuntu, `uname -r` stampa la versione del kernel: `6.6.87.2-microsoft-standard-WSL2`, un kernel Linux a tutti gli effetti, compilato da Microsoft.

### Perché crouter ha bisogno di Linux

crouter deve leggere e scrivere **frame Ethernet interi** (i «pacchetti» del livello più basso, con gli indirizzi fisici MAC dentro) usando strumenti che esistono **solo nel kernel Linux**. Lo vedi in [`../src/netio.c`](../src/netio.c):

```c
#include <linux/if_packet.h>    /* struct sockaddr_ll, struct packet_mreq,    */
#include <sys/ioctl.h>          /* ioctl + SIOCGIFINDEX / SIOCGIFHWADDR       */
#include <sys/socket.h>         /* socket, bind, send, recvfrom, setsockopt   */
...
    int fd = socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL));
```

- **`AF_PACKET`**: «famiglia» di socket solo Linux che consegna i frame completi, header Ethernet compreso ([glossario](02-c-per-reti.md#Socket%20AF_PACKET%20e%20SOCK_RAW)). Un **socket** è il «rubinetto» da cui un programma manda e riceve dati di rete; il kernel lo identifica con un intero, il [file descriptor](02-c-per-reti.md#File%20descriptor%20e%20socket).
- **`SOCK_RAW`**: «grezzo», il kernel non elabora nulla ([glossario](02-c-per-reti.md#Socket%20AF_PACKET%20e%20SOCK_RAW)).
- **`ioctl`**: chiamata di sistema «tuttofare»; qui chiede al kernel indice numerico e MAC di un'interfaccia.
- **`linux/if_packet.h`**: l'header delle strutture di `AF_PACKET`. Su Windows **non esiste**.

Ecco perché VS Code, aperto dal lato Windows, segna errori come *«cannot open source file "linux/if_packet.h"»*: è innocuo, mancano solo gli header a Windows (relazione, §0.4). In WSL l'header c'è (`ls -l /usr/include/linux/if_packet.h`). Dettagli nella [capitolo 02](02-c-per-reti.md).

---

## PowerShell e bash — due terminali diversi

Un **terminale** (o *shell*) è un programma in cui scrivi comandi testuali e leggi le risposte. Ne useremo due, e confonderli è l'errore più comune:

| | PowerShell | bash (in WSL) |
|---|---|---|
| Sistema | Windows | Linux (Ubuntu in WSL2) |
| Prompt | `PS C:\Users\nabis>` | `nabis@…:~$` (utente normale) o `root@…#` (amministratore) |
| Separatore dei percorsi | `\` | `/` |

Il **prompt** è il testo prima del cursore: dice *dove sei* e *chi sei* (`$` = utente normale, `#` = root, l'amministratore).

**Come si entra in bash.** In PowerShell scrivi `wsl -d Ubuntu-22.04` (`-d` sceglie la distribuzione per nome): il prompt cambia e stai parlando con Linux; `exit` ti riporta a PowerShell. In alternativa apri l'app «Ubuntu» dal menu Start. **bash** (*Bourne Again SHell*) è la shell standard di Ubuntu; gli script `test/*.sh` sono scritti per lei, perciò si lanciano con `bash test/topo.sh …`.

---

## Percorsi Windows e percorsi Linux

Un **percorso** (*path*) è l'indirizzo di un file. WSL vede i dischi di Windows: `C:` compare in Linux come la cartella `/mnt/c`. La stessa cartella ha quindi due nomi:

```
Windows:  C:\Users\nabis\Developer\cybersec_unimi_ssri2.0\lessons\cybersecurity\anno2\5_Reti di Calcolatori\Progetti\router_ipv4_C
Linux:    /mnt/c/Users/nabis/Developer/cybersec_unimi_ssri2.0/lessons/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C
```

Regola: `C:` → `/mnt/c`, ogni `\` → `/` (lo fa anche `wslpath 'C:\Users\nabis'`, che stampa `/mnt/c/Users/nabis`). Sono **gli stessi file**, non una copia: se modifichi un sorgente con un editor Windows, WSL vede subito la modifica. Da ricordare:

1. In Linux **maiuscole e minuscole contano**: `Makefile` ≠ `makefile`.
2. La tua **home** Linux è `/home/nabis`, abbreviata `~`.
3. **Fine riga**: Windows usa `\r\n`, Linux `\n`. Uno script salvato «alla Windows» fallisce con errori tipo `$'\r': command not found`. Gli script del progetto sono in formato Linux (`file test/*.sh` non riporta «CRLF»).

---

## Dove eseguo cosa

Un **network namespace** (spiegato più sotto) è una «rete privata» dentro Linux: alcuni comandi vanno eseguiti «dentro» un nodo della topologia premettendo `ip netns exec <nome>`.

| Cosa voglio fare | Dove | Cartella | Esempio |
|---|---|---|---|
| Vedere le distribuzioni, aprire Linux | **PowerShell** | qualsiasi | `wsl -l -v`, `wsl -d Ubuntu-22.04` |
| Aprire Linux come root | **PowerShell** | qualsiasi | `wsl -d Ubuntu-22.04 -u root` |
| Leggere file, compilare | **bash WSL**, utente normale | progetto | `make`, `less src/main.c` |
| Creare/smontare la topologia | **bash WSL, root** | progetto | `bash test/topo.sh up` |
| Lanciare crouter | **bash WSL, root, namespace `r1`** | progetto | `ip netns exec r1 ./build/crouter -c conf/r1.conf -v` |
| Ping/traceroute da pc1 | **bash WSL, root, namespace `pc1`** | qualsiasi | `ip netns exec pc1 ping -c 4 10.0.4.100` |
| Interrogare FRR su R2 | **bash WSL, root** (lo script usa `vtysh -N`, niente `ip netns exec`) | progetto | `bash test/topo.sh vtysh r2 "show ip rip"` |
| Segnali a crouter | **bash WSL, root**, namespace principale | qualsiasi | `kill -USR1 $(pgrep -x crouter)` |

---

## Comandi essenziali

Salvo indicazione diversa: **bash in WSL**, dalla cartella del progetto `/mnt/c/Users/nabis/Developer/cybersec_unimi_ssri2.0/lessons/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C`. Il percorso contiene spazi (`5_Reti di Calcolatori`), quindi nei comandi va scritto **fra virgolette**: `cd "/mnt/c/Users/nabis/Developer/cybersec_unimi_ssri2.0/lessons/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C"`.

**`pwd`** (*print working directory*): stampa la cartella in cui sei. Atteso: `/mnt/c/Users/nabis/Developer/cybersec_unimi_ssri2.0/lessons/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C`.

**`cd <cartella>`** (*change directory*): cambia cartella; `cd ..` sale di un livello, `cd ~` torna alla home. Se va bene non stampa nulla; se sbagli nome: `No such file or directory`.

**`ls`** (*list*): elenca la cartella. Nel progetto vedrai fra gli altri `Makefile`, `README.md`, `build`, `conf`, `src`, `test`, `wiki`; `ls build` mostra i dieci `.o` e `crouter`; `ls -l` aggiunge permessi, dimensioni, date.

**`cat <file>`**: stampa tutto il file. `cat conf/r1.conf` mostra due commenti e le righe `interface eth1 10.0.1.1/24 rip`, `interface eth2 10.0.12.1/30 rip`, `interface eth3 10.0.14.1/30 rip`.

**`less <file>`**: mostra un file lungo a pagine. Spazio/frecce per scorrere, `/parola` per cercare, **`q` per uscire**.

**`grep <testo> <file>`**: stampa le righe che contengono il testo (`-n` aggiunge il numero di riga; se non trova nulla non stampa niente). Esempio reale:

```
$ grep -n "socket(" src/netio.c
18:    /* socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL))
25:    int fd = socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL));
```

**`man <comando>`** (*manual*): il manuale ufficiale, si sfoglia come `less`. Utili: `man ip-netns`, `man 7 packet` (socket `AF_PACKET`), `man 2 socket` (sezione 2 = chiamate di sistema, 7 = concetti, 8 = comandi di amministrazione).

**`sudo <comando>`** (*superuser do*): esegue un comando come root chiedendo la **tua** password di Ubuntu. Vedi la sezione sui permessi.

**`ip`**: il coltellino svizzero della rete in Linux.
- `ip -br addr`: interfacce e indirizzi in forma breve. Nel namespace principale di WSL: `lo` ed `eth0` (la scheda virtuale verso Windows).
- `ip netns list`: elenca i namespace; vuoto prima di `topo.sh up`, dopo i sei nomi `pc1 r1 r2 r3 r4 pc2` (osservato il 7/12/2026, ognuno con un `id`).
- `ip netns exec <ns> <comando>`: esegue un comando **dentro** un namespace. Richiede root.

**`ping <ip>`**: manda messaggi ICMP *Echo Request* (il «ci sei?» della rete, [glossario](01-protocolli-e-sistema.md#%2A%2A6.%20ICMP,%20ping%20e%20traceroute%2A%2A)); `-c 4` = quattro tentativi e poi stop, altrimenti continua fino a Ctrl-C.

**`traceroute -n <ip>`**: elenca i router attraversati, uno per riga. Manda pacchetti con [TTL](01-protocolli-e-sistema.md#%2A%2A4.3.%20Il%20TTL%2A%2A) 1, 2, 3…; ogni router che azzera il TTL risponde con un errore ICMP e così «si rivela». `-n` = niente nomi, solo IP.

**`tcpdump`**: cattura e stampa i pacchetti di un'interfaccia. Nella demo, come root: `ip netns exec r2 tcpdump -ni eth0 udp port 520` mostra il traffico RIP che arriva a R2 da crouter. Si ferma con Ctrl-C.

**`kill`, `pkill`, `pgrep`, Ctrl-C**: gestione dei processi, vedi più avanti.

---

## Compilare — gcc e make

### Dal sorgente all'eseguibile

Il C va **compilato**, cioè tradotto in istruzioni macchina, dal compilatore **gcc** (in WSL: versione 11.4.0). Due fasi:

1. **Compilazione**: ogni `.c` diventa un **file oggetto** `.o`, codice macchina ancora «incompleto» perché chiama funzioni di altri file (opzione `-c`).
2. **Collegamento** (*link*): i `.o` vengono uniti nell'**eseguibile** `build/crouter`.

I file `.c` sono 10 (`arp`, `config`, `forward`, `icmp`, `log`, `main`, `netio`, `parse`, `rib`, `ripd`): 11 comandi gcc a mano ogni volta sarebbero noiosi e fonte di errori. Per questo c'è **make**.

### make e il Makefile

**make** legge un file di ricette, il [`../Makefile`](../Makefile), e lancia solo i comandi necessari. Ogni ricetta dice: «per ottenere questo **target** servono questi **prerequisiti**; se uno di loro è più recente del target (date di ultima modifica), esegui questi comandi». Le parti chiave:

```make
CC      := gcc
CFLAGS  := -std=gnu11 -Wall -Wextra -O2
BIN     := build/crouter
SRC     := $(wildcard src/*.c)
OBJ     := $(SRC:src/%.c=build/%.o)
HDR     := $(wildcard src/*.h)

all: $(BIN)

$(BIN): $(OBJ)
	$(CC) $(CFLAGS) -o $@ $(OBJ)

build/%.o: src/%.c $(HDR) | build
	$(CC) $(CFLAGS) -c -o $@ $<
```

Lettura a parole:

- `CFLAGS`: `-std=gnu11` = C11 con estensioni GNU; `-Wall -Wextra` = quasi tutti gli avvisi (*warning*), obiettivo zero; `-O2` = ottimizzazione standard.
- `SRC` = tutti i `src/*.c`; `OBJ` = la stessa lista trasformata in `build/*.o`.
- **`all`** è il primo target, quindi il default: `make` equivale a `make all`, che chiede `build/crouter`, ottenuto col link di tutti i `.o` (`$@` = nome del target).
- **`build/%.o`** è una regola «modello» (`%` = qualsiasi nome): `build/rib.o` si ottiene da `src/rib.c` (`$<`, il primo prerequisito) e dipende anche da **tutti** gli header. `| build` garantisce solo che la cartella `build/` esista.
- **`make clean`** esegue `rm -rf build`; **`make debug`** ricompila da zero con `-O0 -g` (simboli per `gdb`/`valgrind`); `.PHONY` dice che questi nomi non sono file.

### Perché si ricompila solo ciò che è cambiato

Se modifichi `src/netio.c`, diventa più recente di `build/netio.o`: make ricompila **solo** quello e rifà il link. Se modifichi un `.h`, ogni `.o` ne dipende e si ricompila tutto (scelta «semplice e sicura», dice il commento). Se non hai toccato niente (verificato il 7/12/2026):

```
$ make
make: Nothing to be done for 'all'.
```

**Dove e come.** bash in WSL, **utente normale** (compilare non richiede root), cartella del progetto. Verificato il 7/12/2026: `make clean && make` compila i 10 `.c` in `build/*.o` e collega `build/crouter` con **0 warning**; vedi una riga `gcc … -c -o build/<nome>.o src/<nome>.c` per file e un'ultima `gcc … -o build/crouter …`. `&&` = «esegui il secondo solo se il primo è riuscito». Cosa può andare storto: errori di compilazione con file e riga (leggi il primo, gli altri spesso ne derivano) o cartella sbagliata (`make: *** No targets specified and no makefile found.`).

---

## Processi, PID e segnali

Un **processo** è un programma in esecuzione; il kernel gli assegna un numero, il **PID** (*Process ID*). crouter stampa il suo all'avvio: `[INFO] crouter in avvio: 3 interfacce, 0 rotte statiche (pid …)`. Un **segnale** è una notifica che il kernel recapita a un processo:

| Segnale | Come lo mandi | Cosa fa crouter ([`../src/main.c`](../src/main.c)) |
|---|---|---|
| `SIGINT` | **Ctrl-C** nel suo terminale | esce pulito: `crouter: arresto`, RIB finale, chiude i socket |
| `SIGTERM` | `kill <pid>` o `pkill -x crouter` | come sopra |
| `SIGUSR1` | `kill -USR1 <pid>` | stampa la tabella di routing e continua |
| `SIGKILL` | `kill -9 <pid>` | ucciso subito, senza pulizia (ultima risorsa) |

In `main.c`, `signal(SIGINT, on_signal)` ecc. collegano i segnali a `on_signal`, che alza solo un flag controllato dal ciclo principale. La tabella stampata è la [RIB](06-inoltro.md#La%20tabella%20di%20routing) (*Routing Information Base*), l'elenco delle reti raggiungibili, introdotta dalla riga `RIB (tabella di routing)`.

- **`pgrep -x crouter`**: stampa il PID dei processi di nome esattamente `crouter`; niente output = non sta girando.
- **`kill -USR1 $(pgrep -x crouter)`**: `$( … )` viene sostituito dall'output del comando interno, cioè il PID. La tabella compare **nel terminale di crouter**, non in quello del `kill`.
- **`pkill -x crouter`**: manda `SIGTERM` per nome.

I network namespace isolano **solo la rete**, non i processi: per questo dal namespace principale `pgrep` vede anche il crouter lanciato in `r1`.

Osservazione pratica del 7/12/2026: in un comando PowerShell `wsl ... bash -c "… &"`, il processo messo in background con `&` viene terminato quando il comando `wsl` finisce. Per la demo usa **terminali WSL interattivi** aperti.

---

## Permessi e root

**root** è l'amministratore di Linux: può fare tutto. Il tuo utente WSL, `nabis`, è un utente normale. Due operazioni della demo sono riservate:

- **Aprire un socket `AF_PACKET`** richiede la *capability* `CAP_NET_RAW`. Una **capability** è un singolo «pezzo» dei poteri di root; questa permette di leggere e iniettare traffico grezzo, che un utente qualunque non deve poter fare (potrebbe spiare o falsificare il traffico altrui).
- **Creare e usare i network namespace** (`ip netns add`, `ip netns exec`) richiede privilegi di amministratore; `topo.sh` lo controlla subito e altrimenti si ferma con `errore: servono privilegi di root (sudo)`.

Prova reale del 7/12/2026, crouter lanciato da utente normale fuori da ogni namespace:

```
13:15:15.646 [INFO] crouter in avvio: 3 interfacce, 0 rotte statiche (pid 4651)
13:15:15.646 [ERR ] socket(eth1): Operation not permitted
```

«Operation not permitted» è l'errore `EPERM`: il kernel ha rifiutato `socket()` per mancanza di permessi (ora e PID cambiano a ogni esecuzione). Due strade per diventare root:

1. **`sudo`** davanti al comando (o `sudo -i` per una shell di root), con la password del tuo utente Ubuntu. Verificato: qui `sudo` la chiede (`sudo -n true`, che prova senza chiederla, risponde `sudo: a password is required`).
2. **Da PowerShell, senza password**, come previsto da WSL:

   ```powershell
   wsl -d Ubuntu-22.04 -u root
   ```

   Il prompt finisce con `#`. Aggiungendo `--cd "C:\Users\nabis\Developer\cybersec_unimi_ssri2.0\lessons\cybersecurity\anno2\5_Reti di Calcolatori\Progetti\router_ipv4_C"` la shell parte già nella cartella del progetto.

**Il rischio.** root può cancellare o rompere qualsiasi cosa senza chiedere conferma. Usalo **solo per la demo**; compila e leggi i file da utente normale. In questa wiki «come root» significa: in una shell `-u root` oppure premettendo `sudo`.

---

## Network namespace e veth

Per la demo servono **sei macchine** — due computer (pc1, pc2) e quattro router (R1…R4) — collegate da cavi. Non le abbiamo, e sei macchine virtuali sarebbero pesanti. La soluzione è nel kernel Linux.

Un **network namespace** è una copia isolata dello *stack di rete* di Linux, con interfacce, indirizzi IP, tabella di routing e cache ARP propri: due namespace non si vedono, come due computer separati (è la tecnologia alla base dei container Docker). Glossario: [network namespace](04-laboratorio.md#Network%20namespace%20e%20veth). Quando apri WSL sei nel **namespace principale** (quello con `eth0` verso Windows); `ip netns exec pc1 ping …` esegue `ping` «come se fosse pc1».

Una **veth** (*virtual Ethernet*) è una **coppia** di interfacce virtuali collegate come i due capi di un cavo: ciò che entra da un capo esce dall'altro. Un capo in un namespace, l'altro in un secondo namespace, ed ecco il collegamento. Glossario: [veth](04-laboratorio.md#Network%20namespace%20e%20veth). In [`../test/topo.sh`](../test/topo.sh) lo fa la funzione `mklink`:

```bash
mklink() { # ns_a if_a ns_b if_b
    ip link add cr-tmp-a type veth peer name cr-tmp-b || die "veth $1/$3"
    ip link set cr-tmp-a netns "$1" name "$2"   # un capo -> ns_a, rinominato if_a
    ip link set cr-tmp-b netns "$3" name "$4"   # altro capo -> ns_b, rinominato if_b
    ip netns exec "$1" ip link set "$2" up      # accendi if_a
    ip netns exec "$3" ip link set "$4" up      # accendi if_b
}
```

Crea la coppia, sposta ogni capo nel suo namespace col nome giusto e la accende (`up`). Il cavo pc1–R1 è `mklink pc1 eth0 r1 eth1`.

### La topologia della demo

```
        10.0.1.0/24          10.0.12.0/30           10.0.23.0/30           10.0.4.0/24
 pc1 ----------------- R1 =================== R2 =================== R3 ----------------- pc2
 .100            eth1 .1  eth2 .1       eth0 .2  eth1 .1       eth0 .2  eth1 .1          .100
                   [crouter]                [FRR]                  [FRR]
                    eth3 .1                                       eth2 .2
                       ||    10.0.14.0/30           10.0.34.0/30     ||
                       ++======== eth0 .2  R4 [FRR]  eth1 .1 ========++
```

- **pc1**: `10.0.1.100/24` su `eth0`, default verso `10.0.1.1` (crouter).
- **R1 (crouter)**: `eth1 10.0.1.1/24`, `eth2 10.0.12.1/30`, `eth3 10.0.14.1/30`. Questi IP stanno **solo** in [`../conf/r1.conf`](../conf/r1.conf), **non** nel kernel del namespace `r1`: così è il nostro programma, e non Linux, a rispondere ad [ARP](00-fondamenti-reti.md#%2A%2A6.5.%20Dal%20next%20hop%20al%20MAC,%20ARP%20in%20breve%2A%2A), ping e RIP. `ip netns exec r1 ip -br addr` mostra tre interfacce accese senza IPv4 (osservato il 7/12/2026: `eth1@if64 UP`, `eth2@if65 UP`, `eth3@if67 UP`, nessun indirizzo).
- **R2 (FRR)**: `eth0 10.0.12.2`, `eth1 10.0.23.1`. **R3 (FRR)**: `eth0 10.0.23.2`, `eth1 10.0.4.1/24`, `eth2 10.0.34.2`.
- **R4 (FRR)**: `eth0 10.0.14.2`, `eth1 10.0.34.1`: il **percorso alternativo** R1–R4–R3, usato se cade il ramo R1–R2–R3.
- **pc2**: `10.0.4.100/24`, default verso `10.0.4.1`.

I `/30` hanno solo due indirizzi utili: perfetti per un cavo fra due router ([capitolo 00](00-fondamenti-reti.md)). `topo.sh` fissa anche **MAC** con lo schema `02:00:00:<nodo>:00:<if>` (es. `r1 eth2` = `02:00:00:01:00:02`, `pc1 eth0` = `02:00:00:0a:00:01`), perché WSL2 talvolta assegna lo stesso MAC casuale a più veth; disattiva IPv6; spegne il *checksum offload* con [`../test/offload.sh`](../test/offload.sh) (dettaglio dell'emulazione); accende l'inoltro IP del kernel sui soli router FRR.

**Comandi di topo.sh** (bash in WSL, come root, cartella del progetto):

- `bash test/topo.sh up`: crea tutto e avvia FRR. Atteso: `FRR avviato in r2` (poi r3, r4) e `Topologia attiva. crouter si lancia con:`. Se la topologia c'è già, si ferma con `errore: namespace pc1 già esistente? (prova: … down)`.
- `bash test/topo.sh status`: indirizzi di ogni namespace e tabelle RIP dei router FRR.
- `bash test/topo.sh down`: termina i processi nei namespace (crouter compreso) e cancella tutto. Atteso: `topologia rimossa.`

---

## FRRouting e IMUNES

### RIP in due righe

**RIP** (*Routing Information Protocol*) è un protocollo con cui i router si raccontano a vicenda quali reti raggiungono e a quanti «salti» (router attraversati): ogni 30 secondi ciascuno dice ai vicini, per esempio, «arrivo a 10.0.4.0/24 in 2 salti». Così ognuno costruisce da solo la propria tabella di routing e, se un cavo si rompe, le rotte si aggiornano. RIPv2 (RFC 2453) viaggia su UDP porta 520. Dettagli nella [capitolo 07](07-rip-e-frr.md); glossario: [RIP / RIPv2](07-rip-e-frr.md).

### FRRouting

**FRRouting** (FRR) è un software di routing open source molto diffuso, erede di Quagga. Nella demo R2, R3, R4 usano FRR, e il punto è che crouter, scritto da zero, **parla RIP con FRR** e si capiscono (*interoperabilità*). Glossario: [FRRouting (FRR)](04-laboratorio.md#FRRouting). In WSL c'è FRR 8.1 (pacchetto `frr 8.1-1ubuntu1.16`). È composto da **demoni** (programmi che girano in sottofondo, senza terminale):

- **zebra**: gestisce la tabella di routing e la installa nel kernel;
- **ripd**: implementa RIP;
- **vtysh**: la **console** con cui li interroghi, con comandi in stile Cisco come `show ip rip`.

La config di ripd di R2 ([`../conf/frr/r2/ripd.conf`](../conf/frr/r2/ripd.conf)):

```
hostname r2
log syslog informational
router rip
 version 2
 network eth0
 network eth1
 timers basic 30 180 120
!
```

Cioè: RIP versione 2 su `eth0` ed `eth1`, timer 30 s (annuncio periodico), 180 s (rotta scaduta), 120 s (cancellazione), gli stessi di crouter.

**Come topo.sh avvia FRR.** `start_frr` copia le config in `/etc/frr/r2/` (e r3, r4) e lancia nel namespace `zebra` e `ripd` con **`-N r2`**, il nome di *istanza*: ogni coppia di demoni usa file e socket di controllo propri. Così `vtysh -N r2 -c "show ip rip"` raggiunge proprio R2 anche dal namespace principale. Lo script lo incapsula in `bash test/topo.sh vtysh r2 "show ip rip"` (bash in WSL, come root, cartella del progetto). Atteso a convergenza: `10.0.1.0/24` (la LAN di pc1) appresa via RIP con next hop `10.0.12.1`, cioè crouter, e le reti di R2 come connesse.

**Il servizio frr di sistema** risulta *active* in WSL (`systemctl is-active frr` → `active`): sono demoni FRR nel **namespace principale**. Non disturbano: le istanze di topo.sh stanno in altri namespace, con cartelle proprie (`/etc/frr/r2/…`, `/var/run/frr/r2/`), e il traffico RIP delle veth non raggiunge il namespace principale.

### IMUNES

**IMUNES** è l'emulatore di rete con interfaccia grafica usato nei progetti del corso: disegni la rete col mouse e ogni nodo diventa un container Docker, collegato agli altri da Open vSwitch (uno switch virtuale software). Glossario: [IMUNES](04-laboratorio.md#IMUNES).

La **demo principale è quella a network namespaces** (scriptabile e riproducibile). In più la stessa topologia è stata **portata su IMUNES** (cartella `imunes/`, Appendice A della relazione): `topo.imn` è il disegno della rete; `r1.conf` è la config di crouter con i nomi di interfaccia di IMUNES (`eth0`–`eth2` invece di `eth1`–`eth3`); `deploy_crouter.sh` copia con `docker cp` eseguibile e config nel container di R1. Procedura in [`../imunes/README.md`](../imunes/README.md); la relazione riporta FRR 10.5 su R2–R4 e il ping pc1→pc2 riuscito.

**Dove gira IMUNES:** non in WSL, ma nella VM VirtualBox `Ubuntu-SSRI-Laboratorio`, dove il 7/12/2026 la topologia è stata ricollaudata con successo (vedi [`imunes/README.md`](../imunes/README.md) e l'Appendice A della relazione). In IMUNES la preferenza su R4 si applica a runtime con `bash imunes/deploy_crouter.sh`, perché IMUNES ignora le righe extra del blocco `router rip` del file `.imn`. All'orale mostra la demo a namespace in WSL e cita IMUNES come porting verificato.

---

## La demo passo per passo

Tutto in WSL, come root, nella cartella del progetto, con **due terminali**: A per crouter, B per le prove. **Terminale A**, da PowerShell:

```powershell
wsl -d Ubuntu-22.04 -u root --cd "C:\Users\nabis\Developer\cybersec_unimi_ssri2.0\lessons\cybersecurity\anno2\5_Reti di Calcolatori\Progetti\router_ipv4_C"
```

poi, in bash:

```bash
make
bash test/topo.sh up
ip netns exec r1 ./build/crouter -c conf/r1.conf -v
```

- `make`: `make: Nothing to be done for 'all'.` se già compilato. `topo.sh up`: righe `FRR avviato in …` e `Topologia attiva`.
- crouter: `-c` = file di configurazione (obbligatorio; senza, stampa `uso: ./build/crouter -c <file di configurazione> [-v]`), `-v` = messaggi di debug (righe `[DBG ]`). Atteso: `[INFO] crouter in avvio: 3 interfacce, 0 rotte statiche (pid …)`, la RIB iniziale con le tre reti connesse, poi dopo qualche secondo le rotte apprese via RIP (origine `R`). Il terminale resta occupato finché non premi **Ctrl-C**.

**Terminale B** (secondo PowerShell, stesso comando `wsl … -u root --cd …`):

```bash
ip netns exec pc1 ping -c 4 10.0.4.100
ip netns exec pc1 traceroute -n 10.0.4.100
bash test/topo.sh vtysh r2 "show ip rip"
kill -USR1 $(pgrep -x crouter)
```

Atteso: `ping` con 4 risposte da `10.0.4.100`, `0% packet loss` e TTL 61 (64 meno i 3 router del ritorno); `traceroute` con **primo hop `10.0.1.1`** (crouter), poi R2 o R4 secondo il percorso scelto da RIP, poi R3, infine `10.0.4.100`; `show ip rip` come descritto sopra; la RIB di `kill -USR1` compare **nel terminale A**.

**Fine:** Ctrl-C in A (atteso `[INFO] crouter: arresto` e la RIB finale), poi in B `bash test/topo.sh down` (`topologia rimossa.`).

**Versione automatica:** `bash test/demo.sh` (root, cartella del progetto) compila, rifà tutto da zero e **attende esplicitamente** che le rotte siano pronte. Poi esegue la demo principale (stato iniziale, convergenza, pacchetto da pc1 a pc2, annuncio RIP visto da R2) e gli approfondimenti (guasto R2–R3 con ripristino, errori ICMP e HTTP, coda ARP). Dura circa **3 minuti**, salva gli output in `relazione/cattura/ultima/` e alla fine smonta il laboratorio; con `--keep` lo lascia attivo. Le catture usate nella relazione sono in `relazione/cattura/run1/` e `run2/`.

### Cosa può andare storto

| Sintomo | Causa probabile | Rimedio |
|---|---|---|
| `errore: servono privilegi di root (sudo)` | topo.sh lanciato come utente normale | shell `-u root` o `sudo` |
| `[ERR ] socket(eth1): Operation not permitted` | crouter senza root | idem |
| `socket(...)` ok ma `SIOCGIFINDEX(eth1): No such device` (atteso) | crouter lanciato fuori dal namespace `r1`, dove `eth1` non esiste | premetti `ip netns exec r1` |
| `namespace pc1 già esistente?` | topologia rimasta da prima | `bash test/topo.sh down`, poi `up` |
| `DUP!` nel ping | due crouter accesi insieme | `pkill -x crouter`, riavviane uno |
| `No such file or directory` su `./build/crouter` | non compilato o cartella sbagliata | `pwd`, poi `make` |

---

## Riepilogo

- crouter usa API solo Linux (`AF_PACKET`, `ioctl`, `linux/if_packet.h`): gira in **WSL2**, cioè Ubuntu 22.04 con un vero kernel Linux dentro Windows.
- PowerShell serve solo per entrare in WSL (`wsl -d Ubuntu-22.04`, eventualmente `-u root`); tutto il resto si fa in **bash**. `C:\…` diventa `/mnt/c/…`.
- `make` compila 10 file in `build/*.o` e li collega in `build/crouter`, ricompilando solo ciò che è cambiato.
- Socket raw e namespace richiedono **root**; usalo solo per la demo.
- La rete della demo è fatta di **network namespace** collegati da **veth**; R2–R4 eseguono **FRR** (zebra + ripd, interrogati con vtysh); IMUNES è un porting alternativo, ricollaudato il 7/12/2026 nella VM di laboratorio.

---

## Domande di autoverifica

1. Perché crouter non si può compilare su Windows, e perché gli errori rossi in VS Code non indicano un bug?
2. Qual è il percorso Linux della cartella del progetto, e come lo ricavi da quello Windows?
3. Hai modificato solo `src/rib.c`. Cosa ricompila `make`, e perché? E se avessi modificato `src/common.h`?
4. Lanci `./build/crouter -c conf/r1.conf` da utente normale e ottieni `Operation not permitted`. Che cosa è successo?
5. Che differenza c'è tra un network namespace e una veth? A cosa servono nella demo?
6. Perché R1 non ha indirizzi IP nel kernel del suo namespace?
7. Dopo `kill -USR1 $(pgrep -x crouter)` nel terminale B non vedi nulla. Dove devi guardare, e perché `pgrep` trova crouter anche se gira nel namespace `r1`?
8. Che cosa sono zebra, ripd e vtysh, e perché il servizio frr di sistema non disturba la demo?

---

## Risposte ragionate

1. Il codice usa header e chiamate che esistono solo nel kernel Linux (`linux/if_packet.h`, `socket(AF_PACKET, SOCK_RAW, …)`, `ioctl` con `SIOCGIFINDEX`). L'editor su Windows non trova quegli header e segnala errori, ma il codice è corretto: in WSL `make` compila con zero warning.

2. `/mnt/c/Users/nabis/Developer/cybersec_unimi_ssri2.0/lessons/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C`: il disco `C:` è montato in `/mnt/c` e `\` diventa `/` (o si usa `wslpath`). Sono gli stessi file, non una copia.

3. make confronta le date: `src/rib.c` è più recente di `build/rib.o`, quindi ricompila solo quello, e poi rifà il link perché `build/rib.o` è più recente di `build/crouter`. Con `common.h` modificato si ricompilano tutti e dieci i file, perché ogni `build/%.o` dipende da **tutti** gli header (`$(HDR)`).

4. Il kernel ha rifiutato `socket(AF_PACKET, …)` con `EPERM`: serve la capability `CAP_NET_RAW`, che un utente normale non ha. E comunque fuori dal namespace `r1` le interfacce `eth1`–`eth3` non esistono. Il modo giusto, da root: `ip netns exec r1 ./build/crouter -c conf/r1.conf -v`.

5. Il namespace è un «computer finto» (stack di rete isolato); la veth è un «cavo finto» (coppia di interfacce collegate). topo.sh crea sei namespace e li collega con sei veth (`mklink`), ottenendo la topologia con il percorso alternativo via R4.

6. Perché devono essere **crouter** a rispondere ad ARP e ping, a parlare RIP e a inoltrare. Se il kernel di `r1` avesse gli IP, farebbe lui quel lavoro al posto del nostro programma e la demo non dimostrerebbe nulla. Gli IP stanno solo in `conf/r1.conf`.

7. Nel **terminale A**: il segnale chiede a crouter di stampare la RIB sul *proprio* output. `pgrep` lo trova perché i network namespace isolano solo la rete, non i processi.

8. zebra gestisce la tabella di routing e la passa al kernel, ripd parla RIP, vtysh è la console per interrogarli. Il servizio frr di sistema vive nel namespace principale; topo.sh lancia istanze separate (`-N r2`, …) dentro i namespace, con config e socket propri (`/etc/frr/r2/`, `/var/run/frr/r2/`): reti e file distinti, nessun conflitto.