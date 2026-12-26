"""Arma data/agarres_op.json con lo que resolvió resolver_operador.py:  python3 juntar_operador.py <op_*.json …>"""
import json, sys, os
R = os.path.dirname(os.path.abspath(__file__)) + "/../../data/agarres_op.json"; out = json.load(open(R)) if os.path.exists(R) else {}
for f in sys.argv[1:]:
    for c, v in json.load(open(f)).items():
        for id, a in v.items(): out.setdefault(c, {})[id] = {k: [round(x, 4 if k in "rl" else 3) for x in a[k]] for k in ("r", "rd", "rg", "l", "ld")}
s = json.dumps(out, separators=(",", ":"), sort_keys=True).replace("]},", "]},\n"); open(R, "w").write(s); print({c: len(v) for c, v in out.items()}, len(s) // 1024, "KB")
