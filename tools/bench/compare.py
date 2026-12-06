#!/usr/bin/env python3
"""Compara dos resultados del benchmark de EXTRACCIÓN VERTICAL.

Uso:
    python compare.py A.json B.json            (dos archivos)
    python compare.py carpeta_A carpeta_B      (varias repeticiones: se compara la MEDIANA por escenario)
Opciones:
    --p95 10 --dibujos 5 --memoria 5           umbrales de regresión en % (por defecto 10 / 5 / 5)
    --json salida.json                          además guarda el resultado en JSON

Códigos de salida: 0 sin regresiones · 1 hay regresión · 2 no comparable o error.

Reglas:
  * No se declara regresión si las condiciones de ejecución son distintas (dispositivo, GPU, escenario, cámara, tope de FPS,
    resolución 3D, semilla, arma del jugador, versión del benchmark) o si algún archivo no terminó («estado» distinto de «completo»).
  * Las métricas que no se pudieron medir (gpu_ms, PSS, temperatura…) se listan aparte: nunca se comparan como cero.
  * Sólo biblioteca estándar de Python 3.
"""
import argparse
import json
import statistics
import sys
from pathlib import Path


def load(path):
    p = Path(path)
    files = sorted(p.glob("*.json")) if p.is_dir() else [p]
    runs = []
    for f in files:
        if p.is_dir() and (f.name.startswith("sesion_") or f.name.startswith("_")):
            continue                      # en una carpeta se ignoran los resúmenes de sesión y los temporales
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
        except (OSError, ValueError) as e:
            print(f"aviso: no se pudo leer {f}: {e}", file=sys.stderr)
            continue
        if isinstance(d, dict) and "escenario" in d and "cuadro_ms" in d:
            d["_archivo"] = f.name
            runs.append(d)
    return runs


def get(d, path, default=None):
    cur = d
    for k in path.split("."):
        if not isinstance(cur, dict) or k not in cur:
            return default
        cur = cur[k]
    return cur


def num(v):
    return float(v) if isinstance(v, (int, float)) and not isinstance(v, bool) else None


# (clave, ruta, unidad, mayor_es_mejor, informativa)
METRICS = [
    ("FPS medio", "cuadro_ms.fps_medio", "fps", True),
    ("FPS 1 % low", "cuadro_ms.fps_1pct_low", "fps", True),
    ("FPS mínimo", "cuadro_ms.fps_min", "fps", True),
    ("Cuadro p50", "cuadro_ms.p50", "ms", False),
    ("Cuadro p95", "cuadro_ms.p95", "ms", False),
    ("Cuadro p99", "cuadro_ms.p99", "ms", False),
    ("Cuadro máximo", "cuadro_ms.max", "ms", False),
    ("Tirones > 50 ms", "tirones.mayores_50ms", "n", False),
    ("Tirones > 100 ms", "tirones.mayores_100ms", "n", False),
    ("CPU _process", "cpu_ms.proceso", "ms", False),
    ("CPU _physics_process", "cpu_ms.fisica", "ms", False),
    ("CPU IA (BotBrain)", "cpu_ms.ia", "ms", False),
    ("CPU render", "cpu_ms.render_cpu", "ms", False),
    ("GPU media", "gpu_ms.media", "ms", False),
    ("GPU p95", "gpu_ms.p95", "ms", False),
    ("Memoria estática final", "memoria_mib.estatica_final", "MiB", False),
    ("Memoria estática máx.", "memoria_mib.estatica_max", "MiB", False),
    ("Memoria texturas", "memoria_mib.textura", "MiB", False),
    ("Memoria búferes", "memoria_mib.buferes", "MiB", False),
    ("Memoria video (Godot)", "memoria_mib.video_godot", "MiB", False),
    ("Dibujos", "escena.dibujos", "n", False),
    ("Primitivas", "escena.primitivas", "n", False),
    ("Objetos", "escena.objetos", "n", False),
    ("Nodos", "escena.nodos", "n", False),
    ("Procesos activos", "escena.procesos_activos", "n", False),
    ("Enemigos activos", "escena.enemigos_activos", "n", None),
    ("Animaciones activas", "escena.animaciones_activas", "n", None),
]

