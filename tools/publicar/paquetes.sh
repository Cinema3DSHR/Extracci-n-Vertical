#!/usr/bin/env bash
# Arma los paquetes que cambiaron y out/manifest.json. Lo usan build.yml (publicar) y android_viejo.yml (la prueba en teléfonos virtuales).
#   N = número de publicación · REPO = dueño/repositorio · BASE = de dónde se bajan (de fábrica, la Release vN) · PREV = manifiesto anterior (de fábrica, el publicado)
set -eo pipefail
cd "$(dirname "$0")/../.."
BASE=${BASE:-https://github.com/$REPO/releases/download/v$N}
mkdir -p out
PREV=${PREV:-$(curl -sfL "https://github.com/$REPO/releases/latest/download/manifest.json" || echo '{"packs":[]}')}
# Cliente liviano: el código viaja en el paquete «codigo». Sólo hace falta APK nueva cuando cambia lo que el motor carga ANTES de
# montar paquetes (autoloads y lanzador, su cierre de dependencias, project.godot) o aparece/mueve un class_name (tools/closure.py).
SIG=$(python3 tools/closure.py --sig)
PSIG=$(echo "$PREV" | jq -r '.apk_sig // ""')
MIN=$(echo "$PREV" | jq -r '.min_apk // 1')
if [ "$SIG" != "$PSIG" ]; then MIN=$N; echo "La APK instalada ya no sirve (firma $PSIG → $SIG): min_apk=$N"; else echo "Misma base de APK ($SIG): los teléfonos con APK $MIN o más se actualizan solos"; fi
FLOOR=$(cat build/min_apk.txt 2>/dev/null || echo 1); [ "$FLOOR" -gt "$MIN" ] && MIN=$FLOOR
packs='[]'
add_pack() { # nombre, preset, descripción, carpetas... (REQ=false: no lo baja el lanzador; se baja desde el menú)
  name=$1; preset=$2; desc=$3; shift 3
  ver=$(find "$@" -type f | xargs -r sha256sum | LC_ALL=C sort -k2 | sha256sum | cut -c1-16)
  pv=$(echo "$PREV" | jq -r --arg n "$name" '.packs[]? | select(.name==$n) | .version')
  if [ "$pv" = "$ver" ]; then
    echo "$name sin cambios ($ver): se reutiliza el de la publicación anterior"
    entry=$(echo "$PREV" | jq -c --arg n "$name" --argjson r "${REQ:-true}" '.packs[] | select(.name==$n) | .required=$r')
  else
    godot --headless --path . --export-pack "$preset" "out/$name.pck" 2>&1 | grep -E "ERROR|DONE" | tail -n 3
    sha=$(sha256sum "out/$name.pck" | cut -d' ' -f1); size=$(stat -c%s "out/$name.pck")
    ext=pck; mas='{}'
    if [ "${COMPRIMIR:-}" = si ]; then
      z=$(python3 tools/comprimir_pck.py "out/$name.pck" ${NIVEL:-19}); ext=pckz; sha=$(echo "$z" | jq -r .pckz.sha256); size=$(echo "$z" | jq -r .pckz.size); mas=$(echo "$z" | jq -c '{abierto:.pck}')
    fi
    entry=$(jq -nc --arg n "$name" --arg v "$ver" --arg d "$desc" --arg u "$BASE/$name.$ext" --arg s "$sha" --argjson z "$size" --argjson r "${REQ:-true}" --argjson m "$mas" \
      '{name:$n, version:$v, desc:$d, url:$u, sha256:$s, size:$z, required:$r} + $m')
    NEW_FILES="$NEW_FILES out/$name.$ext"
  fi
  packs=$(echo "$packs" | jq -c --argjson e "$entry" '. + [$e]')
}
NEW_FILES=""
# Todos viajan comprimidos y el teléfono los abre al instalarlos (boot/pckz.gd), menos el código: es chico y se baja en cada actualización.
COMPRIMIR=si
add_pack personajes "Paquete personajes" "personajes, animaciones y sonidos" assets/lined/characters assets/lined/s assets/anims assets/weapons assets/sounds assets/icons
add_pack armas "Paquete armas" "las 71 armas" assets/lined/weapons_skin
add_pack texturas_armas "Paquete texturas de armas" "texturas de las armas" assets/weapons_tex
# El AVIÓN (0.99.39) y el TREN DE CARGA (0.99.46), de OPERACIONES, van aparte: se bajan desde su tarjeta del menú.
# MERIDIANO es el único mapa de la torre (0.99.10): trae la extracción y todas las partidas rápidas. Los siete de antes siguen en el repositorio pero no se publican más,
# y el juego los borra del teléfono (paquetes.gd _retirar). Para volver a ofrecer uno: agregarlo a esta lista y a tools/mapas/catalogo_menu.py.
# No lo baja el lanzador: se abre el menú enseguida y MERIDIANO se baja solo desde ahí, con su avance a la vista.
REQ=false
for m in nightfall avion tren_carga; do
  [ -f "assets/mapas/$m/h/indice.json" ] || [ -f "assets/mapas/$m/modulos.json" ] || continue
  add_pack "mapa_$m" "Paquete mapa $m" "mapa $m (horneado en Blender)" "assets/mapas/$m"
done
REQ=true
add_pack brazos "Paquete brazos" "brazos y manos de la 1.ª persona" assets/brazos
add_pack sonidos "Paquete sonidos" "disparos, impactos, recargas y pisadas (ElevenLabs)" assets/sonidos
add_pack equipo "Paquete equipo" "cascos, mochilas y telas camufladas" assets/equipo
add_pack piezas "Paquete piezas" "miras y láser de las armas" assets/piezas
add_pack voces "Paquete voces" "voces de la campaña" assets/voces
COMPRIMIR=
add_pack codigo "Paquete código" "código y datos del juego (actualizaciones sin reinstalar)" systems scenes data
jq -n --argjson apk "$N" --argjson min "$MIN" --arg sig "$SIG" --argjson packs "$packs" --arg notes "$(git log -1 --pretty=%s | head -c 200)" \
  '{apk:$apk, min_apk:$min, apk_sig:$sig, notes:$notes, packs:$packs}' > out/manifest.json
cat out/manifest.json
echo "NEW_FILES=$NEW_FILES" >> "${GITHUB_ENV:-/dev/null}"
