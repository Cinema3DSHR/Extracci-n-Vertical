"""KIT DE MAPAS (23/12/2026): piezas y armado común de los mapas prerenderizados (represa, petrolera, tren, barco, hospital, contenedores).
UNA descripción para todo, como en LAB-02: Godot levanta colisiones, pisos, rampas, bases y modos; Blender (Cinema3DSHR/prerender/mapas) levanta la
geometría y las luces y hornea por zonas. Cada mapa es un script (tools/mapas/<id>.py) que usa este kit y escribe assets/mapas/<id>/mapa.json.

Ejes: x al este, z al sur, y arriba (m). Rot en grados, sentido horario visto desde arriba (rot 0 de un cartel = mira al sur).

PIEZAS («partes»): {"s": forma, "m": material, "tag", "solid", ...}
  box · cyl · sph   "c": [x, z], "y0", "t": [ancho_x, alto, fondo_z], "rot", opcional "r3": [grados_x, grados_z] (inclinación alrededor del centro)
  cartel            como box, con "texto" y "sub"
  dib               una cara con un dibujo de Cinema3DSHR/prerender/mapas/dibujos.py ("dib": nombre): "cara" f = de frente (mira al sur) · t = acostado; "uv" = recorte
  seg               barra entre "a": [x,y,z] y "b": [x,y,z], "d": diámetro ("q": true = sección cuadrada)
  prisma            "pts": [[x,z]...] extruido desde "y0" con alto "h"
  torno             perfil [[radio, y]...] girado alrededor de (c, y0); "eje": "y" (vertical) | "x" | "z" (acostado)
  malla             "v": [[x,y,z]...], "f": [[i,j,k(,l)]...]
  glb               "modelo": id de modelos.json (Poly Haven, CC0), "c", "y0", "rot", "esc"; "t" = medidas reales
"invis": sólo colisión · "solo_jugador": choca con los cuerpos pero no con las balas, la vista ni la cámara (barandas) · "esc": escenografía lejana.
"""
import json, math, os, random, sys

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.join(AQUI, "..", "..")
MODELOS = json.load(open(os.path.join(AQUI, "modelos.json")))
try: sys.path.insert(0, os.path.join(RAIZ, "..", "Cinema3DSHR", "prerender", "mapas")); from dibujos import DIB as DIBUJOS      # medidas de los dibujos (viven con el horneado)
except ImportError: DIBUJOS = {}
PELDANO = 0.177                 # alto de escalón
HUELLA_MIN = 0.26               # huella mínima (pendiente ≤ 34°)


def _r(v, n=3): return round(float(v), n)


