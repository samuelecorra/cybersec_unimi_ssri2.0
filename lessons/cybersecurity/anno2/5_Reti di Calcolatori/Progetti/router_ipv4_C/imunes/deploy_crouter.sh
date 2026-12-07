#!/usr/bin/env bash
# =====================================================================
# deploy_crouter.sh  —  Da eseguire DOPO aver avviato l'esperimento IMUNES
# (pulsante Execute nella GUI, oppure "sudo imunes -b imunes/topo.imn").
#
# 1. copia crouter (binario STATICO) e r1.conf nel nodo R1 (container n1);
# 2. imposta le rotte di default su pc1/pc2;
# 3. applica a R4 (container n4), via vtysh, la preferenza di percorso:
#    "offset-list ALL out 1", come conf/frr/r4/ripd.conf nella demo WSL.
#
# Perché il punto 3 è qui e non in topo.imn: IMUNES genera da sé la
# configurazione RIP dei router FRR (network 0.0.0.0/0 + redistribute) e
# IGNORA le altre righe scritte nel blocco "router rip" del file .imn
# (verificato il 7/12/2026 con IMUNES git 1617d93 e FRR 10.5.2).
#
# Perché un binario statico: i nodi IMUNES sono container Debian 13
# (glibc 2.41); un crouter compilato dinamicamente su una glibc più recente
# potrebbe non partire nel container.
#
# NON avvia crouter: lo si lancia nel terminale del nodo R1 (doppio clic su
# R1-crouter nella GUI) per vederne il log:   /crouter -c /r1.conf -v
# =====================================================================
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
BUILD="$HERE/../build"
CROUTER="$BUILD/crouter_static"
CONF="$HERE/r1.conf"

# Binario statico: make ricompila solo i sorgenti modificati, poi si
# ricollega sempre, così non si copia mai un eseguibile vecchio
# (serve libc6-dev, presente con gcc).
make -s -C "$HERE/.." || exit 1
gcc -static -o "$CROUTER" "$BUILD"/*.o || exit 1
echo "aggiornato $CROUTER (statico)"

node() { docker ps --format '{{.Names}}' | grep -E "\.$1$" | head -1; }
R1=$(node n1); R4=$(node n4); PC1=$(node n0); PC2=$(node n5)
if [ -z "$R1" ]; then
    echo "Nessun esperimento IMUNES attivo (nodo R1 non trovato)."
    echo "Avvia prima la topologia (GUI: Execute; oppure sudo imunes -b imunes/topo.imn)."
    exit 1
fi
echo "Container:  R1=$R1  R4=$R4  PC1=$PC1  PC2=$PC2"

docker cp "$CROUTER" "$R1":/crouter
docker cp "$CONF"    "$R1":/r1.conf
docker exec "$PC1" ip route replace default via 10.0.1.1
docker exec "$PC2" ip route replace default via 10.0.4.1

# Preferenza di percorso su R4 (percorso di riserva).
docker exec "$R4" vtysh -c 'conf t' -c 'access-list ALL permit any' \
                        -c 'router rip' -c 'offset-list ALL out 1' -c 'end'
docker exec "$R4" vtysh -c 'show running-config' | grep -q "offset-list ALL out 1" \
    && echo "R4: offset-list ALL out 1 attiva (percorso di riserva)" \
    || echo "ATTENZIONE: offset-list non applicata su R4"

echo "DEPLOY-OK — crouter e r1.conf copiati in R1; rotte di default impostate."
echo "Ora nel terminale di R1-crouter lancia UNA sola volta:"
echo "    /crouter -c /r1.conf -v"
