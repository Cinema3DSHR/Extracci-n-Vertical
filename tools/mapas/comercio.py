"""LOCALES de MERIDIANO: vidrieras, maniquíes, mostradores, góndolas, escaleras mecánicas, fuente, bancos, kioscos y máquinas de juegos. Convención de muebles.py:
rot 0 = el frente mira al sur, pivote al centro, apoyado en el piso. Las vidrieras son una CAJA cerrada por atrás: desde el paseo se ve el local sólo por la puerta,
así el juego no dibuja lo que hay adentro (y una vidriera de verdad también tiene fondo)."""
import math
from piezas import B, C, E, SG, T_, INV, DB, CIN
from vida import mete, pon, cuelga, hz, s_caja, s_monitor, s_florero, s_taza, s_plato
from muebles import registradora
CAL, NEU, FRI = (1.0, 0.80, 0.56), (0.95, 0.97, 1.0), (0.72, 0.86, 1.0)
ROPA = ["ropa_a", "ropa_b", "ropa_c", "tela_roja", "tela_mostaza", "tela_verde", "tela_azul", "tela_terracota", "tela_crema", "tela_oscura"]

# ------------------------------------------------------------------------------------------------ piezas sueltas
def s_maniqui(x, z, y, r, rot=0, piel="equipo_blanco"):
    """Maniquí vestido: remera o campera, pantalón o pollera."""
    a, b = r.sample(ROPA, 2); s = [C(0, 0, 0, 0.34, 0.02, "acero_brillo"), C(0.02, -0.02, 0.02, 0.02, 0.5, "acero_brillo"), E(0, 0, 1.55, 0.15, 0.21, 0.18, piel), C(0, 0, 1.44, 0.085, 0.13, piel), T_(0, 0, 0.92, [[0.135, 0], [0.125, 0.12], [0.165, 0.38], [0.15, 0.5], [0.05, 0.55]], a, lados=12)]
    s += [SG([k * 0.17, 1.4, 0], [k * 0.23, 1.12, 0.02], 0.085, a) for k in (-1, 1)] + [SG([k * 0.23, 1.12, 0.02], [k * (0.2 + 0.05 * r.random()), 0.86, 0.1], 0.06, piel) for k in (-1, 1)]
    if r.random() < 0.3: s += [T_(0, 0, 0.5, [[0.21, 0], [0.135, 0.44]], b, lados=14)] + [SG([k * 0.07, 0.52, 0], [k * 0.08, 0.05, 0.01], 0.08, piel) for k in (-1, 1)]
    else: s += [SG([k * 0.07, 0.95, 0], [k * 0.09, 0.08, 0.01 + 0.03 * k], 0.125, b) for k in (-1, 1)]
    return mete(s + [B(k * 0.09, 0.05, 0.02, 0.09, 0.07, 0.24, "metal_negro") for k in (-1, 1)], x, z, y, rot)
def s_busto(x, z, y, m="tela_oscura"): return [C(x, z, y, 0.13, 0.02, "metal_negro"), T_(x, z, y + 0.02, [[0.05, 0], [0.1, 0.06], [0.115, 0.16], [0.05, 0.22], [0.042, 0.3], [0, 0.31]], m, lados=12), T_(x, z + 0.02, y + 0.17, [[0.1, 0], [0.105, 0.012], [0.095, 0.02]], "oro", lados=14)]
def s_bolsa(x, z, y, m="cont_rojo", h=0.32): return [B(x, z, y, 0.26, h, 0.11, m), SG([x - 0.06, y + h, z], [x - 0.04, y + h + 0.1, z], 0.012, "metal_negro"), SG([x + 0.06, y + h, z], [x + 0.04, y + h + 0.1, z], 0.012, "metal_negro"), SG([x - 0.04, y + h + 0.1, z], [x + 0.04, y + h + 0.1, z], 0.012, "metal_negro")]
def s_tele(x, z, y, w, k): return [B(x, z, y, w + 0.03, w * 0.57 + 0.03, 0.05, "metal_negro"), DB("pan_tele_%d" % (1 + k % 5), x, z + 0.027, y + 0.015, w, w * 0.57)]

