#!/usr/bin/env bash
# Monitor EXTERNO del benchmark (corre en la computadora, con el teléfono por USB o Wi-Fi). Cada N segundos registra lo que la app no puede
# medir sola: temperatura, estado térmico, PSS y memoria nativa/gráfica reportada por Android, frecuencias de CPU y GPU y cuadros perdidos.
#
# Uso:   tools/bench/adb_monitor.sh [-s SERIAL] [-p PAQUETE] [-i SEGUNDOS] [-d DURACION_S] [-o CARPETA] [-t]
#   -s  serie del dispositivo (si hay más de uno conectado)        -p  paquete (por defecto com.webmaletin.extraccionvertical)
#   -i  intervalo en segundos (por defecto 5)                      -d  duración total en segundos (por defecto: hasta Ctrl+C)
#   -o  carpeta de salida (por defecto bench_adb_<fecha>)          -t  además captura una traza de Perfetto (tools/bench/perfetto.cfg)
# Salida: <carpeta>/monitor.csv (una fila por muestra), <carpeta>/crudo/* (volcados completos al inicio y al final), <carpeta>/resumen.txt
#
# Lo que NO está garantizado: Android no expone las mismas rutas ni permisos en todos los teléfonos. Cada columna vale «NA» cuando no se
# pudo leer; nunca se inventa un valor. Qué quedó en NA es parte del resultado: ver docs/BENCHMARK.md.
set -u

PKG="com.webmaletin.extraccionvertical"
INTERVAL=5
DURATION=0
SERIAL=""
OUT=""
PERFETTO=0
while getopts "s:p:i:d:o:th" opt; do
  case "$opt" in
    s) SERIAL="$OPTARG" ;;
    p) PKG="$OPTARG" ;;
    i) INTERVAL="$OPTARG" ;;
    d) DURATION="$OPTARG" ;;
    o) OUT="$OPTARG" ;;
    t) PERFETTO=1 ;;
    h|*) sed -n "2,13p" "$0"; exit 0 ;;
  esac
done

command -v adb >/dev/null 2>&1 || { echo "ERROR: no encuentro «adb». Instalá las platform-tools de Android y ponelas en el PATH."; exit 2; }
ADB=(adb)
[ -n "$SERIAL" ] && ADB=(adb -s "$SERIAL")

# ¿hay un teléfono detectado y autorizado?
STATE="$("${ADB[@]}" get-state 2>/dev/null | tr -d '\r')"
if [ "$STATE" != "device" ]; then
  echo "ERROR: ADB no detecta un teléfono listo (estado: '${STATE:-ninguno}')."
  echo "  · Conectalo por USB, activá «Depuración USB» y aceptá la huella RSA en la pantalla."
  echo "  · Si hay más de un dispositivo usá -s SERIAL. Lista actual:"
  adb devices -l 2>&1 | sed 's/^/    /'
  exit 2
fi

sh() { "${ADB[@]}" shell "$@" 2>/dev/null | tr -d '\r'; }

OUT="${OUT:-bench_adb_$(date +%Y%m%d_%H%M%S)}"
mkdir -p "$OUT/crudo"
MODEL="$(sh getprop ro.product.model)"
echo "Teléfono: ${MODEL:-?} · Android $(sh getprop ro.build.version.release) · SoC $(sh getprop ro.board.platform)"
if ! sh pm list packages "$PKG" | grep -q "$PKG"; then
  echo "AVISO: el paquete $PKG no figura como instalado; meminfo y cuadros perdidos saldrán NA."
fi
{
  echo "modelo=$MODEL"; echo "android=$(sh getprop ro.build.version.release)"; echo "soc=$(sh getprop ro.board.platform)"
  echo "hardware=$(sh getprop ro.hardware)"; echo "paquete=$PKG"; echo "intervalo_s=$INTERVAL"; echo "inicio=$(date -Iseconds)"
} > "$OUT/crudo/dispositivo.txt"
sh dumpsys thermalservice > "$OUT/crudo/thermalservice_inicio.txt"
sh dumpsys battery > "$OUT/crudo/battery_inicio.txt"
sh dumpsys meminfo "$PKG" > "$OUT/crudo/meminfo_inicio.txt"

