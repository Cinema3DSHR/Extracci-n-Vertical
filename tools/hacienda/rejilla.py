"""Rejilla de planta (celdas de 10 cm) para el acomodador de muebles (layout.py) y el validador de reglas (validar.py)."""
import math
import numpy as np
ALTO = 1.74                                     # cápsula del operador (systems/actor/actor.gd): radio 0,28, alto 1,74

class Rejilla:
    def __init__(self, rect, paso=0.1):
        self.x0, self.z0, w, d = rect; self.paso = paso
        self.nx, self.nz = int(round(w / paso)), int(round(d / paso))
    def vacia(self): return np.zeros((self.nz, self.nx), bool)
    def bloquea(self, p):
        """Pieza sólida a la altura del cuerpo (corta el paso)."""
        if not p.get("solid") or p["s"] == "roca": return False
        return p["y0"] < ALTO and p["y0"] + p["t"][1] > 0.25
    def estorba(self, p):
        """Para acomodar muebles: cualquier pieza a la altura del cuerpo, sólida o no (alfombras y lo que está en el techo no cuentan)."""
        return p["s"] != "roca" and p["t"][1] > 0.05 and p["y0"] < ALTO and p["y0"] + p["t"][1] > 0.25
    def mascara(self, p, pad=0.0):
        cx, cz = p["c"]; w, h, d = p["t"]; r = math.radians(p.get("rot", 0)); cs, sn = math.cos(r), math.sin(r)
        hw, hd = max(w / 2 + pad, self.paso * 0.72), max(d / 2 + pad, self.paso * 0.72)     # lo finito ocupa al menos una celda
        ex, ez = abs(hw * cs) + abs(hd * sn), abs(hw * sn) + abs(hd * cs)
        i0, i1 = max(0, int((cx - ex - self.x0) / self.paso)), min(self.nx - 1, int((cx + ex - self.x0) / self.paso) + 1)
        j0, j1 = max(0, int((cz - ez - self.z0) / self.paso)), min(self.nz - 1, int((cz + ez - self.z0) / self.paso) + 1)
        if i0 > i1 or j0 > j1: return None
        xs = self.x0 + (np.arange(i0, i1 + 1) + 0.5) * self.paso - cx; zs = self.z0 + (np.arange(j0, j1 + 1) + 0.5) * self.paso - cz
        X, Z = np.meshgrid(xs, zs)
        lx, lz = X * cs + Z * sn, -X * sn + Z * cs
        if p["s"] in ("cyl", "sph"): m = (lx / max(hw, 1e-3)) ** 2 + (lz / max(hd, 1e-3)) ** 2 <= 1.0
        else: m = (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
        return j0, i0, m
    def marcar(self, p, g, pad=0.0):
        r = self.mascara(p, pad)
        if r is None: return
        j0, i0, m = r; g[j0:j0 + m.shape[0], i0:i0 + m.shape[1]] |= m
    def celdas(self, piezas):
        g = self.vacia()
        for p in piezas: self.marcar(p, g)
        return np.nonzero(g)
    def correr(self, celdas, ox, oz):
        jj = celdas[0] + int(round(oz / self.paso)); ii = celdas[1] + int(round(ox / self.paso))
        if jj.size == 0 or jj.min() < 0 or ii.min() < 0 or jj.max() >= self.nz or ii.max() >= self.nx: return None
        return jj, ii

    def caminable(self, obst, holgura=0.30):
        """Celdas donde puede estar el CENTRO del operador (obstáculos engordados por la holgura)."""
        n = int(math.ceil(holgura / self.paso)); c = ~obst.copy()
        for dj in range(-n, n + 1):
            for di in range(-n, n + 1):
                if di * di + dj * dj <= n * n: c &= ~np.roll(np.roll(obst, dj, 0), di, 1)
        return c
    def alcance(self, camin, semillas):
        from collections import deque
        vis = np.zeros_like(camin); q = deque()
        for (x, z) in semillas:
            j, i = int((z - self.z0) / self.paso), int((x - self.x0) / self.paso)
            if 0 <= j < self.nz and 0 <= i < self.nx and camin[j, i] and not vis[j, i]: vis[j, i] = True; q.append((j, i))
        while q:
            j, i = q.popleft()
            for a, b in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
                if 0 <= a < self.nz and 0 <= b < self.nx and camin[a, b] and not vis[a, b]: vis[a, b] = True; q.append((a, b))
        return vis
