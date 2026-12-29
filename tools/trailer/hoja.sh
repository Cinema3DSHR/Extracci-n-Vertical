#!/bin/bash
# hoja.sh salida toma:desde:hasta …  (3 cuadros por segundo, con el tiempo)
o=$1; shift; rm -f hh_*.jpg; n=0
for x in "$@"; do IFS=: read t a b <<< "$x"; ffmpeg -v error -ss $a -t $(python3 -c "print($b-$a)") -i $t.avi -vf "fps=2.5,scale=320:-1,drawtext=text='$t %{eif\:(t+$a)*10\:d}':fontcolor=yellow:fontsize=26:x=6:y=6" -q:v 3 hh_$(printf %02d $n)_%03d.jpg; n=$((n+1)); done
montage hh_*.jpg -tile 8x -geometry +2+2 $o 2>/dev/null || python3 - $o <<'P'
import glob,sys
from PIL import Image
L=sorted(glob.glob('hh_*.jpg')); r=(len(L)+7)//8; I=Image.new('RGB',(8*322,r*182))
for i,f in enumerate(L): I.paste(Image.open(f),((i%8)*322,(i//8)*182))
I.save(sys.argv[1],quality=80)
P
rm -f hh_*.jpg
