# **Capitolo 04 — Il laboratorio crouter su Windows e Mac**

[← Indice](README.md) · Prerequisiti: [capitolo 01](01-protocolli-e-sistema.md), in particolare la [sezione 14](01-protocolli-e-sistema.md#%2A%2A14.%20Il%20sistema%20operativo%20sotto%20il%20router%2A%2A) (processo, kernel, chiamate di sistema, socket) · Tempo: 2–3 ore per la demo e i concetti Linux, più il collaudo facoltativo di IMUNES · Capitolo successivo: [05 — Dall'avvio al frame in ingresso](05-avvio-e-frame.md)

> 💡 **Come usare questo capitolo.** Il laboratorio è nato su Windows con WSL2. Ho riprodotto lo stesso ambiente di prova anche sul MacBook Air che porto con me a Milano. La demo principale usa Linux, namespace di rete, coppie `veth` e FRRouting su entrambi i computer. Se il Mac è già pronto vai direttamente all'[avvio della VM Lima](#%2A%2A15.3.%20Avvio%20della%20VM%20gi%C3%A0%20preparata%2A%2A). La [sezione 15](#%2A%2A15.%20Il%20laboratorio%20su%20MacBook%20Air%20con%20Apple%20Silicon%2A%2A) spiega anche la ricostruzione dell'ambiente e la prova in IMUNES. Per l’apertura da GUI su Windows e Mac vedi la [procedura grafica](#%2A%2A15.8.%20Interfaccia%20grafica%20IMUNES%20sui%20due%20portatili%2A%2A).
>
> - **Prima seduta (1,5 ore):** sezioni 1–5. Host e guest, WSL2 e VirtualBox, dove vive il progetto, PowerShell e bash, percorsi.
> - **Seconda seduta (1,5 ore):** sezioni 6–10. Compilare, processi e privilegi, namespace e `veth`, FRR, la demo su WSL passo per passo.
> - **Ramo IMUNES su Windows:** sezioni 11–12. La VM VirtualBox del laboratorio e il collaudo del 7 dicembre 2026.
> - **Percorso Mac:** sezione 15. Lima su Apple Silicon, demo da terminale, IMUNES ARM64 e confronto con Windows.
> - **Prima lettura veloce (30 minuti):** [2.3](#%2A%2A2.3.%20WSL2,%20una%20macchina%20virtuale%20leggera%20dentro%20Windows%2A%2A), [3.3](#%2A%2A3.3.%20Il%20clone%20canonico%20e%20il%20workspace%2A%2A), [5.1](#%2A%2A5.1.%20Due%20nomi%20per%20la%20stessa%20cartella%2A%2A), [8](#%2A%2A8.%20Network%20namespace%20e%20veth%20in%20pratica%2A%2A), [10](#%2A%2A10.%20La%20demo%20su%20WSL%20passo%20per%20passo%2A%2A) e la [scheda dei comandi](#%2A%2A13.%20Scheda%20dei%20comandi%2A%2A).
>
> Prima di copiare un comando controlla **shell**, **macchina** e **cartella**. PowerShell e Terminale macOS aprono i rispettivi guest. Nelle shell Linux si usano `make`, `ip` e gli script del laboratorio. I collaudi risalgono al 7 dicembre su Windows e all'8 dicembre su Mac. Gli esempi sono indicati come tali.

### **Indice del capitolo**

1. [Il punto di partenza, un portatile Windows e un router Linux](#%2A%2A1.%20Il%20punto%20di%20partenza,%20un%20portatile%20Windows%20e%20un%20router%20Linux%2A%2A)
2. [Host, guest e virtualizzazione](#%2A%2A2.%20Host,%20guest%20e%20virtualizzazione%2A%2A)
3. [La scelta del progetto, che cosa gira dove](#%2A%2A3.%20La%20scelta%20del%20progetto,%20che%20cosa%20gira%20dove%2A%2A)
4. [Le shell, PowerShell e bash](#%2A%2A4.%20Le%20shell,%20PowerShell%20e%20bash%2A%2A)
5. [Percorsi Windows e percorsi Linux](#%2A%2A5.%20Percorsi%20Windows%20e%20percorsi%20Linux%2A%2A)
6. [Compilare con gcc e make](#%2A%2A6.%20Compilare%20con%20gcc%20e%20make%2A%2A)
7. [Processi e privilegi in pratica](#%2A%2A7.%20Processi%20e%20privilegi%20in%20pratica%2A%2A)
8. [Network namespace e veth in pratica](#%2A%2A8.%20Network%20namespace%20e%20veth%20in%20pratica%2A%2A)
9. [FRRouting nel laboratorio WSL](#%2A%2A9.%20FRRouting%20nel%20laboratorio%20WSL%2A%2A)
10. [La demo su WSL passo per passo](#%2A%2A10.%20La%20demo%20su%20WSL%20passo%20per%20passo%2A%2A)
11. [IMUNES nella VM del laboratorio](#%2A%2A11.%20IMUNES%20nella%20VM%20del%20laboratorio%2A%2A)
12. [Il collaudo del 7 dicembre, che cosa cambia rispetto a WSL](#%2A%2A12.%20Il%20collaudo%20del%207%20dicembre,%20che%20cosa%20cambia%20rispetto%20a%20WSL%2A%2A)
13. [Scheda dei comandi](#%2A%2A13.%20Scheda%20dei%20comandi%2A%2A)
14. [Riepilogo, domande e soluzioni](#%2A%2A14.%20Riepilogo,%20domande%20e%20soluzioni%2A%2A)
15. [Il laboratorio su MacBook Air con Apple Silicon](#%2A%2A15.%20Il%20laboratorio%20su%20MacBook%20Air%20con%20Apple%20Silicon%2A%2A)

---

### **1. Il punto di partenza, un portatile Windows e un router Linux**

**Dal corso:** [Progetto integrativo — Regole e opzioni](../../L1%20-%20Progetto%20Integrativo%20-%20Regole%20e%20Opzioni.md), §2.1–§2.2 (progetti IMUNES e progetti in C); [Progetto Router IPv4 in C — Design](../../L2%20-%20Progetto%20Router%20IPv4%20in%20C%20-%20Design.md), §1, §3 e §7. Per i concetti di processo, kernel e chiamata di sistema: [capitolo 01, sezione 14](01-protocolli-e-sistema.md#%2A%2A14.%20Il%20sistema%20operativo%20sotto%20il%20router%2A%2A).

#### **1.1. Che cosa deve permetterci di fare l'ambiente**

Immagina la scena dell'orale. Il docente dice: «Mi faccia vedere il router che funziona». Davanti hai un portatile **Windows**. Il progetto è una cartella con sorgenti C (`src/`), script (`test/`), configurazioni (`conf/`), il porting su IMUNES (`imunes/`), la relazione e questa wiki. Il programma si chiama **crouter**: è un *router*, cioè un programma che riceve pacchetti da una rete e li ritrasmette verso un'altra scegliendo la strada giusta, anche grazie al protocollo RIP ([capitolo 01, sezione 12](01-protocolli-e-sistema.md#%2A%2A12.%20RIP%20e%20RIPv2%2A%2A)).

Per arrivare a quella scena l'ambiente di lavoro deve permetterti tre cose:

1. **sviluppare**: leggere e modificare i sorgenti con un editor comodo;
2. **compilare**: trasformare i sorgenti C in un programma eseguibile per Linux;
3. **mostrare**: far girare crouter dentro una rete con più router e due computer, mandarci traffico vero e osservarlo.

Il progetto è ambizioso proprio per il terzo punto. Non basta un programma che stampa qualcosa: servono sei macchine collegate da cavi, tre router di un altro produttore (FRRouting) e strumenti di osservazione come `ping`, `traceroute` e `tcpdump`. Il resto del capitolo spiega come abbiamo ottenuto tutto questo su un solo portatile.

#### **1.2. Perché crouter ha bisogno di Linux**

crouter deve leggere e scrivere **frame Ethernet interi**, con gli indirizzi MAC dentro, e per farlo usa strumenti che esistono **solo nel kernel Linux**. Lo vedi nelle prime righe di [`netio.c`](../src/netio.c) e nella chiamata che apre il socket (righe reali):

```c
#include <linux/if_packet.h>    /* struct sockaddr_ll, struct packet_mreq,    */
                                /*   PACKET_* (specifici di Linux)            */
#include <sys/ioctl.h>          /* ioctl + SIOCGIFINDEX / SIOCGIFHWADDR       */
#include <sys/socket.h>         /* socket, bind, send, recvfrom, setsockopt   */
...
    int fd = socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL));
```

- **`AF_PACKET`** è una famiglia di socket che c'è solo in Linux e consegna i frame completi, header Ethernet compreso. Un **socket** è il punto di accesso alla rete che il kernel offre a un processo, identificato da un **file descriptor** ([capitolo 01, 14.5](01-protocolli-e-sistema.md#%2A%2A14.5.%20File%20descriptor%20e%20socket%2A%2A)).
- **`SOCK_RAW`** significa «grezzo»: la socket conserva l’header Ethernet e consente al programma di leggere e costruire il frame. Linux gestisce comunque le interfacce e il proprio percorso di ricezione.
- **`ioctl`** è una chiamata di sistema «tuttofare»; qui chiede al kernel l'indice numerico e il MAC di un'interfaccia.
- **`linux/if_packet.h`** è l'header con le strutture di `AF_PACKET`. Su Windows **non esiste**.

Il riferimento completo di queste API è nel [capitolo 02](02-c-per-reti.md); qui conta la conseguenza pratica. Se apri il progetto in Visual Studio Code dal lato Windows, l'editor segna errori come *«cannot open source file "linux/if_packet.h"»*. È atteso e innocuo: a Windows mancano gli header, il codice è corretto (relazione, §0.4). In Linux l'header c'è (*reale*, 7/12/2026, in WSL):

```text
$ ls -l /usr/include/linux/if_packet.h
-rw-r--r-- 1 root root 8147 Aug  7 14:57 /usr/include/linux/if_packet.h
```

> 📌 **In una frase.** crouter è un router in userspace che parla con il kernel Linux attraverso socket `AF_PACKET`: per compilarlo e farlo girare serve un kernel Linux vero, non basta un editor su Windows.

#### **1.3. Tre esigenze, due ambienti**

Su Windows la soluzione iniziale usa WSL2 per la demo e VirtualBox per IMUNES. Sul Mac le due prove sono disponibili nello stesso guest Lima, descritto nella [sezione 15](#%2A%2A15.%20Il%20laboratorio%20su%20MacBook%20Air%20con%20Apple%20Silicon%2A%2A).

| Esigenza | Ambiente | Perché |
|---|---|---|
| sviluppare | Windows + VS Code, sui file del clone | editor comodo; i file sono gli stessi che vede Linux |
| compilare e provare | **WSL2**, Ubuntu 22.04 | kernel Linux vero, `gcc`, FRR, network namespace; si apre in pochi secondi da Windows |
| mostrare all'orale | **WSL2**, demo a network namespace | scriptabile, ripetibile, con evidenze salvate in `relazione/cattura/` |
| vedere la topologia nell'emulatore del corso | **VM VirtualBox del laboratorio** con IMUNES | interfaccia grafica, nodi Docker e Open vSwitch; ramo facoltativo |

La scelta non era scontata. Il documento di design del progetto prevedeva inizialmente una demo finale in IMUNES ([Design](../../L2%20-%20Progetto%20Router%20IPv4%20in%20C%20-%20Design.md), §1 e §3). In fase di implementazione l'ambiente principale è diventato quello a **network namespace con FRR**, «per riproducibilità e per poter automatizzare i test» (stesso documento, §7). IMUNES è rimasto come porting verificato, ricollaudato il 7/12/2026.

**Esercizio 1.1.** Un compagno apre `src/netio.c` in VS Code su Windows, vede la riga `#include <linux/if_packet.h>` sottolineata in rosso e conclude che il progetto non compila. Che cosa gli rispondi, e come glielo dimostri?

> [!success] Soluzione 1.1
> Si parte dal significato dell'errore: l'editor cerca l'header fra quelli disponibili **su Windows** e non lo trova, perché `linux/if_packet.h` appartiene al kernel Linux. Non è un errore del codice, ma dell'ambiente in cui l'editor lo analizza. La dimostrazione si fa nell'ambiente giusto: in WSL l'header esiste (`ls -l /usr/include/linux/if_packet.h`) e `make` compila tutti i sorgenti senza warning (verificato il 7/12/2026 con gcc 11.4.0).

---

### **2. Host, guest e virtualizzazione**

**Dal corso:** [SO1 M2 UD1 L2 — Architetture dei sistemi operativi](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L2%20-%20Architetture%20dei%20sistemi%20operativi.md), §8 (sistema a macchine virtuali, 8.1–8.3) e §12, parte 3 (Linux, kernel monolitico modulare). Le informazioni specifiche su WSL2 e VirtualBox sono un'**integrazione** (vedi i riquadri).

#### **2.1. Host e guest**

Quando un computer ne «ospita» un altro, servono due parole:

- l'**host** (ospite che accoglie) è il sistema reale: il portatile con il suo hardware e il sistema operativo che lo governa, qui **Windows**;
- il **guest** (ospitato) è il sistema che gira **dentro** l'host, su una macchina simulata: qui **Ubuntu**.

Il guest crede di avere un computer tutto suo, con processore, memoria, disco e scheda di rete. In realtà quelle risorse sono ritagliate dall'host da un programma apposito. Nel progetto ci sono due guest diversi: **Ubuntu 22.04 in WSL2** e **Ubuntu 26.04 nella VM VirtualBox del laboratorio**.

#### **2.2. Macchina virtuale e hypervisor**

Il corso di Sistemi Operativi descrive l'architettura a macchine virtuali come una costruzione a strati (SO1 M2 UD1 L2, §8.1):

1. in basso, l'**hardware fisico**;
2. sopra, un **kernel di macchina virtuale**, il *Virtual Machine Monitor* (VMM), detto anche **hypervisor**, che crea più macchine virtuali;
3. su ciascuna macchina virtuale (**VM**) si installa un sistema operativo, anche diverso da quello delle altre.

Ogni sistema operativo guest «vede la macchina come se fosse appoggiato direttamente sull'hardware», senza sapere che ce ne sono altri (§8.2). Il corso precisa che i virtualizzatori moderni, come VirtualBox e Hyper-V, non replicano l'hardware alla lettera: presentano processori, schede di rete e dischi **virtuali**, e si appoggiano al supporto del processore (Intel VT-x, AMD-V). Il prezzo dell'isolamento è un po' di prestazioni (§8.3).

Per il progetto la conseguenza è semplice: **una VM ha un kernel suo**. Se il guest è Linux, dentro la VM esistono `AF_PACKET`, i network namespace e tutto ciò che serve a crouter, anche se l'host è Windows.

#### **2.3. WSL2, una macchina virtuale leggera dentro Windows**

**WSL** sta per *Windows Subsystem for Linux*. La **versione 2** fa girare dentro Windows un **vero kernel Linux**, in una macchina virtuale leggera gestita da Windows stesso: niente programma di virtualizzazione da installare a parte, niente desktop di Linux da avviare, niente riavvii. Sopra quel kernel gira una **distribuzione**, cioè il kernel più i programmi di contorno (shell, compilatore, comandi): nel progetto è **Ubuntu 22.04**.

> 💡 **Integrazione.** Secondo la documentazione Microsoft su WSL (pagina «Comparing WSL versions», learn.microsoft.com), WSL2 esegue un kernel Linux completo in una *lightweight utility virtual machine*, gestita dalla piattaforma di virtualizzazione di Windows (la stessa tecnologia di Hyper-V). Il kernel è compilato da Microsoft, da qui il suffisso `microsoft-standard-WSL2` nella versione.

Per verificarlo apri **PowerShell** (il terminale di Windows, dal menu Start) e scrivi `wsl -l -v`: `-l` sta per *list* (elenca le distribuzioni), `-v` per *verbose* (aggiunge stato e versione). Output *reale* del 7/12/2026:

```text
  NAME              STATE           VERSION
* Ubuntu-22.04      Running         2
  docker-desktop    Stopped         2
```

L'asterisco indica la distribuzione **predefinita**, quella che parte con un semplice `wsl`. `VERSION 2` conferma che è WSL2. `docker-desktop` è una distribuzione interna di Docker Desktop e non ci serve. Dentro Ubuntu, `uname -r` stampa la versione del kernel. Dal lato Windows lo si può chiedere con un solo comando, che apre bash, esegue e torna a PowerShell (*reale*, 7/12/2026):

```text
PS> wsl -d Ubuntu-22.04 -- bash -c 'uname -r; gcc --version | head -1'
6.6.87.2-microsoft-standard-WSL2
gcc (Ubuntu 11.4.0-1ubuntu1~22.04.3) 11.4.0
```

L'ambiente WSL del progetto, misurato il 7/12/2026 e salvato in [`00_ambiente.txt`](../relazione/cattura/run1/00_ambiente.txt), è quindi: **WSL2, Ubuntu 22.04, kernel 6.6.87.2, gcc 11.4.0, FRR 8.1** (pacchetto `8.1-1ubuntu1.16`). Completano il quadro GNU Make 4.3, bash 5.1.16 e la libreria C glibc 2.35.

Tre caratteristiche di WSL2 contano per il progetto:

1. **si apre in pochi secondi** da un terminale Windows e si chiude con `exit`;
2. **vede i dischi di Windows**: il disco `C:` compare in Linux come `/mnt/c`, quindi Linux lavora sugli stessi file dell'editor Windows (sezione 5);
3. **ha una rete virtuale propria**: l'interfaccia `eth0` di Ubuntu collega WSL a Windows. Le reti della demo, come vedremo, stanno in namespace separati e non la toccano.

#### **2.4. VirtualBox, una macchina virtuale completa**

**VirtualBox** è un programma di virtualizzazione che si installa sull'host come un'applicazione qualsiasi. Con VirtualBox si crea una VM «completa»: le si assegna memoria e processori, le si dà un **disco virtuale** (un file grande sull'host), si installa il sistema operativo come su un computer nuovo e lo si avvia con il suo desktop grafico in una finestra.

> 💡 **Integrazione.** Nella terminologia corrente VirtualBox è un hypervisor «ospitato» (*hosted*, detto anche di tipo 2): gira come applicazione sopra il sistema operativo dell'host. La distinzione fra tipo 1 e tipo 2 non è nel corso; la fonte è il manuale utente di Oracle VirtualBox (capitolo «First Steps»).

Nel progetto la **VM VirtualBox del laboratorio** è una macchina Ubuntu 26.04 con desktop grafico, Docker, Open vSwitch e IMUNES. Ha un disco proprio: i file del clone su Windows **non** compaiono automaticamente al suo interno.

#### **2.5. WSL2 e VirtualBox a confronto**

| Aspetto | WSL2 | VM VirtualBox |
|---|---|---|
| Chi crea la VM | Windows stesso | il programma VirtualBox |
| Avvio | `wsl` in un terminale, pochi secondi | si accende la VM e si attende l'avvio del sistema guest |
| Kernel | kernel Linux di Microsoft, 6.6.87.2 | il kernel della distribuzione installata |
| Interfaccia | terminale bash, integrato in Windows | desktop grafico completo del guest |
| File | `C:` visibile come `/mnt/c`: gli **stessi** file | disco virtuale proprio: serve una **copia** del progetto |
| Rete verso l'esterno | `eth0` virtuale verso Windows | schede virtuali configurabili nella VM |
| Ruolo nel progetto | sviluppo, compilazione, demo a namespace con FRR 8.1 | laboratorio IMUNES con FRR 10.5.2, ramo facoltativo |

La differenza **pratica** più importante è la riga «File». In WSL non c'è nulla da sincronizzare: modifichi un sorgente in VS Code e `make` in Linux lo vede subito. Nella VM VirtualBox, invece, si lavora su una copia del progetto, e bisogna sapere quale versione contiene (sezione 3.4).

#### **2.6. Container e namespace, isolare senza una macchina virtuale**

C'è un terzo modo di separare gli ambienti, più leggero di una VM: **isolare i processi dentro lo stesso kernel**. Linux offre i **namespace**: un gruppo di processi può avere una vista privata di certe risorse del kernel, per esempio della rete. Un **container**, come quelli di Docker, è un insieme di processi isolati con i namespace e con un proprio filesystem (programmi e librerie di una distribuzione), ma che **condivide il kernel** del sistema che lo ospita.

| | Macchina virtuale | Container o namespace |
|---|---|---|
| Kernel | proprio | condiviso con l'host |
| Che cosa si isola | tutto l'hardware simulato | solo alcune viste del kernel (rete, processi, file) |
| Costo | memoria e avvio di un sistema intero | quasi nullo, nasce in una frazione di secondo |
| Nel progetto | WSL2, VM VirtualBox | i sei nodi della demo in WSL (namespace di rete); i nodi IMUNES (container Docker) |

Il progetto usa entrambi i livelli, uno dentro l'altro: dentro la VM di WSL2 i nodi della demo sono **network namespace** (sezione 8); dentro la VM VirtualBox i nodi IMUNES sono **container Docker** (sezione 11). In entrambi i casi un «router» o un «pc» della topologia non è un computer, ma un gruppo di processi con la propria rete isolata.

**Esercizio 2.1.** Per ciascuno dei seguenti, di' se è host, guest, VM o container/namespace: (a) Windows sul portatile; (b) Ubuntu 22.04 di WSL2; (c) il namespace `r2` della demo; (d) Ubuntu 26.04 in VirtualBox; (e) il nodo `pc1` di IMUNES.

> [!success] Soluzione 2.1
> Si chiede ogni volta «chi fornisce il kernel?». (a) Windows governa l'hardware reale: è l'**host**. (b) Ubuntu di WSL2 ha un kernel suo, in una VM gestita da Windows: è un **guest** in una **VM**. (c) `r2` usa il kernel di WSL, con una rete privata: è un **namespace** dentro il guest WSL. (d) Ubuntu 26.04 ha un kernel suo in una VM VirtualBox: è un **guest** in una **VM**. (e) Il nodo `pc1` di IMUNES condivide il kernel della VM VirtualBox ed è isolato da Docker: è un **container**.

**Esercizio 2.2.** Perché per compilare e provare crouter si preferisce WSL2 alla VM VirtualBox, se entrambe hanno un kernel Linux?

> [!success] Soluzione 2.2
> Si confrontano le righe della tabella 2.5 che contano per il lavoro quotidiano. WSL2 si apre in pochi secondi da un terminale Windows e lavora **sugli stessi file** del clone, quindi ogni modifica fatta nell'editor è subito visibile a `make`, senza copie da allineare. La VM VirtualBox ha un disco proprio: richiede una copia del progetto e un avvio completo del sistema. La VM serve quando occorre ciò che WSL non ha già pronto: IMUNES con la sua interfaccia grafica, Docker e Open vSwitch.

---

### **3. La scelta del progetto, che cosa gira dove**

**Dal corso:** il corso non tratta l'organizzazione dell'ambiente di lavoro. Questa sezione riassume le scelte documentate in [`note/STATO_LAVORI.md`](../note/STATO_LAVORI.md) («IMUNES — collaudato» e «Come riprendere»), nella [relazione](../relazione/relazione.md) (§3.1 e Appendice A) e in [`imunes/README.md`](../imunes/README.md).

#### **3.1. WSL2 per sviluppare, compilare e provare**

WSL2 è l'**ambiente della demo principale su Windows**. Lì si fa tutto il lavoro che serve per l'orale:

- si compila crouter con `make` (sezione 6);
- si costruisce la topologia con sei **network namespace** collegati da cavi virtuali `veth` (sezione 8);
- si avviano **FRR 8.1** su R2, R3 e R4 e crouter su R1 (sezioni 9 e 10);
- si esegue `test/demo.sh`, che ha prodotto le catture della relazione in [`relazione/cattura/run1/`](../relazione/cattura/run1/riepilogo.txt) e `run2/`.

I motivi sono tre. La demo è **scriptabile**: un solo comando ricrea tutto da zero e salva gli output. È **ripetibile**: due esecuzioni complete hanno dato lo stesso percorso e la stessa tabella. È **leggera**: parte in pochi secondi, sullo stesso portatile, senza interfaccia grafica.

#### **3.2. La VM VirtualBox per IMUNES**

La **VM VirtualBox del laboratorio** è l'ambiente di **IMUNES**, l'emulatore grafico usato nei progetti di design del corso ([Regole e opzioni](../../L1%20-%20Progetto%20Integrativo%20-%20Regole%20e%20Opzioni.md), §2.1). Serve a due cose:

1. **visualizzare** la topologia: i nodi e i collegamenti disegnati, con nomi e indirizzi (figura in 11.2);
2. **provarla nell'emulatore**: la stessa rete, con crouter in un nodo e FRR negli altri, costruita con container Docker e Open vSwitch invece che con namespace e `veth`.

Nella VM l'ambiente è diverso da WSL: Ubuntu 26.04, IMUNES alla revisione git `1617d93`, **FRR 10.5.2** nei router, nodi Docker con **Debian 13** (glibc 2.41). Il collaudo del 7/12/2026 è descritto nella sezione 12.

> ⚠️ **Riservatezza.** In questa wiki la VM si chiama solo «VM VirtualBox del laboratorio». Nomi utente, password, indirizzi, porte e chiavi di accesso **non** si scrivono nella wiki né nel repository: stanno in una nota privata fuori dal progetto.

#### **3.3. Il clone canonico e il workspace**

Su Windows il materiale e la copia usata da WSL vivono nel **clone di lavoro** del repository Git. Sul Mac c’è un clone locale separato. GitHub è il riferimento condiviso. Il percorso del clone Windows documentato è:

```text
C:\Users\nabis\Developer\cybersec_unimi_ssri2.0
```

Un **clone** è una copia locale di un repository Git. Può includere tutta la storia o solo la parte scaricata. Le modifiche si salvano con un commit su un branch e arrivano su GitHub con una pull request. Dentro il clone Windows il progetto sta in:

```text
C:\Users\nabis\Developer\cybersec_unimi_ssri2.0\lessons\cybersecurity\anno2\5_Reti di Calcolatori\Progetti\router_ipv4_C
```

Da qui in poi lo chiamiamo **cartella del progetto**. Tre fatti da ricordare:

1. il percorso contiene **spazi** (`5_Reti di Calcolatori`), quindi nei comandi va sempre **fra virgolette** (sezione 5.2);
2. da WSL la stessa cartella è sotto `/mnt/c/Users/nabis/Developer/...`. Lavorare in `/mnt/c` significa usare **gli stessi file** di Windows, non una copia;
3. per aprire il progetto in VS Code c'è il workspace `C:\Users\nabis\Developer\router_ipv4_C.code-workspace`.

> ⚠️ **La vecchia copia della Scrivania non si usa più.** Fino a dicembre esisteva una copia del progetto sulla Scrivania, che non era un repository Git. È stata archiviata fuori dalla Scrivania insieme allo ZIP estivo e non va più aperta né modificata. Allo stesso modo, se in un documento trovi un percorso diverso da quello del clone canonico (per esempio il percorso `/mnt/c/Users/nabis/samu-cyberlocker/...` che compare nella [cheat sheet](../relazione/cheatsheet_comandi.md)), considera valido solo quello del clone.

#### **3.4. Quando si lavora su una copia**

Per il lavoro quotidiano basta un clone di lavoro per computer. Una VM con disco separato può richiedere una copia di esecuzione del progetto. Su Windows i due casi sono questi.

**In WSL, nel filesystem Linux.** Si potrebbe copiare il progetto in `~/router_ipv4_C`, cioè sul disco virtuale di Ubuntu invece che in `/mnt/c`. Per crouter **non serve**: tutte le prove documentate, comprese le catture della relazione, sono state eseguite direttamente dalla cartella del progetto in `/mnt/c`, e `demo.sh` scrive le sue evidenze dentro il clone (`relazione/cattura/ultima/`). Una copia nel filesystem Linux ha senso solo come «brutta copia» per un esperimento che non vuoi far arrivare al clone, ed è da buttare dopo.

> 💡 **Integrazione.** La documentazione Microsoft («Working across Windows and Linux file systems», learn.microsoft.com) consiglia di tenere i file nel filesystem Linux quando si lavora soprattutto con strumenti Linux, per ragioni di velocità: l'accesso a `/mnt/c` passa da un protocollo di condivisione file (vedi 5.1). Con dieci file C la differenza è trascurabile, e avere una sola copia vale molto di più.

**Nella VM VirtualBox.** Qui la copia è **necessaria**. La VM è un altro computer virtuale con il suo disco: IMUNES, Docker e lo script `imunes/deploy_crouter.sh` devono girare **dentro la VM**, e lo script ha bisogno dei sorgenti, del `Makefile` e di `imunes/r1.conf` nella stessa macchina, perché ricompila crouter lì. Il collaudo del 7/12/2026 è stato fatto proprio su **una copia del progetto nella VM**. Nelle evidenze il percorso di quella copia è stato abbreviato in `<progetto>/` per la pubblicazione.

Il procedimento corretto con una copia è sempre lo stesso:

1. **prima** della prova, allinea la copia al clone: stessi `src/`, `Makefile`, `imunes/`. Nel collaudo `topo.imn` era identico a quello del clone, a sua volta identico alla versione di luglio;
2. **durante** la prova, considera la copia come un banco di lavoro: puoi compilare e generare file;
3. **dopo** la prova, riporta nel clone ciò che va conservato. Le evidenze del collaudo sono in [`relazione/cattura/imunes/`](../relazione/cattura/imunes/evidenze_imunes_e2e.txt), e la versione valida di `deploy_crouter.sh` e di `imunes/README.md` è quella del clone.

> ⚠️ **Mai modificare solo la copia.** Una correzione fatta nella VM e non riportata nel clone si perde, e la volta successiva la copia e il clone non coincidono più. Il modo in cui la copia arriva nella VM non cambia la regola: conta che prima e dopo la prova sia allineata al clone.

#### **3.5. La mappa dei livelli**

Mettendo insieme host, guest e namespace, l'ambiente completo ha questa forma.

| Livello | Ramo WSL (demo principale) | Ramo VirtualBox (IMUNES) |
|---|---|---|
| Host | Windows sul portatile, PowerShell, VS Code, clone canonico | Windows sul portatile come host di VirtualBox |
| Guest | Ubuntu 22.04 in WSL2, kernel 6.6.87.2 | VM VirtualBox del laboratorio, Ubuntu 26.04 |
| Progetto | il clone stesso, visto in `/mnt/c/...` | una copia del progetto nella VM |
| Nodi della topologia | 6 network namespace: `pc1 r1 r2 r3 r4 pc2` | 6 container Docker Debian 13: `n0`…`n5` |
| Cavi | coppie `veth` | collegamenti tramite Open vSwitch |
| crouter | `./build/crouter` lanciato con `ip netns exec r1` | `/crouter` copiato nel container di R1 |
| Router FRR | FRR 8.1 avviato da `topo.sh` con `-N r2`, … | FRR 10.5.2 dentro i nodi `router` di IMUNES |

> 📌 **Da dire all'orale.** «Sviluppo su Windows nel clone del repository. Compilo e provo in WSL2, che è un vero kernel Linux in una VM leggera e vede gli stessi file in `/mnt/c`. La topologia è fatta di network namespace collegati da `veth`, con FRR sui router vicini. Ho portato la stessa topologia anche su IMUNES, nella VM VirtualBox del laboratorio, e l'ho ricollaudata il 7 dicembre.»

**Esercizio 3.1.** Modifichi `src/rib.c` con VS Code. (a) Che cosa vede WSL in `/mnt/c/.../src/rib.c`? (b) E la copia del progetto nella VM? (c) Che cosa devi fare prima di rifare la prova in IMUNES?

> [!success] Soluzione 3.1
> Si ragiona su dove stanno fisicamente i file. (a) `/mnt/c` è il disco `C:` di Windows visto da Linux: WSL vede **subito** la versione modificata, perché è lo stesso file. (b) La VM ha un disco proprio: la sua copia contiene ancora la versione **vecchia**. (c) Bisogna allineare la copia nella VM al clone (almeno `src/rib.c`) prima della prova; poi `deploy_crouter.sh` ricompila con `make` i sorgenti cambiati e ricollega il binario statico.

> ✅ **Punto di sosta 1.** Devi saper: distinguere host, guest, VM e container; dire perché crouter richiede Linux; spiegare la differenza pratica fra WSL2 e una VM VirtualBox; indicare dove vive il clone canonico e quando, e perché, si lavora su una copia.

---

### **4. Le shell, PowerShell e bash**

**Dal corso:** [SO1 M2 UD1 L4 — Interfacce dei sistemi operativi](../../../../2_Sistemi%20Operativi%201/M2_Architettura_dei_SO/UD1/L4%20-%20Interfacce%20dei%20Sistemi%20Operativi.md), §3 (la shell, 3.1–3.3) e §4.1 (interfaccia testuale). I comandi `wsl` sono un'**integrazione** dalla documentazione Microsoft («Basic commands for WSL»).

#### **4.1. Che cos'è una shell**

Una **shell** (interprete dei comandi) è il programma che fa da intermediario fra te e il sistema operativo. Il corso ne descrive il ciclo (SO1 M2 UD1 L4, §3.1–§3.2):

1. **acquisizione**: la shell aspetta che tu scriva un comando e prema Invio;
2. **decodifica**: controlla che il comando esista e che gli argomenti siano corretti;
3. **esecuzione**: crea un **processo** che esegue il comando, aspetta che finisca e torna in attesa.

È lo stesso schema *fetch–decode–execute* del processore, applicato ai comandi. Il corso usa l'esempio di `ls -l` (§3.3): la shell trova il programma `ls`, crea un processo, gli passa `-l` e riprende il controllo quando termina. Tieni a mente questo punto: **ogni comando che lanci è un processo**, e lo useremo nella sezione 7.

Il **terminale** è la finestra in cui scrivi; la shell è il programma che gira dentro. Il **prompt** è il testo prima del cursore: dice *dove sei* e *chi sei*.

#### **4.2. PowerShell, il lato Windows**

**PowerShell** è la shell di Windows. Nel progetto la usi per poche cose:

- muoverti nelle cartelle di Windows e aprire VS Code;
- **entrare in WSL**, come utente normale o come root;
- lanciare un singolo comando Linux senza restare in WSL.

Il prompt di PowerShell ha la forma `PS C:\Users\nabis>`: `PS` dice che sei in PowerShell, il resto è la cartella corrente. I percorsi usano la barra rovesciata `\` e la lettera del disco.

| Comando | Shell | Macchina | Cartella | Prerequisiti | Effetto |
|---|---|---|---|---|---|
| `cd "C:\Users\nabis\Developer\cybersec_unimi_ssri2.0"` | PowerShell | Windows | qualsiasi | nessuno | entra nel clone canonico |
| `Get-ChildItem` (o `ls`) | PowerShell | Windows | qualsiasi | nessuno | elenca la cartella corrente |
| `code "C:\Users\nabis\Developer\router_ipv4_C.code-workspace"` | PowerShell | Windows | qualsiasi | VS Code installato, comando `code` disponibile | apre il workspace del progetto; in alternativa doppio clic sul file |

#### **4.3. Entrare in WSL da PowerShell**

Il comando `wsl` è il ponte fra le due shell. Le varianti che servono:

| Comando | Shell | Macchina | Cartella | Prerequisiti | Effetto |
|---|---|---|---|---|---|
| `wsl -l -v` | PowerShell | Windows | qualsiasi | WSL installato | elenca le distribuzioni con stato e versione |
| `wsl -d Ubuntu-22.04` | PowerShell | Windows → WSL | qualsiasi | nessuno | apre bash in Ubuntu come utente normale (`nabis`); `-d` sceglie la distribuzione per nome |
| `wsl -d Ubuntu-22.04 -u root` | PowerShell | Windows → WSL | qualsiasi | nessuno, **senza password** | apre bash come **root**; `-u` sceglie l'utente |
| `wsl -d Ubuntu-22.04 -u root --cd "C:\Users\nabis\Developer\cybersec_unimi_ssri2.0\lessons\cybersecurity\anno2\5_Reti di Calcolatori\Progetti\router_ipv4_C"` | PowerShell | Windows → WSL | qualsiasi | nessuno | come sopra, ma la shell parte già nella cartella del progetto; `--cd` accetta un percorso Windows assoluto |
| `wsl -d Ubuntu-22.04 -- bash -c 'uname -r'` | PowerShell | Windows → WSL | qualsiasi | nessuno | esegue un solo comando bash e torna a PowerShell |
| `exit` | bash | WSL | qualsiasi | essere in una shell WSL | chiude bash e torna a PowerShell |
| `wsl --shutdown` | PowerShell | Windows | qualsiasi | nessuno | **spegne** la VM di WSL: tutti i processi, i namespace e la topologia spariscono. Ultima risorsa se WSL si blocca |

In alternativa a `wsl -d Ubuntu-22.04` puoi aprire l'app «Ubuntu 22.04» dal menu Start: ottieni la stessa shell, come utente normale, nella tua home.

#### **4.4. bash, il lato Linux**

**bash** (*Bourne Again SHell*) è la shell standard di Ubuntu. Gli script `test/*.sh` e `imunes/*.sh` sono scritti per lei, e per questo si lanciano con `bash test/topo.sh …`.

| | PowerShell | bash (in WSL) |
|---|---|---|
| Sistema | Windows | Linux (Ubuntu in WSL2) |
| Prompt | `PS C:\Users\nabis>` | `nabis@…:~$` (utente normale) o `root@…:…#` (root) |
| Separatore dei percorsi | `\` | `/` |
| Radice dei percorsi | lettera del disco, `C:\` | un'unica radice, `/` |
| Maiuscole nei nomi di file | indifferenti | contano: `Makefile` ≠ `makefile` |
| Variabili e sostituzioni | `$env:NOME`, `$( … )` con significato PowerShell | `$NOME`, `$( … )` = output di un comando |

Nel prompt di bash il simbolo finale dice chi sei: `$` per un utente normale, `#` per **root**, l'amministratore. Fra `:` e `$` c'è la cartella corrente; `~` è l'abbreviazione della tua home, `/home/nabis`.

#### **4.5. Gli errori di confine fra le due shell**

Confondere le due shell è l'errore più comune. Quattro casi tipici:

> ⚠️ **`sudo` in PowerShell.** Se scrivi `sudo bash test/topo.sh up` in PowerShell, Windows 11 risponde «Sudo è disabilitato in questo computer». È il `sudo` di Windows, estraneo al progetto: non va abilitato. I comandi Linux vanno scritti **dentro** bash.

> ⚠️ **`$( … )` in PowerShell.** `kill -USR1 $(pgrep -x crouter)` è sintassi bash. In PowerShell `$( … )` ha un altro significato e `pgrep` non esiste: il comando fallisce. Scrivilo nella shell bash di WSL.

> ⚠️ **Processi in sfondo lanciati da PowerShell.** Osservato il 7/12/2026: in un comando `wsl ... bash -c "… &"`, il processo messo in sfondo con `&` viene terminato quando il comando `wsl` finisce. Per la demo usa **terminali WSL interattivi** che restano aperti.

> ⚠️ **Virgolette.** In PowerShell le virgolette doppie espandono le variabili PowerShell (`"$HOME"`). Quando passi un comando a bash con `wsl ... -- bash -c`, usa le virgolette **singole**, come negli esempi di 4.3.

#### **4.6. I comandi essenziali di bash**

Salvo indicazione diversa: **bash in WSL**, utente normale, dalla cartella del progetto.

- **`pwd`** (*print working directory*) stampa la cartella in cui sei. Atteso: `/mnt/c/Users/nabis/Developer/cybersec_unimi_ssri2.0/lessons/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C`.
- **`cd <cartella>`** (*change directory*) cambia cartella; `cd ..` sale di un livello, `cd ~` torna alla home. Se va bene non stampa nulla; se sbagli nome: `No such file or directory`.
- **`ls`** (*list*) elenca la cartella. Nel progetto vedi (*reale*, 7/12/2026) `Makefile README.md build conf imunes note relazione src test wiki`; `ls build` mostra i dieci `.o`, `crouter` e, se hai usato lo script IMUNES in questa copia, `crouter_static`. `ls -l` aggiunge permessi, proprietario, dimensione e data.
- **`cat <file>`** stampa il file. `cat conf/r1.conf` mostra due commenti e le righe `interface eth1 10.0.1.1/24 rip`, `interface eth2 10.0.12.1/30 rip`, `interface eth3 10.0.14.1/30 rip`.
- **`less <file>`** mostra un file lungo a pagine: Spazio e frecce per scorrere, `/parola` per cercare, **`q` per uscire**.
- **`grep <testo> <file>`** stampa le righe che contengono il testo; `-n` aggiunge il numero di riga. Esempio *reale*:

  ```text
  $ grep -n "socket(" src/netio.c
  18:    /* socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL))
  25:    int fd = socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL));
  ```

- **`man <comando>`** (*manual*) apre il manuale ufficiale, che si sfoglia come `less`. Le sezioni contano: 2 = chiamate di sistema (`man 2 socket`), 7 = concetti (`man 7 packet`), 8 = comandi di amministrazione (`man 8 ip-netns`).
- **`sudo <comando>`** (*superuser do*) esegue un comando come root chiedendo la password del tuo utente Ubuntu (sezione 7.5).
- **`ip`** è il coltellino svizzero della rete in Linux: `ip -br addr` elenca interfacce e indirizzi in forma breve; `ip netns list` elenca i namespace; `ip netns exec <ns> <comando>` esegue un comando dentro un namespace (sezione 8).
- **`ping <ip>`** manda messaggi ICMP *Echo Request* ([capitolo 01, sezione 6](01-protocolli-e-sistema.md#%2A%2A6.%20ICMP,%20ping%20e%20traceroute%2A%2A)); `-c 4` = quattro tentativi e poi stop, altrimenti continua fino a Ctrl-C.
- **`traceroute -n <ip>`** elenca i router attraversati mandando pacchetti con [TTL](01-protocolli-e-sistema.md#%2A%2A4.3.%20Il%20TTL%2A%2A) 1, 2, 3…; `-n` mostra solo gli IP. Il meccanismo è nel [capitolo 01, 6.4](01-protocolli-e-sistema.md#%2A%2A6.4.%20Come%20funziona%20traceroute%2A%2A).
- **`tcpdump`** cattura e stampa i pacchetti di un'interfaccia. Nella demo, come root: `ip netns exec r2 tcpdump -ni eth0 udp port 520` mostra il traffico RIP che arriva a R2 da crouter. Si ferma con Ctrl-C.
- **`kill`, `pkill`, `pgrep`, Ctrl-C** gestiscono i processi (sezione 7).

**Esercizio 4.1.** Per ogni comando indica in quale shell va scritto: (a) `wsl -d Ubuntu-22.04 -u root`; (b) `make`; (c) `kill -USR1 $(pgrep -x crouter)`; (d) `code "C:\Users\nabis\Developer\router_ipv4_C.code-workspace"`; (e) `exit` per tornare a Windows.

> [!success] Soluzione 4.1
> Il criterio è: chi deve eseguire il programma? (a) `wsl` è un programma di Windows: **PowerShell**. (b) `make` è un programma Linux e lavora sui file del progetto: **bash** in WSL. (c) `pgrep` e `$( … )` sono di bash: **bash** in WSL, come root, perché il processo crouter appartiene a root. (d) `code` apre VS Code su Windows: **PowerShell**. (e) `exit` chiude la shell in cui sei: si scrive in **bash** e ti riporta a PowerShell.

### **5. Percorsi Windows e percorsi Linux**

#### **5.1. Due nomi per la stessa cartella**

Il clone vive sotto `Developer` nel filesystem Windows. Da Windows il percorso inizia con `C:\Users\...`. In Bash WSL il volume C: è normalmente montato sotto `/mnt/c`. I nomi con spazi vanno racchiusi tra virgolette. Verifica prima con `pwd` e `ls` di essere nella directory che contiene `Makefile`, `src` e `test`. Una copia di prova nel filesystem Linux è un'altra directory e potrebbe avere file diversi. Prima della compilazione controlla sempre da quale copia stai leggendo.

### **6. Compilare con gcc e make**

Dalla radice del progetto, in Bash WSL o nella VM Ubuntu del Mac, esegui `make`. Il [Makefile](../Makefile) descrive quali file compilare, quali oggetti collegare e dove scrivere il binario. Il risultato atteso è `build/crouter`. Correggere una configurazione RIP modifica il comportamento della demo anche quando il binario non viene ricompilato, perché i file di configurazione sono letti quando i processi partono.

### **7. Processi e privilegi in pratica**

Il binario è un file. Quando lo esegui nasce un processo, con un PID e descrittori propri. Le socket a livello link e la gestione dei namespace richiedono privilegi appropriati. Usa la shell della distribuzione destinata al laboratorio e controlla con `id` quale utente la sta eseguendo. Mantieni le prove nella topologia locale. La stampa della RIB avviene nel log del processo che ha ricevuto il segnale.

### **8. Network namespace e veth in pratica**

Il namespace di rete dà ai processi una vista separata di interfacce e rotte. Una coppia veth collega due estremità virtuali. Un frame trasmesso da un'estremità arriva all'altra. Lo script [topo.sh](../test/topo.sh) usa questi oggetti per rappresentare i link. In Bash WSL, durante un esperimento attivo, `ip netns list` mostra i namespace e `ip netns exec pc1 ip addr` ispeziona le interfacce come le vede pc1.

### **9. FRRouting nel laboratorio WSL**

La suite FRR fa girare RIP sui router vicini. crouter gestisce R1. Se ti interessa l'IP assegnato a un'interfaccia dal kernel, guarda `ip addr` nel nodo pertinente. Se ti interessa ciò che crouter ha appreso, leggi la RIB del suo processo. Questa distinzione spiega perché un solo comando lanciato su Windows non può descrivere tutta la topologia.

### **10. La demo su WSL passo per passo**

In **PowerShell**, verifica che la distribuzione usi WSL **versione 2**. Poi entra nella distribuzione direttamente dalla cartella del progetto. Adatta il nome `Ubuntu-22.04` se `wsl -l -v` mostra un nome diverso. [Comandi WSL di Microsoft](https://learn.microsoft.com/en-us/windows/wsl/basic-commands).

```powershell
wsl -l -v
$project = Join-Path $env:USERPROFILE 'Developer\cybersec_unimi_ssri2.0\lessons\cybersecurity\anno2\5_Reti di Calcolatori\Progetti\router_ipv4_C'
wsl -d Ubuntu-22.04 --cd "$project"
```

Ora sei in **Bash WSL**. Verifica che il percorso inizi con `/mnt/c/` e che ci sia il Makefile. Se la distribuzione è nuova, installa le dipendenze Linux elencate nella sezione 15.4 per la demo. FRR, nome del pacchetto incluso, viene dalla distribuzione guest.

```bash
uname -sr
pwd
test -f Makefile && test -f test/demo.sh
make
sudo bash test/demo.sh
cat relazione/cattura/ultima/riepilogo.txt
```

Lo script attende l'apprendimento della rotta e del percorso di ritorno, prova il ping e il traceroute, mostra un annuncio RIPv2 ricevuto da FRR e fa cadere il link R2–R3. Nelle evidenze verifica il passaggio via R4 e il ritorno via R2. Alla fine la demo smonta la topologia. Per osservare i nodi dopo lo script, usa `sudo bash test/demo.sh --keep` e poi `sudo bash test/topo.sh down`. Il [capitolo 08](08-demo-e-guasto.md) spiega come interpretare il guasto e le catture.

### **11. IMUNES nella VM del laboratorio**

Per leggere le porte e gli IPv4 di R1 sul disegno, vedi [R1-crouter in IMUNES e WSL](r1-imunes-e-wsl.md).

Apri la VM Ubuntu in VirtualBox. Nel guest apri un terminale Bash nella copia del progetto riservata alla prova. IMUNES presenta nodi e link su una tela. Apri `imunes/topo-v2.imn`, avvia l'esperimento con **Execute** e dalla radice esegui `bash imunes/deploy_crouter.sh` secondo i prerequisiti della [procedura IMUNES](../imunes/README.md). Poi apri il terminale del nodo R1 e lancia `/crouter -c /r1.conf -v` una sola volta. Il terminale di pc1 è il punto da cui provare il ping. **Terminate** chiude l'esperimento.

### **12. Il collaudo del 7 dicembre, che cosa cambia rispetto a WSL**

In IMUNES i segmenti passano attraverso Open vSwitch e le interfacce di R1 hanno nomi diversi da quelli in WSL. Lo script usa quindi una configurazione dedicata e applica a runtime la preferenza di R4. Vedi il [confronto delle misure](08-demo-e-guasto.md), soprattutto il guasto simulato ai due capi. Il comportamento osservato dipende anche da come il laboratorio emula il link.

### **13. Scheda dei comandi**

| Dove | Che cosa eseguire | Verifica rapida |
|---|---|---|
| PowerShell su Windows | `wsl -l -v` e il comando di ingresso della sezione 10 | distribuzione WSL 2 |
| Terminale macOS | [comando di ingresso in Lima](#%2A%2A15.3.%20Avvio%20della%20VM%20gi%C3%A0%20preparata%2A%2A) | prompt del guest con `lima-crouter` |
| Bash WSL o Bash Lima | `make` e `sudo bash test/demo.sh`, dalla cartella del progetto | `build/crouter` e `relazione/cattura/ultima/riepilogo.txt` |
| Guest Linux con IMUNES | avvio della topologia, deploy e prova nei nodi | sei nodi, ping tra pc1 e pc2 |
| Dopo una prova lasciata attiva | `sudo bash test/topo.sh down` per i namespace o `sudo imunes -b -e orale` per l'esperimento CLI `orale` | topologia smontata |

### **14. Riepilogo, domande e soluzioni**

**Perché il terminale di pc1 ha una vista diversa da quello di R1?** Perché il processo gira nel contesto di rete del rispettivo nodo. **Perché un binario compilato in WSL non va automaticamente bene per ogni nodo IMUNES?** Perché i nodi usano un ambiente Linux distinto con le proprie librerie. Il deploy collaudato usa un binario statico. **Che cosa controlli prima dell'orale?** Posizione del clone, build, avvio della topologia, convergenza, una prova di traffico e la chiusura dell'esperimento.

---

### **15. Il laboratorio su MacBook Air con Apple Silicon**

#### **15.1. Perché ho portato il laboratorio sul Mac**

Mi sposto spesso per Milano con il MacBook Air nello zaino. Il portatile Windows rimane quasi sempre a casa. Dopo aver preparato e provato il progetto su Windows, mi è venuto naturale rendere disponibile lo stesso laboratorio sul computer che uso quando sono in giro. Così posso studiare in Obsidian, ricompilare crouter e ripetere sullo stesso portatile la prova che mostrerò alla discussione.

Il porting riguarda **l'ambiente di esecuzione**. Ho compilato dal commit `f869ecf3` gli stessi file in [`src/`](../src/main.c), con lo stesso [Makefile](../Makefile), e ho eseguito lo stesso [script della demo](../test/demo.sh) con le stesse [configurazioni di laboratorio](../conf/r1.conf). Il binario prodotto nella VM del Mac è Linux ARM64. Il compilatore produce il binario per il guest su cui viene eseguito. Il comportamento da verificare è lo stesso sui due portatili anche quando cambiano architettura, versione del kernel, compilatore e tempi di convergenza di FRR.

macOS ospita l'editor, Obsidian e il Terminale. Lima usa il driver `vz`, basato su Apple Virtualization.framework, per far girare Ubuntu minimale ARM64 sul processore Apple Silicon. Il kernel **del guest** offre `AF_PACKET`, le socket raw, i namespace di rete e le coppie `veth` richieste dalla prova. Il kernel di macOS continua a gestire le applicazioni e la rete dell'host. La compilazione e la topologia si svolgono nel guest. [Documentazione di Lima e del driver VZ](https://lima-vm.io/docs/config/vmtype/vz/).

| Operazione | Windows | MacBook Air M4 |
|---|---|---|
| Aprire la wiki | Obsidian sul clone Windows | Obsidian sul vault Git di macOS |
| Avviare il terminale Linux | PowerShell → WSL2 | Terminale macOS → Lima |
| Trovare i sorgenti della demo | Il clone Windows visto sotto `/mnt/c` | Una copia del progetto in `~/crouter` sul disco Ubuntu |
| Compilare e provare | Ubuntu 22.04 su WSL2, gcc 11.4, FRR 8.1 | Ubuntu 24.04 minimale ARM64, gcc 13.3, FRR 8.4.4 |
| Creare i sei nodi della demo | `test/topo.sh` usa namespace e `veth` in Linux | Lo stesso script usa namespace e `veth` nel guest Linux |
| Eseguire IMUNES | VM VirtualBox del laboratorio, anche con GUI | Nella VM Lima, da terminale o con la GUI via noVNC. Docker e Open vSwitch girano nel guest |

Durante la preparazione ho fatto anche una prima prova in un container Ubuntu ARM64 su Docker Desktop per verificare rapidamente la compatibilità. L'ambiente da usare per la presentazione è la **VM dedicata Lima**. Ha un disco e un kernel propri. I nodi Docker di IMUNES condividono quel kernel Linux e sono contenuti nella VM. Docker Desktop su macOS può restare chiuso per entrambe le prove nella VM.

#### **15.2. Dove sono i file e come riconoscere il terminale**

Nel **Terminale macOS** puoi aprire l'indice Markdown in VS Code. In Obsidian, nello stesso vault, segui `lessons → cybersecurity → anno2 → 5_Reti di Calcolatori → Progetti → router_ipv4_C → wiki → README`.

```bash
repo="$HOME/Developer/cybersec_unimi_ssri2.0"
rel='lessons/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C'
open -a "Visual Studio Code" "$repo/$rel/wiki/README.md"
```

La copia verificata per il primo collaudo era il worktree `cybersec_unimi_ssri2.0-main` al commit `f869ecf3`. La wiki è stata poi resa disponibile anche nel vault originale. Se Obsidian mostra una versione vecchia, controlla il nome del vault e il percorso effettivo del file. Il clone e un worktree collegato condividono lo storico Git, ma ciascuno ha i propri file sul disco. Controlla il commit con `git -C "$repo" rev-parse --short HEAD` e le modifiche locali con `git -C "$repo" status --short`.

Nel **guest Ubuntu**, `$HOME` è la home dell'utente Linux e `pwd` deve mostrare la cartella `~/crouter` dopo il `cd`. Se il prompt contiene `lima-crouter`, sei già nella VM. Il comando `open -a` e il percorso `~/Developer/…` appartengono al Mac. Per leggere l'indice dalla shell Linux puoi usare `less wiki/README.md` e uscire dal lettore con `q`. Un controllo rapido è `uname -s`: risponde `Darwin` su macOS e `Linux` nel guest.

#### **15.3. Avvio della VM già preparata**

Esegui questo blocco nel **Terminale macOS**, da qualsiasi cartella. La prima riga indica a Lima dove si trova lo stato della VM, la seconda avvia l'istanza se è spenta e poi apre la shell Linux.

```bash
export LIMA_HOME="$HOME/Developer/crouter-mac-vm/state"
"$HOME/Developer/crouter-mac-vm/lima/bin/limactl" shell --start --workdir / crouter
```

I prossimi comandi si eseguono invece **nella VM**. `uname -sm` deve mostrare `Linux aarch64`. Il file di revisione identifica lo snapshot usato per la demo. La copia del collaudo è stata estratta con `git archive` dal commit indicato, con verifica SHA-256 dell'archivio trasferito. Per questo nella cartella del guest si legge il file di revisione e nel clone host si usa `git rev-parse`.

```bash
cd "$HOME/crouter"
uname -sm
cat "$HOME/crouter-revision"
test -f Makefile && test -f test/demo.sh
make
```

Se non hai cambiato i sorgenti, `make` può indicare che la build è già aggiornata. Per mostrare la compilazione di tutti i file C puoi usare `make -B`. La build è stata provata senza warning. La demo funziona con i pacchetti già installati e il traffico di prova resta nella topologia virtuale. Per chiudere la sessione usa `exit` nella VM. Per spegnere la VM usa il comando seguente nel **Terminale macOS**.

```bash
export LIMA_HOME="$HOME/Developer/crouter-mac-vm/state"
"$HOME/Developer/crouter-mac-vm/lima/bin/limactl" stop crouter
```

#### **15.4. Ricostruzione dell'ambiente Mac da zero**

Questa procedura serve su un altro Mac Apple Silicon o se si deve ricostruire il laboratorio. La VM già pronta si avvia con la procedura precedente.

1. Installa Lima dalla [distribuzione ufficiale](https://lima-vm.io/docs/installation/). Nel collaudo è stata usata la versione 2.3.1, estratta in `~/Developer/crouter-mac-vm/lima`. Con un'installazione di sistema si può usare direttamente `limactl` se è nel `PATH`.
2. Usa la [cloud image minimale Ubuntu 24.04 ARM64](https://cloud-images.ubuntu.com/minimal/releases/noble/release/). La versione scaricata per la prova era circa **200 MiB**. Per una nuova installazione scegli l'immagine ARM64 e il suo SHA-256 dallo stesso catalogo ufficiale. Verifica che il digest corrisponda al file che scarichi. Il digest della prova era `2918d259f1cf0139b452a6c77d780bda5bffd32368f9065931273947737910f7`.
3. Crea una nuova istanza `crouter` sul driver `vz`. L'esempio riproduce le impostazioni collaudate. Nel campo `digest` sostituisci il segnaposto con il checksum dell'immagine scelta. Usa un percorso breve per `LIMA_HOME`, perché anche i socket di controllo usano quel percorso.

```yaml
vmType: vz
arch: aarch64
images:
- location: "https://cloud-images.ubuntu.com/minimal/releases/noble/release/ubuntu-24.04-minimal-cloudimg-arm64.img"
  arch: aarch64
  digest: "sha256:<SHA-256 dell'immagine>"
cpus: 2
memory: "3GiB"
disk: "12GiB"
mounts: []
containerd:
  system: false
  user: false
ssh:
  loadDotSSHPubKeys: false
portForwards:
- ignore: true
  guestIP: "0.0.0.0"
  proto: any
  guestPortRange: [1, 65535]
```

Salva la configurazione come `crouter.yaml` e lancia questi comandi da **macOS**, nella cartella del file YAML. Se usi il binario portatile, sostituisci `limactl` con il percorso usato nella sezione precedente.

```bash
export LIMA_HOME="$HOME/Developer/crouter-mac-vm/state"
limactl validate crouter.yaml
limactl start --name=crouter --tty=false crouter.yaml
limactl shell --workdir / crouter
```

La VM usa un disco sparso. I **12 GiB** sono la capacità virtuale assegnata al guest. Sul Mac il file del disco occupava **2,42 GiB** dopo il collaudo, con **3,31 GiB** complessivi contando Lima e la cache. Sono misure di quell'installazione. Database Docker, immagini e aggiornamenti possono far crescere i blocchi effettivamente allocati.

Al primo avvio, lascia terminare l'inizializzazione della cloud image. Poi installa gli strumenti nel **guest Ubuntu**, con accesso a Internet. Per la sola demo bastano compilatore, FRR e strumenti Linux. Docker e Open vSwitch si installano a parte per IMUNES.

```bash
sudo apt-get update
sudo apt-get install --no-install-recommends \
  gcc libc6-dev make frr iproute2 iputils-ping traceroute \
  tcpdump ethtool procps python3 curl ca-certificates
sudo systemctl disable --now frr.service
```

`topo.sh` avvia istanze FRR distinte nei namespace di R2, R3 e R4. In una VM dedicata alla demo il servizio FRR generale del guest può restare spento. Se `apt` dice che il lock è occupato durante il primo avvio, attendi l'inizializzazione e riprova dopo che il processo ha finito.

Per trasferire una copia verificabile, usa il blocco seguente nel **Terminale macOS**. Scegli un commit già presente nel clone host. Questo comando crea `~/crouter` nel guest soltanto se la cartella non esiste già. Per provare un'altra revisione su una VM in uso, estraila in una cartella separata e conserva la copia collaudata fino a quando la nuova gira.

```bash
export LIMA_HOME="$HOME/Developer/crouter-mac-vm/state"
ctl="$HOME/Developer/crouter-mac-vm/lima/bin/limactl"
repo="$HOME/Developer/cybersec_unimi_ssri2.0"
rel='lessons/cybersecurity/anno2/5_Reti di Calcolatori/Progetti/router_ipv4_C'
rev="$(git -C "$repo" rev-parse 'f869ecf3^{commit}')"
staging="$(mktemp -d)"
git -C "$repo" archive "$rev:$rel" > "$staging/crouter.tar"
digest="$(shasum -a 256 "$staging/crouter.tar" | awk '{print $1}')"

"$ctl" shell --workdir / crouter bash -ec '
  archive="$(mktemp)"
  trap '\''rm -f -- "$archive"'\'' EXIT
  cat > "$archive"
  printf "%s  %s\n" "$1" "$archive" | sha256sum -c
  mkdir "$HOME/crouter"
  tar -xf "$archive" -C "$HOME/crouter"
  printf "%s\n" "$2" > "$HOME/crouter-revision"
' bash "$digest" "$rev" < "$staging/crouter.tar"
```

`git archive` copia i file registrati in quel commit. I file modificati e non committati nel vault, il vecchio binario e i log di prove locali restano sul computer in cui sono stati prodotti. Questo rende esplicito esattamente il punto di partenza del laboratorio. I mount macOS sono disabilitati nella configurazione mostrata sopra.

#### **15.5. Prova completa e lettura dei risultati**

Esegui il blocco nella **VM Lima**, da qualsiasi cartella del guest. Per Windows lo stesso script si lancia dalla radice del progetto in **Bash WSL**. Il comando di avvio da PowerShell è nella sezione 10.

```bash
cd "$HOME/crouter"
make
sudo bash test/demo.sh
cat relazione/cattura/ultima/riepilogo.txt
```

`sudo` serve alla demo per creare i namespace, configurare le interfacce e aprire i socket grezzi. `make` si può eseguire come utente normale. `test/demo.sh` prepara i sei nodi, avvia FRR e crouter, aspetta le rotte, prova il piano dati e ripete il traffico durante il guasto. La cartella standard `relazione/cattura/ultima/` viene riscritta a ogni prova. Conserva le catture a cui tieni cambiando destinazione con `sudo env OUT="$(mktemp -d)" bash test/demo.sh`, oppure copiandole prima di ripetere lo script.

| Controllo | Collaudo su Mac in Lima, 8 dicembre 2026 |
|---|---|
| Ambiente | Linux aarch64, kernel 6.8.0-151, gcc 13.3.0, FRR 8.4.4 |
| Prima del guasto | Convergenza iniziale via R2, ping 4/4 e traceroute completo con R1 al primo hop |
| Frame a R1 | Echo Request visto su due interfacce, MAC riscritti, TTL da 64 a 63 |
| Interoperabilità | Annuncio RIPv2 da R1 ricevuto su R2 e rotta per la LAN di pc1 visibile in FRR |
| Link R2–R3 abbassato | Rotta via R4 dopo 5,2 s. Intervallo massimo tra due risposte al ping 5,4 s |
| Link R2–R3 ripristinato | Rotta nuovamente via R2 dopo 5,0 s |
| Verifiche aggiuntive | ICMP per TTL scaduto e rete irraggiungibile, HTTP 200, coda ARP e consegna dopo la risoluzione |
| Fine | Namespace della demo rimossi e nessun processo crouter rimasto |

I tempi descrivono una singola esecuzione e dipendono da quando arrivano gli aggiornamenti RIP. Il risultato da mostrare è la sequenza **R2 → R4 → R2**, con la rotta verso `10.0.4.0/24` che cambia next-hop. Le [evidenze Windows](../relazione/cattura/run1/riepilogo.txt) sono state raccolte il giorno precedente in WSL. Il [capitolo 08](08-demo-e-guasto.md) spiega come leggere log e catture della stessa demo Linux.

Per una dimostrazione interattiva, avvia `sudo bash test/demo.sh --keep` nel guest dedicato. Dopo lo script puoi leggere la RIB, vedere il traffico o rilanciare lo scenario di guasto. Questi comandi usano la sola topologia di laboratorio.

```bash
sudo ip netns list
sudo pkill -USR1 -x crouter
sudo tail -25 /tmp/crouter.log
sudo ip netns exec pc1 ping -c 4 10.0.4.100
sudo bash test/scenari/guasto_link.sh
sudo bash test/topo.sh down
```

Durante un'interruzione manuale, prima di rifare la prova usa `sudo bash test/topo.sh down` e verifica con `sudo ip netns list`. Esegui una prova per volta. In particolare, chiudi l'esperimento IMUNES prima di avviare la demo a namespace nella stessa VM.

#### **15.6. IMUNES ARM64 nel guest Lima**

Sul Mac ho collaudato IMUNES 3.0.0b (revisione `23e62a1bd`) **in modalità batch da terminale**, con Open vSwitch 3.3.9 e FRR 10.7.1 dentro i nodi. Su Windows la VM VirtualBox del laboratorio permette anche di mostrare la topologia con la GUI. Questa sezione descrive la CLI. Per aprire il layout condiviso e usare le console da GUI segui la [sezione 15.8](#%2A%2A15.8.%20Interfaccia%20grafica%20IMUNES%20sui%20due%20portatili%2A%2A).

Per predisporre IMUNES su una **nuova VM dedicata** Ubuntu ARM64, installa nel guest i pacchetti aggiuntivi e controlla che il kernel abbia i moduli richiesti. Se manca un modulo, controlla i pacchetti del kernel della distribuzione. Su Ubuntu la disponibilità dei moduli aggiuntivi dipende dal kernel installato.

```bash
sudo apt-get install --no-install-recommends \
  git docker.io openvswitch-switch tcl tcllib jq kmod
sudo systemctl enable --now docker.service openvswitch-switch.service
sudo modprobe openvswitch
sudo modprobe sch_netem
sudo ovs-vsctl show
git clone https://github.com/imunes/imunes.git "$HOME/imunes-source"
git -C "$HOME/imunes-source" switch --detach 23e62a1bd88c4c43e1f53a31d5e4aa2ebdeccd8d
sudo make -C "$HOME/imunes-source" install
```

Il template dei nodi è un'immagine distinta dal guest Ubuntu. Nel collaudo il tag ufficiale `arm64` pubblicava l'immagine Linux ARM64 e il tag remoto `latest` pubblicava AMD64. IMUNES a quella revisione cerca il nome `imunes/template:latest`. Perciò nel motore Docker **della VM dedicata** ho scaricato la versione ARM64 verificata e le ho assegnato localmente anche il nome richiesto da IMUNES. [Requisiti IMUNES](https://github.com/imunes/imunes/blob/master/README.md) · [Tag ufficiali dei nodi](https://hub.docker.com/r/imunes/template/tags).

```bash
image='imunes/template@sha256:d688c644b7b2f21015b5492367762e5eaae71304417d27d254080fddf5b1038d'
sudo docker pull --platform linux/arm64 "$image"
sudo docker tag "$image" imunes/template:latest
sudo docker image inspect imunes/template:latest --format '{{.Os}}/{{.Architecture}}'
```

Il risultato atteso è `linux/arm64`. La VM già preparata contiene il template e ha i servizi abilitati. Per ripetere la prova, entra nella copia del progetto nel **guest Ubuntu**. Gli esempi usano l'identificatore di esperimento `orale`. Avvia un solo esperimento alla volta, perché [`deploy_crouter.sh`](../imunes/deploy_crouter.sh) cerca i nodi tramite i suffissi `.n0`, `.n1`, `.n4` e `.n5`.

```bash
cd "$HOME/crouter"
sudo imunes -b -e orale imunes/topo.imn
sudo bash imunes/deploy_crouter.sh
sudo docker exec -d orale.n1 sh -c 'exec /crouter -c /r1.conf -v >/tmp/crouter-orale.log 2>&1'
sudo docker exec orale.n1 tail -20 /tmp/crouter-orale.log
```

Il deploy produce il binario statico nel guest ARM64, lo copia in R1, configura le rotte di default dei PC e applica l'offset RIP su R4. Avvia crouter una sola volta nel nodo `orale.n1`. Attendi la convergenza prima di lanciare il ping. `orale.n0` è pc1 e `10.0.4.100` è pc2.

```bash
sudo docker exec orale.n0 ping -c 4 10.0.4.100
sudo docker exec orale.n0 traceroute -n -I 10.0.4.100
```

Per simulare il guasto in IMUNES abbassa **entrambi** i capi di R2–R3. Nei namespace della demo principale basta abbassare un estremo della coppia `veth`. Con Open vSwitch i due capi sono collegati attraverso lo switch e l'altro estremo può rimanere attivo. Aspetta che il percorso via R4 sia utilizzabile in entrambe le direzioni prima di rifare ping e traceroute.

```bash
sudo docker exec orale.n2 ip link set eth1 down
sudo docker exec orale.n3 ip link set eth0 down
sudo docker exec orale.n1 tail -20 /tmp/crouter-orale.log
```

Per ripristinare il link riattiva le due interfacce, aspetta il ritorno via R2 e rifai i test dal nodo pc1. Per vedere la RIB corrente, invia `SIGUSR1` al processo dentro R1 e leggi il log. Quando hai finito, smonta l'esperimento dal guest.

```bash
sudo docker exec orale.n2 ip link set eth1 up
sudo docker exec orale.n3 ip link set eth0 up
sudo docker exec orale.n1 pkill -USR1 -x crouter
sleep 1
sudo docker exec orale.n1 tail -25 /tmp/crouter-orale.log
# Dopo la riconvergenza
sudo docker exec orale.n0 traceroute -n -I 10.0.4.100
sudo imunes -b -e orale
```

Sul Mac sono stati verificati sei nodi, sei link, il passaggio via R4 e il ritorno via R2. Il ping ha risposto 4/4 in ognuno dei tre stati **dopo** la rispettiva convergenza. Lo smontaggio ha rimosso i container dell'esperimento.

#### **15.7. Tenere allineati i due portatili e preparare l'orale**

GitHub è il riferimento condiviso. Ogni computer può tenere il proprio clone di lavoro e Obsidian può aprire quello locale. Le VM usano copie di esecuzione identificabili da un commit. Una modifica alla wiki si integra su GitHub e si recupera dall'altro computer. Una modifica ai sorgenti o alle configurazioni va trasferita e ricompilata anche nei guest in cui si vuole provarla. Il binario Linux e le misure di una singola esecuzione appartengono all'ambiente che li ha prodotti.

Prima di aggiornare un clone, esegui `git fetch origin`, poi `git status --short --branch` e `git rev-list --left-right --count HEAD...origin/main`. Se sei sul `main` locale, la copia di lavoro è pulita e il ramo può avanzare senza divergenze, `git merge --ff-only origin/main` applica l'aggiornamento. Se ci sono modifiche locali o commit unici, preservali e riconcilia la storia prima di avanzare. Il worktree di appoggio serve a consultare o provare un commit separato. La sua utilità finisce quando il checkout di lavoro ha ricevuto l'aggiornamento e hai verificato che il worktree non contiene lavoro da conservare.

> 📌 **Come lo racconto al docente.** «Ho preparato il progetto su Windows con WSL2. Siccome a Milano porto quasi sempre il MacBook, ho riprodotto il laboratorio anche lì con Ubuntu ARM64 in Lima. Compilo gli stessi sorgenti con lo stesso Makefile. Dentro il guest Linux creo sei namespace collegati da interfacce virtuali. Mostro la rotta iniziale via R2, il guasto del link e il passaggio via R4, poi ripristino il link. Ho provato la stessa topologia anche in IMUNES, con Docker e Open vSwitch dentro la VM.»

**Prova generale.** Parti dalla VM spenta, apri prima la wiki su macOS, poi entra nel guest. Verifica `uname -sm`, posizione del progetto e revisione. Esegui la build e la demo. Mostra nella cattura il frame prima e dopo R1, poi le tre righe della RIB che provano R2, R4 e il ritorno via R2. Chiudi la topologia. Su Windows ripeti gli stessi passaggi in WSL2 e tieni la VM VirtualBox pronta se vuoi mostrare IMUNES con la GUI.

**Domanda di controllo.** Perché riusciamo a compilare gli stessi sorgenti su Mac e Windows, pur compilando in ambienti diversi?

> [!success] Soluzione
> In entrambi i casi `gcc` e crouter lavorano in Linux. Il sistema host avvia il guest e fornisce la CPU virtuale. Il guest offre le API usate dal programma. Il binario viene ricompilato per la sua architettura. La dimostrazione della correttezza riguarda inoltro, annunci e scelta delle rotte. Le misure di tempo descrivono l'esecuzione di un ambiente specifico.

#### **15.8. Interfaccia grafica IMUNES sui due portatili**

Il file da aprire su entrambi i dispositivi è [`imunes/topo-v2.imn`](../imunes/topo-v2.imn). La v2 conserva la rete originale in un canvas 1732 × 757. In R1 gli indirizzi IPv4 sono quelli di crouter in [`imunes/r1.conf`](../imunes/r1.conf), quindi il diagramma mostra le interfacce del nodo senza assegnare quegli IP al kernel.

Su **Windows**, apri IMUNES dalla VM VirtualBox e carica il file dal filesystem Linux della VM. Sul **Mac**, lancia `bash imunes/mac-gui.sh start topo-v2.imn` dal checkout macOS e apri il link locale nel browser. Il desktop grafico gira nel guest Lima e arriva al Mac attraverso il tunnel SSH, senza richiedere XQuartz per questa configurazione. Il [README IMUNES](../imunes/README.md) contiene i prerequisiti e i comandi completi.

Nelle due GUI usa **Experiment → Execute** e aspetta che siano pronti tutti e sei i nodi. Apri una console con clic destro sul nodo → **Shell window → bash**. Da un terminale del guest fai il deploy, controlla i gateway dei PC e avvia crouter dentro R1 una volta sola. Durante il guasto abbassa entrambe le estremità R2–R3. Dopo ciascun cambio aspetta che convergano sia la RIB di R1 sia la rotta di ritorno di R3. In chiusura usa **Experiment → Terminate**.

Il collaudo Mac in GUI ha aperto il layout v2, mostrato i nodi al 100% e aperto la console di pc1. Nell’esperimento con la v2 sono stati verificati il percorso iniziale via R2, il passaggio via R4, il ritorno via R2 e lo smontaggio. Il percorso a namespace resta disponibile con `test/demo.sh`: WSL2 su Windows e Ubuntu in Lima sul Mac.
