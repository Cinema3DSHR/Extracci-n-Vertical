"""Revisa el CIRCUITO (loop) de la Hacienda para partidas online, sobre data/maps/hacienda.json:
 * cierra el anillo: sin la puerta de acero de la mina las bases se alcanzan por el galpón; sin los dos accesos mina↔galpón, por la casa;
 * distancias CAMINANDO (geodésicas, celdas de 10 cm) desde cada base a cada ambiente y al punto de la carga: el juego es justo si las dos son parecidas;
 * recorrido más corto entre bases. Sirve para elegir dónde cae la carga y dónde extrae cada equipo.
Uso: python3 tools/hacienda/circuito.py            (usa la misma grilla que validar.py)"""
import heapq, math, os, sys
import numpy as np
fuente = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "validar.py"), encoding="utf-8").read().split("fallas = []")[0]
sys.argv = [sys.argv[0]]
exec(compile(fuente, "validar.py", "exec"))            # S, camin, celda, flood, huella, PASO, NX, NZ…

def geodesica(semillas, bloqueo=None):
    """Distancia caminando (m) desde las semillas a cada celda caminable; inf donde no se llega."""
    ok = camin if bloqueo is None else (camin & ~bloqueo)
    dist = np.full((NZ, NX), np.inf); pq = []
    for (x, z) in semillas:
        j, i = celda(x, z)
        if ok[j, i]: dist[j, i] = 0.0; heapq.heappush(pq, (0.0, j, i))
    pasos = [(1, 0, 1.0), (-1, 0, 1.0), (0, 1, 1.0), (0, -1, 1.0), (1, 1, 1.414), (1, -1, 1.414), (-1, 1, 1.414), (-1, -1, 1.414)]
    while pq:
        d, j, i = heapq.heappop(pq)
        if d > dist[j, i]: continue
        for dj, di, c in pasos:
            a, b = j + dj, i + di
            if 0 <= a < NZ and 0 <= b < NX and ok[a, b]:
                if dj and di and not (ok[j, b] and ok[a, i]): continue
                nd = d + c * PASO
                if nd < dist[a, b]: dist[a, b] = nd; heapq.heappush(pq, (nd, a, b))
    return dist
def caja(x0, z0, x1, z1):
    g = np.zeros((NZ, NX), bool); g[int(z0 / PASO):int(z1 / PASO), int(x0 / PASO):int(x1 / PASO)] = True; return g

A = S["equipos"]["A"]["puntos"]; B = S["equipos"]["B"]["puntos"]
dA = geodesica(A); dB = geodesica(B)
def at(d, p): j, i = celda(*p); return d[j, i]
print(f"Base A → base B caminando: {at(dA, B[0]):.0f} m")
# --- anillo: bloqueos
puerta_mina = caja(56.0, 20.5, 58.5, 23.0)                                   # túnel de acceso casa↔mina
acc_galpon = caja(60.5, 46.6, 66.5, 48.4) | caja(77.5, 46.6, 83.0, 48.4)       # Galería oeste y Rampa de carga ↔ galpón
for nom, blq in (("sin el túnel de la casa", puerta_mina), ("sin los accesos mina↔galpón", acc_galpon)):
    d = geodesica(A, blq); print(f"{nom}: A llega a B = {'SÍ, ' + format(at(d, B[0]), '.0f') + ' m' if np.isfinite(at(d, B[0])) else 'NO'}")
# --- carga y extracciones
obj = S.get("objetivo")
if obj:
    for nm, p in [("carga", obj["carga"])] + [(f"extracción {k}", v[:2]) for k, v in obj["extraccion"].items()]:
        print(f"{nm:14s} ({p[0]:5.1f},{p[1]:5.1f})  A→ {at(dA, p):5.1f} m   B→ {at(dB, p):5.1f} m")
    c = obj["carga"]; eA, eB = obj["extraccion"]["A"][:2], obj["extraccion"]["B"][:2]
    dc = geodesica([c]); print(f"carga → extracción A {at(dc, eA):.1f} m · → extracción B {at(dc, eB):.1f} m")
else:
    # candidatos: celdas donde dA ≈ dB, y dónde extracción A / B quedan parejas
    parejo = np.isfinite(dA) & (np.abs(dA - dB) < 2.0) & (dA > 0)
    js, is_ = np.nonzero(parejo); print("celdas parejas A≈B:", len(js))
