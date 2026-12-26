"""AGARRE DE PISTOLAS Y REVÓLVERES EN 3.ª PERSONA: apoya las dos manos de CADA operador en cada arma con COLISIÓN (el resolver de 1.ª persona, con la mano del cuerpo).
  blender -b --python resolver_operador.py -- <carpeta de preparar_manos> <carpeta de exportar_armas> <salida.json> <cuerpo,cuerpo> [arma,arma]
La colisión existe sólo acá: al juego va la pose (data/agarres_op.json, juntar_operador.py) y nada más.
Por cuerpo y arma: r / l = 12 números (base por filas y origen) del hueso Hand en el espacio del arma; rd / ld = 15 giros (cuaternión x y z w) de Thumb1…3, Index1…3,
Middle1…3, Ring1…3, Pinky1…3 respecto de su padre; rg = los 3 del índice en el gatillo."""
import sys, json, os, pickle, importlib.util
import numpy as np
from mathutils import Matrix
OP, AR, SAL, CU = sys.argv[sys.argv.index("--") + 1:][:4]; SOLO = sys.argv[sys.argv.index("--") + 1:][4:]
AQUI = os.path.dirname(os.path.abspath(__file__)); RES = AQUI + "/../brazos_1p/resolver_agarre.py"
def cargar(carpeta, nombre):
    sys.argv = ["x", "--", carpeta, AR, "-"]; sp = importlib.util.spec_from_file_location(nombre, RES); m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m)
    m.C = np.load(carpeta + "/esqueleto.npz")["C"]; return m
ES = np.diag([-1.0, 1, 1, 1])
def huesos(m, xf, d, izq):
    """Pose resuelta → transform de la mano y giros de los huesos de verdad del operador (la izquierda vuelve del espejo)."""
    M = m.pose(xf, d) @ m.C
    if izq: M = ES @ M @ ES
    q = []
    for i in range(m.MANO + 1, len(m.NOM)):
        w = Matrix((np.linalg.inv(M[m.PAD[i]]) @ M[i])[:3, :3].tolist()).to_quaternion(); q += [round(v, 4) for v in (w.x, w.y, w.z, w.w)]
    h = M[m.MANO]; return [round(float(v), 5) for v in h[:3, :3].ravel()] + [round(float(v), 5) for v in h[:3, 3]], q
def resolver(R, L, id, a):
    T = R.orientar(id, np.fromfile("%s/%s.bin" % (AR, id), np.float32).reshape(-1, 3, 3).astype(float)); A = R.Arma(T); aj = R.AJUSTES.get(id, {}); g = a["grip"]
    y0, y1 = aj.get("y") or R.AGA.get(id, {}).get("empunadura") or (g[1] + 0.012, g[1] - 0.055); z = aj.get("z", g[2]); zc = z + 0.01; R.TECHO[0] = L.TECHO[0] = min(a["sight"][1] - 0.004, a["muzzle"][1] + 0.004)
    F = R.Campo(T, (-0.075, min(y1, y0 - 0.09) - 0.03, zc - 0.13), (0.085, y0 + 0.075, zc + 0.13), id + "_r")
    guarda = "%s/der_%s_%s.pkl" % (OP, R.CUERPO, id)          # la derecha ya resuelta: para rehacer sólo la de apoyo sin esperar
    if os.path.exists(guarda): xf, d, ag, geo, c = pickle.load(open(guarda, "rb"))
    else: xf, d, ag, geo, c = R.puno(A, F, y0, y1, z, aj.get("oblicua", 13.0), R.sube(id, aj), aj.get("pulgar", [0.05, -0.22, -1])); pickle.dump((xf, d, ag, geo, c), open(guarda, "wb"))
    yh = geo[3] - 0.010; tr = np.array(aj["gatillo"]) if "gatillo" in aj else R.gatillo(A, yh, np.polyval(geo[1], yh)); gat = R.poner_indice(F, xf, d, tr + [0.000, -0.001, -0.003], True)
    c_ = A.P[(np.abs(A.P[:, 1] - (tr[1] + 0.022)) < 0.006) & (np.abs(A.P[:, 2] - (tr[2] - 0.02)) < 0.02)]
    d.update(R.poner_indice(F, xf, d, np.array([(c_[:, 0].max() if len(c_) else 0.015) + 0.0015, min(tr[1] + 0.018, R.TECHO[0] - 0.016), tr[2] - 0.024]), False))
    # la de apoyo, en el espejo, contra el arma y contra la mano que dispara
    E_ = np.array([-1, 1, 1.0]); TE = (T * E_)[:, [0, 2, 1]]; lo, hi = (-0.095, geo[3] - 0.15, zc - 0.13), (0.085, geo[3] + 0.07, zc + 0.13); P = 0
    PV = R.piel(R.pose(xf, {**d, **gat}), np.arange(len(R.V))) * E_; tm = PV[R.G["F"][:, [0, 2, 1]]]
    FL = L.Dos(L.Campo(TE, lo, hi, id + "_l"), L.Campo(tm, lo, hi)); x2, d2, c2 = L.envuelve(FL, geo)
    r, rd = huesos(R, xf, d, False); _, rg = huesos(R, xf, {**d, **gat}, False); l, ld = huesos(L, x2, d2, True); mr, ml = R.medir(F, xf, d), L.medir(FL, x2, d2)
    print("AGARRE %-9s %-11s der palma %4.1f mete %4.1f %s costo %6.1f | izq palma %4.1f mete %4.1f %s costo %6.1f" % (R.CUERPO, id, *mr, c, *ml, c2), flush=True)
    return {"r": r, "rd": rd, "rg": rg[12:24], "l": l, "ld": ld, "med": [list(mr), list(ml), round(float(c), 1), round(float(c2), 1)]}
out = {}
for cu in CU.split(","):
    R, L = cargar("%s/%s_R" % (OP, cu), "der"), cargar("%s/%s_L" % (OP, cu), "izq"); R.CUERPO = cu; out[cu] = {}
    for id in (SOLO[0].split(",") if SOLO else sorted(k for k, v in R.ARMAS.items() if v["apoyo"] == "pistol")):
        out[cu][id] = resolver(R, L, id, R.ARMAS[id]); json.dump(out, open(SAL, "w"))
