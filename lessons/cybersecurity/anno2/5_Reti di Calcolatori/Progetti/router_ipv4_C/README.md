# crouter — router IPv4 userspace in C con RIPv2

Progetto integrativo per Reti di Calcolatori (Università degli Studi di Milano).
La relazione è in [`relazione/relazione.md`](relazione/relazione.md) ([PDF](relazione/relazione.pdf)); la wiki di studio in [`wiki/`](wiki/README.md).

crouter è un router IPv4 interamente in spazio utente:

- riceve frame Ethernet grezzi da socket `AF_PACKET/SOCK_RAW`;
- gestisce ARP (con coda dei pacchetti in attesa) e ICMP in proprio;
- inoltra con longest prefix match, decrementando il TTL con checksum incrementale;
- apprende le rotte con RIPv2 (RFC 2453), interoperando con FRRouting (successore di Quagga).

## Build (Linux / WSL2)

```sh
make            # produce build/crouter (gcc -Wall -Wextra, nessun warning)
make debug      # build con simboli per gdb/valgrind
```

## Topologia di test (network namespace + FRR)

```
 pc1 ──(10.0.1.0/24)── R1[crouter] ══(10.0.12.0/30)══ R2[FRR] ══(10.0.23.0/30)══ R3[FRR] ──(10.0.4.0/24)── pc2
                            ║                                                     ║
                            ╚════════(10.0.14.0/30)══ R4[FRR] ══(10.0.34.0/30)═══╝
                                          (percorso di riserva: offset-list +1)
```

R4 annuncia le sue rotte con metrica aumentata di 1 (`conf/frr/r4/ripd.conf`): il percorso principale è sempre via R2, quello via R4 entra in gioco solo in caso di guasto.

Tutti i comandi vanno eseguiti come root, dalla cartella del progetto. In WSL si può aprire una shell di root con `wsl -d Ubuntu-22.04 -u root`.

```sh
bash test/topo.sh up                                         # crea namespace + FRR su R2/R3/R4
ip netns exec r1 ./build/crouter -c conf/r1.conf -v          # avvia crouter su R1 (RIP attivo)
kill -USR1 $(pgrep -x crouter)                               # stampa la RIB di crouter
ip netns exec pc1 ping -c 4 10.0.4.100                       # traffico attraverso crouter
ip netns exec pc1 traceroute -n 10.0.4.100                   # R1 (10.0.1.1) è il primo hop
bash test/topo.sh vtysh r2 "show ip rip"                     # la RIB vista da FRR
bash test/topo.sh down                                       # smonta tutto
```

## Demo automatica ed evidenze

```sh
bash test/demo.sh            # da zero: demo + approfondimenti, output in relazione/cattura/ultima/, poi smonta
bash test/demo.sh --keep     # come sopra, ma lascia topologia e crouter attivi
```

Con crouter attivo e il log su `/tmp/crouter.log`:

```sh
bash test/scenari/guasto_link.sh             # guasto R2-R3 → percorso via R4 → ripristino, con tempi misurati
bash test/scenari/misura_guasto.sh 8         # ripete il guasto 8 volte e tabula i tempi
```

Modalità a sole rotte statiche (senza RIP):

```sh
bash test/run_static.sh      # aggiunge le rotte di ritorno su R2/R3/R4 (solo in questa modalità) e avvia crouter con conf/r1_static.conf
bash test/run_rip.sh         # rimuove quelle rotte e riavvia crouter con RIP
```

Le evidenze usate nella relazione (due esecuzioni complete da zero del 7/12/2026, misure del guasto, prove statiche, fuzzing e Valgrind) sono in [`relazione/cattura/`](relazione/cattura/run1/riepilogo.txt). Le figure della relazione sono generate da quei file con `relazione/render_img.sh`; il PDF con `relazione/build_pdf.sh`.

## Struttura

| Modulo | Responsabilità |
|--------|----------------|
| `src/netio.c` | Un socket `AF_PACKET/SOCK_RAW` per interfaccia, RX/TX frame |
| `src/parse.c` | Validazione header, checksum Internet, checksum incrementale RFC 1624 |
| `src/arp.c` | Cache ARP, risposte, risoluzione next-hop con coda di attesa |
| `src/rib.c` | Tabella di routing (connesse/statiche/RIP), longest prefix match |
| `src/forward.c` | Motore di inoltro: TTL, checksum, lookup, riscrittura MAC |
| `src/icmp.c` | Echo Reply, Time Exceeded, Destination Unreachable |
| `src/ripd.c` | RIPv2: request/response, update periodici e triggered, split horizon con poisoned reverse, timer 180/120 s |
| `src/config.c` | Lettura del file di configurazione |
| `src/main.c` | Avvio, smistamento dei frame, event loop `select()` con timer |
| `test/` | topologia (`topo.sh`), demo (`demo.sh`), guasto e misure (`scenari/`), modalità statica/RIP, fuzzing |
| `imunes/` | porting della topologia su IMUNES, collaudato il 7/12/2026 nella VM di laboratorio: `deploy_crouter.sh` applica la preferenza su R4 a runtime (vedi `imunes/README.md` e relazione, Appendice A) |
