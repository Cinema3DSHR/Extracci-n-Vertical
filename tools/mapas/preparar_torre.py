"""Pasa al juego lo que hornea Cinema3DSHR de la torre NIGHTFALL (Release mapas-<n>, un nf_<módulo>.tar por módulo): assets/mapas/nightfall/<módulo>/h/
  · <zona>.webp / <zona>_x.webp     atlas con la luz prendida (50 px/m) y apagada (25 px/m), comprimidos para la placa (ETC2)
  · <zona>_b.webp / <zona>_xb.webp  los mismos a 1/8: siempre en memoria, para que nada se vea negro mientras entra la alta
  · <zona>.bin                      gzip con Variant de Godot seguidos: vértices, UV y color por vértice (rojo = número de ambiente: su luz se apaga sola)
  · indice.json                     encabezados y «tonos»: qué color y cuánta luz hay en cada ambiente, prendido y apagado (tiñe personas, armas y puertas)
Uso: python3 tools/mapas/preparar_torre.py <carpeta con los nf_*.tar> [módulo …]     (sin módulos = todos; corren de a cuatro)
     python3 tools/mapas/preparar_torre.py --ciudad <carpeta con foto_nf_ciudad_*.webp y foto_nf_portada_*.webp>"""
import glob, gzip, json, os, shutil, struct, subprocess, sys, tempfile
import numpy as np
from PIL import Image
AQUI = os.path.dirname(os.path.abspath(__file__)); JUEGO = os.path.abspath(os.path.join(AQUI, "..", ".."))
RAIZ = os.path.join(JUEGO, "assets", "mapas", "nightfall")
_src = open(os.path.join(AQUI, "preparar.py")).read(); exec(_src[_src.index("IMP = "):_src.index("if sys.argv[1]")])          # plantilla .import e importar()
CURVA = 0.86                                                            # levanta apenas las sombras: noche, pero se ve
LUT = [round(255 * (k / 255) ** CURVA) for k in range(256)] * 3
LUTX = [round(255 * (k / 255) ** 0.80) for k in range(256)] * 3
def var(tipo, datos, k): return struct.pack("<II", tipo, len(datos) // k) + np.asarray(datos, "<f4").tobytes()       # 35 = Vector2 · 36 = Vector3 · 37 = Color

def cielo_parejo(im):
    """El cielo de la ciudad trae ocho reflejos de luz iguales y separados: cada fila del cielo queda como su valor del medio."""
    from PIL import ImageFilter
    a = np.asarray(im.convert("RGB")).astype(float); h, w = a.shape[:2]; suave = np.asarray(im.convert("RGB").filter(ImageFilter.GaussianBlur(w // 300))).astype(float)
    n = int(h * 0.42); q = np.percentile(suave[:n], 35, axis=1)[:, None, :]; q = np.array([np.convolve(np.pad(q[:, 0, c], 15, "edge"), np.ones(31) / 31, "valid") for c in range(3)]).T[:, None, :]
    exceso = np.clip(suave[:n].mean(2) - q.mean(2), 0, None); ventana = (a[:n].mean(2) - suave[:n].mean(2)) > 10
    k = np.where(ventana, 0.0, np.clip(exceso / 3.0, 0, 1))[:, :, None] * np.clip((n - np.arange(n)) / (n * 0.25), 0, 1)[:, None, None]; azul = (a[:n, :, 2] > a[:n, :, 0] * 1.08)[:, :, None]; a[:n] = np.where(azul, a[:n] * (1 - k) + np.minimum(a[:n], q) * k, a[:n])
    for i in range(8):                                                  # y el centro de cada reflejo (cada 45°)
        c = int((i + 0.49) * w / 8); z = a[:n, c - 45:c + 45]; y = int(z.mean((1, 2))[:int(h * 0.24)].argmax()); y0, y1 = max(y - 14, 0), y + 14; a[y0:y1, c - 45:c + 45] = np.minimum(a[y0:y1, c - 45:c + 45], q[y0:y1])
    return Image.fromarray(np.clip(a, 0, 255).astype("u1"))

def pie(im, a):
    """Levanta sólo lo oscuro (pasillo del hotel, club): por luminancia, para no lavar el color, y con la misma curva en todas las zonas, para que no se note dónde se juntan. 20 → 34, 40 → 54, 80 → 87, 120 → 123 con a = 15."""
    c = np.asarray(im.convert("RGB"), float); L = np.maximum((c * (0.30, 0.59, 0.11)).sum(2), 1.0); r = L / 30; return Image.fromarray(np.clip(c * ((L + a * r * np.exp(1 - r)) / L)[..., None], 0, 255).astype("u1"))

def modulo(mod, tar):
    sys.path.insert(0, AQUI); import coplanares, enterradas
    tmp = tempfile.mkdtemp(); subprocess.run(["tar", "-xf", tar, "-C", tmp], check=True)
    dst = os.path.join(RAIZ, mod, "h"); shutil.rmtree(dst, ignore_errors=True); os.makedirs(dst)
    Z, crudo = {}, {}
    for f in sorted(glob.glob(os.path.join(tmp, "*.json.gz"))):
        zid = os.path.basename(f)[:-8]; d = json.load(gzip.open(f))
        if d.get("vacia"): continue
        m = d["malla"]; crudo[zid] = d; Z[zid] = (np.array(m["v"], float).reshape(-1, 3), np.array(m["uv"], float).reshape(-1, 2), np.array(Image.open(os.path.join(tmp, zid + ".webp")).convert("RGB")))
    MAPA = json.load(open(os.path.join(JUEGO, "assets", "mapas", "nf_" + mod, "mapa.json"))); AMB = json.load(open(os.path.join(RAIZ, mod, "modulo.json")))["ambientes"]
    sanas, nh, m2, rep = coplanares.corregir(Z, [p for p in MAPA["partes"] if p["s"] == "box" and not p.get("invis")])
    R = np.array([a["rect"] for a in AMB], float); Y = np.array([a["y"] for a in AMB], float); TE = Y + np.array([a.get("alto", 3.0) for a in AMB], float); suma = np.zeros((len(AMB), 2, 4)); idx = {}; px = tri = ent = 0
    for zid, d in crudo.items():
        d.pop("malla"); d.pop("det", None); V = np.asarray(sanas[zid]).reshape(-1, 3, 3); UV = Z[zid][1].reshape(-1, 3, 2)
        a = Z[zid][2]; c = UV.mean(1); osc = a[np.clip((c[:, 1] * a.shape[0]).astype(int), 0, a.shape[0] - 1), np.clip((c[:, 0] * a.shape[1]).astype(int), 0, a.shape[1] - 1)].max(1) < 24      # enterrada en una pared y horneada en negro: afuera
        v_ = ~(enterradas.buscar(V, MAPA["partes"]) & osc); ent += int((~v_).sum()); V, UV = V[v_], UV[v_]
        if mod.startswith("auto_"): v_ = (V[:, :, 1].max(1) > 0.004) & (V[:, :, 1].min(1) > -0.03); V, UV = V[v_], UV[v_]      # el piso donde se horneó el auto no viaja con él
        h = (MAPA.get("salida") or {}).get("hoja")                                # la chapa que se levanta (salida.gd): sus caras, al final
        if h: k_ = ((V >= np.array(h[:3]) - 1e-3) & (V <= np.array(h[3:]) + 1e-3)).all((1, 2)); o_ = np.argsort(k_, kind="stable"); V, UV = V[o_], UV[o_]; d.pop("hoja", None); d.update({"hoja": int(k_.sum())} if k_.any() else {})
        n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); ar = np.linalg.norm(n, axis=1) / 2; n /= np.maximum(ar * 2, 1e-9)[:, None]
        q = V.mean(1) + n * 0.10; quien = np.zeros(len(V), int); mejor = np.full(len(V), 1e9)
        for i in range(len(AMB)):                                       # el ambiente que contiene el frente de la cara; si ninguno, el más cercano
            dx = np.maximum(np.maximum(R[i, 0] - q[:, 0], q[:, 0] - R[i, 2]), 0); dz = np.maximum(np.maximum(R[i, 1] - q[:, 2], q[:, 2] - R[i, 3]), 0)
            v = np.hypot(dx, dz) + (3.0 if AMB[i].get("ext") else 0.0) + np.maximum(Y[i] - 0.6 - q[:, 1], 0) * 2 + np.maximum(q[:, 1] - TE[i] - 0.65, 0) * 2; k = v < mejor - 1e-6; quien[k] = i; mejor[k] = v[k]
        col = np.zeros((len(V) * 3, 4)); col[:, 0] = np.repeat(quien, 3) / 255.0; col[:, 3] = 1.0
        partes = [var(36, V.reshape(-1), 3), var(35, UV.reshape(-1), 2), var(37, col.reshape(-1), 4)]; raw = b"".join(partes)
        open(os.path.join(dst, zid + ".bin"), "wb").write(gzip.compress(raw, 6, mtime=0)); d["bytes"] = len(raw); d["cortes"] = [len(p) for p in partes]; d["tri"] = len(V); tri += len(V)
        im = pie(Image.fromarray(Z[zid][2]).point(LUT), 15); px += im.width * im.height; o = os.path.join(dst, zid + ".webp"); im.save(o, "WEBP", quality=90, method=4); importar(o, 2)
        chica = lambda i, f, k: (i.resize((max(64, i.width // k), max(64, i.height // k)), Image.LANCZOS).save(f, "WEBP", quality=88, method=6), importar(f, 1)); chica(im, os.path.join(dst, zid + "_b.webp"), 8)
        fx = os.path.join(tmp, zid + "_x.webp"); caras = [im]
        if os.path.exists(fx):
            ix = pie(Image.open(fx).convert("RGB").point(LUTX), 7)
            b = np.asarray(im.resize(ix.size, Image.BOX), float).min(2); c = np.asarray(ix, float); ix = Image.fromarray((c * (1 - 0.62 * np.clip((b - 236) / 16, 0, 1))[..., None]).astype("u1"))        # el vidrio de la lámpara apagada no brilla
            px += ix.width * ix.height; o = os.path.join(dst, zid + "_x.webp"); ix.save(o, "WEBP", quality=88, method=4); importar(o, 2); chica(ix, os.path.join(dst, zid + "_xb.webp"), 4); caras.append(ix)
        util = (q[:, 1] - Y[quien] < 2.2) & (ar > 0.004)                           # la luz que le llega a una persona: piso, paredes y muebles hasta la cabeza
        for e, i_ in enumerate(caras):
            a = np.asarray(i_, float) / 255; c = UV.mean(1); y_ = np.clip((c[:, 1] * a.shape[0]).astype(int), 0, a.shape[0] - 1); x_ = np.clip((c[:, 0] * a.shape[1]).astype(int), 0, a.shape[1] - 1); C = a[y_, x_]
            for i in range(len(AMB)):
                k = util & (quien == i); suma[i, e, :3] += (C[k] * ar[k][:, None]).sum(0); suma[i, e, 3] += ar[k].sum()
                if len(caras) == 1: suma[i, 1, :3] += (C[k] * ar[k][:, None]).sum(0); suma[i, 1, 3] += ar[k].sum()
        idx[zid] = {k: v for k, v in d.items() if k != "zona"}
    tonos = {}
    for i in range(len(AMB)):
        if suma[i, 0, 3] <= 0: continue
        t = []
        for e in (0, 1):
            c = suma[i, e, :3] / max(suma[i, e, 3], 1e-6); l = c @ [0.3, 0.59, 0.11]; h = c / max(l, 1e-3); h = 1 + (h - 1) * 0.55; k = np.clip(l / 0.34, 0.55, 1.12) if e == 0 else np.clip(l / 0.34, 0.16, 0.8)
            t.append([round(float(x), 3) for x in np.clip(h * k, 0.05, 1.25)])
        tonos[str(i)] = t
    idx["tonos"] = tonos; json.dump(idx, open(os.path.join(dst, "indice.json"), "w"), separators=(",", ":"), ensure_ascii=False); shutil.rmtree(tmp)
    import alcance, reempaquetar; alcance.modulo(mod); reempaquetar.mapa("nightfall/" + mod)                    # y sin huecos: el subte bajó de 49 a 34 MB en la placa
    print("%-12s %2d zonas · %6d triángulos · %5.1f Mpx ≈ %4.1f MB en la placa · corregidos %.1f m² · %d caras enterradas afuera" % (mod, len(idx) - 1, tri, px / 1e6, px / 1e6 * 0.667, m2, ent), flush=True)

if __name__ == "__main__":
    if sys.argv[1] == "--ciudad":
        car = sys.argv[2]; o = os.path.join(RAIZ, "h"); os.makedirs(o, exist_ok=True)
        for n in ("baja", "alta"):
            f = glob.glob(os.path.join(car, "foto_nf_ciudad_%s*.webp" % n))
            if f: im = cielo_parejo(Image.open(f[0])); s = os.path.join(o, "ciudad_%s.webp" % n); im.save(s, "WEBP", quality=88, method=6); importar(s, 2); print("ciudad", n, im.size)
        json.dump({"torre": 1}, open(os.path.join(o, "indice.json"), "w")); dst = os.path.join(JUEGO, "systems", "ui", "fotos")
        for f in sorted(glob.glob(os.path.join(car, "foto_nf_portada_*.webp"))): shutil.copy(f, os.path.join(car, os.path.basename(f).replace("nf_portada", "nightfall")))
        sys.exit(0)
    if sys.argv[1] == "--uno": modulo(sys.argv[2], sys.argv[3]); sys.exit(0)
    car = sys.argv[1]; pide = sys.argv[2:]; T = [f for f in sorted(glob.glob(os.path.join(car, "nf_*.tar")), key=os.path.getsize, reverse=True) if os.path.basename(f)[3:-4] not in ("portada", "ciudad") and (not pide or os.path.basename(f)[3:-4] in pide)]
    vivos = []
    while T or vivos:
        while T and len(vivos) < 4: f = T.pop(0); vivos.append(subprocess.Popen([sys.executable, os.path.abspath(__file__), "--uno", os.path.basename(f)[3:-4], f]))
        vivos[0].wait(); mal = vivos[0].returncode; vivos.pop(0)
        if mal: sys.exit(mal)
