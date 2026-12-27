"""MOCHILAS GRANDES de Oliver, hechas para este juego con el taller de equipo de Operación Nexus (el mismo de la Mini y la Sanitaria: misma tela, mismas costuras, mismo largo de correas).
  EQUIPO=<tools/nightfall_lab/equipo de Nexus> TEX=<texturas> [MODO=juego] blender -b --factory-startup -P mochilas.py -- <asalto|travesia> <marco.json> <salida.blend>
asalto: 262 × 400 × 95 mm, dos cierres, bolsillo de frente con mallas · travesia: 300 × 470 × 125 mm, tapa con hebillas, bolsillo alto de frente, un bolsillo de cada lado y la colchoneta enrollada abajo.
MODO=juego arma lo mismo con pocos triángulos; después atlas.py y hornear.py. El marco es el de la espalda del chaleco (el mismo donde se apoya la Sanitaria)."""
import sys, os, json; sys.path.insert(0, os.environ["EQUIPO"])
from taller import *
QUE, MARCO, SAL = sys.argv[sys.argv.index("--") + 1:][:3]; limpiar(); random.seed(21); J = json.load(open(MARCO)); X = lambda *a: np.array(a, float); c, n, u = map(np.array, J["espalda"]); H = J["alto"]
GR = QUE == "travesia"; W, HH, DD, BA = (.290, .455, .118, -.030) if GR else (.262, .400, .095, -.012); K = .16 if GR else .30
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
if not GR:
    arco(.50); arco(.80); b = frente(0, -HH * .22, -.004); bolsa(b, .200, .165, .042, "tela", .016, .10, .0020); cierre_en(b, .200, .165, .026); molle(encima(b, .0480), -.080, .080, (-.046, -.010), .040); POCO or parche(frente(0, HH * .215, .0004), .130, .052)
    for s in (1, -1): correa(s, HH * .07); correa(s, -HH * .34, .045)
    manija(HH / 2 + .004)
else:
    b = frente(0, -HH * .155, -.004); bolsa(b, .186, .225, .046, "tela", .018, .10, .0022); cierre_en(b, .186, .225, .030, -.45); molle(encima(b, .0525), -.075, .075, (-.076, -.038, .000), .037)
    # la tapa: cae sobre el frente y se cierra con dos hebillas
    t = corrida(sup, 0, BA + HH / 2 - .008); a = marco(t(X([0, 0]))[0][0] + n * DD * .46, nm(sup.u + n * .10), -n, 1 / .55); bolsa(a, W + .012, DD + .040, .052, "tela", .022, .10, .0024); POCO or parche(encima(marco(a.c - a.u * ((DD + .040) / 2 + .004) + a.n * .026, nm(n + sup.u * .12), sup.u), .001), .110, .036)
    for s in (1, -1):
        f = frente(s * .112, HH * .17, .0030); y = np.linspace(HH * .47, HH * .02, 10); Q = np.array([frente(s * .112, v, .0045 + .034 * float(np.clip((v - HH * .20) / (HH * .27), 0, 1))).c for v in y]); Q = curva(Q, .004); cinta(Q, np.broadcast_to(n, Q.shape), .022, .0019); sr(Q[len(Q) // 2] + n * .0022, np.stack([f.x, f.u, f.n], 1), .022)
        # un bolsillo de cada lado, con su solapa
        p, q = C0(X([s * (W / 2 - .002), -HH * .14])); L = marco(p[0] + n * DD * .50, nm(sup.x * s), sup.u); bolsa(L, .088, .200, .046, "tela", .014, .11, .0020); cierre_en(L, .088, .200, .030, -.5); molle(encima(L, .0525), -.030, .030, (-.050, -.014), .030); correa(s, HH * .13, 0, .55)
    manija(HH / 2 + .030, .040, .024)
    # colchoneta enrollada, atada abajo con dos correas
    r = .046; z = C0(X([0, -HH / 2 - r * .92]))[0][0] + n * DD * .48; ex = sup.x; R = np.stack([n, sup.u, ex], 1); lz = W * .56; torno([(0, -lz), (r * .30, -lz + .004), (r * .34, -lz), (r * .62, -lz + .004), (r * .66, -lz), (r * .92, -lz + .002), (r, -lz + .008), (r, lz - .008), (r * .92, lz - .002), (r * .66, lz), (r * .62, lz - .004), (r * .34, lz), (r * .30, lz - .004), (0, lz)], "goma", z, R, 36)
    for s in (1, -1): th = np.linspace(0, 2 * math.pi, 41)[:-1]; N = n * np.cos(th)[:, None] + sup.u * np.sin(th)[:, None]; Q = z + ex * s * .092 + N * (r + .0016); cinta(np.concatenate([Q, Q[:1]]), np.concatenate([N, N[:1]]), .025, .0020); sr(z + ex * s * .092 + nm(n + sup.u * .3) * (r + .0040), np.stack([ex, nm(sup.u - n * .3), nm(n + sup.u * .3)], 1), .025)
guardar(SAL)
