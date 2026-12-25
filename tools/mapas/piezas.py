"""Piezas propias de los mapas (lo que no hay en modelos libres): máquinas de la represa y de la petrolera, tren, barco, hospital y paisaje.
Cada función recibe el Mapa, posición, altura del piso y giro. Todo a escala real; «cubierta» = se puso a propósito como cobertura."""
import math, random
B = lambda x, z, y0, w, h, d, m, solid=False, rot=0.0, **k: dict({"s": "box", "c": [x, z], "y0": y0, "t": [w, h, d], "rot": rot, "m": m, "solid": solid, "tag": ""}, **k)
C = lambda x, z, y0, dia, h, m, solid=False, **k: dict({"s": "cyl", "c": [x, z], "y0": y0, "t": [dia, h, dia], "rot": 0.0, "m": m, "solid": solid, "tag": ""}, **k)
E = lambda x, z, y0, w, h, d, m, **k: dict({"s": "sph", "c": [x, z], "y0": y0, "t": [w, h, d], "rot": 0.0, "m": m, "solid": False, "tag": ""}, **k)
def DB(n, x, z, y0, w=None, h=None, cara="f", rot=0.0, **k):
    """Dibujo en un mueble (dibujos.py): «f» de frente, mira a +z · «t» acostado, se lee desde +z."""
    from kit import DIBUJOS
    a, b = DIBUJOS[n][:2]; w, h = w or a, h or b
    return dict({"s": "dib", "dib": n, "cara": cara, "c": [x, z], "y0": y0, "t": [w, h if cara == "f" else 0.004, 0.004 if cara == "f" else h], "rot": rot, "m": "dib", "solid": False, "tag": ""}, **k)
SG = lambda a, b, d, m, **k: dict({"s": "seg", "a": list(a), "b": list(b), "d": d, "m": m, "solid": False, "tag": ""}, **k)
T_ = lambda x, z, y0, perfil, m, eje="y", lados=24, **k: dict({"s": "torno", "c": [x, z], "y0": y0, "perfil": perfil, "eje": eje, "lados": lados, "m": m, "solid": False, "tag": ""}, **k)
INV = lambda x, z, y0, w, h, d, **k: dict({"s": "box", "c": [x, z], "y0": y0, "t": [w, h, d], "rot": 0.0, "m": "", "solid": True, "invis": True, "tag": ""}, **k)
CIN = lambda x, z, y0, dia, h, **k: dict({"s": "cyl", "c": [x, z], "y0": y0, "t": [dia, h, dia], "rot": 0.0, "m": "", "solid": True, "invis": True, "tag": ""}, **k)

# ------------------------------------------------------------------------------------------------ central eléctrica
def turbina(M, x, z, y, dia=4.6, alto=1.25, n="1", color="chapa_azul"):
    """Generador hidroeléctrico visto desde la sala: corona, tapa con costillas, excitatriz y baranda baja. Cobertura agachado."""
    R = dia / 2; s = [T_(0, 0, 0, [[R + 0.35, 0], [R + 0.35, 0.10], [R + 0.05, 0.12], [R, 0.16], [R, alto - 0.12], [R - 0.12, alto], [R * 0.42, alto + 0.06], [R * 0.40, alto + 0.42], [R * 0.34, alto + 0.5], [0, alto + 0.52]], color, lados=36),
         T_(0, 0, 0.45, [[R + 0.02, 0], [R + 0.05, 0.03], [R + 0.05, 0.16], [R + 0.02, 0.19]], "franja_peligro", lados=36), C(0, 0, alto + 0.5, 0.5, 0.45, "metal_pintado"), C(0, 0, alto + 0.95, 0.3, 0.12, "acero_brillo"), CIN(0, 0, 0, dia, alto + 0.02), CIN(0, 0, alto, dia * 0.42, 0.95)]
    for k in range(12):
        a = k * math.pi / 6; s.append(SG([math.cos(a) * R * 0.44, alto + 0.05, math.sin(a) * R * 0.44], [math.cos(a) * (R - 0.12), alto + 0.03, math.sin(a) * (R - 0.12)], 0.09, color, q=True)); s.append(C(math.cos(a + 0.26) * (R + 0.2), math.sin(a + 0.26) * (R + 0.2), 0.10, 0.09, 0.07, "acero_brillo"))
    for k in range(3):
        a = k * 2.094 + 0.5; s.append(SG([math.cos(a) * R, 0.8, math.sin(a) * R], [math.cos(a) * (R + 0.16), 0.8, math.sin(a) * (R + 0.16)], 0.22, "caño_gris"))
    g = M.mueble(s, x, z, y, 0, True, "maquina"); M.P("cartel", x, z + R + 0.07, y + 0.72, 0.7, 0.3, 0.02, "cartel_negro", tag="cartel", texto="UNIDAD " + n, sub="42 MW"); return g

def transformador(M, x, z, y, rot=0, esc=1.0):
    """Transformador de potencia: cuba, radiadores, conservador y aisladores."""
    s = [B(0, 0, 0.0, 3.0, 0.22, 1.9, "hormigon_claro", True), B(0, 0, 0.22, 2.4, 1.95, 1.25, "chapa_gris", True), B(0, 0, 2.17, 2.5, 0.08, 1.35, "acero_estructura"), T_(-1.05, -0.35, 2.95, [[0, 0], [0.24, 0.02], [0.26, 0.05], [0.26, 2.0], [0.24, 2.05], [0, 2.07]], "chapa_gris", "x", 18), SG([-0.9, 2.2, -0.35], [-0.9, 2.75, -0.35], 0.08, "acero_estructura"), SG([0.8, 2.2, -0.35], [0.8, 2.75, -0.35], 0.08, "acero_estructura"),
         INV(0, 0, 0.22, 2.4, 2.9, 1.4), INV(0, 0.9, 0.22, 2.0, 1.8, 0.5), INV(0, -0.9, 0.22, 2.0, 1.8, 0.5)]
    for lz in (-1, 1):
        for k in range(9): s.append(B(-0.92 + k * 0.23, lz * 0.9, 0.42, 0.05, 1.55, 0.46, "chapa_gris"))
        for yy in (0.5, 1.85): s.append(SG([-1.0, yy, lz * 0.9], [1.0, yy, lz * 0.9], 0.09, "chapa_gris"))
    for k in (-1, 0, 1):
        s += [C(k * 0.75, 0.3, 2.25, 0.16, 0.9, "aislador"), C(k * 0.75, 0.3, 3.15, 0.07, 0.18, "cobre")] + [C(k * 0.75, 0.3, 2.35 + q * 0.13, 0.27, 0.035, "aislador") for q in range(6)]
    s += [B(1.32, 0.3, 0.8, 0.22, 0.8, 0.55, "gris_electrico"), B(1.44, 0.3, 1.2, 0.02, 0.25, 0.3, "vidrio_oscuro")]
    M.mueble(s, x, z, y, rot, True, "maquina"); r = math.radians(rot)
    M.P("cartel", x - math.sin(r) * -0.0 + math.cos(r) * 0, z, y + 1.1, 0.01, 0.01, 0.01, "cartel_amarillo", tag="cartel", texto="·"); M.partes.pop()

