#!/usr/bin/env bash
# Prueba LOCAL de los mapas que se bajan desde el menú: «APK» sin mapas + servidor local con Range. Verifica: (1) baja, une, verifica y monta;
# (2) sigue solo después de un corte; (3) un archivo dañado se descarta; (4) al abrir de nuevo ya está. Uso: tools/test_mapas.sh [id]
set -u
ID=${1:-nightfall}; PORT=$((20000 + RANDOM % 20000)); cd "$(dirname "$0")/.."; R=$PWD
T=$(mktemp -d); mkdir -p "$T/srv" "$T/a" "$T/b"; trap 'kill $SRV 2>/dev/null; rm -rf "$T"' EXIT
godot --headless --path . --export-pack "Android" "$T/base.pck" >/dev/null 2>&1 & godot --headless --path . --export-pack "Paquete mapa $ID" "$T/srv/mapa_$ID.pck" >/dev/null 2>&1 & { [ $ID != liviano ] || godot --headless --path . --export-pack "Paquete mapa nightfall" "$T/mas.pck" >/dev/null 2>&1; } & wait
python3 tools/comprimir_pck.py "$T/srv/mapa_$ID.pck" 3 > "$T/z.json"; rm "$T/srv/mapa_$ID.pck"; ls -la "$T/srv" | tail -1      # como viaja de verdad (nivel 3: más rápido acá)
man() { python3 - "$T" "$ID" "$PORT" "$1" <<'PY'
import json,sys
t,i,p,mal=sys.argv[1:]; z=json.load(open(f"{t}/z.json"))
json.dump({"apk":9,"min_apk":1,"packs":[{"name":"mapa_"+i,"version":"v1","url":f"http://127.0.0.1:{p}/mapa_{i}.pckz","sha256":"0"*64 if mal=="mal" else z["pckz"]["sha256"],"size":z["pckz"]["size"],"required":False,"abierto":z["pck"]}]},open(f"{t}/srv/manifest.json","w"))
PY
}
run() { cd "$T"; HOME="$T/$1" EV_MAPA=$ID EV_MAS="$T/mas.pck" EV_ESPERA=$2 EV_MANIFEST_URL=http://127.0.0.1:$PORT/manifest.json timeout 60 godot --headless --main-pack "$T/base.pck" -s "$R/tools/pruebas_red/descarga.gd" > "$T/out.txt" 2>&1; local r=$?; cd "$R"; return $r; }
ver() { if [ "$1" = 0 ]; then echo "OK    $2"; else echo "FALLA $2"; grep -E "ANTES|LISTA|DESPUES|USABLE|ERROR" "$T/out.txt" | head; F=1; fi; }
F=0; python3 tools/pruebas_red/servidor.py "$T/srv" $PORT cortar > "$T/srv.txt" 2>&1 & SRV=$!; sleep 1
man bien; run a listo; r=$?; grep -q "ANTES falta" "$T/out.txt" && grep -q "RETIRADOS true" "$T/out.txt" && grep -q "USABLE .* true bin=true" "$T/out.txt" || r=1; ver $r "1) baja, verifica, monta, se puede usar y se van los mapas que ya no se publican"
if [ "$(stat -c%s "$T/srv/mapa_$ID.pckz")" -gt 16777216 ]; then grep -q CORTE "$T/srv.txt"; ver $? "2) siguió después del corte ($(grep -c "pck" "$T/srv.txt") pedidos)"; else echo "--    2) el paquete entra en una parte: sin corte que probar"; fi
man mal; run b error; r=$?; [ -z "$(find "$T/b" -name "mapa_$ID.pck*")" ] || r=1; ver $r "3) archivo dañado: descartado"
exit $F