# ------------------------------------------------------------------------------------------------ frente de los locales
def vidriera(M, x0, x1, z, y, rot, cosas, nombre="", color="cartel_negro", fondo="tela_crema", piso="madera_clara", h=3.0, prof=0.85, tinta=CAL, rota=False):
    """Vidriera entre x0 y x1, apoyada en la pared del local (z = cara de esa pared); rot 0 = mira al sur, 180 = al norte. cosas: ropa | zapatos | relojes | joyas | teles | celulares |
    libros | juguetes | perfumes | musica | deporte | remedios | cafe. Lleva el cartel encendido arriba. Los vidrios van sin paño (limpios no se ven y así no cuestan)."""
    w = x1 - x0; cx = (x0 + x1) / 2; r = M.rnd; k = 1 if rot == 0 else -1; cz = z + k * prof / 2; Fz = prof / 2; B0 = 0.34; HV = 2.42; dx = -k                                                   # x local → mundo
    s = [B(0, 0, 0, w, B0 - 0.03, prof, "marmol_negro"), B(0, 0, B0 - 0.03, w, 0.03, prof, piso), B(0, -Fz + 0.015, B0, w, HV - B0, 0.03, fondo), B(0, 0, HV, w, h - HV, prof, "metal_negro")]
    s += [B(a * (w / 2 - 0.03), 0, B0, 0.06, HV - B0, prof, "acero_cepillado") for a in (-1, 1)] + [B(0, Fz - 0.02, B0, w, 0.04, 0.04, "acero_cepillado"), B(0, Fz - 0.02, HV - 0.04, w, 0.04, 0.04, "acero_cepillado"), INV(0, 0, 0, w, h, prof)]
    n = max(1, int(w / 1.7)); s += [B(-w / 2 + w * i / n, Fz - 0.02, B0, 0.035, HV - B0, 0.035, "acero_cepillado") for i in range(1, n)] + [B(-w / 2 + w * (i + 0.5) / n, 0.08, HV - 0.02, 0.5, 0.02, 0.09, "farol_on") for i in range(n)]
    pas = lambda paso: [(-w / 2 + (i + 0.5) * (w / max(1, int(w / paso)))) for i in range(max(1, int(w / paso)))]
    est = lambda dib, nv, ww, hh, y0=0.42, dy=0.5: [q for i in pas(ww + 0.06) for j in range(nv) for q in (B(i, -Fz + 0.17, B0 + y0 + j * dy - 0.025, ww, 0.025, 0.26, "madera_clara"), DB("%s_%d" % (dib, r.randint(1, {"zapatos": 4, "relojes": 3, "joyas": 3, "celulares": 3, "cosmetica": 3, "discos": 3, "juegos": 3, "libros": 10, "juguetes": 2, "remedios": 5}[dib])), i, -Fz + 0.2, B0 + y0 + j * dy, ww, hh))]
    if cosas == "ropa": [s.extend(s_maniqui(i, 0.02, B0, r, r.uniform(-25, 25))) for i in pas(0.85)]; s += s_bolsa(w * 0.3, 0.25, B0, r.choice(["cont_rojo", "oro", "equipo_blanco"]))
    elif cosas == "zapatos": s += est("zapatos", 3, 0.9, 0.3); s += [q for i in pas(0.8) for q in (C(i, 0.16, B0, 0.24, 0.2 + 0.1 * r.random(), "equipo_blanco"),)]
    elif cosas in ("relojes", "joyas"):
        s += [q for i in pas(0.72) for q in (B(i, -0.1, B0, 0.62, 0.5, 0.4, "marmol_negro"), DB("%s_%d" % (cosas, r.randint(1, 3)), i, -0.02, B0 + 0.62, 0.6, 0.4), B(i, -0.06, B0 + 0.6, 0.64, 0.46, 0.05, "madera_oscura"))] + [q for i in pas(0.6) for q in s_busto(i, 0.24, B0, "tela_oscura" if cosas == "joyas" else "cuero")]; s += est(cosas, 1, 0.6, 0.4, 1.3)
    elif cosas == "teles": s += [q for i in pas(1.18) for q in s_tele(i, -Fz + 0.08, B0 + 1.1, 1.08, int(i * 3) + r.randint(0, 4))] + [q for i in pas(1.18) for q in s_tele(i, -Fz + 0.08, B0 + 0.32, 1.08, int(i * 5) + r.randint(0, 4))]
    elif cosas == "celulares": s += est("celulares", 2, 0.9, 0.4, 0.5, 0.65) + [q for i in pas(0.9) for q in (B(i, 0.15, B0, 0.5, 0.45, 0.3, "equipo_blanco"), B(i, 0.15, B0 + 0.45, 0.16, 0.02, 0.09, "metal_negro"))]
    elif cosas == "libros": s += est("libros", 3, 0.9, 0.31) + [q for i in pas(0.5) for q in (B(i, 0.2, B0, 0.24, 0.03, 0.3, "madera_oscura"), B(i, 0.18, B0 + 0.03, 0.2, 0.27, 0.035, r.choice(["libro_a", "libro_b", "libro_c", "libro_d"]), r3=[-14, 0]))]
    elif cosas == "juguetes": s += est("juguetes", 2, 0.8, 0.36, 0.5, 0.6) + [q for i in pas(0.75) for q in ((E(i, 0.12, B0, 0.34, 0.36, 0.3, "carton"), E(i, 0.12, B0 + 0.3, 0.26, 0.26, 0.24, "carton"), E(i - 0.1, 0.12, B0 + 0.5, 0.09, 0.09, 0.05, "carton"), E(i + 0.1, 0.12, B0 + 0.5, 0.09, 0.09, 0.05, "carton")) if r.random() < 0.5 else (E(i, 0.12, B0, 0.3, 0.3, 0.3, r.choice(["cont_rojo", "cont_amarillo", "cont_azul"])), B(i, 0.12, B0 + 0.3, 0.2, 0.2, 0.2, "cont_verde", rot=20)))]
    elif cosas == "perfumes": s += est("cosmetica", 3, 0.9, 0.36, 0.4, 0.52) + [q for i in pas(0.7) for q in (C(i, 0.14, B0, 0.3, 0.4, "equipo_blanco"), T_(i, 0.14, B0 + 0.4, [[0.05, 0], [0.07, 0.02], [0.07, 0.14], [0.02, 0.17], [0.025, 0.22], [0, 0.22]], r.choice(["vidrio_ambar", "vidrio_azul", "oro"]), lados=12))]
    elif cosas == "musica": s += est("discos", 1, 0.9, 0.34, 1.35) + [q for i in pas(0.8) for q in mete([E(0, 0, 0.1, 0.38, 0.4, 0.1, "cuero"), E(0, 0, 0.4, 0.29, 0.3, 0.1, "cuero"), B(0, 0.01, 0.6, 0.05, 0.46, 0.03, "madera_oscura"), B(0, 0.01, 1.05, 0.08, 0.13, 0.03, "madera_oscura")], i, 0.0, B0 + 0.03)]
    elif cosas == "deporte": s += est("zapatos", 1, 0.9, 0.3, 1.35) + [q for j, i in enumerate(pas(0.9)) for q in (s_maniqui(i, 0, B0, r, 10) if j % 2 == 0 else [E(i, 0.05, B0, 0.24, 0.24, 0.24, "piel_pelota"), E(i + 0.22, 0.15, B0, 0.22, 0.22, 0.22, "cont_naranja"), B(i, -0.1, B0, 0.05, 0.9, 0.12, "cont_azul", r3=[0, 12])])]
    elif cosas == "remedios": s += est("remedios", 3, 0.9, 0.36, 0.35, 0.52)
    M.mueble(s, cx, cz, y, rot, False, "vidriera")
    for i in range(n): hz(M, cx, cz, y + HV - 0.12, rot, -w / 2 + w * (i + 0.5) / n, 0.12, 9, tinta, r_=3.5)
    if nombre: M.cartel(nombre, cx, z + k * (prof + 0.018), y + (h + HV) / 2, rot, min(w - 0.2, 0.42 * len(nombre) + 0.5), 0.42, color); hz(M, cx, cz, y + 2.7, rot, 0, Fz + 0.5, 6, tinta, r_=4)
    if cosas in ("relojes", "joyas"): M.botin("oro" if cosas == "joyas" else "arte", cx, cz, y, rot, (w, 1.6, prof))
    elif cosas in ("teles", "celulares", "musica"): M.botin("electronica", cx, cz, y, rot, (w, 1.6, prof))
