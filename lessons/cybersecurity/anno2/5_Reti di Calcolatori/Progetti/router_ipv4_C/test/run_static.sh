#!/usr/bin/env bash
# =====================================================================
# run_static.sh  —  Modalità "solo forwarding statico" (senza RIP).
#
# crouter parte con conf/r1_static.conf: conosce 10.0.4.0/24 per via di una
# rotta statica, ma NON annuncia nulla. Gli altri router quindi non sanno
# come tornare verso la LAN di pc1: aggiungiamo a mano le rotte statiche di
# RITORNO nel kernel di R2, R3 e R4. Servono SOLO in questa modalità; per
# tornare a RIP si usa test/run_rip.sh, che le rimuove.
#
# Prerequisito: topologia attiva (test/topo.sh up). Log in /tmp/crouter.log.
# Uso: sudo bash test/run_static.sh
# =====================================================================
set -u
BASE="$(cd "$(dirname "$0")/.." && pwd)"
source "$BASE/test/lib.sh"

# Rotte di ritorno verso 10.0.1.0/24 (replace = aggiunge o sostituisce).
ns r2 ip route replace 10.0.1.0/24 via 10.0.12.1    # R2 -> crouter
ns r3 ip route replace 10.0.1.0/24 via 10.0.23.1    # R3 -> R2
ns r4 ip route replace 10.0.1.0/24 via 10.0.14.1    # R4 -> crouter
echo "rotte statiche di ritorno verso 10.0.1.0/24 aggiunte su r2/r3/r4"

pkill -x crouter 2>/dev/null && sleep 0.5
ns r1 nohup "$BASE/build/crouter" -c "$BASE/conf/r1_static.conf" -v \
    >/tmp/crouter.log 2>&1 &
sleep 1
pgrep -x crouter >/dev/null && echo "crouter avviato in modalità statica (pid $(pgrep -x crouter))" \
                            || { echo "crouter NON avviato"; exit 1; }