def tableros(M, x, z, y, n=4, rot=0, w=0.8, alto=2.05, m="gris_electrico", prof=0.6):
    """Fila de tableros eléctricos (rot 0 = mira al sur) con medidores, luces y manijas."""
    s = [B(0, 0, 0, n * w, 0.08, prof - 0.06, "metal_negro"), INV(0, 0, 0, n * w, alto, prof)]
    for k in range(n):
        cx = (k - (n - 1) / 2) * w; s += [B(cx, 0, 0.08, w - 0.02, alto - 0.08, prof, m), B(cx, prof / 2 + 0.008, 0.14, w - 0.1, alto - 0.22, 0.02, m), B(cx + w * 0.34, prof / 2 + 0.035, 1.0, 0.03, 0.22, 0.04, "metal_negro"), B(cx - w * 0.1, prof / 2 + 0.022, 1.45, w * 0.42, 0.26, 0.012, ["vidrio_oscuro", "pantalla_verde", "vidrio_oscuro", "pantalla_ambar"][k % 4])]
        for q in range(3): s.append(E(cx - w * 0.28 + q * 0.12, prof / 2 + 0.024, 1.82, 0.05, 0.05, 0.03, ["led_verde", "led_rojo", "led_ambar"][(q + k) % 3]))
        for q in range(5): s.append(B(cx, prof / 2 + 0.022, 0.3 + q * 0.05, w * 0.55, 0.015, 0.008, "metal_negro"))
    return M.mueble(s, x, z, y, rot, False, "tablero")

def consola(M, x, z, y, w=2.4, rot=0, pantallas=3, m="metal_pintado", cubierta=True):
    """Pupitre de control: mesa inclinada con botones y monitores. rot 0 = el operador se sienta al sur mirando al norte."""
    s = [B(0, 0, 0, w, 0.72, 0.62, m), B(0, -0.12, 0.72, w, 0.05, 0.62, "metal_negro"), B(0, 0.2, 0.74, w - 0.06, 0.06, 0.34, "equipo_gris", r3=[12, 0]), INV(0, 0, 0, w, 0.95, 0.75)]
    for k in range(pantallas):
        cx = (k - (pantallas - 1) / 2) * (w / pantallas); s += [B(cx, -0.25, 0.77, 0.06, 0.16, 0.06, "metal_negro"), B(cx, -0.25, 0.9, min(0.62, w / pantallas - 0.08), 0.4, 0.05, "metal_negro"), B(cx, -0.222, 0.93, min(0.56, w / pantallas - 0.14), 0.34, 0.006, ["pantalla_on", "pantalla_verde", "pantalla_on", "pantalla_ambar"][k % 4])]
    for k in range(int(w * 9)): s.append(B(-w / 2 + 0.12 + k * 0.11, 0.2 + (k % 3 - 1) * 0.08, 0.80 - (k % 3 - 1) * 0.017, 0.045, 0.02, 0.035, ["led_rojo", "equipo_blanco", "led_verde", "cont_amarillo", "metal_negro"][(k * 7) % 5]))
    return M.mueble(s, x, z, y, rot, cubierta, "consola")

def mesa(M, x, z, y, w=1.6, d=0.8, h=0.76, rot=0, m="madera_noble", patas="metal_negro", solid=True):
    s = [B(0, 0, h - 0.04, w, 0.04, d, m)] + [B(sx * (w / 2 - 0.05), sz * (d / 2 - 0.05), 0, 0.05, h - 0.04, 0.05, patas) for sx in (-1, 1) for sz in (-1, 1)] + ([INV(0, 0, 0, w, h, d)] if solid else [])
    return M.mueble(s, x, z, y, rot, False, "mueble")

def huinche(M, x, z, y, rot=0):
    """Huinche de compuerta: bastidor, tambor con cable, motor y reductor (cobertura agachado)."""
    s = [B(0, 0, 0, 2.6, 0.2, 1.3, "acero_estructura"), T_(-0.75, 0, 0.72, [[0, 0], [0.5, 0], [0.5, 0.05], [0.34, 0.06], [0.34, 1.0], [0.5, 1.01], [0.5, 1.06], [0, 1.06]], "chapa_verde", "x", 22)] + [T_(-0.68 + k * 0.09, 0, 0.72, [[0.34, 0], [0.38, 0.03], [0.38, 0.05], [0.34, 0.08]], "cable", "x", 16) for k in range(10)]
    s += [B(-0.85, 0, 0.2, 0.12, 0.6, 0.6, "acero_estructura"), B(0.42, 0, 0.2, 0.12, 0.6, 0.6, "acero_estructura"), B(0.72, 0, 0.2, 0.42, 0.85, 0.8, "maquina_verde"), T_(0.95, 0, 0.62, [[0, 0], [0.24, 0], [0.26, 0.04], [0.26, 0.42], [0.2, 0.5], [0, 0.5]], "maquina_azul", "x", 18), INV(0, 0, 0, 2.6, 1.15, 1.2)]
    return M.mueble(s, x, z, y, rot, True, "maquina")

def puente_grua(M, x0, x1, z0, z1, y, xg, color="amarillo_grua", texto="25 t"):
    """Puente grúa: rieles a lo largo de x sobre z0 y z1; viga doble en xg con carro y gancho."""
    for z in (z0, z1): M.viga([x0, y, z], [x1, y, z], 0.42, 0.24, "acero_estructura"); M.caja((x0 + x1) / 2, z, y + 0.42, abs(x1 - x0), 0.06, 0.08, "acero_brillo", False, 0, "estructura")
    for dx in (-0.8, 0.8):
        M.caja(xg + dx, (z0 + z1) / 2, y + 0.5, 0.35, 0.65, abs(z1 - z0), color, False, 0, "estructura")
        for z in (z0, z1): M.caja(xg, z, y + 0.48, 2.4, 0.3, 0.3, color, False, 0, "estructura")
    zc = (z0 + z1) / 2 + 1.2; M.caja(xg, zc, y + 1.15, 1.9, 0.6, 1.3, "metal_pintado", False, 0, "estructura")
    for dz in (-0.12, 0.12): M.seg([xg, y - 0.7, zc + dz], [xg, y + 1.2, zc + dz], 0.03, "cable", "estructura")
    M.caja(xg, zc, y - 1.05, 0.32, 0.4, 0.42, color, False, 0, "estructura"); M.torno(xg - 0.04, zc, y - 1.35, [[0.1, 0], [0.16, 0.02], [0.16, 0.06], [0.1, 0.08]], "metal_negro", "x", 14, "estructura")
    M.cartel(texto, xg, max(z0, z1) - 0.01 if False else (z0 + z1) / 2, y + 0.62, 90, 1.0, 0.36, "cartel_negro"); M.partes[-1]["c"] = [round(xg - 0.99, 3), round((z0 + z1) / 2, 3)]

def pasarela_canos(M, x0, x1, z, y, n=3, m=("caño_azul", "caño_rojo", "caño_gris"), d=0.22, eje="x", soporte=None):
    """Haz de caños paralelos con abrazaderas y soportes cada 3 m."""
    for k in range(n):
        o = (k - (n - 1) / 2) * d * 1.6; a, b = ([x0, y, z + o], [x1, y, z + o]) if eje == "x" else ([z + o, y, x0], [z + o, y, x1]); M.cano([a, b], d * (1.0 if k != 1 else 0.7), m[k % len(m)])
    L = abs(x1 - x0); q = max(2, int(L / 3)); lo = min(x0, x1)
    for k in range(q):
        u = lo + L * (k + 0.5) / q; w = n * d * 1.6 + 0.1
        M.caja(*((u, z) if eje == "x" else (z, u)), y - d / 2 - 0.08, *((0.08, 0.06, w) if eje == "x" else (w, 0.06, 0.08)), "acero_estructura", False, 0, "cano")
        if soporte is not None:
            for s in (-1, 1): p = (u, z + s * w * 0.46) if eje == "x" else (z + s * w * 0.46, u); M.caja(p[0], p[1], min(soporte, y), 0.05, abs(soporte - y), 0.05, "acero_estructura", False, 0, "cano")

