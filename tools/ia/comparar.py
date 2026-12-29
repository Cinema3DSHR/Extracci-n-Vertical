#!/usr/bin/env python3
"""Lee lo que anota tests/medir_ia.tscn. Con un archivo, la tabla; con dos, antes y después de cada escenario.
  python3 tools/ia/comparar.py antes.jsonl [después.jsonl]
Los milisegundos son de la máquina donde corrió: sólo se comparan dos tandas hechas en la misma y con la misma carga."""
import json, sys

def leer(f):
    r = {}
    for l in open(f, encoding="utf-8"):
        d = json.loads(l)
        r[d["clave"] + ("" if d["reloj"] else "|sin reloj")] = d
    return r

def fila(d):
    m = d.get("ia", {}).get("ms", {})
    t = m.get("total", {})
    c = d["cuadro_ms"]
    return [d["bots"], d.get("ia", {}).get("activos", "—"), t.get("p50", "—"), t.get("p95", "—"), t.get("max", "—"), c["p50"], c["p95"], c["max"], d["mem_mb"]]

COL = ["bots", "con cuerpo", "IA p50", "IA p95", "IA peor", "cuadro p50", "cuadro p95", "cuadro peor", "MB"]
a = leer(sys.argv[1])
b = leer(sys.argv[2]) if len(sys.argv) > 2 else {}
print("| escenario | " + " | ".join(COL) + " |\n|" + "---|" * (len(COL) + 1))
for k in a:
    if not b:
        print(f"| {k} | " + " | ".join(str(x) for x in fila(a[k])) + " |")
    elif k in b:
        print(f"| {k} | " + " | ".join(f"{x} → {y}" for x, y in zip(fila(a[k]), fila(b[k]))) + " |")
partes = ["ver", "oir", "decidir", "caminos", "grupo", "cuerpo", "lejos"]
print("\nMedia por cuadro de cada parte (ms) y cuentas por segundo\n\n| escenario | " + " | ".join(partes) + " | rayos de vista | rutas | ruidos |\n|" + "---|" * (len(partes) + 4))
for k in a:
    if "ia" not in a[k] or (b and k not in b):
        continue
    v = lambda d: [d["ia"]["ms"][p]["media"] for p in partes] + [d["ia"]["por_s"][q] for q in ("rayos_vista", "rutas", "ruidos")]
    x = v(a[k])
    print(f"| {k} | " + " | ".join(f"{p} → {q}" for p, q in zip(x, v(b[k]))) + " |" if b else f"| {k} | " + " | ".join(map(str, x)) + " |")
# Dos corridas nunca tienen a la misma gente cerca: juntando los cuadros en que había la misma cantidad se ve lo que cuesta cada uno, no cuántos vinieron
def igual(q):
    r = {}
    for d in q.values():
        for h, c in d.get("ia", {}).get("con", {}).items():
            r.setdefault(int(h), []).append((c["n"], c["p50"], c["p95"]))
    return {h: (sum(n for n, _, _ in l), *(round(sum(x[0] * x[j] for x in l) / sum(x[0] for x in l), 3) for j in (1, 2))) for h, l in r.items()}
x, y = igual(a), igual(b)
if x:
    print("\n| rivales con cuerpo | cuadros | IA p50 | IA p95 |\n|---|---|---|---|")
    for h in sorted(x):
        if not b:
            print(f"| {h} | " + " | ".join(map(str, x[h])) + " |")
        elif h in y:
            print(f"| {h} | " + " | ".join(f"{p} → {q}" for p, q in zip(x[h], y[h])) + f" ({(y[h][2] / x[h][2] - 1) * 100:+.0f} %) |")
for n, q in (("ANTES", a), ("DESPUÉS", b)):
    for k in q:
        if q[k].get("perdidas", {}).get("n"):
            print(f"\n{n} {k}: al perder a alguien de vista {json.dumps(q[k]['perdidas'], ensure_ascii=False)}")
