"""LO QUE LA MANO TOMA SUELTO en 1.ª persona: el cargador de cada arma (la izquierda, en el espejo) y cuatro objetos comunes: cargador de pistola,
cartucho, granada y cuchillo. Mismo método que resolver_agarre.py (campo de distancias + búsqueda de la mano entera).
  blender -b --python resolver_objetos.py -- <crear out> <armas> <salida.json> [arma | _objeto …]
Salida: {arma: {"m": {xf, d}}} en el espacio del arma ESPEJADO (igual que «l») y {"_objeto": {"m": {xf, d}}} en el espacio del objeto."""
import os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from resolver_agarre import *

def caja(cx, cy, cz, hx, hy, hz):
    v = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float) * [hx, hy, hz] + [cx, cy, cz]
    q = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return np.array([[v[a], v[b], v[c]] for f in q for a, b, c in ((f[0], f[1], f[2]), (f[0], f[2], f[3]))])
def cilindro(r0, r1, y0, y1, n=20, eje=1):
    a = np.linspace(0, 2 * math.pi, n + 1); T = []
    P = lambda r, t, y: (r * math.cos(t), y, r * math.sin(t))
    for i in range(n):
        A_, B_, C_, D_ = P(r0, a[i], y0), P(r0, a[i + 1], y0), P(r1, a[i + 1], y1), P(r1, a[i], y1)
        T += [[A_, C_, B_], [A_, D_, C_], [(0, y0, 0), A_, B_], [(0, y1, 0), C_, D_]]
    T = np.array(T, float); return T if eje == 1 else T[:, :, [0, 2, 1]][:, [0, 2, 1]]
def tomar(F, centro, arranques, dedos_ye, a0, pulgar, yemas=("2", "3"), palma=0.5, lim=(34, 30, 30, 26, 26, 26), limpio=None):
    dedos = DEDOS; mejor = None
    def costo(x, M, P_, s, ini):
        c = meter(s) + apoyo(s, "palma") * palma + toque(s, [d + k for d in dedos_ye for k in yemas]) * 1.4 + toque(s, ["Pulgar3"]) * 1.0 + toque(s, ["Pulgar2"]) * 0.4 + rumbo(M, "Pulgar3", pulgar) * 22
        c = c + cruce(M, VEC + [("Indice", "Mayor"), ("Pulgar", "Indice")]) + ((x[:, :3] / np.array([15, 13, 13])) ** 2).sum(1) + ((x[:, 3:6] / np.array([13, 13, 13])) ** 2).sum(1) + pareja(x, dedos, dedos[1:]) * 0.8
        return c if limpio is None else c + limpio(P_)
    for k, (f, p, dz) in enumerate(arranques):
        B = marco(f, p); r_ = buscar(F, B, cen_p, np.asarray(centro) + np.asarray(dz), dedos, a0, {"sg": [9, 8, 8, 8, 8, 8], "lim": list(lim), "costo": costo}, semilla=k + 1)
        if mejor is None or r_[2] < mejor[2]: mejor = r_
    return mejor
CURVA = {"Pulgar": [5, 5, 15, 12], **{d: [22 + 3 * i, JUNTA[d], 34, 20] for i, d in enumerate(DEDOS[1:])}}

def del_arma(id):
    a = AGA.get(id, {}).get("mag")
    if not a: return None
    T = np.fromfile("%s/%s.bin" % (AR, id), np.float32).reshape(-1, 3, 3).astype(float); T = orientar(id, T); T = (T * [-1, 1, 1])[:, [0, 2, 1]]
    c, h = np.array(a["c"]), np.array(a["h"]); q = T.mean(1); d = (np.abs(q - c) < h + 0.002).all(1); P = T[d].reshape(-1, 3)
    P = P[np.abs(P - c).max(1) < 1]; y0 = max(P[:, 1].min(), c[1] - h[1]); y1 = c[1] + h[1]; alto = y1 - y0; y = y0 + (0.046 if alto > 0.095 else max(alto * 0.42, 0.012))
    e = P[np.abs(P[:, 1] - y) < 0.03]; e = P if len(e) < 6 else e; z0, z1 = np.percentile(e[:, 2], [2, 98]); x1 = np.percentile(e[:, 0], 98)
    B = Arma(T); k = B.P[(np.abs(B.P[:, 1] - y) < 0.004) & (B.P[:, 2] > c[2] - h[2]) & (B.P[:, 2] < c[2] + h[2])]
    if len(k) > 10: z0, z1, x1 = k[:, 2].min(), k[:, 2].max(), k[:, 0].max()
    F = Campo(T, (-0.10, y - 0.10, (z0 + z1) / 2 - 0.15), (0.12, y + 0.09, (z0 + z1) / 2 + 0.13), id + "_m")
    inc = np.arctan2(*(lambda u, v: (v - u, 0.05))(*[np.median(B.P[(np.abs(B.P[:, 1] - yy) < 0.005) & (B.P[:, 2] > c[2] - h[2]) & (B.P[:, 2] < c[2] + h[2])][:, 2]) if len(k) > 10 else 0 for yy in (y - 0.02, y + 0.03)])); inc = float(np.clip(np.nan_to_num(inc), -0.5, 0.5))
    f0 = np.array([0, math.sin(-inc) , -math.cos(inc)]); arr = []
    for sube, abre in ((0.15, 0.10), (0.45, 0.25), (0.45, -0.05)): f = norm(f0 + [abre, sube, 0]); arr.append((f, [-1, 0.0, -abre], [0.004, 0, 0]))
    return tomar(F, [x1, y, (z0 + z1) / 2 + 0.006], arr, DEDOS[1:], CURVA, [-0.1, 1, -0.35]), F