def frente(M, x0, x1, puerta, z, y, rot, cosas, nombre, w=1.8, color="cartel_negro", **k):
    """Vidrieras a los dos lados de la puerta de un local; el cartel va en la más ancha. Deja 0,2 m libres a cada lado de la puerta."""
    a, b = puerta - w / 2 - 0.2, puerta + w / 2 + 0.2; T = [(x0 + 0.1, a), (b, x1 - 0.1)]; T = [t for t in T if t[1] - t[0] > 0.8]; m = max(T, key=lambda t: t[1] - t[0]); s = 1 if rot == 0 else -1
    for t in T: vidriera(M, *t, z, y, rot, cosas if isinstance(cosas, str) else cosas[T.index(t) % len(cosas)], nombre if t is m else "", color, **k)
    M.caja(puerta, z + s * 0.425, y + 2.7, b - a, 0.3, 0.85, "metal_negro", False, 0, "dintel"); M.caja(puerta, z + s * 0.42, y + 2.685, 0.5, 0.015, 0.1, "farol_on", False, 0, "luminaria"); M.luz("foco", puerta, z + s * 0.42, y + 2.6, 9, list(CAL), 4)

# ------------------------------------------------------------------------------------------------ adentro
def mostrador(M, x, z, y=0, rot=0, w=2.4, m="madera_noble", tapa="marmol_negro", caja=True, tipo="cajon", vitrina=None):
    s = [B(0, 0, 0.08, w, 0.92, 0.6, m), B(0, 0.02, 0, w - 0.08, 0.08, 0.5, "metal_negro"), B(0, 0, 1.0, w + 0.06, 0.04, 0.68, tapa), INV(0, 0, 0, w, 1.04, 0.62)]
    if vitrina: s += [q for k in range(max(1, int(w / 0.62))) for q in (DB(vitrina + "_%d" % (1 + k % 3), -w / 2 + 0.31 + k * 0.62, 0.0, 1.043, 0.58, 0.4, cara="t"),)]
    pon(M, s, x, z, y, rot, tag="mostrador", botin=tipo, dim=(w, 1.0, 0.62)); a = math.radians(rot)
    if caja: registradora(M, x + math.cos(a) * (w / 2 - 0.4), z + math.sin(a) * (w / 2 - 0.4), y + 1.04, rot)
def exhibidor(M, x, z, y=0, rot=0, w=1.8, dib="zapatos", n=4, k=3, h=2.1, m="madera_clara", alto=0.36, tipo="estante"):
    """Mueble de pared con estantes llenos (un dibujo por estante)."""
    ww = w / max(1, round(w / 0.9)); s = [B(0, -0.16, 0, w, h, 0.03, "madera_oscura"), INV(0, 0, 0, w, h, 0.36), B(0, 0, h, w, 0.05, 0.38, m), B(0, 0, 0, w, 0.1, 0.36, m)] + [B(a * (w / 2 - 0.015), 0, 0, 0.03, h, 0.36, m) for a in (-1, 1)]
    dy = (h - 0.2) / n; s += [q for j in range(n) for q in [B(0, 0, 0.1 + j * dy - 0.02, w - 0.04, 0.025, 0.34, m)] + [DB("%s_%d" % (dib, 1 + (i * 2 + j + int(abs(x * 3))) % k), -w / 2 + ww * (i + 0.5), 0.06, 0.11 + j * dy, ww - 0.05, min(alto, dy - 0.08)) for i in range(max(1, round(w / 0.9)))]]
    return pon(M, s, x, z, y, rot, botin=tipo, dim=(w, h, 0.36))
def perchero_ropa(M, x, z, y=0, rot=0, w=1.3):
    """Perchero de dos frentes, lleno."""
    k = M.rnd.randint(1, 4); s = [SG([a * w / 2, 0.02, b * 0.24], [a * w / 2, 0.06, -b * 0.24], 0.04, "acero_brillo") for a in (-1, 1) for b in (1,)] + [SG([a * w / 2, 0.04, 0], [a * w / 2, 1.42, 0], 0.035, "acero_brillo") for a in (-1, 1)] + [SG([-w / 2, 1.42, 0], [w / 2, 1.42, 0], 0.035, "acero_brillo")]
    s += [B(0, 0, 0.42, w - 0.1, 0.96, 0.34, "tela_oscura"), DB("ropa_colgada_%d" % k, 0, 0.173, 0.36, w - 0.06, 1.04), DB("ropa_colgada_%d" % (1 + k % 4), 0, -0.173, 0.36, w - 0.06, 1.04, rot=180), INV(0, 0, 0, w, 1.45, 0.42)]
    return pon(M, s, x, z, y, rot, botin="ropero", dim=(w, 1.4, 0.42))
def mesa_ropa(M, x, z, y=0, rot=0, w=1.5, dib="ropa_doblada", m="madera_clara"):
    s = [B(0, 0, 0.74, w, 0.05, 0.8, m), B(0, 0, 0.2, w - 0.12, 0.03, 0.7, m), INV(0, 0, 0, w, 0.95, 0.8)] + [B(a * (w / 2 - 0.05), b * 0.34, 0, 0.05, 0.74, 0.05, "metal_negro") for a in (-1, 1) for b in (-1, 1)]
    s += [B(-w / 2 + 0.27 + i * 0.32, b * 0.2, 0.79, 0.27, 0.05 * M.rnd.randint(1, 4), 0.32, M.rnd.choice(ROPA)) for i in range(int((w - 0.1) / 0.32)) for b in (-1, 1)] + [DB(dib + "_%d" % M.rnd.randint(1, 3), 0, b * 0.33, 0.24, w - 0.2, 0.36, rot=0 if b > 0 else 180) for b in (-1, 1)]
    return pon(M, s, x, z, y, rot, botin="comoda", dim=(w, 0.9, 0.8))
def isla(M, x, z, y=0, rot=0, w=1.6, dib="celulares", m="equipo_blanco"):
    """Isla para probar aparatos: tapa blanca con productos y pantallitas."""
    s = [B(0, 0, 0, w - 0.2, 0.86, 0.6, m), B(0, 0, 0.86, w, 0.05, 0.86, "equipo_blanco"), B(0, 0, 0, w - 0.1, 0.06, 0.7, "metal_negro"), INV(0, 0, 0, w, 0.92, 0.86)]
    for i in range(int(w / 0.42)):
        for b in (-1, 1): a = -w / 2 + 0.24 + i * 0.4; s += [B(a, b * 0.24, 0.91, 0.09, 0.09, 0.06, "gris_oscuro"), B(a, b * 0.25, 0.98, 0.1, 0.19, 0.012, "metal_negro", r3=[-20 * b, 0]), B(a, b * 0.256, 0.99, 0.085, 0.165, 0.012, M.rnd.choice(["pantalla_on", "pantalla_verde", "led_azul"]), r3=[-20 * b, 0])]
    return pon(M, s, x, z, y, rot, botin="electronica", dim=(w, 0.95, 0.86))
