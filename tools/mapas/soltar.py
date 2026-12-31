"""PUBLICA UN MAPA SUELTO (docs/MAPAS_SUELTOS.md): arma su paquete, lo deja en mapas_sueltos/ y lo anota en mapas_sueltos/lista.json. Con eso subido a main, el juego lo
muestra solo al abrirse, con su botón para bajarlo: ni código nuevo, ni APK, ni esperar a GitHub Actions.
  python3 tools/mapas/soltar.py s_<nombre>            (antes: --import, y ficha.py escribir)
  python3 tools/mapas/soltar.py s_<nombre> --sacar    lo quita de la lista (y el juego lo borra del teléfono)"""
import base64, hashlib, json, os, subprocess, sys
from plano import plano
R = os.path.abspath(os.path.join(os.path.dirname(__file__), "../..")); S = os.path.join(R, "mapas_sueltos"); LISTA = os.path.join(S, "lista.json")
BASE = os.environ.get("BASE", "https://raw.githubusercontent.com/webmaletin-art/Extracci-n-Vertical/main/mapas_sueltos")
i = sys.argv[1]; assert i.startswith("s_") and i.isidentifier(), "el nombre empieza con s_ (y sólo letras, números y _)"
os.makedirs(S, exist_ok=True); L = json.load(open(LISTA)) if os.path.exists(LISTA) else {}
ms = [m for m in L.get("mapas", []) if m["id"] != i]; antes = next((m for m in L.get("mapas", []) if m["id"] == i), None)
if "--sacar" not in sys.argv:
    M = os.path.join(R, "assets", "mapas", i); d = json.load(open(f"{M}/mapa.json")); f = json.load(open(f"{M}/ficha.json")); tmp = f"{S}/{i}.pck"
    assert any(q["estado"] == "APROBADA" for q in f["modos"].values()), "ningún modo aprobado: tools/mapas/ficha.py"
    q = subprocess.run(["godot", "--headless", "--path", R, "-s", "tools/mapas/empaquetar.gd", "--", i, tmp], capture_output=True, text=True)
    assert "EMPAQUETADO" in q.stdout and "ERROR" not in q.stdout + q.stderr, q.stdout + q.stderr
    z = json.loads(subprocess.run([sys.executable, os.path.join(R, "tools/comprimir_pck.py"), tmp], capture_output=True, text=True, check=True).stdout); os.replace(tmp + "z", tmp)      # viaja comprimido, como MERIDIANO
    sha = z["pckz"]["sha256"]; v = sha[:12]; n = f"{i}-{v}.pckz"            # el nombre lleva la versión: nunca se mezcla una lista nueva con un paquete viejo
    os.replace(tmp, f"{S}/{n}"); t = os.path.getsize(f"{S}/{n}"); assert t < 95e6, "más de 95 MB: GitHub no lo acepta en la carpeta"
    menu = {"nombre": d["nombre"], "lema": d["lema"], "lugar": d["lugar"], "patron": d["patron"], "modo": d.get("modo", "duelo"), "grupo": d.get("grupo", "extra"), "jugadores": d["jugadores"], "fotos": ["portada"],
            "plano": plano(d), "ambientes": len(d["ambientes"]), "niveles": len(d["niveles"]), "bombas": len(d["bombas"]), "zonas": len(d["captura"])}
    ms.append({"id": i, "motor": d.get("motor", 1), "version": v, "url": f"{BASE}/{n}", "sha256": sha, "size": t, "abierto": z["pck"], "desc": d["nombre"].lower(), "ficha": f, "menu": menu,
               "tapa": base64.b64encode(open(f"{M}/portada_chica.webp", "rb").read()).decode()})
    print(f"{n} · {t / 1e6:.2f} MB")
if antes and not any(m["url"] == antes["url"] for m in ms):
    v = os.path.join(S, os.path.basename(antes["url"])); os.path.exists(v) and os.remove(v)
json.dump({"_doc": "Mapas sueltos que el juego lee al abrirse. La escribe tools/mapas/soltar.py: no editar a mano.", "mapas": ms}, open(LISTA, "w"), ensure_ascii=False, separators=(",", ":"))
print("lista:", ", ".join(m["id"] for m in ms) or "vacía", "·", os.path.getsize(LISTA) // 1024, "KB")
