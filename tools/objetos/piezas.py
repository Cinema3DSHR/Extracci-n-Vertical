# PIEZAS DE ARMAS (las carga objetos.py: mismas herramientas y mismo horneado). Ejes: +y = hacia la boca del arma, z = arriba, x = derecha. Origen = donde se apoya:
#   miras y láser: medio del riel, abajo · boca: el plano de la boca · empuñaduras, cargador y linterna de pistola: el medio de arriba · linterna: el costado del arma (x = 0)
#   culata: el plano de atrás. El color «arma» es gris neutro: el juego lo multiplica por el tono del metal de cada arma (data/montajes.json → tono).
C.update(arma=((.50, .50, .50), 1, .42), arma2=((.46, .46, .46), 0, .22), arma3=((.36, .36, .36), 0, .10), hueco=((.10, .10, .10), 0, .05), lente=((.10, .19, .36), 0, .98), lente_r=((.42, .10, .13), 0, .98), lente_t=((.44, .22, .07), 0, .95), lente_v=((.08, .34, .20), 0, .95))
def tubo_y(perfil, mat, c=(0, 0, 0), n=28, fina=False, tapas=True): return torno([(r, y) for r, y in perfil], mat, n, T(*c) @ G(-90, "X"), fina, tapas)         # perfil (radio, y) a lo largo del caño
def hueco_y(ro, ri, y0, y1, mat, c=(0, 0, 0), n=28): b = min(.0012, (ro - ri) * .3); return tubo_y([(ri, y0 + b), (ri + b, y0), (ro - b, y0), (ro, y0 + b), (ro, y1 - b), (ro - b, y1), (ri + b, y1), (ri, y1 - b), (ri, y0 + b)], mat, c, n, tapas=False)
def disco_y(r, y, mat, c=(0, 0, 0), n=24): return tubo_y([(r, y - .0006), (r, y + .0006)], mat, c, n)
def perilla(c, eje, r, h, mat="arma", raya=True):
    c, e = V(c), V(eje); cil(c, c + e * h, r, mat, 20, .0010); M = T(*c) @ V((0, 0, 1)).rotation_difference(e).to_matrix().to_4x4()
    for k in range(14): cx((0, 0, 0), (.0011, .0016, h * .7), "arma3", .0002, fina=True).data.transform(M @ G(k * 360 / 14) @ T(r, 0, h * .5))
    if raya: cx((0, r * .55, h + .0002), (.0009, r * .7, .0005), "blanco", .0001, fina=True).data.transform(M)
def garra(L, z=.0, w=.0225, h=.011, palanca=True):
    """Base que abraza el riel."""
    cx((0, 0, z + h / 2 + .001), (w + .004, L, h), "arma", .0014)
    for s in (-1, 1): cx((s * (w / 2 + .004), 0, z + .0035), (.0065, L * .82, .0110), "arma", .0016)
    if palanca: cil((w / 2 + .006, -L * .18, z + .004), (w / 2 + .0105, -L * .18, z + .004), .0052, "arma", 14); cx((w / 2 + .0105, L * .04, z + .004), (.0040, L * .42, .0085), "arma2", .0016)
    for y in (-L * .3, L * .3): cil((-w / 2 - .0085, y, z + .004), (-w / 2 - .0065, y, z + .004), .0036, "arma3", 6, .0004)

# ------------------------------------------------------------------------------------------------ miras (eje óptico: altura sobre el riel, en data/piezas.json)
def mira_rmr():
    cx((0, 0, .0045), (.0265, .046, .009), "arma", .0018); cx((0, -.013, .0095), (.0235, .017, .005), "arma", .0014)
    for s in (-1, 1): placa([(-.0085, .008), (.0085, .008), (.0065, .0315), (-.0045, .0315)], .0030, "arma", T(s * .0122, .013, 0) @ G(90), .0006); perilla((s * .0132, -.003, .0048), (s, 0, 0), .0036, .0016, "arma3", False)
    cx((0, .0140, .0318), (.0274, .0115, .0032), "arma", .0010); cx((0, -.0165, .0125), (.0060, .0040, .0012), "hueco", .0002, fina=True); texto("NF RMR", .0030, T(-.0137, .0040, .0052) @ G(-90), "blanco")
def mira_punto():
    garra(.036, 0, .0225, .012); cx((0, 0, .0165), (.0160, .034, .012), "arma", .0018); c = (0, 0, .0360); hueco_y(.0165, .0138, -.030, .032, "arma", c, 30); hueco_y(.0180, .0145, -.033, -.024, "arma", c, 30); hueco_y(.0180, .0145, .024, .036, "arma", c, 30)
    perilla((0, .002, .0515), (0, 0, 1), .0068, .0052); perilla((-.0155, .002, .0360), (-1, 0, 0), .0060, .0045); perilla((.0155, .002, .0360), (1, 0, 0), .0098, .0085); texto("2 MOA", .0032, T(-.0170, -.0135, .0360) @ G(-90), "blanco")
def mira_holo():
    garra(.078, 0, .0225, .010); cx((0, -.006, .0165), (.0400, .094, .0130), "arma", .0026); cx((0, -.033, .0235), (.0360, .036, .0060), "arma", .0022)
    for s in (-1, 1): placa([(-.022, .020), (.026, .020), (.022, .0600), (-.010, .0600)], .0036, "arma", T(s * .0225, .014, 0) @ G(90), .0008)
    cx((0, .0200, .0612), (.0486, .0330, .0036), "arma", .0014)
    for x, s in ((-.009, "-"), (.009, "+")): cx((x, -.0525, .0180), (.0120, .0030, .0075), "goma", .0012, fina=True); texto(s, .0060, T(x, -.0542, .0180), "blanco")
    cil((-.0215, .020, .0165), (-.0245, .020, .0165), .0080, "arma3", 18); texto("NIGHTFALL", .0044, T(-.0204, -.012, .0185) @ G(-90), "blanco"); texto("HOLO 553", .0032, T(-.0204, -.012, .0130) @ G(-90), "blanco"); texto("HOLO 553", .0036, T(.0204, -.012, .0165) @ G(90), "blanco")
def mira_prisma():
    garra(.056, 0, .0225, .012); cx((0, .004, .0170), (.0170, .070, .0130), "arma", .0024); c = (0, 0, .0380)
    tubo_y([(.0150, -.060), (.0172, -.058), (.0172, -.040), (.0145, -.032), (.0150, -.010), (.0195, .022), (.0205, .030), (.0205, .062), (.0190, .064)], "arma", c, 30); cx((0, -.012, .0520), (.0165, .040, .0070), "arma", .0020); cx((0, .010, .0572), (.0050, .060, .0030), "rojo", .0010)
    disco_y(.0140, -.0605, "hueco", c); disco_y(.0118, -.0612, "lente", c); disco_y(.0176, .0645, "hueco", c); disco_y(.0158, .0652, "lente_r", c); perilla((.0165, -.012, .0400), (1, 0, 0), .0075, .0070); perilla((0, -.022, .0555), (0, 0, 1), .0070, .0055); texto("4x32", .0050, T(-.0178, .006, .0380) @ G(-90), "blanco")
    for k in (-.050, -.046, -.042): hueco_y(.0178, .0165, k - .0012, k + .0012, "arma3", c)
def anteojo(c, tr, ro, re, y0, y1, largo_o, largo_e, lente, torre=.010):
    """Mira telescópica: ocular atrás (y0), objetivo adelante (y1)."""
    tubo_y([(re * .93, y0), (re, y0 + .002), (re, y0 + largo_e * .55), (tr, y0 + largo_e), (tr, y1 - largo_o), (ro, y1 - largo_o * .55), (ro, y1 - .002), (ro * .94, y1)], "arma", c, 30)
    disco_y(re * .86, y0 - .0004, "hueco", c); disco_y(re * .74, y0 - .0012, "lente", c); disco_y(ro * .87, y1 + .0004, "hueco", c); disco_y(ro * .77, y1 + .0012, lente, c)
    ym = (y0 + largo_e + y1 - largo_o) / 2; cx((c[0], ym, c[2]), (tr * 2.25, .034, tr * 2.25), "arma", tr * .5, seg=3); perilla((c[0], ym, c[2] + tr * 1.1), (0, 0, 1), tr * .78, torre); perilla((c[0] + tr * 1.1, ym, c[2]), (1, 0, 0), tr * .78, torre); perilla((c[0] - tr * 1.1, ym, c[2]), (-1, 0, 0), tr * .85, torre * .7)
    for k in range(5): hueco_y(re + .0006, re - .0012, y0 + .004 + k * .0022, y0 + .0050 + k * .0022, "arma3", c)
    return ym
