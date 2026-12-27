"""MOCHILAS GRANDES de Oliver, hechas para este juego con el taller de equipo de Operación Nexus (el mismo de la Mini y la Sanitaria: misma tela, mismas costuras, mismo largo de correas).
  EQUIPO=<tools/nightfall_lab/equipo de Nexus, commit c9cfad85> TEX=<texturas> [MODO=juego] blender -b --factory-startup -P mochilas.py -- <asalto|travesia|recta|portafusil|carguera> <marco.json> <salida.blend>
asalto: 262 × 400 × 95 mm, dos cierres, bolsillo de frente con mallas · travesia: 300 × 470 × 125 mm, tapa con hebillas, bolsillo alto de frente y un bolsillo de cada lado.
recta: 270 × 430 × 70 mm, chata, frente todo de MOLLE · portafusil: 250 × 460 × 85 mm, funda larga al medio para el fusil · carguera: 330 × 510 × 130 mm, dos cuerpos, bolsillos altos a los costados.
MODO=juego arma lo mismo con pocos triángulos; después atlas.py y hornear.py. El marco es el de la espalda del chaleco (el mismo donde se apoya la Sanitaria)."""
import sys, os, json; sys.path.insert(0, os.environ["EQUIPO"])
from taller import *
QUE, MARCO, SAL = sys.argv[sys.argv.index("--") + 1:][:3]; limpiar(); random.seed(21); J = json.load(open(MARCO)); X = lambda *a: np.array(a, float); c, n, u = map(np.array, J["espalda"]); H = J["alto"]
GR = QUE == "travesia"; W, HH, DD, BA = dict(travesia=(.290, .455, .118, -.030), asalto=(.262, .400, .095, -.012), recta=(.270, .430, .070, -.016), portafusil=(.250, .460, .085, -.024), carguera=(.330, .510, .130, -.046))[QUE]; K = dict(travesia=.16, asalto=.30, recta=.12, portafusil=.04, carguera=.14)[QUE]
sup = marco(c + n * .004, n, u, 1 / .60); C0 = corrida(sup, 0, BA); afi = lambda v: 1 - K * float(ss(.35, 1, v / (HH / 2)))
prof = lambda v: DD * afi(v) + DD * .11 * max(0, 1 - (v / (HH / 2)) ** 2) ** .55
def frente(x, v, dz=0.0): p, q = C0(X([x, v])); return marco(p[0] + q[0] * (prof(v) + dz), nm(q[0] + sup.u * (.15 if v > HH * .2 else 0)), sup.u, 1 / .55)
bolsa(C0, W, HH, DD, "tela", .028, .09, .0028, paso=.0055, forma=lambda p, a, b, k: p - np.stack([0 * a, 0 * a, k * DD * K * ss(.35, 1, b)], 1))
def arco(k, y0=-.42):          # cierre: por el costado y por arriba
    P = []
    for a, b in [(-1, y0), (-1, .30), (-1, .80), (-.80, 1), (0, 1), (.80, 1), (1, .80), (1, .30), (1, y0)]: p, q = C0(X([a * (W / 2 + .003), b * (HH / 2 + .003)])); P.append(p[0] + q[0] * DD * k * afi(b * HH / 2))
    P = curva(np.array(P), .02); ce = C0(X([0, 0]))[0][0]; cierre(P, nm(P - ce - n * ((P - ce) @ n)[:, None]))
def cierre_en(b, w, h, d, y0=-.2): q = [b.c + b.x * (w / 2 + .003) * i + b.u * (h / 2 + .002) * j + b.n * d for i, j in ((-1.0, y0), (-1.0, .6), (-.85, 1.0), (0, 1.02), (.85, 1.0), (1.0, .6), (1.0, y0))]; cierre(X(*q), nm(X(*q) - (b.c + b.n * d)))
def correa(s, v, sale=0.0, hasta=0.0):          # de compresión: rodea el costado y cruza el frente
    P = []
    for k, x in ((.02, 1.02), (.5, 1.045), (.92, 1.02), (1.06, .80), (1.13, .50), (1.15, .25), (1.15, 0)):
        if x < hasta: break
        p, q = C0(X([s * x * W / 2, v])); P.append(p[0] + q[0] * (prof(v) * k + (sale if x < .8 else 0) + .001))
    P = curva(np.array(P), .004); T = nm(np.gradient(P, axis=0)); N = nm(np.cross(sup.u, T) * s); ce = C0(X([0, v]))[0][0] + n * DD * .5; N *= np.sign((N * (P - ce)).sum(1, keepdims=True)); cinta(P, N, .025, .0020); q = int(len(P) * .30); sr(P[q] + N[q] * .0018, np.stack([nm(np.cross(T[q], N[q])), T[q], N[q]], 1), .025)
