# Demo su IMUNES

Per verificare i collegamenti di R1, confronta [la mappa delle porte e degli IPv4](../wiki/r1-imunes-e-wsl.md). Nel canvas `eth0` va a pc1, `eth1` a R2 e `eth2` a R4. Gli IPv4 di R1 sono letti da [`r1.conf`](r1.conf) dal processo crouter.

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

## Demo grafica condivisa

Apri [`topo-v2.imn`](topo-v2.imn). È la configurazione JSON v2 salvata dalla VM Windows, con canvas **1732 × 757**. Convertendo la v2 e la [versione legacy](topo.imn) con lo stesso IMUNES si ottengono gli stessi nodi, link, interfacce, indirizzi e opzioni di rete. Il layout lascia più spazio alle etichette. La versione legacy rimane disponibile per il fallback e per riprodurre le catture storiche.

### Avvio su Windows

Accendi la VM VirtualBox del laboratorio. Apri nella GUI IMUNES il file `imunes/topo-v2.imn` dalla copia Linux del progetto. Per verificare che sia lo stesso file del repository, confronta `sha256sum imunes/topo-v2.imn` nel guest con `Get-FileHash -Algorithm SHA256` sul file del checkout Windows. Apri il file condiviso a zoom IMUNES **100%** e massimizza la finestra se il canvas è tagliato.

### Avvio su Mac con Lima

IMUNES, il server X e Docker girano nel guest Ubuntu ARM64. Il Terminale macOS avvia la finestra attraverso un browser locale. La configurazione collaudata usa TigerVNC nel guest, noVNC come visualizzatore e il tunnel SSH di Lima. Le porte dei servizi grafici sono in ascolto su loopback. Il browser usa la porta Mac `127.0.0.1:16084`.

Su un guest che ha già IMUNES e Docker, installa le dipendenze grafiche una volta sola. Questi comandi si eseguono nella **VM**, con Internet disponibile durante l'installazione:

```bash
sudo apt-get update
sudo apt-get install --no-install-recommends \
  tk xauth xterm x11-utils xfonts-base fonts-dejavu-core \
  tigervnc-standalone-server openbox novnc websockify socat
```

Per l'avvio quotidiano, nel **Terminale macOS** esegui dalla radice di crouter nel checkout host:

```bash
bash imunes/mac-gui.sh start topo-v2.imn
```

Lo script usa l'istanza Lima `crouter` e la copia del progetto in `~/crouter` **dentro Ubuntu**. Stampa il link locale da aprire nel browser. Su Mac è possibile anche entrare in Ubuntu in una seconda finestra con i comandi del [capitolo 04](../wiki/04-laboratorio.md#%2A%2A15.3.%20Avvio%20della%20VM%20gi%C3%A0%20preparata%2A%2A).

Nel collaudo, IMUNES 3.0.0b mostra un avviso quando apre il JSON v2. Premi **Dismiss**, massimizza la finestra facendo doppio clic sulla barra del titolo e lascia IMUNES al 100%. Puoi usare la modalità a schermo intero di noVNC se lo spazio del browser è ridotto. Aprire ed eseguire la v2 non richiede di salvarla. Un salvataggio con IMUNES 3.0.0b convertirebbe il file in v4 e cambierebbe l'hash della copia condivisa.

### Sequenza comune nelle due VM

1. Dal menu **Experiment → Execute** avvia la topologia. Attendi **Network topology instantiated (6 nodes and 6 links)** e leggi l'**Experiment ID** nella barra di stato. I container possono comparire prima che abbiano ricevuto gli indirizzi. Il deploy va fatto dopo la conferma della GUI.
2. In un terminale **del guest Linux**, dalla radice del progetto, esegui i comandi qui sotto. Sostituisci `ID_DALLA_GUI` con l'identificatore mostrato nell'esperimento. Prima di avviare crouter verifica che siano comparsi i due gateway dei PC. Se il deploy ha restituito un errore, risolvilo prima di avviare R1.
3. Per aprire una console dal disegno, clic destro sul nodo → **Shell window → bash**. Nel terminale di pc1 puoi eseguire gli stessi ping e traceroute indicati qui sotto.

```bash
eid=ID_DALLA_GUI
sudo bash imunes/deploy_crouter.sh
sudo docker exec "$eid.n0" ip -4 route show default   # via 10.0.1.1
sudo docker exec "$eid.n5" ip -4 route show default   # via 10.0.4.1
sudo docker exec -d "$eid.n1" sh -c 'exec /crouter -c /r1.conf -v >/tmp/crouter-orale.log 2>&1'
```

Avvia crouter una sola volta. Per mostrare la sua RIB e la rotta di ritorno, ripeti questi comandi mentre attendi la convergenza:

```bash
sudo docker exec "$eid.n1" pkill -USR1 -x crouter
sleep 1
sudo docker exec "$eid.n1" tail -30 /tmp/crouter-orale.log
sudo docker exec "$eid.n3" ip route show 10.0.1.0/24
```

| Stato | Next-hop da R1 verso pc2 | Next-hop di ritorno da R3 verso la LAN di pc1 |
|---|---|---|
| Iniziale, via R2 | `10.0.12.2`, metrica 3 | `10.0.23.1` |
| Dopo il taglio, via R4 | `10.0.14.2`, metrica 4 | `10.0.34.1` |
| Dopo il ripristino, via R2 | `10.0.12.2`, metrica 3 | `10.0.23.1` |

Dopo che **entrambe** le rotte corrispondono alla riga attesa, verifica il traffico. Con il traceroute ICMP il percorso principale fa `10.0.1.1 → 10.0.12.2 → 10.0.23.2 → 10.0.4.100`. Sul percorso di riserva i due salti centrali diventano `10.0.14.2 → 10.0.34.2`.

```bash
sudo docker exec "$eid.n0" ping -c 4 -W 2 10.0.4.100
sudo docker exec "$eid.n0" traceroute -n -I -w 2 -q 1 10.0.4.100
```

Per il guasto abbassa **entrambi** i capi di R2–R3 dal terminale del guest. Open vSwitch può mantenere attivo l'altro estremo se ne abbassi soltanto uno.

```bash
sudo docker exec "$eid.n2" ip link set eth1 down
sudo docker exec "$eid.n3" ip link set eth0 down
```

Mostra l'apprendimento via R4, poi ripeti ping e traceroute. Ripristina il link con questi due comandi, aspetta R2 e ripeti le verifiche.

```bash
sudo docker exec "$eid.n2" ip link set eth1 up
sudo docker exec "$eid.n3" ip link set eth0 up
```

Concludi con **Experiment → Terminate**. Nel guest, `sudo docker ps -a --format '{{.Names}}'` non deve più elencare i nodi di quell'ID. Su Mac chiudi anche il visualizzatore e il desktop con `bash imunes/mac-gui.sh stop` dal checkout host. Per la prova da terminale, macOS usa Lima e Windows usa WSL2. La procedura è nel [capitolo 04](../wiki/04-laboratorio.md).
