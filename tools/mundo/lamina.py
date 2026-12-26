#!/usr/bin/env python3
"""LÁMINA de MERIDIANO: el edificio desarmado por niveles, dibujado desde data/mundo.json (si cambia el plano, cambia la lámina).
Uso: python3 tools/mundo/lamina.py <salida.html>   (después se fotografía con Chromium)"""
import json, os, sys
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); D = json.load(open(os.path.join(RAIZ, "data", "mundo.json")))
COL = {"c": "#e0a13a", "o": "#d9647c", "t": "#8c98a5", "l": "#45b5a4", "v": "#9a7fd1", "a": "#5b93d6", "s": "#c65345", "x": "#4fa3c7", "n": "#5a6470", "e": "#6fa860"}
NOM = {"c": "Comercio", "o": "Ocio", "t": "Técnico y carga", "l": "Laboratorio y salud", "v": "Vivienda y hotel", "a": "Oficinas y banco", "s": "Seguridad", "x": "Subte", "n": "Escaleras y ascensores", "e": "Al aire libre"}
W, S, KX, KZ = 1500, 8.55, 0.866, 0.30
T1 = max(s["nivel"] for s in D["sectores"]) - 1; PT = 27                                   # último piso de la torre y cuánto sube cada uno en el dibujo
BASE = {-3: 2255, -1: 1895, 0: 1530, 1: 1165, 2: 800}
for n_ in range(3, T1 + 1): BASE[n_] = 800 - 8 - (n_ - 2) * PT
BASE[T1 + 1] = BASE[T1] - 60; ALTO_T = BASE[T1 + 1]
TIT = {-3: "EL SUBTE", -1: "SUBSUELO", 0: "PLANTA BAJA", 1: "1.er PISO", T1 + 1: "AZOTEA"}
def P(x, z, y0, h=0): return (W / 2 + (x - z + 4) * KX * S * 0.98, y0 + (x + z) * KZ * S - h)
def tono(c, k): r = [int(c[i:i + 2], 16) for i in (1, 3, 5)]; return "#%02x%02x%02x" % tuple(max(0, min(255, int(v * k))) for v in r)
def poli(l, f, extra=""): return '<polygon points="%s" fill="%s" %s/>' % (" ".join("%.1f,%.1f" % q for q in l), f, extra)
o = []
corto = {"ESTACIÓN MERIDIANO · EXPRESO 47": "ESTACIÓN · EXPRESO 47", "CÁMARAS FRÍAS Y DEPÓSITO": "CÁMARAS FRÍAS", "ESTACIONAMIENTO OESTE": "ESTACIONA-|MIENTO O.", "ESTACIONAMIENTO ESTE": "ESTACIONA-|MIENTO E.", "SALA DE MÁQUINAS": "SALA DE|MÁQUINAS", "SEGURIDAD Y ARMERÍA": "SEGURIDAD|Y ARMERÍA", "CENTRO DE DATOS": "CENTRO|DE DATOS",
         "GALERÍA CENTRAL OESTE": "GALERÍA|OESTE", "GALERÍA CENTRAL ESTE": "GALERÍA|ESTE", "BANCO MERIDIANO": "BANCO", "BOWLING Y JUEGOS": "BOWLING|Y JUEGOS", "CENTRO MÉDICO": "CENTRO|MÉDICO", "HALL DE LA TORRE": "HALL", "HIPER ELECTRÓNICA": "ELECTRÓNICA", "OFICINAS DEL BANCO": "OFICINAS|DEL BANCO", "PILETA Y SAUNA": "PILETA|Y SAUNA", "MUELLES DE CARGA": "MUELLES|DE CARGA", "PISO EN OBRA": "EN OBRA", "AZOTEA Y HELIPUERTO": "AZOTEA Y HELIPUERTO", "NÚCLEO": "", "DEPARTAMENTOS": "DEPTOS", "TERRAZA JARDÍN": "TERRAZA JARDÍN", "CÁMARAS": "CÁMARAS"}