def manija(z, a=.045, h=.030): p, q = C0(X([-a, z], [-a * .67, z + h * .7], [0, z + h], [a * .67, z + h * .7], [a, z])); P = curva(p + q * DD * .16, .004); T = nm(np.gradient(P, axis=0)); cinta(P, nm(np.cross(n, T)), .028, .0055)
for s in (1, -1):
    for v in (H * .33, -H * .36): p, q = sup(X([s * (W / 2 + .004), v])); m = marco(p[0], q[0], sup.u); sr(m.c, np.stack([-m.u, m.x, m.n], 1), .025)          # broches al chaleco
if QUE == "recta":
    arco(.62); molle(lambda P: (lambda C: (C[0] + C[1] * np.array([prof(v) + .001 for v in np.asarray(P)[:, 1]])[:, None], C[1]))(C0(P)), -.095, .095, tuple(HH * q for q in (-.38, -.27, -.16, -.05, .06)), .038); POCO or parche(frente(0, HH * .23, .0004), .150, .050)
    for s in (1, -1): correa(s, HH * .33, .001, .30); correa(s, -HH * .43, .002, .30)
    b = frente(0, HH * .375, -.003); cierre(X(*[b.c + b.x * q + b.n * .004 for q in (-.095, -.03, .03, .095)]), X(*[b.n] * 4)); manija(HH / 2 + .003)
elif QUE == "portafusil":
    arco(.45); fu = frente(0, -HH * .03, .002); bolsa(fu, .098, HH * .90, .050, "tela", .022, .14, .0020); y = np.linspace(-HH * .43, HH * .42, 14)          # la funda del fusil
    for s in (1, -1): cinta(np.array([fu.c + fu.u * v + fu.x * s * .032 + fu.n * .0560 for v in y]), np.repeat(fu.n[None], 14, 0), .016, .0018)
    for v in (-.150, -.020, .110):
        P = curva(np.array([fu.c + fu.u * v + fu.x * a + fu.n * d for a, d in ((-.062, .001), (-.054, .030), (-.044, .052), (0, .0590), (.044, .052), (.054, .030), (.062, .001))]), .004); T = nm(np.gradient(P, axis=0)); cinta(P, nm(np.cross(fu.u, T)) * np.sign((np.cross(fu.u, T) @ fu.n).sum()), .025, .0020); sr(fu.c + fu.u * v + fu.n * .0610, np.stack([fu.u, -fu.x, fu.n], 1), .025)
    b = marco(fu.c + fu.u * HH * .445 + fu.n * .022, nm(fu.u + fu.n * .15), -fu.n, 1 / .4); bolsa(b, .112, .070, .020, "tela", .010, .10, .0014)          # la tapa de la funda
    for s in (1, -1):
        b = frente(s * .086, -HH * .10, -.003); bolsa(b, .064, .250, .030, "tela", .013, .10, .0016); cierre(X(*[b.c + b.x * s * .012 + b.u * q + b.n * .0335 for q in (-.100, -.03, .03, .105)]), X(*[b.n] * 4)); molle(encima(b, .0335), -.030, .030, (-.095,), .030); correa(s, HH * .30, .002, .52); correa(s, -HH * .42, .036, .50)
    manija(HH / 2 + .004, .040, .026)
