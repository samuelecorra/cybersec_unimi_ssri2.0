#!/usr/bin/env bash
# =====================================================================
# demo.sh  —  Esegue la demo da condizioni iniziali pulite e ne salva
#             tutti gli output (le "evidenze" usate nella relazione).
#
#   DEMO PRINCIPALE
#     0. stato iniziale: il kernel di R1 non ha IP, R2 non conosce la LAN di pc1
#     1. avvio di crouter e convergenza RIPv2 (attesa ESPLICITA delle rotte)
#     2. un pacchetto da pc1 a pc2 attraverso crouter (ping, traceroute,
#        cattura dello stesso ping in ingresso e in uscita da R1)
#     3. interoperabilità: annuncio RIPv2 di crouter visto da R2 + tabella FRR
#   APPROFONDIMENTI
#     4. guasto del link R2-R3, passaggio a R4 e ripristino (guasto_link.sh)
#     5. errori ICMP (TTL scaduto, rete sconosciuta) e traffico HTTP
#     6. coda ARP: crouter riavviato, ping pc2 -> pc1 a cache vuota
#
# Uso (come root, dalla cartella del progetto):
#     bash test/demo.sh            output in relazione/cattura/ultima, poi smonta tutto
#     bash test/demo.sh --keep     lascia topologia e crouter attivi alla fine
#     OUT=/percorso bash test/demo.sh   cartella di output diversa
# =====================================================================
set -u
BASE="$(cd "$(dirname "$0")/.." && pwd)"
source "$BASE/test/lib.sh"
OUT="${OUT:-$BASE/relazione/cattura/ultima}"
LOG=/tmp/crouter.log
KEEP=0; [ "${1:-}" = "--keep" ] && KEEP=1

[ "$(id -u)" -eq 0 ] || { echo "servono privilegi di root"; exit 1; }
make -s -C "$BASE" || { echo "compilazione fallita"; exit 1; }
rm -rf "$OUT"; mkdir -p "$OUT"

# Funzioni di attesa usate qui sotto (vere quando la condizione è raggiunta).
route_in_log()  { grep -qE "RIB: \+ 10.0.4.0/24 via 10.0.12.2|percorso migliore per 10.0.4.0/24 via 10.0.12.2" "$LOG"; }
r3_has_return() { ns r3 ip route show 10.0.1.0/24 | grep -q "via 10.0.23.1"; }   # ritorno via R2

{   echo "data:   $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "kernel: $(uname -r)"
    echo "gcc:    $(gcc --version | head -1)"
    echo "frr:    $(dpkg-query -W -f='${Version}' frr 2>/dev/null)"
} >"$OUT/00_ambiente.txt"

# ---- Ambiente pulito -------------------------------------------------
title "PREPARAZIONE - topologia da zero"
pkill -x crouter 2>/dev/null
bash "$BASE/test/topo.sh" down >/dev/null 2>&1
bash "$BASE/test/topo.sh" up   >/dev/null 2>&1 || { echo "topo.sh up fallito"; exit 1; }
echo "topologia pronta: namespace $(ip netns list | awk '{print $1}' | tr '\n' ' ')"
sleep 6                                   # i tre FRR convergono fra loro

# ---- 0. Stato iniziale ------------------------------------------------
title "0 - Stato iniziale (prima di crouter)"
{   echo "\$ ip netns exec r1 ip -br addr        # il kernel di R1 NON ha indirizzi IPv4"
    ns r1 ip -br addr
    echo
    echo "\$ ip netns exec r2 ip route           # R2 non conosce ancora la LAN di pc1"
    ns r2 ip route
} | tee "$OUT/00_stato_iniziale.txt"

# ---- 1. Avvio e convergenza ------------------------------------------
title "1 - Avvio di crouter e convergenza RIPv2"
T0=$(now)
ns r1 "$BASE/build/crouter" -c "$BASE/conf/r1.conf" -v >"$LOG" 2>&1 &
wait_for 30 route_in_log  || { echo "crouter non ha appreso 10.0.4.0/24 in 30 s"; exit 1; }
T_ROUTE=$(elapsed "$T0")
wait_for 40 r3_has_return || { echo "R3 non ha appreso 10.0.1.0/24 in 40 s"; exit 1; }
T_BACK=$(elapsed "$T0")
{   echo "### Log di avvio di crouter (righe INFO):"
    grep "\[INFO\]" "$LOG" | head -14
    echo
    echo "### rotta 10.0.4.0/24 via R2 appresa dopo $T_ROUTE s dall'avvio;"
    echo "### rotta di ritorno 10.0.1.0/24 via R2 presente su R3 dopo $T_BACK s"
    echo
    echo "### RIB di crouter (kill -USR1):"
    rib_dump "$LOG"
    echo "\$ ip netns exec r2 ip route           # ora R2 conosce la LAN di pc1 grazie a crouter"
    ns r2 ip route
} | tee "$OUT/01_convergenza.txt"

# ---- 2. Un pacchetto attraverso crouter --------------------------------
title "2 - Data plane: un pacchetto da pc1 a pc2"
{   echo "\$ ip netns exec pc1 ping -c 4 10.0.4.100"
    ns pc1 ping -c 4 -W 2 10.0.4.100
    echo
    echo "\$ ip netns exec pc1 traceroute -n 10.0.4.100"
    ns pc1 traceroute -n -w 1 -q 1 10.0.4.100
} | tee "$OUT/02_dataplane.txt"

