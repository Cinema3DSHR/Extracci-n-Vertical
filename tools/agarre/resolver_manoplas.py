"""MANO DE APOYO EN LAS EMPUÑADURAS DELANTERAS que se ponen y se sacan (dueño 27/12/2026: «si agregó ese accesorio debe agarrar de ahí; y si lo saco, del guardamanos»).
La mano se resuelve UNA vez por pieza, con colisión contra su malla y un guardamanos liso arriba, en el espacio de la pieza: sirve para todas las armas (cambia sólo dónde va puesta).
  blender -b --python resolver_manoplas.py -- <carpeta de la mano> <1p|r|l> <salida.json> [pieza,pieza]       (1p = guante de 1.ª persona; r / l = mano del operador)
  python3 resolver_manoplas.py juntar <salida.json …>        → data/agarres_manopla.json
El tope de mano no está: con ése se toma el guardamanos, detrás de la cuña."""
import sys, json, os, struct
import numpy as np
AQUI = os.path.dirname(os.path.abspath(__file__)); R_ = AQUI + "/../../"
# alto útil de cada una (y arriba, y abajo) en el espacio de la pieza
ALTO = {"grip_v": (-.020, -.097), "grip_corta": (-.018, -.062), "grip_panal": (-.016, -.090), "grip_bip": (-.012, -.088), "grip_a": (-.012, -.056), "kit_veil": (-.016, -.078)}
if sys.argv[1:2] == ["juntar"]:
    out = {}
    for f in sys.argv[2:]:
        for k, v in json.load(open(f)).items(): out.setdefault(k, {}).update(v)
    open(R_ + "data/agarres_manopla.json", "w").write(json.dumps(out, separators=(",", ":"), sort_keys=True).replace("},\"grip", "},\n\"grip")); print({k: sorted(v) for k, v in out.items()}); sys.exit()
