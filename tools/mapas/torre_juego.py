"""Datos de Nightfall para el juego: de assets/mapas/nf_<módulo>/mapa.json (lo que se hornea, pesado) saca assets/mapas/nightfall/<módulo>/modulo.json
(sólo lo que se usa jugando: choques, pisos, rampas, ambientes, botín, puertas, llaves de luz) y copia nav.json. El paquete del mapa es assets/mapas/nightfall.
Uso: python3 tools/mapas/torre_juego.py   (después de torre.py + validar.py; lo horneado lo agrega preparar.py en la misma carpeta, h/)"""
import math, json, os, shutil
import numpy as np
import torre
AQUI = os.path.dirname(os.path.abspath(__file__)); MAPAS = os.path.join(AQUI, "..", "..", "assets", "mapas"); DST = os.path.join(MAPAS, "nightfall")
MUROS = ("pared", "dintel", "marco_mina")
def sup(p):
    m, t = p.get("m", ""), p.get("tag", "")
    if t in ("ventana", "mampara") or m.startswith("vidrio") or m == "espejo": return "glass"
    if m.startswith(("chapa", "acero", "metal")) or t in ("auto", "rack", "caja_fuerte", "baranda", "tablero", "maquina", "tanque", "andamio", "reja", "camilla", "lector", "luminaria"): return "metal"
    if m.startswith(("madera", "carton")) or t in ("mueble", "cama", "biombo", "palet", "planta", "sillon", "consola", "mostrador"): return "wood"
    return "concrete"
