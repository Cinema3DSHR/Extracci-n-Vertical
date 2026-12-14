#!/usr/bin/env bash
# Analiza clips de mixamo-respaldo sobre el esqueleto. Uso: analizar.sh <lista_de_rutas_relativas.txt> <salida.json> [MIXAMO_DIR]
# La lista tiene una ruta relativa a mixamo-respaldo por línea. Trabaja en un proyecto temporal (importa los FBX).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
LISTA="$(readlink -f "$1")"; SAL="$(readlink -f -m "$2")"; MIX="${3:-${MIXAMO_DIR:-/home/user/mixamo-respaldo}}"
W="$(mktemp -d)"
mkdir -p "$W/src"
printf 'config_version=5\n[application]\nconfig/name="anim_analisis"\n' > "$W/project.godot"
cp "$HERE/analizar.gd" "$W/"
i=0; : > "$W/lista.txt"
while IFS= read -r p; do
  [ -z "$p" ] && continue
  i=$((i+1)); n="$(printf 'c%04d' $i)__$(basename "$p" | tr ' ' '_')"
  cp "$MIX/$p" "$W/src/$n"; echo "res://src/$n" >> "$W/lista.txt"
  echo "$n|$p" >> "$SAL.map"
done < "$LISTA"
godot --headless --import --path "$W" >/dev/null 2>&1 || true
godot --headless --path "$W" -s analizar.gd -- "$W/lista.txt" "$SAL" 2>&1 | grep -E "analizados|SCRIPT ERROR|ERROR" | head -20
rm -rf "$W"
