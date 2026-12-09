# Capitolo 08 - La demo e il cambio di percorso

[Indice](README.md) · Prerequisiti [laboratorio](04-laboratorio.md), [inoltro](06-inoltro.md) e [RIPv2](07-rip-e-frr.md) · Prossimo capitolo [codebase](09-codebase.md)

### **Indice del capitolo**

- [1. Che cosa vogliamo dimostrare](#%2A%2A1.%20Che%20cosa%20vogliamo%20dimostrare%2A%2A)
- [2. Ripetere la prova principale su WSL](#%2A%2A2.%20Ripetere%20la%20prova%20principale%20su%20WSL%2A%2A)
- [3. Dal guasto alla ripresa](#%2A%2A3.%20Dal%20guasto%20alla%20ripresa%2A%2A)
- [4. Lo stesso esperimento nella VM IMUNES](#%2A%2A4.%20Lo%20stesso%20esperimento%20nella%20VM%20IMUNES%2A%2A)
- [5. Domande da orale](#%2A%2A5.%20Domande%20da%20orale%2A%2A)

### **1. Che cosa vogliamo dimostrare**

L'esperimento collega pc1 e pc2 attraverso una rete simulata. R1 è crouter. R2, R3 e R4 usano FRRouting. La [configurazione di R1](../conf/r1.conf) abilita RIP sui collegamenti ai vicini. La [configurazione FRR di R4](../conf/frr/r4/ripd.conf) aggiunge un costo agli annunci in uscita. Con il laboratorio convergente, R1 raggiunge `10.0.4.0/24` via R2 con metrica 3, mentre R4 offre il percorso di riserva con metrica 4.

La verifica ha due parti. Prima osservi da dove proviene la rotta, poi verifichi che il traffico la percorra. Il ping dimostra la comunicazione bidirezionale, perché la risposta deve raggiungere pc1. Il traceroute permette di osservare gli hop. La vista delle rotte sul vicino FRR completa il quadro mostrando che il percorso di ritorno è stato appreso.

### **2. Ripetere la prova principale su WSL**

Nella shell Bash della distribuzione WSL, con i privilegi richiesti dalla demo e dalla radice del progetto, esegui `bash test/demo.sh`. Prima di eseguirlo leggi il [capitolo sul laboratorio](04-laboratorio.md) e lo [script](../test/demo.sh). Lo script crea i namespace, avvia i processi necessari e attende la convergenza. Per la prova orale puoi leggere le [catture della convergenza](../relazione/cattura/run1/01_convergenza.txt) e del [piano dati](../relazione/cattura/run1/02_dataplane.txt) prima di passare alla demo live.

Nelle prove già raccolte il traceroute passa da `10.0.1.1`, `10.0.12.2` e `10.0.23.2` prima di raggiungere `10.0.4.100`. Il primo indirizzo è R1 visto da pc1. Il secondo identifica R2 sul link con R1. Il terzo è R3 sul link con R2. Nei pacchetti di ritorno osservati, il TTL 61 è coerente con tre hop a partire da un TTL iniziale di 64. La [cattura del pacchetto](../relazione/cattura/run1/02_pacchetto.txt) collega questi risultati alla riscrittura del frame. L'[interoperabilità RIP](../relazione/cattura/run1/03_rip_interop.txt) si legge a parte.

### **3. Dal guasto alla ripresa**

Lo [scenario del guasto](../test/scenari/guasto_link.sh) interrompe il collegamento R2–R3 nel laboratorio. Per capire il risultato, tieni separati tre istanti. All'interruzione fisica, il traffico può iniziare a perdersi. Poi crouter aggiorna il suo next hop. Infine il primo ping torna a riuscire quando anche il ritorno può percorrere un tragitto valido. Il secondo e il terzo istante possono differire. Lo script ripristina il link e controlla il ritorno via R2. Nei namespace un link diretto `veth` e la topologia Open vSwitch di IMUNES rendono visibile il guasto in modi diversi, come mostra la prova a due estremi della sezione successiva.

La [serie di otto prove](../relazione/cattura/misure_guasto.txt) ha misurato un'interruzione tra 11,8 e 20,3 secondi. Il valore appartiene a quella serie. La fase del timer RIP e lo stato delle tabelle nelle due direzioni influenzano la misura. La [seconda esecuzione completa](../relazione/cattura/run2/04_guasto.txt) permette di confrontare una cattura indipendente.

### **4. Lo stesso esperimento nella VM IMUNES**

Segui la [procedura IMUNES](../imunes/README.md) nel guest Ubuntu. La topologia descrive i nodi e i collegamenti. Lo script di deploy installa crouter nel nodo R1 e applica a runtime la preferenza di R4. In IMUNES i segmenti passano attraverso Open vSwitch. Nella prova in cui è stata abbassata solo l'interfaccia di R2, l'interfaccia remota di R3 è rimasta attiva. R1 ha cambiato percorso dopo 3,5 s, ma il traffico ha ripreso dopo 180,6 s. Quando sono state abbassate entrambe le estremità, la ripresa misurata è stata di 11,0 e 27,0 s. Sono [misure del collaudo del 7 dicembre](../relazione/cattura/imunes/evidenze_imunes_e2e.txt).

### **5. Domande da orale**

**Perché un ping riuscito è un controllo più forte di una sola rotta visibile?** Perché prova il transito in avanti e il ritorno. Occorrono inoltre il forwarding effettivo, i MAC corretti e la consegna agli host.

**Perché il cambio di next hop e il ritorno del ping possono avvenire in momenti diversi?** Perché la tabella di R1 riguarda la direzione verso pc2. La risposta di pc2 dipende anche dalle tabelle dei router nel percorso inverso.

**Qual è il contributo di crouter rispetto a FRR?** Sull'R1, crouter costruisce e interpreta messaggi RIP, apprende la rotta nella propria tabella e inoltra frame in userspace. FRR fa da controparte sui nodi R2–R4 e rende osservabile l'interoperabilità.

