"""CASCOS Y PROTECTOR DE CUELLO de Oliver, hechos para este juego (27/12/2026) con el taller y las medidas de cabeza de Operación Nexus (commit c9cfad85).
  EQUIPO=<tools/nightfall_lab/equipo de Nexus> TEX=<texturas> [MODO=juego] blender -b --factory-startup -P cabezas.py -- <vigia|mandibula|fortaleza|obsidiana|cuello> <carpeta con oper.npz> <salida.blend>
oper.npz: el cuerpo del juego en las medidas de Nexus (medidas.py). Después, lo mismo que las mochilas: atlas.py → horneado en Cinema3DSHR → mochilas_a_juego.py → mochilas.gd."""
import sys, os; QUE, D_, SAL_ = sys.argv[sys.argv.index("--") + 1:][:3]; sys.path.insert(0, os.environ["EQUIPO"])
sys.argv = sys.argv[:sys.argv.index("--") + 1] + [D_, "~nada", SAL_]; f_ = open(os.environ["EQUIPO"] + "/cabeza.py").read(); exec(compile(f_[:f_.index('if "casco" in QUE: casco()')].replace('D, QUE, SAL = ', 'D, QUE_, SAL = ').replace('in QUE.split(",")', 'in QUE_.split(",")').replace('QUE = [q for q in', 'QUE_ = [q for q in'), "cabeza.py", "exec"))
def pintura(): m = mat("polimero", clave="pintura"); m["zona"] = "pintura"; return m          # casco pintado: lleva el color o el camuflaje elegido
def placa(az, el, k, e, m, r=2.0, sale=.0022):
    """Una placa que sigue la forma del casco: contorno en (azimut, elevación), a `k` del casco y de espesor `e`, con el canto biselado."""
    P = contorno(np.array(list(zip(az, el)), float) * .01, r * .01, .02 if not POCO else .06) * 100; c = P.mean(0); V, F, n = [], [], len(P); an = [(1.0, k), (1.0, k + e * .55), (1 - .012 * sale / .0022, k + e)] + [(q, k + e) for q in ((.72, .42, .15) if not POCO else (.5,))]
    for q, h in an:
        X_ = c + (P - c) * q; V += list(casco_p(X_[:, 0], X_[:, 1], np.full(n, h)))
    for j in range(len(an) - 1): F += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
    V.append(casco_p(c[0], c[1], k + e)); F += [((len(an) - 1) * n + i, (len(an) - 1) * n + (i + 1) % n, len(V) - 1) for i in range(n)]
    o = malla("placa", V, F, m); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); f = max(bm.faces, key=lambda f: (f.calc_center_median() - Vector(CC)).length); q = f.normal.dot(f.calc_center_median() - Vector(CC)) < 0; [g.normal_flip() for g in bm.faces] if q else None; bm.to_mesh(o.data); bm.free(); o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(35)); return o
def burlete(): ab = np.arange(0, 360, 1.6 if not POCO else 12); P = np.array([casco_p(a, borde_el(a), -.004) for a in ab]); Nn = np.array([casco_n(float(a), float(borde_el(a))) for a in ab]); barrer(P + X(0, 0, -.0005), Nn, [(x * .0052, z * .0066) for x, z in redondo(1, 10)], "goma", True, "burlete")
def riel(e0=41.0, a0=50, a1=142, cae=18):
    for s in (1, -1):
        az = np.linspace(a0, a1, 40) * s; el = e0 - cae * ss(100, 150, np.abs(az)); P = casco_p(az, el, np.full(40, .0028)); Nn = casco_n(az, el); barrer(P, Nn, [(-.013, 0), (.013, 0), (.0132, .0035), (.0095, .0068), (.0060, .0068), (.0055, .0038), (-.0055, .0038), (-.0060, .0068), (-.0095, .0068), (-.0132, .0035)], "plast", n="riel")
        for q in np.linspace(4, 35, 9).astype(int): m = marco(P[q], Nn[q], nm(np.cross(Nn[q], P[min(q + 1, 39)] - P[q - 1])) * s); caja(m.c + m.n * .0052, (.0045, .0245, .0060), "plast", .0010, m.R)
        for q in (2, 21, 37): m = marco(P[q], Nn[q], X(0, 0, 1)); tornillo(m.c + m.n * .0040, m.R, .0036, .0026)
