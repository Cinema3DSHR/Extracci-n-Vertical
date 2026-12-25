#!/usr/bin/env python3
"""Fotos de un mapa SIN hornear, con la geometría exacta que va al horno (Blender sólo arma la malla; no se renderiza nada) y luces de prueba en Godot.
   python3 tools/mapas/visor.py nf_oficinas <carpeta> ["x,y,z,xm,ym,zm" …]      sin puntos: las fotos del mapa y una por ambiente; con puntos: sólo ésos"""
import json, math, os, shutil, subprocess, sys
RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); PRE = os.path.join(RAIZ, "..", "Cinema3DSHR", "prerender", "mapas")
id_, out = sys.argv[1], os.path.abspath(sys.argv[2]); pts = [q for q in sys.argv[3:] if q != "--reusar"]; os.makedirs(out, exist_ok=True); tmp = os.path.join(out, "malla"); os.makedirs(tmp, exist_ok=True)
src = os.path.join(RAIZ, "assets/mapas", id_, "mapa.json"); dst = os.path.join(PRE, "datos", id_ + ".json")
if "--reusar" not in sys.argv:
    shutil.copy(src, dst)
    r = subprocess.run(["python3", "-c", "import sys; sys.argv=['r', '%s']; import recursos as r; r.textos(); r.dibujos()" % dst], cwd=PRE, capture_output=True, text=True); r.returncode and print(r.stdout[-800:], r.stderr[-1500:])
    r = subprocess.run(["blender", "-b", "--factory-startup", "-P", os.path.join(PRE, "hornear.py"), "--", dst, "malla", tmp], cwd=PRE, capture_output=True, text=True)
    print("\n".join(l for l in r.stdout.splitlines() if "LISTO" in l or "Error" in l or "rror:" in l or "  File" in l)[-1800:]); "LISTO malla" in r.stdout or sys.exit(r.stderr[-1500:])
d = json.load(open(os.path.join(tmp, id_ + ".json"))); M = json.load(open(src)); viejas = d["fotos"]
def entrada(k, a):
    """Lo que ve el que entra: parado en la puerta de la sala (la más lejana al fondo), mirando a la otra punta."""
    x0, z0, x1, z1 = a["rect"]; o = []
    for q in M["accesos"]:
        x, z = q["c"]
        if abs(q["y"] - a["y"]) > 0.1 or not (x0 - 0.1 <= x <= x1 + 0.1 and z0 - 0.1 <= z <= z1 + 0.1): continue
        nx, nz = (0, 1 if abs(z - z0) < 0.1 else -1) if q["ori"] == "h" else (1 if abs(x - x0) < 0.1 else -1, 0); p = (x + nx * 0.45, z + nz * 0.45); f = max(((c, e) for c in (x0 + 0.8, x1 - 0.8) for e in (z0 + 0.8, z1 - 0.8)), key=lambda c: math.hypot(c[0] - p[0], c[1] - p[1])); o.append((math.hypot(f[0] - p[0], f[1] - p[1]), p, f))
    _, p, f = max(o) if o else (0, (x0 + 0.5, z1 - 0.5), (x1 - 0.8, z0 + 0.8)); return {"n": "sala_%02d_%s" % (k, "".join(c if c.isalnum() else "_" for c in a["n"])), "cam": [p[0], a["y"] + 1.72, p[1]], "mira": [f[0], a["y"] + 0.85, f[1]]}
d["fotos"] = [] if pts else list(M["fotos"]) + [entrada(k, a) for k, a in enumerate(M["ambientes"])]
json.dump(d, open(os.path.join(tmp, id_ + ".json"), "w"))
r = subprocess.run(["xvfb-run", "-a", "-s", "-screen 0 1280x720x24", "godot", "--path", os.path.join(RAIZ, "tools/mapas/visor"), "--rendering-driver", "opengl3", "--", os.path.join(tmp, id_), out] + pts, capture_output=True, text=True, timeout=500)
print("\n".join(l for l in (r.stdout + r.stderr).splitlines() if "fotos" in l or "ERROR" in l or "at:" in l)[-1500:])
