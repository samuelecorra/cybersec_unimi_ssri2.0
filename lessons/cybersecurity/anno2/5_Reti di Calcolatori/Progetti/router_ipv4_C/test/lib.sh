#!/usr/bin/env bash
# =====================================================================
# lib.sh  —  Funzioni comuni agli script della demo (si include con
#            "source"). Nessun effetto se eseguito da solo.
# =====================================================================

# ns <namespace> <cmd...> : esegue un comando dentro un namespace.
ns()    { ip netns exec "$1" "${@:2}"; }

# title <testo> : intestazione colorata a video.
title() { printf '\n\033[1;36m===== %s =====\033[0m\n' "$1"; }

# now : istante attuale in secondi con decimali (per misurare durate).
now()   { date +%s.%N; }

# elapsed <t0> [t1] : secondi trascorsi fra t0 e t1 (default: adesso), 1 decimale.
elapsed() { awk -v a="$1" -v b="${2:-$(now)}" 'BEGIN{printf "%.1f", b-a}'; }

# wait_for <timeout_s> <cmd...> : riprova cmd ogni 0,2 s finché riesce.
# Ritorna 0 se ci riesce entro il timeout, 1 altrimenti.
wait_for() {
    local end=$(( $(date +%s) + $1 )); shift
    until "$@" >/dev/null 2>&1; do
        [ "$(date +%s)" -ge "$end" ] && return 1
        sleep 0.2
    done
}

# rib_dump <log> : chiede a crouter la RIB (SIGUSR1) e stampa SOLO il nuovo
# dump comparso nel suo log (dalla riga "RIB (tabella" alla riga di chiusura).
# _dump_oltre <log> <n> : vero se nel log ci sono più di <n> dump della RIB.
# È una funzione perché wait_for deve ricontare a ogni tentativo.
_dump_oltre() { [ "$(grep -c "RIB (tabella" "$1")" -gt "$2" ]; }

rib_dump() {
    local log="$1" n
    n=$(grep -c "RIB (tabella" "$log")
    pkill -USR1 -x crouter || return 1
    wait_for 3 _dump_oltre "$log" "$n" || return 1
    awk -v n="$n" '/RIB \(tabella/ {c++}
                   c > n          {print}
                   c > n && /^=+$/ {exit}' "$log"
}

# rib_via <log> <rete> : next-hop attuale di <rete> nella RIB di crouter
# (stampa ad es. "10.0.12.2 3" = next-hop e metrica; vuoto se assente).
rib_via() { rib_dump "$1" | awk -v r="$2" '$1 == r {print $2, $4}'; }