# Script que corre EN el teléfono y devuelve una sola línea con frecuencias y temperaturas (cada ruta se prueba y se descarta si falla).
DEVICE_PROBE='
cpu=""; for f in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq; do [ -r "$f" ] && cpu="$cpu$(cat "$f" 2>/dev/null)|"; done
gpu=""; for f in /sys/class/devfreq/*/cur_freq /sys/kernel/gpu/gpu_clock /sys/kernel/ged/hal/current_freq /sys/class/kgsl/kgsl-3d0/gpuclk; do [ -r "$f" ] && gpu="$gpu$f=$(cat "$f" 2>/dev/null)|"; done
tmax=""; for z in /sys/class/thermal/thermal_zone*/temp; do [ -r "$z" ] && { v=$(cat "$z" 2>/dev/null); tmax="$tmax$v "; }; done
echo "CPU=$cpu"; echo "GPU=$gpu"; echo "ZONAS=$tmax"
'

# nombre de la capa de la app en SurfaceFlinger (para los cuadros perdidos)
LAYER="$(sh dumpsys SurfaceFlinger --list | grep -F "$PKG" | grep -i "SurfaceView" | head -1)"
[ -z "$LAYER" ] && LAYER="$(sh dumpsys SurfaceFlinger --list | grep -F "$PKG" | head -1)"

CSV="$OUT/monitor.csv"
echo "t_s,epoch,bateria_c,bateria_pct,estado_termico,zona_max_c,pss_total_mib,native_heap_mib,graphics_mib,cpu_khz,gpu_freq,cuadros_sf,huecos_mayores_50ms,jank_gfxinfo" > "$CSV"

PERF_PID=""
if [ "$PERFETTO" = "1" ]; then
  CFG="$(dirname "$0")/perfetto.cfg"
  if [ -f "$CFG" ]; then
    echo "Perfetto: iniciando traza (se baja al final)…"
    "${ADB[@]}" shell "perfetto -c - --txt -o /data/misc/perfetto-traces/ev_bench.pftrace" < "$CFG" > "$OUT/crudo/perfetto.log" 2>&1 &
    PERF_PID=$!
  else
    echo "AVISO: no encuentro $CFG; sigo sin Perfetto."
  fi
fi

START=$(date +%s)
summary() {
  echo "Resumen de $CSV" > "$OUT/resumen.txt"
  awk -F, 'NR>1 { n++; if ($3!="NA" && $3>tm) tm=$3; if ($6!="NA" && $6>zm) zm=$6; if ($7!="NA" && $7>pm) pm=$7; if ($5!="NA" && $5>em) em=$5; if ($13!="NA") h+=$13 }
    END { printf "muestras: %d\ntemperatura de batería máxima: %s °C\ntemperatura de zona máxima: %s °C\nPSS máximo: %s MiB\nestado térmico máximo: %s\nhuecos > 50 ms (suma de muestras): %s\n", n, tm, zm, pm, em, h }' "$CSV" >> "$OUT/resumen.txt"
  echo "NA = no se pudo leer en este teléfono (ver docs/BENCHMARK.md)." >> "$OUT/resumen.txt"
  sh dumpsys thermalservice > "$OUT/crudo/thermalservice_final.txt"
  sh dumpsys meminfo "$PKG" > "$OUT/crudo/meminfo_final.txt"
  if [ -n "$PERF_PID" ]; then
    kill -INT "$PERF_PID" 2>/dev/null; wait "$PERF_PID" 2>/dev/null
    "${ADB[@]}" pull /data/misc/perfetto-traces/ev_bench.pftrace "$OUT/ev_bench.pftrace" >/dev/null 2>&1 && echo "traza: $OUT/ev_bench.pftrace (abrila en ui.perfetto.dev)"
  fi
  cat "$OUT/resumen.txt"
}
trap 'echo; echo "Interrumpido: cerrando…"; summary; exit 0' INT TERM

