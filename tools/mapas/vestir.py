"""DECORADOR de la torre (0.99.9b): llena paredes, rincones y centros SIN tapar puertas, pasos ni muebles que se revisan. Prueba cada lugar con las mismas
reglas que validar.py (cuerpo de 0,36 m, pasos de ~1 m, nada encerrado) y se queda con el que llena el hueco más grande.
Pedido del dueño (25/12/2026): «al ingresar me tienen que dar ganas de explorar»: cada sala está COMPLETA y es creíble (cuartos y oficinas de
personas de verdad), con algo iluminado que se ve desde la puerta. Sin rastros por el piso (pedido expreso). La receta de cada módulo está en recetas.py."""
import inspect, math
import numpy as np
from scipy import ndimage as ndi
import muebles as F
import vida as V
from piezas import B, C, E, SG, T_, INV, DB
from vida import CAL
PASO, RADIO, ALTO = 0.1, 0.36, 1.74
FUERA = {"pared", "dintel", "vidrio", "losa", "techo_losa", "zocalo", "piso_pintado", "techo", "marco", "piso"}
ESTR = FUERA | {"luminaria", "escalon", "zanca", "baranda", "ventana", "cartel", "bajo_escalera", "estructura", "contenedor", "cano", "cuadro", "llave_luz", "cortina", "papel"}
LUNA = (0.42, 0.58, 1.0)

def _huella(p, pad, XS, ZS, rx, rz, NX, NZ):
    cx, cz = p["c"]; w, _, d = p["t"]; r = math.radians(p.get("rot", 0)); cs, sn = math.cos(r), math.sin(r); hw, hd = max(w / 2 + pad, 0.03), max(d / 2 + pad, 0.03)
    ex, ez = abs(hw * cs) + abs(hd * sn), abs(hw * sn) + abs(hd * cs); i0, i1 = max(0, int((cx - ex - rx) / PASO)), min(NX - 1, int((cx + ex - rx) / PASO) + 1); j0, j1 = max(0, int((cz - ez - rz) / PASO)), min(NZ - 1, int((cz + ez - rz) / PASO) + 1)
    if i0 > i1 or j0 > j1: return None
    X, Z = np.meshgrid(XS[i0:i1 + 1] - cx, ZS[j0:j1 + 1] - cz); lx, lz = X * cs + Z * sn, -X * sn + Z * cs
    return (slice(j0, j1 + 1), slice(i0, i1 + 1)), (((lx / hw) ** 2 + (lz / hd) ** 2 <= 1) if p["s"] in ("cyl", "sph") else (np.abs(lx) <= hw) & (np.abs(lz) <= hd))