def probador(M, x, z, y=0, rot=0, w=1.0, m="cortina_bordo", abierto=False):
    """Probador con cortina, espejo y banquito."""
    s = [B(a * (w / 2 - 0.02), 0, 0.1, 0.04, 2.0, 1.1, "madera_clara") for a in (-1, 1)] + [B(0, -0.5, 0.35, w * 0.6, 1.5, 0.02, "espejo"), B(0.22, -0.35, 0, 0.32, 0.45, 0.3, "madera_noble"), SG([-w / 2, 2.05, 0.52], [w / 2, 2.05, 0.52], 0.03, "acero_brillo")] + [INV(a * (w / 2 - 0.02), 0, 0, 0.05, 2.1, 1.1) for a in (-1, 1)]
    c = 0.22 if abierto else w - 0.08; s += [B((-w / 2 + 0.03 if abierto else -c / 2) + (k + 0.5) * c / 6, 0.52 + 0.018 * (-1) ** k, 0.15, c / 6 + 0.01, 1.88, 0.03, m) for k in range(6)]
    if not abierto: s.append(INV(0, 0.52, 0, w, 2.05, 0.06))
    return pon(M, s, x, z, y, rot, cub=True)
def sillon_peluqueria(M, x, z, y=0, rot=0, m="cuero"):
    return pon(M, [C(0, 0, 0, 0.6, 0.04, "acero_brillo"), C(0, 0, 0.04, 0.09, 0.4, "acero_brillo"), B(0, 0, 0.44, 0.52, 0.14, 0.5, m), B(0, -0.26, 0.56, 0.5, 0.55, 0.1, m, r3=[-8, 0]), B(0, -0.32, 1.1, 0.26, 0.16, 0.08, m)] + [B(a * 0.29, 0.02, 0.6, 0.06, 0.1, 0.4, "acero_brillo") for a in (-1, 1)] + [B(0, 0.42, 0.2, 0.36, 0.03, 0.16, "acero_brillo"), INV(0, 0, 0, 0.62, 1.2, 0.68)], x, z, y, rot)
def tocador_peluqueria(M, x, z, y=0, rot=0, w=1.3):
    pon(M, [B(0, 0, 0.72, w, 0.05, 0.36, "marmol_negro"), B(0, -0.03, 0, w - 0.1, 0.72, 0.28, "madera_noble"), B(0, -0.17, 0.95, w * 0.62, 1.2, 0.02, "espejo")] + [B(a * w * 0.36, -0.165, 0.95, 0.05, 1.2, 0.03, "farol_on") for a in (-1, 1)] + [C(-0.45 + 0.09 * k, 0.02, 0.77, 0.06, 0.16 + 0.03 * (k % 3), ["cont_azul", "equipo_blanco", "vidrio_ambar", "cont_rojo"][k % 4]) for k in range(4)] + [B(0.35, 0.02, 0.77, 0.2, 0.07, 0.09, "metal_negro", rot=20), INV(0, 0, 0, w, 0.85, 0.36)], x, z, y, rot, botin="comoda", dim=(w, 0.9, 0.36)); hz(M, x, z, y + 1.6, rot, 0, 0.4, 7, CAL, r_=4)
def bateria(M, x, z, y=0, rot=0):
    c = lambda a, b, h, d, k, m="cont_rojo": [C(a, b, h, d, k, m), C(a, b, h + k, d + 0.02, 0.02, "equipo_blanco")]
    return pon(M, [T_(0, 0.02, 0.29, [[0, -0.22], [0.28, -0.22], [0.29, -0.2], [0.29, 0.2], [0.28, 0.22], [0, 0.22]], "cont_rojo", "z", 20), T_(0, 0.246, 0.29, [[0, 0], [0.26, 0], [0.26, 0.004], [0, 0.006]], "equipo_blanco", "z", 20)] + c(-0.22, -0.05, 0.62, 0.3, 0.2) + c(0.2, -0.05, 0.62, 0.32, 0.22) + c(0.62, -0.3, 0.3, 0.42, 0.36) + c(-0.6, -0.42, 0.5, 0.36, 0.14, "acero_brillo") + [q for a, b, h in ((-0.75, 0.0, 1.05), (0.75, 0.05, 1.15)) for q in (SG([a, 0, b], [a, h, b], 0.025, "acero_brillo"), T_(a, b, h, [[0, 0.04], [0.04, 0.03], [0.24, 0], [0.24, 0.006], [0, 0.05]], "oro", lados=20))] + [C(0, -0.72, 0.45, 0.34, 0.08, "cuero"), C(0, -0.72, 0, 0.05, 0.45, "acero_brillo"), INV(0, -0.2, 0, 1.6, 0.9, 1.1)], x, z, y, rot)

# ------------------------------------------------------------------------------------------------ juegos
def arcade(M, x, z, y=0, rot=0, k=1, m=None):
    """Máquina de videojuegos (se le saca la plata)."""
    m = m or ["cont_azul", "cont_rojo", "metal_negro", "cont_naranja", "cont_verde"][k % 5]; lat = [[-0.4, 0], [0.4, 0], [0.4, 0.75], [0.46, 0.95], [0.2, 1.12], [0.1, 1.55], [0.36, 1.68], [0.36, 1.92], [-0.4, 1.92]]
    s = []
    for a in (-0.35, 0.35): n = len(lat); v = [[a + e, h, b] for e in (-0.02, 0.02) for b, h in lat]; s.append({"s": "malla", "v": v, "f": [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, i + n, (i + 1) % n + n, (i + 1) % n] for i in range(n)], "m": m, "solid": False, "tag": ""})
    s += [B(0, 0, 0.02, 0.66, 0.78, 0.76, "metal_negro"), B(0, 0.29, 0.86, 0.66, 0.05, 0.32, "gris_oscuro", r3=[0, 0]), B(0, -0.1, 0.9, 0.66, 1.0, 0.56, "metal_negro"), DB("arcade_%d" % k, 0, 0.185, 1.12, 0.52, 0.42), B(0, 0.34, 1.68, 0.66, 0.22, 0.02, "neon_%s" % ["azul", "rosa", "violeta", "rojo"][k % 4]), B(0, 0.1, 1.64, 0.66, 0.28, 0.5, "metal_negro"), B(0, 0.385, 0.42, 0.2, 0.24, 0.012, "acero_cepillado"), C(-0.18, 0.3, 0.91, 0.02, 0.09, "acero_brillo"), E(-0.18, 0.3, 0.99, 0.05, 0.05, 0.05, "cont_rojo")] + [C(0.02 + 0.08 * i, 0.3 + 0.03 * (i % 2), 0.91, 0.04, 0.02, ["cont_amarillo", "cont_verde", "cont_azul"][i]) for i in range(3)] + [INV(0, 0, 0, 0.76, 1.92, 0.84)]
    pon(M, s, x, z, y, rot, tag="maquina", botin="registradora", dim=(0.76, 1.6, 0.84)); hz(M, x, z, y + 1.35, rot, 0, 0.6, 5, [(0.4, 0.6, 1.0), (1.0, 0.45, 0.8), (0.65, 0.45, 1.0), (1.0, 0.5, 0.4)][k % 4], r_=3, sigue=1)
