#!/usr/bin/env bash
# Prueba LOCAL del cliente liviano (sin teléfono): una «APK» base (paquete del preset Android) + un paquete de código servido por HTTP
# local. Verifica: (1) al abrir baja y monta el código nuevo; (2) un código roto se detecta a los 4 s y se descarta (modo seguro);
# (3) la versión mala no se vuelve a bajar. Uso: tools/test_cliente_liviano.sh   (tarda ~2 min)
# SOLA: mientras corre cambia data/gear.json, systems/render/oliver.gdshader, scenes/main.gd y boot/local_version.json del proyecto; otra prueba a la vez da errores que no existen.
set -u
PORT=$((20000 + RANDOM % 20000))
cd "$(dirname "$0")/.."
T=$(mktemp -d); mkdir -p "$T/srv" "$T/home"
cp scenes/main.gd "$T/main.bak"; cp boot/local_version.json "$T/lv.bak"
trap 'cp "$T/main.bak" scenes/main.gd; cp "$T/lv.bak" boot/local_version.json; kill $SRV 2>/dev/null; rm -rf "$T"' EXIT
echo '{"apk": 5}' > boot/local_version.json
cp data/gear.json "$T/gear.bak"; trap 'cp "$T/main.bak" scenes/main.gd; cp "$T/lv.bak" boot/local_version.json; cp "$T/gear.bak" data/gear.json; kill $SRV 2>/dev/null; rm -rf "$T"' EXIT
python3 -c "
import json; g = json.load(open('data/gear.json')); g.pop('vest_2'); [v.pop('malla', 0) for v in g.values() if isinstance(v, dict)]; json.dump(g, open('data/gear.json', 'w'))"
O=systems/render/oliver.gdshader; cp $O "$T/ropa.bak"; trap 'cp "$T/main.bak" scenes/main.gd; cp "$T/lv.bak" boot/local_version.json; cp "$T/gear.bak" data/gear.json; cp "$T/ropa.bak" systems/render/oliver.gdshader; kill $SRV 2>/dev/null; rm -rf "$T"' EXIT
sed -i 's/uniform int pal\[36\];/uniform int pal[34];/' $O; cmp -s $O "$T/ropa.bak" && { echo "FALLA: oliver.gdshader ya no dice pal[36]; poner acá la diferencia nueva"; exit 1; }      # la APK instalada trae el dibujo de ropa de antes
godot --headless --path . --export-pack "Android" "$T/base.pck" >/dev/null 2>&1
cp "$T/gear.bak" data/gear.json; cp "$T/ropa.bak" $O
cp "$T/lv.bak" boot/local_version.json
(cd "$T/srv" && python3 -m http.server $PORT >/dev/null 2>&1) & SRV=$!
sleep 1
manifest() { PORT=$PORT python3 - "$1" "$T" <<'PY'
import json,hashlib,os,sys
a="codigo.pckz" if sys.argv[1]=="bueno" else "codigo.pck"            # el bueno viaja comprimido, como los paquetes grandes: el lanzador tiene que abrirlo
h=lambda f:{"sha256":hashlib.sha256(open(f,"rb").read()).hexdigest(),"size":os.path.getsize(f)}
q={"name":"codigo","version":sys.argv[1],"desc":"código","url":"http://127.0.0.1:%s/%s" % (os.environ['PORT'],a),**h(sys.argv[2]+"/srv/"+a),"required":True}
if a.endswith("z"): q["abierto"]=h(sys.argv[2]+"/srv/codigo.pck")
json.dump({"apk":9,"min_apk":1,"packs":[q]},open(sys.argv[2]+"/srv/manifest.json","w"))
PY
}
# desde una carpeta vacía: parado en el proyecto, Godot encuentra en el disco lo que le falta al paquete y nada falla
mkdir -p "$T/vacia"; run() { cd "$T/vacia"; HOME="$T/home$1" EV_FORZAR_DESCARGA=1 EV_MANIFEST_URL=http://127.0.0.1:$PORT/manifest.json timeout 25 godot --headless --main-pack "$T/base.pck" > "$T/out.txt" 2>&1; echo $?; cd - >/dev/null; }
fail=0
# 1) código bueno
sed -i '/^\t_smooth_motion()/a\	print("PARCHE_ACTIVO " + ("CATALOGO_NUEVO" if Gear.def("vest_2").has("malla") else "catalogo viejo"))\n\tprint("ROPA_NUEVA" if load("res://systems/actor/equipo.gd")._material_ropa().shader.code.contains("pal[36]") else "ropa vieja")' scenes/main.gd
godot --headless --path . --export-pack "Paquete código" "$T/srv/codigo.pck" >/dev/null 2>&1; cp "$T/main.bak" scenes/main.gd
python3 tools/comprimir_pck.py "$T/srv/codigo.pck" 3 >/dev/null; manifest bueno; run A >/dev/null
grep -q PARCHE_ACTIVO "$T/out.txt" && echo "OK   1) baja y monta el código nuevo al abrir" || { echo "FALLA 1)"; fail=1; }
grep -q CATALOGO_NUEVO "$T/out.txt" && echo "OK   1a) el catálogo es el de la actualización, no el de la APK" || { echo "FALLA 1a)"; fail=1; }
grep -q ROPA_NUEVA "$T/out.txt" && echo "OK   1d) la ropa se dibuja con lo de la actualización, no con lo de la APK" || { echo "FALLA 1d)"; fail=1; }
grep -E "Failed to load script|Compile Error|Parse Error" "$T/out.txt" | sort | uniq -c | head -5 | cut -c1-200 | grep . && { echo "FALLA 1c) errores en una instalación nueva"; fail=1; } || echo "OK   1c) instalación nueva sin errores de arranque"
run A >/dev/null; grep -q PARCHE_ACTIVO "$T/out.txt" && echo "OK   1b) sigue activo en la apertura siguiente (sin volver a bajar)" || { echo "FALLA 1b)"; fail=1; }
# 2) código roto → modo seguro
printf '\nfunc roto(:\n' >> scenes/main.gd
godot --headless --path . --export-pack "Paquete código" "$T/srv/codigo.pck" >/dev/null 2>&1; cp "$T/main.bak" scenes/main.gd
manifest malo; code=$(run B)
D=$(find "$T/homeB" -name content -type d | head -1)
[ "$code" = 1 ] && [ -f "$D/codigo_malo.json" ] && [ ! -f "$D/codigo.pck" ] && echo "OK   2) código roto: detectado, descartado y cierre para reabrir" || { echo "FALLA 2) (salida=$code)"; fail=1; }
code=$(run B); [ "$code" = 124 ] && [ ! -f "$D/codigo.pck" ] && echo "OK   3) reapertura con la APK sola; la versión mala no se vuelve a bajar" || { echo "FALLA 3)"; fail=1; }
exit $fail