def glb(f):
    b = open(f, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; T = []
    def ac(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; o = v.get("byteOffset", 0) + a.get("byteOffset", 0); t = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]; m = {"SCALAR": 1, "VEC3": 3}[a["type"]]; return np.frombuffer(B, t, a["count"] * m, o).reshape(-1, m)
    for m in j["meshes"]:
        for p in m["primitives"]: T.append(ac(p["attributes"]["POSITION"])[ac(p["indices"])[:, 0].reshape(-1, 3)])
    return np.concatenate(T).astype(float)
def cerrar_indice(m, xf, d, F):
    """El índice cierra como el mayor (dueño 27/12/2026: «¿por qué el índice apunta hacia adelante? No va así»): el solver lo dejaba derecho para esquivar la abrazadera."""
    g = np.random.default_rng(5); I = m.I; piel = np.array([i for i in m.S_TODO if m.NOM[m.dom[i]].startswith("Indice")]); M0 = m.pose(xf, d); veci = [M0[I["Mayor" + k]][:3, 3] for k in "123"]; quiere = np.array([d["Mayor" + k][0] for k in "123"], float); quiere = np.maximum(quiere, [52, 34, 18])
    def costo(x):
        e = {**d, "Indice1": (x[0], x[3]), "Indice2": (x[1], d["Indice2"][1]), "Indice3": (x[2], d["Indice3"][1])}; M = m.pose(xf, e); s = F.sd(m.pieles(M[None].astype(np.float32), piel)[0]) * 1000
        junto = [np.linalg.norm(M[I["Indice" + k]][:3, 3] - v) * 1000 for k, v in zip("123", veci)]
        return (((x[:3] - quiere) / [9, 11, 14]) ** 2).sum() + (np.maximum(-s - 2.0, 0) ** 2).mean() * 25 + sum(max(15 - j, 0) ** 2 * .3 + max(j - 27, 0) ** 2 * .1 for j in junto) + ((x[3] - d["Mayor1"][1]) / 14) ** 2, e
    mu, sg, mej = np.array([*quiere, d["Indice1"][1]]), np.array([14., 14, 12, 9]), (1e9, d)
    for _ in range(24):
        X = np.clip(g.normal(mu, sg, (80, 4)), [30, 15, 8, -35], [100, 85, 60, 35]); R = [costo(x) for x in X]; o = np.argsort([r[0] for r in R]); el = X[o[:10]]; mu, sg = el.mean(0), el.std(0) + .4
        if R[o[0]][0] < mej[0]: mej = (R[o[0]][0], R[o[0]][1])
    print("   índice", [d["Indice" + k][0] for k in "123"], "→", [round(mej[1]["Indice" + k][0]) for k in "123"], "mayor", quiere.round().tolist(), "costo %.1f" % mej[0], flush=True); return mej[1]
def cerrar_pulgar(m, xf, d, F):
    """El pulgar pasa por delante y apoya sobre el índice y el mayor (cerrado): estirado hacia adelante parecía que señalaba. Busca sus giros con todo lo demás quieto."""
    g = np.random.default_rng(3); I = m.I; piel = [i for i in m.S_TODO if m.NOM[m.dom[i]].startswith("Pulgar")]; piel = np.array(piel); M0 = m.pose(xf, d)
    otros = np.array([M0[I[q + k]][:3, 3] for q in ("Indice", "Mayor") for k in "123"]); meta = (M0[I["Indice3"]][:3, 3] + M0[I["Mayor3"]][:3, 3]) / 2
    def costo(x):
        e = {**d, "Pulgar1": (x[0], x[1]), "Pulgar2": (x[2], d["Pulgar2"][1]), "Pulgar3": (x[3], d["Pulgar3"][1])}; M = m.pose(xf, e); a, b = M[I["Pulgar2"]][:3, 3], M[I["Pulgar3"]][:3, 3]; punta = b + M[I["Pulgar3"]][:3, 1] * .022
        c = (np.linalg.norm(punta - meta) * 1000 / 9) ** 2; seg = np.concatenate([a + (b - a) * t for t in np.linspace(0, 1, 5)] + [b + (punta - b) * t for t in np.linspace(0, 1, 5)]).reshape(-1, 3)
        c += (np.maximum(17 - np.linalg.norm(seg[:, None] - otros[None], axis=2) * 1000, 0) ** 2).sum() * .4; s = F.sd(m.pieles(M[None].astype(np.float32), piel)[0]) * 1000
        return c + (np.maximum(-s - 1.0, 0) ** 2).mean() * 60 + ((np.array(x) - x0) ** 2).sum() / 4000, e
    x0 = np.array([*d["Pulgar1"], d["Pulgar2"][0], d["Pulgar3"][0]], float); mu, sg = x0.copy(), np.array([22., 22, 25, 25]); mej = (costo(x0)[0], d)
    for _ in range(26):
        X = np.clip(g.normal(mu, sg, (90, 4)), [-50, -60, -8, -8], [70, 60, 65, 70]); R = [costo(x) for x in X]; o = np.argsort([r[0] for r in R]); el = X[o[:12]]; mu, sg = el.mean(0), el.std(0) + .4
        if R[o[0]][0] < mej[0]: mej = (R[o[0]][0], R[o[0]][1])
    print("   pulgar", x0.round(), "→", [np.round(mej[1]["Pulgar" + k]).tolist() for k in "123"], "costo %.1f" % mej[0], flush=True); return mej[1]
def caja(a, b):
    p = np.array([[(a, b)[i >> k & 1][k] for k in range(3)] for i in range(8)]); return p[[[0, 2, 1], [1, 2, 3], [4, 5, 6], [5, 7, 6], [0, 1, 4], [1, 5, 4], [2, 6, 3], [3, 6, 7], [0, 4, 2], [2, 4, 6], [1, 3, 5], [3, 7, 5]]]
if __name__ == "__main__":
    MA, CU, SAL = sys.argv[sys.argv.index("--") + 1:][:3]; SOLO = sys.argv[sys.argv.index("--") + 1:][3:]
    import tempfile, importlib.util
    AR = tempfile.mkdtemp(); ids = SOLO[0].split(",") if SOLO else list(ALTO); json.dump({}, open(AR + "/armas.json", "w"))
    sys.argv = ["x", "--", MA, AR, "-"]; sp = importlib.util.spec_from_file_location("res", AQUI + "/../brazos_1p/resolver_agarre.py"); m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m); ES = np.diag([-1.0, 1, 1, 1])
    out = {}
    for id in ids:
        f = [R_ + "assets/%s/o_%s.glb" % (d, id) for d in ("equipo", "piezas")]; P = glb(f[0] if os.path.exists(f[0]) else f[1]); print("PIEZA", id, P.reshape(-1, 3).min(0).round(3), P.reshape(-1, 3).max(0).round(3), flush=True); P = P[(abs(P[..., 2]) < .16).all(1) & (P[..., 1] < .06).all(1)]
        T = np.concatenate([P, caja([-.021, .001, -.17], [.021, .045, .15])]); T = m.orientar(id, T); m.TECHO[0] = 9.0
        if CU != "r": T = (T * [-1, 1, 1.0])[:, [0, 2, 1]]                    # la izquierda se resuelve en el espejo, como si fuera derecha
        if id == "grip_a": F = m.Campo(T, (-0.10, -0.13, -0.14), (0.10, 0.09, 0.14), id + "_l"); xf, d, c = m.debajo(m.Arma(T), F, 0.004, -.030)      # la cuña se abraza por debajo, como el guardamanos
        else: xf, d, c, F = m.vertical(id, T, m.Arma(T), [0, -.04, 0], {"yl": ALTO[id], "zl": 0.0, "pulgar_l": [0.80, -0.35, -0.50]})          # el pulgar cruza por delante y cierra: hacia adelante parecía señalar
        if id != "grip_a": d = cerrar_pulgar(m, xf, cerrar_indice(m, xf, d, F), F)
        med = m.medir(F, xf, d); print("MANOPLA %-11s %-3s palma %4.1f mete %4.1f %s costo %.1f" % (id, CU, *med, c), flush=True)
        if CU == "1p": out[id] = {k: v for k, v in m.salida(xf, d, med).items() if k in ("xf", "d")}; continue
        from mathutils import Matrix
        M = m.pose(xf, d) @ np.load(MA + "/esqueleto.npz")["C"]
        if CU == "l": M = ES @ M @ ES
        q = []
        for i in range(m.MANO + 1, len(m.NOM)): w = Matrix((np.linalg.inv(M[m.PAD[i]]) @ M[i])[:3, :3].tolist()).to_quaternion(); q += [round(v, 3) for v in (w.x, w.y, w.z, w.w)]
        h = M[m.MANO]; out[id] = {"xf": [round(float(v), 4) for v in h[:3, :3].ravel()] + [round(float(v), 4) for v in h[:3, 3]], "q": q}
    json.dump({CU: out}, open(SAL, "w"))
