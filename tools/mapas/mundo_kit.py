"""Base de los SECTORES nuevos de MERIDIANO. El plano (tools/mundo/plano.py) manda: medidas, por dónde se pasa y con qué hoja. Un sector dibuja sus paredes medio metro
hacia adentro de su rectángulo y un umbral hasta el borde; el vecino hace lo mismo y los dos se tocan justo en el portal. La hoja la pone el primero de los dos del plano."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mundo"))
import plano
from torre_kit import *
RET = 0.5                                    # retiro de la pared respecto del borde
HOJA = {"cortafuego": "metal", "metal": "metal", "madera": "madera", "vidriada": "vidriada", "vidrio": "vidriada", "blindada": "blindada"}
def sector(id, semilla, tema="", tipo="sector", mas=(0, 0, 0, 0)):
    """Módulo m_<id> con el tamaño del plano; mas = lo que se sale del edificio (oeste, norte, este, sur)."""
    s = plano.sector(id); w, d = s["rect"][2], s["rect"][3]; M = Modulo("m_" + id, s["nombre"], [-w / 2 - mas[0] - 0.6, -d / 2 - mas[1] - 0.6, w + mas[0] + mas[2] + 1.2, d + mas[1] + mas[3] + 1.2], tipo, semilla, tema); M.sid, M.W, M.D = id, w, d; return M
def pasos(M, y=0): return [h for h in plano.huecos(M.sid) if abs(h["y"] - y) < 0.1 and h["hoja"] != "abierto"]
def abrir(M, y=0):
    """Los huecos de las paredes de afuera (antes de P.armar)."""
    due = {(a, b) for a, b, *_ in plano.PASOS}
    for h in pasos(M, y):
        v = h["eje"] == "v"; lin = (M.W if v else M.D) / 2 - RET; s = 1 if (h["x"] if v else h["z"]) > 0 else -1; x, z = (s * lin, h["z"]) if v else (h["x"], s * lin)
        if h["hoja"] in HOJA and (M.sid, h["con"]) in due: M.pv(x, z, h["w"], HOJA[h["hoja"]], alto=h["h"], hojas=2 if h["w"] > 1.5 else 1)
        else: M.paso(x, z, h["w"], h["h"])
def umbrales(M, piso="hormigon_piso", muro="hormigon", y=0):
    """Piso, jambas y dintel del medio metro hasta el borde, la persiana enrollada y el portal."""
    for h in pasos(M, y):
        v = h["eje"] == "v"; W = (M.W if v else M.D) / 2; s = 1 if (h["x"] if v else h["z"]) > 0 else -1; u, w, al = (h["z"] if v else h["x"]), h["w"], h["h"]; a, b = W - RET + 0.1, W; m = (a + b) / 2 * s; L = b - a
        def cj(du, y0, hh, an, fo, c, mm, tag="pared", solid=False): x, z = (c, u + du) if v else (u + du, c); M.caja(x, z, y + y0, fo if v else an, hh, an if v else fo, mm, solid, 0, tag)
        r = [min(s * (W - RET), s * b), u - w / 2, max(s * (W - RET), s * b), u + w / 2]; r = r if v else [r[1], r[0], r[3], r[2]]
        M.piso(*r, y, piso, "Umbral", 0.2); e = sorted((s * b, s * (b + 0.15))); M.piso(*((e[0], r[1], e[1], r[3]) if v else (r[0], e[0], r[2], e[1])), y, piso, "Umbral", 0.1, visible=False); M.enganches.append({"rect": [r[0] - 0.3, r[1] - 0.3, r[2] + 0.3, r[3] + 0.3], "y": y})
        for q in (-1, 1): cj(q * (w / 2 + 0.1), 0, al + 0.1, 0.2, L, m, muro, solid=True)
        cj(0, al, 0.1, w, L, m, muro)
        if h["hoja"] == "persiana":                             # enrollada arriba, con sus guías
            c = s * (W - RET - 0.1); cj(0, al - 0.04, 0.34, w + 0.3, 0.32, c - s * 0.17, "chapa_gris", "persiana"); cj(0, al - 0.1, 0.1, w, 0.05, c - s * 0.05, "acero_cepillado", "persiana")
            for q in (-1, 1): cj(q * (w / 2 + 0.05), 0, al, 0.1, 0.07, c - s * 0.035, "acero_estructura", "persiana")
        M.portales.append((s * b, y, u) if v else (u, y, s * b))
def boca_caja(M, x, z, sur=True, w=1.4):
    """Puerta a una caja de escalera que es de OTRO sector: del lado de allá sólo hay un pedacito de piso que no se ve (el de verdad es del dueño de la escalera)."""
    k = 1 if sur else -1; a, b = sorted((z, z + k * 0.8)); M.piso(x - w / 2, a, x + w / 2, b, 0, "hormigon_piso", "Umbral", 0.1, visible=False); M.enganches.append({"rect": [x - w / 2 - 0.3, a - 0.2, x + w / 2 + 0.3, b + 0.4], "y": 0}); M.portales.append((x, 0, z))
def lado_abierto(M, s, z0, z1, y, zs):
    """Costado sin pared (s = ±1): el piso sigue en el vecino. zs = por dónde se enlazan los dos."""
    X = s * M.W / 2; a, b = sorted((X, X + s * 0.15)); M.piso(a, z0, b, z1, y, "hormigon_piso", "Umbral", 0.1, visible=False); M.enganches.append({"rect": [min(X - s * 0.3, X + s * 0.4), z0 - 0.2, max(X - s * 0.3, X + s * 0.4), z1 + 0.2], "y": y}); [M.portales.append((X, y, z)) for z in zs]
def rep2(M, r, y, nx=1, nz=1, y0=None, y1=None):
    """Zonas de horneado de una habitación de otra altura."""
    for i in range(nx):
        for j in range(nz): M.zona_(r.n + ("" if nx * nz == 1 else " %d" % (i * nz + j + 1)), r.x0 + (r.x1 - r.x0) * i / nx, r.z0 + (r.z1 - r.z0) * j / nz, r.x0 + (r.x1 - r.x0) * (i + 1) / nx, r.z0 + (r.z1 - r.z0) * (j + 1) / nz, y - 0.42 if y0 is None else y0, y + 3.35 if y1 is None else y1); M.zf[-1]["y"] = y