sal = {}
for k, q in enumerate(D["salidas"]): sal.setdefault(q["sector"], []).append(k + 1)
for n in sorted(BASE):
    y0 = BASE[n]; l = [s for s in D["sectores"] if s["nivel"] == n or (s["pisos"] == 2 and s["nivel"] + 1 == n and s["id"] != "subte")]
    x0 = min(s["rect"][0] for s in l); z1 = max(s["rect"][1] + s["rect"][3] for s in l)
    for s in sorted(l, key=lambda s: s["rect"][0] + s["rect"][1]):
        x, z, w, d = s["rect"]; g = 0.5; a, b, c, e = x + g, z + g, x + w - g, z + d - g; h = 26 if s["tipo"] != "e" else 9; h = PT - 5 if 2 <= n <= T1 and s["tipo"] != "e" else h; f = COL[s["tipo"]]; hecho = s["estado"] == "hecho"
        o.append(poli([P(a, e, y0), P(c, e, y0), P(c, e, y0, h), P(a, e, y0, h)], tono(f, 0.52))); o.append(poli([P(c, b, y0), P(c, e, y0), P(c, e, y0, h), P(c, b, y0, h)], tono(f, 0.38)))
        o.append(poli([P(a, b, y0, h), P(c, b, y0, h), P(c, e, y0, h), P(a, e, y0, h)], tono(f, (0.80 if s["pisos"] == 1 or s["nivel"] == n else 0.66) * (0.86 if 2 <= n <= T1 and n % 2 else 1)), 'stroke="%s" stroke-width="1.5"' % tono(f, 1.25)))
        t = corto.get(s["nombre"], s["nombre"]); t = "BALCÓN|" + t.split("|")[-1] if s["pisos"] == 2 and s["nivel"] != n else t; cx, cy = P(x + w / 2, z + d / 2, y0, h); ls = [q for q in t.split("|") if q]
        if 2 <= n <= T1 and s["tipo"] != "e": ls = []
        for i, q in enumerate(ls): o.append('<text x="%.1f" y="%.1f" class="s">%s</text>' % (cx, cy + 8 + (i - (len(ls) - 1) / 2) * 24, q))
        if s["nivel"] == n:
            for i, k in enumerate(sal.get(s["id"], [])): px, py = P(x + w - 3.5, z + d / 2 - 3 + i * 5, y0, h); o.append('<circle cx="%.1f" cy="%.1f" r="17" fill="#f4f1e8"/><text x="%.1f" y="%.1f" class="k">%d</text>' % (px, py, px, py + 8, k))
    if n in TIT: o.append('<text x="1456" y="%d" class="n" text-anchor="end">%s</text>' % (y0 - (58 if n > 1 else 70), TIT[n]))
for (bn, p0, p1) in D["barrios"]:                                                            # las zonas de la torre, con su llave al costado
    ya, yb = P(30, -13, BASE[p1], PT - 5)[1], P(30, -13, BASE[p0], 0)[1]; x = P(30, -13, 0)[0] + 26
    o.append('<path d="M%.1f %.1f h12 V%.1f h-12" fill="none" stroke="#8b96a1" stroke-width="2.5"/><text x="%.1f" y="%.1f" class="b">%s</text><text x="%.1f" y="%.1f" class="bp">pisos %d a %d</text>' % (x, ya + 3, yb - 3, x + 28, (ya + yb) / 2 + 1, bn, x + 28, (ya + yb) / 2 + 27, p0, p1))
ley = "".join('<span><i style="background:%s"></i>%s</span>' % (COL[k], NOM[k]) for k in "cotlvasxne")
sa = "".join('<li><b>%d</b><div><strong>%s</strong><small>%s</small></div></li>' % (k + 1, q["n"], q["pide"]) for k, q in enumerate(D["salidas"]))
nu = [s for s in D["sectores"] if s["estado"] == "nuevo"]; D["sectores"] = [s for s in D["sectores"]]; m2 = sum(s["rect"][2] * s["rect"][3] * (s["pisos"] if s["id"] != "subte" else 1) for s in D["sectores"])
open(sys.argv[1], "w").write("""<!doctype html><meta charset=utf-8><style>*{box-sizing:border-box}body{margin:0;background:#141a20;color:#f0ece2;font-family:'DejaVu Sans',Arial,sans-serif;width:1500px}
header{padding:52px 44px 0}h1{font-size:86px;margin:0;letter-spacing:.06em;font-weight:800}header p{font-size:29px;line-height:1.42;color:#b9c1c8;margin:12px 0 0;max-width:1360px}
.s{font-size:21px;font-weight:700;fill:#fff;text-anchor:middle;paint-order:stroke;stroke:#10151a;stroke-width:4px;stroke-linejoin:round}.n{font-size:30px;font-weight:800;fill:#f0ece2}.b{font-size:26px;font-weight:800;fill:#f0ece2}.bp{font-size:21px;fill:#b9c1c8}.k{font-size:22px;font-weight:800;fill:#141a20;text-anchor:middle}
.ley{display:flex;flex-wrap:wrap;gap:14px 34px;padding:0 44px;font-size:24px;color:#d5dade}.ley i{display:inline-block;width:22px;height:22px;margin-right:10px;vertical-align:-3px;border-radius:3px}
h2{font-size:36px;margin:46px 44px 16px}ol{list-style:none;margin:0;padding:0 44px 56px;display:grid;grid-template-columns:1fr 1fr;gap:22px 40px}li{display:flex;gap:18px;align-items:flex-start}li b{flex:none;width:44px;height:44px;border-radius:50%%;background:#f4f1e8;color:#141a20;font-size:24px;display:grid;place-items:center}strong{font-size:27px;display:block}small{font-size:23px;color:#b9c1c8;line-height:1.35;display:block;margin-top:3px}</style>
<header><h1>MERIDIANO</h1><p>Un solo mapa: 30 pisos, %d sectores y %s m². Abajo, ancho, el centro comercial. Arriba, la torre de 25 pisos. Debajo de todo, el subte con el Expreso 47. Los sectores se cierran y también se juegan solos.</p></header>
<svg width="1500" height="%d" viewBox="0 %d 1500 %d">%s</svg><div class="ley">%s</div><h2>Seis maneras de escapar</h2><ol>%s</ol>""" % (len(D["sectores"]), format(m2, ",").replace(",", "."), 2518 - ALTO_T + 150, ALTO_T - 150, 2518 - ALTO_T + 150, "".join(o), ley, sa))
