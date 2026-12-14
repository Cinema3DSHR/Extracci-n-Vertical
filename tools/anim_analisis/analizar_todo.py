#!/usr/bin/env python3
"""Mide sobre el esqueleto TODOS los clips candidatos de mixamo-respaldo (locomoción, armas, caídas/muertes, heridos) y deja
datos/analisis_clips.json (métricas + descripción del índice). Uso: python3 analizar_todo.py [MIXAMO_DIR] [procesos]"""
import json, re, subprocess, sys, os, tempfile, collections
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
MIX = sys.argv[1] if len(sys.argv) > 1 else "/home/user/mixamo-respaldo"
NP = int(sys.argv[2]) if len(sys.argv) > 2 else 3
idx = json.load(open(f"{MIX}/indice.json"))
kw = re.compile(r'walk|sneak|crouch|strafe|creep|crawl|limp|injur|wound|hurt|stagger|cover|kneel|prone|tactic|cautious|dying|death|die|fall|knock|shot|react|run|jog|sprint|rifle|pistol|aim|stealth|drag|step', re.I)
skip = ('baile', 'magia_fantasia', 'deportes_futbol', 'deportes_otros', 'combate_pelea', 'sentado_manejar', 'animales_perro', 'zombie_criaturas')
sel = [x for x in idx if x['categoria'] in ('caminar_correr', 'armas_shooter', 'caidas_muertes') or (kw.search(x['nombre']) and x['categoria'] not in skip)]
best = {}
for x in sel:
    base = x['ruta'].rsplit('/', 1)[1].lower().replace('_inplace', '')
    cur = best.get(base)
    # preferir el clip con desplazamiento real (no inplace): da la dirección de marcha de la raíz
    if cur is None or (cur.get('inplace') and not x.get('inplace')):
        best[base] = x
rows = list(best.values())
print(len(rows), "clips")
chunks = [rows[i::NP] for i in range(NP)]
def run(i):
    lst = f"/tmp/an_lista_{i}.txt"; out = f"/tmp/an_out_{i}.json"
    open(lst, "w").write("\n".join(x['ruta'] for x in chunks[i]))
    if os.path.exists(out + ".map"): os.remove(out + ".map")
    subprocess.run([f"{HERE}/analizar.sh", lst, out, MIX], check=False)
    return out
with ThreadPoolExecutor(NP) as ex:
    outs = list(ex.map(run, range(NP)))
res = []
for i, out in enumerate(outs):
    m = {}
    for l in open(out + ".map"):
        n, p = l.strip().split("|", 1); m[n.split("__", 1)[0]] = p
    byrow = {x['ruta']: x for x in chunks[i]}
    for r in json.load(open(out)):
        p = m[r['ruta'].split("__", 1)[0]]
        x = byrow[p]
        r.update({"ruta": p, "descripcion": x.get('descripcion'), "desc_en": x.get('descripcion_en'), "categoria": x['categoria'], "inplace": x.get('inplace')})
        res.append(r)
os.makedirs(f"{HERE}/datos", exist_ok=True)
json.dump(res, open(f"{HERE}/datos/analisis_clips.json", "w"), ensure_ascii=False, separators=(",", ":"))
print("guardados", len(res))
