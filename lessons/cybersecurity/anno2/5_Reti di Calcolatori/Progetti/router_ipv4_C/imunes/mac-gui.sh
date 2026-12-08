#!/usr/bin/env bash
# Avvia il desktop IMUNES nel guest Lima dedicato e lo rende visibile sul Mac.
set -euo pipefail

vm_dir="${CROUTER_VM_DIR:-$HOME/Developer/crouter-mac-vm}"
export LIMA_HOME="${LIMA_HOME:-$vm_dir/state}"
limactl="${LIMACTL:-$vm_dir/lima/bin/limactl}"
ssh_config="$LIMA_HOME/crouter/ssh.config"
socket="$vm_dir/crouter-gui.sock"
ssh_options=(-F "$ssh_config" -S "$socket")

case "${1:-start}" in
    start)
        topology="${2:-auto}"
        case "$topology" in
            auto|topo.imn|topo-v2.imn) ;;
            *) echo "Topologia non riconosciuta: $topology" >&2; exit 2 ;;
        esac

        "$limactl" shell --start --workdir / crouter bash -se -- "$topology" <<'GUEST'
cd "$HOME/crouter/imunes"
topology="$1"
if [[ "$topology" == auto ]]; then
    topology=topo.imn
    if [[ -f topo-v2.imn ]]; then topology=topo-v2.imn; fi
fi
test -r "$topology"
test -f /usr/share/novnc/vnc.html
export DISPLAY=:4 XAUTHORITY="$HOME/.Xauthority"
if ! xdpyinfo >/dev/null 2>&1; then
    tigervncserver :4 -localhost yes -SecurityTypes None -geometry 1800x960 \
        -depth 24 -xstartup /usr/bin/openbox
fi
if ! systemctl --user is-active --quiet crouter-gui-web.service; then
    systemd-run --user --collect --unit=crouter-gui-web \
        /usr/bin/websockify --web /usr/share/novnc 127.0.0.1:6084 127.0.0.1:5904
fi
if systemctl --user is-active --quiet crouter-gui-imunes.service; then
    echo "IMUNES è già aperto. Per cambiare topologia usa File → Open."
else
    systemd-run --user --collect --unit=crouter-gui-imunes --working-directory="$PWD" \
        /usr/bin/sudo -n env DISPLAY="$DISPLAY" XAUTHORITY="$XAUTHORITY" \
        /usr/local/bin/imunes "$PWD/$topology"
    echo "Topologia selezionata: $topology"
fi
GUEST

        if ! ssh "${ssh_options[@]}" -O check lima-crouter >/dev/null 2>&1; then
            ssh "${ssh_options[@]}" -M -fNT -o ExitOnForwardFailure=yes \
                -L 127.0.0.1:16084:127.0.0.1:6084 lima-crouter
        fi
        if ! curl --retry 8 --retry-all-errors --retry-delay 1 --max-time 3 -fs -o /dev/null \
            http://127.0.0.1:16084/vnc.html; then
            echo "noVNC non risponde sulla porta locale 16084." >&2
            exit 1
        fi
        printf '%s\n' 'Apri nel browser del Mac: http://127.0.0.1:16084/vnc.html?autoconnect=1&resize=scale'
        ;;
    stop)
        if [[ "$("$limactl" list crouter --format '{{.Status}}')" == Running ]]; then
            "$limactl" shell --workdir / crouter bash -se <<'GUEST'
containers="$(sudo docker ps --format '{{.Names}}')"
if grep -Eq '\.n[0-9]+$' <<<"$containers"; then
    echo 'Prima smonta l’esperimento con Experiment → Terminate in IMUNES.' >&2
    exit 1
fi
for unit in crouter-gui-imunes crouter-gui-web; do
    if systemctl --user is-active --quiet "$unit.service"; then
        systemctl --user stop "$unit.service"
    fi
done
if tigervncserver -list | grep -Eq '^[[:space:]]*4[[:space:]]'; then
    tigervncserver -kill :4
fi
GUEST
        fi
        if ssh "${ssh_options[@]}" -O check lima-crouter >/dev/null 2>&1; then
            ssh "${ssh_options[@]}" -O exit lima-crouter
        fi
        ;;
    *) echo "Uso: bash mac-gui.sh [start [topologia]|stop]" >&2; exit 2 ;;
esac