def soporte(el=42):          # montura de la visión nocturna
    m = sobre(0, el, .0030); q = contorno([(-.024, -.030), (.024, -.030), (.028, -.006), (.019, .026), (-.019, .026), (-.028, -.006)], .005, .003); perfilado(q, .0075, "polimero", m.c + m.n * .0030, m.R, .0022); perfilado(contorno([(-.015, -.024), (.015, -.024), (.015, .012), (-.015, .012)], .003, .003), .0070, "metal", m.c + m.n * .0085, m.R, .0018); caja(m.c + m.n * .0125 - m.u * .006, (.0175, .026, .0040), "polimero", .0014, m.R); [tornillo(m.c + m.n * .0062 + m.x * a + m.u * b, m.R, .0034, .0022) for a, b in ((-.0215, -.006), (.0215, -.006), (0, .0215))]
# ---------------------------------------------------------------- la mandíbula: una faja que rodea la cara por delante, apoyada en la forma real de la cabeza
JX, JF = LAT + .026, FRE - .030
def quijada(t, v):          # t: -1 … 1 de oreja a oreja; v: 0 abajo … 1 arriba
    a = np.asarray(t, float) * math.radians(97); v = np.asarray(v, float); cz = CC[1] + .012; x = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .92 * JX; y = cz + np.where(np.cos(a) > 0, -np.abs(np.cos(a)) ** .86 * (cz - JF), .012 * -np.cos(a)); f = np.cos(np.clip(a, -math.pi / 2, math.pi / 2))
    z0 = 1.612 - .030 * f ** 1.5; z1 = 1.704 - .044 * f ** .8; e = 1 - .10 * (1 - v) - .05 * v ** 2; return np.stack([x * e, cz + (y - cz) * e, z0 + (z1 - z0) * v], -1)
def mandibula(m, gr=.007):
    nt, nv = (72, 16) if not POCO else (12, 4); T_, V_ = np.meshgrid(np.linspace(-1, 1, nt + 1), np.linspace(0, 1, nv + 1)); P = quijada(T_.ravel(), V_.ravel()); d = 1e-3; N_ = nm(np.cross(quijada(T_.ravel() + d, V_.ravel()) - quijada(T_.ravel() - d, V_.ravel()), quijada(T_.ravel(), V_.ravel() + d) - quijada(T_.ravel(), V_.ravel() - d))); cen = X(0, CC[1], 1.65); N_ *= np.sign((N_ * (P - cen)).sum(1, keepdims=True))
    ribs = .0016 * (np.abs(V_.ravel() - .5) < .16) * (np.abs(T_.ravel()) < .62); A = P + N_ * (gr * .5 + ribs)[:, None]; B = P - N_ * gr * .5; n = len(P); w = nt + 1; F = []
    for j in range(nv):
        for i in range(nt): q = (j * w + i, j * w + i + 1, j * w + w + i + 1, j * w + w + i); F += [q, tuple(n + k for k in q[::-1])]
    for i in range(nt): F += [(i, i + 1, n + i + 1, n + i), (nv * w + i, nv * w + i + 1, n + nv * w + i + 1, n + nv * w + i)]
    for j in range(nv): F += [(j * w, j * w + w, n + j * w + w, n + j * w), (j * w + nt, j * w + w + nt, n + j * w + w + nt, n + j * w + nt)]
    o = malla("mandibula", np.concatenate([A, B]), F, m); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(40))
    t = np.linspace(-1, 1, 60 if not POCO else 13)
    for v in (0.0, 1.0): C = quijada(t, np.full(len(t), v)); barrer(C, nm(C - cen), [(x * .0050, z * .0058) for x, z in redondo(1, 10 if not POCO else 6)], "goma", n="canto")
    for x in (-.34, -.17, 0, .17, .34):          # ranuras para respirar
        p, q = quijada(x, .5), quijada(x + .01, .5); mm = marco(p + nm(p - cen) * X(1, 1, 0) * (gr * .5 + .0014), (p - cen) * X(1, 1, 0)); perfilado(contorno([(-.0065, -.013), (.0065, -.013), (.0065, .013), (-.0065, .013)], .004, .002), .0022, "goma", mm.c, mm.R, .0006)
    for s in (1, -1):          # brazo hasta el riel
        a = quijada(s * .90, .85); b = casco_p(s * 78, 41, .010); c = casco_p(s * 100, 39, .010); C = curva(np.array([a, a * .5 + b * .5 + X(s * .010, 0, 0), b, c]), .003); T__ = nm(np.gradient(C, axis=0)); Nn = nm(X(s, 0, 0) - T__ * (T__ @ X(s, 0, 0))[:, None]); barrer(C, Nn, chato(.022, .0060), "polimero", n="brazo"); mm = marco(b, casco_n(s * 78., 41.)); tornillo(mm.c + mm.n * .0035, mm.R, .0062, .0030); mm = marco(a + X(s * .004, 0, 0), (s, -.2, 0)); tornillo(mm.c + mm.n * .001, mm.R, .0058, .0030)
