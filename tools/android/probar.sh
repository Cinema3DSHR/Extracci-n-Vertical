#!/usr/bin/env bash
# (android_viejo.yml) Prende el teléfono virtual, instala srv/prueba.apk, sirve los paquetes de srv/, abre el juego, baja todo, entra a una partida al azar y saca fotos en fotos/.
set -u
SDK=$ANDROID_SDK_ROOT; ADB=$SDK/platform-tools/adb; PKG=com.webmaletin.extraccionvertical
mkdir -p fotos
(cd srv && python3 -m http.server 8000 >/dev/null 2>&1) &
$SDK/emulator/emulator -avd viejo -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -feature GLESDynamicVersion -memory "$1" > fotos/emulador.txt 2>&1 &
timeout 300 $ADB wait-for-device
for i in $(seq 100); do [ "$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done
echo "Android $($ADB shell getprop ro.build.version.release | tr -d '\r') · API $($ADB shell getprop ro.build.version.sdk | tr -d '\r') · $($ADB shell getprop ro.product.cpu.abilist | tr -d '\r') · memoria $1"
$ADB shell input keyevent 82; $ADB shell settings put system screen_off_timeout 3600000
$ADB logcat -c
$ADB install srv/prueba.apk 2>&1 | tail -2 | tee fotos/instalar.txt
grep -q Success fotos/instalar.txt || { echo "NO SE INSTALÓ"; exit 1; }
foto() { $ADB exec-out screencap -p > "fotos/$1.png" 2>/dev/null || { $ADB shell screencap -p /sdcard/f.png; $ADB pull /sdcard/f.png "fotos/$1.png" >/dev/null; }; }
vivo() { $ADB shell ps 2>/dev/null | grep -q $PKG || $ADB shell ps -A 2>/dev/null | grep -q $PKG; }
memo() { $ADB shell dumpsys meminfo $PKG 2>/dev/null | grep -E "TOTAL|Native Heap  |EGL|GL mtrack" | head -4 | tr -s ' ' | tr '\n' '|'; echo; }
$ADB shell am start -n $PKG/com.godot.game.GodotAppLauncher
sleep 25; foto 01_arranque
for i in $(seq 2 14); do
  vivo || { echo "SE CERRÓ antes del menú ($((i*15)) s)"; break; }
  sleep 15; foto "$(printf %02d $i)_carga"; memo
done
if vivo; then                                          # AL AZAR, en la portada (coordenadas de 1600×720 llevadas a 1280×720 con el mismo recorte)
  $ADB shell input tap 319 330; sleep 5; foto 20_azar
  for i in $(seq 21 32); do sleep 15; foto "${i}_partida"; vivo || { echo "SE CERRÓ en la partida"; break; }; memo; done
fi
vivo && echo "SIGUE ABIERTO AL TERMINAR"
$ADB logcat -d -v time > fotos/logcat.txt
grep -E "godot|DEBUG   |AndroidRuntime|FATAL|linker|dlopen" fotos/logcat.txt | grep -viE "chatty" | cut -c1-230 | head -90
