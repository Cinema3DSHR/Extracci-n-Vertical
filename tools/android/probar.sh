#!/usr/bin/env bash
# (android_viejo.yml) Prende el teléfono virtual, instala srv/prueba.apk, sirve los paquetes de srv/, abre el juego, baja todo, entra a una partida al azar y saca fotos en fotos/.
set -u
SDK=$ANDROID_SDK_ROOT; ADB=$SDK/platform-tools/adb; PKG=com.webmaletin.extraccionvertical
mkdir -p fotos; pulseaudio --start --exit-idle-time=-1 >/dev/null 2>&1; pactl load-module module-null-sink >/dev/null 2>&1      # con parlante de mentira: sin ninguno, el sonido de Android 6 se cae solo
(cd srv && exec python3 -m http.server 8000) > fotos/servidor.txt 2>&1 &
GPU=${2:-swangle_indirect}; SONIDO=${3:-normal}; X=""; [ $GPU = host ] && X="xvfb-run -a -s '-screen 0 1280x800x24'"      # host: la placa la hace Mesa por software (SwiftShader 4 no acepta los sombreadores de Godot)
eval $X $SDK/emulator/emulator -avd viejo -no-window -audio pa -no-boot-anim -no-snapshot -gpu $GPU -feature GLESDynamicVersion -memory "$1" > fotos/emulador.txt 2>&1 &
timeout 300 $ADB wait-for-device
for i in $(seq 100); do [ "$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done
echo "Android $($ADB shell getprop ro.build.version.release | tr -d '\r') · API $($ADB shell getprop ro.build.version.sdk | tr -d '\r') · $($ADB shell getprop ro.product.cpu.abilist | tr -d '\r') · memoria $1 · placa $GPU · sonido $SONIDO"
$ADB shell input keyevent 82; $ADB shell settings put system screen_off_timeout 3600000
sistema() { { $ADB shell ps 2>/dev/null; $ADB shell ps -A 2>/dev/null; } | tr -d '\r' | awk '$NF=="system_server" {print $2; exit}'; }
for i in $(seq 6); do a=$(sistema); sleep 25; [ -n "$a" ] && [ "$a" = "$(sistema)" ] && break; echo "el Android se reinició solo antes de instalar nada"; done      # recién creado, el teléfono virtual suele reiniciarse una vez
$ADB logcat -G 16M; $ADB logcat -c                      # (con el tamaño de fábrica, a los dos minutos ya no quedaba nada de lo que dijo el juego)
$ADB install srv/prueba.apk 2>&1 | tail -2 | tee fotos/instalar.txt
grep -q Success fotos/instalar.txt || { echo "NO SE INSTALÓ"; exit 1; }
foto() { $ADB exec-out screencap -p > "fotos/$1.png" 2>/dev/null || { $ADB shell screencap -p /sdcard/f.png; $ADB pull /sdcard/f.png "fotos/$1.png" >/dev/null; }; }
vivo() { $ADB shell ps 2>/dev/null | grep -q $PKG || $ADB shell ps -A 2>/dev/null | grep -q $PKG; }
memo() { $ADB shell dumpsys meminfo $PKG 2>/dev/null | grep -E "TOTAL|Native Heap  |EGL|GL mtrack" | head -4 | tr -s ' ' | tr '\n' '|'; echo; }
abrir() { SIS=$(sistema); if [ $SONIDO = mudo ]; then $ADB shell am start -n $PKG/com.godot.game.GodotAppLauncher --esa command_line_params --audio-driver,Dummy; else $ADB shell am start -n $PKG/com.godot.game.GodotAppLauncher; fi; }
abrir
sleep 25; foto 01_arranque
for i in $(seq 2 14); do
  if ! vivo; then
    if [ "$(sistema)" != "$SIS" ] && [ $i -lt 9 ]; then echo "se reinició el Android entero ($((i*15)) s): lo abro otra vez"; sleep 40; $ADB shell input keyevent 82; abrir; sleep 10; else echo "SE CERRÓ antes del menú ($((i*15)) s)"; break; fi
  fi
  sleep 15; foto "$(printf %02d $i)_carga"; memo
done
if vivo; then                                          # AL AZAR, en la portada (coordenadas de 1600×720 llevadas a 1280×720 con el mismo recorte)
  $ADB shell input tap 398 327; sleep 5; foto 20_azar
  for i in $(seq 21 32); do sleep 15; foto "${i}_partida"; vivo || { echo "SE CERRÓ en la partida"; break; }; memo; done
fi
vivo && echo "SIGUE ABIERTO AL TERMINAR"
$ADB logcat -d -v time > fotos/logcat.txt
P=$(grep -oE "Start proc [0-9]+:$PKG" fotos/logcat.txt | grep -oE "[0-9]+" | paste -sd"|")      # lo que dijo el juego (todas sus vidas) y lo del sistema que lo toca
grep -E "\( *(${P:-0})\):|/(godot|antiguos) *\(|system_server|SYSTEM PROCESS|FATAL|has died|lowmemory|Force finishing|WIN DEATH|libc  |Abort message" fotos/logcat.txt | grep -vE "FastMixer|oom_score_adj|chatty|DEBUG +\(|OpenGLRenderer|zygote" | cut -c1-260 > fotos/juego.txt; (head -70 fotos/juego.txt; echo "  …"; tail -70 fotos/juego.txt) | awk '!v[$0]++'
grep -A14 -E "DEBUG .*name: .*extraccion|DEBUG .*>>> com.webmaletin" fotos/logcat.txt | cut -c1-200 | head -40
echo "== paquetes servidos"; grep -oE '"GET [^ ]+ [^"]*" [0-9]+' fotos/servidor.txt | sort | uniq -c | head -40; grep -iE "error|opengl|gles" fotos/emulador.txt | cut -c1-200 | head -8
# las fotos, chiquitas, también en el registro (desde donde se programa no se pueden bajar los adjuntos): cada línea FOTO nombre base64
pip install -q pillow >/dev/null 2>&1; python3 - <<'P'
import base64, glob, io
from PIL import Image
antes = None
for f in sorted(glob.glob("fotos/*.png")):
    try: im = Image.open(f).convert("RGB")
    except Exception as e: print("sin foto", f, e); continue
    im.thumbnail((560, 560)); b = io.BytesIO(); im.save(b, "JPEG", quality=45); q = b.getvalue()
    if q != antes: print("FOTO", f[6:-4], base64.b64encode(q).decode())
    antes = q
P
