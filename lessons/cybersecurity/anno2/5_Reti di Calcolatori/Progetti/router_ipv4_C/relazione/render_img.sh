#!/usr/bin/env bash
# =====================================================================
# render_img.sh  —  Trasforma gli output AUTENTICI catturati da
#                   test/demo.sh (relazione/cattura/run1) in immagini
#                   "da terminale" per la relazione.
#
# Il testo non viene modificato: ogni immagine è il contenuto del file di
# cattura indicato, impaginato con sfondo scuro e carattere monospazio
# (wkhtmltoimage). Le righe che iniziano con "$" (comandi) sono in verde,
# quelle con "###" (commenti aggiunti dallo script) in grigio.
#
# Uso (in WSL, dalla cartella relazione/): bash render_img.sh
# =====================================================================
set -eu
cd "$(dirname "$0")"
SRC=cattura/run1
DST=img

# render <file di cattura> <png> <titolo della finestra> [larghezza px]
render() {
    local src="$1" png="$2" title="$3" width="${4:-1100}" html
    html=$(mktemp --suffix=.html)
    {
        cat <<EOF
<html><head><meta charset="utf-8"><style>
body { margin:0; background:#ffffff; }
.win { margin:10px; border-radius:8px; overflow:hidden; border:1px solid #444; }
.bar { background:#3a3a3a; color:#ddd; font:13px 'DejaVu Sans',sans-serif; padding:6px 12px; }
pre  { margin:0; padding:12px 14px; background:#1e1e1e; color:#e6e6e6;
       font:13px/1.35 'DejaVu Sans Mono',monospace; white-space:pre-wrap; word-break:break-all; }
.cmd { color:#7ee787; } .cmt { color:#8b949e; }
</style></head><body><div class="win"><div class="bar">$title</div><pre>
EOF
        sed -e 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g' \
            -e 's/^\(\$ .*\)$/<span class="cmd">\1<\/span>/' \
            -e 's/^\(###.*\)$/<span class="cmt">\1<\/span>/' "$src"
        echo "</pre></div></body></html>"
    } >"$html"
    wkhtmltoimage --quiet --width "$width" --format png "$html" "$DST/$png"
    rm -f "$html"
    echo "creato $DST/$png"
}

render "$SRC/01_convergenza.txt" demo_01_convergenza.png "R1 — avvio di crouter e convergenza RIPv2 (cattura/run1/01_convergenza.txt)"
render "$SRC/02_dataplane.txt"   demo_02_dataplane.png   "pc1 — ping e traceroute verso pc2 (cattura/run1/02_dataplane.txt)" 900
render "$SRC/02_pacchetto.txt"   demo_03_pacchetto.png   "R1 — lo stesso Echo Request prima e dopo crouter (cattura/run1/02_pacchetto.txt)" 1000
render "$SRC/03_rip_interop.txt" demo_04_interop.png     "R2 — annuncio RIPv2 di crouter e tabella di FRR (cattura/run1/03_rip_interop.txt)" 1000
render "$SRC/04_guasto.txt"      demo_05_guasto.png      "Guasto del link R2-R3 e ripristino (cattura/run1/04_guasto.txt)" 1150
render "$SRC/06_coda_arp.txt"    demo_06_coda_arp.png    "R1 — coda ARP con cache vuota (cattura/run1/06_coda_arp.txt)" 1000