def simulador(M, x, z, y=0, rot=0, m="cont_rojo"):
    """Simulador de carreras: butaca, volante y pantalla."""
    pon(M, [B(0, 0.62, 0, 0.9, 1.0, 0.4, m), B(0, 0.55, 1.0, 0.96, 0.62, 0.12, "metal_negro"), DB("arcade_3", 0, 0.485, 1.04, 0.86, 0.54, rot=180), T_(0, 0.33, 0.86, [[0.15, -0.015], [0.17, 0], [0.15, 0.015]], "metal_negro", "z", 18), B(0, 0, 0, 0.8, 0.2, 1.5, m), B(0, -0.35, 0.2, 0.5, 0.2, 0.5, "metal_negro"), B(0, -0.62, 0.3, 0.5, 0.8, 0.12, "cuero_rojo", r3=[10, 0]), INV(0, 0, 0, 0.92, 1.3, 1.6)], x, z, y, rot, tag="maquina"); hz(M, x, z, y + 1.35, rot, 0, 0.1, 5, (1.0, 0.6, 0.4), r_=3, sigue=1)
def grua_peluches(M, x, z, y=0, rot=0):
    r = M.rnd; pon(M, [B(0, 0, 0, 0.95, 0.8, 0.85, "cont_rojo"), B(0, 0, 0.8, 0.95, 0.04, 0.85, "equipo_blanco"), B(0, 0, 1.8, 0.95, 0.22, 0.85, "cont_rojo"), B(0, 0, 1.785, 0.7, 0.015, 0.5, "farol_on")] + [B(a * 0.46, b * 0.41, 0.84, 0.03, 0.96, 0.03, "acero_brillo") for a in (-1, 1) for b in (-1, 1)] + [E(r.uniform(-0.36, 0.36), r.uniform(-0.32, 0.32), 0.84 + r.uniform(0, 0.12), 0.2, 0.2, 0.2, r.choice(["carton", "ropa_b", "cont_amarillo", "cont_azul", "flor_a", "cont_verde", "equipo_blanco"])) for _ in range(16)] + [SG([0.1, 1.78, 0], [0.1, 1.42, 0], 0.02, "acero_brillo"), C(0.1, 0, 1.36, 0.08, 0.07, "acero_brillo")] + [SG([0.1, 1.37, 0], [0.1 + a, 1.26, b], 0.015, "acero_brillo") for a, b in ((0.08, 0), (-0.06, 0.06), (-0.06, -0.06))] + [B(0.2, 0.44, 0.66, 0.4, 0.05, 0.12, "metal_negro"), INV(0, 0, 0, 0.95, 2.02, 0.85)], x, z, y, rot, tag="maquina", botin="registradora", dim=(0.95, 1.0, 0.85)); hz(M, x, z, y + 1.6, rot, 0, 0, 7, (1.0, 0.85, 0.9), r_=3, sigue=1)
def tejo(M, x, z, y=0, rot=0):
    """Mesa de tejo de aire."""
    pon(M, [B(0, 0, 0.62, 1.15, 0.2, 2.2, "cont_azul"), B(0, 0, 0.82, 1.0, 0.012, 2.05, "equipo_blanco"), B(0, 0, 0.834, 1.0, 0.002, 0.03, "cont_rojo")] + [B(a * 0.55, 0, 0.82, 0.05, 0.05, 2.2, "metal_negro") for a in (-1, 1)] + [B(0, b * 1.08, 0.82, 1.15, 0.05, 0.05, "metal_negro") for b in (-1, 1)] + [B(a * 0.42, b * 0.85, 0, 0.14, 0.62, 0.14, "metal_negro") for a in (-1, 1) for b in (-1, 1)] + [C(a, b, 0.834, 0.11, 0.05, "cont_rojo") for a, b in ((0.1, 0.8), (-0.15, -0.8))] + [C(0.2, 0.3, 0.834, 0.07, 0.01, "metal_negro"), INV(0, 0, 0, 1.15, 0.87, 2.2)], x, z, y, rot)

# ------------------------------------------------------------------------------------------------ patio
def baranda_vidrio(M, x0, z0, x1, z1, y):
    """Baranda del balcón: vidrio (no se dibuja, está limpio), zócalo y pasamanos de acero. Se tira por encima y a través."""
    L = math.hypot(x1 - x0, z1 - z0); n = max(1, round(L / 1.6)); an = math.degrees(math.atan2(z1 - z0, x1 - x0))
    M.seg([x0, y + 1.06, z0], [x1, y + 1.06, z1], 0.05, "madera_noble", "baranda"); M.caja((x0 + x1) / 2, (z0 + z1) / 2, y, L, 0.12, 0.05, "acero_cepillado", False, an, "baranda"); M.seg([x0, y + 0.6, z0], [x1, y + 0.6, z1], 0.015, "acero_brillo", "baranda"); M.seg([x0, y + 0.85, z0], [x1, y + 0.85, z1], 0.015, "acero_brillo", "baranda"); M.seg([x0, y + 0.35, z0], [x1, y + 0.35, z1], 0.015, "acero_brillo", "baranda")
    for k in range(n + 1): t = k / n; M.caja(x0 + (x1 - x0) * t, z0 + (z1 - z0) * t, y, 0.03, 1.04, 0.05, "acero_brillo", False, an, "baranda")
    M.bloque((x0 + x1) / 2, (z0 + z1) / 2, y, L, 1.08, 0.09, an, jugador=True, tag="baranda")
