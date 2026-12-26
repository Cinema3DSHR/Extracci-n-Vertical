"""ARENAS: las partidas rápidas de MERIDIANO. Cada una es un pedazo del edificio (uno o varios sectores de data/mundo.json) cerrado con persianas: no agrega imágenes ni
descargas, usa las mismas de la extracción. De los módulos ya armados (assets/mapas/nightfall/<módulo>/) saca la red de caminos en el mundo y elige solo las dos bases
(que no se vean y tengan más de un camino), las zonas, los sitios de la bomba y el centro. Escribe assets/mapas/nightfall/mer_<id>/ con lo mismo que trae cualquier mapa rápido
(docs/MAPAS_Y_MODOS.md §3 bis): mapa.json (para las herramientas y el plano del menú), juego.json (lo que lee el juego) y nav.json.

  python3 tools/mundo/arenas.py [id…]          arma y escribe
  python3 tools/mundo/arenas.py mirar [id…]    sólo cuenta cómo queda"""
import heapq, itertools, json, math, os, sys
import numpy as np

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "../..")); M = f"{RAIZ}/assets/mapas"; N = f"{M}/nightfall"; PISO = 3.6
PLAN = json.load(open(f"{RAIZ}/data/mundo.json")); SECT = {s["id"]: s for s in PLAN["sectores"]}
# id: nombre, sectores, cuántos juegan como mucho, metros caminando entre bases que se buscan, cierres de más [sector, x, y, z, corre en x, ancho, alto], lema
ARENAS = {
    "galeria": ("LA GALERÍA", ["galeria_o", "galeria_e"], 12, 44, [], "Dos pisos de locales alrededor de un patio: el balcón ve todo y todos ven el balcón."),
    "estacion": ("LA ESTACIÓN", ["subte"], 12, 52, [["subte", -28.1, 0, 12.38, 1, 1.6, 2.5], ["subte", 28.1, 0, 12.38, 1, 1.6, 2.5]], "El EXPRESO 47 parado en el andén. Por adentro, por la vía o por el techo."),
    "expreso": ("EXPRESO 47", ["subte"], 12, 74, [["subte", -28.1, 0, 12.38, 1, 1.6, 2.5], ["subte", 28.1, 0, 12.38, 1, 1.6, 2.5]], "El tren del túnel, vagón por vagón: por adentro, por el andén o por el techo."),
    "cocheras": ("LAS COCHERAS", ["cochera_o", "cochera_e"], 10, 44, [], "Autos, columnas y poca altura: se pelea agachado."),
    "super": ("EL SÚPER", ["super"], 6, 32, [], "Góndolas que tapan todo hasta que doblás."),
    "deposito": ("EL DEPÓSITO", ["deposito_super"], 6, 32, [], "Pasillos de estanterías altas y una sola oficina con vidrio."),
    "muelles": ("LOS MUELLES", ["muelles"], 8, 32, [], "Dos camiones, un portón y ningún lugar cómodo."),
    "banco": ("EL BANCO", ["banco"], 6, 32, [], "El hall, los mostradores y la bóveda al fondo."),
    "laboratorio": ("EL LABORATORIO", ["laboratorio"], 6, 32, [], "Vidrios, esclusas y pasillos blancos."),
    "electronica": ("ELECTRÓNICA", ["electronica"], 6, 30, [], "Vidrieras, pantallas prendidas y un taller atrás."),
    "cine": ("EL CINE", ["cine"], 6, 32, [], "Dos salas a oscuras y un hall que las une."),
    "bolera": ("LA BOLERA", ["bolera"], 6, 32, [], "Las pistas son un tiro largo; las máquinas, un atajo."),
    "pileta": ("LA PILETA", ["pileta"], 6, 32, [], "Agua en el medio, vestuarios a los costados."),
    "gimnasio": ("EL GIMNASIO", ["gimnasio"], 6, 32, [], "Aparatos, espejos y dos vueltas posibles."),
    "tecnica": ("SALA TÉCNICA", ["tecnica"], 6, 32, [], "Caños, tableros y ruido que tapa los pasos."),
    "armeria": ("LA ARMERÍA", ["armeria"], 6, 32, [], "El polígono de tiro, el taller y la jaula."),
    "terraza": ("LA TERRAZA", ["terraza"], 12, 62, [], "Ciento veinte metros al aire libre, con la torre encima."),
    "piso": ("PISO 14", ["nucleo_14", "t14_o", "t14_e"], 8, 40, [], "Una planta de la torre: dos alas y un palier que nadie quiere cruzar."),
}


