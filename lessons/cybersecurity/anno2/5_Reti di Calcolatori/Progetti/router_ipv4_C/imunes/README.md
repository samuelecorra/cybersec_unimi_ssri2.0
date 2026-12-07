# Demo su IMUNES

Porting della topologia del progetto sull'emulatore **IMUNES** (Appendice A della relazione). La stessa topologia della demo WSL gira in IMUNES: `crouter` nel nodo R1, FRR nei router R2, R3 e R4.

```
 pc1 ──(10.0.1.0/24)── R1[crouter] ══(10.0.12.0/30)══ R2[FRR] ══(10.0.23.0/30)══ R3[FRR] ──(10.0.4.0/24)── pc2
                            ║                                                     ║
                            ╚════════(10.0.14.0/30)══ R4[FRR] ══(10.0.34.0/30)═══╝
                                          (percorso di riserva: offset-list +1)
```

## Stato: collaudata il 7 dicembre 2026

Il collaudo è stato fatto nella VM VirtualBox `Ubuntu-SSRI-Laboratorio` (Ubuntu 26.04, IMUNES git `1617d93`, FRR 10.5.2), con `topo.imn` di questa cartella, identico alla versione di luglio, e con `deploy_crouter.sh`. Evidenze complete in [`relazione/cattura/imunes/`](../relazione/cattura/imunes/evidenze_imunes_e2e.txt).

| Prova | Risultato |
|---|---|
| Rotta `10.0.4.0/24` appresa da crouter | via `10.0.12.2` (R2), metrica 3 |
| Traffico pc1 → pc2 | ping TTL 61; `traceroute -I`: `10.0.1.1 → 10.0.12.2 → 10.0.23.2 → 10.0.4.100` |
| R2 (FRR 10.5.2) | `10.0.1.0/24` appresa da `10.0.12.1` (crouter), metrica 2 |
| Guasto del link R2–R3, giù **entrambi** i capi | crouter e R3 passano a R4 allo stesso annuncio periodico; traffico ripreso dopo 11,0 s e 27,0 s in due prove |
| Ripristino | rotta di nuovo via R2, ping senza perdite |

### Due cose che in IMUNES funzionano diversamente da WSL

1. **La preferenza di percorso non si può scrivere in `topo.imn`.** IMUNES genera da sé la configurazione RIP dei router FRR: `router rip`, `network 0.0.0.0/0` e `redistribute static/connected/ospf` (vedi `getRouterProtocolCfg` in `config/nodecfg.tcl`). Le altre righe del blocco `router rip` del file `.imn` vengono ignorate. Verificato: una copia di `topo.imn` con `offset-list` nel nodo `n4` (`relazione/cattura/imunes/topo_test.imn`) non ha prodotto alcuna `offset-list` su R4. Per questo `deploy_crouter.sh` applica la preferenza **a runtime** con `vtysh` nel container di R4.
2. **Spegnere un solo capo di un link non avvisa l'altro capo.** I nodi sono collegati tramite Open vSwitch, non tramite coppie `veth` dirette come in WSL. Con `ip link set eth1 down` su R2, l'interfaccia di R3 resta attiva. Il risultato misurato: crouter passa a R4 dopo 3,5 s perché R2 lo avvisa, ma R3 tiene la vecchia rotta di ritorno via R2 fino al timeout RIP. Il traffico è ripreso solo dopo 180,6 s. Per simulare un cavo tagliato bisogna spegnere **entrambi** i capi (`eth1` di R2 ed `eth0` di R3).

## Prerequisiti (una volta sola, su Ubuntu con Docker)

```sh
sudo apt-get install -y openvswitch-switch tk tcllib xterm ethtool
git clone https://github.com/imunes/imunes.git ~/imunes
cd ~/imunes && sudo make install
sudo imunes -p          # scarica l'immagine Docker dei nodi (imunes/template, con FRR)
```

## Esecuzione della demo

1. Avvia la topologia:
   - con la GUI: `sudo imunes imunes/topo.imn` e poi **Execute** (▶);
   - senza GUI: `sudo imunes -b imunes/topo.imn`, che stampa l'`Experiment ID`.
2. Deploya crouter e la preferenza su R4:
   ```sh
   bash imunes/deploy_crouter.sh
   ```
   Lo script:
   - ricompila con `make` i sorgenti modificati e ricollega ogni volta un crouter **statico** (`build/crouter_static`), perché i nodi sono container Debian 13 con glibc 2.41;
   - lo copia in R1 con `r1.conf`;
   - imposta le rotte di default di pc1 e pc2;
   - applica `offset-list ALL out 1` su R4 e stampa `R4: offset-list ALL out 1 attiva`.
3. Nel terminale del nodo **R1-crouter** (doppio clic nella GUI, oppure `docker exec -it <eid>.n1 bash`) lancia **una sola volta**:
   ```sh
   /crouter -c /r1.conf -v
   ```
   Compaiono le rotte `[R]`, con `10.0.4.0/24 via 10.0.12.2`.
4. Dal nodo **pc1**:
   ```sh
   ping -c 4 10.0.4.100
   traceroute -n -I 10.0.4.100
   ```
5. Guasto (facoltativo): nei terminali di R2 e R3 rispettivamente `ip link set eth1 down` e `ip link set eth0 down`. Per ripristinare, gli stessi comandi con `up`.
6. Fine esperimento: **Terminate** nella GUI, oppure `sudo imunes -b -e <eid>`. La pulizia può richiedere qualche minuto.

## Note

- R1 è un nodo `pc`: le sue interfacce **non hanno IP a livello kernel**, così è crouter (in userspace) a possederli, esattamente come nell'ambiente a namespace. Nel nodo R1 le interfacce si chiamano `eth0`–`eth2` (in WSL `eth1`–`eth3`), da cui la `r1.conf` dedicata.
- Avviare crouter **una sola volta**: istanze multiple inoltrano lo stesso pacchetto più volte (repliche `DUP!` nel ping).
- Il `traceroute` in modalità ICMP (`-I`) raggiunge pc2 come ultimo hop. Quello UDP classico mostra la destinazione come `*`, perché i nodi `pc` di IMUNES non rispondono ai probe UDP.
- Gli orari nel log di crouter dentro i container sono in UTC.