def mecanica(M, x0, x1, z0, z1, y0, y1, sube, n="Escalera mecánica"):
    """Escalera mecánica de un ancho de 1,4 m (parada: es de noche): escalones con ranuras, costados cerrados y pasamanos negro. Ocupa x0…x1; maciza abajo."""
    M.escalera(x0, z0 + 0.12, x1, z1 - 0.12, y0, y1, sube, "hormigon", "acero_cepillado", "metal_negro", "", n, macizo=True, abajo=False); a, b = (x0, x1) if sube == "e" else (x1, x0); s = 1 if b > a else -1
    for z in (z0 + 0.06, z1 - 0.06):
        P = lambda u, h: [[u, h, z - 0.06], [u, h, z + 0.06]]; pts = [(a, y0), (a, y0 + 0.86), (b, y1 + 0.86), (b, y0)]; v = [q for u, h in pts for q in P(u, h)]
        M.malla(v, [[0, 2, 4, 6], [1, 7, 5, 3], [0, 1, 3, 2], [2, 3, 5, 4], [4, 5, 7, 6], [6, 7, 1, 0]], "acero_cepillado", "zanca")
        M.seg([a - s * 0.35, y0 + 0.92, z], [a, y0 + 0.92, z], 0.1, "metal_negro", "baranda"); M.seg([a, y0 + 0.92, z], [b, y1 + 0.92, z], 0.1, "metal_negro", "baranda"); M.seg([b, y1 + 0.92, z], [b + s * 0.35, y1 + 0.92, z], 0.1, "metal_negro", "baranda")
        for u, y in ((a - s * 0.2, y0), (b + s * 0.2, y1)): M.caja(u, z, y, 0.4, 0.88, 0.12, "acero_cepillado", True, 0, "zanca")
        t = 8; [M.bloque(a + (b - a) * (k + 0.5) / t, z, y0, abs(b - a) / t + 0.02, (y1 - y0) * (k + 1) / t + 0.95, 0.12, 0, tag="zanca") for k in range(t)]
        M.caja((a + b) / 2, z + (0.064 if z > (z0 + z1) / 2 else -0.064), y0 + 0.02, 0.6, 0.1, 0.006, "led_azul", False, 0, "zanca")
def fuente(M, x, z, y=0, r=1.7):
    M.torno(x, z, y, [[r, 0], [r, 0.42], [r + 0.08, 0.44], [r + 0.08, 0.52], [r - 0.28, 0.52], [r - 0.28, 0.3], [0, 0.3]], "marmol", "y", 32, "fuente"); M.torno(x, z, y + 0.4, [[r - 0.28, 0], [0, 0.002]], "agua_pecera", "y", 32, "fuente"); M.torno(x, z, y + 0.3, [[0.3, 0], [0.16, 0.2], [0.13, 0.75], [0.7, 0.95], [0.72, 1.0], [0.1, 0.93], [0.08, 1.5], [0.38, 1.62], [0.39, 1.66], [0, 1.6]], "marmol", "y", 24, "fuente")
    for k in range(6): a = k * math.pi / 3; M.luz("foco", x + math.cos(a) * (r - 0.6), z + math.sin(a) * (r - 0.6), y + 0.62, 5, [0.55, 0.8, 1.0], 4, sigue=1); M.seg([x + math.cos(a) * 0.68, y + 1.27, z + math.sin(a) * 0.68], [x + math.cos(a) * 0.86, y + 0.42, z + math.sin(a) * 0.86], 0.02, "vidrio_mate", "fuente")
    M.P("cyl", x, z, y, 2 * r + 0.16, 0.52, 2 * r + 0.16, "", True, 0, "fuente", invis=True); M.P("cyl", x, z, y, 0.6, 1.9, 0.6, "", True, 0, "fuente", invis=True)
    for k in range(11): a = M.rnd.uniform(0, 6.28); d = M.rnd.uniform(0.4, r - 0.4); M.cil(x + math.cos(a) * d, z + math.sin(a) * d, y + 0.403, 0.03, 0.003, "oro", False, "fuente")
def cantero(M, x, z, y=0, rot=0, w=2.4, d=0.9, tipo="palmera", alto=2.4, banco=True, n=1, tierra="tierra"):
    """Cantero de mármol con banco de madera alrededor y plantas de verdad."""
    import muebles as F
    pon(M, [B(0, 0, 0, w, 0.62, d, "marmol"), B(0, 0, 0.62, w - 0.12, 0.02, d - 0.12, tierra), INV(0, 0, 0, w, 0.64, d)] + ([q for b in (-1, 1) for q in (B(0, b * (d / 2 + 0.22), 0.38, w, 0.06, 0.42, "madera_noble"), B(-w / 2 + 0.2, b * (d / 2 + 0.22), 0, 0.08, 0.38, 0.36, "metal_negro"), B(w / 2 - 0.2, b * (d / 2 + 0.22), 0, 0.08, 0.38, 0.36, "metal_negro"), INV(0, b * (d / 2 + 0.22), 0, w, 0.44, 0.42))] if banco else []), x, z, y, rot, tag="cantero"); a = math.radians(rot)
    for i in range(n): u = (i - (n - 1) / 2) * w / n; F.planta(M, x + math.cos(a) * u, z + math.sin(a) * u, y + 0.62, alto, tipo, tierra=False)
def banco_plaza(M, x, z, y=0, rot=0, w=1.8): return pon(M, [B(0, -0.12 + 0.12 * k, 0.42, w, 0.04, 0.1, "madera_noble") for k in range(4)] + [B(a * (w / 2 - 0.2), 0.05, 0, 0.06, 0.42, 0.44, "metal_negro") for a in (-1, 1)] + [INV(0, 0.05, 0, w, 0.46, 0.48)], x, z, y, rot, tag="mueble")
def totem(M, x, z, y=0, rot=0, a="promo_1", b="promo_8"):
    """Cartel de pie con luz adentro, dos caras."""
    pon(M, [B(0, 0, 0, 1.3, 0.24, 0.3, "metal_negro"), B(0, 0, 0.24, 1.3, 1.92, 0.2, "acero_cepillado"), DB(a, 0, 0.103, 0.3), DB(b, 0, -0.103, 0.3, rot=180), INV(0, 0, 0, 1.3, 2.16, 0.3)], x, z, y, rot, tag="totem")
    for k in (-1, 1): hz(M, x, z, y + 1.3, rot, 0, k * 0.5, 6, (0.95, 0.9, 0.85), r_=4, sigue=1)
def plano_edificio(M, x, z, y=0, rot=0):
    pon(M, [B(0, 0, 0, 1.1, 0.2, 0.34, "metal_negro"), B(0, 0, 0.2, 1.1, 1.75, 0.2, "metal_negro"), DB("directorio_1", 0, 0.103, 0.28), DB("directorio_1", 0, -0.103, 0.28, rot=180), INV(0, 0, 0, 1.1, 1.95, 0.34)], x, z, y, rot, tag="totem")
    for k in (-1, 1): hz(M, x, z, y + 1.2, rot, 0, k * 0.5, 5, (0.85, 0.9, 1.0), r_=4, sigue=1)