def visera():          # la chapa de la cara, con la ventana angosta
    nt, nv = (64, 40) if not POCO else (12, 9); w = nt + 1; m = pintura()
    def cara(t, v):
        a = t * math.radians(82) * (1 - .20 * (1 - v) ** 2.2); cy = CC[1] + .004; f = np.cos(a); z = 1.578 + .205 * v; e = 1 - .20 * (1 - v) ** 1.6; return np.stack([np.sin(a) * (JX + .010) * e, cy - np.abs(f) ** .9 * (cy - JF + .010) * (1 - .10 * (1 - v) ** 2), z], -1)
    vs = np.array([0, .12, .3, .46, .56, .60, .78, .82, .92, 1.0]) if POCO else np.unique(np.r_[np.linspace(0, .60, 24), np.linspace(.60, .78, 8), np.linspace(.78, 1, 10)]); ts = np.linspace(-1, 1, w) if not POCO else np.array([-1, -.82, -.70, -.45, -.2, 0, .2, .45, .70, .82, 1.0]); nt, nv = len(ts) - 1, len(vs) - 1; w = nt + 1; T_, V_ = np.meshgrid(ts, vs); P = cara(T_.ravel(), V_.ravel()); cen = X(0, CC[1], 1.68); N_ = nm((P - cen) * X(1, 1, .25)); gr = .010; A, B = P + N_ * gr * .5, P - N_ * gr * .5; n = len(P); F = []; hay = lambda i, j: not (abs((ts[i] + ts[i + 1]) / 2) < .70 and .60 <= (vs[j] + vs[j + 1]) / 2 <= .78)
    for j in range(nv):
        for i in range(nt):
            if not hay(i, j): continue
            q = (j * w + i, j * w + i + 1, j * w + w + i + 1, j * w + w + i); F += [q, tuple(n + k for k in q[::-1])]
            for (a, b), (di, dj) in (((q[0], q[1]), (0, -1)), ((q[1], q[2]), (1, 0)), ((q[2], q[3]), (0, 1)), ((q[3], q[0]), (-1, 0))):
                if not (0 <= i + di < nt and 0 <= j + dj < nv) or not hay(i + di, j + dj): F.append((a, b, n + b, n + a))
    o = malla("visera", np.concatenate([A, B]), F, m); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(40))
    t = np.linspace(-.71, .71, 34 if not POCO else 9); vi = np.linspace(.60, .78, 3); G = np.concatenate([cara(t, np.full(len(t), v)) for v in vi]); k = len(t); malla("vidrio", G + nm((G - cen) * X(1, 1, 0)) * .001, [(j * k + i, j * k + i + 1, j * k + k + i + 1, j * k + k + i) for j in range(2) for i in range(k - 1)], "polimero", suave=True)          # vidrio blindado, casi negro
    for v in (.585, .795): C = cara(t, np.full(len(t), v)); Nn = nm((C - cen) * X(1, 1, 0)); barrer(C + Nn * .0055, Nn, chato(.0085, .0050), "metal", n="marco")
    for s in (1, -1): C = np.array([cara(s * .715, v) for v in np.linspace(.585, .795, 5)]); Nn = nm((C - cen) * X(1, 1, 0)); barrer(C + Nn * .0055, Nn, chato(.0085, .0050), "metal", n="marco")
    for x in np.linspace(-.42, .42, 7): p = cara(x, .30); mm = marco(p + nm((p - cen) * X(1, 1, 0)) * .0052, (p - cen) * X(1, 1, 0)); perfilado(contorno([(-.0040, -.012), (.0040, -.012), (.0040, .012), (-.0040, .012)], .0038, .002), .0020, "goma", mm.c, mm.R, .0005)
    for s in (1, -1):          # bisagra
        p = casco_p(s * 78, 24, .006); mm = marco(p, casco_n(s * 78., 24.)); torno([(0, -.004), (.019, -.004), (.020, -.002), (.020, .006), (.0175, .0085), (.008, .0088), (.0075, .0070), (0, .0070)], "metal", mm.c, mm.R, 28 if not POCO else 12); a = cara(s * .97, .80); C = curva(np.array([p + mm.n * .002, (p + a) / 2 + mm.n * .006, a]), .003); T__ = nm(np.gradient(C, axis=0)); barrer(C, nm(np.cross(T__, X(0, 0, 1)) * -s), chato(.026, .0060), "metal", n="brazo")