def torre_alta(M, x, z, y, h=26, m="acero_estructura", lado=3.2, brazos=((0.62, 5.5), (0.78, 4.6), (0.92, 3.6)), eje="x", esc="esc"):
    """Torre de alta tensión (celosía que se afina)."""
    n = 8; es = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    def V(t, e): r = lado / 2 * (1 - 0.82 * min(1, t * 1.25)) ; return [x + e[0] * r, y + h * t, z + e[1] * r]
    for k in range(n):
        t0, t1 = k / n, (k + 1) / n
        for i in range(4):
            e, f = es[i], es[(i + 1) % 4]; M.seg(V(t0, e), V(t1, e), 0.13, m, "torre", True, esc=esc); M.seg(V(t0, e), V(t1, f), 0.07, m, "torre", True, esc=esc); M.seg(V(t0, f), V(t1, e), 0.07, m, "torre", True, esc=esc); M.seg(V(t1, e), V(t1, f), 0.07, m, "torre", True, esc=esc)
    pts = []
    for (t, b) in brazos:
        for s in (-1, 1):
            p = [x + s * b, y + h * t + 0.3, z] if eje == "x" else [x, y + h * t + 0.3, z + s * b]
            for dy in (0, 1.1): M.seg([x, y + h * t + dy, z], p, 0.09, m, "torre", True, esc=esc)
            q = [p[0], p[1] - 1.5, p[2]]; M.seg(p, q, 0.16, "aislador", "torre", esc=esc); pts.append(q)
    return pts

def cable_colgante(M, a, b, flecha=1.5, d=0.05, m="cable", n=8, esc="esc"):
    pa = a
    for k in range(1, n + 1): t = k / n; p = [a[i] + (b[i] - a[i]) * t for i in range(3)]; p[1] -= flecha * 4 * t * (1 - t); M.seg(pa, p, d, m, "cable", True, esc=esc); pa = p

# ------------------------------------------------------------------------------------------------ paisaje
def _ruido(x, y, s=0):
    def h(i, j): v = math.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453; return v - math.floor(v)
    i, j = math.floor(x), math.floor(y); fx, fy = x - i, y - j; fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    return (h(i, j) * (1 - fx) + h(i + 1, j) * fx) * (1 - fy) + (h(i, j + 1) * (1 - fx) + h(i + 1, j + 1) * fx) * fy
def ruido(x, y, s=0, oct=4): return sum(_ruido(x * 2 ** k, y * 2 ** k, s + k) / 2 ** (k + 1) for k in range(oct))

def acantilado(M, pts, y0, alto, m="roca_roja", fuera=1, paso=5.0, estratos=7, retiro=9.0, s=1, esc="esc", desnivel=0.35):
    """Pared de cañón: sigue la línea pts [(x, z)...] y se retira hacia afuera (fuera = ±1: de qué lado del recorrido queda la roca; validar.py avisa si se mete en el mapa).
    Estratos de espesor y retiro desparejos, contrafuertes verticales, grietas y derrumbes: nada de escalones parejos."""
    r_ = random.Random(1000 + s); P = []
    for a, b in zip(pts, pts[1:]):
        L = math.dist(a, b); n = max(1, int(L / paso)); P += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
    P.append(pts[-1]); nP = len(P); esp = [r_.uniform(0.45, 1.7) for _ in range(estratos)]; tot = sum(esp); ret = [r_.choice((0.15, 0.3, 0.6, 1.9)) for _ in range(estratos)]; tr = sum(ret); v = []; f = []; filas = estratos * 3 + 1; d = 0.0; ac = [0.0]
    for i in range(1, nP): d += math.dist(P[i - 1], P[i]); ac.append(d)
    for i, (x, z) in enumerate(P):
        a, b = P[max(0, i - 1)], P[min(nP - 1, i + 1)]; tx, tz = b[0] - a[0], b[1] - a[1]; L = math.hypot(tx, tz) or 1; nx, nz = tz / L * fuera, -tx / L * fuera; u = ac[i]; pu = 0.15 if i in (0, nP - 1) else 1.0
        al = alto * (1 - desnivel / 2 + desnivel * ruido(u * 0.045, 3.1, s)); cf = (ruido(u * 0.075, 0.4, s + 5) - 0.5) * 9.0; gr = max(0.0, ruido(u * 0.31, 7.7, s + 13) - 0.62) * 9.0; de = max(0.0, ruido(u * 0.06, 2.2, s + 17) - 0.56) * 4.0; h = 0.0; r = 0.0
        fila = [(0.0, 0.0)]
        for k in range(estratos):
            e_ = al * esp[k] / tot * (1 + (ruido(u * 0.11, k * 1.7, s + 21) - 0.5) * 0.5); rk = retiro * ret[k] / tr * (0.55 + 0.9 * ruido(u * 0.14, k * 2.3, s + 25)); sal = (ruido(u * 0.4, k * 3.1, s + 29) - 0.5) * 1.5
            fila += [(h + e_ * 0.45, r + rk * (0.12 + 0.4 * min(1, de)) + sal), (h + e_ * 0.9, r + rk * (0.22 + 0.6 * min(1, de)) + sal * 0.6), (h + e_, r + rk)]; h += e_; r += rk
        for (hh, rr) in fila:
            q = 1.0 if hh > 0 else 0.0; rr = max(0.0, rr + (max(0.0, cf + 2.0) + gr) * q * pu * min(1.0, 0.4 + hh / 14)); v.append([round(x + nx * rr, 2), round(y0 + hh, 2), round(z + nz * rr, 2)])
    for i in range(nP - 1):
        for j in range(filas - 1):
            a, b, c, e = i * filas + j, (i + 1) * filas + j, (i + 1) * filas + j + 1, i * filas + j + 1; f += [[a, b, c], [a, c, e]] if fuera > 0 else [[a, c, b], [a, e, c]]
    M.malla(v, f, m, "terreno", esc=esc); return [v[i * filas + filas - 1] for i in range(nP)]

def terreno(M, x0, z0, x1, z1, paso, alt, m, esc="esc", s=1, suave=True):
    """Suelo ondulado: alt(x, z) → altura."""
    nx, nz = max(1, int(round((x1 - x0) / paso))), max(1, int(round((z1 - z0) / paso))); v = []; f = []
    for j in range(nz + 1):
        for i in range(nx + 1): x, z = x0 + (x1 - x0) * i / nx, z0 + (z1 - z0) * j / nz; v.append([round(x, 2), round(alt(x, z), 2), round(z, 2)])
    for j in range(nz):
        for i in range(nx): a = j * (nx + 1) + i; f.append([a, a + nx + 1, a + nx + 2, a + 1])
    M.malla(v, f, m, "terreno", suave=suave, esc=esc)

def pino(M, x, z, y, h=6.0, esc="esc", nevado=False, cerca=True):
    """Pino de pisos de ramas irregulares (borde en estrella, puntas caídas). nevado = carga de nieve sobre cada piso."""
    r = M.rnd; M.seg([x, y - 0.3, z], [x, y + h * 0.3, z], h * 0.045, "tronco", "arbol", esc=esc); nt, np_ = (7, 8) if cerca else (4, 5); bas = r.uniform(0, 6.28)
    for k in range(nt):
        t = k / nt; R = h * 0.205 * (1 - t * 0.84) * r.uniform(0.92, 1.08); yb = y + h * (0.12 + 0.70 * t); al = h * (0.62 / nt + 0.13); g = bas + k * 1.1; vs = []; ns = []
        for j in range(np_ * 2):
            a = g + math.pi * j / np_; q = r.uniform(0.86, 1.14) * (1.0 if j % 2 == 0 else 0.60); cae = (-0.035 if j % 2 == 0 else 0.02) * h * (1 - 0.5 * t); vs.append([x + math.cos(a) * R * q, yb + cae, z - math.sin(a) * R * q])
            f = 0.56 * (1.0 if j % 2 == 0 else 0.95) * r.uniform(0.8, 1.15); ns.append([x + math.cos(a) * R * q * f, yb + cae * f + al * (1 - f) + 0.012 * h, z - math.sin(a) * R * q * f])
        n = len(vs); vs.append([x, yb + al, z]); M.malla(vs, [[j, (j + 1) % n, n] for j in range(n)], "pino", "arbol", esc=esc)
        if nevado: ns.append([x, yb + al + 0.02 * h, z]); M.malla(ns, [[j, (j + 1) % n, n] for j in range(n)], "nieve_rama", "arbol", esc=esc)