# las que no se dejan elegir solas: bases en tal o cual ambiente (la A, al oeste) y zonas en fila de A a B (un ambiente entero o [nombre, desde x, hasta x])
FIJAS = {"expreso": {"A": ("Taller de vía", "Vestuario", "Sala de señales"), "B": ("Encomiendas", "Descanso de maquinistas", "Tablero"),
    "fila": [["Andén oeste", -32.0, -24.0], "Vagón de carga oeste", "Coche comando", "Vagón de carga este", ["Andén este", 24.0, 32.0]]}}


# ------------------------------------------------------------------------------------------------ juntar los módulos en el mundo
def modulo(q):
    if os.path.exists(f"{N}/{q['modulo']}/modulo.json"): return q["modulo"]
    b = q["modulo"].split("_")[0]
    return b if os.path.exists(f"{N}/{b}/modulo.json") else None


def lugar(q, d):                                                          # igual que systems/torre/mundo_map.gd
    r = q["rect"]; cx, cz = r[0] + r[2] / 2, r[1] + r[3] / 2; g = int(q["giro"]) == 1
    if d["modulo"] == "ala": cx -= -18.0 if g else 18.0
    if "origen" in q: cx += q["origen"][0]; cz += q["origen"][1]
    return cx, cz, (int(q["nivel"]) + 3) * PISO, -1.0 if g else 1.0


def juntar(ids):
    P, E, C, L, A, B, ab, V, R = [], [], [], [], [], [], [], [], []; por = []; ch = []
    for i in ids:
        q = SECT[i]; m = modulo(q)
        if m is None: return None
        d = json.load(open(f"{N}/{m}/modulo.json")); n = json.load(open(f"{N}/{m}/nav.json")); cx, cz, y, s = lugar(q, d); k0 = len(P)
        W = lambda x, z: (cx + s * x, cz + s * z)
        p = np.array(n["p"], float).reshape(-1, 3); w = np.stack([cx + s * p[:, 0], p[:, 1] + y, cz + s * p[:, 2]], 1); P += w.tolist()
        e = np.array(n["e"], int).reshape(-1, 2) + k0; E += e.tolist()
        C += [c if s > 0 else sum(((c >> (2 * j)) & 3) << (2 * ((j + 4) % 8)) for j in range(8)) for c in n["c"]]
        for j, t in enumerate(d["portales"]):
            x, z = W(t[0], t[2])
            if n["q"][j] >= 0: por.append((i, x, t[1] + y, z, n["q"][j] + k0))
        for a in d["ambientes"]:
            x0, z0 = W(a["rect"][0], a["rect"][1]); x1, z1 = W(a["rect"][2], a["rect"][3])
            A.append({"n": a["n"], "rect": [round(min(x0, x1), 2), round(min(z0, z1), 2), round(max(x0, x1), 2), round(max(z0, z1), 2)], "y": round(a["y"] + y, 2), "s": i, "ext": int(a.get("ext", 0))})
        for c in d["choques"]:
            x, z = W(c[0], c[1]); ch.append([x, z, c[2] + y, c[3], c[4], c[5], c[6] + (180 if s < 0 else 0), c[7], c[8], c[9], c[10]])
        for v in d["vivas"]:
            x, z = W(*v["c"]); V.append({"s": i, "c": [round(x, 2), round(z, 2)], "y": round(v.get("y", 0) + y, 2), "ori": v["ori"], "w": v["w"]})
    # los pasos entre módulos (torre_map._enlazar) y las puertas que dan a una escalera o a un lugar que no se juega
    usados = set()
    for a, b in itertools.combinations(range(len(por)), 2):
        u, v = por[a], por[b]
        if u[0] != v[0] and math.hypot(u[1] - v[1], u[3] - v[3]) < 1.3 and abs(u[2] - v[2]) < 1.0: E.append([u[4], v[4]]); usados |= {a, b}
    sueltos = [q for i, q in enumerate(por) if i not in usados]
    cerradas = []
    for v in V:
        if any(abs(q[1] - v["c"][0]) < 1.3 and abs(q[3] - v["c"][1]) < 1.7 and 0.05 < abs((q[3] - v["c"][1]) if v["ori"] == "h" else (q[1] - v["c"][0])) for q in sueltos if q[0] == v["s"] and -0.3 < q[2] - v["y"] < 4.0): cerradas.append(v)
    return {"p": np.array(P), "e": np.array(E, int), "c": C, "amb": A, "choques": ch, "vivas": V, "cerradas": cerradas, "sueltos": sueltos}


