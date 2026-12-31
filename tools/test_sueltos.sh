#!/usr/bin/env bash
# MAPAS SUELTOS de punta a punta, con la carpeta servida en la propia máquina (unos 20 s). Uso: tools/test_sueltos.sh
set -u; cd "$(dirname "$0")/.."; T=$(mktemp -d); PORT=$((20000 + RANDOM % 20000)); trap 'kill $SRV 2>/dev/null; rm -rf "$T"' EXIT
mkdir -p "$T/c" "$T/home"
godot --headless --path . -s tools/mapas/empaquetar.gd -- s_baldio "$T/c/p.pck" s_prueba 2>&1 | grep -a "EMPAQUETADO\|ERROR"
python3 tools/comprimir_pck.py "$T/c/p.pck" > "$T/c/z.json"
python3 - "$T/c" $PORT <<'P'
import hashlib, json, os, sys
c, p = sys.argv[1:]; b = open(c + "/p.pckz", "rb").read(); L = json.load(open("mapas_sueltos/lista.json"))["mapas"]; m = dict(next(x for x in L if x["id"] == "s_baldio"), id="s_prueba", url=f"http://127.0.0.1:{p}/p.pckz", sha256=hashlib.sha256(b).hexdigest(), size=len(b), abierto=json.load(open(c + "/z.json"))["pck"])
malos = [dict(m, id="nightfall"), dict(m, id="s_../x"), dict(m, id="s_futuro", motor=99), dict(m, id="s_sinficha", ficha=None), "basura", dict(m, id="s_sinsha", sha256="")]
json.dump({"mapas": malos + [m]}, open(c + "/lista.json", "w"))
P
(cd "$T/c" && exec python3 -m http.server $PORT >/dev/null 2>&1) & SRV=$!; sleep 1
HOME="$T/home" CARPETA="$T/c" EV_SUELTOS_URL=http://127.0.0.1:$PORT/lista.json EV_MANIFEST_URL=http://127.0.0.1:$PORT/no.json timeout 60 godot --headless --path . tests/sueltos.tscn 2>&1 | grep -a "OK   \|FALLA\|fallas\|SCRIPT ERROR\|Compile Error" -A1 | grep -v "^--"