COND = [
    ("escenario", "escenario"), ("mapa", "mapa"), ("modelo", "dispositivo.modelo"), ("GPU", "dispositivo.gpu"),
    ("render 3D", "dispositivo.render3d"), ("renderizador", "dispositivo.renderizador"), ("semilla", "semilla"),
    ("cámara (m)", "configuracion.camara_m"), ("tope de FPS", "configuracion.tope_fps_usado"), ("arma del jugador", "configuracion.arma_jugador"),
    ("calentamiento (s)", "calentamiento_s"), ("versión del benchmark", "version_benchmark"), ("rayos X", "configuracion.xray"),
]


def aggregate(runs):
    """Mediana de cada métrica numérica entre repeticiones; conserva el primer archivo como base de condiciones."""
    base = runs[0]
    agg = {"_base": base, "_n": len(runs), "_archivos": [r["_archivo"] for r in runs], "m": {}, "cv_p95": None}
    for name, path, unit, better in METRICS:
        vals = [num(get(r, path)) for r in runs]
        vals = [v for v in vals if v is not None]
        agg["m"][path] = statistics.median(vals) if vals else None
    p95 = [num(get(r, "cuadro_ms.p95")) for r in runs]
    p95 = [v for v in p95 if v is not None]
    if len(p95) >= 3 and statistics.mean(p95) > 0:
        agg["cv_p95"] = statistics.pstdev(p95) / statistics.mean(p95) * 100.0
    agg["no_disp"] = {}
    for k in ("gpu_ms", "memoria_mib.pss", "termico.temperatura_c", "termico.frecuencia_cpu_khz", "termico.frecuencia_gpu_khz", "cpu_ms.ia", "cpu_ms.render_cpu"):
        v = get(base, k)
        if isinstance(v, dict) and v.get("disponible") is False:
            agg["no_disp"][k] = v.get("motivo", v.get("fuente", "no disponible"))
    return agg


def conditions(a, b):
    why = []
    for label, path in COND:
        va, vb = get(a["_base"], path), get(b["_base"], path)
        if va is None and vb is None:
            continue
        if va in ("", None) or vb in ("", None):
            continue                      # dato ausente en un lado: no alcanza para descartar
        if va != vb:
            why.append(f"{label}: {va} ≠ {vb}")
    return why


def fmt(v, unit):
    if v is None:
        return "—"
    return f"{v:,.0f}".replace(",", ".") if unit == "n" else f"{v:.2f}"


