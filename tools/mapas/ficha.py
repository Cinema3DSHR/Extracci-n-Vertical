"""FICHAS de los mapas de partidas rápidas (docs/REGLAMENTO_MAPAS.md): mide el mapa, juega las partidas, decide con UMBRALES y escribe data/fichas.json.
Un modo entra en un mapa porque las medidas lo dicen, no porque alguien lo escribió. Sirve igual para un mapa nuevo.

  python3 tools/mapas/ficha.py medir <carpeta> <mapa…>       mide el terreno y juega lo que falte (se puede cortar y seguir). Largo: unos 7 s por partida
  python3 tools/mapas/ficha.py juntar <carpeta> [versión]    resume lo de esa carpeta en docs/mapas/mediciones.json (pisa sólo lo que se volvió a medir). Con versión, sólo las
                                                             partidas jugadas con ese código (medir la anota sola): nunca se mezclan dos versiones en una cuenta
  python3 tools/mapas/ficha.py escribir                      decide y escribe data/fichas.json y las tablas de docs/MAPAS_Y_MODOS.md

Las partidas se juegan con tests/medir_partidas («cuentas»: todos iguales, sin cuerpos) y el terreno con tests/medir_mapa. Todo en la computadora: nada de esto
mide cuadros por segundo ni reemplaza jugar en el teléfono."""
import collections, glob, json, math, os, subprocess, sys

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
MED = f"{RAIZ}/docs/mapas/mediciones.json"

# ------------------------------------------------------------------------------------------------ LOS UMBRALES, todos acá
UMBRALES = {
    "partidas": 3,              # simuladas por combinación, como mínimo (para hablar de lados hacen falta muchas más: ver "lado")
    "lado": 0.60,               # partidas que gana una misma base (se rechaza sólo si ni con el margen de error baja de ahí)
    "r15": 0.08,                # muere antes de los 5 s de haber vuelto, sobre todas las vueltas
    "ven": 0.03,                # vuelve a la vista de un rival (línea de tiro hasta 60 m)
    "cerca_pudiendo": 0.005,    # vuelve a menos de 10 m de un rival habiendo otro lugar bueno
    "inicio_ven": 0.0,          # arranca con un rival a la vista
    "inmunes": 0.0,             # sigue invulnerable pasados los 2 s
    "vuelta": 20.0,             # s (mediana) desde que vuelve hasta que se cruza con alguien
    "vuelta90": 45.0,           # s que no pasa ni el 10 % peor
    "primero": 25.0,            # s hasta el primer encuentro de la partida
    "trabados": 0.34,           # bots trabados por partida
    "rutas": 2,                 # caminos distintos entre las bases
    "bases_se_ven": 0,          # pares de puntos de arranque con línea de tiro
    "zonas": {"conquista": 3, "colina": 3, "cuartel": 3},
    "accesos": 2,               # entradas a cada objetivo
    "peleada": 0.10,            # tiempo con alguna zona peleada: uno adentro y un rival a menos de 6 m
    "conquista_s": 240.0,       # s que dura la conquista con los valores de fábrica
    "sitios_m": 12.0,           # m entre los dos sitios de la bomba
    "plantadas": 0.10,          # rondas en que la bomba se llega a plantar
    "ataque": (0.40, 0.60),     # rondas que gana el que ataca (se rechaza si ni con el margen de error entra)
    "ronda_s": {"bomba": 20.0, "rondas": 15.0, "duelo1": 7.0, "duelo2": 9.0},      # s que dura la ronda del medio
    "ronda_corta": 0.20,        # rondas de menos de 10 s (en los duelos no se mira)
    "franco_rutas": 3,          # combate de francotiradores: caminos para rodear al que tiene la línea
    "lineas_35": 0.10,          # combate de francotiradores: parte de las líneas de tiro que pasan de 35 m
}
EQUIPOS = ["duelo", "baja", "conquista", "colina", "cuartel", "vagones", "bomba", "rondas", "maletin", "duelo1", "duelo2", "franco", "toma", "conflicto"]
SOLOS = ["todos", "armas", "caza"]
RONDAS = ["bomba", "rondas", "duelo1", "duelo2"]
VUELVEN = [m for m in EQUIPOS + SOLOS if m not in RONDAS]
CUPO = {"duelo1": [1], "duelo2": [2]}
ZONAS = ["conquista", "colina", "cuartel", "vagones"]

