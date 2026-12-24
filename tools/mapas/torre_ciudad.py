"""Lo que se ve por las ventanas de la torre: la ciudad de noche en UNA panorámica (sólo foto). Tapa todo el exterior con un dibujo y un triángulo por gajo.
python3 torre_ciudad.py → assets/mapas/nf_ciudad/mapa.json   (orden de horneado: "fotos:4096"). «baja» = pisos 1–9; «alta» = pisos 10 en adelante."""
import math
from torre_kit import *
from kit import RAIZ
M = Modulo("ciudad", "Nightfall: ciudad", [-600, -600, 1200, 1200], "foto", 21, "ciudad"); r = M.rnd
M.piso(-600, -600, 600, 600, 0, "asfalto_mojado", "Calle", 0.2)
FA = ("fachada_b", "fachada_c")
puestos = []
def libre(x, z, s): return all(math.hypot(x - a, z - b) > (s + t) * 0.62 for a, b, t in puestos)
n = 0
for (r0, r1, cant, h0, h1, p) in ((58, 82, 13, 14, 46, 0.24), (95, 150, 24, 24, 88, 0.20), (165, 250, 34, 30, 130, 0.16), (270, 420, 46, 40, 170, 0.12)):
    k = t = 0
    while k < cant and t < 900:
        t += 1; a = r.uniform(0, 2 * math.pi); d = r.uniform(r0, r1); w = r.uniform(22, 38) * (1 if d < 160 else 1.35); x, z = math.cos(a) * d, math.sin(a) * d
        if not libre(x, z, w): continue
        puestos.append((x, z, w)); h = r.uniform(h0, h1); n0 = len(M.partes); Z.edificio(M, x, z, 0, w, h, w * r.uniform(0.7, 1.0), FA[k % 2], r, None, p * r.uniform(0.7, 1.3)); k += 1
        if h > 90: M.P("sph", x, z, h + 3.0, 1.4, 1.4, 1.4, "neon_rojo", False, 0, "ciudad"); M.seg([x, h, z], [x, h + 3, z], 0.3, "metal_negro", "ciudad")
        n += 1
        for q in M.partes[n0:]:                                   # de lejos, las ventanas apagadas no se distinguen de la pared
            for kv in ("v", "verts", "V"):
                if kv in q: q[kv] = [[round(c, 2) for c in v] for v in q[kv]]
        if d > 95: M.partes[n0:] = [q for q in M.partes[n0:] if q.get("m") != "ventana_apagada"]
# avenidas con faroles: una cuadrícula de puntos cálidos, sin luces de verdad salvo las de la cuadra propia
for i in range(-7, 8):
    for j in range(-26, 27):
        for (x, z) in ((i * 46 + 23, j * 13), (j * 13, i * 46 + 23)):
            if 40 < math.hypot(x, z) < 330 and all(abs(x - a) > t * 0.56 or abs(z - b) > t * 0.56 for a, b, t in puestos): M.P("sph", x, z, 7.6, 0.55, 0.5, 0.55, "farol_on", False, 0, "farola")
for k in range(16): a = k / 16 * 2 * math.pi; M.luz("spot", math.cos(a) * 46, math.sin(a) * 46, 9.0, 1500, [1.0, 0.66, 0.34], 30, cono=130, a=[math.cos(a) * 46, 0, math.sin(a) * 46])
for k in range(8): a = (k + 0.5) / 8 * 2 * math.pi; M.luz("spot", math.cos(a) * 230, math.sin(a) * 230, 200, 260000, [0.42, 0.56, 1.0], 500, cono=70, a=[math.cos(a) * 60, 30, math.sin(a) * 60])
M.portales = []; M.equipo("A", 0, 0, [(0, 20)]); M.equipo("B", 0, 0, [(0, 24)])
for (nombre, y) in (("baja", 15.0), ("alta", 74.0)): M.foto(nombre, [0.0, y, 0.0], [0.0, y, -10.0], 16, niebla=0.0011, prop=0.25); M.fotos[-1]["pano"] = 45
M.zf = [{"id": "z00", "rect": [-1, -1, 1, 1], "y0": 0, "y1": 1, "y": 0, "ppm": 1, "n": "-"}]
M.cerrar(apagada=0, cielo=None, ambiente_color=[0.012, 0.018, 0.038], relleno=0.0, expo=0.7, luz_k=1.0); print(n, "edificios")
import shutil, os                                                 # no es del juego: el dato vive sólo en el repositorio de render
o = os.path.join(RAIZ, "assets", "mapas", "nf_ciudad"); shutil.copyfile(os.path.join(o, "mapa.json"), "/home/user/Cinema3DSHR/prerender/mapas/datos/nf_ciudad.json"); shutil.rmtree(o)