# Lo STESSO ping visto in ingresso (eth1) e in uscita (eth2) da R1:
# -e mostra i MAC, -v TTL e campi IP, -x i byte dell'header.
ns r1 timeout 4 tcpdump -l -n -e -v -x -i eth1 icmp >/tmp/cap_eth1.txt 2>/dev/null &
ns r1 timeout 4 tcpdump -l -n -e -v -x -i eth2 icmp >/tmp/cap_eth2.txt 2>/dev/null &
sleep 1.5
ns pc1 ping -c 1 -W 1 10.0.4.100 >/dev/null
sleep 3
{   echo "### Lo stesso Echo Request catturato su R1, prima e dopo crouter"
    echo "### --- in ingresso su eth1 (da pc1) ---"
    grep -B1 -A2 "echo request" /tmp/cap_eth1.txt | head -4
    echo "### --- in uscita su eth2 (verso R2) ---"
    grep -B1 -A2 "echo request" /tmp/cap_eth2.txt | head -4
    echo
    echo "### Log di crouter per quel ping (-v):"
    grep "inoltro 10.0.1.100 -> 10.0.4.100" "$LOG" | tail -1
    grep "inoltro 10.0.4.100 -> 10.0.1.100" "$LOG" | tail -1
} | tee "$OUT/02_pacchetto.txt"

# ---- 3. Interoperabilità RIPv2 -----------------------------------------
title "3 - Interoperabilita' RIPv2: annuncio di crouter visto da R2 (max 37 s)"
ns r2 timeout 37 tcpdump -ni eth0 -vv udp port 520 >"$OUT/03_rip_tcpdump.txt" 2>&1
{   echo "### Annuncio periodico di crouter (10.0.12.1 -> 224.0.0.9) decodificato da tcpdump su R2:"
    awk '/10\.0\.12\.1\.520 > 224\.0\.0\.9/{p=1} p&&/^[0-9]/&&!/10\.0\.12\.1\.520/{exit} p' \
        "$OUT/03_rip_tcpdump.txt" | grep -vE "^[[:space:]]+0x[0-9a-f]{4}:"
    echo
    echo "\$ vtysh -N r2 -c 'show ip rip'"
    vtysh -N r2 -c "show ip rip"
} | tee "$OUT/03_rip_interop.txt"

# ---- 4. Guasto e ripristino -------------------------------------------
title "4 - Approfondimento: guasto del link R2-R3"
bash "$BASE/test/scenari/guasto_link.sh" "$LOG" | tee "$OUT/04_guasto.txt"
cp /tmp/ping_guasto.txt "$OUT/04_ping_guasto.txt"

# ---- 5. Errori ICMP e HTTP ---------------------------------------------
title "5 - Approfondimento: errori ICMP e traffico HTTP"
ip netns exec pc2 python3 -m http.server 8080 --bind 10.0.4.100 >/dev/null 2>&1 &
HTTP=$!
sleep 1
{   echo "\$ ip netns exec pc1 ping -c 1 -t 1 10.0.4.100     # TTL che scade su crouter"
    ns pc1 ping -c 1 -W 1 -t 1 10.0.4.100
    echo
    echo "\$ ip netns exec pc1 ping -c 1 10.9.9.9            # rete senza rotta"
    ns pc1 ping -c 1 -W 1 10.9.9.9
    echo
    echo "\$ ip netns exec pc1 curl -s -D - -o /dev/null http://10.0.4.100:8080/"
    ns pc1 curl -s -D - -o /dev/null --max-time 5 http://10.0.4.100:8080/
} | tee "$OUT/05_icmp_http.txt"
kill "$HTTP" 2>/dev/null

# ---- 6. Coda ARP -------------------------------------------------------
title "6 - Approfondimento: coda ARP (crouter riavviato, cache vuota)"
cp "$LOG" "$OUT/crouter_log.txt"               # log completo della prima istanza
pkill -x crouter; sleep 0.5
ns r1 "$BASE/build/crouter" -c "$BASE/conf/r1.conf" -v >"$LOG" 2>&1 &
wait_for 30 route_in_log || echo "crouter riavviato: rotta non appresa"
ns r1 timeout 4 tcpdump -l -n -e -i eth1 "arp or icmp" >/tmp/cap_arp.txt 2>/dev/null &
sleep 1.5
ns pc2 ping -c 1 -W 2 10.0.1.100 >/dev/null
sleep 3
{   echo "### ping pc2 -> pc1 subito dopo il riavvio: crouter non conosce ancora il MAC di pc1"
    echo "### --- tcpdump su r1/eth1 ---"
    grep -v "^$" /tmp/cap_arp.txt | head -6
    echo "### --- log di crouter ---"
    grep -E "inoltro 10.0.4.100 -> 10.0.1.100|who-has 10.0.1.100|appresa associazione 10.0.1.100|in coda" "$LOG" | head -4
} | tee "$OUT/06_coda_arp.txt"

# ---- Riepilogo e pulizia -----------------------------------------------
{   echo "rotta 10.0.4.0/24 appresa dopo:        $T_ROUTE s"
    echo "ritorno 10.0.1.0/24 su R3 dopo:        $T_BACK s"
    echo "percorso iniziale:                     $(grep -m1 '^10.0.4.0/24' "$OUT/01_convergenza.txt")"
    echo "traceroute:                            $(grep -E '^ +[0-9] ' "$OUT/02_dataplane.txt" | awk '{print $2}' | tr '\n' ' ')"
    grep -E "nuova rotta installata|interruzione del traffico|transmitted|di nuovo via R2" "$OUT/04_guasto.txt" | sed 's/^ *//'
} | tee "$OUT/riepilogo.txt"

if [ "$KEEP" -eq 0 ]; then
    pkill -x crouter 2>/dev/null
    bash "$BASE/test/topo.sh" down >/dev/null 2>&1
    echo "laboratorio smontato (namespace e processi rimossi)."
else
    echo "laboratorio lasciato attivo (--keep); log di crouter in $LOG"
fi
title "FINE - output salvati in $OUT"
ls -1 "$OUT"