def cara(v, mira):
    """Orden de un cuadrilátero para que su cara mire hacia el vector dado."""
    a, b, c = v[0], v[1], v[2]; u = [b[i] - a[i] for i in range(3)]; w = [c[i] - a[i] for i in range(3)]; n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]
    return [0, 1, 2, 3] if sum(p * q for p, q in zip(n, mira)) > 0 else [3, 2, 1, 0]

def sierra(M, x0, x1, z, y0, alto, m, prof=60, s=3, paso=11, tag="terreno", esc="esc"):
    """Cordón de cerros continuo y redondeado (costa lejana) visto desde z = 0: cuatro filas, orilla → cresta, con lomas de distinto tamaño."""
    n = int((x1 - x0) / paso); lado = 1 if z > 0 else -1; v = []; f = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n; bo = max(0.0, math.sin(math.pi * i / n)) ** 0.5; h = alto * bo * (0.25 + 0.95 * ruido(x * 0.013, 0.7, s) + 0.25 * ruido(x * 0.05, 2.3, s + 1)); aten = 6 * (ruido(x * 0.03, 5.1, s + 2) - 0.5)
        for (k, q) in ((0.0, 0.0), (0.3, 0.42), (0.66, 0.82), (1.0, 1.0)): v.append([x, y0 + h * q, z + lado * (prof * k + aten)])
    for i in range(n):
        for k in range(3): a = i * 4 + k; f.append([a, a + 4, a + 5, a + 1] if lado < 0 else [a, a + 1, a + 5, a + 4])
    M.malla(v, f, m, tag, suave=True, esc=esc); return v

def edificio(M, x, z, y0, w, h, d, m, rnd, esc="esc", prendidas=0.3):
    """Edificio de fondo: caja, cornisa, tanque o antena arriba y ventanas en grilla en las dos caras que miran al mapa (unas prendidas, otras no)."""
    M.caja(x, z, y0, w, h, d, m, False, 0, "ciudad", esc=esc); M.caja(x, z, y0 + h, w + 0.4, 0.35, d + 0.4, "fachada_c", False, 0, "ciudad", esc=esc)
    if rnd.random() < 0.5: M.cil(x + w * 0.2, z, y0 + h + 0.35, 2.2, 2.2, "fachada_b", False, "ciudad", esc=esc)
    else: M.caja(x - w * 0.15, z + d * 0.1, y0 + h + 0.35, 3.0, 2.4, 2.6, m, False, 0, "ciudad", esc=esc); M.seg([x + w * 0.2, y0 + h, z], [x + w * 0.2, y0 + h + 4.5, z], 0.12, "metal_negro", "ciudad", esc=esc); M.P("sph", x + w * 0.2, z, y0 + h + 4.4, 0.4, 0.4, 0.4, "led_rojo", False, 0, "ciudad", esc=esc)
    sx, sz = -math.copysign(1, x), -math.copysign(1, z); pisos = int((h - 1.4) / 3.0)
    for eje, L in (("x", d), ("z", w)):
        if (abs(x) < w and eje == "x") or (abs(z) < d and eje == "z"): continue
        n = max(2, int(L / 2.3)); pv = L / n; lotes = {"ventana_calida": ([], []), "ventana_apagada": ([], []), "pantalla_on": ([], [])}
        for p in range(pisos):
            for i in range(n):
                c = -L / 2 + pv * (i + 0.5); yy = y0 + 1.5 + p * 3.0; r = rnd.random(); q = "ventana_apagada" if r > prendidas else ("pantalla_on" if r < prendidas * 0.18 else "ventana_calida"); V, F = lotes[q]; k = len(V); a_, b_ = c - pv * 0.29, c + pv * 0.29
                if eje == "x": xx = x + sx * (w / 2 + 0.04); cu = [[xx, yy, z + a_], [xx, yy, z + b_], [xx, yy + 1.5, z + b_], [xx, yy + 1.5, z + a_]]; mi = (sx, 0, 0)
                else: zz = z + sz * (d / 2 + 0.04); cu = [[x + a_, yy, zz], [x + b_, yy, zz], [x + b_, yy + 1.5, zz], [x + a_, yy + 1.5, zz]]; mi = (0, 0, sz)
                V += cu; F.append([k + j for j in cara(cu, mi)])
        for q, (V, F) in lotes.items():
            if F: M.malla(V, F, q, "ciudad", esc=esc)

def monticulo(M, x, z, y, w, d, h, m, tag="nieve", alt=None, **k2):
    """Montoncito de borde irregular (nieve o arena arrastrada por el viento). alt(x, z): se apoya en el terreno (el borde queda enterrado)."""
    r = M.rnd; n = 12; v = []; g = r.uniform(0, 6.28); suelo = (lambda a, b: alt(a, b)) if alt else (lambda a, b: y)
    for (k, a_, hun) in ((1.0, 0.0, 0.12 if alt else -0.004), (0.62, 0.62, 0.0)):
        for j, q in enumerate([r.uniform(0.72, 1.0) for _ in range(n)]):
            vx, vz = x + math.cos(g + 2 * math.pi * j / n) * w / 2 * k * q, z - math.sin(g + 2 * math.pi * j / n) * d / 2 * k * q; v.append([vx, suelo(vx, vz) - hun + h * a_, vz])
    v.append([x, suelo(x, z) + h, z]); f = [[j, (j + 1) % n, n + (j + 1) % n, n + j] for j in range(n)] + [[n + j, n + (j + 1) % n, 2 * n] for j in range(n)]; M.malla(v, f, m, tag, suave=True, **k2)

# ------------------------------------------------------------------------------------------------ objetos propios
# (reemplazan a modelos libres que al simplificarlos quedaban rotos: mismas medidas, frente al sur con rot 0)
def _aire():
    s = [INV(0, 0, 0, 1.86, 0.86, 0.42)]
    for q in (-0.48, 0.48):
        s += [B(q, 0, 0.1, 0.88, 0.72, 0.34, "equipo_blanco"), B(q, 0, 0.82, 0.92, 0.025, 0.38, "equipo_gris"), B(q - 0.32, 0, 0, 0.06, 0.1, 0.42, "metal_negro"), B(q + 0.32, 0, 0, 0.06, 0.1, 0.42, "metal_negro")]
        s += [T_(q - 0.12, 0.171, 0.46, [[0, 0], [0.27, 0], [0.27, 0.004], [0, 0.004]], "metal_negro", "z", 24), T_(q - 0.12, 0.176, 0.46, [[0.27, 0], [0.3, 0], [0.3, 0.02], [0.27, 0.02]], "equipo_gris", "z", 24), T_(q - 0.12, 0.178, 0.46, [[0, 0], [0.07, 0], [0.07, 0.022], [0, 0.022]], "equipo_gris", "z", 14)]
        s += [B(q - 0.12, 0.183, 0.46 + k * 0.075 - 0.006, 2 * math.sqrt(max(0.0, 0.28 ** 2 - (k * 0.075) ** 2)), 0.012, 0.012, "equipo_gris") for k in (-3, -2, -1, 1, 2, 3)]
        s += [B(q + 0.31, 0.172, 0.24 + k * 0.07, 0.2, 0.025, 0.01, "equipo_gris") for k in range(7)] + [SG([q + 0.36, 0.2, -0.17], [q + 0.36, 0.2, -0.3], 0.05, "goma")]
    return s

