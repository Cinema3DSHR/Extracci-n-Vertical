#!/bin/bash
# Genera, valida y copia los mapas a Cinema3DSHR (prerender/mapas/datos). Uso: tools/mapas/enviar.sh id [id ...]
cd "$(dirname "$0")" && D=${CINEMA:-/home/user/Cinema3DSHR}/prerender/mapas && mkdir -p $D/datos && cp modelos.json $D/
f=0; for m in "$@"; do [ $m = tren ] && { python3 tren.py > /dev/null; A=$PWD/../../assets/mapas/tren; for n in 5 7 9 11; do python3 validar.py $A/mapa_$n.json --nav > /tmp/val_tren$n.txt & done; wait; tail -qn1 /tmp/val_tren*.txt; grep -h FALLA /tmp/val_tren*.txt && exit 1; mv $A/horneado.json $D/datos/tren.json; cp $A/nav_11.json $D/datos/tren_nav.json; cp $A/nav_7.json $A/nav.json; continue; }; ( python3 $m.py && python3 validar.py $m --nav > /tmp/val_$m.txt; tail -1 /tmp/val_$m.txt ) || f=1; done
[ $f = 0 ] || { grep -h FALLA $(printf '/tmp/val_%s.txt ' "$@"); exit 1; }
for m in "$@"; do [ $m = tren ] && continue; cp ../../assets/mapas/$m/mapa.json $D/datos/$m.json; cp ../../assets/mapas/$m/nav.json $D/datos/${m}_nav.json; done
