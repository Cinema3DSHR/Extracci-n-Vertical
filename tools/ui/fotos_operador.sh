#!/usr/bin/env bash
# De las fotos de tests/operador_fotos.tscn (1280×720) a las del juego: recorte, un toque de contraste y 480×270 en systems/ui/fotos/op_<id>.webp.
#   tools/ui/fotos_operador.sh <carpeta con las .png>        (op_<id>: el id de la especialidad; las habilidades llevan h_ adelante)
set -e
cd "$(dirname "$0")/../.."
D=$1
# id de salida | foto | recorte ancho×alto+x+y (16:9) | luz (1 = como salió)
while IFS='|' read -r sale foto corte luz; do
	[ -f "$D/$foto.png" ] || { echo "falta $foto"; continue; }
	convert "$D/$foto.png" -crop "$corte" +repage -resize 480x270! -gamma ${luz:-1} -unsharp 0x0.7 -sigmoidal-contrast 3x46% -quality 80 -define webp:method=6 "systems/ui/fotos/op_$sale.webp"
done <<L
radar|radar|1000x563+140+90
trampero|trampero_0|720x405+280+250
escucha|escucha|1100x619+90+100
veloz|veloz|1240x698+20+16
carga|carga|1000x563+230+90
medico|medico|620x349+320+150
tirador|tirador|1100x619+150+90
fantasma|fantasma|1000x563+190+10|1.2
h_mira|mira|720x405+280+250|1.35
h_punteria|punteria|560x315+350+200
h_control|control|840x473+400+247
h_frio|frio|1100x619+100+90|1.35
h_recarga|recarga|1100x619+180+100
h_cambio|cambio|1000x563+200+100
h_hombro|hombro|900x506+260+130
h_manos|manos|1100x619+180+100
h_paso_mira|paso_mira|900x506+240+110
h_agachado|agachado|1100x619+140+40
h_fondo|fondo|860x484+290+120|1.45
h_carga|carga_h|1000x563+230+100
h_oido|oido|1000x563+230+140
h_sigilo|sigilo|1100x619+60+100
h_perfil|perfil|1100x619+140+40
h_aguante|aguante|1000x563+150+20
L
