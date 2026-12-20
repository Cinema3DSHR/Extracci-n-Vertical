#!/usr/bin/env python3
"""Mete en el juego los personajes retopologizados y texturizados en Cinema3DSHR (Release personajes-tex-vN: un <id>.tar
por personaje con <id>_real.glb, <id>_color/normal/orm.png y <id>_guante_color/normal/orm.png).

Uso: python3 tools/character_skin/importar_texturas.py <carpeta con los .tar o con subcarpetas/archivos sueltos> [id ...]

1. TEXTURAS LIVIANAS (comprimidas para la placa: ETC2 en Android, 4 bits por píxel, con mipmaps), en assets/characters_tex/:
     cuerpo: color 1024 · normales 512        guante: color 512 · normales 512
   El ORM no se usa: la oclusión ya viene multiplicada en el color y la rugosidad es casi constante (tela/goma → brillo fijo).
   Las de 2048 del horneado quedan en la Release (para una futura pantalla de selección de personaje).
2. MALLA: tools/character_skin/textura_real.gd reemplaza assets/lined/characters/<id>.scn con el esqueleto y la piel de siempre,
   la malla nueva (cuerpo + guante, 2 superficies), versiones livianas para la distancia (LOD) y el shader personaje_textura.
"""
import os, shutil, subprocess, sys, tarfile, tempfile
from PIL import Image

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(RAIZ, "assets", "characters_tex")
sys.path.insert(0, os.path.join(RAIZ, "tools", "weapon_skin"))
from importar_texturas import IMPORT  # noqa: E402  (mismo .import que las armas: VRAM comprimida + mipmaps)

LADOS = {"color": 1024, "normal": 512, "guante_color": 512, "guante_normal": 512}

def main():
    src = os.path.abspath(sys.argv[1])
    pedidos = sys.argv[2:]
    trabajo = tempfile.mkdtemp(prefix="pj_")
    for raiz, _, archivos in os.walk(src):
        for f in archivos:
            p = os.path.join(raiz, f)
            if f.endswith(".tar"):
                with tarfile.open(p) as t:
                    for m in t.getmembers():
                        if m.isfile() and ".." not in m.name:
                            m.name = os.path.basename(m.name)
                            t.extract(m, trabajo)
            elif f.endswith((".png", ".glb")):
                shutil.copy(p, trabajo)
    ids = sorted(f[:-len("_real.glb")] for f in os.listdir(trabajo) if f.endswith("_real.glb"))
    if pedidos:
        ids = [i for i in ids if i in pedidos]
    os.makedirs(TEX, exist_ok=True)
    for i in ids:
        for p, lado in LADOS.items():
            im = Image.open(os.path.join(trabajo, "%s_%s.png" % (i, p))).convert("RGB").resize((lado, lado), Image.LANCZOS)
            dst = os.path.join(TEX, "%s_%s.webp" % (i, p))
            im.save(dst, quality=95 if p.endswith("color") else 92)
            if not os.path.exists(dst + ".import"):
                open(dst + ".import", "w").write(IMPORT.format(nm=2 if p.endswith("normal") else 0))
        print("texturas", i)
    subprocess.run(["godot", "--headless", "--path", RAIZ, "--import"], check=False,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    for i in ids:
        subprocess.run(["godot", "--headless", "--path", RAIZ, "--script", "tools/character_skin/textura_real.gd", "--",
                        i, os.path.join(trabajo, "%s_real.glb" % i)], check=True)
    shutil.rmtree(trabajo, ignore_errors=True)

if __name__ == "__main__":
    main()