def cuello():
    """Sigue la forma del chaleco: collar partido adelante, relleno, con el paño que baja a los hombros y la lengua sobre la garganta."""
    o_ = np.load(D + "/oper.npz", allow_pickle=True); TT = BVHTree.FromPolygons(o_["V"].tolist(), o_["F"].tolist()); cy = .018
    def radio(a, z): d = X(math.sin(a), -math.cos(a), 0); q = TT.ray_cast(Vector(X(0, cy, z) + d * .35), Vector(-d), .35)[0]; return (np.array(q) - X(0, cy, z)) @ d if q is not None else .06
    az = np.linspace(-math.pi, math.pi, 97)[:-1]; arriba = np.array([1.584 + .024 * float(ss(.25, 1.5, abs(a))) + .006 * float(ss(1.9, 3.0, abs(a))) for a in az]); medio = np.array([min(.112, max(radio(a, z) for z in (1.565, 1.578, 1.59))) for a in az]); medio = np.array([np.mean([medio[(i + k) % 96] for k in range(-6, 7)]) for i in range(96)])
    def perfil(i, t):          # t: 0 abajo … 1 arriba
        a = az[i]; d = X(math.sin(a), -math.cos(a), 0); r1 = max(medio[i], .058) + .010; lado = abs(math.sin(a)); fr = max(0, math.cos(a)); z0 = 1.496 + .046 * lado ** 1.5 - .010 * fr; r0 = r1 + .018 + .040 * lado ** 2 + .006 * fr; k = float(ss(0, .75, t)); r = r0 + (r1 - r0) * k; return X(0, cy, z0 + (arriba[i] - z0) * t) + d * (r + .004 * math.sin(math.pi * t))
    nt = 14 if not POCO else 4; ii = np.arange(0, 96, 1 if not POCO else 6); w = len(ii); P = np.array([[perfil(i, t) for i in ii] for t in np.linspace(0, 1, nt + 1)]); d1 = np.roll(P, -1, 1) - np.roll(P, 1, 1); d2 = np.gradient(P, axis=0); N_ = nm(np.cross(d1, d2)); N_ *= np.sign((N_ * (P - X(0, cy, 1.54))).sum(2, keepdims=True)); gr = .013; q = P.reshape(-1, 3); nn = N_.reshape(-1, 3); arr = np.array([ruido(q, 30, 3.0) * .0022]).T * (0 if POCO else 1); A = q + nn * (gr * .55 + arr); B = q - nn * gr * .45; n = len(q); F = []
    for j in range(nt):
        for i in range(w): k = (i + 1) % w; F += [(j * w + i, j * w + k, j * w + w + k, j * w + w + i), (n + j * w + w + i, n + j * w + w + k, n + j * w + k, n + j * w + i)]
    for i in range(w): k = (i + 1) % w; F += [(i, n + i, n + k, k), (nt * w + i, nt * w + k, n + nt * w + k, n + nt * w + i)]
    u = np.array([(ii[i] / 96 * .55, j / nt * .10) for j in range(nt + 1) for i in range(w)]); o = malla("collar", np.concatenate([A, B]), F, "tela", np.concatenate([u, u])); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(55))
    for j in (0, -1): C = P[j]; Nn = nm(np.where(np.arange(3) == 2, (1 if j else -1) * 1.0, 0) + N_[j] * .35); barrer(C + N_[j] * .001, Nn, chato(gr * 1.28, .0024), "cinta", True, "ribete")
    if not POCO:
        for t in (.16, .86): k = int(round(t * nt)); puntadas(P[k] + N_[k] * (gr * .55 + .0008), N_[k], cierra=True)
    C = np.array([P[nt // 2 + (1 if not POCO else 0)][i] + N_[nt // 2 + (1 if not POCO else 0)][i] * (gr * .55 + .0012) for i in range(w)]); NN = N_[nt // 2 + (1 if not POCO else 0)]; barrer(C, NN, chato(.026, .0020), "cinta", True, "correa")          # la correa que lo cierra, con su hebilla adelante a un costado
    i = int(round(w * (.5 + .11))); m = marco(C[i] + NN[i] * .0018, NN[i], (0, 0, 1)); sr(m.c, np.stack([m.u, -m.x, m.n], 1), .025)
    L = marco(P[nt // 2][w // 2] + N_[nt // 2][w // 2] * .010 - X(0, 0, .030), nm(X(0, -1, -.30 + .62)), (0, 0, 1), 1 / .12); Q = contorno([(-.034, -.040), (.034, -.040), (.046, .026), (-.046, .026)], .012, .004); panio(Q, L, .0110, .003, "tela"); panio(contorno([(-.024, -.022), (.024, -.022), (.024, .006), (-.024, .006)], .004), encima(L, .0125), .0016, .0002, "felpa", .003, .0001, 0)          # la lengua de la garganta
    for s in (1, -1):          # broches a los tirantes del chaleco
        i = int(round(w * (.5 + s * .23))) % w; p, q = P[1][i], N_[1][i]; m = marco(p + q * .009, q); cinta(np.array([p + q * .010 + m.u * v for v in (.022, .008, -.008, -.022)]), np.repeat(q[None], 4, 0), .022, .0018); triglide(m.c + m.n * .0025, m.R, .022)
if QUE == "vigia":
    cascara(-.0085, .0, pintura()); burlete()
    for s in (1, -1):
        for a, e, w, h in ((52, 58, 9, 3.4), (76, 60, 9, 3.4), (112, 58, 9, 3.4)): placa([s * (a - w), s * (a + w), s * (a + w), s * (a - w)], [e - h, e - h, e + h, e + h], .0002, .0010, "goma", 3.0)          # respiraderos
        placa(sorted((s * 24, s * 60)) + sorted((s * 24, s * 60))[::-1], [66, 66, 78, 78], .0004, .0014, "felpa"); placa(sorted((s * 120, s * 158)) + sorted((s * 120, s * 158))[::-1], [40, 40, 58, 58], .0004, .0014, "felpa")
    riel(38, 56, 132, 14); soporte(); m = sobre(180, 22, .004); perfilado(contorno([(-.022, -.012), (.022, -.012), (.022, .012), (-.022, .012)], .008, .003), .008, "plast", m.c, m.R, .002); torno([(0, 0), (.011, 0), (.011, .007), (.0095, .009), (0, .009)], "plast", m.c + m.n * .004, m.R, 26 if not POCO else 12); interior()          # rueda de ajuste
if QUE == "mandibula": casco(); mandibula(pintura())
if QUE == "fortaleza":
    BORDE = np.array([(0, 26), (28, 25), (46, 20), (62, 8), (78, -4), (100, -9), (118, -11), (138, -14), (160, -17), (180, -18)], float); cascara(-.0085, .0045, pintura()); burlete()
    placa([-34, 34, 40, 0, -40], [36, 36, 62, 76, 62], .0045, .0045, pintura(), 5)
    for s in (1, -1): q = sorted((s * 62, s * 128)); placa([q[0] + 3, q[1] - 3, q[1], q[0]], [4, 0, 44, 44] if s > 0 else [0, 4, 44, 44], .0045, .0050, pintura(), 5); [tornillo((lambda m: m.c + m.n * .0005)(sobre(s * a, e, .0092)), sobre(s * a, e, .0092).R, .0052, .0030) for a, e in ((70, 38), (120, 38), (70, 9), (120, 6))]
    placa([152, 208, 208, 152], [2, 2, 40, 40], .0045, .0045, pintura(), 5); visera(); interior()
if QUE == "obsidiana":
    cascara(-.0085, .0, "polimero"); burlete()
    placa([-26, 26, 34, 20, -20, -34], [31, 31, 50, 62, 62, 50], .0, .0040, pintura(), 3); placa([-60, 60, 120, 180, 240], [78, 78, 78, 78, 78], .0008, .0042, pintura(), 4)
    for s in (1, -1):
        g = lambda *a: [s * x for x in a]; placa(g(32, 64, 74, 44), [36, 32, 62, 68], .0, .0040, pintura(), 3); placa(g(80, 118, 122, 84), [56, 52, 70, 72], .0, .0040, pintura(), 3); placa(g(126, 166, 166, 130), [22, 14, 58, 66], .0, .0040, pintura(), 3)
        placa(g(70, 104, 100, 76), [18, 16, 32, 34], -.004, .0060, pintura(), 4)          # orejera corta de blindaje
        P, Nn = linea([(s * 24, 64), (s * 60, 70), (s * 100, 74), (s * 150, 68)], .0042); barrer(P, Nn, chato(.0040, .0016), "metal", n="filete")
    riel(42, 52, 132, 16); soporte(43); m = sobre(180, 30, .006); caja(m.c + m.n * .008, (.058, .040, .020), "polimero", .005, m.R); caja(m.c + m.n * .0185, (.040, .024, .003), "goma", .001, m.R); caja(m.c + m.n * .019 + m.u * .015, (.012, .004, .003), "rojo" if False else "metal", .001, m.R); interior()          # contrapeso con la batería
if QUE == "cuello": cuello()
guardar(SAL_)