def kiosco(M, x, z, y=0, rot=0, w=2.4, d=1.8, nombre="KIOSCO", dib="cajitas", n=6, color="cartel_ambar", m="madera_noble"):
    """Isla de venta con techo, mostradores a los cuatro lados y cartel arriba."""
    s = [q for b, wd, r0 in ((d / 2 - 0.2, w, 0), (-d / 2 + 0.2, w, 180)) for q in (B(0, b, 0, wd, 0.95, 0.4, m), B(0, b, 0.95, wd + 0.06, 0.04, 0.46, "marmol_negro"), *[DB("%s_%d" % (dib, 1 + (i * 2 + (r0 > 0)) % n), -wd / 2 + 0.5 + i * 0.95, b + (0.203 if r0 == 0 else -0.203), 0.3, 0.86, 0.38, rot=r0) for i in range(int((wd - 0.1) / 0.95))])]
    s += [B(-w / 2 + 0.2, 0, 0, 0.4, 0.95, d - 0.8, m), B(-w / 2 + 0.2, 0, 0.95, 0.46, 0.04, d - 0.8, "marmol_negro"), B(w / 2 - 0.2, 0, 0, 0.4, 0.95, d - 0.8, m), B(w / 2 - 0.2, 0, 0.95, 0.46, 0.04, d - 0.8, "marmol_negro"), B(0, 0, 2.3, w + 0.2, 0.34, d + 0.2, "metal_negro"), B(0, 0, 2.285, w - 0.6, 0.015, d - 0.7, "farol_on"), INV(0, 0, 0, w, 1.0, d)] + [B(a * (w / 2 - 0.06), b * (d / 2 - 0.06), 0.95, 0.07, 1.36, 0.07, "acero_cepillado") for a in (-1, 1) for b in (-1, 1)]
    s += [q for a in (-0.7, 0.2) for q in s_caja(a, d / 2 - 0.2, 0.99, 0.22, 0.2, 0.18, M.rnd)]
    pon(M, s, x, z, y, rot, tag="mostrador", botin="registradora", dim=(w, 1.0, d)); a = math.radians(rot)
    for k, r0 in ((1, 0), (-1, 180)): M.cartel(nombre, x - math.sin(a) * k * (d / 2 + 0.115), z + math.cos(a) * k * (d / 2 + 0.115), y + 2.47, rot + r0, min(w, 0.3 * len(nombre) + 0.4), 0.3, color)
    M.luz("foco", x, z, y + 2.2, 16, list(CAL), 5)
def mesita(M, x, z, y=0, rot=0, sillas=4, m="madera_clara", silla="cont_rojo", cosas=True):
    """Mesa de patio de comidas con sillas (algunas corridas)."""
    r = M.rnd; s = [C(0, 0, 0.72, 0.82, 0.04, m), C(0, 0, 0.04, 0.07, 0.68, "acero_cepillado"), C(0, 0, 0, 0.46, 0.04, "metal_negro"), INV(0, 0, 0, 0.8, 0.76, 0.8)]
    if cosas: s += [B(0.12, 0.05, 0.76, 0.36, 0.015, 0.26, r.choice(["cont_rojo", "metal_negro", "madera_oscura"]), rot=r.uniform(-30, 30)), C(-0.2, 0.1, 0.76, 0.07, 0.13, "equipo_blanco"), B(0.1, 0.04, 0.775, 0.12, 0.05, 0.1, "carton", rot=20)]
    for k in range(sillas):
        a = k * 360 / sillas + r.uniform(-14, 14); d = 0.66 + r.uniform(0, 0.12); c = math.radians(a); s += mete([B(0, 0, 0.43, 0.4, 0.03, 0.4, silla), B(0, -0.19, 0.46, 0.4, 0.38, 0.03, silla, r3=[-8, 0])] + [B(e * 0.17, f * 0.17, 0, 0.025, 0.43, 0.025, "acero_brillo") for e in (-1, 1) for f in (-1, 1)] + [INV(0, 0, 0, 0.4, 0.8, 0.4)], -math.sin(c) * -d, math.cos(c) * -d, 0, a)
    return pon(M, s, x, z, y, rot, tag="mesa")
def colgantes(M, x, z, y, n=5, r=1.6, d=0.42, m="oro", e=16):
    """Racimo de lámparas esféricas colgando a distintas alturas desde el cielo del patio."""
    for k in range(n):
        a = k * 2.4; q = r * math.sqrt((k + 0.3) / n); u, v = x + math.cos(a) * q, z + math.sin(a) * q; h = 0.7 + (k * 7 % 5) * 0.34; M.seg([u, y, v], [u, y - h, v], 0.015, "metal_negro", "luminaria"); M.torno(u, v, y - h - 0.05, [[0, 0.08], [0.06, 0.07], [0.07, 0]], m, "y", 12, "luminaria"); M.torno(u, v, y - h - 0.05 - d, [[0, 0], [d * 0.32, d * 0.1], [d * 0.5, d * 0.5], [d * 0.32, d * 0.9], [0, d]], "farol_on", "y", 14, "luminaria"); M.luz("foco", u, v, y - h - d - 0.12, e, list(CAL), 8)
def pelotero(M, x, z, y=0, w=3.4, d=2.6):
    """Pileta de pelotas con bordes de goma y tobogán."""
    r = M.rnd; s = [B(a * (w / 2), 0, 0, 0.24, 0.62, d + 0.24, m) for a, m in ((-1, "cont_rojo"), (1, "cont_azul"))] + [B(0, b * d / 2, 0, w - 0.24, 0.62, 0.24, m) for b, m in ((-1, "cont_amarillo"), (1, "cont_verde"))] + [DB("pelotas_%d" % (1 + (i + j) % 2), -w / 2 + 0.12 + (w - 0.24) * (i + 0.5) / 3, -d / 2 + 0.12 + (d - 0.24) * (j + 0.5) / 2, 0.44, (w - 0.24) / 3, (d - 0.24) / 2, cara="t") for i in range(3) for j in range(2)]
    s += [T_(r.uniform(-w / 2 + 0.3, w / 2 - 0.3), r.uniform(-d / 2 + 0.3, d / 2 - 0.3), 0.41 + r.uniform(0, 0.05), [[0, 0], [0.045, 0.02], [0.055, 0.055], [0.035, 0.1], [0, 0.11]], r.choice(["cont_rojo", "cont_amarillo", "cont_azul", "cont_verde", "cont_naranja"]), lados=8) for _ in range(34)] + [INV(0, 0, 0, w + 0.24, 0.64, d + 0.24)]
    pon(M, s, x, z, y, 0, tag="mueble")