def pasos_cerrados(ids):
    """Las aberturas que dan a un sector que no se juega (mundo_map._ver_tapones): [x, y, z, corre en x (0) o en z (1), ancho, hacia dónde]"""
    r = []
    for a, b, x, z, eje, w, h, _ in PLAN["pasos"]:
        for s, o in ((a, b), (b, a)):
            if s in ids and o not in ids:
                q = SECT[s]; k = max(SECT[a]["nivel"], SECT[b]["nivel"]) + 3; c = (q["rect"][0] + q["rect"][2] / 2, q["rect"][1] + q["rect"][3] / 2)
                r.append((x, k * PISO, z, eje, w, math.copysign(1, (x - c[0]) if eje == "v" else (z - c[1]))))
    return r


# ------------------------------------------------------------------------------------------------ red de caminos
class Red:
    def __init__(s, w, ids, mas):
        p = s.p = w["p"]; s.w = w; viva = np.ones(len(p), bool); corta = np.zeros(len(w["e"]), bool); e = w["e"]
        def barrera(x, y, z, en_z, ancho, fuera=0.0):
            de = (p[:, 0] - x) if en_z else (p[:, 2] - z); co = (p[:, 2] - z) if en_z else (p[:, 0] - x); al = np.abs(p[:, 1] - y) < 1.2; h = ancho / 2 + 0.3
            viva[al & (np.abs(co) <= h) & (np.abs(de) < 0.45)] = False
            if fuera: viva[al & (np.abs(co) <= h + 0.4) & (de * fuera > -0.45) & (de * fuera < 2.0)] = False
            a, b = de[e[:, 0]], de[e[:, 1]]; t = np.divide(a, a - b, out=np.zeros_like(a), where=np.abs(a - b) > 1e-6); q = co[e[:, 0]] + (co[e[:, 1]] - co[e[:, 0]]) * t
            corta[(al[e[:, 0]] | al[e[:, 1]]) & (a * b < 0) & (np.abs(q) <= h)] = True
        for a in w["amb"]:                                              # en una partida rápida los ascensores no andan: adentro no se juega
            if a["n"].startswith("Ascensor"):
                x0, z0, x1, z1 = a["rect"]; viva[(np.abs(p[:, 1] - a["y"]) < 1.2) & (p[:, 0] > x0) & (p[:, 0] < x1) & (p[:, 2] > z0 - 0.25) & (p[:, 2] < z1 + 0.25)] = False      # con el umbral
        for x, y, z, eje, a, f in pasos_cerrados(ids): barrera(x, y, z, eje == "v", a, f)
        for v in w["cerradas"]: barrera(v["c"][0], v["y"], v["c"][1], v["ori"] == "v", v["w"])
        for s_, x, y, z, en_x, a, h in mas:
            q = SECT[s_]; barrera(*(lambda o: (o[0] + x, o[2] + y, o[1] + z))(lugar(q, {"modulo": "sector"})), not en_x, a)
        s.vec = [[] for _ in p]
        for i, (a, b) in enumerate(e):
            if not corta[i] and viva[a] and viva[b]: d = float(np.linalg.norm(p[a] - p[b])); s.vec[a].append((int(b), d)); s.vec[b].append((int(a), d))
        g = np.full(len(p), -1); mejor = []
        for i in range(len(p)):
            if g[i] < 0 and viva[i]:
                cola = [i]; g[i] = i
                for u in cola:
                    for v, _ in s.vec[u]:
                        if g[v] < 0: g[v] = i; cola.append(v)
                if len(cola) > len(mejor): mejor = cola
        s.act = np.zeros(len(p), bool); s.act[mejor] = True

    def dist(s, i, sin=None):
        d = np.full(len(s.p), 1e6); d[i] = 0; h = [(0.0, i)]; s.pre = {}
        while h:
            x, u = heapq.heappop(h)
            if x > d[u] + 1e-9: continue
            for v, l in s.vec[u]:
                if (sin is None or not sin[v]) and x + l < d[v] - 1e-9: d[v] = x + l; s.pre[v] = u; heapq.heappush(h, (x + l, v))
        return d

    def rutas(s, i, j):
        """Cuántos caminos distintos hay: se saca el del medio (salvo cerca de las puntas) y se vuelve a buscar, hasta cuatro."""
        sin = np.zeros(len(s.p), bool); n = 0; l0 = None; l = []
        while n < 4:
            d = s.dist(i, sin)
            if d[j] > 1e5 or (l0 and d[j] > l0 * 2.0): break
            l0 = l0 or d[j]; n += 1; l.append(round(float(d[j]), 1)); u = j; cam = [j]
            while u != i: u = s.pre[u]; cam.append(u)
            for u in cam:
                if min(np.linalg.norm(s.p[u] - s.p[i]), np.linalg.norm(s.p[u] - s.p[j])) > 5.0: sin |= np.linalg.norm(s.p - s.p[u], axis=1) < 1.3
            sin[i] = sin[j] = False
        return n, l


