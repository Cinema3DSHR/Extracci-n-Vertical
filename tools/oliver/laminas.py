#!/usr/bin/env python3
"""Junta en láminas las imágenes de Oliver y su equipo (Operación Nexus, NIGHTFALL LAB) y arma la tabla de colores.
   python3 tools/oliver/laminas.py <recursos de nightfall_lab> <telas del juego de Nexus>
Deja assets/equipo/oliver/{dibujo,relieve,telas}.webp (Texture2DArray de 8 × 4, 8 × 4 y 6 × 3) y colores.json (la tabla: la lee traer.gd)."""
import json, os, sys
import numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
R, NX = sys.argv[1], sys.argv[2]
AQUI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/equipo")
SAL = AQUI + "/oliver"
LAM = ["ch_basico", "ch_asalto", "ch_sombra", "ch_muralla", "ci_basico", "ci_asalto", "ci_liviano", "ca_basico", "ca_casco", "ca_selva", "ca_patrulla", "ca_monte",
       "chicas", "pistolas", "bolsas_a", "bolsas_b", "ingles", "balaclavas", "espalda", "CUERPO", "MANOS", "CAMISA", "mochilas_a", "mochilas_b",
       "", "",                                      # 24 y 25: la botica y lo puesto (usan otra lámina: oliver.gdshader); en la hoja no ocupan lugar
       "mochilas_c", "mochilas_d", "mochilas_e", "ca_vigia", "ca_mandibula", "ca_fortaleza", "ca_obsidiana", "cu_cuello"]
FOTOS = {"CUERPO": ("operador/operador_color.jpg", "operador/operador_normal.png"), "MANOS": ("operador/manos_color.png", "operador/manos_normal.png"), "CAMISA": ("equipo/camisa_color.png", "equipo/camisa_relieve.png")}

def hoja(k, lado):
    h = Image.new("RGB", (8 * lado, 4 * lado), (128, 128, 255) if k else (0, 128, 0))
    for i, n in enumerate(l for l in LAM if l):
        f = os.path.join(R, FOTOS[n][k]) if n in FOTOS else os.path.join(R, "equipo", n + ["_dibujo.png", "_relieve.png"][k])
        if not os.path.exists(f):
            f = os.path.join(os.path.dirname(os.path.abspath(__file__)), "mochilas", n + ["_dibujo.png", "_relieve.png"][k])
        if os.path.exists(f):
            h.paste(Image.open(f).convert("RGB").resize((lado, lado), Image.LANCZOS), (i % 8 * lado, i // 8 * lado))
    return h

hoja(0, 1024).save(SAL + "/dibujo.webp", lossless=True, method=4)
hoja(1, 512).save(SAL + "/relieve.webp", lossless=True, method=4)
# las telas del juego, y las dos de Nexus que no teníamos
TEL = ["bosque", "desierto", "urbano", "digital", "multi", "tigre", "nightfall", "berlin", "vertice", "astilla", "asfalto", "nogal", "sombra", "arena_digital", "artico", "niebla", "penumbra", "escama"]
h = Image.new("RGB", (6 * 512, 3 * 512))
for i, n in enumerate(TEL):
    f = AQUI + "/camo_%s.webp" % n
    if not os.path.exists(f):
        f = NX + "/camo_%s.webp" % n
    h.paste(Image.open(f).convert("RGB").resize((512, 512)), (i % 6 * 512, i // 6 * 512))
h.save(SAL + "/telas.webp", quality=92, method=6)
# colores: los lisos, como vienen; los camuflados toman las partes duras del que más se les parece
T = json.load(open(R + "/equipo/equipo.json"))["tabla"]
COMO = {"bosque": "bosque", "digital": "bosque", "multi": "bosque", "tigre": "tigre", "desierto": "arena_digital", "arena_digital": "arena_digital", "artico": "artico", "nogal": "coyote"}
COL = [["grafito", "grafito", -1], ["negro", "negro", -1], ["coyote", "coyote", -1], ["oliva", "oliva", -1]] + [[n, COMO.get(n, "negro" if n in ("nightfall", "sombra", "penumbra") else "urbano"), i] for i, n in enumerate(TEL)]
con_tela = [k for k, v in enumerate(T["urbano"]) if v[0] < -.5]          # las filas que son tela en cualquier camuflado
filas = []
for n, de, lam in COL:
    t = [list(v) for v in T[de]]
    if lam >= 0:
        for k in con_tela:
            t[k] = [-(lam + 1.0), T["urbano"][k][1], T["urbano"][k][2], T["urbano"][k][3]]
    for q in ([.70, .55, .05], [.60, .20, .02], [.03, .16, .50], [.17, .18, .20]):      # filas 44 a 47: los vidrios de los lentes de color (amarillo, ámbar, azul, ahumado)
        t += [[*q, .08], [min(v * 1.8, 1.4) for v in q] + [0.0]]
    filas.append(t)
json.dump({"laminas": LAM, "colores": [c[0] for c in COL], "telas": TEL, "tabla": filas}, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "colores.json"), "w"))
print("filas con tela", con_tela, "de", len(T["urbano"]), "·", [(f, os.path.getsize(SAL + "/" + f) // 1024) for f in sorted(os.listdir(SAL)) if f.endswith("webp")])