def anillo(c, tr, y, ancho=.016):
    hueco_y(tr + .0042, tr - .0004, y - ancho / 2, y + ancho / 2, "arma", c, 26); cx((0, y, (c[2] - tr) / 2 + .004), (.0150, ancho, c[2] - tr - .002), "arma", .0016)
    for s in (-1, 1): cx((s * (tr + .0052), y, c[2]), (.0060, ancho, .0070), "arma", .0012); cil((s * (tr + .0055), y - ancho * .25, c[2] + .0030), (s * (tr + .0055), y - ancho * .25, c[2] + .0046), .0016, "hueco", 6, .0002, True)
def mira_lpvo():
    c = (0, 0, .0420); garra(.110, 0, .0225, .010); anteojo(c, .0152, .0165, .0215, -.125, .118, .040, .062, "lente", .0085); anillo(c, .0152, -.028); anillo(c, .0152, .048); hueco_y(.0225, .0200, -.082, -.072, "arma3", c); cx((0, -.077, c[2] + .0265), (.0050, .0050, .0110), "arma", .0012); texto("1-6x24", .0050, T(-.0168, .030, .0420) @ G(-90), "blanco")
    for i in range(6): texto(str(i + 1), .0030, T(0, 0, 0), "blanco").data.transform(T(0, -.0870, c[2]) @ G(-70 + i * 28, "Y") @ T(0, 0, .0217) @ G(-90, "X"))
def mira_larga():
    c = (0, 0, .0500); garra(.120, 0, .0225, .010); anteojo(c, .0155, .0300, .0225, -.165, .180, .095, .070, "lente_r", .0130); anillo(c, .0155, -.045); anillo(c, .0155, .045); hueco_y(.0312, .0270, .176, .200, "arma", c); texto("8-25x56", .0052, T(-.0170, .024, .0500) @ G(-90), "blanco"); hueco_y(.0240, .0190, -.182, -.164, "goma", c)
def mira_noct():
    c = (0, 0, .0460); garra(.090, 0, .0225, .012); cx((0, -.004, .0300), (.0400, .098, .0360), "arma2", .0060, seg=2); tubo_y([(.0200, -.052), (.0225, -.046), (.0225, .044), (.0290, .058), (.0300, .062), (.0300, .096), (.0280, .099)], "arma2", c, 30)
    disco_y(.0265, .0994, "hueco", c); disco_y(.0235, .1002, "lente_v", c); hueco_y(.0240, .0165, -.086, -.050, "goma", c); hueco_y(.0270, .0180, -.098, -.084, "goma", c); disco_y(.0165, -.080, "lente_v", c)
    tubo_y([(.0095, -.010), (.0105, -.008), (.0105, .052), (.0095, .054)], "arma2", (.0330, 0, .0560)); disco_y(.0082, .0546, "lente_r", (.0330, 0, .0560)); cx((.0230, .018, .0530), (.0140, .030, .0120), "arma2", .0020)
    perilla((-.0195, .014, .0330), (-1, 0, 0), .0110, .0100, "arma2"); perilla((-.0215, -.028, .0500), (-1, 0, 0), .0070, .0080, "arma2"); cx((0, -.006, .0700), (.0210, .070, .0060), "arma", .0010)
    for k in range(6): cx((0, -.036 + k * .012, .0742), (.0210, .0050, .0032), "arma", .0006)
    texto("AN/NV-4", .0060, T(-.0204, -.026, .0240) @ G(-90), "blanco"); texto("GEN 3", .0044, T(-.0204, -.026, .0170) @ G(-90), "blanco")
def mira_term():
    c = (0, 0, .0430); garra(.090, 0, .0225, .012); cx((0, .004, .0400), (.0600, .118, .0520), "arma2", .0075, seg=3); tubo_y([(.0280, .060), (.0290, .062), (.0290, .092), (.0275, .094)], "arma2", c, 30); disco_y(.0258, .0944, "hueco", c); disco_y(.0238, .0952, "lente_t", c)
    hueco_y(.0215, .0150, -.092, -.054, "goma", c); disco_y(.0150, -.086, "lente", c); 
    for i, k in enumerate(("lente_r", "arma3", "arma3")): cil((0, -.030 + i * .020, .0655), (0, -.030 + i * .020, .0680), .0060, k, 16, .0008)
    for k in range(7): cx((-.0302, .020 + k * .0055, .0400), (.0016, .0022, .0340), "arma3", .0004, fina=True)
    perilla((.0295, .030, .0420), (1, 0, 0), .0120, .0090, "arma2"); cx((.0300, -.018, .0400), (.0050, .040, .0300), "arma2", .0020); texto("TERMICA", .0068, T(-.0304, -.022, .0470) @ G(-90), "blanco"); texto("640 x 480", .0044, T(-.0304, -.022, .0390) @ G(-90), "blanco"); texto("+", .008, T(-.0304, -.022, .0300) @ G(-90), "lente_r")

# Segunda tanda (dueño 25/12/2026, con fotos): mecánicas, reflex abierta, micro solar, compacta de 25 mm, panorámica tipo visor de caza, doble (3× con punto rojo arriba) y balística; y el láser chico
def rect(w, h, z, ra, rb, n=4):
    """Contorno redondeado (x, z) centrado en z: ra = radio de las esquinas de arriba, rb = de las de abajo."""
    P = []
    for sx, sz, r, a0 in ((1, 1, ra, 0), (-1, 1, ra, 90), (-1, -1, rb, 180), (1, -1, rb, 270)):
        for k in range(n + 1): a = math.radians(a0 + 90 * k / n); P.append((sx * (w / 2 - r) + r * math.cos(a), z + sz * (h / 2 - r) + r * math.sin(a)))
    return P
def marco(E, I, esp, mat, M=None):
    """Marco de ventana: contorno de afuera E y de adentro I (mismos puntos, plano x-z), con espesor en y."""
    n = len(E); bm = bmesh.new(); A = [[bm.verts.new((x, y, z)) for x, z in q] for q, y in ((E, -esp / 2), (I, -esp / 2), (I, esp / 2), (E, esp / 2))]
    for a, b in zip(A, A[1:] + A[:1]):
        for i in range(n): j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("m"); bm.to_mesh(me); bm.free(); o = obj(me, mat)
    if M is not None: o.data.transform(M)
    return o
def mira_hierro():                                                   # alza abatible: el anillo de atrás
    garra(.022, 0, .0225, .010, False); placa([(-.0100, .010), (.0100, .010), (.0092, .0235), (.0060, .0262), (-.0060, .0262), (-.0092, .0235)], .0050, "arma", None, .0007); hueco_y(.0092, .0064, -.0026, .0026, "arma", (0, 0, .0330), 28)
    perilla((.0098, 0, .0175), (1, 0, 0), .0052, .0036, "arma3", False); cx((0, .0075, .0118), (.0150, .0070, .0040), "arma3", .0008); cil((-.0128, .0075, .0118), (.0128, .0075, .0118), .0022, "arma3", 10)
def mira_hierro_f():                                                 # guion: poste entre dos orejas
    garra(.020, 0, .0225, .010, False); cx((0, 0, .0135), (.0180, .0085, .0070), "arma", .0010); cil((0, 0, .0160), (0, 0, .0265), .0021, "arma", 10); cx((0, 0, .0290), (.0017, .0017, .0080), "arma3", .0002)
    for s in (-1, 1): placa([(-.0042, .0150), (.0042, .0150), (.0034, .0370), (-.0034, .0370)], .0022, "arma", T(s * .0082, 0, 0) @ G(90), .0005); cx((s * .0071, 0, .0372), (.0036, .0066, .0018), "arma", .0006)
    cil((-.0128, .0060, .0118), (.0128, .0060, .0118), .0022, "arma3", 10)
def mira_abierta():                                                  # reflex abierta: base larga, ventana grande echada hacia atrás y rueda de retículos
    garra(.072, 0, .0225, .011); cx((0, -.002, .0150), (.0290, .088, .0080), "arma", .0022, seg=2); M = T(0, .026, .0190) @ G(9, "X") @ T(0, 0, -.0190); marco(rect(.0400, .0330, .0350, .0100, .0030), rect(.0338, .0262, .0352, .0078, .0016), .0060, "arma", M)
    for s in (-1, 1): placa([(.029, .018), (-.012, .018), (.006, .0235), (.021, .0410)], .0026, "arma", T(s * .0182, 0, 0) @ G(90), .0006)
    cx((0, -.034, .0205), (.0200, .016, .0060), "arma", .0018); disco_y(.0022, -.0255, "lente_r", (0, 0, .0208)); cil((0, -.010, .0190), (0, -.010, .0235), .0108, "arma3", 24); perilla((0, -.010, .0235), (0, 0, 1), .0098, .0030, "arma2", False)
    for k, m in enumerate(("rojo", "verde", "rojo", "verde")): a = math.radians(45 + 90 * k); cil((.0068 * math.cos(a), -.010 + .0068 * math.sin(a), .0266), (.0068 * math.cos(a), -.010 + .0068 * math.sin(a), .0269), .0014, m, 10, .0002, True)
    texto("REFLEX 33", .0042, T(-.0146, .004, .0150) @ G(-90), "blanco"); texto("4 RET", .0038, T(.0146, .004, .0150) @ G(90), "blanco")