def tobogan(M, x, z, y=0, rot=0):
    pon(M, [B(0, -0.9, 0, 0.9, 1.3, 0.9, "cont_azul"), B(0, -0.9, 1.3, 0.96, 0.06, 0.96, "cont_amarillo"), {"s": "malla", "v": [[a, h, b] for b, h in ((-0.45, 1.36), (0.9, 0.2), (1.3, 0.16)) for a in (-0.32, 0.32)] + [[a, h - 0.06, b] for b, h in ((-0.45, 1.36), (0.9, 0.2), (1.3, 0.16)) for a in (-0.32, 0.32)], "f": [[0, 2, 3, 1], [2, 4, 5, 3], [6, 7, 9, 8], [8, 9, 11, 10], [4, 10, 11, 5]], "m": "cont_rojo", "solid": False, "tag": ""}] + [q for a in (-0.36, 0.36) for q in (SG([a, 1.5, -0.45], [a, 0.34, 0.9], 0.1, "cont_amarillo"), SG([a, 1.36, -1.3], [a, 2.0, -1.3], 0.05, "cont_verde"), SG([a, 1.36, -0.5], [a, 2.0, -0.5], 0.05, "cont_verde"))] + [SG([-0.36, 2.0, -1.3], [0.36, 2.0, -1.3], 0.05, "cont_verde"), INV(0, -0.9, 0, 0.95, 2.0, 0.95), INV(0, 0.35, 0, 0.8, 0.9, 1.6)], x, z, y, rot)
def bloques_goma(M, x, z, y=0, rot=0):
    pon(M, [B(0, 0, 0, 0.6, 0.6, 0.6, "cont_verde"), B(0.62, 0.1, 0, 0.5, 0.5, 0.5, "cont_amarillo", rot=20), C(0.05, 0, 0.6, 0.45, 0.4, "cont_rojo"), E(-0.6, 0.15, 0, 0.55, 0.55, 0.55, "cont_azul"), INV(0.05, 0.05, 0, 1.6, 0.95, 0.65)], x, z, y, rot)
def oso(M, x, z, y=0, rot=0, h=1.5, m="carton"):
    k = h / 1.5; pon(M, [E(0, 0, 0, 0.9 * k, 0.9 * k, 0.75 * k, m), E(0, 0.02, 0.75 * k, 0.62 * k, 0.6 * k, 0.55 * k, m), E(0, 0.28 * k, 0.86 * k, 0.24 * k, 0.2 * k, 0.16 * k, "tela_crema"), E(0, 0.35 * k, 0.99 * k, 0.07 * k, 0.05 * k, 0.05 * k, "metal_negro")] + [E(a * 0.24 * k, 0, 1.24 * k, 0.2 * k, 0.2 * k, 0.1 * k, m) for a in (-1, 1)] + [E(a * 0.12 * k, 0.24 * k, 1.06 * k, 0.05 * k, 0.05 * k, 0.04 * k, "metal_negro") for a in (-1, 1)] + [E(a * 0.46 * k, 0.16 * k, 0.36 * k, 0.24 * k, 0.44 * k, 0.28 * k, m) for a in (-1, 1)] + [E(a * 0.26 * k, 0.42 * k, 0, 0.3 * k, 0.28 * k, 0.5 * k, m) for a in (-1, 1)] + [B(0, 0.24 * k, 0.72 * k, 0.24 * k, 0.1 * k, 0.05 * k, "cont_rojo"), INV(0, 0.1 * k, 0, 0.95 * k, 1.35 * k, 0.9 * k)], x, z, y, rot)
def podio_auto(M, x, z, y=0, rot=30, m="auto_rojo"):
    """El auto del sorteo sobre su tarima redonda."""
    import muebles as F
    M.torno(x, z, y, [[2.75, 0], [2.75, 0.2], [2.7, 0.24], [0, 0.24]], "metal_negro", "y", 36, "tarima"); M.torno(x, z, y + 0.08, [[2.765, 0], [2.765, 0.05]], "farol_on", "y", 36, "luminaria"); M.P("cyl", x, z, y, 5.5, 0.24, 5.5, "", True, 0, "tarima", invis=True); F.auto(M, x, z, y + 0.24, rot, m, "sedan")
    for a in range(6): c = a * math.pi / 3 + 0.4; M.luz("foco", x + math.cos(c) * 2.9, z + math.sin(c) * 2.9, y + 1.9, 9, list(CAL), 5)
def puesto(M, x0, x1, zc, y, nombre, menu, color, m, plancha=True):
    """Puesto de comidas contra la pared sur: mostrador con caja, menú encendido y cocina atrás (el frente mira al norte). zc = eje del mostrador."""
    import muebles as F; import vida as V
    w = x1 - x0; cx = (x0 + x1) / 2; s = [B(0, 0, 0.08, w, 0.94, 0.62, m), B(0, 0, 0, w - 0.1, 0.08, 0.5, "metal_negro"), B(0, 0, 1.02, w + 0.04, 0.04, 0.7, "acero_cepillado"), INV(0, 0, 0, w, 1.06, 0.64), B(0, 0.05, 2.46, w, 0.52, 0.5, color), INV(0, 0.05, 2.46, w, 0.5, 0.5)] + [B(-w / 2 + 0.6 + i * 0.5, 0.08, 1.06, 0.34, 0.02, 0.26, "cont_rojo") for i in range(2)] + V.s_frascos(w / 2 - 1.5, 0.05, 1.06)
    M.mueble(s, cx, zc, y, 180, False, "mostrador"); M.botin("cajon", cx, zc, y, 180, (w, 1.0, 0.62)); registradora(M, x1 - 0.7, zc, y + 1.06, 180); M.cartel(nombre, cx, zc - 0.32, y + 2.72, 180, 0.42 * len(nombre) + 0.6, 0.42, "cartel_ambar")
    zf = zc + 1.95; [M.dib("menu_%d" % menu, cx + a, zf + 0.115, y + 1.95, 180, 1.4, 0.7) for a in (-0.85, 0.85)]; M.luz("foco", cx, zf - 0.4, y + 2.3, 9, [1.0, 0.85, 0.6], 4, sigue=1); M.luz("foco", cx, zc - 0.6, y + 2.3, 14, list(CAL), 5); M.caja(cx, zc - 0.05, y + 2.445, w - 0.4, 0.015, 0.16, "farol_on", False, 0, "luminaria")
    F.cocina(M, x0 + 0.7, zf - 0.25, y, 180) if plancha else F.heladera(M, x0 + 0.6, zf - 0.27, y, 180); F.mesada(M, cx + 0.35, zf - 0.24, y, 180, w=w - 2.6, alacena=False, tapa="acero_cepillado", m="acero_cepillado"); F.heladera(M, x1 - 0.55, zf - 0.27, y, 180)
