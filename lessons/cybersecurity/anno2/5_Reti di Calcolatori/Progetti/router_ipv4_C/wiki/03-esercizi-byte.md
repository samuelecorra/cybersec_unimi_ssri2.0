# Capitolo 03 - Dal frame ai byte, esercizi di lettura

[Indice](README.md) · Prerequisiti [fondamenti](00-fondamenti-reti.md), [protocolli](01-protocolli-e-sistema.md) e [C per le reti](02-c-per-reti.md) · Prossimo capitolo [laboratorio](04-laboratorio.md)

### **Indice del capitolo**

- [1. Localizzare un campo prima di leggerlo](#%2A%2A1.%20Localizzare%20un%20campo%20prima%20di%20leggerlo%2A%2A)
- [2. Segui il puntatore, segui il valore](#%2A%2A2.%20Segui%20il%20puntatore%2C%20segui%20il%20valore%2A%2A)
- [3. Dall’indirizzo al prossimo passo](#%2A%2A3.%20Dall%E2%80%99indirizzo%20al%20prossimo%20passo%2A%2A)

### **1. Localizzare un campo prima di leggerlo**

Riprendi l'incapsulamento dal capitolo 01. Pensare a Ethernet e IPv4 come a due buste è utile finché ricordi che il programma riceve una fila di byte. L'offset è il numero di byte da saltare dall'inizio della fila. Il primo byte ha offset zero. In un frame Ethernet II senza tag, il MAC di destinazione occupa i byte da 0 a 5, il MAC sorgente quelli da 6 a 11 e l'EtherType quelli da 12 a 13. Il primo byte dell'header IPv4 è quindi a offset 14. Nel progetto trovi questa costante in [common.h](../src/common.h) e il suo uso in [main.c](../src/main.c) e [parse.c](../src/parse.c).

**Esercizio.** Supponi di leggere `08 00` ai byte 12–13 e `46` al byte 14. Dove inizia il contenuto trasportato da IPv4? Quanto devi poter leggere prima di interpretare l'header completo?

> [!success] Soluzione
> L'EtherType vale 0x0800, cioè IPv4. Il byte 0x46 contiene due gruppi di quattro bit. Il 4 indica la versione e il 6 indica l'IHL, espresso in parole di quattro byte. L'header occupa quindi 24 byte. Il contenuto comincia a offset 14 + 24 = 38. Un buffer di 38 byte contiene tutto l'header, mentre leggere anche il primo byte del contenuto richiede almeno 39 byte e una lunghezza IPv4 dichiarata coerente.

### **2. Segui il puntatore, segui il valore**

In [ripd.c](../src/ripd.c) il programma usa l'IHL per trovare l'header UDP. Il campo `len` di UDP include gli otto byte dell'header UDP. L'header RIP ne occupa altri quattro. Ogni voce RIP ne occupa venti. Questo esempio riprende la programmazione con socket del [modulo M4](../../../M4_Tecniche_programmazione_distribuita/UD1/L1%20-%20Interfaccia%20di%20programmazione%20di%20TCP%20IP.md) e la applica agli offset del progetto.

**Esercizio.** L'IHL vale 5, la lunghezza totale IPv4 vale 52 e il campo lunghezza UDP contiene i byte `00 20`. Trova l'offset di UDP, l'offset del messaggio RIP e il numero di voci. Ripeti il controllo se la lunghezza UDP dichiara 33 byte.

> [!success] Soluzione
> IHL 5 significa 20 byte. UDP parte a offset 34 e RIP a offset 42. Dopo la conversione con `ntohs`, 0x0020 vale 32. I 20 byte IP e i 32 byte UDP occupano esattamente i 52 dichiarati. Tolti 8 byte UDP e 4 RIP, ne avanzano 20, quindi c'è una voce. Con 33, la somma sarebbe 53 e il datagramma UDP dichiarato supererebbe il limite del pacchetto IP.

### **3. Dall’indirizzo al prossimo passo**

Un router ha le rotte `10.0.0.0/8` e `10.0.4.0/24`. Arriva un pacchetto diretto a `10.0.4.100`. La seconda rotta indica come prossimo salto `10.0.12.2`. Quale prefisso vince? Quale indirizzo si risolve con ARP? Qual è la destinazione scritta nell'header IPv4 in uscita?

> [!success] Soluzione
> Entrambi i prefissi corrispondono, ma vince /24 perché specifica più bit. ARP risolve 10.0.12.2 sul collegamento in uscita. Quell'indirizzo determina il MAC di destinazione nel nuovo frame. La destinazione IPv4 rimane 10.0.4.100. Spiega questa differenza a voce prima di aprire il laboratorio.

