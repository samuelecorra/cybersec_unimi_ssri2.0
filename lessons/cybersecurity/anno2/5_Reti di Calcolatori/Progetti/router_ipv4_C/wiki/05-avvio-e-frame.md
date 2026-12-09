# **Capitolo 05 — Dall'avvio al frame in ingresso**

I nomi delle porte e i MAC degli esempi di questo capitolo appartengono alla demo con namespace Linux (WSL o Lima). In IMUNES i link e gli IPv4 sono gli stessi, mentre R1 usa `eth0` verso pc1, `eth1` verso R2 ed `eth2` verso R4. Vedi [R1-crouter in IMUNES e WSL](r1-imunes-e-wsl.md).

[← Indice](README.md) · Prerequisiti: [capitolo 00](00-fondamenti-reti.md), [capitolo 01](01-protocolli-e-sistema.md), [capitolo 02](02-c-per-reti.md) · Tempo: 2–2,5 ore, in due sedute · Capitolo successivo: [06 — Come il router decide e inoltra](06-inoltro.md)

> 💡 **Come usare questo capitolo.** Da qui in avanti si legge il **codice** di crouter. Seguiamo il programma in ordine causale: dal momento in cui premi Invio fino al momento in cui un frame appena arrivato viene consegnato al modulo giusto. Alla fine dovresti saper rispondere a tre domande: **chi chiama chi**, **quale stato tiene in memoria il programma** e **come si riconosce ogni passo nel log**.
>
> - **Prima lettura (60 minuti):** la [mappa dell'avvio](#%2A%2A1.2.%20La%20mappa%20delle%20chiamate%20all'avvio%2A%2A), [lo stato dopo la configurazione](#%2A%2A3.6.%20Lo%20stato%20che%20ne%20risulta%2A%2A), [netio_open](#%2A%2A4.%20netio_open,%20un%20socket%20per%20interfaccia%2A%2A) fino a 4.1, [un giro del ciclo degli eventi](#%2A%2A7.3.%20Un%20giro%20del%20ciclo%20passo%20per%20passo%2A%2A) e [le decisioni di handle_frame](#%2A%2A9.2.%20Le%20decisioni%20in%20ordine%2A%2A).
> - **Seconda seduta (60–90 minuti):** tutto il resto, con gli esercizi.
>
> I concetti di rete (frame, MAC, maschera, TTL, checksum, ARP, ICMP, multicast) sono spiegati nei capitoli [00](00-fondamenti-reti.md) e [01](01-protocolli-e-sistema.md); le funzioni e le macro del C (`socket`, `select`, `htons`, `memcpy` e le altre) nel [capitolo 02](02-c-per-reti.md). Qui li richiamiamo con un link e ci concentriamo su **che cosa fa ogni funzione di crouter, con quali valori, chi la chiama e chi usa il risultato**. Gli output sono **reali** dove è scritto *reale*, con la fonte, e **illustrativi** dove è scritto *esempio*.

### **Indice del capitolo**

1. [La topologia di riferimento e la mappa dell'avvio](#%2A%2A1.%20La%20topologia%20di%20riferimento%20e%20la%20mappa%20dell'avvio%2A%2A)
2. [main e gli argomenti](#%2A%2A2.%20main%20e%20gli%20argomenti%2A%2A)
3. [config_load, dal file di testo allo stato](#%2A%2A3.%20config_load,%20dal%20file%20di%20testo%20allo%20stato%2A%2A)
4. [netio_open, un socket per interfaccia](#%2A%2A4.%20netio_open,%20un%20socket%20per%20interfaccia%2A%2A)
5. [Le rotte iniziali e l'avvio di RIP](#%2A%2A5.%20Le%20rotte%20iniziali%20e%20l'avvio%20di%20RIP%2A%2A)
6. [I segnali](#%2A%2A6.%20I%20segnali%2A%2A)
7. [Il ciclo degli eventi](#%2A%2A7.%20Il%20ciclo%20degli%20eventi%2A%2A)
8. [netio_recv, che cosa arriva a crouter](#%2A%2A8.%20netio_recv,%20che%20cosa%20arriva%20a%20crouter%2A%2A)
9. [handle_frame, lo smistamento](#%2A%2A9.%20handle_frame,%20lo%20smistamento%2A%2A)
10. [Chi possiede quale stato](#%2A%2A10.%20Chi%20possiede%20quale%20stato%2A%2A)
11. [L'arresto](#%2A%2A11.%20L'arresto%2A%2A)
12. [Riepilogo, domande e soluzioni](#%2A%2A12.%20Riepilogo,%20domande%20e%20soluzioni%2A%2A)

---

### **1. La topologia di riferimento e la mappa dell'avvio**

**Dal corso:** il corso descrive il ruolo del router ([M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.5) ma non l'implementazione di un router in software. Questo capitolo e il successivo sono un'**integrazione** costruita sui sorgenti in [`src/`](../src/main.c), sulle configurazioni in [`conf/`](../conf/r1.conf) e sulle catture in [`relazione/cattura/`](../relazione/cattura/run1/riepilogo.txt).

#### **1.1. La topologia di riferimento**

Tutti gli esempi del capitolo usano la topologia della demo. Il disegno è nel [capitolo 00, sezione 7.1](00-fondamenti-reti.md#%2A%2A7.1.%20La%20topologia%20della%20demo%2A%2A); qui serve la tabella completa degli indirizzi, ricavata da [`conf/r1.conf`](../conf/r1.conf) per R1 e da [`test/topo.sh`](../test/topo.sh) per gli altri nodi.

| Nodo | Interfaccia | Indirizzo IPv4 | MAC | Dall'altra parte del cavo |
|---|---|---|---|---|
| pc1 | `eth0` | 10.0.1.100/24 | `02:00:00:0a:00:01` | R1 `eth1` |
| R1 (crouter) | `eth1` | 10.0.1.1/24 | `02:00:00:01:00:01` | pc1 |
| R1 (crouter) | `eth2` | 10.0.12.1/30 | `02:00:00:01:00:02` | R2 `eth0` |
| R1 (crouter) | `eth3` | 10.0.14.1/30 | `02:00:00:01:00:03` | R4 `eth0` |
| R2 (FRR) | `eth0` | 10.0.12.2/30 | `02:00:00:02:00:00` | R1 `eth2` |
| R2 (FRR) | `eth1` | 10.0.23.1/30 | `02:00:00:02:00:01` | R3 `eth0` |
| R4 (FRR) | `eth0` | 10.0.14.2/30 | `02:00:00:04:00:00` | R1 `eth3` |
| R4 (FRR) | `eth1` | 10.0.34.1/30 | `02:00:00:04:00:01` | R3 `eth2` |
| R3 (FRR) | `eth0` | 10.0.23.2/30 | `02:00:00:03:00:00` | R2 `eth1` |
| R3 (FRR) | `eth1` | 10.0.4.1/24 | `02:00:00:03:00:01` | pc2 |
| R3 (FRR) | `eth2` | 10.0.34.2/30 | `02:00:00:03:00:02` | R4 `eth1` |
| pc2 | `eth0` | 10.0.4.100/24 | `02:00:00:0b:00:01` | R3 `eth1` |

Due fatti da tenere a mente per tutto il capitolo:

- i tre IPv4 delle porte di R1 vengono caricati nella memoria di crouter. Il kernel conserva le porte Ethernet e il loopback; `topo.sh` abilita esplicitamente il forwarding Linux su R2, R3 e R4.
- i MAC hanno la forma `02:00:00:<nodo>:00:<interfaccia>`, con il bit «amministrato localmente» del primo byte acceso ([capitolo 00, sezione 3.3](00-fondamenti-reti.md#%2A%2A3.3.%20L'indirizzo%20MAC%2A%2A)). Li fissa `topo.sh`, quindi sono uguali a ogni esecuzione.

**Esercizio 1.1.** Per ciascuna delle tre reti di R1 scrivi l'indirizzo di rete e l'indirizzo di broadcast. Ti serviranno nella sezione 9.

> [!success] Soluzione 1.1
> Si applica la maschera con l'AND e poi si mettono a 1 i bit di host ([capitolo 00, sezione 5.3](00-fondamenti-reti.md#%2A%2A5.3.%20L'AND%20bit%20a%20bit%2A%2A)).
> - `eth1`, 10.0.1.1/24: 24 bit di rete, gli 8 bit di host sono l'ultimo ottetto. Rete 10.0.1.0, broadcast 10.0.1.255.
> - `eth2`, 10.0.12.1/30: gli ultimi 2 bit sono di host. 1 = `00000001`, con gli ultimi due bit a zero diventa 0, con gli ultimi due bit a uno diventa `00000011` = 3. Rete 10.0.12.0, broadcast 10.0.12.3.
> - `eth3`, 10.0.14.1/30: stesso ragionamento, rete 10.0.14.0, broadcast 10.0.14.3.

#### **1.2. La mappa delle chiamate all'avvio**

[`main`](../src/main.c#L132) esegue una sequenza fissa di passi. La tabella li elenca nell'ordine in cui avvengono, con lo stato che ciascuno modifica e la riga di log che lo testimonia (log *reale*, run1 del 7/12/2026, [`01_convergenza.txt`](../relazione/cattura/run1/01_convergenza.txt) e [`crouter_log.txt`](../relazione/cattura/run1/crouter_log.txt)).

| N. | Chiamata | File | Che cosa cambia nello stato | Riga di log |
|---|---|---|---|---|
| 1 | ciclo su `argv` | `main.c` | `conf` punta al nome del file; con `-v` il livello di log diventa DEBUG | nessuna |
| 2 | `srand(time ^ pid)` | `main.c` | seme del generatore usato dal jitter di RIP | nessuna |
| 3 | `config_load` | `config.c` | `rt.ifaces[0..2]`, `rt.n_ifaces = 3`, `st[]` e `n_st` | `crouter in avvio: 3 interfacce, 0 rotte statiche (pid 678)` |
| 4 | `netio_open`, una volta per interfaccia | `netio.c` | `fd`, `sys_ifindex`, `mac` di ogni interfaccia | `interfaccia eth1: ifindex=39 mac=02:00:00:01:00:01 ip=10.0.1.1/24 [rip]` |
| 5 | `rib_init`, `arp_init` | `rib.c`, `arp.c` | tabella di routing, cache e coda ARP azzerate | nessuna |
| 6 | `rib_set(…, ORIG_CONNECTED)`, una per interfaccia | `rib.c` | tre rotte connesse | `RIB: + 10.0.1.0/24 via - dev eth1 metrica 1 [C]` |
| 7 | `rib_set(…, ORIG_STATIC)`, una per rotta statica | `rib.c` | nessuna con `r1.conf` | nessuna |
| 8 | `ripd_init` | `ripd.c` | RIP attivo, tre Request spedite, primo annuncio programmato | `RIP: request iniziale su eth1` |
| 9 | `rib_dump` | `rib.c` | nessuno, stampa la tabella | la tabella con le tre righe `C` |
| 10 | `signal` per `SIGINT`, `SIGTERM`, `SIGUSR1` | `main.c` | gestori registrati | nessuna |
| 11 | ciclo `while (!g_stop)` | `main.c` | da qui in poi tutto il resto | `RIB: + 10.0.4.0/24 via 10.0.12.2 …`, `inoltro …` |

Le sezioni da 2 a 7 percorrono questa tabella riga per riga; le sezioni 8 e 9 seguono un frame dal momento in cui il ciclo lo riceve.

#### **1.3. Come si legge il log di crouter**

Il log è il modo più semplice per vedere crouter al lavoro. Ogni riga è prodotta da [`log_msg`](../src/log.c) attraverso quattro macro (`LOG_ERR`, `LOG_WARN`, `LOG_INFO`, `LOG_DEBUG`, in [`log.h`](../src/log.h)) e ha sempre la stessa forma:

```text
17:17:20.928 [INFO] RIB: + 10.0.1.0/24 via - dev eth1 metrica 1 [C]
```

- `17:17:20.928` è l'ora locale con i millisecondi, letta con `gettimeofday`;
- `[INFO]` è il livello: `ERR `, `WARN`, `INFO` o `DBG `;
- il resto è il messaggio, composto con la stessa sintassi di `printf`.

Il livello predefinito è INFO: le righe `[DBG ]` (una per ogni pacchetto inoltrato, ogni ARP, ogni annuncio RIP) compaiono solo con l'opzione `-v`. I colori ANSI si attivano solo se l'uscita è un terminale (`isatty`); nella demo il log è rediretto su file, quindi le catture sono senza colori.

> ⚠️ **Il log mostra i valori dopo la modifica.** Nella riga `inoltro 10.0.1.100 -> 10.0.4.100 via 10.0.12.2 dev eth2 ttl=63` il TTL è già stato diminuito: il pacchetto era arrivato con 64. Lo vedremo nel [capitolo 06](06-inoltro.md).

---

### **2. main e gli argomenti**

**Dal corso:** la struttura di un programma C con `main(argc, argv)` è data per acquisita; i processi sono in [SO1 M3 UD1 L1 — Concetto di processo](../../../../2_Sistemi%20Operativi%201/M3_Gestione_Processore/UD1/L1%20-%20Concetto%20di%20processo.md), §3–§4, e nel [capitolo 01, sezione 14.1](01-protocolli-e-sistema.md#%2A%2A14.1.%20Programma%20e%20processo%2A%2A).

#### **2.1. Il comando di avvio**

Nella demo, dentro WSL come root e nella cartella del progetto:

```sh
ip netns exec r1 ./build/crouter -c conf/r1.conf -v
```

- `ip netns exec r1` esegue il programma **dentro** il network namespace `r1`: crouter vede solo le interfacce di R1 (`lo`, `eth1`, `eth2`, `eth3`). Namespace e privilegi sono spiegati nel [capitolo 04](04-laboratorio.md);
- `./build/crouter` è l'eseguibile prodotto da `make`;
- `-c conf/r1.conf` indica il file di configurazione, obbligatorio;
- `-v` attiva i messaggi DEBUG, facoltativo ma indispensabile per studiare.

Lo script della demo usa la stessa forma con percorsi assoluti e redirige l'uscita su un file ([`test/demo.sh`](../test/demo.sh), riga 63):

```sh
ns r1 "$BASE/build/crouter" -c "$BASE/conf/r1.conf" -v >"$LOG" 2>&1 &
```

#### **2.2. Il ciclo sugli argomenti**

**Intuizione.** Il sistema operativo passa a `main` le parole della riga di comando in un array di stringhe, `argv`, e il loro numero, `argc`. `argv[0]` è il nome del programma. crouter le scorre una alla volta e riconosce solo due opzioni.

Il codice ([`main.c`](../src/main.c#L132), funzione `main`):

```c
    const char *conf = NULL;

    /* Parsing degli argomenti: -c <file> (obbligatorio), -v = log verboso. */
    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "-c") == 0 && i + 1 < argc)
            conf = argv[++i];
        else if (strcmp(argv[i], "-v") == 0)
            log_set_level(LOG_L_DEBUG);
        else {
            usage(argv[0]);
            return 1;
        }
    }
    if (!conf) {
        usage(argv[0]);
        return 1;
    }
```

**Esempio guidato.** Con il comando della demo, `argc` vale 4:

| Indice | `argv[i]` | Che cosa succede |
|---|---|---|
| 0 | `./build/crouter` | saltato: il ciclo parte da 1 |
| 1 | `-c` | è `-c` e c'è ancora un argomento (2 < 4): `conf = argv[2]`, e `++i` porta `i` a 2 |
| 2 | `conf/r1.conf` | già consumato come nome del file: dopo l'incremento del `for` si passa a 3 |
| 3 | `-v` | `log_set_level(LOG_L_DEBUG)`: la soglia in `log.c` passa da INFO a DEBUG |

Alla fine `conf` punta alla stringa `"conf/r1.conf"`. **Chi usa il risultato:** `conf` va a `config_load` (sezione 3), la soglia di log a ogni chiamata di `log_msg`.

Gli altri casi:

| Argomenti | Esito |
|---|---|
| `-v -c conf/r1.conf` | identico al precedente: l'ordine non conta |
| `-c conf/r1.conf` | funziona, ma senza righe `[DBG ]` |
| `-v` | `conf` resta `NULL`: stampa `uso: ./build/crouter -c <file di configurazione> [-v]` ed esce con codice 1 |
| `-c` da solo | `i + 1 < argc` è falso, si finisce nel ramo `else`: messaggio d'uso, codice 1 |
| `-x` | opzione sconosciuta: messaggio d'uso, codice 1 |

Il **codice di uscita** 1 è il valore restituito da `main`: la shell lo vede in `$?` e uno script può accorgersi che l'avvio è fallito.

**Esercizio 2.1.** Che cosa succede con `./build/crouter conf/r1.conf -v`, cioè dimenticando `-c`? L'opzione `-v` viene applicata?

> [!success] Soluzione 2.1
> Il ciclo esamina `argv[1]`, che vale `conf/r1.conf`: non è `-c` né `-v`, quindi si entra nel ramo `else`, si stampa il messaggio d'uso e `main` restituisce 1. Il ciclo si interrompe lì: `argv[2]`, cioè `-v`, non viene mai esaminato. Il livello di log non cambia, ma tanto il programma è già terminato.

#### **2.3. Il seme dei numeri casuali**

Subito dopo, `main` inizializza il generatore di numeri pseudo-casuali:

```c
    srand((unsigned)(time(NULL) ^ getpid()));
```

`rand()` produce una sequenza che sembra casuale ma è determinata dal **seme**. Combinare l'ora (`time`) e il PID del processo con lo XOR fa sì che due istanze avviate nello stesso secondo partano da semi diversi.

**Chi usa il risultato.** Solo [`ripd.c`](../src/ripd.c), per variare i tempi degli annunci RIP ed evitare che i router si sincronizzino ([capitolo 07](07-rip-e-frr.md)):

| Uso in `ripd.c` | Espressione | Intervallo |
|---|---|---|
| primo annuncio dopo l'avvio | `3 + rand() % 3` | 3–5 s |
| triggered update | `1 + rand() % 4` | 1–4 s |
| annunci periodici | `25 + rand() % 11` | 25–35 s |

Nel log *reale* di run1 crouter parte alle 17:17:20.865 e manda il primo annuncio periodico alle 17:17:24.137, cioè dopo circa 3,3 s; il successivo arriva alle 17:17:51.957, dopo circa 27,8 s ([`crouter_log.txt`](../relazione/cattura/run1/crouter_log.txt), righe 53 e 93).

---

### **3. config_load, dal file di testo allo stato**

**Dal corso:** il formato del file è inventato per il progetto; maschere e prefissi sono in [M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.10, e nel [capitolo 00, sezione 5](00-fondamenti-reti.md#%2A%2A5.%20Le%20sottoreti,%20prefisso%20e%20maschera%2A%2A). Il codice di lettura è un'integrazione su [`config.c`](../src/config.c).

#### **3.1. Il formato di conf/r1.conf**

**Intuizione.** Un router deve sapere quali schede gestire, con quale indirizzo, e se parlare RIP su ciascuna. Un router commerciale lo legge da una configurazione; crouter da un file di testo con una direttiva per riga.

Il file della demo, [`conf/r1.conf`](../conf/r1.conf), per intero:

```text
# crouter — configurazione di R1 (demo con RIP dinamico)
# interface <nome> <ip>/<prefisso> [rip]
interface eth1 10.0.1.1/24 rip
interface eth2 10.0.12.1/30 rip
interface eth3 10.0.14.1/30 rip
```

Le direttive sono due:

- `interface <nome> <ip>/<prefisso> [rip]`: «gestisci questa interfaccia con questo indirizzo; se c'è `rip`, parla RIP lì»;
- `static <rete>/<prefisso> via <gateway>`: una rotta statica.

Tutto ciò che segue `#` è un commento e le righe vuote si ignorano. Il file della modalità statica, [`conf/r1_static.conf`](../conf/r1_static.conf), usa entrambe le direttive:

```text
# crouter — configurazione di R1 per la fase 3 (solo forwarding statico)
interface eth1 10.0.1.1/24
interface eth2 10.0.12.1/30
interface eth3 10.0.14.1/30
# static <rete>/<prefisso> via <gateway>
static 10.0.4.0/24 via 10.0.12.2
static 10.0.23.0/30 via 10.0.12.2
static 10.0.34.0/30 via 10.0.14.2
```

> 📌 **Gli IP di R1 esistono solo dentro crouter.** Le porte Ethernet di R1 non hanno gli IPv4 della demo nel kernel. Per questo è crouter a dover rispondere ad ARP e ai ping per `10.0.1.1`. Se non lo facesse, nessuno lo farebbe. La prova è nella cattura iniziale della demo (*reale*, [`00_stato_iniziale.txt`](../relazione/cattura/run1/00_stato_iniziale.txt)): le tre interfacce sono accese ma senza indirizzo.

```text
$ ip netns exec r1 ip -br addr        # le porte Ethernet di R1 non hanno IPv4 nel kernel
lo               UNKNOWN        127.0.0.1/8 
eth1@if40        UP             
eth2@if41        UP             
eth3@if43        UP             
```

> 💡 **Integrazione, il suffisso @if40.** Per un'interfaccia `veth`, `ip` scrive dopo la `@` l'indice del capo opposto del cavo, che vive in un altro namespace (documentazione di iproute2). `eth1@if40` vuol dire: il mio compagno di cavo è l'interfaccia numero 40, cioè `eth0` di pc1. Torneremo su questi numeri nella sezione 4.6.

#### **3.2. La lettura riga per riga**

La firma ([`config.h`](../src/config.h)):

```c
int config_load(const char *path, struct router *rt,
                struct static_route *statics, int *n_statics);
```

- **Riceve:** il percorso del file (`"conf/r1.conf"`); un puntatore alla struttura del router da riempire; un array di rotte statiche e un puntatore al loro contatore.
- **Modifica:** `rt->ifaces[]` e `rt->n_ifaces`, `statics[]` e `*n_statics`.
- **Restituisce:** `0` se tutto va bene, `-1` in caso di errore.
- **Chi la chiama:** solo `main`, che esce con codice 1 se riceve `-1`.

Il cuore della funzione ([`config.c`](../src/config.c#L43), funzione `config_load`, ramo `interface`):

```c
    /* fgets legge una riga alla volta (incluso il '\n'), fino a EOF. */
    while (fgets(line, sizeof line, f)) {
        ln++;

        /* Taglia il commento: il primo '#' termina la stringa. */
        char *hash = strchr(line, '#');
        if (hash)
            *hash = '\0';

        /* strtok spezza la riga in "token" separati da spazi/tab/CR/LF.
         * La PRIMA chiamata riceve la stringa; le successive ricevono NULL
         * per continuare sulla stessa. Nota: strtok modifica 'line' in
         * loco (inserisce '\0' al posto dei separatori). */
        char *tok = strtok(line, " \t\r\n");
        if (!tok)               /* riga vuota o solo commento: salta          */
            continue;

        if (strcmp(tok, "interface") == 0) {
            /* Attesi: <nome> <cidr> [rip] */
            char *name = strtok(NULL, " \t\r\n");
            char *cidr = strtok(NULL, " \t\r\n");
            char *opt  = strtok(NULL, " \t\r\n");
            if (!name || !cidr || rt->n_ifaces >= MAX_IFACES)
                goto err;
            struct iface *ifc = &rt->ifaces[rt->n_ifaces];
            memset(ifc, 0, sizeof *ifc);        /* azzera tutti i campi        */
            /* snprintf invece di strcpy: tronca in sicurezza se il nome è
             * più lungo del buffer, senza mai sforare. */
            snprintf(ifc->name, sizeof ifc->name, "%s", name);
            if (parse_cidr(cidr, &ifc->ip, &ifc->prefix_len) < 0)
                goto err;
            ifc->mask = prefix_to_mask(ifc->prefix_len);
            ifc->rip  = opt && strcmp(opt, "rip") == 0;  /* "rip" presente? */
            ifc->fd   = -1;                      /* socket non ancora aperto    */
            rt->n_ifaces++;
```

**Esempio guidato.** Seguiamo le prime tre righe di `conf/r1.conf`.

1. **Riga 1**, `# crouter — configurazione …`. `ln` diventa 1. `strchr` trova `#` in posizione 0 e lo sostituisce con `'\0'`: la stringa diventa vuota. `strtok` restituisce `NULL` e `continue` passa alla riga successiva.
2. **Riga 2**, anch'essa un commento: stessa sorte, `ln` vale 2.
3. **Riga 3**, `interface eth1 10.0.1.1/24 rip\n`. Ecco le chiamate in ordine:

| Chiamata | Valore restituito | Effetto sullo stato |
|---|---|---|
| `fgets` | `"interface eth1 10.0.1.1/24 rip\n"` | `ln = 3` |
| `strchr(line, '#')` | `NULL` | nessuno: non ci sono commenti |
| `strtok(line, …)` | `"interface"` | uno `'\0'` prende il posto dello spazio dopo la parola |
| `strtok(NULL, …)` | `"eth1"` | `name` |
| `strtok(NULL, …)` | `"10.0.1.1/24"` | `cidr` |
| `strtok(NULL, …)` | `"rip"` | `opt`; il `\n` finale è un separatore e sparisce |
| `memset`, `snprintf` | — | `rt->ifaces[0]` azzerata, `name = "eth1"` |
| `parse_cidr` | `0` | `ip` = 10.0.1.1, `prefix_len` = 24 |
| `prefix_to_mask(24)` | 255.255.255.0 | `mask` |
| `strcmp(opt, "rip")` | `0` | `rip = true` |
| — | — | `fd = -1`, `n_ifaces` passa da 0 a 1 |

Le righe 4 e 5 riempiono allo stesso modo `ifaces[1]` (`eth2`) e `ifaces[2]` (`eth3`). Poi `fgets` restituisce `NULL` alla fine del file e il ciclo termina.

**Perché `\r` fra i separatori.** Se il file viene salvato con un editor di Windows, ogni riga termina con `\r\n`. Senza `\r` fra i separatori, l'ultimo token sarebbe `"rip\r"`, che `strcmp` non riconoscerebbe come `"rip"`: RIP resterebbe spento su quell'interfaccia senza nessun messaggio d'errore.

**Esercizio 3.1.** Nel file scrivi per errore `interface eth2 10.0.12.1/30 RIP`, in maiuscolo. crouter parte? Che cosa cambia?

> [!success] Soluzione 3.1
> Parte senza errori: `parse_cidr` riesce, e la terza parola esiste. Ma `strcmp("RIP", "rip")` non vale 0, quindi `ifaces[1].rip` resta `false`. RIP rimane attivo (le altre due interfacce hanno `rip`), ma su `eth2` crouter non manda Request né annunci e `ripd_input` ignora ciò che arriva da R2 (controllo `if (!ifc->rip)` in [`ripd.c`](../src/ripd.c#L323)). Le rotte verso pc2 arriverebbero solo via R4. È un errore silenzioso: lo si scopre solo guardando la riga `interfaccia eth2: …` del log, a cui manca ` [rip]`.

#### **3.3. parse_cidr e prefix_to_mask**

`parse_cidr` ([`config.c`](../src/config.c#L20)) trasforma una stringa come `"10.0.1.1/24"` in due numeri:

```c
static int parse_cidr(const char *s, uint32_t *addr, uint8_t *len)
{
    char ip[INET_ADDRSTRLEN];
    unsigned l;
    if (sscanf(s, "%15[0-9.]/%u", ip, &l) != 2 || l > 32)
        return -1;
    struct in_addr a;
    /* inet_pton ("presentation to network"): testo -> binario in network
     * order. Ritorna 1 SOLO se la stringa è un IPv4 valido (respinge
     * "999.0.0.1", ecc.). */
    if (inet_pton(AF_INET, ip, &a) != 1)
        return -1;
    *addr = a.s_addr;
    *len  = (uint8_t)l;
    return 0;
}
```

Il formato di `sscanf` dice: leggi al massimo 15 caratteri presi fra cifre e punti (`%15[0-9.]`), poi una `/`, poi un intero senza segno (`%u`). `sscanf` restituisce quanti campi ha riempito, e devono essere 2. `inet_pton` controlla che il testo sia davvero un indirizzo IPv4 e lo scrive in **network byte order**: in memoria i quattro byte di 10.0.1.1 sono `0a 00 01 01`, nello stesso ordine del pacchetto ([capitolo 02](02-c-per-reti.md)).

| Stringa | `sscanf` | `inet_pton` | Risultato |
|---|---|---|---|
| `"10.0.1.1/24"` | 2 campi | valido | `0`, indirizzo 10.0.1.1, prefisso 24 |
| `"10.0.12.1/30"` | 2 campi | valido | `0`, indirizzo 10.0.12.1, prefisso 30 |
| `"10.0.1.1"` | 1 campo, manca `/` | non chiamata | `-1` |
| `"10.0.1.1/33"` | 2 campi, ma 33 > 32 | non chiamata | `-1` |
| `"999.0.0.1/24"` | 2 campi | rifiuta 999 | `-1` |

(La tabella è un *esempio* ricavato dal codice, non un output catturato.)

La maschera la calcola [`prefix_to_mask`](../src/common.h#L146):

```c
static inline uint32_t prefix_to_mask(uint8_t len)
{
    return len == 0 ? 0 : htonl(~0u << (32 - len));
}
```

Per `len = 24`: `~0u` sono 32 bit a 1; spostati a sinistra di 8 posizioni diventano `0xFFFFFF00`; `htonl` li mette in network order, quindi in memoria i byte sono `ff ff ff 00`, cioè 255.255.255.0. Per `len = 30` lo spostamento è di 2 e si ottiene `0xFFFFFFFC`, cioè 255.255.255.252. Il caso `len = 0` è trattato a parte perché in C spostare un intero a 32 bit di 32 posizioni ha un risultato non definito. Il significato della maschera è nel [capitolo 00, sezione 5.2](00-fondamenti-reti.md#%2A%2A5.2.%20La%20maschera%2A%2A).

**Chi usa il risultato.** `ip`, `prefix_len` e `mask` di ogni interfaccia servono subito per le rotte connesse (sezione 5), poi in `handle_frame` per riconoscere i pacchetti diretti a noi (sezione 9), in `arp.c` per rispondere alle richieste e in `icmp.c` come mittente degli errori ([capitolo 06](06-inoltro.md)).

**Esercizio 3.2.** Scrivi il valore esadecimale (in host order, cioè prima di `htonl`) che `prefix_to_mask(30)` calcola, e l'AND fra 10.0.14.1 e quella maschera.

> [!success] Soluzione 3.2
> `32 - 30 = 2`: si spostano 32 bit a 1 di due posizioni a sinistra, e gli ultimi due bit diventano 0. In esadecimale l'ultima cifra passa da `F` = `1111` a `C` = `1100`: `0xFFFFFFFC`. L'AND con 10.0.14.1 lascia intatti i primi tre ottetti e nel quarto fa `00000001 AND 11111100 = 00000000`: rete 10.0.14.0. Sarà il prefisso della rotta connessa di `eth3`.

#### **3.4. La direttiva static**

Il secondo ramo di `config_load` ([`config.c`](../src/config.c#L43)):

```c
        } else if (strcmp(tok, "static") == 0) {
            /* Attesi: <cidr> via <gateway> */
            char *cidr = strtok(NULL, " \t\r\n");
            char *kw   = strtok(NULL, " \t\r\n");
            char *gw   = strtok(NULL, " \t\r\n");
            if (!cidr || !kw || strcmp(kw, "via") != 0 || !gw || *n_statics >= MAX_STATIC)
                goto err;
            struct static_route *sr = &statics[*n_statics];
            if (parse_cidr(cidr, &sr->prefix, &sr->prefix_len) < 0)
                goto err;
            struct in_addr a;
            if (inet_pton(AF_INET, gw, &a) != 1)
                goto err;
            sr->via     = a.s_addr;
            /* Normalizza il prefisso azzerando i bit host (es. se scrivono
             * 10.0.4.5/24 lo riduciamo a 10.0.4.0/24). */
            sr->prefix &= prefix_to_mask(sr->prefix_len);
            (*n_statics)++;
```

Per `static 10.0.4.0/24 via 10.0.12.2` si ottiene `prefix` = 10.0.4.0, `prefix_len` = 24, `via` = 10.0.12.2. La riga di normalizzazione rende indifferente scrivere `10.0.4.5/24`: l'AND con la maschera azzera i bit di host e resta 10.0.4.0. È importante perché la tabella di routing confronta i prefissi con l'uguaglianza esatta ([capitolo 06](06-inoltro.md)).

In questa fase non si controlla che il gateway sia raggiungibile: lo farà `main` (sezione 5.3), quando le interfacce saranno note.

#### **3.5. Gli errori e l'unico goto**

Ogni condizione d'errore del ciclo salta a un'unica etichetta:

```c
err:
        LOG_ERR("%s:%d: direttiva non valida", path, ln);
        fclose(f);
        return -1;
```

È l'unico `goto` del progetto, e l'uso «pulito» di questa istruzione in C: una sola uscita d'errore, che chiude il file una volta sola, invece di ripetere `fclose` e `return` in sei punti.

| Situazione (*esempio*) | Messaggio prodotto dal codice |
|---|---|
| file inesistente | `impossibile aprire la configurazione conf/r9.conf` |
| prima parola sconosciuta, per esempio `interfaccia eth1 …` alla riga 3 | `conf/r1.conf:3: direttiva non valida` |
| `interface eth1` senza indirizzo | stessa forma, con il numero della riga |
| indirizzo malformato | stessa forma |
| nona interfaccia (oltre `MAX_IFACES` = 8) o trentatreesima statica (oltre `MAX_STATIC` = 32) | stessa forma |
| `static 10.0.4.0/24 10.0.12.2` (manca `via`) | stessa forma |
| file senza nessuna `interface` | `conf/x.conf: nessuna interfaccia configurata` |

In tutti i casi `config_load` restituisce `-1` e `main` termina con codice 1, **prima** di stampare `crouter in avvio`: se quella riga non compare, il problema è nella configurazione. Il numero di riga conta anche i commenti, quindi corrisponde a quello che vedi nell'editor.

#### **3.6. Lo stato che ne risulta**

Dopo `config_load`, la variabile `rt` (una `struct router`, definita in [`common.h`](../src/common.h)) contiene:

| `ifaces[i]` | `name` | `ip` | `prefix_len` | `mask` | `rip` | `fd` | `sys_ifindex` | `mac` |
|---|---|---|---|---|---|---|---|---|
| 0 | `eth1` | 10.0.1.1 | 24 | 255.255.255.0 | `true` | -1 | 0 | tutto zero |
| 1 | `eth2` | 10.0.12.1 | 30 | 255.255.255.252 | `true` | -1 | 0 | tutto zero |
| 2 | `eth3` | 10.0.14.1 | 30 | 255.255.255.252 | `true` | -1 | 0 | tutto zero |

e `rt.n_ifaces` vale 3; `n_st` vale 0. Le ultime tre colonne le riempirà `netio_open`.

Attenzione a **due numerazioni diverse**:

- l'**indice interno** `ifidx` (0, 1, 2) è la posizione nell'array. Tutto il codice di crouter usa questo: la tabella di routing, la cache ARP, RIP;
- il **`sys_ifindex`** è il numero che il kernel assegna all'interfaccia (39, 42, 44 in run1). Serve solo a `bind` e `setsockopt`.

`rt` è dichiarata `static` dentro `main`:

```c
    static struct router rt;
    static struct static_route st[MAX_STATIC];
```

Una variabile locale `static` non vive nello stack ma nella zona dei dati statici del processo ([capitolo 01, sezione 14.2](01-protocolli-e-sistema.md#%2A%2A14.2.%20La%20memoria%20di%20un%20processo%2A%2A)): esiste per tutta la durata del programma e parte azzerata.

**Chi usa quale campo:**

| Campo | Scritto da | Letto da |
|---|---|---|
| `name` | `config_load` | `netio_open` (per chiedere al kernel indice e MAC), tutti i messaggi di log |
| `ip` | `config_load` | rotte connesse, `ip_is_ours` in `handle_frame`, risposte ARP, mittente degli errori ICMP e degli annunci RIP |
| `prefix_len`, `mask` | `config_load` | rotte connesse, scelta dell'interfaccia delle statiche, broadcast in `handle_frame`, controlli di `ripd_input` |
| `rip` | `config_load` | `ripd_init`, `ripd_input`, `ripd_tick` |
| `fd` | `netio_open` | il ciclo con `select`, `netio_recv`, `netio_send` |
| `sys_ifindex` | `netio_open` | solo `bind` e `setsockopt` dentro `netio_open` |
| `mac` | `netio_open` | MAC sorgente di ogni frame trasmesso: inoltro, ARP, ICMP, RIP |

> ✅ **Punto di sosta 1.** Prima di proseguire devi saper: elencare i passi di `main` fino al ciclo; spiegare che cosa fanno `-c` e `-v`; seguire `config_load` su una riga di `conf/r1.conf`, dicendo che cosa restituiscono `strtok`, `parse_cidr` e `prefix_to_mask`; distinguere `ifidx` e `sys_ifindex`.

---

### **4. netio_open, un socket per interfaccia**

**Dal corso:** [M4 UD1 L2 — Creazione di un socket](../../../M4_Tecniche_programmazione_distribuita/UD1/L2%20-%20Creazione%20di%20un%20socket.md), §3 «La chiamata socket()» e §4 «La chiamata bind()»; [SO1 M3 UD4 L7 — Comunicazione con socket](../../../../2_Sistemi%20Operativi%201/M3_Gestione_Processore/UD4/L7%20-%20Comunicazione%20con%20socket.md). Il corso usa socket TCP e UDP; i socket `AF_PACKET` sono un'**integrazione** (pagina di manuale `packet(7)` di Linux), introdotta nel [capitolo 01, sezione 14.5](01-protocolli-e-sistema.md#%2A%2A14.5.%20File%20descriptor%20e%20socket%2A%2A). Il riferimento di ogni chiamata è nel [capitolo 02](02-c-per-reti.md).

#### **4.1. L'idea**

Un socket TCP o UDP consegna al programma solo il contenuto applicativo: header Ethernet, IP e UDP li gestisce il kernel. crouter invece deve **essere** il livello IP, perché il progetto affida a crouter la consegna locale e il forwarding dei tre collegamenti di R1. Gli serve un canale che consegni i **frame interi** così come arrivano dal cavo, e che accetti frame interi da trasmettere. È il socket `AF_PACKET` di tipo `SOCK_RAW` ([capitolo 01, sezione 14.6](01-protocolli-e-sistema.md#%2A%2A14.6.%20Che%20cosa%20significa%20un%20router%20in%20userspace%2A%2A)).

`main` chiama [`netio_open`](../src/netio.c#L16) una volta per interfaccia:

```c
    for (int i = 0; i < rt.n_ifaces; i++)
        if (netio_open(&rt.ifaces[i]) < 0)
            return 1;
```

- **Riceve:** il puntatore a una `struct iface`, per esempio `&rt.ifaces[0]` con `name = "eth1"`.
- **Modifica:** `ifc->fd`, `ifc->sys_ifindex`, `ifc->mac`.
- **Restituisce:** il file descriptor del socket, oppure `-1`.

Dentro fa cinque passi, ognuno con una chiamata di sistema.

#### **4.2. Passo 1, socket**

```c
    int fd = socket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL));
    if (fd < 0) {                          /* socket() torna -1 su errore     */
        LOG_ERR("socket(%s): %s", ifc->name, strerror(errno));
        return -1;
    }
```

| Argomento | Valore | Significato |
|---|---|---|
| dominio | `AF_PACKET` | accesso diretto al livello 2 |
| tipo | `SOCK_RAW` | il frame arriva intero, header Ethernet compreso |
| protocollo | `htons(ETH_P_ALL)` | ogni EtherType: IPv4, ARP e qualsiasi altro; filtrerà crouter |

Il valore restituito è un piccolo intero, il file descriptor (*esempio*: 3 per il primo socket, perché 0, 1 e 2 sono già occupati da ingresso, uscita ed errori standard). Aprire un socket di questo tipo richiede i privilegi di root: un utente normale riceve `socket(eth1): Operation not permitted`.

#### **4.3. Passi 2 e 3, ioctl per l'indice e il MAC**

```c
    struct ifreq ifr;
    memset(&ifr, 0, sizeof ifr);
    snprintf(ifr.ifr_name, IFNAMSIZ, "%s", ifc->name);   /* nome interfaccia   */

    /* SIOCGIFINDEX: "get interface index" — dal nome ("eth1") ottiene
     * l'indice numerico che il kernel usa per identificare l'interfaccia. */
    if (ioctl(fd, SIOCGIFINDEX, &ifr) < 0) {
        LOG_ERR("SIOCGIFINDEX(%s): %s", ifc->name, strerror(errno));
        close(fd);
        return -1;
    }
    ifc->sys_ifindex = ifr.ifr_ifindex;

    /* SIOCGIFHWADDR: "get hardware address" — il MAC dell'interfaccia.
     * Sta in ifr_hwaddr.sa_data (i primi 6 byte). Ci serve per mettere il
     * MAC sorgente corretto nei frame che trasmettiamo. */
    if (ioctl(fd, SIOCGIFHWADDR, &ifr) < 0) {
        LOG_ERR("SIOCGIFHWADDR(%s): %s", ifc->name, strerror(errno));
        close(fd);
        return -1;
    }
    memcpy(ifc->mac, ifr.ifr_hwaddr.sa_data, 6);
```

`ioctl` è una chiamata «tuttofare» per chiedere al kernel informazioni su un dispositivo. Si mette il nome `"eth1"` in una `struct ifreq` e il kernel riempie il campo richiesto.

| Richiesta | Ingresso | Uscita (*reale*, run1) | Dove finisce |
|---|---|---|---|
| `SIOCGIFINDEX` | `"eth1"` | 39 | `ifc->sys_ifindex` |
| `SIOCGIFHWADDR` | `"eth1"` | `02:00:00:01:00:01` | `ifc->mac` |

**Chi usa il risultato.** L'indice serve ai passi 4 e 5. Il MAC diventa il **MAC sorgente** di tutto ciò che crouter trasmette da quell'interfaccia: i pacchetti inoltrati, le risposte ARP, gli errori ICMP, gli annunci RIP.

Se crouter viene lanciato **fuori** dal namespace (senza `ip netns exec r1`), nel namespace principale di WSL `eth1` probabilmente non esiste e la prima `ioctl` fallisce con `SIOCGIFINDEX(eth1): No such device`.

#### **4.4. Passo 4, bind**

```c
    struct sockaddr_ll sll;
    memset(&sll, 0, sizeof sll);
    sll.sll_family   = AF_PACKET;
    sll.sll_protocol = htons(ETH_P_ALL);
    sll.sll_ifindex  = ifc->sys_ifindex;
    if (bind(fd, (struct sockaddr *)&sll, sizeof sll) < 0) {
        LOG_ERR("bind(%s): %s", ifc->name, strerror(errno));
        close(fd);
        return -1;
    }
```

Nel corso `bind` associa un socket a un indirizzo e a una porta (M4 UD1 L2, §4). Per un socket `AF_PACKET` l'«indirizzo» è un'interfaccia: con `sll_ifindex = 39` il socket riceverà **solo** i frame di `eth1`.

Senza questo passo ogni socket riceverebbe i frame di **tutte** le interfacce del namespace. crouter elaborerebbe ogni frame tre volte, e due volte su tre con l'`ifidx` sbagliato: risponderebbe ad ARP con il MAC sbagliato, e i controlli di RIP sull'interfaccia d'ingresso non avrebbero più senso.

#### **4.5. Passo 5, setsockopt e la modalità promiscua**

```c
    struct packet_mreq mr;
    memset(&mr, 0, sizeof mr);
    mr.mr_ifindex = ifc->sys_ifindex;
    mr.mr_type    = PACKET_MR_PROMISC;
    if (setsockopt(fd, SOL_PACKET, PACKET_ADD_MEMBERSHIP, &mr, sizeof mr) < 0)
        LOG_WARN("PACKET_MR_PROMISC(%s): %s", ifc->name, strerror(errno));
```

Normalmente una scheda consegna solo i frame per il proprio MAC, per il broadcast e per i gruppi multicast a cui è iscritta. In **modalità promiscua** consegna tutto ([capitolo 01, sezione 3.3](01-protocolli-e-sistema.md#%2A%2A3.3.%20Unicast,%20broadcast%20e%20multicast%20al%20livello%202%2A%2A)). A crouter serve soprattutto per ricevere gli annunci RIP, spediti al MAC multicast `01:00:5e:00:00:09` ([capitolo 01, sezione 9](01-protocolli-e-sistema.md#%2A%2A9.%20Multicast,%20un%20messaggio%20per%20un%20gruppo%2A%2A)), che non è il MAC di nessuna scheda.

Due dettagli:

- se `setsockopt` fallisce crouter stampa solo un `WARN` e prosegue, perché in molte topologie il traffico arriverebbe comunque;
- la promiscua attivata così è legata al socket: quando il socket viene chiuso, il kernel la disattiva da solo.

> 💡 **Integrazione, un'alternativa più mirata.** `packet(7)` prevede anche `PACKET_MR_MULTICAST`, che iscrive la scheda a un solo gruppo multicast indicando il suo MAC. Basterebbe per RIP e farebbe arrivare meno traffico estraneo. crouter sceglie la promiscua per semplicità; i frame per altri host vengono comunque scartati subito da `netio_recv` (sezione 8.2).

#### **4.6. Il risultato e gli errori possibili**

Alla fine `netio_open` salva il descrittore e stampa una riga di log:

```c
    ifc->fd = fd;
    LOG_INFO("interfaccia %s: ifindex=%d mac=%s ip=%s/%u%s",
             ifc->name, ifc->sys_ifindex, mac_str(ifc->mac),
             ip_str(ifc->ip), ifc->prefix_len, ifc->rip ? " [rip]" : "");
    return fd;
```

Le tre righe *reali* di run1 ([`01_convergenza.txt`](../relazione/cattura/run1/01_convergenza.txt)):

```text
17:17:20.888 [INFO] interfaccia eth1: ifindex=39 mac=02:00:00:01:00:01 ip=10.0.1.1/24 [rip]
17:17:20.912 [INFO] interfaccia eth2: ifindex=42 mac=02:00:00:01:00:02 ip=10.0.12.1/30 [rip]
17:17:20.928 [INFO] interfaccia eth3: ifindex=44 mac=02:00:00:01:00:03 ip=10.0.14.1/30 [rip]
```

E quelle di un avvio *reale* della mattina del 7/12/2026, con la topologia creata un'altra volta:

```text
13:08:23.741 [INFO] crouter in avvio: 3 interfacce, 0 rotte statiche (pid 4476)
13:08:23.754 [INFO] interfaccia eth1: ifindex=51 mac=02:00:00:01:00:01 ip=10.0.1.1/24 [rip]
13:08:23.766 [INFO] interfaccia eth2: ifindex=54 mac=02:00:00:01:00:02 ip=10.0.12.1/30 [rip]
13:08:23.786 [INFO] interfaccia eth3: ifindex=56 mac=02:00:00:01:00:03 ip=10.0.14.1/30 [rip]
```

I MAC sono identici, perché li fissa `topo.sh`; gli indici cambiano, perché il kernel li assegna in ordine crescente a ogni interfaccia creata. Torna anche il confronto con `ip -br addr` della sezione 3.1: in run1 `eth1@if40` dice che il compagno di cavo di `eth1` (indice 39) è l'interfaccia 40, creata subito dopo.

Lo stato di `rt.ifaces[0]` prima e dopo:

| Campo | Prima di `netio_open` | Dopo (run1) |
|---|---|---|
| `fd` | -1 | un descrittore valido (*esempio*: 3) |
| `sys_ifindex` | 0 | 39 |
| `mac` | `00:00:00:00:00:00` | `02:00:00:01:00:01` |

| Errore | Causa tipica | Messaggio |
|---|---|---|
| `socket` fallisce | crouter lanciato senza privilegi di root | `socket(eth1): Operation not permitted` |
| `SIOCGIFINDEX` fallisce | crouter lanciato fuori dal namespace, o nome sbagliato nel file | `SIOCGIFINDEX(eth1): No such device` |
| `bind` fallisce | raro | `bind(eth1): …` |
| promiscua non attivata | raro | solo `WARN`, si prosegue |

Nei primi tre casi `netio_open` chiude il socket appena aperto e restituisce `-1`; `main` esce con codice 1. I socket delle interfacce già aperte li chiude il kernel alla terminazione del processo.

**Esercizio 4.1.** In run1 il log dice `ifindex=39` per `eth1`, la mattina `ifindex=51`. Se in `conf/r1.conf` ci fosse il numero 39 invece del nome `eth1`, che cosa succederebbe alla seconda esecuzione?

> [!success] Soluzione 4.1
> Gli indici del kernel cambiano ogni volta che la topologia viene ricreata, i nomi no. Con un numero scritto nel file, alla seconda esecuzione crouter si legherebbe all'interfaccia 39 del nuovo namespace, che potrebbe non esistere più oppure essere un'altra. Per questo il file contiene il nome, e `netio_open` chiede l'indice al kernel con `SIOCGIFINDEX` a ogni avvio.

**Esercizio 4.2.** Per ciascuno dei cinque passi di `netio_open`, di' quale campo di `struct iface` viene letto e quale scritto.

> [!success] Soluzione 4.2
> 1. `socket`: non legge campi; il descrittore resta nella variabile locale `fd`.
> 2. `SIOCGIFINDEX`: legge `name`, scrive `sys_ifindex`.
> 3. `SIOCGIFHWADDR`: legge `name`, scrive `mac`.
> 4. `bind`: legge `sys_ifindex`.
> 5. `setsockopt`: legge `sys_ifindex`.
>
> In fondo `ifc->fd = fd` scrive `fd`, e il log legge `name`, `sys_ifindex`, `mac`, `ip`, `prefix_len` e `rip`.

---

### **5. Le rotte iniziali e l'avvio di RIP**

**Dal corso:** [M2 UD3 L1 — Introduzione all'instradamento IP](../../../M2_Protocolli_rete_TCP_IP/UD3/L1%20-%20Introduzione%20all’instradamento%20IP.md), §6–§7 (tabella e tipi di rotte); [M2 UD7 L1 — Richiami di instradamento statico](../../../M2_Protocolli_rete_TCP_IP/UD7/L1%20-%20Richiami%20di%20instradamento%20statico.md), §4. I tre tipi di rotte sono nel [capitolo 01, sezione 10.3](01-protocolli-e-sistema.md#%2A%2A10.3.%20Rotte%20connesse,%20statiche%20e%20dinamiche%2A%2A).

#### **5.1. rib_init e arp_init**

```c
    rib_init(&rt);
    arp_init();
```

- [`rib_init`](../src/rib.c#L24) azzera la tabella di routing (`memset(tab, 0, sizeof tab)`) e memorizza un puntatore al router, `g_rt`, che servirà solo per stampare i nomi delle interfacce nei log.
- [`arp_init`](../src/arp.c#L42) azzera la cache ARP e la coda dei pacchetti in attesa.

Le tabelle sono variabili `static` dei rispettivi moduli e partirebbero comunque a zero; l'azzeramento esplicito rende chiaro il punto in cui lo stato nasce. Com'è fatta ciascuna tabella è spiegato nel [capitolo 06](06-inoltro.md).

#### **5.2. Le rotte connesse**

**Intuizione.** Se una mia scheda ha l'indirizzo 10.0.1.1/24, tutta la rete 10.0.1.0/24 è sul cavo di quella scheda: non serve nessun router intermedio. È la consegna diretta del [capitolo 00, sezione 6.1](00-fondamenti-reti.md#%2A%2A6.1.%20Consegna%20diretta%20e%20indiretta%2A%2A).

```c
    /* Rotte CONNESSE: una per interfaccia (la sua rete è a distanza 0). */
    for (int i = 0; i < rt.n_ifaces; i++) {
        struct iface *ifc = &rt.ifaces[i];
        rib_set(ifc->ip & ifc->mask, ifc->prefix_len, 0, i, 1, ORIG_CONNECTED);
    }
```

La firma di [`rib_set`](../src/rib.c#L74) è `rib_set(prefix, len, next_hop, ifidx, metric, origin)`. Le tre chiamate, con i valori:

| `i` | `ifc->ip & ifc->mask` | `len` | `next_hop` | `ifidx` | `metric` | `origin` |
|---|---|---|---|---|---|---|
| 0 | 10.0.1.1 & 255.255.255.0 = 10.0.1.0 | 24 | 0 | 0 | 1 | `ORIG_CONNECTED` |
| 1 | 10.0.12.1 & 255.255.255.252 = 10.0.12.0 | 30 | 0 | 1 | 1 | `ORIG_CONNECTED` |
| 2 | 10.0.14.1 & 255.255.255.252 = 10.0.14.0 | 30 | 0 | 2 | 1 | `ORIG_CONNECTED` |

L'AND funziona anche se entrambi i valori sono in network order, perché lavora bit per bit e non dipende dall'ordine dei byte. `next_hop = 0` vuol dire «nessun gateway: la destinazione è sul cavo».

Ogni chiamata stampa una riga (*reale*, run1):

```text
17:17:20.928 [INFO] RIB: + 10.0.1.0/24 via - dev eth1 metrica 1 [C]
17:17:20.928 [INFO] RIB: + 10.0.12.0/30 via - dev eth2 metrica 1 [C]
17:17:20.928 [INFO] RIB: + 10.0.14.0/30 via - dev eth3 metrica 1 [C]
```

Il `+` dice che la voce è nuova, `via -` che non ha gateway, `[C]` che è connessa.

**Distanza 0 e metrica 1.** Il commento dice «a distanza 0», ma la metrica passata è 1. Non c'è contraddizione: 0 è la **distanza amministrativa** delle connesse, cioè quanto ci si fida di quell'origine (sarà discussa nel [capitolo 06](06-inoltro.md)); 1 è la **metrica RIP**, il numero di salti con cui RIP annuncia una rete collegata direttamente (RFC 2453).

**Chi usa il risultato.** `rib_lookup` le usa per consegnare a pc1 e ai vicini; RIP le annuncia ai vicini. Lo si vede su R2 dopo la convergenza (*reale*, [`01_convergenza.txt`](../relazione/cattura/run1/01_convergenza.txt)), che ha imparato la LAN di pc1 proprio da crouter:

```text
10.0.1.0/24 nhid 9 via 10.0.12.1 dev eth0 proto rip metric 20 
```

#### **5.3. Le rotte statiche**

```c
    for (int i = 0; i < n_st; i++) {
        int ifidx = -1;
        for (int j = 0; j < rt.n_ifaces; j++)
            if ((st[i].via & rt.ifaces[j].mask) ==
                (rt.ifaces[j].ip & rt.ifaces[j].mask)) {
                ifidx = j;
                break;
            }
        if (ifidx < 0) {
            LOG_ERR("rotta statica %s/%u: next-hop %s non su una rete connessa",
                    ip_str(st[i].prefix), st[i].prefix_len, ip_str(st[i].via));
            return 1;
        }
        rib_set(st[i].prefix, st[i].prefix_len, st[i].via, ifidx, 1, ORIG_STATIC);
    }
```

Una rotta statica dice «per quella rete consegna al gateway G». Ma per consegnare a G bisogna sapere da quale scheda uscire, e quindi G deve stare su una rete connessa. Il ciclo interno cerca l'interfaccia la cui rete contiene G.

**Esempio guidato** con `conf/r1_static.conf`, rotta `static 10.0.4.0/24 via 10.0.12.2`:

| `j` | Interfaccia | `via & mask` | `ip & mask` | Uguali? |
|---|---|---|---|---|
| 0 | `eth1`, /24 | 10.0.12.0 | 10.0.1.0 | no |
| 1 | `eth2`, /30 | 10.0.12.2 & 255.255.255.252 = 10.0.12.0 | 10.0.12.0 | **sì**: `ifidx = 1` |

Si chiama `rib_set(10.0.4.0, 24, 10.0.12.2, 1, 1, ORIG_STATIC)`. Le statiche hanno metrica 1 e lettera `S`. Il log *reale* della modalità statica ([`statico.txt`](../relazione/cattura/statico.txt)):

```text
17:25:45.955 [INFO] RIB: + 10.0.1.0/24 via - dev eth1 metrica 1 [C]
17:25:45.955 [INFO] RIB: + 10.0.12.0/30 via - dev eth2 metrica 1 [C]
17:25:45.955 [INFO] RIB: + 10.0.14.0/30 via - dev eth3 metrica 1 [C]
17:25:45.955 [INFO] RIB: + 10.0.4.0/24 via 10.0.12.2 dev eth2 metrica 1 [S]
17:25:45.955 [INFO] RIB: + 10.0.23.0/30 via 10.0.12.2 dev eth2 metrica 1 [S]
17:25:45.955 [INFO] RIB: + 10.0.34.0/30 via 10.0.14.2 dev eth3 metrica 1 [S]
17:25:45.955 [INFO] RIP disabilitato (nessuna interfaccia con opzione rip)
```

Se invece si scrivesse `static 10.0.4.0/24 via 10.0.23.2` (l'indirizzo di R3, che non è un vicino di R1), nessuna interfaccia conterrebbe il gateway e crouter terminerebbe con `rotta statica 10.0.4.0/24: next-hop 10.0.23.2 non su una rete connessa` (*esempio* ricavato dal codice).

**Esercizio 5.1.** Per la terza statica di `r1_static.conf`, `static 10.0.34.0/30 via 10.0.14.2`, calcola l'`ifidx` scelto e scrivi la chiamata a `rib_set`.

> [!success] Soluzione 5.1
> Si prova ogni interfaccia nell'ordine. `eth1`: 10.0.14.2 & 255.255.255.0 = 10.0.14.0, diverso da 10.0.1.0. `eth2`: 10.0.14.2 & 255.255.255.252 = 10.0.14.0, diverso da 10.0.12.0. `eth3`: 10.0.14.2 & 255.255.255.252 = 10.0.14.0, uguale a 10.0.14.1 & 255.255.255.252 = 10.0.14.0. Quindi `ifidx = 2` e la chiamata è `rib_set(10.0.34.0, 30, 10.0.14.2, 2, 1, ORIG_STATIC)`, che corrisponde alla riga `RIB: + 10.0.34.0/30 via 10.0.14.2 dev eth3 metrica 1 [S]` del log reale.

#### **5.4. ripd_init**

[`ripd_init`](../src/ripd.c#L201) decide se RIP è attivo e, se sì, lo avvia:

```c
void ripd_init(struct router *rt)
{
    /* RIP è attivo solo se almeno un'interfaccia ha l'opzione "rip". */
    enabled = false;
    for (int i = 0; i < rt->n_ifaces; i++)
        if (rt->ifaces[i].rip)
            enabled = true;
    if (!enabled) {
        LOG_INFO("RIP disabilitato (nessuna interfaccia con opzione rip)");
        return;
    }
    /* All'avvio chiediamo subito la tabella ai vicini (convergenza rapida,
     * senza aspettare il loro primo annuncio periodico). */
    for (int i = 0; i < rt->n_ifaces; i++)
        if (rt->ifaces[i].rip)
            send_request(rt, i);
    t_periodic = mono_now() + 3 + rand() % 3;   /* primo annuncio nostro fra 3-5 s */
}
```

| Configurazione | `enabled` | Effetto | Log (*reale*) |
|---|---|---|---|
| `r1.conf` | `true` | una Request su ogni interfaccia con `rip`; `t_periodic` fra 3 e 5 s da adesso | `RIP: request iniziale su eth1`, `eth2`, `eth3` |
| `r1_static.conf` | `false` | RIP resta spento per sempre: `ripd_input` e `ripd_tick` escono subito | `RIP disabilitato (nessuna interfaccia con opzione rip)` |

La Request chiede ai vicini di mandare subito tutta la loro tabella, invece di aspettare il loro annuncio periodico: per questo in run1 la rotta verso pc2 compare nello stesso millisecondo dell'avvio. Il formato della Request, gli annunci e i timer sono nel [capitolo 07](07-rip-e-frr.md).

#### **5.5. Il primo dump della tabella**

Prima di entrare nel ciclo, `main` stampa la tabella con `rib_dump`. Nel log *reale* di run1 ([`crouter_log.txt`](../relazione/cattura/run1/crouter_log.txt), righe 12–17) ci sono solo le tre connesse:

```text
================== RIB (tabella di routing) ==================
destinazione         next-hop        dev    met  org  eta'
10.0.1.0/24          -               eth1   1    C    -
10.0.12.0/30         -               eth2   1    C    -
10.0.14.0/30         -               eth3   1    C    -
===============================================================
```

Le risposte di R2 e R4 sono già in viaggio, ma nessuno le ha ancora lette: crouter non ha ancora chiamato `select`. Le righe successive dello stesso log mostrano che cosa succede al primo giro del ciclo:

```text
17:17:20.928 [DBG ] ARP: appresa associazione 10.0.12.2 -> 02:00:00:02:00:00
17:17:20.928 [DBG ] ARP: rispondo a 10.0.12.2 (10.0.12.1 is-at 02:00:00:01:00:02)
17:17:20.928 [DBG ] RIP: response da 10.0.12.2 con 4 entry
17:17:20.928 [INFO] RIB: + 10.0.4.0/24 via 10.0.12.2 dev eth2 metrica 3 [R]
17:17:20.928 [INFO] RIB: + 10.0.23.0/30 via 10.0.12.2 dev eth2 metrica 2 [R]
17:17:20.928 [INFO] RIB: + 10.0.34.0/30 via 10.0.12.2 dev eth2 metrica 3 [R]
```

R2 risponde alla Request in unicast, verso 10.0.12.1. Per farlo deve conoscere il MAC di crouter e lo chiede con ARP; crouter risponde e intanto impara il MAC di R2. Poi arriva la risposta RIP e nascono le prime rotte `R`. Ognuna di queste righe è prodotta da un ramo diverso di `handle_frame` (sezione 9).

> ✅ **Punto di sosta 2.** Devi saper: spiegare i cinque passi di `netio_open` e che cosa scrive ciascuno; dire perché serve `bind` e perché serve la promiscua; calcolare gli argomenti delle tre chiamate `rib_set` per le connesse e quelli di una statica; dire che cosa fa `ripd_init` con `r1.conf` e con `r1_static.conf`.

---

### **6. I segnali**

**Dal corso:** [M4 UD1 L6 — La chiamata select()](../../../M4_Tecniche_programmazione_distribuita/UD1/L6/L6%20-%20Select.md), §10 «Soluzione: gestire i segnali Unix». I comandi `kill` e `pkill` nella pratica sono nel [capitolo 04](04-laboratorio.md).

#### **6.1. Che cos'è un segnale**

Un **segnale** è una notifica asincrona che il kernel consegna a un processo: può arrivare in qualunque istante, indipendentemente da che cosa il processo stia facendo. crouter ne gestisce tre:

| Segnale | Come si invia | Che cosa chiede a crouter |
|---|---|---|
| `SIGINT` | Ctrl-C nel terminale | fermarsi |
| `SIGTERM` | `kill <pid>`, oppure `pkill -x crouter` come fa `demo.sh` | fermarsi |
| `SIGUSR1` | `kill -USR1 <pid>`, oppure `pkill -USR1 -x crouter` | stampare la tabella di routing |

#### **6.2. on_signal e i due flag**

```c
static volatile sig_atomic_t g_stop;   /* 1 = uscire dall'event loop         */
static volatile sig_atomic_t g_dump;   /* 1 = stampare la RIB                */

/* Gestore dei segnali: minimale (nei signal handler si può fare pochissimo
 * in sicurezza). SIGUSR1 chiede il dump della RIB; SIGINT/SIGTERM chiedono
 * l'arresto. Il lavoro vero lo fa l'event loop quando vede i flag. */
static void on_signal(int sig)
{
    if (sig == SIGUSR1)
        g_dump = 1;
    else
        g_stop = 1;
}
```

Il gestore [`on_signal`](../src/main.c#L42) non fa nulla di pesante: imposta un flag. È il ciclo degli eventi, al giro successivo, a leggere il flag e a fare il lavoro vero.

Il corso, nell'esempio della lezione su `select`, fa diversamente: il gestore chiama direttamente `exit(0)`. crouter sceglie il flag per due motivi:

1. un segnale può arrivare a metà di una `printf` o di un aggiornamento della tabella. Dentro un gestore si possono chiamare in sicurezza solo le funzioni dette *async-signal-safe*, e `printf` non lo è (**integrazione**, pagina di manuale `signal-safety(7)`). Scrivere una variabile `volatile sig_atomic_t` invece è sempre sicuro; il significato di `volatile` e `sig_atomic_t` è nel [capitolo 02](02-c-per-reti.md);
2. all'arresto crouter vuole stampare la tabella finale e chiudere i socket in modo ordinato (sezione 11), cosa che con `exit` dentro il gestore non sarebbe possibile in sicurezza.

**Chi usa il risultato.** Solo il ciclo in `main`: `while (!g_stop)` e `if (g_dump)`.

#### **6.3. Quando vengono registrati**

```c
    signal(SIGINT, on_signal);    /* Ctrl-C                                  */
    signal(SIGTERM, on_signal);   /* kill "gentile"                          */
    signal(SIGUSR1, on_signal);   /* dump della RIB su richiesta             */
```

Le tre chiamate stanno **dopo** l'inizializzazione, subito prima del ciclo. Prima di quel punto vale il comportamento predefinito del kernel, che per tutti e tre i segnali è terminare il processo (**integrazione**, `signal(7)`). Un Ctrl-C durante l'avvio quindi ferma crouter all'istante, e non è un problema: non c'è ancora niente da salvare.

C'è un secondo effetto utile. Se un segnale arriva mentre crouter è fermo dentro `select`, la chiamata ritorna subito con errore `EINTR` (su Linux `select` non viene mai fatta ripartire dopo un gestore, `signal(7)`): il ciclo se ne accorge e controlla il flag senza aspettare la fine del timeout (sezione 7.3).

**Esercizio 6.1.** Se uno script mandasse `SIGUSR1` a crouter mentre sta ancora leggendo la configurazione, che cosa succederebbe?

> [!success] Soluzione 6.1
> Il gestore non è ancora registrato, quindi vale l'azione predefinita di `SIGUSR1`, che è terminare il processo. crouter morirebbe senza nessun messaggio di log. Per questo `test/lib.sh` chiede il dump solo dopo aver atteso che crouter abbia imparato le rotte, cioè quando il ciclo è sicuramente partito.

#### **6.4. SIGUSR1 e il dump su richiesta**

Nella demo il dump si chiede da un altro terminale (funzione `rib_dump` di [`test/lib.sh`](../test/lib.sh)):

```sh
pkill -USR1 -x crouter
```

Il kernel consegna il segnale, `on_signal` mette `g_dump = 1`, e al giro successivo il ciclo chiama `rib_dump()` e rimette il flag a 0. La tabella compare nel terminale (o nel file di log) di crouter, non in quello da cui hai mandato il segnale. Un dump *reale* è nel [capitolo 06](06-inoltro.md).

---

### **7. Il ciclo degli eventi**

**Dal corso:** [M4 UD1 L6 — La chiamata select()](../../../M4_Tecniche_programmazione_distribuita/UD1/L6/L6%20-%20Select.md), §1–§7: il problema delle chiamate bloccanti, `fd_set` e le sue macro, il parametro `timeout`. Il riferimento delle macro è nel [capitolo 02](02-c-per-reti.md).

#### **7.1. L'idea, attendere più cose insieme**

**Intuizione.** Un centralinista ha tre telefoni e un'agenda di appuntamenti. Non può restare con la cornetta di un solo telefono all'orecchio, perché perderebbe le chiamate sugli altri due; e deve guardare l'orologio ogni tanto, anche se nessuno chiama, per non mancare gli appuntamenti. crouter è nella stessa situazione: tre socket da cui possono arrivare frame in qualunque momento, e una serie di scadenze (ritrasmissioni ARP, annunci RIP, timeout delle rotte).

`select` risolve entrambi i problemi: addormenta il processo finché **almeno uno** dei socket ha qualcosa da leggere **oppure** finché passa un tempo massimo. Il corso chiama questo schema la terza strategia per gestire più canali (M4 UD1 L6, §2).

#### **7.2. Il codice**

Il ciclo ([`main.c`](../src/main.c#L132), funzione `main`):

```c
    static uint8_t frame[FRAME_BUF_SZ];
    while (!g_stop) {
        /* Prepara l'insieme dei descrittori da osservare in lettura.
         * FD_ZERO azzera l'insieme, FD_SET aggiunge un fd; select vuole
         * anche il valore (max fd + 1). */
        fd_set rfds;
        FD_ZERO(&rfds);
        int maxfd = -1;
        for (int i = 0; i < rt.n_ifaces; i++) {
            FD_SET(rt.ifaces[i].fd, &rfds);
            if (rt.ifaces[i].fd > maxfd)
                maxfd = rt.ifaces[i].fd;
        }
        /* Timeout di 500 ms: se non arriva nulla, select ritorna comunque e
         * andiamo lo stesso a far girare i timer sotto. */
        struct timeval tv = { 0, 500 * 1000 };
        int rc = select(maxfd + 1, &rfds, NULL, NULL, &tv);
        if (rc < 0 && errno != EINTR) {      /* errore vero (non un segnale) */
            LOG_ERR("select: %s", strerror(errno));
            break;
        }
        /* Se ci sono socket pronti, li svuotiamo tutti (netio_recv è non
         * bloccante e torna 0 quando l'interfaccia non ha altro). */
        if (rc > 0)
            for (int i = 0; i < rt.n_ifaces; i++)
                if (FD_ISSET(rt.ifaces[i].fd, &rfds)) {
                    ssize_t n;
                    while ((n = netio_recv(&rt.ifaces[i], frame, sizeof frame)) > 0)
                        handle_frame(&rt, i, frame, (size_t)n);
                }

        /* Timer: ritrasmissioni/scadenze ARP e macchina a stati RIP. */
        arp_tick(&rt, mono_now());
        ripd_tick(&rt);

        /* Richiesta di dump della RIB (SIGUSR1). */
        if (g_dump) {
            rib_dump();
            g_dump = 0;
        }
    }
```

`frame` è **un solo buffer** di 2048 byte (`FRAME_BUF_SZ`), dichiarato `static` e riusato per ogni frame. Ogni chiamata a `netio_recv` lo sovrascrive: chi vuole conservare un frame oltre il giro corrente deve copiarlo. È esattamente ciò che fa la coda ARP ([capitolo 06](06-inoltro.md)).

#### **7.3. Un giro del ciclo passo per passo**

Supponiamo (*esempio*) che i tre socket abbiano i descrittori 3, 4 e 5, nell'ordine di `ifaces[]`.

1. **Preparazione dell'insieme.** `FD_ZERO` svuota `rfds`; `FD_SET` vi accende i bit 3, 4 e 5; `maxfd` diventa 5. L'insieme va ricostruito a ogni giro perché `select` lo **modifica**: al ritorno vi lascia accesi solo i descrittori pronti (**integrazione**, pagina di manuale `select(2)`; vale anche per `tv`, che Linux aggiorna con il tempo rimasto).
2. **Attesa.** `select(6, &rfds, NULL, NULL, &tv)`: 6 è «massimo + 1»; i due `NULL` dicono che non interessa sapere quando si può scrivere né le condizioni eccezionali; `tv` vale 0 secondi e 500 000 microsecondi.
3. **Il valore di ritorno** decide che cosa fare:

| `rc` | Significato | Che cosa fa il ciclo |
|---|---|---|
| maggiore di 0 | `rc` socket sono pronti | passo 4 |
| 0 | sono passati 500 ms senza frame | salta al passo 5 |
| -1 con `errno == EINTR` | un segnale ha interrotto l'attesa | salta al passo 5; al controllo del `while` vedrà `g_stop` |
| -1 con un altro `errno` | errore vero | stampa `select: …` ed esce dal ciclo |

4. **Svuotamento.** Per ogni interfaccia il cui bit è rimasto acceso (`FD_ISSET`) chiama `netio_recv` finché restituisce 0, e passa ogni frame a `handle_frame(&rt, i, frame, n)`. Si svuota tutta la coda e non un solo frame, così un treno di pacchetti arrivati insieme viene elaborato in un solo giro.
5. **Timer.** `arp_tick` e `ripd_tick` vengono chiamate a **ogni** giro, sia dopo un frame sia dopo un timeout.
6. **Dump.** Se `g_dump` vale 1, stampa la tabella e rimette il flag a 0.

#### **7.4. Due giri d'esempio**

**Giro con la rete silenziosa** (*esempio*). Nessun frame arriva: `select` ritorna 0 dopo 500 ms; nessuno svuotamento; `arp_tick` non trova niente da ritrasmettere; `ripd_tick` confronta l'ora con le scadenze e, se è il momento, spedisce l'annuncio periodico. Il ciclo fa così circa due giri al secondo anche a rete ferma.

**Giro con un ping da pc1 a pc2.** Il frame arriva su `eth1`: `select` ritorna 1 con acceso il bit di `eth1`; `netio_recv` restituisce 98 byte; `handle_frame(&rt, 0, frame, 98)` lo passa a `forward_ip`, che lo trasmette su `eth2`; la seconda chiamata a `netio_recv` su `eth1` restituisce 0; poi i timer. La risposta di pc2 arriva poco dopo su `eth2` e viene elaborata in un altro giro, con `ifidx = 1`. Nel log *reale* ([`02_pacchetto.txt`](../relazione/cattura/run1/02_pacchetto.txt)) le due elaborazioni cadono nello stesso millisecondo:

```text
17:17:26.699 [DBG ] inoltro 10.0.1.100 -> 10.0.4.100 via 10.0.12.2 dev eth2 ttl=63
17:17:26.699 [DBG ] inoltro 10.0.4.100 -> 10.0.1.100 via diretto dev eth1 ttl=61
```

#### **7.5. I timer, arp_tick e ripd_tick**

| Funzione | Che cosa controlla a ogni giro | Dettagli |
|---|---|---|
| [`arp_tick`](../src/arp.c#L220) | richieste ARP da ritrasmettere, pacchetti in attesa da scartare, voci della cache scadute | [capitolo 06](06-inoltro.md) |
| [`ripd_tick`](../src/ripd.c#L392) | rotte RIP senza aggiornamenti da 180 s, rotte da cancellare dopo altri 120 s, triggered update in sospeso, annuncio periodico | [capitolo 07](07-rip-e-frr.md) |

Entrambe misurano il tempo con [`mono_now`](../src/common.h#L155), che legge un orologio **monotono** (`CLOCK_MONOTONIC`) in **secondi interi**. Monotono vuol dire che non torna mai indietro, nemmeno se qualcuno cambia l'ora del sistema: un timer di 180 s non può scadere in anticipo per una correzione dell'orologio. La risoluzione di un secondo basta per timer che si misurano in secondi.

Il timeout di 500 ms è quindi il **battito** dei timer: fa tornare `select` anche in assenza di traffico. I controlli avvengono a ogni giro, la cui durata dipende anche da scheduling e lavoro sui frame. I tempi *reali* degli annunci periodici in run1 confermano il comportamento atteso: il primo 3,3 s dopo l'avvio, il secondo 27,8 s dopo il primo, il terzo 32 s dopo il secondo ([`crouter_log.txt`](../relazione/cattura/run1/crouter_log.txt), righe 53, 93 e 302).

#### **7.6. Perché un solo thread e perché select**

**Un solo thread.** Tutto lo stato (tabella, cache, timer) viene toccato da un solo flusso di esecuzione, quindi non servono lock e non possono esserci *race condition*, cioè errori dovuti a due flussi che modificano gli stessi dati nello stesso momento. Il prezzo è che un'elaborazione lenta bloccherebbe tutto; qui ogni elaborazione dura microsecondi.

**`select` e non un `recvfrom` bloccante.** Le interfacce sono tre: un `recvfrom` bloccante su `eth1` non si accorgerebbe dei frame su `eth2`, e non tornerebbe mai se pc1 tacesse, fermando anche i timer. `select` sorveglia tutti i socket insieme e offre il timeout che fa da orologio.

**Esercizio 7.1.** Se il timeout fosse `NULL` (attesa infinita), che cosa smetterebbe di funzionare su una rete in cui nessuno trasmette?

> [!success] Soluzione 7.1
> Con `NULL`, `select` ritorna solo quando arriva un frame. A rete silenziosa crouter resterebbe addormentato: `ripd_tick` non verrebbe chiamata, quindi niente annunci periodici e nessun controllo dei timeout delle rotte; `arp_tick` non ritrasmetterebbe le richieste e non scarterebbe i pacchetti in coda. Nella demo il problema sarebbe mascherato dagli annunci dei vicini ogni 25–35 s, che risveglierebbero crouter, ma i timer avanzerebbero a scatti e non quando devono.

> ✅ **Punto di sosta 3.** Devi saper: descrivere un giro del ciclo con i quattro esiti di `select`; spiegare perché `rfds` si ricostruisce a ogni giro; dire che cosa fanno `arp_tick` e `ripd_tick` e perché il timeout è necessario; spiegare perché `frame` va copiato se lo si vuole conservare.

---

### **8. netio_recv, che cosa arriva a crouter**

**Dal corso:** [M4 UD1 L4 — Funzioni di comunicazione via socket](../../../M4_Tecniche_programmazione_distribuita/UD1/L4%20-%20Funzioni%20di%20comunicazione%20via%20socket.md), §4 «recvfrom()». Il campo `sll_pkttype` è un'**integrazione** (pagina di manuale `packet(7)`).

#### **8.1. La lettura non bloccante**

[`netio_recv`](../src/netio.c#L93) legge un frame dal socket di un'interfaccia:

```c
ssize_t netio_recv(struct iface *ifc, uint8_t *buf, size_t sz)
{
    /* Ciclo perché alcuni casi ("riprova") richiedono di rileggere senza
     * uscire dalla funzione. */
    for (;;) {
        struct sockaddr_ll from;         /* chi/come è arrivato il frame       */
        socklen_t fl = sizeof from;
        /* recvfrom con MSG_DONTWAIT = lettura NON bloccante: se non c'è
         * nulla ritorna subito -1 con errno EAGAIN/EWOULDBLOCK. 'from' ci
         * dà, tra l'altro, il "packet type" (unicast a noi, broadcast,
         * ecc.) in sll_pkttype. */
        ssize_t n = recvfrom(ifc->fd, buf, sz, MSG_DONTWAIT,
                             (struct sockaddr *)&from, &fl);
        if (n < 0) {
            if (errno == EINTR)          /* interrotta da un segnale: riprova  */
                continue;
            /* EAGAIN/EWOULDBLOCK = "niente da leggere ora": non è un errore,
             * torniamo 0. Ogni altro errno è anomalo e va segnalato. */
            if (errno != EAGAIN && errno != EWOULDBLOCK)
                LOG_WARN("recvfrom(%s): %s", ifc->name, strerror(errno));
            return 0;
        }
        /* AF_PACKET riflette anche i frame che NOI trasmettiamo: vanno
         * scartati o li riprocesseremmo. */
        if (from.sll_pkttype == PACKET_OUTGOING)
            continue;
        /* In promiscua riceviamo anche frame indirizzati (a livello 2) ad
         * altri host: non ci riguardano. */
        if (from.sll_pkttype == PACKET_OTHERHOST)
            continue;
        return n;                        /* frame buono: 'n' byte in buf       */
    }
}
```

- **Riceve:** l'interfaccia, il buffer `frame` del ciclo e la sua dimensione, 2048.
- **Modifica:** il contenuto di `buf`.
- **Restituisce:** il numero di byte del frame, oppure 0 se non c'è più niente da leggere.
- **Chi la chiama:** il ciclo degli eventi, in un `while` che si ferma al primo 0.

`MSG_DONTWAIT` rende la lettura **non bloccante**: se non c'è nulla, `recvfrom` torna subito con l'errore `EAGAIN`, e la funzione lo traduce in 0. Il blocco avviene solo in `select`, mai qui.

| Esito di `recvfrom` | Che cosa fa `netio_recv` |
|---|---|
| `n` byte, frame per noi | restituisce `n` |
| `n` byte, ma `PACKET_OUTGOING` o `PACKET_OTHERHOST` | lo ignora e rilegge |
| -1 con `EINTR` | rilegge |
| -1 con `EAGAIN` o `EWOULDBLOCK` | restituisce 0: coda vuota |
| -1 con un altro errore | `WARN` e restituisce 0 |

#### **8.2. Che cosa scarta**

Insieme al frame, `recvfrom` riempie una `struct sockaddr_ll` con alcune informazioni sul suo arrivo. Il campo `sll_pkttype` dice che tipo di frame è, secondo il MAC di destinazione:

| `sll_pkttype` | Quando | Esempio nella demo | Esito |
|---|---|---|---|
| `PACKET_HOST` | MAC di destinazione = il nostro | il ping di pc1 verso `02:00:00:01:00:01` | passa |
| `PACKET_BROADCAST` | destinazione `ff:ff:ff:ff:ff:ff` | la domanda ARP di pc1 per 10.0.1.1 | passa |
| `PACKET_MULTICAST` | bit di gruppo acceso | l'annuncio RIP di R2 verso `01:00:5e:00:00:09` | passa |
| `PACKET_OTHERHOST` | MAC di un altro host, visto solo grazie alla promiscua | non succede su un cavo punto a punto | scartato |
| `PACKET_OUTGOING` | è un frame **trasmesso** da questa macchina, che il socket rimostra | ogni frame che crouter manda con `netio_send` | scartato |

**Perché scartare `PACKET_OUTGOING`.** Un socket `AF_PACKET` con `ETH_P_ALL` vede passare anche i frame in uscita. Senza il filtro, ecco che cosa accadrebbe al ping di pc1 (*esempio ragionato sul codice*, non misurato):

1. crouter riceve il ping su `eth1` e lo trasmette su `eth2` con TTL 63;
2. il socket di `eth2` gli rimostra quel frame;
3. `handle_frame` lo tratta come appena arrivato: la destinazione 10.0.4.100 non è sua, quindi `forward_ip` lo inoltra di nuovo, con TTL 62, ancora su `eth2`;
4. il giro si ripete finché il TTL arriva a 1, e R2 riceve decine di copie dello stesso pacchetto.

Per i messaggi RIP che crouter stesso spedisce c'è anche una seconda difesa: `ripd_input` ignora i Response il cui mittente è un indirizzo di crouter.

#### **8.3. I controlli di lunghezza**

`netio_recv` non controlla le lunghezze: restituisce ciò che il kernel consegna. Il buffer di 2048 byte è più grande del frame più lungo possibile con MTU 1500, cioè 1514 byte ([capitolo 01, sezione 3.2](01-protocolli-e-sistema.md#%2A%2A3.2.%20La%20dimensione%20dei%20frame%20e%20l'MTU%2A%2A)). Se mai arrivasse un frame più lungo, `recvfrom` senza l'opzione `MSG_TRUNC` ne copierebbe solo i primi 2048 byte e restituirebbe 2048 (**integrazione**, `packet(7)` e `recv(2)`); i controlli successivi su `tot_len` lo scarterebbero.

I controlli veri stanno in ogni funzione che legge un header, **prima** di leggerlo. È la regola del [capitolo 02](02-c-per-reti.md): non si sovrappone una struct a byte che potrebbero non esserci.

| Dove | Controllo | Scarta se |
|---|---|---|
| `handle_frame` | header Ethernet | `len < 14` |
| `arp_input` | messaggio ARP | `len < 14 + 28` |
| `ipv4_valid` | header IPv4 | meno di 20 byte, IHL < 20 o oltre i byte ricevuti, `tot_len` minore dell'header o maggiore dei byte ricevuti |
| `handle_frame`, ramo UDP | header UDP | `tot_len < IHL + 8` |
| `ripd_input` | messaggio RIP | UDP più corto di 12 byte, UDP oltre `tot_len`, voci non multiple di 20 byte |
| `icmp_input` | header ICMP | meno di 8 byte |
| `arp_output` | copia nella coda | frame più lungo di 2048 byte |

**Esercizio 8.1.** Per ciascun frame di' quale `sll_pkttype` vedrebbe crouter su `eth2` e se `netio_recv` lo restituisce: (a) annuncio RIP periodico di R2; (b) la risposta di pc2 al ping di pc1, mandata da R2 a crouter; (c) un annuncio RIP che crouter stesso spedisce su `eth2`.

> [!success] Soluzione 8.1
> (a) Il MAC di destinazione è `01:00:5e:00:00:09`, con il bit di gruppo acceso: `PACKET_MULTICAST`, restituito. (b) R2 lo indirizza al MAC di `eth2` di crouter, `02:00:00:01:00:02`: `PACKET_HOST`, restituito. (c) È un frame in uscita: `PACKET_OUTGOING`, scartato con `continue`, e `netio_recv` passa a leggere il frame successivo.

---

### **9. handle_frame, lo smistamento**

**Dal corso:** [M2 UD2 L1 — Internet Protocol](../../../M2_Protocolli_rete_TCP_IP/UD2/L1%20-%20Internet%20Protocol%20%28IP%29.md), §1.3.1 (campi dell'header) e §1.5 «Il ruolo dei router». Il demultiplexing come idea è nel [capitolo 01, sezione 2.3](01-protocolli-e-sistema.md#%2A%2A2.3.%20Demultiplexing,%20il%20viaggio%20all'indietro%2A%2A); qui lo leggiamo nel codice.

#### **9.1. Argomenti e contratto**

[`handle_frame`](../src/main.c#L55) è il centralino di crouter:

```c
static void handle_frame(struct router *rt, int ifidx, uint8_t *frame, size_t len)
```

| Argomento | Esempio (ping di pc1 verso pc2) |
|---|---|
| `rt` | `&rt`, lo stato del router |
| `ifidx` | 0, cioè `eth1`: l'interfaccia da cui il frame è arrivato |
| `frame` | il buffer del ciclo, con i 98 byte del frame |
| `len` | 98 |

Non restituisce nulla. Ogni ramo termina in uno di due modi: chiama il modulo competente, oppure scarta il frame con un semplice `return`. Il modulo chiamato può **modificare il frame in loco**: `forward_ip`, `arp_input` e `icmp_input` riscrivono proprio quei byte prima di trasmetterli.

#### **9.2. Le decisioni in ordine**

Le decisioni di `handle_frame` sono una cascata: ogni controllo si fa solo se i precedenti non hanno già deciso.

| N. | Condizione | Esito | Dove prosegue |
|---|---|---|---|
| 1 | `len < 14` | scarto | — |
| 2 | EtherType `0x0806` | ARP | `arp_input`, [capitolo 06](06-inoltro.md) |
| 3 | EtherType diverso da `0x0800` | scarto | — |
| 4 | `ipv4_valid` falso | scarto silenzioso, riga `[DBG ]` | — |
| 5 | destinazione nostra, `224.0.0.9` o broadcast | **consegna locale**, passi 6–10 | — |
| 6 | …ma frammento non iniziale | scarto | — |
| 7 | …UDP con `tot_len` troppo corto | scarto | — |
| 8 | …UDP verso la porta 520 | RIP | `ripd_input`, [capitolo 07](07-rip-e-frr.md) |
| 9 | …UDP verso un'altra porta di un nostro IP | errore | `icmp_send_error`, Port Unreachable |
| 10 | …ICMP verso un nostro IP | ping al router | `icmp_input`, Echo Reply |
| 11 | …qualsiasi altro caso di consegna locale | scarto | — |
| 12 | destinazione multicast | scarto | — |
| 13 | tutto il resto | **inoltro** | `forward_ip`, [capitolo 06](06-inoltro.md) |

Le sottosezioni seguenti leggono il codice di ogni gruppo di righe.

#### **9.3. Il demultiplexing per EtherType**

```c
    struct iface *ifc = &rt->ifaces[ifidx];
    if (len < ETH_HDR_LEN)                   /* nemmeno un header Ethernet   */
        return;
    struct eth_hdr *eh = (struct eth_hdr *)frame;
    uint16_t et = ntohs(eh->ethertype);

    /* (1) Demultiplexing per EtherType: ARP al suo modulo, IPv4 prosegue,
     * tutto il resto si scarta. */
    if (et == ETHERTYPE_ARP) {
        arp_input(rt, ifidx, frame, len);
        return;
    }
    if (et != ETHERTYPE_IPV4)
        return;
```

La `struct eth_hdr` viene sovrapposta ai primi 14 byte del buffer ([capitolo 02](02-c-per-reti.md)). L'EtherType sta nei byte 12 e 13: per il ping sono `08 00`, che `ntohs` trasforma nel numero `0x0800`. Per una domanda ARP sono `08 06`. Qualsiasi altro valore, per esempio IPv6 (`0x86dd`), viene scartato: crouter è un router solo IPv4, e nella demo IPv6 è comunque disattivato nei namespace.

#### **9.4. La validazione con ipv4_valid**

```c
    if (!ipv4_valid(frame + ETH_HDR_LEN, len - ETH_HDR_LEN)) {
        LOG_DEBUG("IPv4 non valido su %s, scarto silenzioso", ifc->name);
        return;
    }
```

[`ipv4_valid`](../src/parse.c#L68) riceve il puntatore al primo byte dopo l'header Ethernet e il numero di byte disponibili da lì in poi, 84 per il ping:

```c
bool ipv4_valid(const uint8_t *p, size_t avail)
{
    /* 1) ci devono essere almeno 20 byte per l'header minimo */
    if (avail < sizeof(struct ipv4_hdr))
        return false;
    const struct ipv4_hdr *ih = (const struct ipv4_hdr *)p;
    /* 2) il nibble alto di ver_ihl deve valere 4 (IPv4) */
    if ((ih->ver_ihl >> 4) != 4)
        return false;
    /* 3) IHL (nibble basso) è in parole da 32 bit: *4 dà i byte. Deve
     *    essere >= 20 (header minimo) e non oltre i byte disponibili. */
    size_t ihl = (size_t)(ih->ver_ihl & 0x0F) * 4;
    if (ihl < 20 || ihl > avail)
        return false;
    /* 4) tot_len (header+dati) coerente: non minore dell'header, non
     *    maggiore dei byte realmente ricevuti */
    size_t tot = ntohs(ih->tot_len);
    if (tot < ihl || tot > avail)
        return false;
    /* 5) checksum dell'header: deve verificare a 0 (vedi commento in testa) */
    if (inet_cksum(p, ihl) != 0)
        return false;
    return true;
}
```

**Esempio guidato sull'header reale** del ping di run1 in ingresso ([`02_pacchetto.txt`](../relazione/cattura/run1/02_pacchetto.txt)): `4500 0054 f89e 4000 4001 2843 0a00 0164 0a00 0464`. I campi sono spiegati nel [capitolo 01, sezione 4.2](01-protocolli-e-sistema.md#%2A%2A4.2.%20L'header%20IPv4%20campo%20per%20campo%2A%2A).

| Controllo | Valore letto | Esito |
|---|---|---|
| 1, byte disponibili | `avail` = 84 ≥ 20 | ok |
| 2, versione | `0x45 >> 4` = 4 | ok |
| 3, lunghezza dell'header | `0x45 & 0x0F` = 5, per 4 = 20 byte; 20 ≤ 84 | ok |
| 4, lunghezza totale | `0x0054` = 84; 20 ≤ 84 ≤ 84 | ok |
| 5, checksum | somma delle 10 parole **compreso** il checksum = `0x1fffe`; ripiegata dà `0xffff`; complementata dà 0 | ok |

Il procedimento del checksum, con il conto a mano dello stesso header, è nel [capitolo 01, sezione 4.4](01-protocolli-e-sistema.md#%2A%2A4.4.%20Il%20checksum%20Internet%2A%2A). Qui conta la proprietà che usa il codice: su un header integro la somma di **tutte** le parole, checksum compreso, ripiegata vale `0xffff`, e il suo complemento vale 0.

**Lo scarto silenzioso.** Un header malformato non riceve nessuna risposta ICMP. Se l'header è corrotto, potrebbe essere corrotto anche l'indirizzo del mittente: risponderemmo a un host a caso, oppure a un indirizzo falsificato apposta. Il test di robustezza lo mostra (*reale*, [`robustezza.txt`](../relazione/cattura/robustezza.txt)): dei frame malformati spediti dal fuzzer, 1500 finiscono qui, contati per riga di log, e crouter continua a funzionare.

```text
   1500 [DBG ] IPv4 non valido su eth1, scarto silenzioso
```

> ⚠️ **Il fuzzer non arriva a RIP.** Quei frame hanno il checksum IP a zero e vengono fermati da `ipv4_valid`: nessuno raggiunge il parser di RIP. Lo dichiara anche la relazione; è un limite del test, non di crouter.

**Esercizio 9.1.** Verifica che passi il controllo 5 anche l'header del ping di run2 ([`02_pacchetto.txt`](../relazione/cattura/run2/02_pacchetto.txt)): `4500 0054 1c48 4000 4001 049a 0a00 0164 0a00 0464`.

> [!success] Soluzione 9.1
> Si sommano le dieci parole in esadecimale, una alla volta: `4500 + 0054 = 4554`; `+ 1c48 = 619c`; `+ 4000 = a19c`; `+ 4001 = e19d`; `+ 049a = e637`; `+ 0a00 = f037`; `+ 0164 = f19b`; `+ 0a00 = fb9b`; `+ 0464 = ffff`. Non c'è nessun riporto da ripiegare e la somma vale già `0xffff`; il complemento è 0, quindi `inet_cksum` restituisce 0 e l'header è valido.

#### **9.5. Consegna locale o inoltro, le tre condizioni**

Superata la validazione, `handle_frame` decide se il pacchetto è **per crouter** o **da inoltrare**:

```c
    struct ipv4_hdr *ih = (struct ipv4_hdr *)(frame + ETH_HDR_LEN);
    size_t   ihl = (size_t)(ih->ver_ihl & 0x0F) * 4;
    uint32_t d   = ih->daddr;

    bool to_us      = ip_is_ours(rt, d);
    bool rip_mcast  = (d == htonl(RIP_MCAST_HOST));
    bool bcast      = (d == 0xFFFFFFFFu) || (d == (ifc->ip | ~ifc->mask));
    bool first_frag = (ntohs(ih->frag_off) & 0x1FFF) == 0;
```

(Dal codice è omesso il commento che precede le quattro variabili.)

- **`to_us`**: [`ip_is_ours`](../src/common.h#L198) confronta la destinazione con gli indirizzi di **tutte** le interfacce, non solo di quella d'ingresso:

```c
static inline bool ip_is_ours(const struct router *rt, uint32_t ip)
{
    for (int i = 0; i < rt->n_ifaces; i++)
        if (rt->ifaces[i].ip == ip)
            return true;
    return false;
}
```

- **`rip_mcast`**: la destinazione è 224.0.0.9, il gruppo dei router RIPv2. `RIP_MCAST_HOST` vale `0xE0000009` in host order, quindi va convertito con `htonl` prima del confronto.
- **`bcast`**: broadcast limitato (255.255.255.255) oppure broadcast della rete dell'interfaccia d'ingresso. `ifc->mask` ha a 1 i bit di rete; `~ifc->mask` ha a 1 i bit di host; l'OR con l'indirizzo mette a 1 tutti i bit di host.
- **`first_frag`**: i 13 bit bassi di `frag_off` sono l'offset del frammento ([capitolo 01, sezione 4.5](01-protocolli-e-sistema.md#%2A%2A4.5.%20La%20frammentazione,%20solo%20l'idea%2A%2A)). Solo il primo frammento, con offset 0, contiene l'header UDP o ICMP; crouter non ricompone i frammenti.

I valori di `bcast` per le tre interfacce (sono i broadcast dell'esercizio 1.1):

| Interfaccia d'ingresso | `ifc->ip` | `~ifc->mask` | `ifc->ip | ~ifc->mask` |
|---|---|---|---|
| `eth1` | 10.0.1.1 | 0.0.0.255 | 10.0.1.255 |
| `eth2` | 10.0.12.1 | 0.0.0.3 | 10.0.12.3 |
| `eth3` | 10.0.14.1 | 0.0.0.3 | 10.0.14.3 |

**Esempio guidato.** Un ping da pc1 verso 10.0.14.1, l'indirizzo di `eth3`, entra da `eth1`. `ip_is_ours` scorre le interfacce: 10.0.1.1 no, 10.0.12.1 no, 10.0.14.1 sì. `to_us` è vero: il pacchetto è per crouter, anche se è entrato da un'altra scheda. Risposta *reale*, mattina del 7/12/2026: `64 bytes from 10.0.14.1`.

#### **9.6. La consegna locale**

```c
    if (to_us || rip_mcast || bcast) {
        if (!first_frag)                     /* frammenti successivi: ignora  */
            return;
        if (ih->proto == IPPROTO_UDP) {
            if (ntohs(ih->tot_len) < ihl + sizeof(struct udp_hdr))
                return;
            struct udp_hdr *uh = (struct udp_hdr *)(frame + ETH_HDR_LEN + ihl);
            if (ntohs(uh->dport) == RIP_PORT) {   /* UDP/520 -> il demone RIP */
                ripd_input(rt, ifidx, frame, len);
                return;
            }
            /* UDP verso una porta chiusa di un nostro IP -> Port Unreachable
             * (non per i broadcast/multicast, dove non ha senso). */
            if (to_us)
                icmp_send_error(rt, ifidx, frame, len,
                                ICMP_DEST_UNREACH, ICMP_CODE_PORT_UNREACH);
            return;
        }
        if (ih->proto == IPPROTO_ICMP && to_us) {   /* ping verso di noi      */
            icmp_input(rt, ifidx, frame, len);
            return;
        }
        return;   /* altri protocolli destinati a noi: non gestiti, ignora   */
    }
```

Il protocollo nell'header IP dice che cosa c'è dentro: 17 UDP, 1 ICMP ([capitolo 01, sezione 2.3](01-protocolli-e-sistema.md#%2A%2A2.3.%20Demultiplexing,%20il%20viaggio%20all'indietro%2A%2A)). L'header UDP sta subito dopo l'header IP, all'offset `14 + ihl` del frame.

| Pacchetto (*esempio*, con la fonte quando è reale) | Condizione vera | Esito |
|---|---|---|
| annuncio RIP di R2 verso 224.0.0.9 | `rip_mcast` | `ripd_input` |
| risposta RIP di R2 verso 10.0.12.1, dopo la Request iniziale | `to_us` | `ripd_input` (*reale*, run1: `RIP: response da 10.0.12.2 con 4 entry`) |
| `traceroute` UDP verso 10.0.1.1, porta 33434 | `to_us` | Port Unreachable: il `traceroute` termina al primo salto (*reale*, mattina del 7/12/2026) |
| datagramma UDP in broadcast verso 255.255.255.255, porta 67 | `bcast` | scarto: nessun errore verso un broadcast |
| `ping 10.0.1.1` | `to_us` | `icmp_input`, Echo Reply: `64 bytes from 10.0.1.1: icmp_seq=1 ttl=64` (*reale*, mattina del 7/12/2026) |
| `ping -b 10.0.1.255` | `bcast`, ma non `to_us` | scarto: crouter non risponde ai ping in broadcast |
| connessione TCP verso 10.0.1.1 | `to_us` | scarto: crouter non ha servizi TCP, il client aspetta fino al timeout |

Port Unreachable ed Echo Reply sono costruiti nel [capitolo 06](06-inoltro.md); il trattamento dei messaggi RIP nel [capitolo 07](07-rip-e-frr.md).

#### **9.7. Multicast e inoltro**

```c
    if (IN_MULTICAST(ntohl(d)))
        return;

    forward_ip(rt, ifidx, frame, len);
```

Un multicast diverso da 224.0.0.9 non è per crouter, e crouter non fa routing multicast: lo scarta. `IN_MULTICAST` è una macro di `<netinet/in.h>` che riconosce gli indirizzi da 224.0.0.0 a 239.255.255.255; vuole l'indirizzo in host order, da cui `ntohl`.

Tutto ciò che resta è un pacchetto unicast per qualcun altro: va a [`forward_ip`](../src/forward.c#L16), con gli stessi quattro argomenti. Da qui prosegue il [capitolo 06](06-inoltro.md).

#### **9.8. Sette frame della demo, smistati**

| Frame | Fonte | Passi della tabella 9.2 | Funzione finale |
|---|---|---|---|
| domanda ARP di R2 per 10.0.12.1 | *reale*, run1, `ARP: rispondo a 10.0.12.2 …` | 2 | `arp_input` |
| risposta RIP di R2 verso 10.0.12.1 | *reale*, run1, `RIP: response da 10.0.12.2 con 4 entry` | 3, 4, 5, 8 | `ripd_input` |
| ping di pc1 verso pc2 | *reale*, run1, [`02_pacchetto.txt`](../relazione/cattura/run1/02_pacchetto.txt) | 3, 4, 13 | `forward_ip`, che lo inoltra |
| ping con TTL 1 verso pc2 | *reale*, run1, [`05_icmp_http.txt`](../relazione/cattura/run1/05_icmp_http.txt) | 3, 4, 13 | `forward_ip`, che risponde Time Exceeded |
| ping verso 10.9.9.9 | *reale*, run1, [`05_icmp_http.txt`](../relazione/cattura/run1/05_icmp_http.txt) | 3, 4, 13 | `forward_ip`, che risponde Net Unreachable |
| ping verso 10.0.1.1 | *reale*, mattina del 7/12/2026 | 3, 4, 5, 10 | `icmp_input` |
| frame del fuzzer con checksum a zero | *reale*, [`robustezza.txt`](../relazione/cattura/robustezza.txt) | 3, 4 | nessuna: scarto silenzioso |

Un ottavo frame non arriva nemmeno qui: quello che crouter stesso trasmette, scartato da `netio_recv` come `PACKET_OUTGOING`.

Notare il ping con TTL 1: `handle_frame` non guarda il TTL. È `forward_ip` a farlo, perché il TTL conta solo per i pacchetti da inoltrare.

**Esercizio 9.2.** Indica il ramo di `handle_frame` e la funzione finale per: (a) un datagramma UDP da pc1 verso 10.0.12.1, porta 53; (b) un ping da pc1 verso 10.0.12.3; (c) un ping da pc1 verso 10.0.12.2; (d) un frame con EtherType `0x86dd`.

> [!success] Soluzione 9.2
> (a) 10.0.12.1 è un indirizzo di crouter, quindi `to_us` è vero anche se il pacchetto entra da `eth1`. È UDP, porta diversa da 520: `icmp_send_error` con Port Unreachable.
> (b) Il pacchetto entra da `eth1`, quindi `bcast` confronta con il broadcast di `eth1`, 10.0.1.255: falso. `to_us` è falso, 10.0.12.3 non è multicast: finisce in `forward_ip`. La rotta connessa 10.0.12.0/30 lo manderebbe su `eth2` con next hop 10.0.12.3, che nessuno possiede: la risoluzione ARP fallirebbe ([capitolo 06](06-inoltro.md)). Solo se il pacchetto entrasse da `eth2` sarebbe riconosciuto come broadcast.
> (c) Non è nostro, non è multicast: `forward_ip`, che lo consegna direttamente a R2 sulla rete connessa di `eth2`.
> (d) Non è ARP né IPv4: scarto al passo 3.

> ✅ **Punto di sosta 4.** Devi saper: elencare in ordine le decisioni di `handle_frame`; spiegare i cinque controlli di `ipv4_valid` e verificare a mano il checksum di un header; calcolare `bcast` per ogni interfaccia; dire dove finiscono un ping al router, un ping a pc2, un annuncio RIP e un `traceroute` verso il router.

---

### **10. Chi possiede quale stato**

Tutto lo stato di crouter è in variabili statiche a dimensione fissa. La tabella dice chi lo possiede, chi lo scrive e chi lo legge.

| Modulo | Stato | Dimensione | Chi lo scrive | Chi lo legge |
|---|---|---|---|---|
| `main.c` | `rt`: interfacce e loro numero | 8 interfacce al massimo | `config_load`, `netio_open` | quasi tutte le funzioni, ricevendo `rt` come argomento |
| `main.c` | `st[]`, rotte statiche lette dal file | 32 | `config_load` | solo `main`, all'avvio |
| `main.c` | `frame[]` | 2048 byte | `netio_recv` | `handle_frame` e i moduli che chiama, solo nel giro corrente |
| `main.c` | `g_stop`, `g_dump` | 2 flag | `on_signal`, il ciclo | il ciclo |
| `rib.c` | `tab[]`, la tabella di routing | 128 voci | `rib_set`, `rib_delete`, `process_entry` e `ripd_tick` (direttamente sui campi) | `rib_lookup` per l'inoltro, `send_update` per gli annunci, `rib_dump` |
| `arp.c` | `cache[]` | 64 voci | `arp_learn`, `arp_tick` | `arp_lookup` |
| `arp.c` | `pend[]`, la coda | 16 frame | `arp_output`, `flush_pending`, `arp_tick` | `flush_pending`, `arp_tick` |
| `ripd.c` | `enabled`, `t_periodic`, `t_trigger` | 3 variabili | `ripd_init`, `ripd_tick`, `schedule_trigger` | `ripd_input`, `ripd_tick` |
| `icmp.c` | contatore `ip_id` degli errori | 1 | `icmp_send_error` | `icmp_send_error` |
| `log.c` | `g_level`, `g_color` | 2 | `log_set_level`, `log_msg` | `log_msg` |

Nel codice di crouter non c'è nessuna `malloc`: le tabelle hanno dimensione fissa e quando sono piene crouter lo segnala (`RIB piena`, `coda di risoluzione piena`). Valgrind lo conferma (*reale*, [`robustezza.txt`](../relazione/cattura/robustezza.txt), dopo ping, `traceroute` e fuzzing):

```text
==696== HEAP SUMMARY:
==696==     in use at exit: 0 bytes in 0 blocks
==696==   total heap usage: 11 allocs, 11 frees, 11,382 bytes allocated
==696== All heap blocks were freed -- no leaks are possible
==696== ERROR SUMMARY: 0 errors from 0 contexts (suppressed: 0 from 0)
```

Le 11 allocazioni non vengono da crouter, ma dalla libreria C usata da crouter (per esempio il buffer dello standard output e la struttura di `fopen`); vengono tutte liberate.

---

### **11. L'arresto**

La sequenza, dal segnale all'uscita:

1. arriva `SIGINT` (Ctrl-C) o `SIGTERM` (`pkill -x crouter`, come fanno `demo.sh` e `run_rip.sh`);
2. `on_signal` mette `g_stop = 1`; se crouter era in `select`, la chiamata ritorna con `EINTR`;
3. il giro corrente finisce (timer e dump compresi), poi il `while (!g_stop)` termina;
4. `main` esegue le ultime righe:

```c
    /* Uscita pulita: dump finale e chiusura dei socket. */
    LOG_INFO("crouter: arresto");
    rib_dump();
    for (int i = 0; i < rt.n_ifaces; i++)
        if (rt.ifaces[i].fd >= 0)
            close(rt.ifaces[i].fd);
    return 0;
```

5. chiudendo i socket il kernel disattiva da solo la modalità promiscua; il codice di uscita è 0.

Che cosa si perde: tutto lo stato è in memoria, quindi tabella di routing, cache ARP e pacchetti in coda spariscono. Al riavvio crouter riparte da zero, ed è proprio ciò che la demo sfrutta per mostrare la coda ARP con la cache vuota ([capitolo 06](06-inoltro.md)). R2 e R4 si accorgeranno della scomparsa delle rotte di crouter solo con i timer di RIP ([capitolo 07](07-rip-e-frr.md)).

Nel test con Valgrind il riepilogo è stato prodotto proprio da un arresto con `SIGTERM` (*reale*, [`robustezza.txt`](../relazione/cattura/robustezza.txt), riga «riepilogo di Valgrind all'arresto (SIGTERM)»).

---

### **12. Riepilogo, domande e soluzioni**

#### **12.1. Riepilogo**

- `main` legge gli argomenti, legge la configurazione, apre un socket per interfaccia, installa le rotte connesse e statiche, avvia RIP, registra i segnali ed entra nel ciclo.
- I tre IPv4 usati sulle porte di R1 vengono letti da [`conf/r1.conf`](../conf/r1.conf) nei namespace e da [`imunes/r1.conf`](../imunes/r1.conf) in IMUNES. Il kernel conserva le porte Ethernet e il loopback; crouter inoltra il traffico della demo con le proprie socket.
- `config_load` trasforma ogni riga in una `struct iface` (nome, IP, prefisso, maschera, `rip`) o in una rotta statica; `netio_open` aggiunge descrittore, indice del kernel e MAC.
- L'indice interno `ifidx` (0, 1, 2) è quello che usa tutto il codice; `sys_ifindex` serve solo a legare il socket.
- Il ciclo con `select` e timeout di 500 ms fa due lavori: riceve frame da tutte le interfacce e fa avanzare i timer di ARP e RIP.
- `netio_recv` legge senza bloccarsi e scarta i frame trasmessi da crouter stesso e quelli per altri host.
- `handle_frame` smista: ARP ad `arp_input`; IPv4 non valido scartato in silenzio; pacchetti per crouter a `ripd_input`, `icmp_input` o Port Unreachable; multicast scartato; tutto il resto a `forward_ip`.
- Un solo thread, nessuna allocazione dinamica nel codice di crouter, segnali gestiti con flag.

#### **12.2. Domande di autoverifica**

1. Che differenza c'è tra `ifidx` e `sys_ifindex`?
2. Che cosa succede se lanci crouter senza `ip netns exec r1`?
3. Perché `netio_recv` deve scartare `PACKET_OUTGOING`?
4. Perché il timeout di `select` è necessario anche se arrivano pacchetti in continuazione?
5. Un ping da pc1 a 10.0.14.1 entra da `eth1`. Quale ramo di `handle_frame` lo gestisce?
6. Che cosa fa crouter con un pacchetto UDP verso 10.0.1.1, porta 33434?
7. Perché il gestore di segnale si limita a impostare un flag?
8. Perché serve la modalità promiscua?
9. Perché la tabella stampata all'avvio ha solo tre righe, mentre poche righe dopo il log mostra già le rotte di R2?
10. Che cosa succede se in `r1.conf` scrivi `interface eth1 10.0.1.1/24 RIP`?
11. Dove finisce un ping verso 10.0.1.255 mandato da pc1?
12. Perché la coda ARP deve copiare il frame invece di conservare un puntatore a `frame`?

#### **12.3. Soluzioni ragionate**

> [!success] Soluzione 1
> `ifidx` è la posizione dell'interfaccia nell'array `rt.ifaces[]` (0, 1, 2): è il riferimento che usano la tabella di routing, la cache ARP e RIP. `sys_ifindex` è il numero che il kernel assegna all'interfaccia (39, 42, 44 in run1; 51, 54, 56 la mattina) e serve solo a `bind` e `setsockopt` per legare il socket alla scheda giusta. Il primo è stabile perché dipende dall'ordine nel file; il secondo cambia ogni volta che la topologia viene ricreata.

> [!success] Soluzione 2
> crouter gira nel namespace principale di WSL, dove `eth1` probabilmente non esiste: la prima `ioctl` di `netio_open`, `SIOCGIFINDEX`, fallisce con `No such device` e il programma termina con codice 1. Anche se un'interfaccia con quel nome esistesse, sarebbe quella sbagliata.

> [!success] Soluzione 3
> Un socket `AF_PACKET` vede anche i frame trasmessi dalla propria macchina. Senza il filtro crouter rileggerebbe ogni pacchetto appena inoltrato come se fosse appena arrivato, lo inoltrerebbe di nuovo con il TTL diminuito, e così via fino all'esaurimento del TTL: un ciclo di copie sullo stesso cavo.

> [!success] Soluzione 4
> Perché i timer (ritrasmissioni ARP, timeout delle rotte, annunci periodici) devono avanzare anche quando la rete tace. Con traffico continuo `select` ritorna subito, e i timer vengono comunque chiamati a ogni giro, dopo lo svuotamento delle code: il timeout serve per il caso opposto.

> [!success] Soluzione 5
> Il ramo della consegna locale: `to_us` è vero perché `ip_is_ours` controlla gli indirizzi di tutte le interfacce, non solo quello di `eth1`. Il protocollo è ICMP e la destinazione è nostra, quindi `icmp_input`, che risponde con un Echo Reply (*reale*, mattina del 7/12/2026: `64 bytes from 10.0.14.1`).

> [!success] Soluzione 6
> È UDP verso un nostro indirizzo ma non verso la porta 520: crouter risponde con ICMP Destination Unreachable, codice 3, Port Unreachable. È ciò che fa terminare un `traceroute` UDP verso 10.0.1.1 al primo salto.

> [!success] Soluzione 7
> Un segnale può arrivare in qualunque istante, anche a metà di una `printf` o di un aggiornamento della tabella. Dentro il gestore si possono chiamare solo funzioni *async-signal-safe*, e la maggior parte non lo è. Impostare una variabile `volatile sig_atomic_t` è sempre sicuro; il lavoro vero (stampare, chiudere i socket) lo fa il ciclo in un momento controllato.

> [!success] Soluzione 8
> Gli annunci RIP sono spediti al MAC multicast `01:00:5e:00:00:09`, che non è il MAC di nessuna scheda di crouter. Senza promiscua, o senza un'iscrizione esplicita al gruppo, la scheda potrebbe non consegnarli al socket e crouter non imparerebbe nessuna rotta.

> [!success] Soluzione 9
> `rib_dump` viene chiamata subito dopo `ripd_init`, prima del ciclo. Le Request sono partite, e le risposte di R2 e R4 sono già arrivate o in arrivo, ma nessuno le ha ancora lette: si leggono solo dentro il ciclo, dopo `select`. Al primo giro `handle_frame` le passa a `ripd_input`, che chiama `rib_set` e produce le righe `RIB: + … [R]`.

> [!success] Soluzione 10
> `strcmp("RIP", "rip")` non vale 0, quindi `ifaces[0].rip` resta `false`. Le altre due interfacce hanno `rip`, quindi RIP è attivo, ma su `eth1` crouter non manda Request né annunci. Nella demo pc1 non parla RIP, quindi l'effetto pratico è piccolo: sparisce solo la riga di annuncio verso la LAN di pc1. L'unico segnale visibile è la riga `interfaccia eth1: …` del log senza ` [rip]`.

> [!success] Soluzione 11
> Il pacchetto entra da `eth1`, e 10.0.1.255 è proprio `ifc->ip | ~ifc->mask` per `eth1`: `bcast` è vero, si entra nella consegna locale. Il protocollo è ICMP, ma `icmp_input` si chiama solo se `to_us` è vero, e non lo è. Si arriva al `return` finale: nessuna risposta.

> [!success] Soluzione 12
> `frame` è un unico buffer statico, riusato a ogni chiamata di `netio_recv`. Se il pacchetto deve aspettare la risposta ARP, nel frattempo il ciclo riceverà altri frame nello stesso buffer e lo sovrascriverà. Un puntatore a `frame` punterebbe quindi a dati che non sono più quelli del pacchetto in attesa. Per questo `arp_output` copia il frame con `memcpy` in uno slot della coda ([capitolo 06](06-inoltro.md)).
