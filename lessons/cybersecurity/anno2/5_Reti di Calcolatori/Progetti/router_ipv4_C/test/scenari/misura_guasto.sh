#!/usr/bin/env bash
# =====================================================================
# misura_guasto.sh  —  Ripete N volte lo scenario di guasto R2-R3
#                      (guasto_link.sh) e tabula i tempi misurati.
#
# Per ogni ripetizione riporta:
#   - "cambio rotta": secondi fra lo spegnimento del link e la comparsa nel
#     log di crouter della rotta via R4 (attesa con controlli ogni 0,2 s);
#   - "interruzione": massimo intervallo fra due risposte consecutive del
#     ping continuo pc1 -> pc2 (un ping ogni 0,2 s, orari presi con ping -D);
#   - "ritorno a R2": secondi fra il ripristino del link e la rotta di nuovo via R2.
#
# Prerequisiti: topologia attiva e crouter in esecuzione con log su file.
# Uso: sudo bash test/scenari/misura_guasto.sh [N=5] [log=/tmp/crouter.log]
# =====================================================================
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
N="${1:-5}"
LOG="${2:-/tmp/crouter.log}"

printf "%-4s %-14s %-14s %-14s\n" "#" "cambio rotta" "interruzione" "ritorno a R2"
for i in $(seq "$N"); do
    out=$(bash "$HERE/guasto_link.sh" "$LOG")
    sw=$(echo "$out"  | sed -n 's/.*installata dopo \([0-9.]*\) s.*/\1/p')
    gap=$(echo "$out" | sed -n 's/.*fra due risposte): \([0-9.]*\) s.*/\1/p')
    back=$(echo "$out"| sed -n 's/.*di nuovo via R2 dopo \([0-9.]*\) s.*/\1/p')
    printf "%-4s %-14s %-14s %-14s\n" "$i" "${sw:-?} s" "${gap:-?} s" "${back:-?} s"
    sleep 5                                   # pausa fra una ripetizione e l'altra
done
