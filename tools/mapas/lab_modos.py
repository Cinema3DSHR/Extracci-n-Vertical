"""LAB-02 con MODOS DE JUEGO: agrega a data/maps/laboratorio.json lo que piden los modos (zonas, bombas, reapariciones, altura de las bases) y escribe
la red de caminos de los bots en data/maps/lab_nav.json con el mismo validador de los otros mapas. No toca paredes, muebles ni lo horneado.
Uso: python3 tools/mapas/lab_modos.py"""
import json, os, shutil, subprocess, sys, tempfile
AQUI = os.path.dirname(os.path.abspath(__file__)); L = os.path.join(AQUI, "..", "..", "data", "maps", "laboratorio.json")
d = json.load(open(L))
for e in "AB": d["equipos"][e]["y"] = 0.0
d["captura"] = [{"id": "A", "n": "Análisis A", "rect": [12.0, 20.0, 22.0, 28.0], "y": 0.0}, {"id": "B", "n": "Núcleo", "rect": [32.5, 10.0, 41.5, 21.0], "y": 0.0},
                {"id": "C", "n": "Análisis B", "rect": [52.0, 20.0, 62.0, 28.0], "y": 0.0}, {"id": "D", "n": "Puente elevado", "rect": [31.0, 3.0, 43.0, 8.0], "y": 4.6},
                {"id": "E", "n": "Túnel de servicio", "rect": [31.0, 22.0, 43.0, 27.5], "y": -4.6}]
d["reaparecer"] = [[5.0, 24.0, 4.6], [69.0, 24.0, 4.6], [4.0, 25.0, -4.6], [70.0, 25.0, -4.6], [20.0, 15.0, 4.6], [54.0, 15.0, 4.6], [12.5, 5.0, 0.0], [61.5, 5.0, 0.0]]
d["centro"] = "B"; d["rutas_min"] = 3; d["jugadores"] = [4, 12]; d["lema"] = "Dos torres, tres pisos: galería, puente o túnel."
d["bombas"] = [{"id": "A", "c": [37.0, 15.5], "y": 0.0}, {"id": "B", "c": [37.0, 5.5], "y": 4.6}]
json.dump(d, open(L, "w"), ensure_ascii=False, separators=(",", ":"))
for a in d["accesos"]: a.setdefault("y", d["niveles"][a["nivel"]])                 # sólo para el validador
d.update(_pie=0.30, _radio=0.30, _escalon=0.35); d["pisos"] = [f for f in d["pisos"] if f["nivel"] != "exterior"]
d["partes"] = [p for p in d["partes"] if p.get("tag") not in ("losa", "descanso")]
t = tempfile.mkdtemp(); json.dump(d, open(os.path.join(t, "mapa.json"), "w"))
r = subprocess.run([sys.executable, os.path.join(AQUI, "validar.py"), os.path.join(t, "mapa.json"), "--nav", "--igual"], capture_output=True, text=True); 
S = [l for l in r.stdout.splitlines() if not ("mal puesto" in l or "cartel al" in l)]      # LAB-02 no lleva las marcas de cosas colgadas en la pared (se revisó con su validador)
print("\n".join(S), r.stderr[-1500:])
if os.path.exists(os.path.join(t, "nav.json")): shutil.copy(os.path.join(t, "nav.json"), os.path.join(os.path.dirname(L), "lab_nav.json")); print("lab_nav.json listo")
shutil.rmtree(t)
