"""EL TREN QUE PASA (salida de MERIDIANO): entra por la vía 2 de la estación, para, abre las puertas y se va. Es un módulo aparte como el helicóptero (nf_tren_pasa).
Tres zonas horneadas una sola vez: «Coche» (14 m; el juego lo repite tres veces), «Cabina» (la trompa; en la cola va dada vuelta) y «Hoja» (cada hoja de puerta corrediza).
Ejes propios: x = marcha, piso del coche en y = 0 (a la altura del andén), andén hacia +z.   python3 tools/mapas/tren_pasa.py"""
import json, math, os
from torre_kit import Modulo, NEU, FRI, CAL
from kit import RAIZ, _r
import vida as V
from piezas import B, C, SG, T_, DB
L, A, H, XC, XH = 14.0, 1.95, 2.75, 15.0, 22.0          # largo, medio ancho, alto del coche · dónde se hornean la cabina y la hoja
PU, PW, PH = (-3.6, 3.6), 1.7, 2.1                      # puertas: centro, ancho y alto
def tren():
    M = Modulo("tren_pasa", "TREN M", [-9, -6, 34, 14], "tren", 340); M.ambientes = [{"n": "Coche", "rect": [-7, -2, 7, 2], "y": 0.0}]; c = lambda *a, **k: M.caja(*a, **k)
    ext, inn = "acero_cepillado", "pared_crema"
    # coche: piso, techo, costados con ventanas y puertas
    c(0, 0, -0.14, L, 0.14, 2 * A, "vinilico_gris", False, 0, "vagon"); c(0, 0, -0.3, L, 0.16, 2 * A - 0.1, "metal_negro", False, 0, "vagon"); c(0, 0, H, L, 0.12, 2 * A, "pared_crema", False, 0, "vagon"); c(0, 0, H + 0.12, L, 0.1, 2 * A - 0.5, ext, False, 0, "vagon")
    for s in (1, -1):
        hu = [(p, PW, PH, "paso", 0) for p in PU] if s > 0 else []; hu += [(x, w, 2.0, "ventana", 0.95) for x, w in ((-6.0, 1.3), (0, 3.4), (6.0, 1.3))] + ([] if s > 0 else [(p, 1.9, 2.0, "ventana", 0.95) for p in PU])
        M.pared("h", s * (A - 0.05), -L / 2, L / 2, 0, H, inn if s > 0 else ext, 0.1, hu, ext if s > 0 else inn, None); z = s * (A + 0.008)
        for a, b in (((-7, -4.45), (-2.75, 2.75), (4.45, 7)) if s > 0 else ((-7, 7),)): c((a + b) / 2, z, 0.52, b - a, 0.2, 0.014, "cont_azul", False, 0, "vagon"); c((a + b) / 2, z, 0.44, b - a, 0.05, 0.014, "cont_amarillo", False, 0, "vagon"); c((a + b) / 2, z, -0.28, b - a, 0.3, 0.012, "gris_oscuro", False, 0, "vagon")
    for p in PU: c(p, A - 0.2, 0.002, PW, 0.004, 0.3, "pintura_amarilla", False, 0, "piso_pintado"); c(p, A + 0.12, -0.05, PW, 0.05, 0.26, "chapa_antideslizante", False, 0, "vagon"); c(p, A + 0.012, 2.2, 0.5, 0.1, 0.03, "led_verde", False, 0, "luminaria"); M.cartel("PUERTAS AUTOMÁTICAS", p, A - 0.11, 2.42, 180, 1.4, 0.18, "cartel_azul")
    [M.cartel("LÍNEA M · CENTRAL", x, A + 0.02, 2.42, 0, 2.2, 0.24, "cartel_negro") for x in (0,)]; [M.cartel("EXPRESO MERIDIANO", 0, s * (A - 0.11), 2.4, 180 if s > 0 else 0, 2.4, 0.2, "cartel_ambar") for s in (1, -1)]
    # puntas con paso al coche de al lado
    for s in (-1, 1): M.pared("v", s * (L / 2 - 0.05), -A + 0.1, A - 0.1, 0, H, ext if s < 0 else inn, 0.1, [(0, 1.3, 2.15, "paso", 0)], inn if s < 0 else ext, None); c(s * (L / 2 + 0.0), 0, -0.02, 0.3, 0.03, 1.3, "chapa_antideslizante", False, 0, "vagon")
    # adentro: asientos, pasamanos y luz
    for x, z, w, r in ((0, A - 0.36, 4.6, 180), (0, -A + 0.36, 4.6, 0), (-5.95, -A + 0.36, 1.7, 0), (5.95, -A + 0.36, 1.7, 0), (-5.95, A - 0.36, 1.7, 180), (5.95, A - 0.36, 1.7, 180)):
        n = round(w / 0.55); M.mueble([B(-w / 2 + (i + 0.5) * w / n, 0, 0.42, w / n - 0.05, 0.05, 0.44, "cont_azul") for i in range(n)] + [B(-w / 2 + (i + 0.5) * w / n, -0.2, 0.47, w / n - 0.05, 0.42, 0.05, "cont_azul") for i in range(n)] + [B(0, -0.05, 0, w - 0.2, 0.42, 0.3, "gris_oscuro")], x, z, 0, r, False, "mueble")
    for s in (-1, 1): M.seg([-6.7, 2.02, s * 0.95], [6.7, 2.02, s * 0.95], 0.035, "acero_brillo", "vagon"); [M.seg([x, 2.02, s * 0.95], [x, H, s * 0.95], 0.025, "acero_brillo", "vagon") for x in (-6, -2, 2, 6)]
    [M.seg([x, 0, z], [x, H, z], 0.04, "cont_amarillo", "vagon") for x, z in ((-3.6, 0), (3.6, 0), (-2.55, 1.35), (2.55, 1.35), (-4.65, 1.35), (4.65, 1.35))]
    for x in (-4.7, 0, 4.7): c(x, 0, H - 0.05, 2.6, 0.05, 0.34, "panel_luz", False, 0, "luminaria"); M.luz("panel", x, 0, H - 0.09, 52, list(NEU), 7, w=2.5, d=0.3, sigue=1)
    V.papeles(M, 1.2, 0.3, 0, 3, 0.4); [M.dib("poster_%d" % k, x, -A + 0.11, 1.0, 0, 0.5, 0.7) for k, x in ((3, -2.2), (7, 2.2))] if False else None; M.dib("evacuacion_1", 4.95, -0.98, 1.4, 90, 0.42, 0.3) if False else None
    for x in (-4.6, 4.6):                              # bogies
        c(x, 0, -0.95, 2.6, 0.5, 1.7, "metal_negro", False, 0, "vagon")
        for a in (-0.8, 0.8): M.partes.append({**T_(0, -1.05, 0, [[0, 0], [0.42, 0], [0.42, 2.1], [0, 2.1]], "acero_estructura", "z", 18), "c": [x + a, -1.05], "y0": -0.73, "solid": False, "tag": "vagon"})
    # la cabina: trompa inclinada, vidrio grande y faros
    v = [[XC - 1.6, -0.3, -A], [XC + 1.5, -0.3, -A + 0.15], [XC + 1.5, -0.3, A - 0.15], [XC - 1.6, -0.3, A], [XC - 1.6, H + 0.12, -A], [XC + 0.35, H + 0.12, -A + 0.25], [XC + 0.35, H + 0.12, A - 0.25], [XC - 1.6, H + 0.12, A], [XC + 1.55, 0.95, -A + 0.15], [XC + 1.55, 0.95, A - 0.15]]
    M.malla(v, [[3, 7, 6, 9, 2], [0, 1, 8, 5, 4], [1, 2, 9, 8], [4, 5, 6, 7], [0, 4, 7, 3], [0, 3, 2, 1]], "acero_cepillado", "vagon", doble=True)
    q = lambda t, u: [XC + 1.575 - 1.2 * t, 0.95 + (H - 0.83) * t, u]; M.malla([q(0.12, -1.55), q(0.12, 1.55), q(0.82, 1.5), q(0.82, -1.5)], [[0, 1, 2, 3], [3, 2, 1, 0]], "vidrio_oscuro", "vagon")
    c(XC + 1.57, 0, 0.5, 0.05, 0.16, 3.4, "cont_azul", False, 0, "vagon"); c(XC + 1.57, 0, 0.4, 0.05, 0.06, 3.4, "cont_amarillo", False, 0, "vagon"); [(c(XC + 1.6, z, 0.1, 0.05, 0.2, 0.42, "farol_on", False, 0, "luminaria"), c(XC + 1.6, z * 0.72, 0.12, 0.05, 0.14, 0.16, "led_rojo", False, 0, "luminaria"), M.luz("foco", XC + 2.0, z, 0.3, 10, [1.0, 0.94, 0.8], 5, sigue=1)) for z in (-1.35, 1.35)]
    M.cartel("M", XC + 1.6, 0, 0.72, 270, 0.4, 0.3, "cartel_ambar"); [c(XC - 0.1, s * (A - 0.03), 0.95, 1.3, 1.0, 0.03, "vidrio_oscuro", False, 0, "vagon") for s in (-1, 1)]; [c(XC - 0.6, s * (A + 0.0), 0.52, 1.9, 0.2, 0.03, "cont_azul", False, 0, "vagon") for s in (-1, 1)]; c(XC + 1.45, 0, -0.75, 0.2, 0.45, 2.6, "metal_negro", False, 0, "vagon"); c(XC - 1.62, 0, 0, 0.04, 2.15, 1.3, "chapa_gris", False, 0, "vagon"); M.cartel("SÓLO MAQUINISTA", XC - 1.66, 0, 1.7, 90, 0.9, 0.2, "cartel_rojo")
    # hoja corrediza (0,85 × 2,08): se abre hacia un costado por afuera
    c(XH, 0, 0, PW / 2, PH - 0.02, 0.05, ext, False, 0, "hoja"); c(XH, 0.028, 0.95, 0.56, 0.95, 0.012, "vidrio_oscuro", False, 0, "hoja"); c(XH, -0.028, 0.95, 0.56, 0.95, 0.012, "vidrio_oscuro", False, 0, "hoja"); c(XH, 0.03, 0.52, PW / 2, 0.2, 0.01, "cont_azul", False, 0, "hoja"); c(XH + 0.41, 0, 0, 0.03, PH - 0.02, 0.07, "goma", False, 0, "hoja")
    for z in (3.4, -3.4): M.luz("panel", XH, z, 2.4, 40, list(NEU), 7, w=2.0, d=0.6, sigue=1); M.luz("panel", XC, z, 3.4, 46, list(NEU), 8, w=2.6, d=0.6, sigue=1)
    M.luz("panel", XC + 4.4, 0, 2.6, 40, list(NEU), 7, w=0.6, d=2.6, sigue=1); [M.luz("panel", x, 3.8, 4.0, 60, list(NEU), 9, w=2.6, d=0.4, sigue=1) for x in (-4.6, 0, 4.6)]
    M.zona_("Coche", -7.3, -2.3, 7.3, 2.3, -1.4, 3.2); M.zona_("Cabina", XC - 1.9, -2.3, XC + 1.9, 2.3, -1.2, 3.2); M.zona_("Hoja", XH - 0.8, -0.4, XH + 0.8, 0.4, -0.1, 2.4); M.zf[-1]["ppm"] = 80
    M.portales = []; M.equipo("A", 0, 0, [(-5, 0)]); M.equipo("B", 0, 0, [(5, 0)]); M.foto("tren", [9.6, 1.75, 6.4], [0, 1.1, 0], 22); M.foto("adentro", [-6.3, 1.6, 0.4], [5, 1.1, -0.2], 15); M.foto("trompa", [XC + 5.4, 1.7, 3.6], [XC, 1.0, 0], 24); M.foto("hoja", [XH + 0.6, 1.5, 3.2], [XH, 1.0, 0], 24)
    M.cerrar(apagada=0, relleno=0.22)
    # desde dónde se lo mira: adentro del coche, el andén (hacia +z) y alrededor de la cabina y de la hoja
    P, E = [], []
    def p(x, z): P.extend((_r(x, 2), 0.0, _r(z, 2))); return len(P) // 3 - 1
    for G in ([(x * 0.8, z) for x in range(-8, 9) for z in (-1.0, 0.0, 1.0)], [(x * 1.4, z) for x in range(-9, 11) for z in (2.6, 4.0, 6.0)], [(XC + 3.2 * math.cos(a / 8 * math.pi), 3.6 * math.sin(a / 8 * math.pi)) for a in range(16)], [(XH + 1.8 * math.cos(a / 6 * math.pi), 2.4 * math.sin(a / 6 * math.pi)) for a in range(12)]):
        k = [p(*g) for g in G]; E += [v_ for a, b in zip(k, k[1:]) for v_ in (a, b)]
    n = len(P) // 3; json.dump({"p": P, "e": E, "c": [0] * n, "l": [1] * n}, open(os.path.join(RAIZ, "assets", "mapas", M.id, "nav.json"), "w"), separators=(",", ":"))
if __name__ == "__main__": tren()