n = lambda x: round(float(x), 3)
CAPAS = ("Ascensor",)
def salas(d, nav):
    """Lo que una persona sabe de un cuarto apenas lo mira, para que los rivales exploren y peleen por cuartos (systems/ai/salas.gd). Por ambiente:
      v  entradas [cuarto de al lado (−1 = sale del módulo), x, z, ancho, nx, nz]  (n = hacia afuera del cuarto)      c  dónde pararse para verlo entero
      m  esquinas que hay que mirar al entrar                             r  emboscadas [x, z, entrada]: desde afuera de esa entrada no te ven y vos ves al que entra
    Sale solo de la red de caminos y de los choques: si cambian los muebles, cambia."""
    A = d["ambientes"]; P = np.array(nav["p"], float).reshape(-1, 3); E = np.array(nav["e"], int).reshape(-1, 2); am = np.full(len(P), -1); my = np.full(len(P), -1e9)
    for i, a in enumerate(A):
        x0, z0, x1, z1 = a["rect"]; k = (P[:, 0] >= x0) & (P[:, 0] <= x1) & (P[:, 2] >= z0) & (P[:, 2] <= z1) & (a["y"] <= P[:, 1] + 0.6) & (a["y"] > my); am[k] = i; my[k] = a["y"]
    C = [(p["c"][0], p["c"][1], p["t"][0] / 2, p["t"][2] / 2, math.radians(p.get("rot", 0))) for p in d["partes"] if p.get("solid") and p["s"] != "seg" and p["y0"] < 1.2 and p["y0"] + p["t"][1] > 1.35]          # lo que tapa a un hombre parado
    C = np.array(C).reshape(-1, 5); co, se = np.cos(C[:, 4]), np.sin(C[:, 4])
    def ve(a, b):
        u0, w0 = (a[0] - C[:, 0]) * co - (a[1] - C[:, 1]) * se, (a[0] - C[:, 0]) * se + (a[1] - C[:, 1]) * co; u1, w1 = (b[0] - C[:, 0]) * co - (b[1] - C[:, 1]) * se, (b[0] - C[:, 0]) * se + (b[1] - C[:, 1]) * co
        du, dw = np.where(abs(u1 - u0) < 1e-9, 1e-9, u1 - u0), np.where(abs(w1 - w0) < 1e-9, 1e-9, w1 - w0); a0, a1 = (-C[:, 2] - u0) / du, (C[:, 2] - u0) / du; b0, b1 = (-C[:, 3] - w0) / dw, (C[:, 3] - w0) / dw
        t0 = np.maximum(np.minimum(a0, a1), np.minimum(b0, b1)); t1 = np.minimum(np.maximum(a0, a1), np.maximum(b0, b1)); return not bool(((t0 <= t1) & (t1 > 0) & (t0 < 1)).any())
    X = {}
    for a, b in E:
        if am[a] == am[b]: continue
        q = (P[a] + P[b]) / 2
        for i, o in ((am[a], am[b]), (am[b], am[a])):
            if i < 0: continue
            u = (P[b] - P[a]) * (1 if i == am[a] else -1); u = (0.0, 0.0) if a == b else (float(np.sign(u[0])) if abs(u[0]) > abs(u[2]) else 0.0, float(np.sign(u[2])) if abs(u[2]) >= abs(u[0]) else 0.0)
            g = next((h for h in X.setdefault(i, []) if h[0] == o and min(math.dist(t, (q[0], q[2])) for t in h[1]) < 1.6), None)
            if g: g[1].append((q[0], q[2])); g[2].append(u)
            else: X[i].append([o, [(q[0], q[2])], [u]])
    R = []
    for i, a in enumerate(A):
        L = np.nonzero(am == i)[0]; r = {"v": [], "c": None, "m": [], "r": []}; R.append(r)
        if len(L) == 0: continue
        for o, g, u in X.get(i, []):                                          # en un paso ancho, varios puntos seguidos son una sola entrada
            c = np.mean(g, 0); s = np.sum(u, 0); nx, nz = (int(np.sign(s[0])), 0) if abs(s[0]) > abs(s[1]) else (0, int(np.sign(s[1]) or 1)); an = float(np.ptp(np.array(g)[:, 1 if nx else 0])) + 0.5
            if all(v[0] != o or math.dist(v[1:3], c) > 2.0 for v in r["v"]): r["v"].append([int(o), n(c[0]), n(c[1]), n(an), nx, nz])
        for p in d.get("portales", []):
            x0, z0, x1, z1 = a["rect"]
            if abs(p[1] - a["y"]) < 0.5 and x0 - 0.3 <= p[0] <= x1 + 0.3 and z0 - 0.3 <= p[2] <= z1 + 0.3 and d["modulo"] == "ala" and all(v[0] != -1 or math.dist(v[1:3], (p[0], p[2])) > 2.0 for v in r["v"]): r["v"].append([-1, n(p[0]), n(p[2]), 1.6, *min(((abs(p[0] - x0), (-1, 0)), (abs(p[0] - x1), (1, 0)), (abs(p[2] - z0), (0, -1)), (abs(p[2] - z1), (0, 1))))[1]])
        Q = P[L][:, [0, 2]]; r["c"] = [n(v) for v in Q[np.argmin(((Q - Q.mean(0)) ** 2).sum(1))]]; x0, z0, x1, z1 = a["rect"]
        r["m"] = [[n(x), n(z)] for x, z in ((x0 + 0.5, z0 + 0.5), (x1 - 0.5, z0 + 0.5), (x1 - 0.5, z1 - 0.5), (x0 + 0.5, z1 - 0.5))]
        if a["n"].startswith(CAPAS) or a["n"].startswith("Escalera") or (x1 - x0) * (z1 - z0) < 5 or a.get("ext"): continue
        for k, v in enumerate(r["v"]):
            V = np.array(v[1:3]); fu = [P[j][[0, 2]] for j in np.nonzero((am != i) & (np.hypot(P[:, 0] - V[0], P[:, 2] - V[1]) < 2.6) & (abs(P[:, 1] - a["y"]) < 0.5))[0]]
            fu = [f for f in fu if ve(f, V)][:14] or [V]; D = np.hypot(Q[:, 0] - V[0], Q[:, 1] - V[1]); pu = []
            for j in np.argsort(abs(D - 2.8)):
                if not 1.2 < D[j] < 7.0 or any(math.dist(Q[j], z) < 1.3 for z in pu): continue
                adentro = V + (Q[j] - V) / D[j] * 0.0
                if any(ve(f, Q[j]) for f in fu) or not ve(adentro, Q[j]): continue
                pu.append(Q[j])
                if len(pu) == 3: break
            r["r"] += [[n(z[0]), n(z[1]), k] for z in pu]
    return R
def frentes(d, nav):
    """Desde dónde se revisa cada mueble: el punto caminable del mismo cuarto más pegado a su frente (la misma cuenta que systems/torre/botin.gd frente(), que
    hecha en el teléfono tardaba lo suyo la primera vez que alguien pisaba un piso)."""
    A = d["ambientes"]; P = np.array(nav["p"], float).reshape(-1, 3)
    def amb(x, y, z):
        m, my = -1, -1e9
        for i, a in enumerate(A):
            r = a["rect"]
            if r[0] <= x <= r[2] and r[1] <= z <= r[3] and a["y"] <= y + 0.6 and a["y"] > my: m, my = i, a["y"]
        return m
    am = np.array([amb(*p) for p in P])
    for q in d.get("botines", []):
        lx, lz = q["c"][0], q["c"][2]; yaw = -math.radians(q["r"]); k = q["d"][2] * 0.5 + 0.45; de = (lx + k * math.sin(yaw), lz + k * math.cos(yaw)); mio = amb(lx, 0.0, lz)
        L = np.nonzero((abs(P[:, 1]) <= 0.6) & (abs(P[:, 0] - lx) <= 3.4) & (abs(P[:, 2] - lz) <= 3.4))[0]
        if len(L) == 0: continue
        dx, dz = P[L, 0] - lx, P[L, 2] - lz; c, s = math.cos(-yaw), math.sin(-yaw); hx, hz = dx * c + dz * s, -dx * s + dz * c
        v = np.hypot(np.maximum(abs(hx) - q["d"][0] * 0.5, 0), np.maximum(abs(hz) - q["d"][2] * 0.5, 0)) + np.hypot(P[L, 0] - de[0], P[L, 2] - de[1]) * 0.5 + (40.0 * (am[L] != mio) if mio >= 0 else 0.0)
        q["p"] = [n(x) for x in P[L[np.argmin(v)]]]