elif QUE == "carguera":
    b = frente(0, -HH * .085, -.014); bolsa(b, .232, .345, .078, "tela", .024, .10, .0024); cierre_en(b, .232, .345, .050, -.55); m2 = encima(b, .0865); molle(m2, -.095, .095, (-.120, -.080, -.040, .000), .038); POCO or parche(encima(marco(b.c + b.u * .085, b.n, b.u), .0840), .140, .056)
    t = corrida(sup, 0, BA + HH / 2 - .010); a = marco(t(X([0, 0]))[0][0] + n * DD * .48, nm(sup.u + n * .08), -n, 1 / .60); bolsa(a, W + .010, DD + .030, .050, "tela", .024, .10, .0024); cierre(X(*[a.c - a.u * ((DD + .030) / 2 + .002) + a.x * q + a.n * .022 for q in (-W * .42, -W * .15, W * .15, W * .42)]), X(*[-a.u] * 4))
    for s in (1, -1):
        p, q = C0(X([s * (W / 2 - .003), -HH * .06])); L = marco(p[0] + n * DD * .50, nm(sup.x * s), sup.u); bolsa(L, .100, .310, .058, "tela", .016, .11, .0022); cierre_en(L, .100, .310, .036, -.5); molle(encima(L, .0650), -.034, .034, (-.100, -.062, -.024), .034); correa(s, HH * .265, .002, .30); correa(s, -HH * .455, .002, .20)
        y = np.linspace(HH * .50, HH * .20, 9); Q = curva(np.array([frente(s * .128, v, .004 + .040 * float(np.clip((v - HH * .30) / (HH * .18), 0, 1))).c for v in y]), .004); cinta(Q, np.broadcast_to(n, Q.shape), .025, .0020); f = frente(s * .128, HH * .30, .003); sr(Q[len(Q) // 2] + n * .0024, np.stack([f.x, f.u, f.n], 1), .025)
    manija(HH / 2 + .028, .045, .028)
elif not GR:
    arco(.50); arco(.80); b = frente(0, -HH * .22, -.004); bolsa(b, .200, .165, .042, "tela", .016, .10, .0020); cierre_en(b, .200, .165, .026); molle(encima(b, .0480), -.080, .080, (-.046, -.010), .040); POCO or parche(frente(0, HH * .215, .0004), .130, .052)
    for s in (1, -1): correa(s, HH * .07); correa(s, -HH * .34, .045)
    manija(HH / 2 + .004)
else:
    b = frente(0, -HH * .155, -.012); bolsa(b, .186, .225, .046, "tela", .018, .10, .0022); cierre_en(b, .186, .225, .030, -.45); molle(encima(b, .0525), -.075, .075, (-.076, -.038, .000), .037)
    # la tapa: cae sobre el frente y se cierra con dos hebillas
    t = corrida(sup, 0, BA + HH / 2 - .008); a = marco(t(X([0, 0]))[0][0] + n * DD * .46, nm(sup.u + n * .10), -n, 1 / .55); bolsa(a, W + .012, DD + .040, .052, "tela", .022, .10, .0024); POCO or parche(encima(marco(a.c - a.u * ((DD + .040) / 2 + .004) + a.n * .026, nm(n + sup.u * .12), sup.u), .001), .110, .036)
    for s in (1, -1):
        f = frente(s * .112, HH * .17, .0030); y = np.linspace(HH * .47, HH * .02, 10); Q = np.array([frente(s * .112, v, .0045 + .034 * float(np.clip((v - HH * .20) / (HH * .27), 0, 1))).c for v in y]); Q = curva(Q, .004); cinta(Q, np.broadcast_to(n, Q.shape), .022, .0019); sr(Q[len(Q) // 2] + n * .0022, np.stack([f.x, f.u, f.n], 1), .022)
        # un bolsillo de cada lado, con su solapa
        p, q = C0(X([s * (W / 2 - .002), -HH * .14])); L = marco(p[0] + n * DD * .50, nm(sup.x * s), sup.u); bolsa(L, .088, .200, .046, "tela", .014, .11, .0020); cierre_en(L, .088, .200, .030, -.5); molle(encima(L, .0525), -.030, .030, (-.050, -.014), .030); correa(s, HH * .13, 0, .55)
    for s in (1, -1): correa(s, -HH * .455, .002, .30)
    manija(HH / 2 + .030, .040, .024)
guardar(SAL)