def mira_solar():                                                    # micro con panel solar arriba: ventana de hombros altos, cerrada atrás
    cx((0, -.003, .0048), (.0285, .048, .0096), "arma", .0018, seg=2); cx((0, -.018, .0112), (.0250, .016, .0044), "arma", .0014); marco(rect(.0310, .0262, .0212, .0052, .0014), rect(.0252, .0200, .0208, .0034, .0010), .0150, "arma", T(0, .0110, 0))
    cx((0, .0110, .0348), (.0218, .0130, .0016), "arma3", .0004); cx((0, .0110, .0358), (.0200, .0114, .0006), "vidrio", .0001, fina=True)
    for k in range(6): cx((-.0082 + k * .00328, .0110, .0362), (.0004, .0112, .0003), "plata", .0001, fina=True)
    cx((0, .0110, .0362), (.0200, .0004, .0003), "plata", .0001, fina=True)
    for y in (-.012, -.001): cil((-.0142, y, .0052), (-.0156, y, .0052), .0034, "goma", 14)
    cil((.0142, -.006, .0052), (.0152, -.006, .0052), .0058, "arma3", 18); texto("SOLAR", .0036, T(-.0156, .0110, .0130) @ G(-90), "blanco")
def mira_corta():                                                    # compacta de 25 mm: tubo corto, boca ancha y rueda de brillo arriba
    garra(.032, 0, .0225, .012); placa([(-.0100, .011), (.0100, .011), (.0072, .0240), (-.0072, .0240)], .026, "arma", None, .0012); c = (0, 0, .0365)
    tubo_y([(.0132, -.0245), (.0152, -.0250), (.0162, -.0225), (.0162, -.006), (.0196, .010), (.0202, .013), (.0202, .0265), (.0194, .0280), (.0178, .0280), (.0172, .0270), (.0172, .010), (.0132, -.008), (.0132, -.0245)], "arma", c, 34, tapas=False)
    cil((0, -.0040, .0505), (0, -.0040, .0540), .0128, "arma", 28); perilla((0, -.0040, .0540), (0, 0, 1), .0118, .0066)
    for k in range(7): texto(str(k), .0032, T(0, 0, 0), "blanco").data.transform(T(0, -.0040, .0574) @ G(-78 + k * 26) @ T(0, -.0124, 0))
    cil((.0160, -.006, .0365), (.0212, -.006, .0365), .0078, "arma", 20); cx((.0214, -.006, .0365), (.0008, .0100, .0014), "arma3", .0002, fina=True); texto("R", .0036, T(.0214, -.0100, .0400) @ G(90), "blanco"); texto("25 mm", .0036, T(-.0202, .0195, .0365) @ G(-90), "blanco"); hueco_y(.0207, .0196, .0150, .0170, "arma3", c)
def mira_pano():                                                     # panorámica: el vidrio ancho de un visor de avión de caza
    garra(.070, 0, .0225, .011); cx((0, -.004, .0150), (.0430, .084, .0090), "arma2", .0026, seg=2); M = T(0, .020, .0180) @ G(11, "X") @ T(0, 0, -.0180)
    E = [(-.0270, .0175), (.0270, .0175), (.0345, .0290), (.0345, .0500), (.0255, .0660), (-.0255, .0660), (-.0345, .0500), (-.0345, .0290)]; I = [(-.0244, .0212), (.0244, .0212), (.0305, .0305), (.0305, .0490), (.0232, .0622), (-.0232, .0622), (-.0305, .0490), (-.0305, .0305)]
    marco(E, I, .0085, "arma2", M)
    for s in (-1, 1): placa([(.026, .017), (-.030, .017), (-.020, .0225), (.012, .0330)], .0040, "arma2", T(s * .0245, 0, 0) @ G(90), .0009); perilla((s * .0210, -.018, .0160), (s, 0, 0), .0085, .0090, "arma3")
    cx((0, -.028, .0215), (.0300, .024, .0060), "arma2", .0016); cx((0, -.024, .0248), (.0200, .012, .0008), "lente_v", .0002, fina=True); texto("HUD-9", .0050, T(0, -.0405, .0215), "blanco"); texto("NF HUD-9", .0046, T(-.0217, .010, .0150) @ G(-90), "blanco")
def mira_doble():                                                    # 3× con una reflex montada arriba
    c = (0, 0, .0400); garra(.124, 0, .0225, .012); ym = anteojo(c, .0160, .0210, .0198, -.100, .118, .070, .048, "lente_r", .0075); anillo(c, .0160, -.032); anillo(c, .0160, .036)
    for k in range(9): hueco_y(.0216, .0200, .062 + k * .0058, .0650 + k * .0058, "arma", c)
    cx((0, .012, .0640), (.0200, .066, .0050), "arma", .0010)
    for y in (-.032, .036): cx((0, y, .0605), (.0180, .014, .0090), "arma", .0012)
    cx((0, .012, .0698), (.0250, .050, .0080), "arma", .0018); cx((0, -.006, .0750), (.0215, .016, .0040), "arma", .0012); marco(rect(.0310, .0250, .0855, .0080, .0014), rect(.0258, .0196, .0855, .0060, .0010), .0110, "arma", T(0, .0270, 0))
    cil((-.0126, .004, .0700), (-.0142, .004, .0700), .0040, "goma", 14); texto("3x28", .0048, T(-.0170, .016, .0400) @ G(-90), "blanco"); texto("DUO", .0040, T(-.0127, .018, .0698) @ G(-90), "blanco")
def mira_balis():                                                    # visor balístico: mide la distancia y la muestra adentro
    c = (0, 0, .0430); garra(.112, 0, .0225, .012); ym = anteojo(c, .0165, .0235, .0205, -.112, .116, .060, .050, "lente_t", .0060); anillo(c, .0165, -.030); anillo(c, .0165, .034)
    cx((0, .004, .0700), (.0360, .066, .0200), "arma2", .0032, seg=2); cx((0, -.0294, .0705), (.0250, .0012, .0120), "pantalla", .0004); texto("214 m", .0058, T(0, -.0301, .0705), "lente_v")
    tubo_y([(.0072, .030), (.0082, .032), (.0082, .046), (.0074, .047)], "arma2", (-.0088, 0, .0710)); disco_y(.0062, .0474, "lente_r", (-.0088, 0, .0710)); tubo_y([(.0072, .030), (.0082, .032), (.0082, .046), (.0074, .047)], "arma2", (.0088, 0, .0710)); disco_y(.0062, .0474, "vidrio", (.0088, 0, .0710))
    for k, m in enumerate(("naranja", "goma", "goma")): cx((-.0182, -.014 + k * .014, .0710), (.0016, .0090, .0070), m, .0006)
    for k in range(5): cx((.0182, -.012 + k * .0070, .0700), (.0012, .0036, .0130), "arma3", .0004, fina=True)
    texto("BALLISTIC 5x", .0040, T(-.0238, .096, .0430) @ G(-90), "blanco")
def laser_r():                                                       # láser chico de riel (el de fábrica): cuelga hacia -z; de costado, acostado contra el arma
    garra(.026, -.010, .0200, .008, False); cx((0, 0, -.0200), (.0230, .036, .0190), "arma2", .0020); cx((0, .0165, -.0200), (.0205, .0050, .0165), "arma", .0010); tubo_y([(.0046, .018), (.0054, .019), (.0054, .0215), (.0048, .0222)], "arma", (0, 0, -.0200), 20); disco_y(.0036, .0224, "lente_r", (0, 0, -.0200), 16)
    cil((.0114, .005, -.0200), (.0128, .005, -.0200), .0058, "arma3", 20); cil((.0128, .005, -.0200), (.0132, .005, -.0200), .0030, "hueco", 6, .0002, True); cil((-.0114, .002, -.0200), (-.0124, .002, -.0200), .0040, "arma3", 16); cil((.0114, -.010, -.0160), (.0124, -.010, -.0160), .0026, "hueco", 10, .0002, True)
    cx((0, -.0190, -.0200), (.0140, .0032, .0100), "goma", .0012)
    for y in (-.012, 0, .012): cx((0, y, -.0312), (.0180, .0060, .0040), "arma", .0008)

