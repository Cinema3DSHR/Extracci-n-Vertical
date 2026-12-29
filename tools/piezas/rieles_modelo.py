"""HERRAJES DE LOS RIELES (dueño 29/12/2026): se hacen con números, sin Blender ni horneado, cortando el riel que ya está horneado (assets/equipo/o_riel_sup).
  o_tramo   4 cm de riel para atornillar a un costado, abajo o arriba de una mira. y = 0 la base, y = 9,6 mm la cara de arriba
  o_mont45  la placa que muerde el riel de arriba y saca otro a 45° a la derecha (a la izquierda se usa en espejo). y = 0 es la cara del riel del arma. Medidas: las del LINCE de Black Veil
  python3 tools/piezas/rieles_modelo.py          → assets/piezas/o_tramo* y o_mont45*   (después, godot --headless --import)"""
import json, os, struct
import numpy as np
from PIL import Image
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets"); L2 = .020; ALTO = .0096
b = open(R + "/equipo/o_riel_sup.glb", "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
def acc(i):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; t = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]
    return np.frombuffer(B, t, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
pr = j["meshes"][0]["primitives"][0]; V = np.hstack([acc(pr["attributes"][k]) for k in ("POSITION", "NORMAL", "TANGENT", "TEXCOORD_0")]).astype(float); I = acc(pr["indices"]).ravel().reshape(-1, 3)          # x y z · n n n · t t t w · u v
H0 = Image.open(R + "/equipo/o_riel_sup_c.webp").size[0]; H1 = H0 + 64                                                                    # la lámina: la del riel y abajo una franja lisa para la placa
def corta(P, s):          # lo que queda del polígono del lado de adentro de z·s < L2
    o = []
    for a, c in zip(P, P[1:] + P[:1]):
        da, dc = L2 - a[2] * s, L2 - c[2] * s
        if da >= 0: o.append(a)
        if da * dc < 0: q = a + (c - a) * (da / (da - dc)); q[9] = a[9]; o.append(q)
    return o
def casco(P):          # contorno de afuera, antihorario
    P = sorted(set(map(tuple, np.round(P, 4)))); r = []; x = lambda o, a, b: (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    for S in (P, P[::-1]):
        h = []
        for p in S:
            while len(h) > 1 and x(h[-2], h[-1], p) <= 1e-9: h.pop()
            h.append(p)
        r += h[:-1]
    return np.array(r)
LISO = (.5, (H0 + 32) / H1)
class Malla:
    def __init__(s): s.v = []; s.i = []
    def tri(s, P):
        k = len(s.v); s.v += list(P); s.i += [(k, k + i, k + i + 1) for i in range(1, len(P) - 1)]
    def cara(s, P, uv=None):          # polígono plano, en orden antihorario visto de afuera
        P = np.array(P, float); q = np.cross(P[1] - P[0], P[2] - P[0]); q /= np.linalg.norm(q); t = P[1] - P[0]; t /= np.linalg.norm(t); w = np.cross(q, t); D = np.stack([(P - P[0]) @ t, (P - P[0]) @ w], 1); D -= D.min(0); D /= max(D.max(), 1e-6)
        m = 28 / H0, 26 / H1; s.tri([np.r_[p, q, t, 1.0, LISO[0] + (d[0] - .5) * 2 * m[0], LISO[1] + (d[1] - .5) * 2 * m[1]] for p, d in zip(P, D)])
    def prisma(s, Q, z0, z1):          # contorno (x, y) antihorario visto desde +z, de z0 a z1
        s.cara([(x, y, z1) for x, y in Q]); s.cara([(x, y, z0) for x, y in Q[::-1]])
        for a, c in zip(Q, Q[1:] + Q[:1]): s.cara([(*a, z0), (*c, z0), (*c, z1), (*a, z1)])
    def cil(s, c, r, z0, z1, m=8): s.prisma([(c[0] + r * np.cos(k * 2 * np.pi / m), c[1] + r * np.sin(k * 2 * np.pi / m)) for k in range(m)], z0, z1)
    def tornillo(s, p, d, r, h, m=6):          # cabeza de tornillo: p en la cara, d hacia afuera
        p, d = np.array(p, float), np.array(d, float); d /= np.linalg.norm(d); a = np.array([0, 0, 1.0]); e = np.cross(a, d); C = [p + r * (np.cos(k * 2 * np.pi / m) * a + np.sin(k * 2 * np.pi / m) * e) for k in range(m)]; T = [c + d * h for c in C]
        if np.cross(C[1] - C[0], C[2] - C[0]) @ d < 0: C, T = C[::-1], T[::-1]
        s.cara(T); [s.cara([C[k], C[(k + 1) % m], T[(k + 1) % m], T[k]]) for k in range(m)]
    def guarda(s, nom):
        v = np.array(s.v); f = [v[:, :3], v[:, 3:6], v[:, 10:12], v[:, 6:10]]; f[1] = f[1] / np.linalg.norm(f[1], axis=1, keepdims=True); f[3][:, 3] = np.where(f[3][:, 3] < 0, -1, 1); i = np.array(s.i, "<u2").ravel()
        D = b"".join(x.astype("<f4").tobytes() for x in f) + i.tobytes(); D += b"\0" * (-len(D) % 4); o = 0; bv, ac = [], []
        for x, t in zip(f, ("VEC3", "VEC3", "VEC2", "VEC4")): bv.append({"buffer": 0, "byteOffset": o, "byteLength": x.size * 4, "target": 34962}); ac.append({"bufferView": len(ac), "componentType": 5126, "count": len(x), "type": t, **({"min": [float(q) for q in x.min(0)], "max": [float(q) for q in x.max(0)]} if not ac else {})}); o += x.size * 4
        bv.append({"buffer": 0, "byteOffset": o, "byteLength": i.size * 2, "target": 34963}); ac.append({"bufferView": 4, "componentType": 5123, "count": int(i.size), "type": "SCALAR"})
        J = json.dumps({"asset": {"version": "2.0", "generator": "rieles_modelo.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": nom}], "meshes": [{"name": nom, "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2, "TANGENT": 3}, "indices": 4}]}], "accessors": ac, "bufferViews": bv, "buffers": [{"byteLength": len(D)}]}).encode(); J += b" " * (-len(J) % 4)
        open(R + "/piezas/o_%s.glb" % nom, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(J) + len(D)) + struct.pack("<I4s", len(J), b"JSON") + J + struct.pack("<I4s", len(D), b"BIN\0") + D); print(nom, len(s.i), "triángulos ·", (v[:, :3].min(0) * 1000).round(1), (v[:, :3].max(0) * 1000).round(1))
        for q, col in (("c", None), ("n", None)) if nom == "mont45" else ():          # una sola lámina para los dos (equipo.gd › objeto)
            im = np.asarray(Image.open(R + "/equipo/o_riel_sup_%s.webp" % q).convert("RGB")).astype(float); y, x = np.mgrid[0:64, 0:H0]; borde = np.minimum(np.minimum(x - (H0 / 2 - 30), H0 / 2 + 30 - x), np.minimum(y - 4, 60 - y)); fr = np.zeros((64, H0, 3)); base = np.percentile(im[:, :, 0], 62) if q == "c" else 0
            if q == "c": fr[:] = (base * (1 + .55 * np.clip(1 - np.abs(borde - 2) / 2.2, 0, 1) - .12 * np.clip((9 - borde) / 9, 0, 1) * (borde > 4)) + np.random.default_rng(3).normal(0, 2.0, (64, H0)))[:, :, None]
            else: fr[:] = (128, 128, np.median(im[:, :, 2]))
            Image.fromarray(np.clip(np.vstack([im, fr]), 0, 255).astype("uint8")).save(R + "/piezas/o_%s_%s.webp" % (nom, q), quality=88, method=6)
def riel(m, M=np.eye(3), c=(0, 0, 0)):          # 4 cm del riel horneado, con sus dientes, y las dos puntas tapadas
    G = lambda q: np.r_[M @ q[:3] + c, M @ q[3:6], M @ q[6:9], q[9], q[10], q[11] * H0 / H1]
    puntas = {1: [], -1: []}
    for t in I:
        P = [V[k].copy() for k in t]
        for s in (1, -1): P = corta(P, s) if P else P
        if len(P) < 3: continue
        m.tri([G(q) for q in P])
        for s in (1, -1): puntas[s] += [q[:2] for q in P if abs(q[2] * s - L2) < 1e-6]
    for s in (1, -1):
        Q = casco(puntas[s]); m.cara([M @ np.r_[q, L2 * s] + c for q in (Q if s > 0 else Q[::-1])])
tr = Malla(); riel(tr); tr.guarda("tramo")
# la placa inclinada: base que abraza el riel, brazo macizo con dos vaciados y el riel de afuera a 45°
m = Malla(); w = np.array([1, 1]) / 2 ** .5; t = np.array([-1, 1]) / 2 ** .5; P = np.array([.0310, .0030]); A, D = P + t * .0098, P - t * .0098
Q = [(-.0128, -.0052), (-.0100, -.0068), (-.0090, -.0024), (-.0090, .0000), (.0090, .0000), (.0090, -.0024), (.0100, -.0068), (.0128, -.0052), (.0165, -.0022), tuple(D - w * .0055), tuple(D), tuple(A), (.0125, .0085), (-.0075, .0085), (-.0128, .0040)]
def tapa(m, Q, z, s):          # contorno cóncavo: se parte en la base (sobre el riel), las dos mordazas y el brazo
    for k in ([14, 3, 4, 12, 13], [14, 0, 1, 2, 3], [4, 5, 6, 7, 8], [4, 8, 9, 10, 11, 12]): q = [(*Q[i], z) for i in k]; m.cara(q if s > 0 else q[::-1])
for z0, z1 in ((-.0200, -.0060), (.0060, .0200)):          # dos costillas gruesas con luz en el medio
    tapa(m, Q, z1, 1); tapa(m, Q, z0, -1)
    for a, c in zip(Q, Q[1:] + Q[:1]): m.cara([(*a, z0), (*c, z0), (*c, z1), (*a, z1)])
m.prisma([(-.0085, .0005), (.0165, .0005), tuple(D * .96 + A * .04 - w * .004), tuple(A - w * .0035), (.0120, .0070), (-.0075, .0070)], -.0060, .0060)          # el alma, más hundida
for z in (-.0130, .0130): m.tornillo((-.0128, -.0008, z), (-1, 0, 0), .0036, .0022)          # los dos tornillos de la mordaza
C = P + w * (.0094 - ALTO); M = np.array([[t[0] * -1, w[0], 0], [t[1] * -1, w[1], 0], [0, 0, 1.0]]); riel(m, M, np.r_[C, 0]); m.guarda("mont45")
print("cara del riel de afuera:", (C + w * ALTO).round(5), "a 45°")
