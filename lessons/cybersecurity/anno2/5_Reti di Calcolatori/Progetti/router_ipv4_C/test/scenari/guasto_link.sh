#!/usr/bin/env bash
# =====================================================================
# guasto_link.sh  —  Approfondimento: guasto del link R2<->R3 e
#                    riconvergenza di crouter sul percorso di riserva R4.
#
# PREREQUISITI: topologia attiva (test/topo.sh up) e crouter in esecuzione
# nel namespace r1, con il log su file (default /tmp/crouter.log).
#
# COSA FA, IN ORDINE:
#   [1] verifica che la rotta verso 10.0.4.0/24 passi da R2 (10.0.12.2);
#   [2] avvia un ping continuo pc1 -> pc2 (uno ogni 0,2 s, con orario -D);
#   [3] spegne eth1 di R2 (link R2-R3);
#   [4] aspetta che crouter passi a R4 (riga "percorso migliore ... via
#       10.0.14.2" nel log) e misura il tempo;
#   [5] ferma il ping e calcola l'interruzione del traffico;
#   [6] ripristina il link e aspetta che la rotta torni via R2.
#
# Uso: sudo bash test/scenari/guasto_link.sh [log di crouter]
# =====================================================================
set -u
source "$(cd "$(dirname "$0")/.." && pwd)/lib.sh"

LOG="${1:-/tmp/crouter.log}"
PING_OUT=/tmp/ping_guasto.txt
NET=10.0.4.0/24

# new_event <testo> : vero se <testo> compare nel log DOPO la riga $LINES.
new_event() { tail -n +"$LINES" "$LOG" | grep -q "$1"; }

pgrep -x crouter >/dev/null || { echo "crouter non è in esecuzione"; exit 1; }
[ -r "$LOG" ] || { echo "log di crouter non trovato: $LOG"; exit 1; }

echo "[1] RIB prima del guasto:"
rib_dump "$LOG"
VIA=$(rib_via "$LOG" "$NET")
echo "    -> $NET via ${VIA:-<assente>}   (next-hop, metrica)"
case "$VIA" in
    10.0.12.2*) ;;
    *) echo "    ATTENZIONE: la rotta non passa da R2, lo scenario non è significativo"; exit 1 ;;
esac

echo "[2] ping continuo pc1 -> pc2 (ogni 0,2 s)"
# Lanciato direttamente (non tramite la funzione ns) perché $! sia il PID di
# ping: un sottoshell in background ignorerebbe il SIGINT usato per fermarlo.
ip netns exec pc1 ping -D -i 0.2 -W 1 10.0.4.100 >"$PING_OUT" 2>&1 &
PING=$!
sleep 3

LINES=$(( $(wc -l <"$LOG") + 1 ))            # da qui in poi: eventi del guasto
T_CUT=$(now)
echo "[3] $(date +%T.%3N) - GIU' il link R2<->R3 (ip link set eth1 down su R2)"
ns r2 ip link set eth1 down

echo "[4] attendo che crouter passi al percorso di riserva via R4 (max 60 s)..."
if wait_for 60 new_event "percorso migliore per $NET via 10.0.14.2"; then
    echo "    $(date +%T.%3N) - nuova rotta installata dopo $(elapsed "$T_CUT") s dal guasto"
else
    echo "    nessun cambio di percorso entro 60 s"
fi
sleep 3                                       # lascia riprendere il ping
kill -INT "$PING" 2>/dev/null; wait "$PING" 2>/dev/null

echo "[5] traffico durante il guasto:"
grep -E "transmitted" "$PING_OUT" | sed 's/^/    /'
echo "    risposte 'Destination Net Unreachable' ricevute da crouter: $(grep -c 'Net Unreachable' "$PING_OUT")"
# Interruzione = intervallo più lungo fra due risposte consecutive di pc2
# (con un ping ogni 0,2 s, in condizioni normali l'intervallo è 0,2 s).
awk -F'[][]' '/bytes from 10.0.4.100/ { if (p) { d = $2 - p; if (d > m) m = d } p = $2 }
              END { printf "    interruzione del traffico (massimo intervallo fra due risposte): %.1f s\n", m }' "$PING_OUT"

echo
echo "    eventi RIP registrati da crouter dopo il guasto:"
tail -n +"$LINES" "$LOG" | grep -E "irraggiungibile|percorso migliore|timeout della rotta|triggered update" \
    | sed 's/^/    /'

echo
echo "    RIB dopo la riconvergenza:"
rib_dump "$LOG"

echo "[6] $(date +%T.%3N) - ripristino del link R2<->R3 (ip link set eth1 up su R2)"
LINES=$(( $(wc -l <"$LOG") + 1 ))
T_UP=$(now)
ns r2 ip link set eth1 up
if wait_for 60 new_event "percorso migliore per $NET via 10.0.12.2"; then
    echo "    rotta di nuovo via R2 dopo $(elapsed "$T_UP") s"
else
    echo "    la rotta non è tornata via R2 entro 60 s"
fi
echo "    -> $NET via $(rib_via "$LOG" "$NET")   (next-hop, metrica)"