def _notebook():
    return [B(0, 0.02, 0, 0.36, 0.022, 0.25, "metal_pintado"), B(0, 0.0, 0.022, 0.32, 0.004, 0.12, "metal_negro"), B(0, 0.105, 0.022, 0.1, 0.003, 0.06, "metal_negro"),
            B(0, -0.135, 0.022, 0.36, 0.24, 0.014, "metal_negro", r3=[-14, 0]), B(0, -0.126, 0.036, 0.32, 0.2, 0.006, "pantalla_on", r3=[-14, 0])]

def _cajonera():
    s = [B(0, -0.02, 0.06, 1.14, 1.78, 0.44, "madera_oscura"), B(0, 0, 1.84, 1.18, 0.03, 0.5, "madera_noble"), B(0, -0.02, 0, 1.06, 0.06, 0.4, "metal_negro"), INV(0, 0, 0, 1.16, 1.86, 0.48)]
    for c in (-0.375, 0, 0.375):
        for f in range(6): s += [B(c, 0.205, 0.1 + f * 0.288, 0.355, 0.265, 0.022, "madera_noble"), B(c, 0.224, 0.225 + f * 0.288, 0.1, 0.018, 0.02, "acero_brillo")]
    return s

def _banco():
    s = [INV(0, 0, 0, 4.3, 0.88, 0.7)]
    for q in (-1.85, 0, 1.85): s += [B(q, 0, 0, 0.09, 0.42, 0.6, "metal_negro"), B(q, 0, 0.42, 0.07, 0.46, 0.05, "metal_negro")]
    for k in (-1, 1): s += [B(0, k * u, 0.42, 4.3, 0.045, 0.085, "madera_liston") for u in (0.1, 0.2, 0.3)] + [B(0, k * 0.045, 0.58 + v * 0.13, 4.3, 0.09, 0.03, "madera_liston") for v in (0, 1)]
    return s

def _reloj():
    s = [T_(0, 0.03, 0.17, [[0, 0], [0.16, 0], [0.17, 0.01], [0.17, 0.05], [0.16, 0.06], [0, 0.06]], "metal_negro", "z", 28)]
    for q in (-1, 1):
        s += [T_(0, 0.032 if q > 0 else -0.030, 0.17, [[0, 0], [0.145, 0], [0.145, 0.002], [0, 0.002]], "equipo_blanco", "z", 28), B(0.022 * q, q * 0.034, 0.19, 0.012, 0.075, 0.004, "metal_negro", r3=[0, 28]), B(0, q * 0.035, 0.17, 0.008, 0.115, 0.004, "metal_negro")]
        s += [B(math.sin(a) * 0.122, q * 0.0335, 0.17 + math.cos(a) * 0.122 - 0.008, 0.008, 0.016, 0.003, "metal_negro") for a in (0, math.pi / 2, math.pi, -math.pi / 2)]
    return s

def _hidrante():
    s = [T_(0, 0, 0, [[0.17, 0], [0.17, 0.05], [0.11, 0.07], [0.11, 0.52], [0.15, 0.53], [0.15, 0.58], [0.12, 0.6], [0.1, 0.7], [0.05, 0.76], [0, 0.77]], "salvavidas", "y", 20), T_(0, 0, 0.75, [[0.03, 0], [0.03, 0.06], [0, 0.06]], "acero_brillo", "y", 8)]
    s += [T_(-0.21, 0, 0.42, [[0, 0], [0.065, 0], [0.065, 0.05], [0.05, 0.06], [0.05, 0.36], [0.065, 0.37], [0.065, 0.42], [0, 0.42]], "salvavidas", "x", 14), T_(0, 0.2, 0.4, [[0, 0], [0.085, 0], [0.085, 0.05], [0.07, 0.06], [0.07, 0.2]], "salvavidas", "z", 16)]
    return s

def _frascos():
    s = [B(0, 0, 0, 0.9, 0.02, 0.32, "acero_brillo")]
    for (x, z, d, h, m) in ((-0.36, 0.02, 0.09, 0.2, "vidrio_ambar"), (-0.24, -0.06, 0.08, 0.17, "vidrio_ambar"), (-0.13, 0.05, 0.07, 0.14, "vidrio_azul"), (0.0, -0.04, 0.1, 0.12, "vidrio_verde"), (0.14, 0.05, 0.07, 0.18, "vidrio_azul"), (0.27, -0.05, 0.09, 0.15, "vidrio_ambar"), (0.37, 0.06, 0.06, 0.11, "equipo_blanco")): s += [C(x, z, 0.02, d, h, m), C(x, z, 0.02 + h, d * 0.5, 0.03, "equipo_blanco")]
    return s

def _microscopio():
    return [B(0, 0, 0, 0.18, 0.035, 0.26, "metal_negro"), B(0, -0.09, 0.035, 0.05, 0.3, 0.06, "equipo_blanco"), B(0, 0.01, 0.15, 0.15, 0.014, 0.15, "metal_negro"), B(0, -0.02, 0.33, 0.06, 0.05, 0.2, "equipo_blanco"), C(0, 0.04, 0.18, 0.04, 0.16, "acero_brillo"), SG([0, 0.36, 0.05], [0, 0.47, 0.14], 0.045, "metal_negro", tapas=True), C(0, 0.01, 0.05, 0.06, 0.04, "farol_on")]

def _morsa():
    return [C(0, 0, 0, 0.16, 0.05, "maquina_azul"), B(0, -0.02, 0.05, 0.12, 0.1, 0.24, "maquina_azul"), B(0, -0.06, 0.15, 0.17, 0.07, 0.05, "acero_estructura"), B(0, 0.08, 0.1, 0.17, 0.12, 0.05, "acero_estructura"), SG([0, 0.11, 0.08], [0, 0.11, 0.22], 0.03, "acero_brillo", tapas=True), SG([-0.09, 0.11, 0.21], [0.09, 0.11, 0.21], 0.016, "acero_brillo", tapas=True)]

PROPIOS = {"exterior_aircon_unit": (_aire, True), "classic_laptop": (_notebook, False), "drawer_cabinet": (_cajonera, True), "modular_street_seating": (_banco, True), "wall_clock": (_reloj, False), "fire_hydrant": (_hidrante, False),
           "chemistry_set": (_frascos, False), "industrial_microscope": (_microscopio, False), "bench_vice_01": (_morsa, False)}

# ------------------------------------------------------------------------------------------------ plataforma petrolera y barco
def tanque_acostado(M, x, z, y, L=5.0, dia=1.7, rot=0, m="chapa_blanca", patas=0.55, texto="", cubierta=True):
    """Separador / tanque horizontal sobre dos monturas (tapa la vista; cobertura de pie)."""
    r = dia / 2; cy = patas + r; s = [T_(-L / 2, 0, cy, [[0, 0], [r * 0.55, 0.04], [r * 0.87, 0.18], [r, 0.42], [r, L - 0.42], [r * 0.87, L - 0.18], [r * 0.55, L - 0.04], [0, L]], m, "x", 28), INV(0, 0, 0, L, patas + dia, dia * 0.94)]
    for k in (-0.28, 0.28): s += [B(k * L, 0, 0, 0.3, patas + r * 0.35, dia * 0.86, "acero_estructura"), T_(k * L - 0.06, 0, cy, [[r, 0], [r + 0.025, 0], [r + 0.025, 0.12], [r, 0.12]], "acero_estructura", "x", 28)]
    s += [C(-L * 0.3, 0, patas + dia - 0.03, 0.4, 0.22, "acero_estructura"), C(-L * 0.3, 0, patas + dia + 0.19, 0.55, 0.06, "acero_brillo"), C(L * 0.18, 0, patas + dia - 0.03, 0.22, 0.35, "caño_rojo"), SG([L * 0.18, patas + dia + 0.3, 0], [L * 0.18, patas + dia + 0.3, r + 0.25], 0.16, "caño_rojo"), SG([L * 0.18, patas + dia + 0.3, r + 0.25], [L * 0.18, 0.02, r + 0.25], 0.16, "caño_rojo"), E(L * 0.18, 0, patas + dia + 0.21, 0.18, 0.18, 0.18, "caño_rojo"), E(L * 0.18, r + 0.25, patas + dia + 0.21, 0.18, 0.18, 0.18, "caño_rojo")]
    if texto: s.append({"s": "cartel", "c": [0, r * 0.99], "y0": cy - 0.18, "t": [1.5, 0.4, 0.02], "rot": 0, "m": "cartel", "solid": False, "tag": "cartel", "texto": texto, "sub": ""}); s.append({"s": "cartel", "c": [0, -r * 0.99], "y0": cy - 0.18, "t": [1.5, 0.4, 0.02], "rot": 180, "m": "cartel", "solid": False, "tag": "cartel", "texto": texto, "sub": ""})
    return M.mueble(s, x, z, y, rot, cubierta, "maquina")