class Deco:
    def __init__(s, M, y=0.0, libre=0.40):
        s.M, s.y, s.min_libre, s.r = M, y, libre, M.rnd; s.rx, s.rz, w, d = M.rect; s.NX, s.NZ = int(round(w / PASO)), int(round(d / PASO)); s.XS, s.ZS = s.rx + (np.arange(s.NX) + 0.5) * PASO, s.rz + (np.arange(s.NZ) + 0.5) * PASO
        z = lambda: np.zeros((s.NZ, s.NX), bool); s.O, s.N, s.no, s.piso, s.prop, s.boca = z(), z(), z(), z(), z(), z(); s.visto = 0; s.nb = 0; s.cajas = np.zeros((0, 6)); s.puestos = {}; s.fallo = []; s.medidas = {}
        for f in M.pisos:
            if abs(f["y"] - y) < 0.05: s.piso[s.sl(f["x"], f["z"], f["x"] + f["w"], f["z"] + f["d"])] = True
        s.puertas = [a for a in M.accesos if abs(a["y"] - y) < 0.1]
        for a in s.puertas:
            x, z_, w = a["c"][0], a["c"][1], a["w"] / 2 + 0.08; s.no[s.sl(x - w, z_ - 1.4, x + w, z_ + 1.4) if a["ori"] == "h" else s.sl(x - 1.4, z_ - w, x + 1.4, z_ + w)] = True; s.boca[s.sl(x - 0.6, z_ - 0.6, x + 0.6, z_ + 0.6)] = True
        for x, z_ in [q for e in getattr(M, "equipos", {}).values() if abs(e["y"] - y) < 0.1 for q in e["puntos"]] + [(q[0], q[1]) for q in getattr(M, "reaparecer", []) if abs(q[2] - y) < 0.1]: s.no[s.sl(x - 0.55, z_ - 0.55, x + 0.55, z_ + 0.55)] = True   # donde aparece la gente no se pone nada
        s.vent = [(p["c"][0], p["c"][1], p["t"], p["y0"], p["y0"] + p["t"][1]) for p in M.partes if p.get("tag") == "ventana" and "t" in p and abs(p["y0"] - y) < 2.6]
        s.por = [0, 0, 0, 0]; s.nuevo(); s.pas0 = s.pasos(s.L); s.suelt = s.suelt0 = int((s.L & ~s.main(s.L)).sum())
    def sl(s, x0, z0, x1, z1): return (slice(max(0, int(round((z0 - s.rz) / PASO))), max(0, int(round((z1 - s.rz) / PASO)))), slice(max(0, int(round((x0 - s.rx) / PASO))), max(0, int(round((x1 - s.rx) / PASO)))))
    def nuevo(s):
        """Anota lo que se agregó al mapa desde la última vez."""
        l = []
        for p in s.M.partes[s.visto:]:
            if p["s"] == "seg": a, b = p["a"], p["b"]; l.append((min(a[0], b[0]) - 0.02, max(a[0], b[0]) + 0.02, min(a[2], b[2]) - 0.02, max(a[2], b[2]) + 0.02, min(a[1], b[1]), max(a[1], b[1]))); continue
            if "c" not in p or "t" not in p: continue
            t = p.get("tag", ""); r = math.radians(p.get("rot", 0)); cs, sn = abs(math.cos(r)), abs(math.sin(r)); w, h, d = p["t"]; ex, ez = (w * cs + d * sn) / 2, (w * sn + d * cs) / 2
            if t not in FUERA: l.append((p["c"][0] - ex, p["c"][0] + ex, p["c"][1] - ez, p["c"][1] + ez, p["y0"], p["y0"] + h))
            y0, y1 = p["y0"] - s.y, p["y0"] + h - s.y
            if y0 < ALTO and y1 > 0.05 and p.get("solid"):
                q = _huella(p, RADIO, s.XS, s.ZS, s.rx, s.rz, s.NX, s.NZ)
                if q: s.N[q[0]] |= q[1]
                q = _huella(p, 0.0, s.XS, s.ZS, s.rx, s.rz, s.NX, s.NZ)
                if q: s.O[q[0]] |= q[1]
            if t not in ESTR and y0 < 2.3 and y1 > 0.06:
                q = _huella(p, 0.0, s.XS, s.ZS, s.rx, s.rz, s.NX, s.NZ)
                if q: s.O[q[0]] |= q[1]; s.prop[q[0]] |= q[1]
        s.visto = len(s.M.partes); s.cajas = np.concatenate([s.cajas, np.array(l).reshape(-1, 6)]) if l else s.cajas
        for b in getattr(s.M, "botines", [])[s.nb:]:
            if abs(b["c"][1] - s.y) > 1.9: continue
            a = math.radians(b["r"]); fx, fz = -math.sin(a), math.cos(a); u = b["d"][2] / 2 + 0.42; x, z = b["c"][0] + fx * u, b["c"][2] + fz * u; h = min(0.45, max(0.25, b["d"][0] / 2 - 0.05)); ex, ez = (h if abs(fz) > 0.7 else 0.42), (0.42 if abs(fz) > 0.7 else h); s.no[s.sl(x - ex, z - ez, x + ex, z + ez)] = True
        s.nb = len(getattr(s.M, "botines", [])); s.L = s.piso & ~s.N
    def main(s, L):
        lab, k = ndi.label(L, np.ones((3, 3)))
        if not k: return L
        for (px, py, pz) in getattr(s.M, "portales", []):
            v = lab[s.sl(px - 0.8, pz - 0.6, px + 0.8, pz + 0.6)]; v = v[v > 0]
            if len(v) and abs(py - s.y) < 0.3: return lab == np.bincount(v).argmax()
        return lab == np.bincount(lab[lab > 0]).argmax()
    def pasos(s, L):
        ero, dil = (lambda m: ndi.binary_erosion(m, border_value=0)), ndi.binary_dilation; an = dil(dil(ero(ero(L)))); f = L & ~an; return f & ((np.roll(an, 3, 0) & np.roll(an, -3, 0)) | (np.roll(an, 3, 1) & np.roll(an, -3, 1))) & ~s.boca
    def prueba(s, F_, R_):
        """¿Se puede poner algo en F_ (x0, z0, x1, z1) sin romper el paso?"""
        x0, z0, x1, z1 = F_; g = s.sl(x0 - RADIO, z0 - RADIO, x1 + RADIO, z1 + RADIO); L = s.L.copy(); L[g] = False; m = s.main(L)
        if int((L & ~m).sum()) > s.suelt + 5 or int((L & ~m).sum()) > s.suelt0 + 70: return s.mal(0)
        for a in s.puertas:
            if not m[s.sl(a["c"][0] - 0.15, a["c"][1] - 0.15, a["c"][0] + 0.15, a["c"][1] + 0.15)].any(): return s.mal(1)
        if R_ is not None:
            q = s.sl(R_.x0 + 0.1, R_.z0 + 0.1, R_.x1 - 0.1, R_.z1 - 0.1)
            if m[q].mean() < s.min_libre * (0.75 if (R_.x1 - R_.x0) * (R_.z1 - R_.z0) < 24 else 1.0): return s.mal(2)
        return not (s.pasos(L) & ~s.pas0).any() or s.mal(3)
    def prueba_real(s, f, x, z, r, k):
        """Lo pone de verdad y vuelve a medir: si entre sus propias patas quedó un paso angosto o un hueco encerrado, lo saca."""
        M = s.M; est = M.rnd.getstate(); la = {n: len(v) for n, v in M.__dict__.items() if isinstance(v, list)}; g = (s.O.copy(), s.N.copy(), s.no.copy(), s.prop.copy(), s.L, s.visto, s.nb, s.cajas)
        f(M, x, z, s.y, r, **k); s.nuevo(); lo = int((s.L & ~s.main(s.L)).sum()); P_ = s.pasos(s.L)
        if lo <= s.suelt + 5 and not (P_ & ~s.pas0).any(): s.suelt = lo; s.pas0 = P_ | s.pas0; s.ult = (x, z, r); return True
        for n, v in M.__dict__.items():
            if isinstance(v, list): del v[la.get(n, 0):]
        M.rnd.setstate(est); s.O, s.N, s.no, s.prop, s.L, s.visto, s.nb, s.cajas = g; return s.mal(3)
    def mal(s, k): s.por[k] += 1; return False
    def hay_pared(s, l, lin, u0, u1, hs=(0.25,)):
        """¿Hay pared de verdad detrás? (dos salas abiertas entre sí comparten una línea sin pared)."""
        hz = l in "NS"
        if not hasattr(s, "par"): s.par = np.array([(p["c"][0] - p["t"][0] / 2, p["c"][0] + p["t"][0] / 2, p["c"][1] - p["t"][2] / 2, p["c"][1] + p["t"][2] / 2, p["y0"], p["y0"] + p["t"][1]) for p in s.M.partes if p.get("tag") == "pared" and "t" in p and p["s"] == "box"]).reshape(-1, 6)
        c = s.par; ix = (0, 1, 2, 3) if hz else (2, 3, 0, 1); c = c[(c[:, ix[2]] < lin + 0.12) & (c[:, ix[3]] > lin - 0.12)]
        for u in np.linspace(u0 + 0.04, u1 - 0.04, max(3, int((u1 - u0) / 0.3) + 2)):
            q = c[(c[:, ix[0]] <= u) & (c[:, ix[1]] >= u)]
            if not all(((q[:, 4] <= s.y + h) & (q[:, 5] >= s.y + h)).any() for h in hs): return False
        return True
    def ventana_en(s, x, z, u0, u1, ori, y0, y1):
        for (a, b, t, v0, v1) in s.vent:
            if ori == "h" and abs(b - z) < 0.3 and t[0] > t[2] and u0 < a + t[0] / 2 + 0.06 and u1 > a - t[0] / 2 - 0.06 and y0 < v1 + 0.05 and y1 > v0 - 0.02: return True
            if ori == "v" and abs(a - x) < 0.3 and t[2] > t[0] and u0 < b + t[2] / 2 + 0.06 and u1 > b - t[2] / 2 - 0.06 and y0 < v1 + 0.05 and y1 > v0 - 0.02: return True
        return False
    def lugares(s, R_, w, d, h, donde):
        o = []; m = 0.115
        if donde in ("pared", "N", "S", "E", "O", "esquina"):
            for l in "NSOE":
                if donde in "NSOE" and donde != l: continue
                hz = l in "NS"; a, b = (R_.x0, R_.x1) if hz else (R_.z0, R_.z1); us = np.arange(a + m + w / 2 + 0.01, b - m - w / 2, 0.1)
                if donde == "esquina": us = [a + m + w / 2 + 0.03, b - m - w / 2 - 0.03]
                for u in us:
                    lin = {"N": R_.z0, "S": R_.z1, "O": R_.x0, "E": R_.x1}[l]
                    if not s.hay_pared(l, lin, u - w / 2, u + w / 2): continue
                    if h and s.ventana_en(lin, lin, u - w / 2, u + w / 2, "h" if hz else "v", s.y, s.y + h): continue
                    x, z, _, rot = getattr(R_, l)(float(u), d); o.append((x, z, rot))
        else:
            for x in np.arange(R_.x0 + 0.95 + w / 2, R_.x1 - 0.95 - w / 2 + 0.01, 0.2):
                for z in np.arange(R_.z0 + 0.95 + d / 2, R_.z1 - 0.95 - d / 2 + 0.01, 0.2): o.append((float(x), float(z), 0))
            for x in np.arange(R_.x0 + 0.95 + d / 2, R_.x1 - 0.95 - d / 2 + 0.01, 0.2):
                for z in np.arange(R_.z0 + 0.95 + w / 2, R_.z1 - 0.95 - w / 2 + 0.01, 0.2): o.append((float(x), float(z), 90))
        return o
    def medir(s, f, k, /):
        """Lo que ocupa un mueble (ancho, fondo, alto, bajo) poniéndolo en un mapa de prueba y sacándolo."""
        M = s.M; c = (getattr(f, "__name__", "?"), id(f) if "lambda" in f.__name__ else 0, repr(sorted(k.items())))
        if c in s.medidas: return s.medidas[c]
        est = M.rnd.getstate(); largos = {n: len(v) for n, v in M.__dict__.items() if isinstance(v, (list, dict))}; n0 = len(M.partes); f(M, 0.0, 0.0, 0.0, 0.0, **k); w = d = 0.1; h, b = 0.0, 0.0
        for p in M.partes[n0:]:
            if p["s"] == "seg": A, B_ = p["a"], p["b"]; w, d, h = max(w, abs(A[0]), abs(B_[0])), max(d, abs(A[2]), abs(B_[2])), max(h, A[1], B_[1]); continue
            if "t" not in p or "c" not in p: continue
            if p["y0"] + p["t"][1] < 0.06 and p["y0"] > -0.02 and p.get("tag") != "cuadro": continue
            r = math.radians(p.get("rot", 0)); cs, sn = abs(math.cos(r)), abs(math.sin(r)); a, e, g = p["t"]; w, d = max(w, abs(p["c"][0]) + (a * cs + g * sn) / 2), max(d, abs(p["c"][1]) + (a * sn + g * cs) / 2); h, b = max(h, p["y0"] + e), min(b, p["y0"])
        for n, v in list(M.__dict__.items()):
            if isinstance(v, list) and n in largos: del v[largos[n]:]
            elif isinstance(v, list): del v[:]
        M.rnd.setstate(est); s.medidas[c] = (2 * w + 0.02, 2 * d + 0.02, h, b); return s.medidas[c]
    def p(s, sala, f, /, donde="pared", cerca=None, n=1, rot=None, **k):
        """Pone un mueble en la sala, donde mejor llene. cerca = (x, z): lo más cerca posible de ahí. frente: metros libres que pide adelante."""
        R_ = s.M.H[sala]; bien = 0; w, d, h, _ = s.medir(f, k)
        for _ in range(n):
            ac = (s.O | s.no | ~s.piso).astype(np.int32).cumsum(0).cumsum(1); ac = np.pad(ac, ((1, 0), (1, 0))); dt = ndi.distance_transform_edt(~(s.prop | (s.no & ~s.O))) * PASO; c = []
            for (x, z, r) in s.lugares(R_, w, d, h, donde):
                r = r if rot is None or donde != "centro" else (r + rot) % 360; g = r % 180 > 45; ex, ez = (d if g else w) / 2, (w if g else d) / 2; q = s.sl(x - ex + 0.05, z - ez + 0.05, x + ex - 0.05, z + ez - 0.05); j0, j1, i0, i1 = q[0].start, min(q[0].stop, s.NZ), q[1].start, min(q[1].stop, s.NX)
                if j1 <= j0 or i1 <= i0 or ac[j1, i1] - ac[j0, i1] - ac[j1, i0] + ac[j0, i0]: continue
                v = min(2.2, float(dt[min(s.NZ - 1, int((z - s.rz) / PASO)), min(s.NX - 1, int((x - s.rx) / PASO))])) + s.r.random() * 0.4 if cerca is None else -math.hypot(x - cerca[0], z - cerca[1]); c.append((v, x, z, r, ex, ez))
            c.sort(key=lambda q: -q[0]); hecho = False; s.por = [0, 0, 0, 0]
            for (v, x, z, r, ex, ez) in c[:36 if cerca is None else 90]:
                if s.prueba((x - ex, z - ez, x + ex, z + ez), R_) and s.prueba_real(f, x, z, r, k): hecho = True; break
            bien += hecho
            if not hecho: s.fallo.append("%s: no entra %s (%s)" % (sala, getattr(f, "__name__", "?"), "no hay lugar" if not c else "suelta %d, puerta %d, lleno %d, angosto %d de %d" % (*s.por, len(c)))); break
        return bien
    def fijo(s, sala, f, x, z, rot=0, /, **k):
        w, d, _, _ = s.medir(f, k); g = rot % 180 > 45; ex, ez = (d if g else w) / 2, (w if g else d) / 2; q = s.sl(x - ex + 0.06, z - ez + 0.06, x + ex - 0.06, z + ez - 0.06)
        if s.O[q].any() or s.no[q].any() or not s.prueba((x - ex, z - ez, x + ex, z + ez), s.M.H.get(sala)): s.fallo.append("%s: no va %s en (%.1f, %.1f)%s" % (sala, getattr(f, "__name__", "?"), x, z, " ocupado" if s.O[q].any() else " puerta/botín" if s.no[q].any() else " cierra el paso")); return False
        return s.prueba_real(f, x, z, rot, k)
    def pared_libre(s, l, R_, u, w, y0, y1, fondo=0.34):
        hz = l in "NS"; lin = {"N": R_.z0, "S": R_.z1, "O": R_.x0, "E": R_.x1}[l]; sg = 1 if l in "NO" else -1
        for a in s.puertas:
            if (a["ori"] == "h") != hz or abs((a["c"][1] if hz else a["c"][0]) - lin) > 0.2: continue
            if abs((a["c"][0] if hz else a["c"][1]) - u) < w / 2 + a["w"] / 2 + 0.12 and y0 < a["alto"] + 0.12: return False
        if s.ventana_en(lin, lin, u - w / 2, u + w / 2, "h" if hz else "v", s.y + y0, s.y + y1): return False
        if not s.hay_pared(l, lin, u - w / 2, u + w / 2, (y0 + 0.05, (y0 + y1) / 2, y1 - 0.05)): return False
        a0, a1 = sorted((lin + sg * 0.09, lin + sg * fondo)); c = s.cajas; ix = (0, 1, 2, 3) if hz else (2, 3, 0, 1)
        return not ((c[:, ix[0]] < u + w / 2 + 0.03) & (c[:, ix[1]] > u - w / 2 - 0.03) & (c[:, ix[2]] < a1) & (c[:, ix[3]] > a0) & (c[:, 4] < s.y + y1 + 0.02) & (c[:, 5] > s.y + y0 - 0.02)).any()
    def c(s, sala, f, y0, /, lado=None, n=1, cerca=None, **k):
        """Cuelga algo en una pared libre: f(M, x, z, y, rot)."""
        R_ = s.M.H[sala]; bien = 0; w, _, alto, bajo = s.medir(f, k)
        for _ in range(n):
            o = []
            for l in (lado or "NSOE"):
                a, b = (R_.x0, R_.x1) if l in "NS" else (R_.z0, R_.z1)
                for u in np.arange(a + 0.2 + w / 2, b - 0.2 - w / 2 + 0.001, 0.15):
                    u = float(u); x, z, y, rot = getattr(R_, "p" + l)(u, s.y + y0); q = s.puestos.get((sala, l), []); v = min([abs(u - e) for e in q] + [3.0]) + s.r.random() * 0.9 - 0.5 * len(q) if cerca is None else -math.hypot(x - cerca[0], z - cerca[1]); o.append((v, l, u, x, z, y, rot))
            o.sort(key=lambda q: -q[0]); hecho = False
            for (v, l, u, x, z, y, rot) in o:
                if s.pared_libre(l, R_, u, w, y0 + bajo, y0 + alto): f(s.M, x, z, y, rot, **k); s.puestos.setdefault((sala, l), []).append(u); s.nuevo(); hecho = True; break
            bien += hecho
            if not hecho: break
        return bien
    def afiches(s, sala, *ns, y0=None, marco=None, k=1.0, lado=None, cerca=None):
        """Láminas y cuadros a la altura de los ojos; los que tienen marco son pinturas."""
        from kit import DIBUJOS
        for n in ns:
            a, b = DIBUJOS[n][0] * k, DIBUJOS[n][1] * k
            def afiche(M, x, z, y, rot, n=n, a=a, b=b): V.afiche(M, x, z, y, rot, n, a, b, marco)
            s.c(sala, afiche, (1.62 - b / 2) if y0 is None else y0, lado, 1, cerca)
    def pano(s, sala, lado, n, h=2.94):
        """Reviste los tramos ciegos de una pared (listones, empapelado o pintura)."""
        R_ = s.M.H[sala]; hz = lado in "NS"; lin = {"N": R_.z0, "S": R_.z1, "O": R_.x0, "E": R_.x1}[lado]; a, b = (R_.x0 + 0.09, R_.x1 - 0.09) if hz else (R_.z0 + 0.09, R_.z1 - 0.09); hu = []
        for q in s.puertas:
            if (q["ori"] == "h") == hz and abs((q["c"][1] if hz else q["c"][0]) - lin) < 0.2: u = q["c"][0] if hz else q["c"][1]; hu.append((u - q["w"] / 2 - 0.09, u + q["w"] / 2 + 0.09))
        for (x, z, t, v0, v1) in s.vent:
            if abs((z if hz else x) - lin) < 0.3 and (t[0] > t[2]) == hz: u, w = (x, t[0]) if hz else (z, t[2]); hu.append((u - w / 2 - 0.09, u + w / 2 + 0.09))
        cur = a
        for (u0, u1) in sorted(hu) + [(b, b)]:
            if u0 - cur > 0.35 and s.hay_pared(lado, lin, cur, u0, (0.3, 1.6, 2.8)): x, z, y, rot = getattr(R_, "p" + lado)((cur + u0) / 2, s.y); V.panel(s.M, x, z, rot, u0 - cur, n, h, y)
            cur = max(cur, u1)
    def suelo(s, sala, f, n=1, /, borde=0.4, cerca=None, r_=1.2, **k):
        """Cosas chatas tiradas en el piso (no traban): en lugares libres, no encima de muebles."""
        R_ = s.M.H[sala]; g = s.sl(R_.x0 + borde, R_.z0 + borde, R_.x1 - borde, R_.z1 - borde); m = np.zeros_like(s.O); m[g] = True; m &= s.piso & ~s.no & ~ndi.binary_dilation(s.O, iterations=2); J = np.argwhere(m)
        if cerca is not None and len(J): D = np.hypot(s.XS[J[:, 1]] - cerca[0], s.ZS[J[:, 0]] - cerca[1]); J = J[D <= max(r_, D.min() + 0.1)]
        for _ in range(n):
            if not len(J): return
            j, i = J[s.r.randrange(len(J))]; q = list(inspect.signature(f).parameters); g = dict(k)
            if "rot" in q and "rot" not in g: g["rot"] = s.r.uniform(0, 360)
            if "y" in q: g["y"] = s.y
            f(s.M, float(s.XS[i]), float(s.ZS[j]), **g)
        s.nuevo()
    def foco(s, e=24, c=CAL, lej=0.7):
        """Luz propia sobre lo último que se puso: es lo que se ve desde la puerta y da ganas de acercarse."""
        x, z, r = s.ult; a = math.radians(r); F.foco_techo(s.M, x - math.sin(a) * lej, z + math.cos(a) * lej, s.y + 3.0, e, c, 70); s.nuevo()
    def techos(s, sala, rej=1, det=1, c=2.98, k=1):
        R_ = s.M.H[sala]; lu = [q for q in s.M.partes if q.get("tag") in ("luminaria", "cano") and "c" in q and "t" in q and q["y0"] > s.y + 2.3]; o = []
        for x in np.arange(R_.x0 + 0.7, R_.x1 - 0.65, 0.3):
            for z in np.arange(R_.z0 + 0.7, R_.z1 - 0.65, 0.3): o.append((min([max(abs(q["c"][0] - x) - q["t"][0] / 2, abs(q["c"][1] - z) - q["t"][2] / 2) for q in lu] + [2.0]), float(x), float(z)))
        s.r.shuffle(o); ps = []
        for i in range(rej + det):
            b = [q for q in o if q[0] > (0.42 if i < rej else 0.15) and all(math.hypot(q[1] - a, q[2] - e) > 1.6 for a, e in ps)]
            if not b: return
            _, x, z = b[0]; ps.append((x, z)); V.rejilla(s.M, x, z, s.y + c, k) if i < rej else V.detector(s.M, x, z, s.y + c)
    def ventanas(s, sala, que="cortinas", m="cortina_crema", luna=70, abierta=0.6, k=1):
        """Cortinas o persianas en las ventanas a la calle y la luna entrando por ellas."""
        R_ = s.M.H[sala]
        for (x, z, t, v0, v1) in s.vent:
            for l, lin, hz in (("N", R_.z0, True), ("S", R_.z1, True), ("O", R_.x0, False), ("E", R_.x1, False)):
                u, w = (x, t[0]) if hz else (z, t[2]); a, b = (R_.x0, R_.x1) if hz else (R_.z0, R_.z1)
                if abs((z if hz else x) - lin) > 0.25 or not a < u < b or (t[0] > t[2]) != hz: continue
                if not (abs(lin) > 12.9 if hz else lin > 29.9): continue                    # sólo las que dan afuera
                R_.calle = True; px, pz, y, rot = getattr(R_, "p" + l)(u, s.y); w2 = min(w, 2 * (u - a) - 0.5, 2 * (b - u) - 0.5)
                libre = s.pared_libre(l, R_, u, 0.3, 0.05, v0 - s.y - 0.1, 0.42)
                if que == "cortinas": V.cortinas(s.M, px, pz, rot, w2, 2.72, m, abierta) if libre else V.persiana(s.M, px, pz, rot, w, v1 - s.y - 0.55, v1 - s.y + 0.02, k)
                elif que == "persiana": V.persiana(s.M, px, pz, rot, w, v1 - s.y - s.r.choice([0.45, 0.7, 0.95]), v1 - s.y + 0.02, k)
                if luna:
                    nx, nz = {"N": (0, 1), "S": (0, -1), "E": (-1, 0), "O": (1, 0)}[l]; s.M.luz("spot", px - nx * 5.5 + nz * 1.2, pz - nz * 5.5 + nx * 1.2, s.y + 6.4, luna, list(LUNA), 16, a=[px + nx * 2.4, s.y, pz + nz * 2.4], cono=36, sigue=1)
        s.nuevo()
    def base(s, sala, tema="oficina", rej=1, k=1, ench=2):
        s.techos(sala, rej, 1, k=k); s.c(sala, V.enchufe, 0.3, n=ench)
    def salidas(s, x=6.0):
        for z in (-6.5, 6.5): V.salida(s.M, x + 0.09, z, s.y + 2.62, 270)