class Muros:
    def __init__(s, ch):
        q = [c for c in ch if c[8] != 1 and c[4] > 0.5]; s.c = np.array([[c[0], c[1], c[2], c[3], c[4], c[5], math.radians(c[6])] for c in q], float)

    def ve(s, a, b, h=1.5):
        c = s.c; o = np.array(a, float) + (0, h, 0); d = np.array(b, float) + (0, h, 0) - o; co, si = np.cos(c[:, 6]), np.sin(c[:, 6])
        def loc(v, pos): x = v[0] - (c[:, 0] if pos else 0); z = v[2] - (c[:, 1] if pos else 0); return x * co + z * si, z * co - x * si
        ox, oz = loc(o, True); dx, dz = loc(d, False); t0 = np.zeros(len(c)); t1 = np.ones(len(c))
        for oo, dd, lo, hi in ((ox, dx, -c[:, 3] / 2, c[:, 3] / 2), (oz, dz, -c[:, 5] / 2, c[:, 5] / 2), (np.full(len(c), o[1]) - c[:, 2], np.full(len(c), d[1]), np.zeros(len(c)), c[:, 4])):
            dd = np.where(np.abs(dd) < 1e-9, 1e-9, dd); a_, b_ = (lo - oo) / dd, (hi - oo) / dd; t0 = np.maximum(t0, np.minimum(a_, b_)); t1 = np.minimum(t1, np.maximum(a_, b_))
        return not bool((t0 < t1).any())


# ------------------------------------------------------------------------------------------------ elegir
def puntos_de(r, cen, n, lista):
    """n puntos a 1,15 m o más entre sí, los más cercanos (caminando) al centro."""
    d = r.dist(cen); out = []
    for i in sorted((i for i in lista if d[i] < 9), key=lambda i: d[i]):
        if all(np.linalg.norm(r.p[i] - r.p[j]) > 1.15 for j in out): out.append(i)
        if len(out) == n: return out
    return out


