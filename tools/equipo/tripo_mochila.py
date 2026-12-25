#!/usr/bin/env python3
"""Mochilas con Tripo3D (dueño 25/12/2026: «una mochila bien modeladita… si querés usar el tripo»). La clave la pone el entorno. Cada pedido queda en docs/tripo/ledger.jsonl.
Uso: tripo_mochila.py <carpeta> pedir <nombre> [nombre …]   ·   tripo_mochila.py <carpeta> bajar   (espera y baja los GLB)"""
import json, os, sys, time, urllib.request
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); API = "https://api.tripo3d.ai/v2/openapi/"
BASE = "realistic military backpack standing upright, front view, plain light grey heavy cordura nylon fabric, visible fabric folds and stitching, rows of MOLLE webbing, black plastic buckles and zipper pulls, game asset, no logo, no person, no stand"
P = {"asalto": "compact 3-day tactical assault pack, one big main compartment and two front pouches, side compression straps, grab handle on top, rounded silhouette, " + BASE,
     "expedicion": "large expedition rucksack, tall main sack with rolled top lid, two long side pouches, front stash pocket, wide compression straps, sleeping mat strapped at the bottom, " + BASE}
def api(ruta, cuerpo=None):
    r = urllib.request.Request(API + ruta, json.dumps(cuerpo).encode() if cuerpo else None, {"Content-Type": "application/json"})
    with urllib.request.urlopen(r, timeout=60) as h: return json.load(h)["data"]
if __name__ == "__main__":
    car, que = sys.argv[1:3]; os.makedirs(car, exist_ok=True); reg = os.path.join(car, "tareas.json"); T = json.load(open(reg)) if os.path.exists(reg) else {}
    if que == "pedir":
        for n in sys.argv[3:]:
            a = api("user/balance")["balance"]
            t = api("task", {"type": "text_to_model", "prompt": P[n], "negative_prompt": "person, mannequin, logo, text, camouflage, flat", "model_version": "v2.5-20250123", "face_limit": 9000, "texture": True, "pbr": True, "texture_quality": "detailed"})["task_id"]
            T[n] = t; json.dump(T, open(reg, "w")); time.sleep(3); b = api("user/balance"); g = a - b["balance"]
            open(os.path.join(RAIZ, "docs", "tripo", "ledger.jsonl"), "a").write(json.dumps({"ts": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "task": "text_to_model mochila " + n + " (v2.5, textura detallada, 9000 caras)", "task_id": t, "balance_before": a, "balance_after": b["balance"], "spent": g, "frozen": b.get("frozen")}, ensure_ascii=False) + "\n"); print(n, t, "saldo", a, "→", b)
    else:
        for n, t in T.items():
            for _ in range(24):
                d = api("task/" + t)
                if d["status"] in ("success", "failed", "banned", "cancelled"): break
                time.sleep(5)
            print(n, d["status"], d.get("progress"), list(d.get("output", {})))
            for k, u in d.get("output", {}).items():
                if isinstance(u, str) and u.startswith("http"): f = "%s/%s_%s.%s" % (car, n, k, u.split("?")[0].rsplit(".", 1)[-1]); urllib.request.urlretrieve(u, f); print("  ", f, os.path.getsize(f))