# Lo que tiene un cuarto de verdad (dueño, 25/12/2026: «cuartos de humanos reales»): cada grupo pide al menos uno de sus muebles.
BASICO = {
    "oficina": ["escritorio cubiculo consola mesa_reunion", "silla_of silla", "archivador estanteria biblioteca comoda", "tacho", "impresora biblioteca vitrina rack pizarra"],
    "dormitorio": ["cama", "mesita", "ropero", "comoda escritorio mueble_tv", "espejo_pie cuadro", "alfombra", "cortinas persiana"],
    "living": ["sofa", "mesa_ratona", "mueble_tv", "alfombra", "lampara_pie lampara_arco", "biblioteca comoda vitrina", "cuadro", "cortinas persiana"],
    "cocina": ["mesada", "heladera", "cocina mesada", "tacho", "mesa_comer _mesita_cafe isla_cocina"],
    "baño": ["inodoro", "lavatorio"], "reunion": ["mesa_reunion", "silla_of", "pantalla_pared", "pizarra"],
}
def basicos(M, tipos):
    """Dice qué mueble básico le falta a cada cuarto (M.hechos lo anotan muebles.py y vida.py)."""
    o = []
    for n, t in tipos.items():
        R_ = M.H[n]; hay = {f for (f, x, z) in getattr(M, "hechos", []) if R_.x0 - 0.05 <= x <= R_.x1 + 0.05 and R_.z0 - 0.05 <= z <= R_.z1 + 0.05}
        o += ["%s: falta %s" % (n, g.replace(" ", " / ")) for g in BASICO[t] if not hay & set(g.split()) and not (g.startswith("cortinas") and not getattr(R_, "calle", False))]
    return o
def vestir(M):
    from recetas import RECETAS
    if M.id not in RECETAS: return
    f, tipos = RECETAS[M.id]; d = Deco(M); f(d); l = d.fallo + basicos(M, tipos); print("   vestido: " + ("\n            ".join(l) if l else "todo entró y no falta nada básico"))