def laser_e():                                                       # el de escopeta: largo y grueso, con dos abrazaderas y botón al costado; se apoya como laser_r
    garra(.046, -.010, .0200, .008, False); cx((0, -.002, -.0195), (.0215, .050, .0170), "arma2", .0050, seg=2); c = (0, 0, -.0200)
    tubo_y([(.0088, .016), (.0104, .018), (.0104, .0285), (.0092, .0300), (.0072, .0296), (.0072, .0270)], "arma", c, 26, tapas=False); disco_y(.0074, .0276, "lente_v", c)
    for y in (-.019, -.009, .001): cx((0, y, -.0195), (.0232, .0040, .0186), "arma", .0052, seg=2)
    perilla((.0106, -.014, -.0200), (1, 0, 0), .0062, .0034); cx((-.0112, -.004, -.0200), (.0024, .0190, .0080), "goma", .0010); cx((0, -.0275, -.0195), (.0150, .0034, .0110), "goma", .0014); texto("12", .0050, T(0, -.0040, -.0284) @ G(180, "X"), "blanco")
def laser_p():                                                       # el de pistola: chato, bajo el caño, con las palancas a los costados del guardamonte
    garra(.030, -.0080, .0190, .0070, False); placa([(-.0108, -.0060), (.0108, -.0060), (.0108, -.0130), (.0070, -.0205), (-.0070, -.0205), (-.0108, -.0130)], .040, "arma2", T(0, 0, 0), .0016); c = (0, 0, -.0132)
    tubo_y([(.0044, .017), (.0060, .018), (.0060, .0225), (.0052, .0234), (.0042, .0232), (.0042, .0215)], "arma", c, 22, tapas=False); disco_y(.0044, .0222, "lente_r", c)
    for s in (-1, 1): cx((s * .0122, -.0190, -.0105), (.0034, .0110, .0056), "goma", .0012); cil((s * .0106, .006, -.0100), (s * .0116, .006, -.0100), .0030, "arma3", 6, .0003)
    for k in range(4): cx((0, -.012 + k * .0070, -.0206), (.0100, .0030, .0012), "arma3", .0004, fina=True)

# ------------------------------------------------------------------------------------------------ boca y caño
def silencio(r, L, s):
    tubo_y([(.0080, -.014), (r * .86, -.013), (r, -.010), (r, .016), (r * .97, .018), (r * .97, .024), (r, .026), (r, L - .014), (r * .93, L - .012), (r * .93, L - .004), (r * .80, L), (.0052, L)], "arma", n=30, tapas=False); disco_y(.0052, L - .003, "hueco")
    for k in range(20): cx((0, 0, 0), (.0014, .022, .0010), "arma3", .0002, fina=True).data.transform(G(k * 18, "Y") @ T(0, .003, r))
    for y in (.45, .56, .67, .78): hueco_y(r + .0003, r - .0010, L * y, L * y + .0024, "arma3")
    texto(s, r * .34, T(0, 0, 0), "blanco").data.transform(T(0, L * .27, 0) @ G(-90) @ T(0, -r - .0001, 0))
def silenciador(): silencio(.0190, .175, "NF-SD 5.56 / 7.62")
def silenciador_p(): silencio(.0160, .128, "NF-SD 9 / .45")
def freno():
    tubo_y([(.0080, -.012), (.0112, -.011), (.0112, .006), (.0070, .008), (.0070, .052), (.0050, .053)], "arma", n=20)
    for y in (.012, .024, .036, .049): tubo_y([(.0060, y - .0030), (.0132, y - .0030), (.0142, y - .0018), (.0142, y + .0018), (.0132, y + .0030), (.0060, y + .0030)], "arma", n=24)
    for s in (-1, 1): cx((0, .030, s * .0110), (.0085, .044, .0060), "arma", .0010)
    disco_y(.0046, .0525, "hueco")
def apagallamas():
    tubo_y([(.0080, -.012), (.0110, -.011), (.0110, .010), (.0085, .012), (.0062, .012), (.0062, .040), (.0050, .041)], "hueco", n=16); hueco_y(.0112, .0072, -.011, .012, "arma")
    for k in range(6): cx((0, 0, 0), (.0062, .044, .0040), "arma", .0010).data.transform(G(k * 60, "Y") @ T(0, .024, .0092))
    hueco_y(.0112, .0072, .040, .047, "arma")
def canon_largo():
    tubo_y([(.0070, -.014), (.0118, -.013), (.0118, .004), (.0094, .007), (.0094, .078), (.0080, .080), (.0080, .0900), (.0050, .0905)], "arma", n=24); disco_y(.0042, .0905, "hueco")
    for k in range(6): cx((0, 0, 0), (.0032, .056, .0018), "arma3", .0008, fina=True).data.transform(G(k * 60, "Y") @ T(0, .042, .0092))
    for k in range(5): hueco_y(.0084, .0074, .0805 + k * .0018, .0815 + k * .0018, "arma3")
def canon_pesado():
    P = []
    for k in range(60): a = 2 * PI * k / 60; r = .0172 - .0040 * max(0, math.cos(a * 6)) ** 1.5; P.append((r * math.cos(a), r * math.sin(a)))
    o = placa(P, .104, "arma", T(0, -.068, 0)); o["suave"] = 1; tubo_y([(.0120, -.128), (.0176, -.126), (.0176, -.118), (.0120, -.116)], "arma"); tubo_y([(.0120, -.020), (.0176, -.018), (.0176, -.010), (.0100, -.004)], "arma")

# ------------------------------------------------------------------------------------------------ empuñaduras, bípode, láser, linternas, riel
def grip_v():
    garra(.036, -.012, .0225, .010, False); torno([(.0145, -.012), (.0165, -.016), (.0142, -.024), (.0150, -.052), (.0158, -.078), (.0172, -.086), (.0172, -.094), (.0150, -.097)], "arma2", 24)
    for k in range(9): aro((0, 0, -.028 - k * .0058), .0152 + k * .00006, .0011, "arma3", (0, 0, 1), 22, 5, True)
    cil((0, 0, -.0965), (0, 0, -.0985), .0095, "arma3", 6, .0006)
def grip_a():
    garra(.066, -.012, .0225, .010, False); placa([(.050, -.010), (.050, -.016), (.030, -.022), (.004, -.036), (-.020, -.052), (-.036, -.056), (-.044, -.050), (-.042, -.030), (-.046, -.010)], .0280, "arma2", G(90) @ T(0, 0, 0), .0032)
    for k in range(6): cx((0, .024 - k * .0088, -.0245 - k * .0052), (.0205, .0034, .0024), "arma3", .0008, (math.radians(31), 0, 0), fina=True)
def bipode():
    garra(.040, -.012, .0225, .012); cx((0, .010, -.0180), (.0340, .030, .0120), "arma", .0020)
    for s in (-1, 1): cil((s * .0150, .012, -.0215), (s * .0190, .120, -.0240), .0062, "arma", 14); cil((s * .0190, .118, -.0240), (s * .0205, .205, -.0255), .0045, "arma3", 12); cil((s * .0204, .203, -.0255), (s * .0209, .224, -.0258), .0078, "goma", 14); hueco_y(.0076, .0050, .112, .122, "arma3", (s * .0190, 0, -.0240), 14)
def laser_v():
    garra(.060, 0, .0225, .008); cx((0, 0, .0190), (.0500, .088, .0230), "arma2", .0040, seg=2); cx((-.0110, -.004, .0320), (.0240, .072, .0060), "arma2", .0020)
    for x, m, r in ((-.0135, "lente_v", .0078), (.0125, "hueco", .0088)): tubo_y([(r, .040), (r, .052), (r * .9, .053)], "arma", (x, 0, .0200)); disco_y(r * .72, .0534, m, (x, 0, .0200))
    perilla((.0125, .012, .0300), (0, 0, 1), .0078, .0040); cil((.0125, -.022, .0300), (.0125, -.022, .0325), .0068, "goma", 16); tubo([(-.004, -.043, .020), (-.004, -.058, .018), (.004, -.066, .010), (.012, -.060, .006)], .0022, "goma", res=5); texto("LASER", .0060, T(-.0254, -.010, .0200) @ G(-90), "blanco"); texto("520 nm", .0040, T(-.0254, -.010, .0130) @ G(-90), "blanco")
def linterna():
    c = (.0245, 0, 0); cx((.0030, 0, 0), (.0060, .034, .0230), "arma", .0014); cx((.0100, 0, 0), (.0100, .026, .0110), "arma", .0014); hueco_y(.0148, .0118, -.013, .013, "arma", c, 24)
    tubo_y([(.0110, -.060), (.0122, -.058), (.0122, .030), (.0165, .042), (.0172, .044), (.0172, .062), (.0162, .064)], "arma", c, 28); disco_y(.0150, .0645, "plata", c); disco_y(.0132, .0652, "luz", c); disco_y(.0092, -.0608, "goma", c)
    for k in range(10): cx((0, 0, 0), (.0016, .010, .0010), "arma3", .0002, fina=True).data.transform(T(*c) @ G(k * 36, "Y") @ T(0, .053, .0172))
    for y in (-.050, -.044, -.038, .020, .026): hueco_y(.0126, .0116, y, y + .0024, "arma3", c)