def compare_group(ra, rb, thr, out):
    a, b = aggregate(ra), aggregate(rb)
    esc = a["_base"].get("escenario", "?")
    print(f"\n=== Escenario {esc} · {a['_base'].get('nombre', '')} ===")
    print(f"A: {a['_n']} archivo(s) · versión {a['_base'].get('version_juego', '?')} · commit {a['_base'].get('commit', '?')}")
    print(f"B: {b['_n']} archivo(s) · versión {b['_base'].get('version_juego', '?')} · commit {b['_base'].get('commit', '?')}")
    problems = []
    for lab, grp in (("A", ra), ("B", rb)):
        for r in grp:
            if r.get("estado") != "completo":
                problems.append(f"{lab}: {r['_archivo']} terminó con estado «{r.get('estado')}»")
    problems += conditions(a, b)
    if problems:
        print("NO COMPARABLE — no se declara ninguna regresión:")
        for p in problems:
            print("  · " + p)
        out.append({"escenario": esc, "comparable": False, "motivos": problems})
        return 2, a, b
    if a["cv_p95"] is not None or b["cv_p95"] is not None:
        print("Variación del p95 entre repeticiones (coeficiente de variación): A %s · B %s  (objetivo < 5 %%)" % (
            "—" if a["cv_p95"] is None else f"{a['cv_p95']:.1f} %", "—" if b["cv_p95"] is None else f"{b['cv_p95']:.1f} %"))
    print(f"{'Métrica':<26}{'A':>14}{'B':>14}{'Δ':>12}{'Δ %':>9}  Nota")
    flags = []
    rows = []
    for name, path, unit, better in METRICS:
        va, vb = a["m"][path], b["m"][path]
        if va is None or vb is None:
            continue
        d = vb - va
        pct = (d / va * 100.0) if va else None
        note = ""
        if path == "cuadro_ms.p95" and pct is not None and pct > thr["p95"]:
            note = "REGRESIÓN (p95 +%.1f %% > %.0f %%)" % (pct, thr["p95"])
        elif path == "escena.dibujos" and pct is not None and pct > thr["dibujos"]:
            note = "REGRESIÓN (dibujos +%.1f %% > %.0f %%)" % (pct, thr["dibujos"])
        elif path in ("memoria_mib.estatica_final", "memoria_mib.estatica_max") and pct is not None and pct > thr["memoria"]:
            note = "REGRESIÓN (memoria +%.1f %% > %.0f %%)" % (pct, thr["memoria"])
        elif better is None and abs(d) > 0:
            note = "cambió: revisar que las condiciones sean las mismas"
        elif better is not None and pct is not None and abs(pct) >= 3.0:
            note = "mejora" if ((d > 0) == bool(better)) else "empeora"
        if note.startswith("REGRESIÓN"):
            flags.append(note)
        rows.append({"metrica": name, "ruta": path, "A": va, "B": vb, "delta": d, "delta_pct": pct, "nota": note})
        print(f"{name:<26}{fmt(va, unit):>14}{fmt(vb, unit):>14}{('%+.2f' % d):>12}{('—' if pct is None else '%+.1f' % pct):>9}  {note}")
    unmeasured = sorted(set(list(a["no_disp"]) + list(b["no_disp"])))
    if unmeasured:
        print("No se pudieron medir (no se comparan):")
        for k in unmeasured:
            print(f"  · {k}: A={a['no_disp'].get(k, 'medido')} | B={b['no_disp'].get(k, 'medido')}")
    out.append({"escenario": esc, "comparable": True, "filas": rows, "regresiones": flags, "no_medido": unmeasured})
    return (1 if flags else 0), a, b


def main():
    ap = argparse.ArgumentParser(description="Compara dos resultados del benchmark.")
    ap.add_argument("A")
    ap.add_argument("B")
    ap.add_argument("--p95", type=float, default=10.0)
    ap.add_argument("--dibujos", type=float, default=5.0)
    ap.add_argument("--memoria", type=float, default=5.0)
    ap.add_argument("--json", default="")
    args = ap.parse_args()
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ra, rb = load(args.A), load(args.B)
    if not ra or not rb:
        print("No hay resultados válidos en %s o %s." % (args.A, args.B))
        return 2
    thr = {"p95": args.p95, "dibujos": args.dibujos, "memoria": args.memoria}
    ga, gb = {}, {}
    for r in ra:
        ga.setdefault(r["escenario"], []).append(r)
    for r in rb:
        gb.setdefault(r["escenario"], []).append(r)
    ids = sorted(set(ga) & set(gb))
    if not ids:
        print("Los dos lados no tienen ningún escenario en común: A=%s · B=%s" % (sorted(ga), sorted(gb)))
        return 2
    for only in sorted(set(ga) ^ set(gb)):
        print(f"aviso: el escenario {only} está sólo de un lado: no se compara")
    out, worst = [], 0
    for sid in ids:
        code, _, _ = compare_group(ga[sid], gb[sid], thr, out)
        worst = max(worst, code) if code != 2 else max(worst, 2)
    if args.json:
        Path(args.json).write_text(json.dumps(out, indent=2, ensure_ascii=False), encoding="utf-8")
    print("\nResultado: " + {0: "sin regresiones", 1: "HAY REGRESIÓN (ver filas marcadas)", 2: "no comparable o error"}[worst])
    return worst


if __name__ == "__main__":
    sys.exit(main())