def tanque_parado(M, x, z, y, dia=2.4, h=4.0, m="chapa_blanca", texto="", esc=None, cubierta=True):
    r = dia / 2; k2 = {"esc": esc} if esc else {}; s = [T_(0, 0, 0, [[r, 0], [r, h], [r * 0.7, h + r * 0.22], [0, h + r * 0.3]], m, "y", 32, **k2)] + [T_(0, 0, q * h, [[r, 0], [r + 0.03, 0], [r + 0.03, 0.08], [r, 0.08]], "acero_estructura", "y", 32, **k2) for q in (0.02, 0.33, 0.66, 0.97)]
    for a in (0.35, 0.5): s.append(SG([math.cos(a) * (r + 0.12), 0.2, math.sin(a) * (r + 0.12)], [math.cos(a) * (r + 0.12), h + 0.5, math.sin(a) * (r + 0.12)], 0.04, "baranda", **k2))
    for k in range(int(h / 0.32)): s.append(SG([math.cos(0.35) * (r + 0.12), 0.4 + k * 0.32, math.sin(0.35) * (r + 0.12)], [math.cos(0.5) * (r + 0.12), 0.4 + k * 0.32, math.sin(0.5) * (r + 0.12)], 0.03, "baranda", **k2))
    if not esc: s.append(CIN(0, 0, 0, dia, h))
    g = M.mueble(s, x, z, y, 0, cubierta, "maquina")
    if texto:
        for rr, dz in ((0, 1), (180, -1)): M.P("cartel", x, z + dz * (r + 0.01), y + h * 0.55, min(1.6, dia * 0.6), 0.5, 0.02, "cartel_rojo", False, rr, "cartel", texto=texto, sub="")
    return g

def bomba_lodo(M, x, z, y, rot=0, m="chapa_azul"):
    """Bomba de lodo tríplex: motor, volante y cuerpo (cobertura agachado)."""
    s = [B(0, 0, 0, 3.4, 0.18, 1.3, "acero_estructura"), B(-0.7, 0, 0.18, 1.5, 0.85, 1.05, m), B(-0.7, 0, 1.03, 1.2, 0.12, 0.8, m), T_(0.25, 0, 0.75, [[0, 0], [0.42, 0], [0.45, 0.05], [0.45, 0.95], [0.4, 1.05], [0, 1.05]], "maquina_verde", "x", 20), T_(-0.02, 0, 0.75, [[0, 0], [0.55, 0], [0.55, 0.16], [0, 0.16]], "franja_peligro", "x", 24), INV(0, 0, 0, 3.4, 1.18, 1.2)]
    for k in (-0.32, 0, 0.32): s += [SG([-1.45, 0.62, k], [-1.62, 0.62, k], 0.22, "acero_brillo"), C(-1.6, k, 0.35, 0.2, 0.75, "acero_estructura")]
    s += [SG([-1.6, 1.1, -0.45], [-1.6, 1.1, 0.45], 0.16, "caño_rojo")] + [B(0.5 + k * 0.12, 0, 0.3, 0.03, 0.88, 0.94, "maquina_verde") for k in range(6)]
    return M.mueble(s, x, z, y, rot, True, "maquina")

def pila_tubos(M, x, z, y, L=6.0, filas=4, n=7, d=0.2, rot=0, m="chapa_oxido"):
    """Caños de perforación apilados entre parantes (cobertura agachado ≈ 1 m)."""
    s = [INV(0, 0, 0, L, 0.16 + filas * d * 0.88, n * d + 0.1)]
    for k in (-0.36, 0, 0.36): s.append(B(k * L, 0, 0, 0.14, 0.12, n * d + 0.3, "madera_palet")); [s.append(B(k * L, q * (n * d / 2 + 0.1), 0, 0.09, 0.3 + filas * d, 0.09, "baranda")) for q in (-1, 1)]
    for f in range(filas):
        for k in range(n - f % 2): s.append(SG([-L / 2 + 0.05 * ((k * 3 + f) % 4), 0.12 + d / 2 + f * d * 0.87, (k - (n - 1 - f % 2) / 2) * d], [L / 2 - 0.05 * ((k * 5 + f) % 4), 0.12 + d / 2 + f * d * 0.87, (k - (n - 1 - f % 2) / 2) * d], d * 0.97, m if (k + f) % 5 else "caño_gris", tapas=True))
    return M.mueble(s, x, z, y, rot, True, "tubos")

def bote_salvavidas(M, x, z, y, rot=0, esc=None):
    """Bote salvavidas cerrado, naranja, colgado de sus pescantes."""
    k2 = {"esc": esc} if esc else {}; s = [T_(-3.1, 0, 1.2, [[0, 0], [0.55, 0.12], [0.95, 0.6], [1.15, 1.5], [1.15, 4.7], [0.95, 5.6], [0.55, 6.08], [0, 6.2]], "salvavidas", "x", 20, **k2), B(0.9, 0, 2.1, 1.6, 0.75, 1.2, "salvavidas", **k2), B(0.9, 0, 2.45, 1.66, 0.25, 1.26, "vidrio_oscuro", **k2), B(0, 0, 1.1, 6.0, 0.14, 2.36, "pintura_blanca", **k2), B(0, 0, -0.05, 4.6, 0.12, 0.2, "metal_negro", **k2)]
    for q in (-2.0, 2.0): s += [SG([q, 0.0, -2.1], [q, 3.6, -1.7], 0.16, "baranda_blanca", q=True, **k2), SG([q, 3.6, -1.7], [q, 3.9, 0.1], 0.14, "baranda_blanca", q=True, **k2), SG([q, 3.85, 0], [q, 2.2, 0], 0.03, "cable", **k2)]
    for q in (-1.6, -0.6, 2.0): s.append(E(q, 1.12, 1.35, 0.3, 0.3, 0.12, "vidrio_oscuro", **k2))
    return M.mueble(s, x, z, y, rot, False, "bote")