# lo que no sale de una medida (número de ficha, tema, rasgos) y lo raro de cada uno está en docs/mapas/descripciones.json: acá no hay nombres de mapas
MAPAS = {k: v for k, v in json.load(open(f"{RAIZ}/docs/mapas/descripciones.json")).items() if k != "_doc"}
VARIANTES = {k: v["variantes"] for k, v in MAPAS.items() if v.get("variantes")}
FILA = lambda m: bool(MAPAS.get(m, {}).get("en_fila"))
NOMBRE = lambda tam, v: (tam.upper() if tam else (f"{v[1:]} VAGONES" if v else "GRANDE"))


# ------------------------------------------------------------------------------------------------ cuentas
def margen(k, n):
    """Proporción con su margen de error del 95 % (Wilson): (p, desde, hasta)."""
    if n == 0: return 0.0, 0.0, 1.0
    p, z = k / n, 1.96; d = 1 + z * z / n; c = (p + z * z / (2 * n)) / d; e = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return p, max(c - e, 0.0), min(c + e, 1.0)


def mapa_json(m, var=""):
    return json.load(open(f"{RAIZ}/" + MAPAS.get(m, {}).get("json", f"assets/mapas/{m}/mapa{var}.json")))


def tamanos(m):
    """[(tam, variante, por equipo como mucho)] de ese mapa."""
    d = mapa_json(m); tope = int(d.get("jugadores", [4, 12])[1]) // 2
    r = [("", v, tope) for v in VARIANTES.get(m, [""])]
    return r + [(t, "", int(x["max"]) // 2) for t, x in d.get("tamanos", {}).items()]


def modos():
    return json.load(open(f"{RAIZ}/data/modos.json"))


VERSION = os.environ.get("CODIGO") or subprocess.run(["git", "-C", RAIZ, "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()


def godot(escena, *args):
    r = subprocess.run(["godot", "--headless", "--path", RAIZ, "--fixed-fps", "10", escena, "--", *args], capture_output=True, text=True, env=dict(os.environ, CODIGO=VERSION))
    if "SCRIPT ERROR" in r.stdout + r.stderr: print((r.stdout + r.stderr)[:2000])


def leer(f):
    return [json.loads(l) for l in open(f) if l.strip()] if os.path.exists(f) else []


def clave(m):
    return MAPAS.get(m, {}).get("clave", m)


# ------------------------------------------------------------------------------------------------ medir
def medir(carpeta, mapas):
    os.makedirs(carpeta, exist_ok=True)
    M = modos()["modos"]
    for m in mapas or list(MAPAS):
        for tam, var, tope in tamanos(m):
            k = [clave(m), tam or "-", var or "-"]; f = f"{carpeta}/terreno.jsonl"
            if not any(r["clave"] == "|".join(k) for r in leer(f)): godot("tests/medir_mapa.tscn", f, ":".join(k))
            t = [r for r in leer(f) if r["clave"] == "|".join(k)][-1]
            for modo in EQUIPOS + SOLOS:
                if modo not in M or no_va(modo, m, dict(t, tam=tam, var=var)) or modo not in os.environ.get("SOLO", modo).split(","): continue      # SOLO=duelo,baja: para repartir en varias corridas
                desde = 2 if t["m2"] < 600 else (3 if modo == "toma" else 4)
                ns = [n for n in CUPO.get(modo, list(range(desde, tope + 1))) if n <= tope]
                godot("tests/medir_partidas.tscn", *k, modo, ",".join(map(str, ns)), "700", f"{carpeta}/partidas.jsonl", "cuentas", ",".join(str(i + 1) for i in range(UMBRALES["partidas"])))
                print("medido", *k, modo, ns, flush=True)


def juntar(carpeta, version=""):
    """De las partidas (una línea cada una, larga) a una fila por mapa × tamaño × modo × cantidad."""
    d = json.load(open(MED)) if os.path.exists(MED) else {"terreno": {}, "partidas": {}}
    for f in sorted(glob.glob(f"{carpeta}/*.jsonl")):
        for r in leer(f):
            if "m2" in r: d["terreno"][r["clave"]] = {k: v for k, v in r.items() if k not in ("clave", "mapa", "tam", "var")}
    g = {}
    for f in sorted(glob.glob(f"{carpeta}/*.jsonl")):
        for r in leer(f):
            if r.get("quien") == "cuentas" and version in ("", r.get("codigo")): g[r["clave"]] = r
    h = collections.defaultdict(list)
    for k, r in g.items(): h["|".join(k.split("|")[:5])].append(r)
    if version: d["version"] = version; d["partidas"] = {}
    for k, v in h.items(): d["partidas"][k] = resumir(v)
    d = {"_doc": "Lo medido por tools/mapas/ficha.py en la computadora (bots contra bots, todos iguales). No editar a mano.", "version": d.get("version", ""), "terreno": dict(sorted(d["terreno"].items())), "partidas": dict(sorted(d["partidas"].items()))}
    os.makedirs(os.path.dirname(MED), exist_ok=True)
    fila = lambda q: ",\n".join(f"  {json.dumps(k, ensure_ascii=False)}: {json.dumps(x, ensure_ascii=False, separators=(',', ':'))}" for k, x in q.items())
    open(MED, "w").write('{\n "_doc": %s,\n "version": "%s",\n "terreno": {\n%s\n },\n "partidas": {\n%s\n }\n}\n' % (json.dumps(d["_doc"], ensure_ascii=False), d["version"], fila(d["terreno"]), fila(d["partidas"])))
    print(len(d["terreno"]), "terrenos ·", len(d["partidas"]), "combinaciones ·", sum(x["partidas"] for x in d["partidas"].values()), "partidas")


def resumir(v):
    S = lambda f: sum(f(r) for r in v); n = len(v); med = lambda l: sorted(l)[len(l) // 2] if l else -1
    q = {"partidas": n, "seg": round(S(lambda r: r["seg"]) / n), "terminan": S(lambda r: int(r["fin"])), "gana_a": S(lambda r: int(r["gano"] == (2 if r.get("base1") == "B" else 1))), "gana_b": S(lambda r: int(r["gano"] == (1 if r.get("base1") == "B" else 2))),
         "bajas_min_j": round(S(lambda r: r["bpmj"]) / n, 2), "primero": round(med([max(r["primer"], 0) for r in v]), 1), "vuelta": round(med([r["vuelta"] for r in v]), 1), "vuelta90": round(med([r["vuelta90"] for r in v]), 1),
         "vueltas": S(lambda r: r["apariciones"]), "r15": S(lambda r: r["r15"]), "ven": S(lambda r: r["lo_ven"]), "cerca": S(lambda r: r.get("extra", {}).get("cerca", 0)), "cerca_pudiendo": S(lambda r: r.get("extra", {}).get("cerca_pudiendo", 0)),
         "inicio_ven": S(lambda r: r["ini_ven"]), "inmunes": S(lambda r: r["inmunes"]), "trabados": S(lambda r: len(r["trabados"])), "pisado": round(S(lambda r: r["pisados"] / r["sectores"]) / n, 2)}
    viva = S(lambda r: r["pz"]["viva"])
    if v[0]["modo"] in ZONAS and viva > 5:
        q |= {"peleada": round(S(lambda r: r["pz"]["pelea"]) / viva, 3), "los_dos": round(S(lambda r: r["pz"]["dos"]) / viva, 3)}
    R = [x for r in v for x in r["rondas"]]
    if R: q |= {"rondas": len(R), "ronda_s": round(med([x["s"] for x in R]), 1), "cortas": sum(x["s"] < 10 for x in R), "ataque": sum(x["gana"] == x["ataca"] for x in R), "plantadas": sum(x["plantada"] for x in R), "rondas1": sum(x["gana"] == 1 for x in R)}
    return q


# ------------------------------------------------------------------------------------------------ decidir
def no_va(modo, m, t):
    """Lo que el terreno ya descarta, sin jugar nada."""
    U = UMBRALES; d = mapa_json(m, t.get("var", "")) if m in MAPAS else {}; j = d.get("tamanos", {}).get(t.get("tam", ""), {}).get("juego") or d.get("juego", {})
    if m in MAPAS and modo not in MAPAS[m].get("modos", [modo]): return "este mapa es para otra cosa"
    vd = MAPAS.get(m, {}).get("variantes_de", {}); todas = [v for l in vd.values() for v in l]      # variantes que son de un solo modo (el tren de 10 vagones, de CONFLICTO)
    if "var" in t and (t["var"] not in vd[modo] if modo in vd else t["var"] in todas): return "ese largo es para otro modo"
    solo = modos()["modos"].get(modo, {}).get("solo")
    if solo and m not in solo: return "sólo se juega en " + ", ".join(solo)
    if len(t["rutas"]) < U["rutas"] and not FILA(m): return "hay un solo camino entre las bases"      # en fila: por adentro y por arriba, lo cuenta validar.py
    if modo in EQUIPOS and t["bases_se_ven"][0] > U["bases_se_ven"]: return "las bases se ven entre sí"
    zs = {z["id"]: z for z in t["zonas"]}
    if modo in U["zonas"]:
        l = [zs[i] for i in j.get("conquista" if modo == "conquista" else "colina", list(zs)) if i in zs]      # sin «juego», la partida usa las de captura
        if FILA(m): return "las zonas están en fila: para eso está la conquista de vagones"
        if len(l) < U["zonas"][modo]: return f"entran {len(l)} zonas y hacen falta {U['zonas'][modo]}"
        if any(z["accesos"] < U["accesos"] for z in l): return "hay una zona con una sola entrada"
    if modo == "bomba":
        b = t["bombas"]
        if FILA(m): return "los dos sitios quedan en el mismo pasillo"
        if len(b) < 2: return "no hay dos sitios para plantar"
        if math.dist(b[0]["c"], b[1]["c"]) < U["sitios_m"] and abs(b[0]["c"][1] - b[1]["c"][1]) < 2.0: return "los dos sitios están pegados"
        if any(x["accesos"] < U["accesos"] for x in b): return "hay un sitio con una sola entrada"
        if any(x["da"] < x["db"] for x in b): return "un sitio queda más cerca del que ataca"
    if modo == "franco" and len(t["rutas"]) < U["franco_rutas"]: return "a las líneas largas no hay por dónde rodearlas"
    if modo == "franco" and t["lineas_35"] < U["lineas_35"]: return "no tiene líneas largas"
    return ""


def fallas(modo, q):
    """Qué umbrales no pasa una combinación ya jugada: [(clave corta, frase)]."""
    U = UMBRALES; f = []; v = max(q["vueltas"], 1); pc = lambda x: f"{100 * x:.0f} %"
    if q["partidas"] < U["partidas"]: return [("falta", "Sin partidas suficientes")]
    if q["terminan"] < q["partidas"]: f.append(("fin", "hay partidas que no terminan"))
    if modo in VUELVEN:
        if q["r15"] / v > U["r15"]: f.append(("r15", f"{pc(q['r15'] / v)} cae antes de los 5 s de volver"))
        if q["ven"] / v > U["ven"]: f.append(("ven", f"{pc(q['ven'] / v)} vuelve a la vista de un rival"))
        if q["cerca_pudiendo"] / v > U["cerca_pudiendo"]: f.append(("cerca", "se vuelve pegado a un rival"))
        if q["vuelta"] > U["vuelta"] or q["vuelta90"] > U["vuelta90"]: f.append(("lejos", f"se tarda {q['vuelta']:.0f} s en volver a pelear"))
    if q["inicio_ven"] > U["inicio_ven"]: f.append(("inicio", "se arranca con un rival a la vista"))
    if q["inmunes"] > U["inmunes"]: f.append(("inmunes", "quedan rivales invulnerables"))
    if modo in EQUIPOS and modo not in RONDAS:
        _, a, b = margen(q["gana_a"], q["gana_a"] + q["gana_b"])
        if a > U["lado"] or b < 1.0 - U["lado"]: f.append(("lado", f"la base {'A' if a > 0.5 else 'B'} gana el {pc(max(q['gana_a'], q['gana_b']) / max(q['gana_a'] + q['gana_b'], 1))} de las partidas"))
    if q["primero"] > U["primero"]: f.append(("primero", f"el primer cruce llega a los {q['primero']:.0f} s"))
    if q["trabados"] / q["partidas"] > U["trabados"]: f.append(("trabados", "se traban los bots"))
    if modo in ZONAS and q.get("peleada", 0) < U["peleada"]: f.append(("peleada", f"las zonas casi no se pelean ({pc(q.get('peleada', 0))} del tiempo)"))
    if modo == "conquista" and q["seg"] < U["conquista_s"]: f.append(("corta", f"dura {q['seg']} s"))
    if modo in RONDAS:
        n = max(q["rondas"], 1)
        if q["ronda_s"] < U["ronda_s"][modo] or (modo in ("bomba", "rondas") and q["cortas"] / n > U["ronda_corta"]): f.append(("ronda", f"las rondas duran {q['ronda_s']:.0f} s"))
        if modo == "bomba":
            _, a, b = margen(q["ataque"], n)
            if b < U["ataque"][0] or a > U["ataque"][1]: f.append(("ataque", f"el que ataca gana el {pc(q['ataque'] / n)}"))
            if q["plantadas"] / n < U["plantadas"]: f.append(("plantadas", "la bomba casi nunca se planta"))
    return f


DE_PASO = True          # los mapas de antes se van cuando esté MERIDIANO: mientras tanto se ofrece también lo que el terreno permite y todavía no se midió (queda anotado «sin_medir»)


def decidir(m, modo, D):
    """{estado, opciones, nota} de un modo en un mapa."""
    op, mal, no, falta, n_par, de_paso = [], [], [], False, 0, False
    for tam, var, tope in tamanos(m):
        base = f"{clave(m)}|{tam or '-'}|{var or '-'}"; t = D["terreno"].get(base)
        if t is None: falta = True; continue
        t = dict(t, tam=tam, var=var); r = no_va(modo, m, t)
        if r: no.append((NOMBRE(tam, var), r)); continue
        bien = []; porque = collections.Counter()
        jug = {int(k.split("|")[4]): q for k, q in D["partidas"].items() if k.startswith(f"{base}|{modo}|")}
        for n, q in sorted(jug.items()):
            f = fallas(modo, q)
            if f: porque.update([x[1] for x in f] if n == max(jug) or len(jug) < 3 else [])
            else: bien.append(n)
        n_par += sum(q["partidas"] for q in jug.values())
        if not jug: falta = True
        if bien: op.append({"tam": tam, "variante": var, "n": bien})
        elif DE_PASO and all(b == "Sin partidas suficientes" for q in jug.values() for _, b in fallas(modo, q)):
            cupo = modos()["modos"][modo].get("cupo"); de_paso = True; op.append({"tam": tam, "variante": var, "n": [n for n in range(1, tope + 1) if (n in cupo if cupo else n >= 2 or modo in ("todos", "caza", "armas", "duelo"))]})
        elif jug: mal.append((NOMBRE(tam, var), porque.most_common(1)[0][0] if porque else "no pasa las pruebas"))
    uno = len(tamanos(m)) == 1
    def frase(l):
        g = collections.OrderedDict()
        for a, b in l: g.setdefault(b, []).append(a)
        return "; ".join((b if uno or len(g) == 1 and len(l) == len(tamanos(m)) else f"{', '.join(a)}: {b}") for b, a in g.items())
    nota = frase(mal + no); nota = nota[:1].upper() + nota[1:] + ("." if nota else "")
    op = [o for o in op if o["n"]]
    if op: return dict({"estado": "APROBADA", "partidas": n_par, "opciones": op, "nota": nota}, **({"sin_medir": True} if de_paso else {}))
    if mal and not all(b == "Sin partidas suficientes" for _, b in mal): return {"estado": "CONDICIONAL", "partidas": n_par, "opciones": [], "nota": nota}
    if falta or mal: return {"estado": "CONDICIONAL", "partidas": n_par, "opciones": [], "nota": f"Sin partidas suficientes para aprobarlo: {n_par} jugadas y hacen falta {UMBRALES['partidas']} por cantidad de jugadores."}
    return {"estado": "NO", "partidas": n_par, "opciones": [], "nota": nota}


def escribir():
    D = json.load(open(MED)); M = modos(); F = json.load(open(f"{RAIZ}/data/fichas.json")); F.pop("semilla", None)
    F["_doc"] = "Fichas de los mapas de partidas rápidas (docs/REGLAMENTO_MAPAS.md). La escribe tools/mapas/ficha.py con lo medido (docs/mapas/mediciones.json) y sus umbrales: no editar a mano."
    for m, fijo in MAPAS.items():
        T = [(t, v, tope, D["terreno"].get(f"{clave(m)}|{t or '-'}|{v or '-'}")) for t, v, tope in tamanos(m)]
        if T[0][3] is None: continue
        g = max((x[3] for x in T if x[3]), key=lambda x: x["m2"]); medio = [x[3] for x in T if x[3]][len(VARIANTES.get(m, [""])) // 2 if m in VARIANTES else 0]
        mds = {k: decidir(m, k, D) for k in M["orden"] if k != "practica" and not (M["modos"][k].get("solo") and m not in M["modos"][k]["solo"]) and k in fijo.get("modos", [k])}
        # práctica: sin reloj, sin puntos y contra rivales tranquilos: no compite, así que alcanza con que el terreno esté medido
        if "modos" not in fijo: mds["practica"] = {"estado": "APROBADA", "partidas": 0, "opciones": [{"tam": t, "variante": v, "n": list(range(1, tope + 1))} for t, v, tope, x in T if x], "nota": ""}
        tot = [n * 2 for k, q in mds.items() if k != "practica" for o in q["opciones"] for n in o["n"]] or [int(x) for x in mapa_json(m, VARIANTES.get(m, [""])[0]).get("jugadores", [4, 12])]
        grande = [n * 2 for k in ("duelo", "vagones") for o in mds.get(k, {"opciones": []})["opciones"] if o["tam"] == "" for n in o["n"]] or tot
        F["mapas"][m] = dict({a: b for a, b in fijo.items() if a in ("ficha", "tema", "tipos", "rasgos")}, medidas=[round(x) for x in g["medidas"]], jugadores={"min": min(tot), "rec": min(max(grande), 10), "max": max(tot)}, distancias=medio["distancias"], modos=mds)
        F["mapas"][m] = {k: F["mapas"][m][k] for k in ("ficha", "tema", "tipos", "medidas", "jugadores", "distancias", "rasgos", "modos")}
    for m in [m for m, x in MAPAS.items() if x.get("suelto") and m in F["mapas"]]:          # los MAPAS SUELTOS llevan su ficha con ellos (docs/MAPAS_SUELTOS.md)
        json.dump(F["mapas"].pop(m), open(f"{RAIZ}/assets/mapas/{m}/ficha.json", "w"), ensure_ascii=False)
    F["mapas"] = dict(sorted(F["mapas"].items(), key=lambda kv: kv[1].get("ficha", "Z")))
    mapa = lambda k, v: f'  {json.dumps(k)}: {{\n' + ",\n".join(f"   {json.dumps(a)}: " + (json.dumps(b, ensure_ascii=False) if a != "modos" else "{\n" + ",\n".join(f"    {json.dumps(c)}: {json.dumps(e, ensure_ascii=False)}" for c, e in b.items()) + "\n   }") for a, b in v.items()) + "\n  }"
    open(f"{RAIZ}/data/fichas.json", "w").write("{\n" + ",\n".join(f' {json.dumps(k)}: ' + (json.dumps(v, ensure_ascii=False) if k != "mapas" else "{\n" + ",\n".join(mapa(a, b) for a, b in v.items()) + "\n }") for k, v in F.items()) + "\n}\n")
    tablas(F, M, D)


def tablas(F, M, D):
    nom = {"APROBADA": "**SÍ**", "CONDICIONAL": "a medias", "NO": "no", "PENDIENTE": "sin medir"}
    faltan = lambda q: q["estado"] == "CONDICIONAL" and q["nota"].startswith("Sin partidas")
    ms = [m for m in F["mapas"]]; L = ["| Modo | " + " | ".join(ms) + " |", "|---|" + "---|" * len(ms)]
    def celda(q):
        if q is None: return "—"
        if faltan(q): return "faltan partidas"
        if q["estado"] != "APROBADA": return nom[q["estado"]] + (f" ({q['partidas']})" if q["partidas"] else "")
        return "<br>".join((f"{NOMBRE(o['tam'], o['variante']).lower()} " if (o["tam"] or o["variante"] or len(q["opciones"]) > 1) else "") + f"{o['n'][0]}" + (f" a {o['n'][-1]}" if len(o["n"]) > 1 else "") for o in q["opciones"]) + (f" ({q['partidas']})" if q["partidas"] else "")
    for k in M["orden"]: L.append(f"| {M['modos'][k]['corto']} | " + " | ".join(celda(F["mapas"][m]["modos"].get(k)) for m in ms) + " |")
    L += ["", "Los números son jugadores por equipo aprobados (en los modos sin equipos, la mitad del total). Entre paréntesis, las partidas en que se apoya.", "", "**Por qué no, o a medias:**", ""]
    for m in ms:
        w = [f"{M['modos'][k]['corto']} — {q['nota']}" for k, q in F["mapas"][m]["modos"].items() if q["nota"] and k in M["modos"] and not faltan(q)]
        if w: L.append(f"- `{m}`: " + " ".join(w))
    f = f"{RAIZ}/docs/MAPAS_Y_MODOS.md"; s = open(f).read(); a, b = "<!-- fichas:desde -->", "<!-- fichas:hasta -->"
    if a in s: open(f, "w").write(s[:s.index(a) + len(a)] + "\n" + "\n".join(L) + "\n" + s[s.index(b):])
    else: print("\n".join(L))


if __name__ == "__main__":
    q = sys.argv[1:] or ["-h"]
    if q[0] == "medir": medir(os.path.abspath(q[1]), q[2:])
    elif q[0] == "juntar": juntar(os.path.abspath(q[1]), *q[2:3])
    elif q[0] == "escribir": escribir()
    else: print(__doc__)