os.makedirs(DST, exist_ok=True); mods = []
for m in torre.MODULOS:
    src = os.path.join(MAPAS, "nf_" + m); d = json.load(open(os.path.join(src, "mapa.json"))); o = os.path.join(DST, m); os.makedirs(o, exist_ok=True)
    P = [[n(p["c"][0]), n(p["c"][1]), n(p["y0"]), n(p["t"][0]), n(p["t"][1]), n(p["t"][2]), n(p.get("rot", 0)), 1 if p["s"] == "cyl" or p.get("col") == "cyl" else 0, 1 if p.get("solo_jugador") else 0, sup(p), 1 if p.get("tag") in MUROS else 0]
         for p in d["partes"] if p.get("solid") and p["s"] != "seg"]
    # ambientes que son un mismo espacio (se tocan y casi no hay pared entre los dos): la luz se prende y se apaga en todos juntos
    J = []; A = d["ambientes"]
    for i in range(len(A)):
        for k in range(i + 1, len(A)):
            p, q = A[i]["rect"], A[k]["rect"]; x0, x1, z0, z1 = max(p[0], q[0]), min(p[2], q[2]), max(p[1], q[1]), min(p[3], q[3])
            if abs(A[i]["y"] - A[k]["y"]) > 0.5 or max(x1 - x0, z1 - z0) < 2.0 or min(x1 - x0, z1 - z0) > 0.05 or min(x1 - x0, z1 - z0) < -0.3: continue
            libre = 0
            for t in range(60):
                u = (t + 0.5) / 60; x, z = x0 + (x1 - x0) * u, z0 + (z1 - z0) * u; y = A[i]["y"] + 1.3
                libre += not any(abs((x - b[0]) * math.cos(math.radians(b[6])) - (z - b[1]) * math.sin(math.radians(b[6]))) < b[3] / 2 + 0.06 and abs((x - b[0]) * math.sin(math.radians(b[6])) + (z - b[1]) * math.cos(math.radians(b[6]))) < b[5] / 2 + 0.06 and b[2] <= y <= b[2] + b[4] for b in P if len(b) > 6)
            if libre > 33: J.append([i, k])
    j = {"juntos": J, "id": m, "nombre": d["nombre"], "modulo": d["modulo"], "tema": d.get("tema", ""), "choques": P, "pisos": d["pisos"], "rampas": d["rampas"], "ambientes": d["ambientes"], "zonas": [{k: z[k] for k in ("id", "n", "rect", "y")} for z in d["zonas"]]}
    for k in ("botines", "vivas", "llaves", "portales"): j[k] = d.get(k, [])
    nav_ = json.load(open(os.path.join(src, "nav.json"))); j["salas"] = salas(d, nav_) if nav_.get("p") and d["ambientes"] else []
    if nav_.get("p"): frentes(d, nav_)
    # con el doble de muebles, no el doble de botín: en los de todos los días, a veces no hay nada (botin.gd)
    comun = sum(1 for q in d.get("botines", []) if q["t"] not in ("caja_fuerte", "caja_armas", "caja_municion", "oro", "dinero", "arte")); j["lleno"] = round(min(1.0, max(0.42, 40 / max(comun, 1))), 2)
    json.dump(j, open(os.path.join(o, "modulo.json"), "w"), separators=(",", ":"), ensure_ascii=False); shutil.copyfile(os.path.join(src, "nav.json"), os.path.join(o, "nav.json")); mods.append(m)
    print("%-12s %4d choques %3d botines %3d puertas · %2d entradas %3d emboscadas · lleno %.2f · %d KB" % (m, len(P), len(j["botines"]), len(j["vivas"]), sum(len(r["v"]) for r in j["salas"]), sum(len(r["r"]) for r in j["salas"]), j["lleno"], (os.path.getsize(os.path.join(o, "modulo.json")) + os.path.getsize(os.path.join(o, "nav.json"))) // 1024))
json.dump({"modulos": mods}, open(os.path.join(DST, "modulos.json"), "w"))
