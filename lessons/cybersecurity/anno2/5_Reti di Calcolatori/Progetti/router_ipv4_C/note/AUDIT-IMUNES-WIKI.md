# Audit IMUNES, crouter e wiki

Base operativa verificata: `08ad086fe8372f74dc22689d29c631153e4f8190`. L'ambito comprende i capitoli 00–10, l'indice, il README IMUNES, i sorgenti C e i file che costruiscono le due topologie. Le correzioni riguardano la documentazione.

## Errori e ambiguità corretti

| Area | Riscontro | Correzione |
|---|---|---|
| Subnetting §5.5 | `10.0.12.1/30` era associato a `eth2` senza dichiarare l'ambiente. Configurazioni e catture concordano su `eth1` in IMUNES e `eth2` nei namespace. | Sono esplicitati entrambi i nomi. Gli esempi di cattura mantengono i nomi e i MAC originali. |
| TTL e checksum | Il capitolo 06 riportava `ca05 → cb05` riferendosi alla cattura citata dai capitoli 00 e 01. I byte archiviati sono `2843 → 2943`. | Esempio ricostruito con complemento a uno, riporto e confronto in ingresso e uscita. |
| Socket raw e IPv4 di R1 | Alcune frasi estendevano l'assenza degli IPv4 delle porte al nodo intero o descrivevano la socket come esclusiva. La cattura mostra già `lo 127.0.0.1/8`. | Distinzione tra porte Ethernet, loopback, copia alla socket e percorso di ricezione del kernel. |
| ARP | La cache dei vicini era descritta come immediatamente disponibile. Il codice impara dal traffico ricevuto e gestisce code, ritentativi e scadenza. | Esplicitati i criteri per apprendere e rispondere, la chiave IPv4 della cache e la porta associata al frame accodato. |
| RIPv2 | La porta 520 era presentata come destinazione universale. Il poisoned reverse sulle rotte connesse e statiche restava implicito. | Distinte Response periodiche e risposte unicast a Request. Documentata la regola per porta di `send_update` e la cattura della connessa a metrica 16. |

## Scelte progettuali

- **R1 è un nodo IMUNES di tipo `pc`.** Il simbolo segue il modello del nodo. R2, R3 e R4 usano modello `frr`, con piano di controllo FRR e piano dati Linux.
- **Gli IPv4 Ethernet di R1 sono di crouter.** Le porte e i MAC virtuali appartengono a Linux. `config_load` alimenta la struttura applicativa e `netio_open` legge MAC e indici di interfaccia. La separazione evita di demandare al kernel ARP, consegna locale e forwarding delle reti dimostrate. La sola socket raw non disabilita queste funzioni.
- **La GUI mostra il modello della topologia.** La [pagina con la mappa annotata](../wiki/r1-imunes-e-wsl.md) espone i tre IPv4 applicativi. La topologia eseguibile conserva il digest SHA-256 `9e33ba96b24656f9f8f7b96e9c527179d4fcc3c219c9cb6f5b6ed3376026c61d`.

## Copertura

| Capitoli | Artefatti e verifiche |
|---|---|
| 00–01 | Configurazioni, link, MAC di namespace, indirizzi di rete e broadcast, default gateway, incapsulamento, ARP, rotte e checksum. |
| 02–03 | `common.h`, `parse.c`, `config.c`, `netio.c`. Offset Ethernet/IP/UDP, IHL, ordine dei byte, esercizi e limiti dei buffer. |
| 04–05 | Topologie legacy e v2, deploy, `topo.sh`, caricamento della configurazione, stato del processo, socket, smistamento e timer. |
| 06–07 | `forward.c`, `rib.c`, `arp.c`, `icmp.c`, `parse.c`, `ripd.c`, configurazioni FRR e catture di pacchetti/rotte. |
| 08–10 | `test/demo.sh`, scenario guasto, misure WSL e IMUNES, lettura della codebase, sequenza e limiti del collaudo orale. |

Il lookup della RIB confronta tutti i prefissi utilizzabili e scarta le metriche da 16 in su. L'inoltro seleziona il next hop prima di risolverne il MAC e aggiorna TTL e checksum prima di affidare il frame ad ARP. La consegna locale usa una verifica su tutti gli indirizzi applicativi per ICMP, mentre la risposta ARP richiede l'indirizzo della porta d'ingresso. Il limite delle implementazioni va letto nel sorgente, per esempio assenza di riassemblaggio, cache ARP indicizzata per IPv4 e controlli RIP di ingresso diversi per Request e Response. Il collaudo di pacchetti ordinari documentato qui non dimostra conformità completa alle RFC.

## Verifiche

- Confronto automatico dei sei link tra JSON e script a namespace, associazione delle porte e degli IPv4, appartenenza a sottorete e distinzione da rete e broadcast. Verificati 12 MAC univoci e localmente amministrati nella sola configurazione a namespace.
- Ricalcolo indipendente dei due checksum della [cattura IPv4](../relazione/cattura/run1/02_pacchetto.txt). Entrambi gli header risultano validi. Il ricalcolo dopo TTL 64→63 restituisce `0x2943`.
- Confronto SHA-256 di tutti gli artefatti operativi in `src/`, `conf/`, `test/`, `imunes/` e del Makefile con la revisione di partenza.
- [Cattura IMUNES archiviata](../relazione/cattura/imunes/evidenze_imunes_e2e.txt): rotta per pc2 via `10.0.12.2`, poi `10.0.14.2`, poi di nuovo `10.0.12.2`. La cattura confronta il guasto su un solo capo con quello su entrambi. [Cattura della demo nei namespace](../relazione/cattura/run1/riepilogo.txt): raggiungibilità iniziale, cambi di rotta e tempi di recupero. Si tratta dei collaudi archiviati, distinti da una nuova esecuzione.
- Regressione WSL2 del 9 dicembre 2026 con build forzata e `test/demo.sh`. Rotta iniziale verso pc2 via `10.0.12.2` su `eth2`, metrica 3, traceroute `10.0.1.1 → 10.0.12.2 → 10.0.23.2 → 10.0.4.100`. Cambio di rotta dopo 10,1 s dal guasto, intervallo massimo fra risposte 10,3 s, ritorno della rotta via R2 3,1 s dopo il ripristino. Il log mostra anche la coda ARP risolta per pc1. Smontaggio dei namespace e dei processi verificato a fine script.