def linterna_p():
    garra(.030, -.010, .0200, .008, False); cx((0, .002, -.0200), (.0270, .050, .0210), "arma2", .0036, seg=2); c = (0, 0, -.0205); tubo_y([(.0125, .022), (.0140, .026), (.0145, .040), (.0135, .0415)], "arma", c); disco_y(.0122, .0420, "plata", c); disco_y(.0108, .0426, "luz", c)
    for s in (-1, 1): cx((s * .0110, -.0240, -.0190), (.0090, .0050, .0110), "goma", .0014)
    texto("TLR 1000", .0036, T(-.0139, 0, -.0200) @ G(-90), "blanco")
def riel_sup():
    cx((0, 0, .0022), (.0190, .130, .0044), "arma", .0008); cx((0, 0, .0050), (.0150, .130, .0030), "arma", .0004)
    for k in range(13): cx((0, -.060 + k * .010, .0076), (.0212, .0052, .0040), "arma", .0008)
    for y in (-.052, .052): cil((0, y, .0040), (0, y, .0062), .0030, "hueco", 6, .0002, True)

# ------------------------------------------------------------------------------------------------ cargadores y culatas (medidas de referencia: el juego los estira a las de cada arma)
def carg_amp():                                                      # la prolongación: un tramo de cargador con las mismas costillas, ventana con las balas y base con tacos
    cx((0, 0, -.0130), (.0250, .0640, .0420), "arma2", .0036, seg=3); cx((0, -.0325, -.0130), (.0200, .0030, .0400), "arma2", .0012)
    for s in (-1, 1):
        for y in (-.0215, -.0072, .0072): cx((s * .0126, y, -.0125), (.0016, .0060, .0330), "arma3", .0007, fina=True)
        cx((s * .0127, .0205, -.0125), (.0010, .0100, .0310), "hueco", .0008, fina=True)
        for k in range(5): cil((s * .0112, .0205, .0005 - k * .0064), (s * .0134, .0205, .0005 - k * .0064), .0022, "laton", 10, .0002, True)
    cx((0, 0, -.0375), (.0286, .0690, .0090), "arma2", .0030, seg=3); cx((0, 0, -.0425), (.0262, .0630, .0040), "goma", .0016, seg=2)
    for y in (-.024, -.012, 0, .012, .024): cx((0, y, -.0447), (.0220, .0050, .0014), "goma", .0005, fina=True)
    texto("+15", .0075, T(0, -.0342, -.0130), "blanco")