class Mapa:
    def __init__(self, id, nombre, rect, niveles, alto, semilla=7, ppm=52):
        self.id, self.nombre, self.rect, self.niveles, self.alto = id, nombre, rect, niveles, alto
        self.ppm = ppm
        self.partes, self.pisos, self.rampas, self.luces, self.ambientes, self.accesos = [], [], [], [], [], []
        self.zonas_extra, self.fotos, self.caidas = [], [], []
        self.equipos, self.modos, self.captura, self.bombas, self.reaparecer, self.tamanos = {}, {}, [], [], [], {}
        self.extra = {}
        self.rnd = random.Random(semilla)
        self._g = 0

    # -------------------------------------------------------------------------------------------- piezas sueltas
    def P(self, s, x, z, y0, w, h, d, m, solid=False, rot=0.0, tag="", **kw):
        p = {"s": s, "c": [_r(x), _r(z)], "y0": _r(y0), "t": [_r(w), _r(h), _r(d)], "rot": _r(rot, 2), "m": m, "solid": bool(solid), "tag": tag}
        p.update(kw)
        self.partes.append(p)
        return p

    def caja(self, x, z, y0, w, h, d, m, solid=False, rot=0.0, tag="", **kw): return self.P("box", x, z, y0, w, h, d, m, solid, rot, tag, **kw)
    def cil(self, x, z, y0, dia, h, m, solid=False, tag="", **kw): return self.P("cyl", x, z, y0, dia, h, dia, m, solid, 0, tag, **kw)

    def seg(self, a, b, d, m, tag="", cuadrada=False, **kw):
        p = {"s": "seg", "a": [_r(v) for v in a], "b": [_r(v) for v in b], "d": _r(d), "m": m, "solid": False, "tag": tag}
        if cuadrada: p["q"] = True
        p.update(kw)
        self.partes.append(p)
        return p

    def malla(self, v, f, m, tag="", **kw):
        p = {"s": "malla", "v": [[_r(c) for c in q] for q in v], "f": f, "m": m, "solid": False, "tag": tag}
        p.update(kw)
        self.partes.append(p)
        return p

    def torno(self, x, z, y0, perfil, m, eje="y", lados=20, tag="", **kw):
        p = {"s": "torno", "c": [_r(x), _r(z)], "y0": _r(y0), "perfil": [[_r(a), _r(b)] for a, b in perfil], "eje": eje, "lados": lados, "m": m, "solid": False, "tag": tag}
        p.update(kw)
        self.partes.append(p)
        return p

    def bloque(self, x, z, y0, w, h, d, rot=0.0, jugador=False, tag="colision", **kw):
        """Sólo colisión (no se ve). jugador=True: frena los cuerpos, deja pasar balas y vista."""
        q = dict(invis=True)
        if jugador: q["solo_jugador"] = True
        q.update(kw)
        return self.P("box", x, z, y0, w, h, d, "", True, rot, tag, **q)

    def grupo(self): self._g += 1; return self._g

    def mueble(self, piezas, x, z, y, rot=0.0, cubierta=False, tag="mueble"):
        """Coloca piezas locales (pivote en el centro, y relativa al piso) girando `rot`. Comparten «g» (un mueble entero)."""
        r = math.radians(rot); cs, sn = math.cos(r), math.sin(r); g = self.grupo()
        def gira(px, pz): return [_r(x + px * cs - pz * sn), _r(z + px * sn + pz * cs)]
        for it in piezas:
            q = json.loads(json.dumps(it)); q["g"] = g; q.setdefault("tag", tag)
            if not q["tag"]: q["tag"] = tag
            if q["s"] == "seg":
                for k in "ab":
                    a = gira(q[k][0], q[k][2]); q[k] = [a[0], _r(q[k][1] + y), a[1]]
            elif q["s"] == "malla":
                q["v"] = [[gira(v[0], v[2])[0], _r(v[1] + y), gira(v[0], v[2])[1]] for v in q["v"]]
            else:
                q["c"] = gira(*q["c"]); q["y0"] = _r(q["y0"] + y)
                if q["s"] == "torno" and q.get("eje", "y") != "y": q["giro"] = _r(q.get("giro", 0) + rot, 2)
                else: q["rot"] = _r(q.get("rot", 0.0) + rot, 2)
            if cubierta and q.get("solid"): q["a_proposito"] = True
            self.partes.append(q)
        return g

    def modelo(self, id, x, z, y=0.0, rot=0.0, esc=1.0, solid=True, col="box", tag="mueble", cubierta=False, **kw):
        """Modelo real (Poly Haven, CC0). La colisión es su caja (o un cilindro)."""
        from piezas import PROPIOS
        if id in PROPIOS:                                             # objeto propio (el modelo libre no aguanta la simplificación)
            s = PROPIOS[id][0]()
            if not solid: s = [q for q in s if not q.get("invis")]
            for q in s: q.update(kw)
            return self.mueble(s, x, z, y, rot, cubierta, tag)
        t = MODELOS[id]["t"]
        p = self.P("glb", x, z, y, t[0] * esc, t[1] * esc, t[2] * esc, "", solid, rot, tag, modelo=id, esc=esc, g=self.grupo(), **kw)
        if col == "cyl": p["col"] = "cyl"
        if cubierta: p["a_proposito"] = True
        return p

    def cartel(self, texto, x, z, y, rot, w=1.6, h=0.42, m="cartel", sub=""):
        """Cartel en una pared: rot 0 = mira al sur (+z), 90 = mira al oeste, 180 = al norte, −90 = al este."""
        return self.P("cartel", x, z, y, w, h, 0.03, m, False, rot, "cartel", texto=texto, sub=sub)

    def dib(self, n, x, z, y, rot=0.0, w=None, h=None, cara="f", tag="dibujo", **kw):
        """Dibujo pegado (libros, pantallas, afiches, alfombras). Sin medidas toma las reales del dibujo; rot como en cartel."""
        a, b = DIBUJOS[n][:2]; w, h = w or a, h or b
        return self.P("dib", x, z, y, w, h if cara == "f" else 0.004, 0.004 if cara == "f" else h, "dib", False, rot, tag, dib=n, cara=cara, **kw)

    def pintado(self, texto, x, z, y, w, h, rot=0.0, m="pintura_blanca"):
        """Texto pintado en el piso (se lee mirando al norte con rot 0)."""
        return self.P("pintado", x, z, y + 0.004, w, 0.002, h, m, False, rot, "piso_pintado", texto=texto)

    def franja(self, x0, z0, x1, z1, y, m="franja_peligro"):
        return self.caja((x0 + x1) / 2, (z0 + z1) / 2, y + 0.003, abs(x1 - x0), 0.004, abs(z1 - z0), m, False, 0, "piso_pintado")

    def luz(self, tipo, x, z, y, e, color, rango=9.0, **kw):
        """tipo: panel (rectángulo hacia abajo) · foco (punto) · spot (cono, con "a": [x,y,z] a donde apunta)."""
        l = {"tipo": tipo, "c": [_r(x, 2), _r(z, 2)], "y": _r(y, 2), "e": e, "color": color, "rango": rango}
        l.update(kw); self.luces.append(l); return l

    # -------------------------------------------------------------------------------------------- pisos, techos y ambientes
    def piso(self, x0, z0, x1, z1, y, m, n="", losa=0.25, m_losa="hormigon", m_abajo=None, visible=True):
        """Piso transitable (rectángulo). losa = espesor de la losa que se ve por el canto y por abajo (0 = sin losa)."""
        x0, x1 = sorted((x0, x1)); z0, z1 = sorted((z0, z1))
        f = {"x": _r(x0), "z": _r(z0), "w": _r(x1 - x0), "d": _r(z1 - z0), "y": _r(y), "m": m, "n": n}
        if not visible: f["invis"] = True
        self.pisos.append(f)
        if losa > 0 and visible:
            self.caja((x0 + x1) / 2, (z0 + z1) / 2, y - losa - 0.012, x1 - x0, losa, z1 - z0, m_abajo or m_losa, False, 0, "losa")
        return f

    def techo(self, x0, z0, x1, z1, y, m="cielorraso", esp=0.12, m_arriba=None, solid=False):
        """Techo o cubierta no transitable; y = cara de abajo."""
        self.caja((x0 + x1) / 2, (z0 + z1) / 2, y, abs(x1 - x0), esp / 2, abs(z1 - z0), m, solid, 0, "techo_losa")
        self.caja((x0 + x1) / 2, (z0 + z1) / 2, y + esp / 2, abs(x1 - x0), esp / 2, abs(z1 - z0), m_arriba or m, False, 0, "techo_losa")

    def ambiente(self, n, x0, z0, x1, z1, y, alto=None, cupo=None, ppm=None, ext=False, partir=None):
        """Lugar con nombre: se valida que se llegue y que entre gente, y define las zonas de horneado."""
        a = {"n": n, "rect": [_r(x0), _r(z0), _r(x1), _r(z1)], "y": _r(y), "alto": _r(alto or self.alto)}
        if cupo is not None: a["cupo"] = cupo
        if ppm: a["ppm"] = ppm
        if ext: a["ext"] = True
        if partir: a["partir"] = partir
        self.ambientes.append(a); return a

    # -------------------------------------------------------------------------------------------- paredes
    def pared(self, ori, lin, a, b, y, h, m, esp=0.2, huecos=(), m2=None, zocalo=None, marco="marco_acero", solid=True, tag="pared"):
        """Pared recta. ori 'h' = corre en x (z = lin) · 'v' = corre en z (x = lin). m = cara norte/oeste, m2 = cara sur/este.
        m puede ser material o (bajo, alto_del_friso, alto): friso y pared.
        huecos: (centro, ancho, alto, tipo[, antepecho]) con tipo puerta | paso | ventana (sin vidrio: se tira por ahí) | vidrio | ojo_de_buey."""
        m2 = m2 or m
        a, b = min(a, b), max(a, b)
        hs = sorted([tuple(q) + ((1.0,) if len(q) < 5 else ()) for q in huecos], key=lambda q: q[0])
        cur, tramos = a, []
        for (c, w, alt, tipo, ant) in hs:
            ha, hb = max(a, c - w / 2), min(b, c + w / 2)
            if ha > cur + 0.01: tramos.append((cur, ha, None))
            tramos.append((ha, hb, (alt, tipo, ant))); cur = hb
        if cur < b - 0.01: tramos.append((cur, b, None))
        def bloque(u0, u1, y0, hh, ms, tg=tag, sol=solid):
            if hh < 0.02 or u1 - u0 < 0.01: return
            mid, L = (u0 + u1) / 2, u1 - u0
            capas = [(y0, hh, ms)] if isinstance(ms, str) else []
            if not capas:
                bajo, hf, alto = ms
                yf = y + hf
                if y0 < yf: capas.append((y0, min(hh, yf - y0), bajo))
                if y0 + hh > yf: capas.append((max(y0, yf), y0 + hh - max(y0, yf), alto))
            return mid, L, capas
        def doble(u0, u1, y0, hh, tg=tag, sol=solid):
            for lado, ms in ((-1, m), (1, m2)):
                r = bloque(u0, u1, y0, hh, ms, tg, sol)
                if not r: continue
                mid, L, capas = r
                for (yy, hc, mm) in capas:
                    off = lado * esp / 4
                    if ori == "h": self.caja(mid, lin + off, yy, L, hc, esp / 2, mm, False, 0, tg)
                    else: self.caja(lin + off, mid, yy, esp / 2, hc, L, mm, False, 0, tg)
            if sol:
                if hh < 0.02 or u1 - u0 < 0.01: return
                if ori == "h": self.bloque((u0 + u1) / 2, lin, y0, u1 - u0, hh, esp, tag=tg)
                else: self.bloque(lin, (u0 + u1) / 2, y0, esp, hh, u1 - u0, tag=tg)
        def marcoc(u0, u1, y0, y1, prof=0.05, g=0.07, mm=marco, abajo=False):
            for u in (u0 + g / 2, u1 - g / 2):
                if ori == "h": self.caja(u, lin, y0, g, y1 - y0, esp + prof, mm, False, 0, "marco")
                else: self.caja(lin, u, y0, esp + prof, y1 - y0, g, mm, False, 0, "marco")
            for yy in ([y1 - g] + ([y0] if abajo else [])):
                if ori == "h": self.caja((u0 + u1) / 2, lin, yy, u1 - u0, g, esp + prof, mm, False, 0, "marco")
                else: self.caja(lin, (u0 + u1) / 2, yy, esp + prof, g, u1 - u0, mm, False, 0, "marco")
        for (u0, u1, hu) in tramos:
            if zocalo and (hu is None or hu[1] not in ("puerta", "paso")):         # también debajo de las ventanas
                for lado in (-1, 1):
                    off = lado * (esp / 2 + 0.008)
                    if ori == "h": self.caja((u0 + u1) / 2, lin + off, y, u1 - u0, 0.12, 0.016, zocalo, False, 0, "zocalo")
                    else: self.caja(lin + off, (u0 + u1) / 2, y, 0.016, 0.12, u1 - u0, zocalo, False, 0, "zocalo")
            if hu is None: doble(u0, u1, y, h); continue
            alt, tipo, ant = hu
            if tipo in ("puerta", "paso"):
                doble(u0, u1, y + alt, h - alt, "dintel")
                if tipo == "puerta": marcoc(u0, u1, y, y + alt)
                self.accesos.append({"c": [_r((u0 + u1) / 2, 2), _r(lin, 2)] if ori == "h" else [_r(lin, 2), _r((u0 + u1) / 2, 2)], "ori": ori,
                                     "w": _r(u1 - u0, 2), "alto": _r(alt, 2), "tipo": tipo, "y": _r(y)})
            else:
                doble(u0, u1, y, ant)
                doble(u0, u1, y + alt, h - alt, "dintel")
                marcoc(u0, u1, y + ant, y + alt, abajo=True)
                if tipo == "vidrio":
                    if ori == "h": self.caja((u0 + u1) / 2, lin, y + ant, u1 - u0, alt - ant, 0.05, "vidrio_ext", True, 0, "vidrio")
                    else: self.caja(lin, (u0 + u1) / 2, y + ant, 0.05, alt - ant, u1 - u0, "vidrio_ext", True, 0, "vidrio")
                else:                                         # abertura: las balas y la vista pasan, el cuerpo no
                    if ori == "h": self.bloque((u0 + u1) / 2, lin, y + ant, u1 - u0, alt - ant, 0.08, jugador=True, tag="ventana")
                    else: self.bloque(lin, (u0 + u1) / 2, y + ant, 0.08, alt - ant, u1 - u0, jugador=True, tag="ventana")

    def recinto(self, x0, z0, x1, z1, y, h, m, m_ext=None, esp=0.2, huecos=None, zocalo=None, lados="nsoe"):
        """Cuatro paredes (caras interiores m, exteriores m_ext). huecos: {'n': [(...)], 's':..., 'o':..., 'e':...} con centros absolutos."""
        hu = huecos or {}; me = m_ext or m
        if "n" in lados: self.pared("h", z0, x0 - esp / 2, x1 + esp / 2, y, h, me, esp, hu.get("n", ()), m, zocalo)
        if "s" in lados: self.pared("h", z1, x0 - esp / 2, x1 + esp / 2, y, h, m, esp, hu.get("s", ()), me, zocalo)
        if "o" in lados: self.pared("v", x0, z0 + esp / 2, z1 - esp / 2, y, h, me, esp, hu.get("o", ()), m, zocalo)
        if "e" in lados: self.pared("v", x1, z0 + esp / 2, z1 - esp / 2, y, h, m, esp, hu.get("e", ()), me, zocalo)

    # -------------------------------------------------------------------------------------------- barandas
    def baranda(self, x0, z0, x1, z1, y, m="baranda", alto=1.08, paso=1.5, rodapie=True, y1=None, col=True, d=0.045):
        """Baranda de caño: parantes, pasamanos, caño medio y rodapié. Choca con los cuerpos; las balas y la vista pasan. y1: altura del otro extremo (escaleras)."""
        y1 = y if y1 is None else y1
        L = math.hypot(x1 - x0, z1 - z0)
        if L < 0.05: return
        n = max(1, int(round(L / paso)))
        for k in range(n + 1):
            t = k / n; x, z, yy = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t, y + (y1 - y) * t
            self.seg([x, yy, z], [x, yy + alto, z], d, m, "baranda")
        for hh, dd in ((alto, d * 1.15), (alto * 0.52, d * 0.8)):
            self.seg([x0, y + hh, z0], [x1, y1 + hh, z1], dd, m, "baranda")
        ang = math.degrees(math.atan2(z1 - z0, x1 - x0))
        if rodapie and abs(y1 - y) < 0.01:
            self.caja((x0 + x1) / 2, (z0 + z1) / 2, y, L, 0.1, 0.02, m, False, ang, "baranda")
        if col:
            tr = 1 if abs(y1 - y) < 0.01 else max(2, int(math.ceil(L / 0.8)))
            for k in range(tr):
                ta, tb = k / tr, (k + 1) / tr; tm = (ta + tb) / 2
                ya = min(y + (y1 - y) * ta, y + (y1 - y) * tb)
                self.bloque(x0 + (x1 - x0) * tm, z0 + (z1 - z0) * tm, ya, L / tr + 0.02, alto + abs(y1 - y) / tr, 0.09, ang, jugador=True, tag="baranda")

    # -------------------------------------------------------------------------------------------- escaleras
    def escalera(self, x0, z0, x1, z1, y0, y1, sube, tipo="metal", m="peldano", m_estr="acero_estructura", barandas="ambas", n="Escalera", macizo=False, abajo=True):
        """Un tramo recto en el rectángulo, subiendo hacia `sube` (n/s/e/o) de y0 a y1. Escalones de ≤ 0,18 m con huella ≥ 0,26 m (se exige).
        Para el juego es una RAMPA invisible que sigue los escalones. barandas: ambas | izq | der | '' (izq/der según se sube)."""
        x0, x1 = sorted((x0, x1)); z0, z1 = sorted((z0, z1))
        eje = "z" if sube in "ns" else "x"
        L = (z1 - z0) if eje == "z" else (x1 - x0)
        W = (x1 - x0) if eje == "z" else (z1 - z0)
        H = y1 - y0
        np_ = max(2, int(math.ceil(H / PELDANO - 0.01)))
        huella = L / np_
        assert huella >= HUELLA_MIN - 0.005, f"{self.id}: escalera «{n}» muy empinada: huella {huella:.3f} m (largo {L:.2f} para subir {H:.2f}); necesita {np_ * HUELLA_MIN:.2f} m"
        assert W >= 1.2, f"{self.id}: escalera «{n}» angosta ({W:.2f} m)"
        s = 1 if sube in "se" else -1
        ini = (z0 if s > 0 else z1) if eje == "z" else (x0 if s > 0 else x1)
        fin = (z1 if s > 0 else z0) if eje == "z" else (x1 if s > 0 else x0)
        cz = (x0 + x1) / 2 if eje == "z" else (z0 + z1) / 2
        def pt(u, lat, yy): return [cz + lat, yy, u] if eje == "z" else [u, yy, cz + lat]
        def cj(u, lat, yy, lu, hh, wl, mm, **kw):
            p = pt(u, lat, yy)
            return self.caja(p[0], p[2], yy, wl if eje == "z" else lu, hh, lu if eje == "z" else wl, mm, False, 0, "escalon", **kw)
        for k in range(np_):
            u = ini + s * huella * (k + 0.5); top = y0 + H * (k + 1) / np_
            if macizo:
                cj(u, 0, y0, huella, top - y0, W, m)
            elif tipo == "metal":
                cj(u, 0, top - 0.04, huella + 0.02, 0.04, W - 0.1, m)
            else:
                cj(u, 0, top - 0.2, huella + 0.01, 0.2, W, m)
            cj(u - s * (huella / 2 - 0.02), 0, top - 0.03, 0.045, 0.034, W - 0.08, "nariz_amarilla")
        for lat in (-W / 2 + 0.03, W / 2 - 0.03):                       # zancas
            if not macizo: self.seg(pt(ini, lat, y0 + 0.02), pt(fin, lat, y1 - 0.08), 0.2 if tipo != "metal" else 0.14, m_estr, "zanca", cuadrada=True)
        # barandas (izq/der de quien sube)
        izq = {"n": -1, "s": 1, "e": -1, "o": 1}[sube]                 # signo lateral de la izquierda (lat: +x si eje z, +z si eje x)
        for lado, cual in ((izq, "izq"), (-izq, "der")):
            if barandas == "ambas" or barandas == cual:
                a, b = pt(ini, lado * (W / 2 - 0.03), y0), pt(fin, lado * (W / 2 - 0.03), y1)
                self.baranda(a[0], a[2], b[0], b[2], y0, y1=y1, alto=1.0, paso=1.3, rodapie=False)
        # debajo de la escalera no se camina donde no da la cabeza (≈ 1,95 m)
        tr = max(3, int(L / 0.6)) if abajo else 0                      # abajo=False: escalera apilada (abajo hay otra igual, no piso)
        for k in range(tr):
            ya, yb = y0 + H * k / tr, y0 + H * (k + 1) / tr
            if ya > y0 + 2.05: break
            hh = ya - 0.12 - y0
            if hh > 0.12:
                u = ini + s * L * (k + 0.5) / tr; p = pt(u, 0, 0)
                self.bloque(p[0], p[2], y0, (W - 0.12) if eje == "z" else L / tr, hh - 0.25 if hh > 0.4 else hh * 0.4, L / tr if eje == "z" else (W - 0.12), tag="bajo_escalera", solo_jugador=True, abajo=True)
        self.rampas.append({"rect": [_r(x0), _r(z0), _r(x1), _r(z1)], "eje": eje, "desde": [_r(ini), _r(y0)], "hasta": [_r(fin), _r(y1)], "n": n})

    def rampa(self, x0, z0, x1, z1, y0, y1, sube, m="chapa_antideslizante", n="Rampa", esp=0.12, barandas=""):
        """Rampa lisa (≤ 18°)."""
        x0, x1 = sorted((x0, x1)); z0, z1 = sorted((z0, z1)); eje = "z" if sube in "ns" else "x"
        L = (z1 - z0) if eje == "z" else (x1 - x0)
        assert math.degrees(math.atan2(abs(y1 - y0), L)) <= 18.5, f"rampa «{n}» muy empinada"
        s = 1 if sube in "se" else -1
        ini = (z0 if s > 0 else z1) if eje == "z" else (x0 if s > 0 else x1); fin = (z1 if s > 0 else z0) if eje == "z" else (x1 if s > 0 else x0)
        def V(u, lat, y): return [lat, y, u] if eje == "z" else [u, y, lat]
        la, lb = (x0, x1) if eje == "z" else (z0, z1)
        v = [V(ini, la, y0), V(ini, lb, y0), V(fin, lb, y1), V(fin, la, y1)]
        v += [[q[0], q[1] - esp, q[2]] for q in v]
        self.malla(v, [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]], m, "escalon")
        self.rampas.append({"rect": [_r(x0), _r(z0), _r(x1), _r(z1)], "eje": eje, "desde": [_r(ini), _r(y0)], "hasta": [_r(fin), _r(y1)], "n": n})
        izq = {"n": -1, "s": 1, "e": -1, "o": 1}[sube]
        for lado, cual in ((izq, "izq"), (-izq, "der")):
            if barandas in ("ambas", cual):
                lat = lb if lado > 0 else la
                a, b = V(ini, lat, y0), V(fin, lat, y1)
                self.baranda(a[0], a[2], b[0], b[2], y0, y1=y1, alto=1.0, rodapie=False)

    # -------------------------------------------------------------------------------------------- caños, vigas y estructura
    def cano(self, pts, d, m, bridas=True, soportes=None, tag="cano"):
        """Caño que pasa por los puntos (codos con esfera) y bridas en las puntas. soportes: y del piso → parantes cada 3 m."""
        for a, b in zip(pts, pts[1:]):
            self.seg(a, b, d, m, tag)
            L = math.dist(a, b)
            if bridas and L > 1.0:
                u = [(b[k] - a[k]) / L for k in range(3)]
                for t in (min(0.35, L * 0.2), L - min(0.35, L * 0.2)):
                    c = [a[k] + u[k] * t for k in range(3)]
                    self.seg([c[k] - u[k] * 0.03 for k in range(3)], [c[k] + u[k] * 0.03 for k in range(3)], d * 1.55, m, tag)
        for p in pts[1:-1]:
            self.P("sph", p[0], p[2], p[1] - d * 0.52, d * 1.04, d * 1.04, d * 1.04, m, False, 0, tag)
        if soportes is not None:
            for a, b in zip(pts, pts[1:]):
                L = math.dist(a, b)
                if abs(b[1] - a[1]) > 0.1 or L < 2: continue
                for k in range(1, int(L / 3) + 1):
                    t = k / (int(L / 3) + 1); x, z = a[0] + (b[0] - a[0]) * t, a[2] + (b[2] - a[2]) * t
                    self.seg([x, soportes, z], [x, a[1] - d / 2, z], 0.08, "acero_estructura", tag, cuadrada=True)

    def valvula(self, x, z, y, m="caño_rojo", r=0.22):
        self.seg([x, y, z], [x, y + 0.3, z], 0.05, "acero_brillo", "cano")
        for k in range(8):
            a0, a1 = k * math.pi / 4, (k + 1) * math.pi / 4
            self.seg([x + math.cos(a0) * r, y + 0.3, z + math.sin(a0) * r], [x + math.cos(a1) * r, y + 0.3, z + math.sin(a1) * r], 0.035, m, "cano")
        for k in range(2):
            a = k * math.pi / 2; self.seg([x - math.cos(a) * r, y + 0.3, z - math.sin(a) * r], [x + math.cos(a) * r, y + 0.3, z + math.sin(a) * r], 0.025, m, "cano")

    def viga(self, a, b, h=0.3, w=0.2, m="acero_estructura", tag="estructura"):
        """Viga doble T entre dos puntos (horizontal o casi)."""
        L = math.dist(a, b); ang = math.degrees(math.atan2(b[2] - a[2], b[0] - a[0])); cx, cz, y = (a[0] + b[0]) / 2, (a[2] + b[2]) / 2, min(a[1], b[1])
        self.caja(cx, cz, y, L, 0.03, w, m, False, ang, tag); self.caja(cx, cz, y + h - 0.03, L, 0.03, w, m, False, ang, tag)
        self.caja(cx, cz, y + 0.03, L, h - 0.06, 0.03, m, False, ang, tag)

    def columna(self, x, z, y0, y1, w=0.3, m="acero_estructura", solid=True):
        """Columna doble T con placa de base."""
        self.caja(x - w / 2 + 0.02, z, y0, 0.04, y1 - y0, w, m, False, 0, "estructura"); self.caja(x + w / 2 - 0.02, z, y0, 0.04, y1 - y0, w, m, False, 0, "estructura")
        self.caja(x, z, y0, w - 0.08, y1 - y0, 0.04, m, False, 0, "estructura"); self.caja(x, z, y0, w * 1.5, 0.03, w * 1.5, m, False, 0, "estructura")
        if solid: self.bloque(x, z, y0, w, y1 - y0, w, tag="columna")

    def reticulado(self, a, b, lado=1.0, d=0.08, m="amarillo_grua", paso=None, tag="estructura", **kw):
        """Torre o brazo de celosía entre a y b (sección cuadrada `lado`)."""
        L = math.dist(a, b); u = [(b[k] - a[k]) / L for k in range(3)]
        ref = [0, 1, 0] if abs(u[1]) < 0.9 else [1, 0, 0]
        p = [u[1] * ref[2] - u[2] * ref[1], u[2] * ref[0] - u[0] * ref[2], u[0] * ref[1] - u[1] * ref[0]]; n = math.sqrt(sum(q * q for q in p)); p = [q / n for q in p]
        q_ = [u[1] * p[2] - u[2] * p[1], u[2] * p[0] - u[0] * p[2], u[0] * p[1] - u[1] * p[0]]
        es = [(s1 * lado / 2, s2 * lado / 2) for s1, s2 in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        def V(t, e): return [a[k] + u[k] * t + p[k] * e[0] + q_[k] * e[1] for k in range(3)]
        for e in es: self.seg(V(0, e), V(L, e), d, m, tag, cuadrada=True, **kw)
        n = max(1, int(round(L / (paso or lado))))
        for k in range(n):
            t0, t1 = L * k / n, L * (k + 1) / n
            for i in range(4):
                e0, e1 = es[i], es[(i + 1) % 4]
                self.seg(V(t0, e0 if (k + i) % 2 else e1), V(t1, e1 if (k + i) % 2 else e0), d * 0.6, m, tag, cuadrada=True, **kw)
                self.seg(V(t1, e0), V(t1, e1), d * 0.6, m, tag, cuadrada=True, **kw)

    # -------------------------------------------------------------------------------------------- contenedores
    MARCAS = ["ANDINA CARGO", "MAREJADA", "TRANSUR", "NORDELTA", "POLAR LÍNEAS", "AUSTRAL"]
    COLORES = ["cont_rojo", "cont_azul", "cont_verde", "cont_naranja", "cont_gris", "cont_celeste", "cont_amarillo"]
    def contenedor(self, x, z, y=0.0, rot=0, color=None, largo=6.06, abre="", detalle=True, techo_transitable=False, marca=None, esc=None):
        """Contenedor marítimo (2,44 × 2,59 m; largo 6,06 o 12,19) con chapa acanalada de verdad. rot 0/180 = a lo largo de x · 90/270 = a lo largo de z.
        abre: '' cerrado · 'a' puerta (extremo +) abierta · 'ab' se cruza de punta a punta · con 'L' un costado abierto (rot local +z).
        techo_transitable: su techo es piso (hay que ponerle barandas o caídas)."""
        color = color or self.rnd.choice(self.COLORES)
        W, H, e = 2.44, 2.59, 0.05
        kw = {"esc": esc} if esc else {}
        if marca is None: marca = self.rnd.choice(self.MARCAS)
        R = math.radians(rot); cs, sn = round(math.cos(R)), round(math.sin(R))
        def G(lx, lz): return (x + lx * cs - lz * sn, z + lx * sn + lz * cs)
        def cj(lx, lz, y0, w, h, d, m, tag="contenedor", solid=False, **k2):
            gx, gz = G(lx, lz); w2, d2 = (w, d) if sn == 0 else (d, w)
            k2.update(kw); return self.caja(gx, gz, y + y0, w2, h, d2, m, solid, 0, tag, **k2)
        def onda(lado, a, b, y0, y1, ambas):
            """Chapa acanalada en el costado lado (±1) o en los extremos; a, b = desde/hasta a lo largo."""
            v, f, uv = [], [], []; paso = 0.28; n = max(1, int((b - a) / paso)); prof = 0.034
            fuera = lado * (1 if sn == 0 else 1); izq_der = lado                    # mirando el costado desde afuera, «a la derecha» = +x local en el lado +z
            xs = []
            for k in range(n):
                u = a + (b - a) * k / n; p = (b - a) / n
                xs += [(u, 0), (u + p * 0.32, 0), (u + p * 0.5, -prof), (u + p * 0.82, -prof)]
            xs.append((b, 0))
            for (u, o) in xs:
                for yy in (y0, y1):
                    gx, gz = G(u, lado * (W / 2 - 0.02 + o)); v.append([gx, y + yy, gz]); t = (u - a) / (b - a); uv.append([_r(t if izq_der > 0 else 1 - t), _r((yy - y0) / (y1 - y0))])
            for k in range(len(xs) - 1): f.append([2 * k, 2 * k + 2, 2 * k + 3, 2 * k + 1] if lado > 0 else [2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2])
            k2 = dict(kw)
            if marca and L > 3: k2.update(marca=marca, uv=uv, prop=_r((b - a) / (y1 - y0), 1))
            self.malla(v, f, color, "contenedor", doble=ambas, **k2)
            if ambas:                                         # cara de adentro: otra piel, 1,5 cm más adentro (dos caras en el mismo lugar se verían negras)
                dx, dz = (0, -lado * 0.015) if sn == 0 else (lado * 0.015 * sn, 0)
                self.malla([[q[0] + dx, q[1], q[2] + dz * cs] for q in v], [q[::-1] for q in f], color, "contenedor", **kw)
        L = largo; g = "contenedor"
        # estructura: esquineros, largueros y cantoneras
        for sx in (-1, 1):
            for sz in (-1, 1):
                cj(sx * (L / 2 - 0.08), sz * (W / 2 - 0.08), 0, 0.16, H, 0.16, color)
                if detalle:
                    for yy in (0, H - 0.12): cj(sx * (L / 2 - 0.08), sz * (W / 2 - 0.08), yy, 0.19, 0.12, 0.19, "acero_estructura")
        for sz in (-1, 1):
            cj(0, sz * (W / 2 - 0.04), 0, L, 0.16, 0.08, color); cj(0, sz * (W / 2 - 0.04), H - 0.1, L, 0.1, 0.08, color)
        abierto = "a" in abre or "b" in abre or "L" in abre
        for lado in (-1, 1):
            if lado == 1 and "L" in abre: continue
            if detalle: onda(lado, -L / 2 + 0.16, L / 2 - 0.16, 0.16, H - 0.1, abierto)
            else: cj(0, lado * (W / 2 - 0.03), 0.16, L - 0.3, H - 0.26, 0.03, color + "_ch")
        cj(0, 0, H - 0.05, L, 0.05, W, color)                                   # techo
        if abierto:
            cj(0, 0, 0.002, L - 0.02, 0.012, W - 0.1, "madera_piso", "piso_pintado")
            cj(0, 0, H - 0.07, L - 0.1, 0.015, W - 0.1, color)
        for sx, k in ((1, "a"), (-1, "b")):
            if k in abre:                                                     # hojas abiertas contra el costado (270°)
                for sz in (-1, 1):
                    cj(sx * (L / 2 - 0.55), sz * (W / 2 + 0.045), 0.1, 1.12, H - 0.2, 0.05, color)
                    if detalle:
                        for q in (0.3, 0.75): cj(sx * (L / 2 - q), sz * (W / 2 + 0.085), 0.15, 0.035, H - 0.3, 0.035, "acero_brillo")
            else:
                cj(sx * (L / 2 - 0.04), 0, 0.1, 0.05, H - 0.2, W - 0.2, color)
                if detalle and k == "a":
                    for q in (-0.85, -0.35, 0.35, 0.85):                      # barras de cierre
                        cj(sx * (L / 2 + 0.01), q, 0.12, 0.035, H - 0.24, 0.035, "acero_brillo"); cj(sx * (L / 2 + 0.03), q + 0.1, 1.05, 0.03, 0.04, 0.3, "acero_brillo")
        # colisión: costados, techo y extremos cerrados
        def col(lx, lz, y0, w, h, d):
            gx, gz = G(lx, lz); w2, d2 = (w, d) if sn == 0 else (d, w); self.bloque(gx, gz, y + y0, w2, h, d2, tag=g, metal=True)
        if not esc:
            if not abierto: col(0, 0, 0, L, H, W)
            else:
                for lado in (-1, 1):
                    if lado == 1 and "L" in abre:
                        continue
                    col(0, lado * (W / 2 - 0.05), 0, L, H, 0.1)
                col(0, 0, H - 0.12, L, 0.12, W)
                for sx, k in ((1, "a"), (-1, "b")):
                    if k not in abre: col(sx * (L / 2 - 0.05), 0, 0, 0.1, H, W)
        if techo_transitable:
            w2, d2 = (L, W) if sn == 0 else (W, L)
            self.piso(x - w2 / 2, z - d2 / 2, x + w2 / 2, z + d2 / 2, y + H, color, "Techo de contenedor", losa=0, visible=False)
        return color

    # -------------------------------------------------------------------------------------------- muebles propios (los que no hay en modelos libres)
    def L_(self, s, x, z, y0, w, h, d, m, solid=False, rot=0.0, **kw):
        q = {"s": s, "c": [x, z], "y0": y0, "t": [w, h, d], "rot": rot, "m": m, "solid": solid, "tag": ""}; q.update(kw); return q

    def cajon(self, x, z, y, w=1.2, h=1.1, d=1.0, rot=0, cubierta=True, m="madera_cajon"):
        """Cajón de carga de madera con listones (cobertura agachado a 1,1 m; de pie a 2 m)."""
        L = self.L_; s = [L("box", 0, 0, 0.0, w - 0.06, h, d - 0.06, m, True)]
        for yy in (0.0, h - 0.12):
            for sz in (-1, 1): s.append(L("box", 0, sz * (d / 2 - 0.015), yy, w, 0.12, 0.03, "madera_liston"))
            for sx in (-1, 1): s.append(L("box", sx * (w / 2 - 0.015), 0, yy, 0.03, 0.12, d, "madera_liston"))
        for sx in (-1, 1):
            for sz in (-1, 1): s.append(L("box", sx * (w / 2 - 0.05), sz * (d / 2 - 0.012), 0, 0.1, h, 0.03, "madera_liston"))
        return self.mueble(s, x, z, y, rot, cubierta)

    def palet(self, x, z, y, alto=1.0, rot=0, m="lona_carga", cubierta=True):
        L = self.L_; s = []
        for k in range(5): s.append(L("box", -0.5 + k * 0.25, 0, 0.11, 0.14, 0.025, 1.0, "madera_palet"))
        for k in (-1, 0, 1): s.append(L("box", 0, k * 0.44, 0, 1.2, 0.11, 0.1, "madera_palet"))
        s.append(L("box", 0, 0, 0.0, 1.16, alto, 0.98, m, True))
        for k in (-0.3, 0.3): s.append(L("box", k, 0, 0.13, 0.04, alto - 0.125, 1.0, "zuncho"))
        return self.mueble(s, x, z, y, rot, cubierta)

    def barrera(self, x, z, y, rot=0, w=2.0, m="hormigon_claro", cubierta=True):
        """Barrera New Jersey (0,95 m: cobertura agachado)."""
        v = []; per = [(-0.3, 0), (-0.3, 0.08), (-0.17, 0.33), (-0.09, 0.95), (0.09, 0.95), (0.17, 0.33), (0.3, 0.08), (0.3, 0)]
        for sx in (-w / 2, w / 2):
            for (d, h) in per: v.append([sx, h, d])
        n = len(per); f = [[k, (k + 1) % n, (k + 1) % n + n, k + n] for k in range(n)] + [list(range(n))[::-1], list(range(n, 2 * n))]
        s = [{"s": "malla", "v": v, "f": f, "m": m, "solid": False, "tag": ""}, self.L_("box", 0, 0, 0.45, w * 0.96, 0.12, 0.37, "franja_peligro"),
             self.L_("box", 0, 0, 0, w, 0.95, 0.36, "", True, invis=True)]
        return self.mueble(s, x, z, y, rot, cubierta)

    def bolsas(self, x, z, y, w=2.0, h=0.95, rot=0, cubierta=True):
        """Parapeto de bolsas de arena."""
        s = [self.L_("box", 0, 0, 0, w, h, 0.5, "", True, invis=True)]; nf = int(round(h / 0.16))
        for f in range(nf):
            n = int(round(w / 0.5))
            for k in range(n):
                xx = -w / 2 + (k + 0.5) * w / n + (0.12 if f % 2 else -0.06)
                if abs(xx) > w / 2 - 0.1: continue
                s.append(self.L_("sph", xx, self.rnd.uniform(-0.02, 0.02), f * 0.155 - 0.02, w / n * 1.12, 0.2, 0.5, "arpillera", rot=self.rnd.uniform(-6, 6)))
        return self.mueble(s, x, z, y, rot, cubierta)

    def tambores(self, x, z, y, n=3, modelo=None, solid=True):
        pos = [(0, 0), (0.66, 0.05), (0.3, 0.6), (-0.4, 0.55)][:n]
        for k, (dx, dz) in enumerate(pos):
            self.modelo(modelo or self.rnd.choice(["Barrel_01", "Barrel_02", "barrel_03"]), x + dx, z + dz, y, self.rnd.uniform(0, 360), solid=solid, col="cyl", cubierta=True)

    def tubo_luz(self, x, z, y, largo=1.2, eje="x", e=120.0, color=(0.92, 0.96, 1.0), rango=9.0, on=True, cano=True):
        """Luminaria de tubo bajo el techo (y = altura del tubo). Apagada queda gris."""
        w, d = (largo, 0.18) if eje == "x" else (0.18, largo)
        self.caja(x, z, y, w, 0.05, d, "metal_pintado", False, 0, "luminaria")
        w2, d2 = (largo - 0.08, 0.1) if eje == "x" else (0.1, largo - 0.08)
        self.caja(x, z, y - 0.03, w2, 0.03, d2, "panel_luz" if on else "panel_apagado", False, 0, "luminaria")
        if on: self.luz("panel", x, z, y - 0.06, e, list(color), rango, eje=eje, largo=largo)

    def aplique(self, x, z, y, rot=0, e=60.0, color=(1.0, 0.78, 0.5), rango=6.0):
        """Tortuga de pared (rejilla y vidrio): rot 0 mira al sur."""
        r = math.radians(rot); nx, nz = -math.sin(r), math.cos(r)
        self.caja(x + nx * 0.04, z + nz * 0.04, y, 0.3, 0.18, 0.08, "metal_negro", False, rot, "luminaria")
        self.P("sph", x + nx * 0.09, z + nz * 0.09, y + 0.03, 0.22, 0.12, 0.1, "farol_on", False, rot, "luminaria")
        self.luz("foco", x + nx * 0.35, z + nz * 0.35, y + 0.08, e, list(color), rango)

    def farola(self, x, z, y, alto=5.5, brazo=(1.0, 0.0), e=600.0, color=(1.0, 0.82, 0.58), rango=16.0):
        self.seg([x, y, z], [x, y + alto, z], 0.12, "acero_estructura", "estructura"); bx, bz = x + brazo[0], z + brazo[1]
        self.seg([x, y + alto - 0.05, z], [bx, y + alto + 0.15, bz], 0.07, "acero_estructura", "estructura")
        self.caja(bx, bz, y + alto + 0.05, 0.55, 0.12, 0.3, "metal_negro", False, 0 if abs(brazo[0]) > abs(brazo[1]) else 90, "luminaria")
        self.caja(bx, bz, y + alto + 0.03, 0.45, 0.03, 0.22, "farol_on", False, 0 if abs(brazo[0]) > abs(brazo[1]) else 90, "luminaria")
        self.luz("spot", bx, bz, y + alto, e, list(color), rango, a=[bx, y, bz], cono=140); self.bloque(x, z, y, 0.16, 2.2, 0.16, tag="columna")

    # -------------------------------------------------------------------------------------------- interiores por plano
    def planta(self, **kw): return Planta(self, **kw)

    # -------------------------------------------------------------------------------------------- juego
    def equipo(self, id, yaw, y, puntos):
        self.equipos[id] = {"yaw": yaw, "y": _r(y), "puntos": [[_r(a), _r(b)] for a, b in puntos]}

    def objetivo(self, id, nombre, x0, z0, x1, z1, y):
        """Zona de captura (conquista, colina)."""
        self.captura.append({"id": id, "n": nombre, "rect": [_r(x0), _r(z0), _r(x1), _r(z1)], "y": _r(y)})

    def bomba(self, id, x, z, y): self.bombas.append({"id": id, "c": [_r(x), _r(z)], "y": _r(y)})
    def aparicion(self, *pts):
        """Puntos de reaparición repartidos (todos contra todos, refuerzos): (x, z, y)."""
        self.reaparecer += [[_r(a), _r(b), _r(c)] for a, b, c in pts]
    def tamano(self, id, nombre, cierres, rect, max_jug, captura=None):
        """Variante chica del mapa: cierres = [(x, z, y, ancho, alto, 'h'|'v')] portones que se cierran; rect = lo que queda en juego."""
        self.tamanos[id] = {"n": nombre, "cierres": [{"c": [_r(a), _r(b)], "y": _r(c), "w": _r(w), "h": _r(h), "ori": o} for a, b, c, w, h, o in cierres],
                            "rect": [_r(v) for v in rect], "max": max_jug, "captura": captura or []}
    def foto(self, n, cam, mira, lente=20, **kw): self.fotos.append({"n": n, "cam": cam, "mira": mira, "lente": lente, **kw})
    def zona(self, id, rect, y0, y1, ppm, n=""): self.zonas_extra.append({"id": id, "rect": rect, "y0": y0, "y1": y1, "ppm": ppm, "n": n, "esc": True})

    # -------------------------------------------------------------------------------------------- zonas de horneado y salida
    def zonas(self, area_max=95.0):
        Z = []
        for k, a in enumerate(self.ambientes):
            x0, z0, x1, z1 = a["rect"]; w, d = x1 - x0, z1 - z0
            if a.get("partir"): nx, nz = a["partir"]
            else:
                nx = nz = 1
                while (w / nx) * (d / nz) > area_max or max(w / nx, d / nz) > 14.0:
                    if w / nx >= d / nz: nx += 1
                    else: nz += 1
            for i in range(nx):
                for j in range(nz):
                    Z.append({"id": "z%02d" % k + ("" if nx * nz == 1 else "_%d" % (i * nz + j + 1)),
                              "rect": [_r(x0 + w * i / nx), _r(z0 + d * j / nz), _r(x0 + w * (i + 1) / nx), _r(z0 + d * (j + 1) / nz)],
                              "y0": _r(a["y"] - 0.4), "y1": _r(a["y"] + a["alto"] - 0.4), "y": a["y"], "ppm": a.get("ppm", self.ppm), "n": a["n"]})
        return Z + self.zonas_extra

    def guardar(self, archivo="mapa.json"):
        for p in self.partes:                                   # comprobaciones baratas
            assert p["s"] == "seg" or p["s"] == "malla" or "c" in p
            if p["s"] == "malla": al_derecho(p)
        inicio = self.equipos["A"]["puntos"][0]
        S = {"id": self.id, "nombre": self.nombre, "rect": self.rect, "niveles": self.niveles, "alto_nivel": self.alto,
             "inicio": inicio, "inicio_y": self.equipos["A"]["y"], "equipos": self.equipos, "ambientes": self.ambientes, "zonas": self.zonas_fijas if getattr(self, "zonas_fijas", None) else self.zonas(),
             "pisos": self.pisos, "rampas": self.rampas, "partes": self.partes, "accesos": self.accesos, "luces": self.luces, "npc": [],
             "captura": self.captura, "bombas": self.bombas, "reaparecer": self.reaparecer, "tamanos": self.tamanos, "fotos": self.fotos, "caidas": self.caidas}
        S.update(self.extra)
        d = os.path.join(RAIZ, "assets", "mapas", self.id); os.makedirs(d, exist_ok=True)
        ruta = os.path.join(d, archivo)
        json.dump(S, open(ruta, "w"), separators=(",", ":"), ensure_ascii=False)
        print(f"{self.id}: {len(self.partes)} piezas ({sum(1 for p in self.partes if p.get('solid'))} sólidas) · {len(self.pisos)} pisos · {len(self.rampas)} rampas · "
              f"{len(self.ambientes)} ambientes · {len(S['zonas'])} zonas · {len(self.luces)} luces · {os.path.getsize(ruta) // 1024} KB")
        return S


def al_derecho(p):
    """Una malla cerrada con las caras mirando para adentro sale negra o invisible: se dan vuelta todas (volumen con signo < 0)."""
    from collections import Counter
    bordes = Counter(tuple(sorted((c[i], c[(i + 1) % len(c)]))) for c in p["f"] for i in range(len(c)))
    if any(n != 2 for n in bordes.values()): return False                     # abierta: no se sabe cuál es el lado de afuera
    v = p["v"]; o = v[0]; vol = 0.0
    for c in p["f"]:
        for i in range(1, len(c) - 1):
            a, b, d = ([v[k][j] - o[j] for j in range(3)] for k in (c[0], c[i], c[i + 1]))
            vol += a[0] * (b[1] * d[2] - b[2] * d[1]) - a[1] * (b[0] * d[2] - b[2] * d[0]) + a[2] * (b[0] * d[1] - b[1] * d[0])
    if vol < -1e-9: p["f"] = [c[::-1] for c in p["f"]]; return True
    return False


class Planta:
    """Interiores por habitaciones (rejilla de 0,5 m): las paredes salen solas de los bordes entre habitaciones distintas.
    rooms: (nombre, x0, z0, x1, z1, material_piso, estilo) en coordenadas del mundo. estilos: {id: material | (friso, alto_friso, pared)}.
    puerta(x, z, ancho, tipo) busca la pared más cercana a ese punto. abierto(a, b): sin pared entre dos habitaciones."""
    PASO = 0.5
    def __init__(self, mapa, y, h, rooms, estilos, ext, esp=0.16, esp_ext=0.26, cielo="cielorraso", losa=0.25, m_losa="hormigon", zocalo="zocalo", techo=True, m_techo="hormigon"):
        self.M, self.y, self.h, self.rooms, self.est, self.ext = mapa, y, h, rooms, estilos, ext
        self.esp, self.esp_ext, self.cielo, self.losa, self.m_losa, self.zocalo, self.techo, self.m_techo = esp, esp_ext, cielo, losa, m_losa, zocalo, techo, m_techo
        self.x0 = min(r[1] for r in rooms); self.z0 = min(r[2] for r in rooms); self.x1 = max(r[3] for r in rooms); self.z1 = max(r[4] for r in rooms)
        self.nx, self.nz = int(round((self.x1 - self.x0) / self.PASO)), int(round((self.z1 - self.z0) / self.PASO))
        self.g = [[-1] * self.nx for _ in range(self.nz)]
        for k, r in enumerate(rooms):
            for j in range(int(round((r[2] - self.z0) / self.PASO)), int(round((r[4] - self.z0) / self.PASO))):
                for i in range(int(round((r[1] - self.x0) / self.PASO)), int(round((r[3] - self.x0) / self.PASO))):
                    assert self.g[j][i] < 0, f"habitaciones encimadas: {r[0]} y {rooms[self.g[j][i]][0]}"
                    self.g[j][i] = k
        self.sin_pared = set(); self.hu = []; self.S = self._segmentos()

    def _id(self, n): return next(k for k, r in enumerate(self.rooms) if r[0] == n)
    def abierto(self, a, b=None):
        """Sin pared entre a y b (b None = hacia afuera)."""
        i = self._id(a); j = -1 if b is None else self._id(b); self.sin_pared.add((min(i, j), max(i, j)))

    def _segmentos(self):
        S = []; g = lambda i, j: self.g[j][i] if (0 <= i < self.nx and 0 <= j < self.nz) else -1
        for i in range(self.nx + 1):
            run = None
            for j in range(self.nz + 1):
                a, b = g(i - 1, j), g(i, j); key = (a, b) if (a != b and j < self.nz) else None
                if run and key != run[0]: S.append(["v", self.x0 + i * self.PASO, self.z0 + run[1] * self.PASO, self.z0 + j * self.PASO, run[0]]); run = None
                if key and not run: run = [key, j]
        for j in range(self.nz + 1):
            run = None
            for i in range(self.nx + 1):
                a, b = g(i, j - 1), g(i, j); key = (a, b) if (a != b and i < self.nx) else None
                if run and key != run[0]: S.append(["h", self.z0 + j * self.PASO, self.x0 + run[1] * self.PASO, self.x0 + i * self.PASO, run[0]]); run = None
                if key and not run: run = [key, i]
        return S

    def puerta(self, x, z, ancho=1.6, tipo="puerta", alto=2.3, antepecho=1.0):
        mejor, bd = None, 1e9
        for s in self.S:
            d = abs((x if s[0] == "v" else z) - s[1]); u = z if s[0] == "v" else x
            if s[2] - 0.01 <= u - ancho / 2 and u + ancho / 2 <= s[3] + 0.01 and d < bd: bd, mejor = d, s
        assert mejor is not None and bd < 0.6, f"{self.M.id}: no hay pared para la {tipo} en ({x}, {z})"
        self.hu.append((mejor, (z if mejor[0] == "v" else x, ancho, alto, tipo, antepecho)))

    def ventana(self, x, z, ancho=1.6, tipo="ventana", alto=2.1, antepecho=1.0): self.puerta(x, z, ancho, tipo, alto, antepecho)

    def armar(self, sin_piso=(), ambientes=True, alto_amb=None, sin_techo=()):
        M = self.M
        for s in self.S:
            ori, lin, a, b, (i, j) = s
            if (min(i, j), max(i, j)) in self.sin_pared: continue
            ext = i < 0 or j < 0; e = self.esp_ext if ext else self.esp
            m1 = self.ext if i < 0 else self.est[self.rooms[i][6]]; m2 = self.ext if j < 0 else self.est[self.rooms[j][6]]
            ext_ = e / 2 if ori == "h" else -0.0
            M.pared(ori, lin, a - (e / 2 if ori == "h" else 0), b + (e / 2 if ori == "h" else 0), self.y, self.h, m1, e, [h for (q, h) in self.hu if q is s], m2, self.zocalo)
        for r in self.rooms:
            n, x0, z0, x1, z1, mp = r[:6]
            if n not in sin_piso: M.piso(x0, z0, x1, z1, self.y, mp, n, self.losa, self.m_losa)
            if self.techo and n not in sin_techo: M.techo(x0, z0, x1, z1, self.y + self.h, getattr(M, "cielos", {}).get(n, self.cielo), 0.1, self.m_techo)
            if ambientes: M.ambiente(n, x0, z0, x1, z1, self.y, alto_amb or (self.h + 0.2))
