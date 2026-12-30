#!/usr/bin/env bash
# Rehace data/camara_cajas.json (tests/camara_cajas.gd) en tres partes a la vez.
set -euo pipefail
cd "$(dirname "$0")/../.."
t=$(mktemp -d)
for i in 0 1 2; do mkdir -p "$t/h$i"; HOME="$t/h$i" timeout 600 godot --headless --path . tests/camara_cajas.tscn -- "$t/p$i.json" $i 3 > "$t/l$i" 2>&1 & done; wait
grep -ah "^CAJAS\|SCRIPT ERROR" "$t"/l? | sort
python3 - "$t"/p?.json <<'P'
import json, sys
r = {}
for f in sys.argv[1:]:
    r.update(json.load(open(f)))
def vol(b): return (max(b[3]-b[0],12))*(max(b[4]-b[1],12))*(max(b[5]-b[2],12))
def junta(l, exceso=1.22, tope=6000):      # une cajas vecinas mientras la unión no agregue aire
    act = {i: tuple(b) for i, b in enumerate(l)}; C = 100
    def celdas(b):
        return [(x,y,z) for x in range((b[0]-10)//C,(b[3]+10)//C+1) for y in range((b[1]-10)//C,(b[4]+10)//C+1) for z in range((b[2]-10)//C,(b[5]+10)//C+1)]
    g = {}
    for i,b in act.items():
        for c in celdas(b): g.setdefault(c,set()).add(i)
    n = len(l); cola = sorted(act, key=lambda i: act[i])
    while cola:
        i = cola.pop()
        if i not in act: continue
        b = act[i]; mejor = None
        for j in {j for c in celdas(b) for j in g.get(c,())}:
            if j == i: continue
            o = act[j]
            if any(b[k]-o[k+3] > 10 or o[k]-b[k+3] > 10 for k in range(3)): continue
            u = tuple(min(b[k],o[k]) for k in range(3))+tuple(max(b[k+3],o[k+3]) for k in range(3))
            e = vol(u)/(vol(b)+vol(o)); aire = vol(u)-vol(b)-vol(o)
            if (e <= exceso or aire <= tope) and (mejor is None or e < mejor[0]): mejor = (e,j,u)
        if mejor:
            _,j,u = mejor
            for q in (i,j):
                for c in celdas(act[q]): g[c].discard(q)
                del act[q]
            act[n] = u
            for c in celdas(u): g.setdefault(c,set()).add(n)
            cola.append(n); n += 1
    return [list(b) for b in act.values() if max(b[k+3]-b[k] for k in range(3)) >= 24]        # una botella no frena a nadie
r = {k: junta(v) for k, v in sorted(r.items())}
open('data/camara_cajas.json', 'w').write(json.dumps(r, separators=(',', ':')))
print(len(r), 'módulos', sum(map(len, r.values())), 'cajas')
P
rm -r "$t"