def funda(S, mat, n=5):
    """Cuerpo de una sola pieza que pasa de un ancho a otro: S = [(z, ancho x, largo y, corrimiento y, radio de esquina)…] de arriba a abajo."""
    bm = bmesh.new(); A = [[bm.verts.new((x, y + dy, z)) for x, y in rect(w, d, 0, r, r, n)] for z, w, d, dy, r in S]
    for a, b in zip(A, A[1:]):
        for i in range(len(a)): j = (i + 1) % len(a); bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(A[0]); bm.faces.new(A[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("f"); bm.to_mesh(me); bm.free(); return obj(me, mat)
def carg_tambor():                                                   # tambor de 60 de UNA sola pieza (dueño 27/12/2026): la carcasa sube y se afina hasta el brocal, con las mismas costillas que el cargador
    c = (0, .010, -.0500); M = T(*c) @ G(90, "Y")
    torno([(.0001, -.0222), (.0290, -.0222), (.0305, -.0238), (.0445, -.0238), (.0505, -.0212), (.0535, -.0150), (.0535, -.0016), (.0524, -.0008), (.0524, .0008), (.0535, .0016), (.0535, .0150), (.0505, .0212), (.0445, .0238), (.0305, .0238), (.0290, .0222), (.0001, .0222)], "arma2", 48, M, tapas=False)
    e = lambda t: t * t * (3 - 2 * t); funda([(.0130, .0290, .0690, 0, .0050), (.0120, .0302, .0702, 0, .0056)] + [(.0120 - .0520 * t, .0302 + .0150 * e(t), .0702 + .0300 * e(t), .010 * e(t), .0056 + .0050 * t) for t in (.12, .26, .40, .54, .68, .82, 1.0)], "arma2")
    for s in (-1, 1):
        torno([(.0001, s * .0244), (.0085, s * .0244), (.0100, s * .0234), (.0100, s * .0215)], "arma", 26, M); cx((s * .0246, c[1], c[2]), (.0008, .0120, .0022), "arma3", .0003, fina=True)
        for k in range(12): cx((0, 0, 0), (.0020, .0030, .0125), "arma2", .0009, fina=True).data.transform(T(*c) @ G(k * 30 + 15, "X") @ T(s * .0238, 0, .0375))
        for k in range(3): cx((s * .0156, -.020 + k * .020, .0010), (.0020, .0062, .0170), "arma2", .0009, fina=True)
        texto("60", .0068, T(0, 0, 0), "blanco").data.transform(T(s * .0224, c[1], c[2] - .0190) @ G(90 * s))
    for k in range(17): cx((0, 0, 0), (.0230, .0022, .0012), "arma2", .0005, fina=True).data.transform(T(*c) @ G(90 + k * 11.25, "X") @ T(0, 0, .0534))
def carg_cuello():
    """La punta que entra en el brocal (se ajusta al ancho de cada arma): sale de la misma carcasa del tambor, con las mismas costillas."""
    cx((0, 0, .0030), (.0256, .0650, .0640), "arma2", .0040, seg=3)
    for s in (-1, 1):
        for k in range(3): cx((s * .0128, -.020 + k * .020, -.0060), (.0014, .0062, .0400), "arma2", .0008, fina=True)
def culata_pleg():
    cx((0, -.008, 0), (.0300, .020, .0400), "arma", .0030); cil((0, -.012, -.0190), (0, -.012, .0190), .0080, "arma3", 16)
    for z in (.0130, -.0130): cil((0, -.014, z), (0, -.186, z * 1.5), .0050, "arma", 14)
    cx((0, -.196, -.010), (.0280, .022, .1080), "arma2", .0050, seg=2); cx((0, -.2090, -.010), (.0300, .0080, .1140), "goma", .0030, seg=2); cx((0, -.100, .0240), (.0240, .100, .0120), "arma2", .0050, seg=2)
    for k in range(9): cx((0, -.2132, -.058 + k * .012), (.0240, .0020, .0045), "arma3", .0006, fina=True)
def culata_cant():
    cx((0, -.0050, 0), (.0360, .0100, .1200), "arma2", .0030, seg=2); cx((0, -.0180, 0), (.0380, .0190, .1240), "goma", .0060, seg=3)
    for k in range(11): cx((0, -.0278, -.050 + k * .010), (.0300, .0016, .0040), "hueco", .0006, fina=True)
    for k in range(6):
        for s in (-1, 1): cx((s * .0192, -.0170, -.042 + k * .0168), (.0014, .0120, .0070), "hueco", .0005, fina=True)
def carg_tiron():                                                    # base con aro de cinta: el cargador sale de un tirón
    cx((0, 0, -.0040), (.0276, .0670, .0110), "arma2", .0032, seg=3); cx((0, 0, -.0102), (.0236, .0600, .0030), "goma", .0012)
    tubo([(0, .0290, -.0060), (0, .0400, -.0170), (0, .0360, -.0310), (0, .0180, -.0370), (0, -.0010, -.0330), (0, -.0080, -.0190), (0, -.0070, -.0090)], .0032, "goma", res=6)
    for s in (-1, 1): cx((s * .0139, 0, -.0040), (.0012, .0420, .0050), "arma3", .0004, fina=True)

# Tercera tanda (dueño 27/12/2026: «necesito más partes para las armas»): miras que se suman en el riel, bocas, camisa ventilada, empuñaduras y culatas
def mira_micro():                                                    # micro alta sobre torre: se ve por encima de todo
    garra(.030, 0, .0225, .010); placa([(-.0095, .010), (.0095, .010), (.0062, .0190), (.0062, .0290), (-.0062, .0290), (-.0062, .0190)], .024, "arma", None, .0014); cx((0, 0, .0215), (.0140, .0100, .0080), "hueco", .0016)
    c = (0, 0, .0420); cx((0, 0, .0315), (.0250, .036, .0070), "arma", .0018); hueco_y(.0148, .0122, -.0200, .0220, "arma", c, 30); hueco_y(.0160, .0128, .0140, .0215, "arma3", c, 30); hueco_y(.0156, .0126, -.0215, -.0160, "arma3", c, 30)
    disco_y(.0122, .0130, "lente_r", c); disco_y(.0122, -.0130, "lente_t", c); perilla((.0140, -.001, .0420), (1, 0, 0), .0088, .0085); perilla((0, .003, .0560), (0, 0, 1), .0064, .0042); texto("MICRO", .0034, T(-.0126, 0, .0315) @ G(-90), "blanco")
def mira_tritio():                                                   # 3,5× de fibra: cuerpo de fundición, fibra colorada arriba y guion de respaldo
    garra(.060, 0, .0225, .010); c = (0, 0, .0390); placa([(-.030, .010), (.030, .010), (.022, .0240), (-.026, .0240)], .0150, "arma", G(90), .0020)
    tubo_y([(.0138, -.0640), (.0160, -.0625), (.0160, -.0420), (.0135, -.0350), (.0140, -.0120), (.0182, .0180), (.0196, .0240), (.0196, .0560), (.0186, .0580)], "arma", c, 32); cx((0, -.006, .0530), (.0150, .070, .0060), "arma", .0022, seg=2)
    tubo([(0, .0260, .0585), (0, .0040, .0572), (0, -.0300, .0560)], .0021, "rojo", res=6); cx((0, .0280, .0590), (.0060, .0060, .0050), "arma", .0010); cx((0, -.0330, .0580), (.0070, .0050, .0060), "arma", .0010)
    disco_y(.0128, -.0645, "hueco", c); disco_y(.0110, -.0652, "lente", c); disco_y(.0170, .0585, "hueco", c); disco_y(.0152, .0592, "lente_r", c); perilla((.0150, -.022, .0390), (1, 0, 0), .0070, .0055); perilla((0, -.022, .0555), (0, 0, 1), .0062, .0040)
    for k in range(6): hueco_y(.0200, .0186, .0290 + k * .0040, .0306 + k * .0040, "arma3", c)
    texto("3.5x35", .0042, T(-.0158, .008, .0385) @ G(-90), "blanco"); texto("TA-NF", .0036, T(-.0142, -.026, .0385) @ G(-90), "blanco")
def lupa():                                                          # aumento 3× detrás del punto rojo, con la bisagra que lo tumba al costado
    garra(.034, 0, .0225, .010); cx((.0120, 0, .0170), (.0110, .030, .0150), "arma", .0022); cil((.0140, -.0160, .0220), (.0140, .0160, .0220), .0058, "arma3", 18)
    c = (0, 0, .0380); tubo_y([(.0150, -.0420), (.0178, -.0400), (.0178, -.0240), (.0156, -.0180), (.0156, .0180), (.0172, .0240), (.0172, .0390), (.0162, .0405)], "arma", c, 32); hueco_y(.0186, .0150, -.0060, .0100, "arma", c, 30); cx((0, .002, .0210), (.0160, .015, .0100), "arma", .0018)
    disco_y(.0140, -.0425, "hueco", c); disco_y(.0122, -.0432, "lente", c); disco_y(.0150, .0410, "hueco", c); disco_y(.0132, .0417, "lente_r", c)
    for k in range(6): hueco_y(.0184, .0170, -.0385 + k * .0024, -.0373 + k * .0024, "arma3", c)
    texto("3x", .0060, T(-.0160, .002, .0380) @ G(-90), "blanco")
def mira_resp():                                                     # punto rojo chico que va arriba de una mira con aumento (0 = el lomo de la mira de abajo)
    for y in (-.014, .014): cx((0, y, .0015), (.0190, .0090, .0070), "arma", .0014); [cil((s * .0098, y, .0010), (s * .0112, y, .0010), .0026, "hueco", 6, .0003, True) for s in (-1, 1)]
    cx((0, 0, .0070), (.0236, .042, .0060), "arma", .0016); cx((0, -.011, .0112), (.0216, .016, .0040), "arma", .0012); marco(rect(.0262, .0220, .0205, .0060, .0014), rect(.0212, .0170, .0205, .0044, .0010), .0070, "arma", T(0, .012, 0)); cx((0, .012, .0205), (.0206, .0010, .0164), "lente_t", .0003, fina=True); cx((0, -.0150, .0136), (.0050, .0036, .0010), "lente_r", .0002, fina=True); texto("MINI", .0030, T(-.0121, 0, .0070) @ G(-90), "blanco")
def silenciador_c():                                                 # corto
    silencio(.0195, .105, "NF-K")
def silenciador_q():                                                 # cuadrado: tajeado arriba, con placas atornilladas
    cil((0, -.014, 0), (0, .006, 0), .0150, "arma", 26); placa(rect(.0400, .0460, -.0020, .0100, .0060), .176, "arma", T(0, .094, 0), .0022)
    for s in (-1, 1):
        cx((s * .0202, .094, -.0020), (.0014, .150, .0200), "arma2", .0006)
        for k in range(5): cil((s * .0206, .030 + k * .032, -.0020), (s * .0216, .030 + k * .032, -.0020), .0030, "hueco", 6, .0003, True)
    for k in range(9): cx((0, .026 + k * .0170, .0212), (.0220, .0070, .0016), "arma3", .0005, fina=True)
    disco_y(.0056, .1824, "hueco"); hueco_y(.0110, .0060, .1810, .1840, "arma3"); texto("NF-Q 7.62", .0076, T(-.0212, .094, .0130) @ G(-90), "blanco")
def compensador():                                                   # ranuras arriba: el caño no se levanta
    tubo_y([(.0080, -.013), (.0118, -.012), (.0118, .0500), (.0108, .0515), (.0052, .0515)], "arma", n=26); disco_y(.0048, .0518, "hueco")
    for y in (.010, .020, .030, .040):
        cx((0, y, .0104), (.0100, .0046, .0050), "hueco", .0008, fina=True)
        for s in (-1, 1): cx((0, 0, 0), (.0070, .0040, .0040), "hueco", .0008, fina=True).data.transform(G(s * 52, "Y") @ T(0, y, .0108))
    for k in range(12): cx((0, 0, 0), (.0014, .0110, .0010), "arma3", .0002, fina=True).data.transform(G(k * 30, "Y") @ T(0, -.004, .0118))
def freno_t():                                                       # de tanque: tres bocas anchas a cada lado
    cil((0, -.014, 0), (0, .006, 0), .0125, "arma", 24); cx((0, .036, 0), (.0300, .066, .0230), "arma", .0030, seg=2); disco_y(.0058, .0694, "hueco")
    for y in (.018, .036, .054):
        for s in (-1, 1): cx((s * .0140, y, 0), (.0060, .0095, .0160), "hueco", .0012); cx((s * .0162, y - .0062, 0), (.0040, .0022, .0215), "arma", .0006)
    for s in (-1, 1): cx((0, .036, s * .0116), (.0120, .052, .0010), "arma3", .0003, fina=True)
def comp_p():                                                        # compensador de pistola: sigue la forma de la corredera
    cx((0, .0150, -.0010), (.0250, .034, .0270), "arma", .0024, seg=2); disco_y(.0060, .0322, "hueco"); disco_y(.0046, .0326, "arma3")
    for y in (.0090, .0190): cx((0, y, .0118), (.0160, .0050, .0030), "hueco", .0008); [cx((s * .0120, y, .0050), (.0024, .0050, .0100), "hueco", .0008) for s in (-1, 1)]
    for k in range(3): [cx((s * .0126, .0050 + k * .0085, -.0080), (.0010, .0030, .0080), "arma3", .0003, fina=True) for s in (-1, 1)]
def canon_vent():                                                    # camisa ventilada: el aire enfría el caño
    hueco_y(.0195, .0170, -.128, -.006, "arma", n=36); hueco_y(.0205, .0110, -.132, -.122, "arma", n=30); hueco_y(.0205, .0100, -.012, -.002, "arma", n=30); hueco_y(.0120, .0060, -.128, -.004, "arma3", n=20)
    for j in range(5):
        for k in range(6): cil((0, 0, 0), (0, 0, .0010), .0058, "hueco", 14, .0002, True).data.transform(T(0, -.110 + j * .0220, 0) @ G(k * 60 + (30 if j % 2 else 0), "Y") @ T(0, 0, .0189))
def grip_corta():                                                    # vertical corta
    garra(.034, -.012, .0225, .010, False); torno([(.0150, -.012), (.0172, -.016), (.0150, -.023), (.0156, -.044), (.0178, -.052), (.0178, -.058), (.0156, -.061)], "arma2", 28)
    for k in range(5): aro((0, 0, -.0262 - k * .0045), .0156, .0012, "arma3", (0, 0, 1), 24, 5, True)
    cil((0, 0, -.0605), (0, 0, -.0625), .0105, "goma", 20, .0006)
def grip_tope():                                                     # tope de mano: una cuña chica contra la que se tira
    garra(.052, -.010, .0225, .008, False); placa([(.030, -.009), (.030, -.013), (.012, -.017), (-.004, -.034), (-.014, -.038), (-.022, -.034), (-.023, -.009)], .0230, "arma2", G(90), .0036)
    for k in range(4): cx((0, .0065 - k * .0056, -.0205 - k * .0050), (.0190, .0030, .0020), "goma", .0007, (math.radians(42), 0, 0), fina=True)
def grip_panal():                                                    # esqueleto de aluminio: agujereada, no pesa nada
    garra(.044, -.012, .0225, .010, False); M = G(90) @ T(0, 0, 0)
    placa([(-.016, -.012), (.016, -.012), (.012, -.030), (.006, -.084), (.004, -.090), (-.018, -.090), (-.020, -.084), (-.017, -.030)], .0080, "arma", T(-.0088, 0, 0) @ M, .0012); placa([(-.016, -.012), (.016, -.012), (.012, -.030), (.006, -.084), (.004, -.090), (-.018, -.090), (-.020, -.084), (-.017, -.030)], .0080, "arma", T(.0088, 0, 0) @ M, .0012)
    for y, z, r in ((-.002, -.030, .0076), (-.0045, -.048, .0066), (-.0060, -.064, .0056)): [cil((s * .0126, y, z), (s * .0133, y, z), r, "hueco", 18, .0002, True) for s in (-1, 1)]
    cx((0, -.007, -.0880), (.0250, .026, .0070), "arma3", .0020)
    for z in (-.022, -.040, -.056, -.074): cx((0, -.0130, z), (.0120, .0060, .0050), "arma3", .0010)
def grip_bip():                                                      # vertical con patas adentro
    garra(.040, -.012, .0225, .010); cx((0, 0, -.0300), (.0300, .034, .0400), "arma2", .0060, seg=3); cx((0, 0, -.0660), (.0270, .031, .0380), "arma2", .0060, seg=3)
    for s in (-1, 1): cil((s * .0070, 0, -.080), (s * .0290, .004, -.1420), .0056, "arma", 14); cil((s * .0288, .004, -.1410), (s * .0318, .0045, -.1500), .0086, "goma", 14)
    for k in range(5): [cx((s * .0152, 0, -.018 - k * .0062), (.0014, .024, .0028), "arma3", .0005, fina=True) for s in (-1, 1)]
    cx((0, -.0178, -.0350), (.0090, .0030, .0120), "goma", .0010)
def culata_amort():                                                  # cantonera con resortes: se hunde con cada tiro
    cx((0, -.0040, 0), (.0350, .0080, .1160), "arma", .0026, seg=2); cx((0, -.0250, 0), (.0350, .0080, .1160), "arma2", .0026, seg=2); cx((0, -.0350, 0), (.0370, .0150, .1220), "goma", .0056, seg=3)
    for z in (-.036, 0, .036): cil((0, -.006, z), (0, -.024, z), .0040, "plata", 14); [aro((0, -.0085 - k * .0038, z), .0066, .0012, "arma3", (0, 1, 0), 18, 5, True) for k in range(4)]
    for k in range(9): cx((0, -.0428, -.044 + k * .011), (.0280, .0014, .0044), "hueco", .0006, fina=True)
def culata_tubo():                                                   # de tubo, corrediza, con la cantonera ancha (para armas sin culata)
    cil((0, .004, 0), (0, -.150, 0), .0150, "arma", 26); hueco_y(.0185, .0140, -.018, -.006, "arma3", n=26); [cx((0, -.040 - k * .018, -.0150), (.0060, .0070, .0030), "hueco", .0006, fina=True) for k in range(5)]
    placa([(-.080, .0200), (-.196, .0240), (-.206, .0200), (-.206, -.0920), (-.196, -.0980), (-.186, -.0920), (-.150, -.0300), (-.080, -.0220)], .0340, "arma2", G(90), .0050); cx((0, -.2100, -.0370), (.0370, .0120, .1300), "goma", .0050, seg=3)
    for s in (-1, 1): placa([(-.150, -.0060), (-.186, -.0060), (-.186, -.0640)], .0016, "hueco", T(s * .0170, 0, 0) @ G(90), .0008); cx((s * .0172, -.118, .0020), (.0012, .050, .0140), "arma3", .0005, fina=True)
    cx((0, -.1100, -.0250), (.0120, .030, .0070), "arma3", .0016); [cx((0, -.2164, -.092 + k * .012), (.0290, .0016, .0044), "hueco", .0006, fina=True) for k in range(10)]
# ------------------------------------------------------------------------------------------------ KIT VEIL (dueño 27/12/2026: «AK 47 versión VEIL… manteniendo la forma AK pero más tecnológica y moderna, un concepto nuevo»)
# Conversión completa: reemplaza el guardamanos, el bloque de gases, el guion, la empuñadura y la culata. Se modela en el lugar que ocupa en el arma (y = -z del arma, z = y del arma) y al
# final se corre a su origen. Lo que queda del AK: el cajón, el cargador curvo, el tubo de gases arriba del caño y la caída de la culata. Baquelita oscura donde la mano toca.
C.update(baquel=((.34, .125, .055), 0, .46), baquel2=((.25, .088, .040), 0, .30))
def loft(secs, mat, fina=False):
    """Secciones [(y, [(x, z), …]), …] del mismo número de puntos, unidas."""
    bm = bmesh.new(); A = [[bm.verts.new((x, y, z)) for x, z in p] for y, p in secs]; n = len(A[0])
    for a, b in zip(A, A[1:]): [bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])) for i in range(n)]
    bm.faces.new(A[0][::-1]); bm.faces.new(A[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("l"); bm.to_mesh(me); bm.free(); o = obj(me, mat); return pon(o, mat, fina)
def ocho(w, z0, z1, a, b): return [(w, z0 + b), (w, z1 - a), (w - a, z1), (-w + a, z1), (-w, z1 - a), (-w, z0 + b), (-w + b, z0), (w - b, z0)]          # a = chaflán de arriba, b = de abajo
def riel_largo(y0, y1, z, paso=.0125, diente=.0070):
    """Riel de arriba, de una pieza: la fila de dientes es un solo perfil (liviano)."""
    P = [(y0, z - .0050), (y0, z)]; y = y0
    while y + paso < y1: P += [(y + diente, z), (y + diente, z - .0030), (y + paso, z - .0030), (y + paso, z)]; y += paso
    P += [(y1, z), (y1, z - .0050)]; placa(P, .0206, "arma", G(90), 0)
def corre(n, y0, z0): [o.data.transform(T(0, -y0, -z0)) for o in ALTAS[n:]]
def kit_veil():
    n = len(ALTAS); M = G(90)
    loft([(.066, ocho(.0165, .0400, .0865, .003, .006)), (.088, ocho(.0205, .0345, .0880, .004, .009)), (.150, ocho(.0218, .0385, .0880, .004, .011)), (.245, ocho(.0218, .0385, .0880, .004, .011)), (.306, ocho(.0205, .0460, .0880, .004, .010)), (.326, ocho(.0165, .0540, .0865, .003, .008))], "arma")
    cx((0, .195, .0890), (.0330, .240, .0030), "hueco", .0002)                                                        # la junta de siempre entre las dos mitades
    loft([(.066, ocho(.0145, .0900, .1105, .004, .002)), (.080, ocho(.0180, .0900, .1105, .007, .002)), (.296, ocho(.0180, .0900, .1105, .007, .002)), (.314, ocho(.0130, .0920, .1090, .005, .002))], "arma2")
    riel_largo(.066, .3035, .1150)
    for s in (-1, 1):
        for k in range(5):                                                                                             # respiraderos inclinados hacia adelante
            y = .098 + k * .0345; e = [(y, .0560), (y + .0170, .0560), (y + .0255, .0785), (y + .0085, .0785)]; i = [(y + .0030, .0580), (y + .0157, .0580), (y + .0225, .0765), (y + .0098, .0765)]
            w = .0218 if y < .24 else .0212; placa(e, .0012, "baquel" if k == 0 else "arma3", T(s * w, 0, 0) @ M, .0002, fina=True); placa(i, .0016, "hueco", T(s * (w + .0002), 0, 0) @ M, .0002, fina=True)
        for k in range(9): y = .092 + k * .0225; placa([(y, .0945), (y + .0120, .0945), (y + .0155, .1010), (y + .0035, .1010)], .0014, "hueco", T(s * .0180, 0, 0) @ M, .0002, fina=True)
        for y in (.080, .292): cil((s * .0195, y, .0700), (s * .0212, y, .0700), .0042, "arma3", 6, .0004, True)
        placa([(.105, .0470), (.158, .0500), (.158, .0525), (.105, .0525)], .0012, "baquel", T(s * .0213, 0, 0) @ M, .0002, fina=True)
    for x in (-1, 1): texto("VEIL", .0118, T(x * .0215, .2835, .0680) @ G(90 * x), "blanco")
    # empuñadura de una pieza con el guardamanos: apenas echada hacia adelante, con el talón ensanchado
    def oc(cx_, cy, w, d, z): a = min(w, d) * .55; return [(cx_ + x, cy + y, z) for x, y in ((w, d - a), (w - a, d), (-w + a, d), (-w, d - a), (-w, -d + a), (-w + a, -d), (w - a, -d), (w, -d + a))]
    bm = bmesh.new(); A = [[bm.verts.new(p) for p in oc(0, *q)] for q in ((.2020, .0175, .0400, .0400), (.1925, .0144, .0215, .0285), (.1900, .0136, .0168, .0120), (.1910, .0140, .0172, -.0120), (.1920, .0146, .0182, -.0330), (.1920, .0130, .0166, -.0370))]
    for a, b in zip(A, A[1:]): [bm.faces.new((a[i], b[i], b[(i + 1) % 8], a[(i + 1) % 8])) for i in range(8)]
    bm.faces.new(A[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("e"); bm.to_mesh(me); bm.free(); pon(obj(me, "baquel"), "baquel")
    for k in range(9): z = .0190 - k * .0052; [cx((s * .0139, .1908, z), (.0014, .0185, .0021), "baquel2", .0004, fina=True) for s in (-1, 1)]; cx((0, .2075, z), (.0130, .0016, .0021), "baquel2", .0004, fina=True)
    cx((0, .1920, -.0365), (.0290, .0350, .0050), "arma3", .0016)
    # caño, bloque de gases y guion
    cil((0, .310, .0777), (0, .4400, .0777), .0086, "arma", 18); cil((0, .305, .1000), (0, .350, .1000), .0068, "arma", 14); cil((0, .322, .0777), (0, .333, .0777), .0125, "arma3", 18)
    placa([(.334, .0655), (.360, .0655), (.372, .0740), (.372, .0850), (.356, .1090), (.334, .1090)], .0220, "arma", M, .0022); cil((-.0125, .345, .1000), (.0125, .345, .1000), .0042, "arma3", 12)
    cx((0, .4100, .0777), (.0225, .0330, .0240), "arma", .0040); placa([(.396, .0870), (.4235, .0870), (.4215, .0985), (.402, .0985)], .0190, "arma", M, .0014)
    for s in (-1, 1): placa([(.3985, .0960), (.4225, .0960), (.4205, .1235), (.4110, .1235)], .0030, "arma", T(s * .0080, 0, 0) @ M, .0008)
    cil((0, .4140, .0960), (0, .4140, .1212), .0011, "arma2", 6); cx((0, .4128, .1206), (.0016, .0006, .0016), "blanco", .0001, fina=True)
    for s in (-1, 1): placa([(.0480 + .022, .1140), (.0660 + .022, .1140), (.0620 + .022, .1212), (.0550 + .022, .1212)], .0034, "arma", T(s * .0058, 0, 0) @ M, .0006)          # alza baja sobre el riel
    cx((0, .081, .1160), (.0100, .0100, .0030), "arma2", .0006); corre(n, .190, .047)
def kit_veil_c():
    n = len(ALTAS); M = G(90)
    riel_largo(-.1720, .0650, .1150); cx((0, -.0530, .1060), (.0205, .2360, .0100), "arma", .0012); placa([(-.1700, .1150), (-.1700, .1010), (-.1900, .0960), (-.1900, .1010)], .0190, "arma", M, .0008)
    placa([(-.1255, .0245), (-.1385, .0040), (-.1460, -.0180), (-.1660, -.0700), (-.1700, -.0760), (-.2020, -.0700), (-.2060, -.0560), (-.1865, -.0020), (-.1880, .0100), (-.1960, .0245)], .0296, "baquel", M, .0055)          # empuñadura
    for s in (-1, 1):
        for k in range(8): z = -.0040 - k * .0072; y = -.1660 - k * .0027; cx((s * .0146, y, z), (.0014, .0240, .0030), "baquel2", .0005, (math.radians(8), 0, 0), fina=True)
        placa([(-.1330, .0205), (-.1430, .0070), (-.1840, .0070), (-.1890, .0205)], .0012, "arma3", T(s * .0146, 0, 0) @ M, .0002, fina=True); cil((s * .0142, -.1640, .0140), (s * .0160, -.1640, .0140), .0034, "arma2", 6, .0003, True)
    placa([(-.1180, -.0030), (-.1280, -.0030), (-.1345, .0100), (-.1345, .0240), (-.1295, .0240), (-.1295, .0110), (-.1250, .0010), (-.1180, .0010)], .0100, "arma", M, .0005)          # atrás del guardamonte
    cx((0, -.1860, -.0725), (.0270, .0300, .0050), "arma3", .0014, (math.radians(-11), 0, 0))
    cx((0, -.2050, .0490), (.0325, .0220, .0430), "arma", .0030); cil((-.0170, -.2070, .0490), (.0170, -.2070, .0490), .0066, "arma3", 16)
    E = [(-.206, .0705), (-.300, .0650), (-.418, .0470), (-.431, .0360), (-.428, -.0380), (-.416, -.0455), (-.392, -.0450), (-.206, .0275)]; I = [(-.236, .0475), (-.300, .0440), (-.388, .0305), (-.402, .0200), (-.401, -.0190), (-.397, -.0250), (-.388, -.0240), (-.240, .0345)]
    marco(E, I, .0230, "arma2", M); placa([(-.312, .0420), (-.324, .0405), (-.352, -.0120), (-.340, -.0070)], .0150, "arma", M, .0010)
    placa([(-.252, .0665), (-.300, .0640), (-.392, .0500), (-.392, .0540), (-.300, .0700), (-.262, .0715)], .0250, "baquel", M, .0024)          # apoyo de la cara
    placa([(-.424, .0465), (-.434, .0445), (-.440, .0360), (-.440, -.0400), (-.434, -.0475), (-.420, -.0470)], .0300, "goma", M, .0034)
    for k in range(9): cx((0, -.4402, -.0330 + k * .0085), (.0240, .0012, .0034), "hueco", .0004, fina=True)
    for s in (-1, 1): cil((s * .0112, -.4120, -.0320), (s * .0122, -.4120, -.0320), .0048, "hueco", 16, .0002, True); placa([(-.226, .0400), (-.232, .0560), (-.296, .0560), (-.300, .0500)], .0012, "arma3", T(s * .0114, 0, 0) @ M, .0002, fina=True); placa([(-.260, .0205), (-.262, .0180), (-.372, -.0310), (-.374, -.0270)], .0012, "baquel", T(s * .0114, 0, 0) @ M, .0002, fina=True)
    texto("AKV-47", .0080, T(-.0119, -.2680, .0530) @ G(-90), "blanco"); corre(n, -.200, .050)
def kit_veil_b():                                                     # freno propio: se va al poner otra boca
    loft([(0, ocho(.0105, -.0105, .0105, .004, .004)), (.004, ocho(.0125, -.0125, .0125, .005, .005)), (.036, ocho(.0125, -.0125, .0125, .005, .005)), (.041, ocho(.0100, -.0100, .0100, .004, .004))], "arma"); disco_y(.0060, .0412, "hueco", n=16)
    for s in (-1, 1):
        for k in range(3): y = .007 + k * .0095; placa([(y, -.0062), (y + .0050, -.0062), (y + .0090, .0062), (y + .0040, .0062)], .0014, "hueco", T(s * .0125, 0, 0) @ G(90), .0002, fina=True)
    for k in range(3): cx((0, .0120 + k * .0095, .0125), (.0100, .0045, .0014), "hueco", .0003, fina=True)
PIEZAS = "mira_hierro mira_hierro_f mira_abierta mira_solar mira_corta mira_pano mira_doble mira_balis laser_r laser_e laser_p mira_rmr mira_punto mira_holo mira_prisma mira_lpvo mira_larga mira_noct mira_term silenciador silenciador_p freno apagallamas canon_largo canon_pesado grip_v grip_a bipode laser_v linterna linterna_p riel_sup carg_amp carg_tambor carg_cuello culata_pleg culata_cant carg_tiron mira_micro mira_tritio lupa mira_resp silenciador_c silenciador_q compensador freno_t comp_p canon_vent grip_corta grip_tope grip_panal grip_bip culata_amort culata_tubo kit_veil kit_veil_c kit_veil_b".split()
GRANDES.update({k: 384 for k in ("mira_pano", "mira_doble", "mira_balis", "mira_abierta", "mira_holo", "mira_noct", "mira_term", "mira_lpvo", "mira_larga", "silenciador", "carg_tambor", "mira_tritio", "silenciador_q", "culata_tubo")})
GRANDES.update(kit_veil=512, kit_veil_c=512); TOPES = dict(kit_veil=3000, kit_veil_c=2200, kit_veil_b=300)          # triángulos: el conjunto reemplaza 2.800 del arma