def grua_pedestal(M, x, z, y, h=7.5, giro=30, largo=17, alza=9, m="amarillo_grua", solid=True):
    """Grúa de cubierta: pedestal, cabina giratoria y pluma de celosía."""
    M.torno(x, z, y, [[1.0, 0], [1.0, 0.2], [0.75, 0.3], [0.75, h - 0.4], [1.1, h - 0.2], [1.1, h]], m, "y", 26, "grua")
    if solid: M.bloque(x, z, y, 1.6, 4, 1.6, tag="grua", metal=True, a_proposito=True)
    a = math.radians(giro); cx, cz = math.sin(a), -math.cos(a); M.caja(x - cx * 0.6, z - cz * 0.6, y + h, 2.4, 1.9, 3.4, m, False, giro, "grua"); px, pz = math.cos(a), math.sin(a); M.caja(x + cx * 1.1 + px * 1.5, z + cz * 1.1 + pz * 1.5, y + h, 1.1, 1.8, 1.6, "chapa_blanca", False, giro, "grua"); M.caja(x + cx * 1.92 + px * 1.5, z + cz * 1.92 + pz * 1.5, y + h + 0.6, 1.0, 1.0, 0.05, "vidrio_oscuro", False, giro, "grua")
    p0 = [x + cx * 1.2, y + h + 0.8, z + cz * 1.2]; p1 = [x + cx * largo, y + h + alza, z + cz * largo]; M.reticulado(p0, p1, 0.85, 0.09, m, 1.3, "grua"); t = [x - cx * 1.0, y + h + 4.4, z - cz * 1.0]
    for q in (-0.8, 0.8): M.seg([x + px * q + cx * 0.6, y + h + 1.9, z + pz * q + cz * 0.6], t, 0.14, m, "grua", True); M.seg([x + px * q - cx * 2.0, y + h + 1.9, z + pz * q - cz * 2.0], t, 0.14, m, "grua", True)
    M.seg(t, p1, 0.05, "cable", "grua"); M.seg(p1, [p1[0], y + h + 1.5, p1[2]], 0.04, "cable", "grua"); M.caja(p1[0], p1[2], y + h + 1.0, 0.4, 0.6, 0.3, "metal_negro", False, giro, "grua")

def antena(M, x, z, y, h=6.0, esc=None):
    k2 = {"esc": esc} if esc else {}; M.reticulado([x, y, z], [x, y + h, z], 0.4, 0.05, "pintura_roja", 0.6, "antena", **k2); M.seg([x, y + h, z], [x, y + h + 2.2, z], 0.05, "pintura_blanca", "antena", **k2); M.P("sph", x, z, y + h + 0.0, 0.25, 0.25, 0.25, "led_rojo", False, 0, "antena", **k2)
    M.torno(x, z, y + h * 0.62, [[0.02, 0], [0.45, 0.1], [0.72, 0.32], [0.7, 0.34], [0.43, 0.13], [0, 0.03]], "equipo_blanco", "z", 20, "antena", **k2); M.caja(x, z, y + h * 0.86, 1.8, 0.16, 0.1, "equipo_blanco", False, 25, "antena", **k2)

def campana(M, x, z, y, e=300, c=(1.0, 0.94, 0.84), colgante=0.6):
    """Campana industrial colgada (salas altas)."""
    M.seg([x, y + colgante + 0.3, z], [x, y + 0.3, z], 0.03, "metal_negro", "luminaria"); M.torno(x, z, y, [[0.3, 0], [0.27, 0.08], [0.12, 0.26], [0.1, 0.4], [0, 0.41]], "chapa_verde", "y", 18, "luminaria"); M.cil(x, z, y + 0.03, 0.46, 0.03, "farol_on", False, "luminaria"); M.luz("spot", x, z, y - 0.02, e, list(c), 14, a=[x, y - 5, z], cono=150)

def ventilador(M, x, z, y, giro=0, h=1.5, m="chapa_crema", d=0.62):
    """Manguerote de ventilación de barco: tubo, codo y boca (cobertura de pie)."""
    r = d / 2; a = math.radians(giro); dx, dz = math.sin(a), -math.cos(a); M.torno(x, z, y, [[r + 0.09, 0], [r + 0.09, 0.08], [r, 0.12], [r, h]], m, "y", 22, "ventilador"); pa = None
    for k in range(7): t = math.pi / 2 * k / 6; q = [x + dx * r * 1.1 * (1 - math.cos(t)), y + h + r * 1.1 * math.sin(t), z + dz * r * 1.1 * (1 - math.cos(t))]; pa and M.seg(pa, q, d * (1 + 0.05 * k), m, "ventilador", tapas=True); pa = q
    M.seg(pa, [pa[0] + dx * 0.34, pa[1], pa[2] + dz * 0.34], d * 1.6, m, "ventilador", tapas=True); M.seg([pa[0] + dx * 0.33, pa[1], pa[2] + dz * 0.33], [pa[0] + dx * 0.35, pa[1], pa[2] + dz * 0.35], d * 1.36, "pintura_roja", "ventilador", tapas=True)
    M.bloque(x, z, y, d + 0.1, h + 0.5, d + 0.1, tag="ventilador", metal=True)

def motor_barco(M, x, z, y, L=8.0, rot=0):
    """Motor diésel marino de seis cilindros con pasarela y volante (tapa la vista en el centro de la sala)."""
    s = [B(0, 0, 0, L, 0.35, 3.0, "metal_negro"), B(0, 0, 0.35, L - 0.5, 1.15, 2.3, "maquina_verde"), B(0, 0, 1.5, L - 0.8, 0.5, 1.7, "maquina_verde"), INV(0, 0, 0, L, 2.75, 2.7)]; n = 6
    for k in range(n):
        u = (k - (n - 1) / 2) * (L - 1.6) / (n - 1); s += [T_(u, 0, 2.0, [[0, 0], [0.42, 0], [0.42, 0.5], [0.34, 0.56], [0.34, 0.72], [0, 0.74]], "chapa_gris", "y", 20), C(u, 0, 2.7, 0.16, 0.18, "caño_rojo"), SG([u, 2.35, 0.4], [u, 2.35, 1.05], 0.2, "cobre"), SG([u, 2.35, -0.4], [u, 2.0, -1.1], 0.09, "caño_azul"), B(u, 1.16, 0.55, 0.62, 0.75, 0.06, "chapa_gris"), B(u, -1.16, 0.55, 0.62, 0.75, 0.06, "chapa_gris")]
        for q in (-1, 1): s.append(T_(u, q * 1.19, 0.92, [[0, 0], [0.1, 0], [0.1, 0.04], [0, 0.04]], "acero_brillo", "z", 12))
    s += [SG([-L / 2 + 0.5, 2.35, 1.05], [L / 2 - 0.5, 2.35, 1.05], 0.34, "chapa_oxido"), SG([-L / 2 + 0.5, 1.75, -1.12], [L / 2 - 0.5, 1.75, -1.12], 0.14, "caño_azul"), SG([-L / 2 + 0.5, 1.55, -1.12], [L / 2 - 0.5, 1.55, -1.12], 0.1, "caño_amarillo"), T_(L / 2 - 0.3, 0, 1.05, [[0, 0], [1.0, 0], [1.05, 0.05], [1.05, 0.22], [1.0, 0.27], [0, 0.27]], "franja_peligro", "x", 30), T_(-L / 2 - 0.02, 0, 1.05, [[0, 0], [0.5, 0], [0.55, 0.05], [0.55, 0.3], [0, 0.3]], "acero_estructura", "x", 24)]
    return M.mueble(s, x, z, y, rot, True, "maquina")