def objeto(n):
    if n == "_cargador_pistola":                                          # +Y hacia las balas, −Z al frente; la mano toma los 5 cm de abajo y no pasa de ahí
        T = np.r_[caja(0, 0.0575, 0, 0.0115, 0.0575, 0.0165), caja(0, 0.003, -0.001, 0.0135, 0.004, 0.0195)]; F = Campo(T, (-0.12, -0.12, -0.13), (0.12, 0.13, 0.13))
        lim = lambda P_: (np.maximum(P_[:, REB["todo"], 1] * MM - 62, 0) ** 2).mean(1) * 2
        return tomar(F, [0.012, 0.018, 0.0], [([0.25, 0.55, -0.80], [-0.85, 0.45, 0.1], [0.012, -0.012, 0.0]), ([0.45, 0.65, -0.6], [-0.75, 0.6, 0.0], [0.012, -0.015, 0.0]), ([0.1, 0.35, -0.9], [-0.95, 0.2, 0.0], [0.012, -0.01, 0])], ["Indice", "Mayor", "Anular"], CURVA, [-0.35, 1, -0.2], limpio=lim, palma=0.15), F
    if n == "_cartucho":                                                   # acostado a lo largo de Z, entre el pulgar y los dos primeros dedos
        T = cilindro(0.0102, 0.0102, -0.034, 0.034, eje=2); F = Campo(T, (-0.13, -0.13, -0.13), (0.13, 0.13, 0.13))
        a0 = {"Pulgar": [14, 0, 24, 18], "Indice": [34, JUNTA["Indice"], 38, 18], "Mayor": [36, JUNTA["Mayor"], 40, 20], "Anular": [48, JUNTA["Anular"], 60, 34], "Menique": [54, JUNTA["Menique"], 66, 36]}
        return tomar(F, [0.02, -0.045, 0.035], [([-0.25, 0.55, -0.8], [-0.3, 0.8, 0.45], [0, 0, 0]), ([-0.4, 0.75, -0.5], [-0.3, 0.6, 0.6], [0, 0, 0]), ([-0.1, 0.5, -0.85], [-0.6, 0.7, 0.3], [0, 0, 0])], ["Indice", "Mayor"], a0, [-0.3, 0.6, -0.7], yemas=("3",), palma=0.0), F
    if n == "_granada":
        a = np.linspace(-1, 1, 9) * math.pi / 2; T = np.concatenate([cilindro(max(0.031 * math.cos(a[i]), 1e-4), max(0.031 * math.cos(a[i + 1]), 1e-4), 0.040 * math.sin(a[i]), 0.040 * math.sin(a[i + 1]))[[j for j in range(80) if j % 4 < 2]] for i in range(8)])
        F = Campo(T, (-0.13, -0.13, -0.13), (0.13, 0.13, 0.13)); a0 = {"Pulgar": [10, 5, 20, 15], **{d: [38 + 3 * i, JUNTA[d], 44, 24] for i, d in enumerate(DEDOS[1:])}}
        return tomar(F, [0.031, 0, 0], [([0.0, 0.25, -0.95], [-1, 0, 0], [0.004, 0, 0.004]), ([0.25, 0.25, -0.93], [-0.95, 0, -0.25], [0.004, 0, 0.006]), ([0.1, 0.0, -1], [-1, 0, 0], [0.004, 0, 0.0])], DEDOS[1:], a0, [-0.45, 0.4, -0.75]), F
    if n == "_cuchillo":                                                   # mango vertical, la hoja sale para arriba (del lado del pulgar)
        T = np.r_[cilindro(0.0145, 0.0125, -0.06, 0.055), caja(0, 0.059, 0, 0.011, 0.004, 0.026)]; F = Campo(T, (-0.13, -0.15, -0.13), (0.13, 0.13, 0.13))
        a0 = {"Pulgar": [10, 5, 30, 20], **{d: [48 + 3 * i, JUNTA[d], 62, 34] for i, d in enumerate(DEDOS[1:])}}
        return tomar(F, [0.013, 0, 0.002], [([0.0, 0.1, -1], [-1, 0, 0], [0.004, 0, 0.004]), ([0.3, 0.15, -0.93], [-0.95, 0, -0.3], [0.004, 0, 0.006]), ([0.5, 0.0, -0.86], [-0.86, 0, -0.5], [0.004, 0, 0.006])], DEDOS[1:], a0, [-0.75, 0.45, -0.45], yemas=("1", "2", "3")), F

OBJ = ["_cargador_pistola", "_cartucho", "_granada", "_cuchillo"]
if __name__ == "__main__":
    out = {}
    for id in ARG[3:] or OBJ + sorted(ARMAS):
        r = objeto(id) if id[0] == "_" else del_arma(id)
        if r is None: continue
        (xf, d, c, _), F = r; m = medir(F, xf, d); out[id] = {"m": {**salida(xf, d, m), "costo": round(float(c), 1)}}
        print("AGARRE %-18s palma %4.1f mete %4.1f %s costo %.1f" % (id, m[0], m[1], m[2], c), flush=True)
    json.dump(out, open(SAL, "w"), indent=0)
