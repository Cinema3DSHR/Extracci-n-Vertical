#!/usr/bin/env python3
"""Las FORMACIONES del TREN DE CARGA: 5 órdenes distintos de vagones por cada largo (4 a 8, y 10 para CONFLICTO). Cada una se arma, se valida (0 fallas o no sale), se le hace su navegación y queda sólo
lo que usa el juego: assets/mapas/tren_carga/juego_<n><letra>.json y nav_<n><letra>.json (cada mapa entero pesa 3 MB: no se guarda, se rehace con esto; mapa.json = la primera de 8, sin piezas, para
el menú y las fichas). El juego sortea una al empezar (mapa_horneado._sortear).  Uso: python3 tools/mapas/tren_carga_formaciones.py [4 5 …]"""
import json, os, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
AQUI = os.path.dirname(os.path.abspath(__file__)); RAIZ = os.path.join(AQUI, "../.."); D = os.path.join(RAIZ, "assets/mapas/tren_carga")
if __name__ == "__main__":
    if "uno" in sys.argv:                                              # uno <n> <letra> <carpeta>: un proceso por formación
        import importlib.util as U, kit, tren_carga as T
        e = U.spec_from_file_location("letras", AQUI + "/materiales.py"); MT = U.module_from_spec(e); e.loader.exec_module(MT)      # hay otro «materiales» (el de Blender) en el camino
        n, l, kit.RAIZ = int(sys.argv[2]), sys.argv[3], sys.argv[4]; o = T.ordenes(n)["abcde".index(l)]; M = T.armar(o); T.al_juego(M, o); f = "mapa_%d%s.json" % (n, l); M.guardar(f); c = kit.RAIZ + "/assets/mapas/tren_carga/"
        r = subprocess.run([sys.executable, AQUI + "/validar.py", c + f, "--nav"], capture_output=True, text=True).stdout.strip(); ok = r.splitlines()[-1].strip().startswith("0 fallas")
        print(n, l, " · ".join(o), "|", r.splitlines()[-1].strip(), flush=True)
        if not ok: print("\n".join(x for x in r.splitlines() if "FALLA" in x or "·" in x)[-1500:]); sys.exit(1)
        d = json.load(open(c + f)); d["materiales"] = MT.tabla(d, "tren", MT.sol); d["orden"] = o; d["partes"] = [p for p in d["partes"] if p.get("solid") or str(p["m"]).startswith("vidrio")]; d.pop("luces", None)
        json.dump(d, open(D + "/juego_%d%s.json" % (n, l), "w"), ensure_ascii=False, separators=(",", ":")); shutil.copy(c + f.replace("mapa", "nav"), D)
        if (n, l) == (8, "a"): json.dump(d, open(D + "/mapa.json", "w"), ensure_ascii=False, separators=(",", ":"))
    else:
        ns = [int(a) for a in sys.argv[1:]] or [4, 5, 6, 7, 8, 10]; tmp = tempfile.mkdtemp()
        def uno(q): return subprocess.run([sys.executable, __file__, "uno", str(q[0]), q[1], tmp], capture_output=True, text=True)
        mal = 0
        with ThreadPoolExecutor(4) as E:
            for r in E.map(uno, [(n, l) for n in ns for l in "abcde"]): print(r.stdout.strip() or r.stderr[-800:], flush=True); mal += r.returncode != 0
        shutil.rmtree(tmp); print("formaciones con problemas:", mal); sys.exit(mal > 0)