# ------------------------------------------------------------------------------------------------ hospital
def cama_hosp(M, x, z, y, rot=0, manta="sabana_verde", suero=True):
    """Cama de hospital 0,95 × 2,05 m (cobertura agachado). rot 0: cabecera al norte."""
    s = [B(0, 0, 0.42, 0.86, 0.08, 1.95, "equipo_gris"), B(0, 0.02, 0.5, 0.84, 0.16, 1.9, "sabana"), B(0, 0.32, 0.655, 0.87, 0.03, 1.28, manta), B(0, -0.7, 0.66, 0.6, 0.1, 0.36, "sabana"), B(0, -1.0, 0.3, 0.92, 0.75, 0.05, "equipo_blanco"), B(0, 1.0, 0.3, 0.92, 0.5, 0.05, "equipo_blanco"), B(0, 0, 0.2, 0.5, 0.06, 1.7, "metal_negro"), INV(0, 0, 0, 0.92, 1.02, 2.05)]
    for a in (-1, 1):
        for b in (-1, 1): s += [B(a * 0.38, b * 0.85, 0.12, 0.05, 0.32, 0.05, "acero_brillo"), E(a * 0.38, b * 0.85, 0.0, 0.13, 0.13, 0.13, "goma")]
        s += [SG([a * 0.46, 0.92, -0.62], [a * 0.46, 0.92, 0.25], 0.03, "acero_brillo"), SG([a * 0.46, 0.75, -0.62], [a * 0.46, 0.75, 0.25], 0.02, "acero_brillo")] + [SG([a * 0.46, 0.5, k], [a * 0.46, 0.92, k], 0.022, "acero_brillo") for k in (-0.62, -0.18, 0.25)]
    if suero: s += [SG([0.62, 0.04, -0.75], [0.62, 1.95, -0.75], 0.03, "acero_brillo"), SG([0.44, 1.93, -0.75], [0.8, 1.93, -0.75], 0.02, "acero_brillo"), B(0.78, -0.75, 1.58, 0.13, 0.26, 0.05, "vidrio_ambar"), B(0.62, -0.75, 0.0, 0.42, 0.04, 0.06, "metal_negro"), B(0.62, -0.75, 0.0, 0.06, 0.04, 0.42, "metal_negro")]
    return M.mueble(s, x, z, y, rot, True, "cama")

def biombo(M, x, z, y, L=2.0, rot=0, m="sabana_verde"):
    """Cortina de internación: tapa la vista pero no las balas."""
    s = [SG([-L / 2, 2.05, 0], [L / 2, 2.05, 0], 0.035, "acero_brillo"), SG([-L / 2, 0, 0], [-L / 2, 2.05, 0], 0.035, "acero_brillo"), SG([L / 2, 0, 0], [L / 2, 2.05, 0], 0.035, "acero_brillo")]; n = int(L / 0.16)
    for k in range(n): u = -L / 2 + 0.05 + (L - 0.1) * (k + 0.5) / n; s.append(B(u, 0.025 if k % 2 else -0.025, 0.25, (L - 0.1) / n + 0.01, 1.78, 0.035, m, rot=0))
    for a in (-1, 1): s.append(B(a * L / 2, 0, 0, 0.05, 0.04, 0.5, "acero_brillo"))
    s.append(INV(0, 0, 0, L, 2.0, 0.12)); return M.mueble(s, x, z, y, rot, True, "biombo")

def quirofano(M, x, z, y, rot=0, e=160):
    """Mesa de operaciones con cialítica encendida."""
    M.mueble([B(0, 0, 0, 0.55, 0.08, 0.9, "metal_negro"), B(0, 0, 0.08, 0.3, 0.68, 0.3, "acero_brillo"), B(0, 0, 0.76, 0.6, 0.1, 2.0, "equipo_gris"), B(0, 0, 0.86, 0.58, 0.07, 1.96, "sabana_verde"), INV(0, 0, 0, 0.7, 0.98, 2.0)], x, z, y, rot, True, "camilla")
    M.seg([x, y + 3.45, z], [x, y + 2.75, z], 0.06, "equipo_blanco", "luminaria"); M.torno(x, z, y + 2.45, [[0, 0.02], [0.42, 0], [0.46, 0.06], [0.36, 0.2], [0.1, 0.3], [0, 0.3]], "equipo_blanco", "y", 26, "luminaria"); M.cil(x, z, y + 2.44, 0.76, 0.02, "panel_luz", False, "luminaria"); M.luz("spot", x, z, y + 2.4, e, [0.95, 0.98, 1.0], 8, a=[x, y, z], cono=110)

def ambulancia(M, x, z, y, rot=0):
    """Ambulancia de caja (5,6 × 2,1 × 2,6 m), trompa hacia +x local."""
    s = [B(-0.95, 0, 0.42, 3.6, 2.08, 2.06, "equipo_blanco"), {"s": "malla", "v": [[0.85, 0.42, -0.98], [2.75, 0.42, -0.98], [2.75, 1.02, -0.98], [1.85, 1.28, -0.98], [1.2, 2.1, -0.94], [0.85, 2.1, -0.94], [0.85, 0.42, 0.98], [2.75, 0.42, 0.98], [2.75, 1.02, 0.98], [1.85, 1.28, 0.98], [1.2, 2.1, 0.94], [0.85, 2.1, 0.94]], "f": [[5, 4, 3, 2, 1, 0], [6, 7, 8, 9, 10, 11], [1, 2, 8, 7], [2, 3, 9, 8], [3, 4, 10, 9], [4, 5, 11, 10], [0, 1, 7, 6]], "m": "equipo_blanco", "solid": False, "tag": ""},
         B(-0.95, 0, 2.5, 3.5, 0.06, 1.9, "equipo_gris"), B(0.3, 0, 0.3, 5.0, 0.14, 1.9, "metal_negro"), B(2.8, 0, 0.34, 0.12, 0.24, 2.0, "metal_negro"), B(0.75, 0, 2.5, 0.35, 0.16, 1.5, "metal_negro"), B(0.75, -0.42, 2.52, 0.36, 0.15, 0.62, "led_rojo"), B(0.75, 0.42, 2.52, 0.36, 0.15, 0.62, "led_azul"), INV(0, 0, 0, 5.6, 2.55, 2.1)]
    for q in (-1, 1):
        s += [B(-0.95, q * 1.035, 1.0, 3.6, 0.3, 0.012, "pintura_roja"), B(1.8, q * 0.985, 0.95, 1.8, 0.2, 0.012, "pintura_roja"), B(-1.4, q * 1.035, 1.55, 1.3, 0.55, 0.012, "vidrio_oscuro"), {"s": "malla", "v": [[1.0, 1.3, q * 0.99], [1.72, 1.3, q * 0.99], [1.2, 1.98, q * 0.955], [1.0, 1.98, q * 0.955]], "f": [[0, 1, 2, 3], [3, 2, 1, 0]], "m": "vidrio_oscuro", "solid": False, "tag": ""}, B(2.79, q * 0.72, 0.72, 0.06, 0.2, 0.36, "farol_on")]
        for u in (1.95, -1.75): s += [T_(u, q * 0.98 - 0.12, 0.38, [[0, 0], [0.24, 0], [0.38, 0.03], [0.38, 0.21], [0.24, 0.24], [0, 0.24]], "goma", "z", 24), T_(u, q * 0.98 - 0.125, 0.38, [[0, 0], [0.2, 0], [0.2, 0.25], [0, 0.25]], "acero_brillo", "z", 18)]
    s.append({"s": "malla", "v": [[1.8, 1.34, -0.86], [1.8, 1.34, 0.86], [1.25, 2.05, 0.82], [1.25, 2.05, -0.82]], "f": [[0, 1, 2, 3], [3, 2, 1, 0]], "m": "vidrio_oscuro", "solid": False, "tag": ""}); M.mueble(s, x, z, y, rot, True, "ambulancia")
    a = math.radians(rot); c, s_ = math.cos(a), math.sin(a)
    for q, t in ((1, "AMBULANCIA"), (-1, "AMBULANCIA")): lx, lz = -1.0, q * 1.05; M.cartel(t, x + lx * c - lz * s_, z + lx * s_ + lz * c, y + 0.62, (0 if q > 0 else 180) + rot, 2.2, 0.3, "cartel_rojo")

def cruz(M, x, z, y, rot=0, t=0.9, m="cartel_verde"):
    a = math.radians(rot); M.caja(x, z, y - t / 6, t, t / 3, 0.08, "led_verde", False, rot, "letrero"); M.caja(x, z, y - t / 2, t / 3, t, 0.085, "led_verde", False, rot, "letrero")