def armar(i, escribir):
    nom, ids, tope, busca, mas, lema = ARENAS[i]; w = juntar(ids)
    if w is None: print("%-12s falta el módulo" % i); return
    r = Red(w, ids, mas); mu = Muros(w["choques"]); act = np.nonzero(r.act)[0]; m2 = len(act) * area(w); n = tope // 2
    dentro = lambda a: [k for k in act if a["rect"][0] < r.p[k][0] < a["rect"][2] and a["rect"][1] < r.p[k][2] < a["rect"][3] and abs(r.p[k][1] - a["y"]) < 0.6]
    amb = []
    for a in w["amb"]:
        l = dentro(a)
        if len(l) < 14: continue
        c = r.p[l].mean(0); cen = l[int(np.argmin(np.linalg.norm(r.p[l] - c, axis=1)))]; amb.append(dict(a, l=l, cen=cen, d=r.dist(cen)))
    # las bases: en ambientes grandes se prueban también las puntas
    cand = []
    for a in amb:
        ps = {a["cen"]}
        if len(a["l"]) > 150:
            q = r.p[a["l"]]
            for sx, sz in ((1, 1), (1, -1), (-1, 1), (-1, -1), (1, 0), (-1, 0)): ps.add(a["l"][int(np.argmax(q[:, 0] * sx + q[:, 2] * sz * 1.3))])
        for c in ps:
            t = puntos_de(r, c, n, act)
            if len(t) == n: cand.append((a, c, t, r.dist(c)))
    fi = FIJAS.get(i)
    if fi: cand = [q for q in cand if q[0]["n"] in fi["A"]] + [q for q in cand if q[0]["n"] in fi["B"]]
    pares = []
    for u, v in itertools.combinations(range(len(cand)), 2):
        if fi and not (cand[u][0]["n"] in fi["A"] and cand[v][0]["n"] in fi["B"]): continue
        A, B = cand[u], cand[v]; d = A[3][B[1]]
        if d < busca * 0.62 or d > busca * 1.5: continue
        cerca_a = float((A[3][act] < B[3][act]).mean()); pares.append((abs(d - busca) / busca * 1.5 + abs(cerca_a - 0.5) * 4, u, v, d))
    pares.sort(); mejor = None
    for pt, u, v, d in pares[:400]:
        A, B = cand[u], cand[v]
        if mejor and pt > mejor[0]: break
        if any(mu.ve(r.p[x], r.p[y]) for x in A[2] for y in B[2]): continue
        k, l = r.rutas(A[1], B[1])
        if k < 2: pt += 1.5
        pt -= 0.12 * k
        if mejor is None or pt < mejor[0]: mejor = (pt, u, v, d, k, l)
    if mejor is None: print("%-12s %4d m²  sin dos bases que no se vean (%d pares)" % (i, m2, len(pares))); return
    _, u, v, d, k, l = mejor; A, B = cand[u], cand[v]
    f = lambda c: A[3][c] / (A[3][c] + B[3][c])                              # 0 en la base A, 1 en la B
    # zonas: ambientes que no sean una base, con dos entradas o más; en los grandes, un cuadrado de 7 × 7 en el medio
    Z = []
    for a in amb:
        cs = [a["cen"]]
        if len(a["l"]) > 220:
            q = r.p[a["l"]]; an, la = a["rect"][2] - a["rect"][0], a["rect"][3] - a["rect"][1]
            for fx in (0.2, 0.5, 0.8):
                for fz in (0.25, 0.75): o = np.linalg.norm(q[:, [0, 2]] - [a["rect"][0] + an * fx, a["rect"][1] + la * fz], axis=1); (cs.append(a["l"][int(np.argmin(o))]) if o.min() < 1.0 else None)
        for c in cs:
            x, _, z = r.p[c]; q = a["rect"]; rc = [max(q[0], x - 3.5), max(q[1], z - 3.5), min(q[2], x + 3.5), min(q[3], z + 3.5)]
            en = entradas(r, rc, a["y"]); ar = (rc[2] - rc[0]) * (rc[3] - rc[1])
            if en >= 2 and ar >= 12 and min(A[3][c], B[3][c]) > 9: Z.append({"n": a["n"], "rect": [round(float(t), 2) for t in rc], "y": a["y"], "c": c, "f": f(c), "en": en})
    lejos = lambda a, b, m: np.linalg.norm(r.p[a["c"]] - r.p[b["c"]]) >= m
    if not Z: print("%-12s sin zonas" % i); return
    cen = min(Z, key=lambda z: abs(z["f"] - 0.5) - 0.01 * z["en"]); S = [cen]
    for meta in (0.3, 0.7, 0.4, 0.6, 0.5):
        o = [z for z in Z if all(lejos(z, t, 8.0) for t in S) and abs(z["f"] - meta) < 0.18]
        if o: S.append(min(o, key=lambda z: abs(z["f"] - meta) - 0.01 * z["en"]))
    S.sort(key=lambda z: z["f"]); cap = []
    for j, z in enumerate(S):
        nn = z["n"]; ig = [t for t in S if t["n"] == nn]; nn += "" if len(ig) == 1 else " " + lado(ig, z); cap.append({"id": "Z%d" % (j + 1), "n": nn, "rect": z["rect"], "y": z["y"]})
    ci = "Z%d" % (S.index(cen) + 1); o = [z for z in Z if z["f"] > 0.52]; bo = None
    for x, y in itertools.combinations(o, 2):
        if not (lejos(x, y, 12.0) or abs(x["y"] - y["y"]) > 2): continue
        q = abs(x["f"] - 0.66) + abs(y["f"] - 0.66) + abs(A[3][x["c"]] - A[3][y["c"]]) / 40
        if bo is None or q < bo[0]: bo = (q, x, y)
    con = [min(S, key=lambda z: abs(z["f"] - t)) for t in (0.3, 0.5, 0.7)]; con = [cap[S.index(z)]["id"] for z in dict.fromkeys(S.index(z) for z in con) for z in [S[z]]]
    juego = {"conquista": con} if len(con) == 3 else {}
    if fi:
        cap = []; bo = None
        for j, q in enumerate(fi["fila"]):
            a = next(t for t in w["amb"] if t["n"] == (q if isinstance(q, str) else q[0])); rc = list(a["rect"])
            if not isinstance(q, str): rc[0], rc[2] = q[1], q[2]
            en = entradas(r, rc, a["y"]); assert en >= 2, (a["n"], en); cap.append({"id": "V%d" % (j + 1), "n": a["n"], "rect": [round(float(t), 2) for t in rc], "y": a["y"]})
        ci = "V%d" % (len(cap) // 2 + 1); juego = {"vagones": [c["id"] for c in cap]}
    print("%-12s %4d m² (%3.0f por jugador) · bases %s / %s a %.0f m · %d caminos %s · %d zonas %s · bomba %s · cerradas %d" % (i, m2, m2 / tope, A[0]["n"], B[0]["n"], d, k, l, len(cap), "/".join(c["n"] for c in cap), "no" if bo is None else "%s y %s" % (bo[1]["n"], bo[2]["n"]), len(w["cerradas"])))
    if not escribir: return
    ks = np.nonzero(r.act)[0]; nue = {int(a): b for b, a in enumerate(ks)}; e = [(nue[a], nue[b]) for a in map(int, ks) for b, _ in r.vec[a] if a < b and b in nue]
    x0, z0 = min(SECT[s]["rect"][0] for s in ids), min(SECT[s]["rect"][1] for s in ids); x1, z1 = max(SECT[s]["rect"][0] + SECT[s]["rect"][2] for s in ids), max(SECT[s]["rect"][1] + SECT[s]["rect"][3] for s in ids)
    eq = lambda c, o: {"yaw": round(math.degrees(math.atan2(r.p[o[1]][0] - r.p[c[1]][0], -(r.p[o[1]][2] - r.p[c[1]][2])))), "y": round(float(r.p[c[1]][1]), 2), "puntos": [[round(float(r.p[t][0]), 2), round(float(r.p[t][2]), 2)] for t in c[2]]}
    y = r.p[A[1]]; d_ = {"id": "mer_" + i, "nombre": nom, "lema": lema, "rect": [x0, z0, x1 - x0, z1 - z0], "niveles": {str(j): v for j, v in enumerate(sorted({a["y"] for a in w["amb"]}))}, "sonido": "tren" if i == "estacion" else "edificio",
        "inicio": [round(float(y[0]), 2), round(float(y[2]), 2)], "inicio_y": round(float(y[1]), 2), "equipos": {"A": eq(A, B), "B": eq(B, A)}, "captura": cap, "centro": ci, "juego": juego,
        "bombas": [] if bo is None else [{"id": t, "c": [round(float(r.p[z["c"]][0]), 2), round(float(r.p[z["c"]][2]), 2)], "y": z["y"]} for t, z in zip("AB", bo[1:])], "jugadores": [2 if tope < 12 else 4, tope], "sectores": ids,
        "cerradas": [{"s": v["s"], "c": v["c"], "y": v["y"]} for v in w["cerradas"]], "cierres": mas, "pisos": [], "rampas": [], "partes": [], "fotos": []}
    o = f"{N}/mer_{i}"; os.makedirs(o, exist_ok=True); J = lambda q, f: json.dump(q, open(f"{o}/{f}", "w"), ensure_ascii=False, separators=(",", ":"))
    J(d_, "juego.json"); J(dict(d_, ambientes=[{k: a[k] for k in ("n", "rect", "y", "ext")} for a in w["amb"]], partes=[{"c": [round(c[0], 2), round(c[1], 2)], "y0": round(c[2], 2), "t": [c[3], c[4], c[5]], "rot": c[6], "solid": 1} for c in w["choques"] if c[8] != 1]), "mapa.json")
    J({"p": [round(float(t), 2) for q in ks for t in r.p[q]], "e": [t for q in e for t in q], "c": [w["c"][q] for q in ks]}, "nav.json")


def area(w):                                                              # m² por punto: el paso de la red, medido
    p = w["p"]; q = np.unique(np.round(np.diff(np.unique(np.round(p[:, 0], 2))), 2)); return 0.25 if len(p) else 0.0


def lado(ig, z):
    """Cuando un lugar grande tiene varias zonas, cuál es: oeste, centro, este (o norte, sur)."""
    m = lambda t, e: (t["rect"][e] + t["rect"][e + 2]) / 2
    e = 0 if max(m(t, 0) for t in ig) - min(m(t, 0) for t in ig) >= max(m(t, 1) for t in ig) - min(m(t, 1) for t in ig) else 1
    o = sorted(ig, key=lambda t: m(t, e)); q = (("oeste", "norte"), ("centro", "centro"), ("este", "sur")); k = o.index(z)
    if len(o) == 2 and abs(m(o[0], e) - m(o[1], e)) > 1: return q[k * 2][e]
    return q[k][e] if len(o) == 3 and min(abs(m(o[1], e) - m(o[0], e)), abs(m(o[2], e) - m(o[1], e))) > 1 else str(ig.index(z) + 1)


def entradas(r, rc, y):
    """Por cuántos lados distintos se entra a ese rectángulo (puntos de borde agrupados a menos de 1,6 m)."""
    b = []
    for i in np.nonzero(r.act)[0]:
        x, h, z = r.p[i]
        if abs(h - y) < 0.7 and rc[0] <= x <= rc[2] and rc[1] <= z <= rc[3] and any(not (rc[0] <= r.p[v][0] <= rc[2] and rc[1] <= r.p[v][2] <= rc[3]) for v, _ in r.vec[i]): b.append(r.p[i])
    n = 0
    while b:
        n += 1; g = [b.pop()]
        for u in g: c = [v for v in b if np.linalg.norm(u - v) < 1.6]; g += c; b = [v for v in b if not any(v is t for t in c)]
    return n


if __name__ == "__main__":
    a = sys.argv[1:]; ver = bool(a) and a[0] == "mirar"
    for i in (a[1:] if ver else a) or ARENAS: armar(i, not ver)