echo "Registrando cada ${INTERVAL}s en $CSV (Ctrl+C para terminar)…"
while true; do
  NOW=$(date +%s)
  T=$((NOW - START))
  BAT="$(sh dumpsys battery)"
  BTEMP="$(echo "$BAT" | awk '/^ *temperature:/ {printf "%.1f", $2/10}')"; BTEMP="${BTEMP:-NA}"
  BPCT="$(echo "$BAT" | awk '/^ *level:/ {print $2}')"; BPCT="${BPCT:-NA}"
  TH="$(sh dumpsys thermalservice | awk -F'[: =]+' 'tolower($0) ~ /thermal status|mstatus/ { for (i=1;i<=NF;i++) if ($i ~ /^[0-9]+$/) { print $i; exit } }')"; TH="${TH:-NA}"
  MEM="$(sh dumpsys meminfo "$PKG")"
  PSS="$(echo "$MEM" | awk '/TOTAL PSS:/ {printf "%.1f", $3/1024; exit} /^ *TOTAL +[0-9]/ {printf "%.1f", $2/1024; exit}')"; PSS="${PSS:-NA}"
  NAT="$(echo "$MEM" | awk '/Native Heap:/ && $3 ~ /^[0-9]+$/ {printf "%.1f", $3/1024; exit}')"; NAT="${NAT:-NA}"
  GFX="$(echo "$MEM" | awk '/^ *Graphics:/ && $2 ~ /^[0-9]+$/ {printf "%.1f", $2/1024; exit}')"; GFX="${GFX:-NA}"
  PROBE="$("${ADB[@]}" shell "$DEVICE_PROBE" 2>/dev/null | tr -d '\r')"
  CPU="$(echo "$PROBE" | sed -n 's/^CPU=//p')"; CPU="${CPU:-NA}"
  GPU="$(echo "$PROBE" | sed -n 's/^GPU=//p')"; GPU="${GPU:-NA}"
  ZMAX="$(echo "$PROBE" | sed -n 's/^ZONAS=//p' | tr ' ' '\n' | awk 'NF { v=$1; if (v>1000) v=v/1000; if (v>m) m=v } END { if (m>0) printf "%.1f", m }')"; ZMAX="${ZMAX:-NA}"
  FRAMES="NA"; GAPS="NA"
  if [ -n "$LAYER" ]; then
    LAT="$(sh dumpsys SurfaceFlinger --latency "\"$LAYER\"")"
    FRAMES="$(echo "$LAT" | awk 'NR>1 && $2>0 && $2<9e18 {n++} END {print n+0}')"
    GAPS="$(echo "$LAT" | awk 'NR>1 && $2>0 && $2<9e18 { if (p>0 && ($2-p)>50e6) g++; p=$2 } END {print g+0}')"
  fi
  JANK="$(sh dumpsys gfxinfo "$PKG" | awk '/Janky frames:/ {print $3; exit}')"; JANK="${JANK:-NA}"
  echo "$T,$NOW,$BTEMP,$BPCT,$TH,$ZMAX,$PSS,$NAT,$GFX,\"$CPU\",\"$GPU\",$FRAMES,$GAPS,$JANK" >> "$CSV"
  printf '\r t=%4ds  bat=%s°C  zona=%s°C  estado=%s  PSS=%s MiB  ' "$T" "$BTEMP" "$ZMAX" "$TH" "$PSS"
  if [ "$DURATION" -gt 0 ] && [ "$T" -ge "$DURATION" ]; then break; fi
  sleep "$INTERVAL"
done
echo
summary
