#!/usr/bin/env python3
"""PLANO MAESTRO de MERIDIANO, el único mapa del juego (pedido del dueño: docs/PEDIDO_COMPLEJO.md; explicación: docs/MERIDIANO.md).
Escribe data/mundo.json: qué sector va en cada lugar, a qué altura, qué salidas tiene y qué partidas rápidas salen de él. El juego, la lámina y la documentación leen de ahí.
Medidas en metros del mundo: x hacia el este, z hacia el sur (la entrada principal da al sur), y = 0 en la planta baja. De piso a piso, 3,6 m.
Uso: python3 tools/mundo/plano.py"""
import json, os
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
PISO = 3.6
# tipo: c comercio · o ocio · t técnico · l laboratorio · v vivienda y hotel · a administración · s seguridad · x transporte · n núcleo (escaleras y ascensores) · e exterior
# estado: nuevo (hay que construirlo) · version (otra versión de un interior que ya está: mismas paredes, otros muebles) · hecho (ya está horneado y se coloca acá)
S = []
def pon(id, nombre, tipo, x, z, w, d, nivel, pisos=1, estado="nuevo", modulo=None, giro=0, dentro="", rapidas=(), botin=""):
    S.append({"id": id, "nombre": nombre, "tipo": tipo, "rect": [x, z, w, d], "nivel": nivel, "y": round(nivel * PISO, 2), "pisos": pisos, "estado": estado, "modulo": modulo or "m_" + id, "giro": giro, "dentro": dentro, "rapidas": list(rapidas), "botin": botin})

# "origen": dónde cae el 0 del módulo respecto del centro del sector (sólo si no es el centro)
# ---------------------------------------------------------------- −3: el subte (ocupa dos alturas)
pon("subte", "ESTACIÓN MERIDIANO · EXPRESO 47", "x", -44, 10, 88, 30, -3, 2, dentro="Andén, tren blindado de tres coches entre dos locomotoras, vía por la que pasa otro tren, boletería, café, objetos perdidos, casa de cambio, seguridad",
    rapidas=["conquista", "duelo", "colina", "bomba", "maletin", "caza"], botin="valijas, caja de cambio, armas del tren"); S[-1]["origen"] = [0, -3]
# ---------------------------------------------------------------- −1: estacionamiento, carga y máquinas
pon("cochera_o", "ESTACIONAMIENTO OESTE", "x", -30, 13, 30, 26, -1, dentro="Autos, columnas, lavadero de autos, garita", rapidas=["duelo", "todos"], botin="baúles y guanteras")
pon("cochera_e", "ESTACIONAMIENTO ESTE", "x", 0, 13, 30, 26, -1, dentro="Autos, rampa de salida, motos, taller chico", rapidas=["duelo", "todos"], botin="baúles y guanteras")
pon("deposito_super", "CÁMARAS FRÍAS Y DEPÓSITO", "t", -60, 13, 30, 26, -1, dentro="Racks altos, cámaras frigoríficas, montacargas al supermercado", rapidas=["bomba", "maletin"], botin="comida, medicinas")
pon("muelles", "MUELLES DE CARGA", "t", 30, 13, 30, 26, -1, dentro="Tres dársenas con camión, contenedores, aduana, oficina de despacho", rapidas=["bomba", "duelo"], botin="cajas sin abrir")
pon("tecnica", "SALA DE MÁQUINAS", "t", -60, -13, 30, 26, -1, dentro="Generadores, transformadores, bombas de agua, aire, tableros: acá se corta y se devuelve la luz", rapidas=["conquista", "colina"], botin="herramientas, electrónica")
pon("armeria", "SEGURIDAD Y ARMERÍA", "s", 30, -13, 30, 26, -1, dentro="Vestuario de guardias, celdas, polígono de tiro, armería con reja, búnker con tarjeta", rapidas=["bomba", "caza"], botin="armas, munición, el búnker")
pon("archivo", "ARCHIVO", "a", -30, -13, 24, 26, -1, 1, "hecho", "deposito_b", 1, "Archivo y depósito", botin="papeles, cajas")
pon("nucleo_s", "NÚCLEO", "n", -6, -13, 12, 26, -1, 1, "hecho", "nucleo_s", 0)
pon("datos", "CENTRO DE DATOS", "t", 6, -13, 24, 26, -1, 1, "hecho", "datos_b", 0, "Servidores y monitoreo", ["duelo"], "discos, computadoras")
# ---------------------------------------------------------------- planta baja
pon("galeria_o", "GALERÍA CENTRAL OESTE", "c", -30, 13, 30, 26, 0, 2, dentro="Patio de doble altura con fuente y escaleras mecánicas; relojería, ropa, electrónica, farmacia en dos pisos", rapidas=["todos", "conquista", "duelo"], botin="vitrinas y cajas registradoras")
pon("galeria_e", "GALERÍA CENTRAL ESTE", "c", 0, 13, 30, 26, 0, 2, dentro="Entrada principal, patio de comidas en el balcón, joyería, librería, juguetería, cafés", rapidas=["todos", "conquista", "duelo"], botin="joyería")
pon("super", "SUPERMERCADO", "c", -60, 13, 30, 26, 0, dentro="Góndolas, cajas, panadería, carnicería, depósito", rapidas=["duelo", "todos"], botin="comida, medicinas, cajas registradoras")
pon("banco", "BANCO MERIDIANO", "c", 30, 13, 30, 26, 0, dentro="Hall con cajeros, cajas, oficinas, bóveda", rapidas=["maletin", "bomba"], botin="la bóveda, los cajeros")
pon("pileta", "PILETA Y SAUNA", "o", -60, -13, 30, 26, 0, dentro="Pileta de 16 m, sauna, vestuarios, duchas, bar", rapidas=["colina", "duelo"], botin="casilleros")
pon("bolera", "BOWLING Y JUEGOS", "o", 30, -13, 30, 26, 0, dentro="Seis pistas, salón de videojuegos, billares, barra", rapidas=["todos", "colina"], botin="caja del salón, premios")
pon("clinica", "CENTRO MÉDICO", "l", -30, -13, 24, 26, 0, 1, "hecho", "clinica_b", 1, "Guardia, consultorios, quirófano", ["duelo"], "medicinas")
pon("nucleo_0", "HALL DE LA TORRE", "n", -6, -13, 12, 26, 0, 1, "hecho", "nucleo_0", 0)
pon("club", "CLUB", "o", 6, -13, 24, 26, 0, 1, "hecho", "club_b", 0, "Pista, barra, reservados", ["colina"], "caja, bebidas")
# ---------------------------------------------------------------- 1.er piso (la galería ocupa los dos)
pon("cine", "CINE", "o", -60, 13, 30, 26, 1, dentro="Hall con candy bar, dos salas en pendiente, cabina de proyección", rapidas=["caza", "duelo"], botin="caja, cabina")
pon("gimnasio", "GIMNASIO", "o", -60, -13, 30, 26, 1, dentro="Máquinas, ring, vestuarios, ventanal a la pileta", rapidas=["duelo"], botin="casilleros")
pon("laboratorio", "LABORATORIOS", "l", 30, -13, 30, 26, 1, dentro="Pasillo vidriado, salas limpias, observación, muestras, esclusa", rapidas=["conquista", "bomba", "duelo"], botin="muestras, electrónica")
pon("electronica", "HIPER ELECTRÓNICA", "c", 30, 13, 30, 26, 1, dentro="Salón con pantallas, cámaras, consolas, servicio técnico, depósito", rapidas=["duelo", "todos"], botin="electrónica")
pon("banco_ofi", "OFICINAS DEL BANCO", "a", -30, -13, 24, 26, 1, 1, "hecho", "banco_b", 1, "Cajas de seguridad y bóveda chica", ["maletin"], "cajas de seguridad")
pon("nucleo_1", "NÚCLEO", "n", -6, -13, 12, 26, 1, 1, "hecho", "nucleo_1", 0)
pon("oficinas", "OFICINAS", "a", 6, -13, 24, 26, 1, 1, "hecho", "oficinas_b", 0, "Planta abierta, gerencia, reuniones", ["duelo"], "computadoras")
# ---------------------------------------------------------------- 2.º piso: el techo de la base y donde arranca la torre
pon("terraza", "TERRAZA JARDÍN", "e", -60, 13, 120, 26, 2, dentro="Claraboya del patio, jardín, máquinas de aire, tirolesa a la torre chica", rapidas=["franco"], botin="mochilas de tiradores")
# La torre: pisos 2 a 26 (con los 3 subsuelos, la planta baja y el primero, 30 pisos; dueño, 26/12/2026: «al menos 20… hasta 30»). Seis barrios: cada uno tiene su botín, su
# gente y su manera de pelear. El edificio es SIEMPRE el mismo (conocerlo vale); lo que cambia en cada partida son luces, puertas, botín y sucesos.
# Las alas terminadas en _2 y _3 son versiones del mismo interior con otros muebles, colores y arreglo: el mismo módulo no aparece en pisos vecinos.
TORRE = (2, 26)
ALAS = {"hotel": ("HOTEL", "v", "Seis suites", "valijas, cajas fuertes"), "deptos": ("DEPARTAMENTOS", "v", "Dos departamentos completos", "lo de cada casa"), "oficinas": ("OFICINAS", "a", "Planta abierta, gerencia, reuniones", "computadoras"),
        "clinica": ("SANATORIO", "l", "Consultorios, quirófano, internación", "medicinas"), "datos": ("SERVIDORES", "t", "Racks y monitoreo", "discos, computadoras"), "banco": ("FINANCIERA", "a", "Cajas de seguridad y bóveda", "cajas de seguridad"),
        "obra": ("EN OBRA", "t", "Andamios, nailon, materiales", "herramientas"), "deposito": ("DEPÓSITO", "t", "Estanterías y archivo", "cajas"), "club": ("CASINO", "o", "Pista, barra, mesas", "caja, fichas"),
        "restaurante": ("RESTAURANTE", "c", "Salón con vista, cocina, cava", "caja, cava"), "presidencia": ("PRESIDENCIA", "a", "Despacho, sala de crisis, bóveda privada", "lo más caro"), "penthouse": ("PENTHOUSE", "v", "Dos plantas de lujo, arte, vestidor", "arte, joyas")}
BARRIOS = [("HOTEL MERIDIANO", 2, 7, [("hotel", "hotel_2"), ("deptos", "hotel_3"), ("hotel_2", "club"), ("hotel_3", "hotel"), ("restaurante", "hotel_2"), ("hotel", "hotel_3")]),
 ("RESIDENCIAS", 8, 12, [("deptos_2", "deptos"), ("deptos_3", "hotel_2"), ("deptos", "obra"), ("deptos_2", "deptos_3"), ("deposito", "deptos")]),
 ("OFICINAS", 13, 18, [("oficinas", "oficinas_2"), ("datos", "oficinas_3"), ("oficinas_2", "banco"), ("oficinas_3", "oficinas"), ("restaurante", "oficinas_2"), ("oficinas", "datos")]),
 ("SANATORIO", 19, 21, [("clinica_2", "deposito"), ("clinica_3", "datos"), ("deposito", "clinica_2")]),
 ("PISOS SIN TERMINAR", 22, 23, [("obra", "obra_2"), ("obra_3", "deposito")]),
 ("LA CIMA", 24, 26, [("presidencia", "oficinas_3"), ("club", "penthouse"), ("restaurante", "presidencia")])]
NUEVAS = {"restaurante", "penthouse"}; HECHAS = {"hotel", "deptos", "oficinas", "datos", "banco", "obra", "deposito", "club", "presidencia"}      # las demás son versiones por hornear
for bn, p0, p1, pisos in BARRIOS:
    assert len(pisos) == p1 - p0 + 1, bn
    for k, par in enumerate(pisos):
        n = p0 + k; pon("nucleo_%d" % n, "NÚCLEO", "n", -6, -13, 12, 26, n, 1, "hecho", "nucleo_" + ("2" if n == 2 else "c" if bn.startswith("PISOS") else "b" if bn in ("OFICINAS", "SANATORIO") else "a"), 0)
        for lado, m in enumerate(par):
            q = m.split("_")[0]; a = ALAS[q]; pon("t%02d_%s" % (n, "oe"[lado]), a[0], a[1], -30 if lado == 0 else 6, -13, 24, 26, n, 1, "nuevo" if q in NUEVAS else "hecho" if m in HECHAS else "version", m, 1 - lado, a[2], (), a[3]); S[-1]["barrio"] = bn
pon("azotea", "AZOTEA Y HELIPUERTO", "e", -30, -13, 60, 26, TORRE[1] + 1, 1, "hecho", "azotea", 0, "Helipuerto, máquinas de aire", ["franco"], "")
# ---------------------------------------------------------------- por dónde se pasa de un sector a otro: (a, b, x, z, eje de la pared, ancho, alto, qué hoja lleva)
# Sale de acá para los DOS lados: cada módulo pide sus huecos con huecos(id) y así siempre coinciden. eje v = pared que corre en z (se cruza en x) · h = corre en x.
PASOS = [("tecnica", "archivo", -30, -9.5, "v", 1.8, 2.4, "cortafuego"), ("tecnica", "deposito_super", -45, 13, "h", 2.4, 2.5, "cortafuego"), ("deposito_super", "cochera_o", -30, 21.5, "v", 4.0, 2.7, "persiana"), ("deposito_super", "cochera_o", -30, 33, "v", 1.6, 2.3, "cortafuego"),
 ("cochera_o", "cochera_e", 0, 21.5, "v", 5.0, 2.7, "persiana"), ("cochera_o", "cochera_e", 0, 32, "v", 4.4, 2.7, "persiana"), ("cochera_e", "muelles", 30, 21.5, "v", 4.0, 2.7, "persiana"), ("cochera_e", "muelles", 30, 33, "v", 1.6, 2.3, "cortafuego"),
 ("muelles", "armeria", 45, 13, "h", 2.4, 2.5, "blindada"), ("datos", "armeria", 30, 6.5, "v", 1.8, 2.4, "blindada"), ("nucleo_s", "cochera_o", -3, 13, "h", 1.8, 2.4, "cortafuego"), ("nucleo_s", "cochera_e", 3, 13, "h", 1.8, 2.4, "cortafuego"), ("archivo", "cochera_o", -18, 13, "h", 1.4, 2.3, "metal"), ("datos", "cochera_e", 18, 13, "h", 1.4, 2.3, "metal"),
 ("pileta", "clinica", -30, 6.5, "v", 1.8, 2.4, "vidrio"), ("pileta", "super", -45, 13, "h", 1.8, 2.4, "metal"), ("super", "galeria_o", -30, 26, "v", 5.0, 2.8, "persiana"), ("super", "galeria_o", -30, 36, "v", 1.6, 2.3, "metal"), ("galeria_o", "galeria_e", 0, 23, "v", 19.0, 6.6, "abierto"),
 ("galeria_e", "banco", 30, 26, "v", 3.0, 2.8, "persiana"), ("galeria_e", "banco", 30, 36, "v", 1.6, 2.3, "blindada"), ("banco", "bolera", 45, 13, "h", 1.8, 2.4, "metal"), ("club", "bolera", 30, 10, "v", 1.8, 2.4, "metal"), ("nucleo_0", "galeria_o", -3, 13, "h", 2.4, 2.6, "vidrio"), ("nucleo_0", "galeria_e", 3, 13, "h", 2.4, 2.6, "vidrio"),
 ("clinica", "galeria_o", -18, 13, "h", 1.8, 2.4, "vidrio"), ("club", "galeria_e", 18, 13, "h", 1.8, 2.4, "metal"),
 ("gimnasio", "banco_ofi", -30, 6.5, "v", 1.8, 2.4, "vidrio"), ("gimnasio", "cine", -45, 13, "h", 1.8, 2.4, "metal"), ("cine", "galeria_o", -30, 26, "v", 4.0, 2.7, "persiana"), ("galeria_e", "electronica", 30, 26, "v", 4.0, 2.7, "persiana"), ("electronica", "laboratorio", 45, 13, "h", 1.8, 2.4, "blindada"), ("oficinas", "laboratorio", 30, 6.5, "v", 1.8, 2.4, "blindada"),
 ("nucleo_1", "galeria_o", -4.4, 13, "h", 1.5, 2.4, "vidrio"), ("nucleo_1", "galeria_e", 3, 13, "h", 1.8, 2.4, "vidrio"), ("banco_ofi", "galeria_o", -18, 13, "h", 1.4, 2.3, "metal"), ("oficinas", "galeria_e", 18, 13, "h", 1.4, 2.3, "metal"),
 ("nucleo_2", "terraza", -4.4, 13, "h", 1.5, 2.4, "vidrio"), ("nucleo_2", "terraza", 3, 13, "h", 1.8, 2.4, "vidrio")]
# escaleras que cruzan de un sector al de arriba o al de abajo: (abajo, arriba, rectángulo del hueco, x y z del pie, x y z de la llegada)
CAJAS = [("subte", "cochera_o", [-29, 34.5, 9.5, 4.5]), ("subte", "cochera_e", [19.5, 34.5, 9.5, 4.5]), ("deposito_super", "super", [-59.5, 34, 4, 4.5]), ("super", "cine", [-59.5, 34, 4, 4.5]), ("cine", "terraza", [-59.5, 34, 4, 4.5]), ("muelles", "banco", [55.5, 34, 4, 4.5]), ("banco", "electronica", [55.5, 34, 4, 4.5]), ("electronica", "terraza", [55.5, 34, 4, 4.5])]
def sector(id): return next(s for s in S if s["id"] == id)
def huecos(id):
    """Los pasos de un sector en SUS coordenadas (el módulo tiene el 0 en el centro de su lugar; girado 180° si giro)."""
    s = sector(id); cx, cz = s["rect"][0] + s["rect"][2] / 2, s["rect"][1] + s["rect"][3] / 2; k = -1 if s["giro"] else 1; o = []
    for (a, b, x, z, e, w, h, m) in PASOS:
        if id in (a, b): n = max(sector(a)["nivel"], sector(b)["nivel"]); o.append({"con": b if id == a else a, "x": round((x - cx) * k, 3), "z": round((z - cz) * k, 3), "y": round((n - s["nivel"]) * PISO, 2), "eje": e, "w": w, "h": h, "hoja": m})
    return o
# ---------------------------------------------------------------- cómo se sube y se baja (además de los dos ascensores y las dos escaleras del núcleo)
VERTICAL = [["Escaleras mecánicas del patio", 0, 1], ["Montacargas del supermercado", -1, 0], ["Dos escaleras al subte", -3, -1], ["Escalera de emergencia oeste", -1, 2], ["Escalera de emergencia este", -1, 2], ["Tirolesa del piso 8 a la terraza", 8, 2]]
# ---------------------------------------------------------------- por dónde se escapa
SALIDAS = [{"id": "helicoptero", "n": "Helicóptero", "sector": "azotea", "pide": "Llamarlo por radio y aguantar hasta que se pose"},
 {"id": "tren", "n": "El tren que pasa", "sector": "subte", "pide": "Darle paso desde la sala de señales; para 25 segundos"},
 {"id": "auto", "n": "Rampa del estacionamiento", "sector": "cochera_e", "pide": "Las llaves de un auto"},
 {"id": "camion", "n": "Portón de los muelles", "sector": "muelles", "pide": "Que haya corriente: abrir el portón hace ruido"},
 {"id": "entrada", "n": "Persiana de la entrada", "sector": "galeria_e", "pide": "Sólo abre unos minutos por partida"},
 {"id": "tirolesa", "n": "Tirolesa de la terraza", "sector": "terraza", "pide": "Nada, pero te ve toda la terraza"}]
if __name__ == "__main__":
    for i, a in enumerate(S):                                    # nada encimado: cada sector en su lugar
        for b in S[:i]:
            ax, az, aw, ad = a["rect"]; bx, bz, bw, bd = b["rect"]
            assert not (min(ax + aw, bx + bw) - max(ax, bx) > 0.01 and min(az + ad, bz + bd) - max(az, bz) > 0.01 and min(a["nivel"] + a["pisos"], b["nivel"] + b["pisos"]) > max(a["nivel"], b["nivel"])), "%s y %s ocupan el mismo lugar" % (a["id"], b["id"])
    ids = {s["id"] for s in S}; assert all(q["sector"] in ids for q in SALIDAS)
    for (a, b, x, z, e, w, h, m) in PASOS:                        # cada paso cae justo en la pared que comparten los dos
        for q in (a, b):
            x0, z0, d0, d1 = sector(q)["rect"]; lin, u0, u1, u = (x, z0, z0 + d1, z) if e == "v" else (z, x0, x0 + d0, x)
            assert abs(lin - (x0 if e == "v" else z0)) < 0.01 or abs(lin - (x0 + d0 if e == "v" else z0 + d1)) < 0.01, "%s-%s: el paso no está en la pared de %s" % (a, b, q)
            assert u0 + 0.5 <= u - w / 2 and u + w / 2 <= u1 - 0.5, "%s-%s: el paso se sale de %s" % (a, b, q)
    union = {i: i for i in ids}                                   # y se llega a todos lados
    def raiz(i): return i if union[i] == i else raiz(union[i])
    for q in PASOS: union[raiz(q[0])] = raiz(q[1])
    for q in CAJAS: union[raiz(q[0])] = raiz(q[1])
    for n in S:
        if n["tipo"] == "n":
            for o in S:
                if o is not n and o["nivel"] == n["nivel"] and o["modulo"] != "x" and o["rect"][1] == -13 and (abs(o["rect"][0] - 6) < 0.1 or abs(o["rect"][0] + o["rect"][2] + 6) < 0.1): union[raiz(o["id"])] = raiz(n["id"])
                if o is not n and o["tipo"] == "n" and o["nivel"] == n["nivel"] + 1: union[raiz(o["id"])] = raiz(n["id"])
    union[raiz("azotea")] = raiz("nucleo_%d" % TORRE[1])
    assert len({raiz(i) for i in ids}) == 1, "hay sectores a los que no se llega: %s" % {raiz(i): i for i in ids}
    json.dump({"_doc": "Generado por tools/mundo/plano.py: no editar a mano.", "nombre": "MERIDIANO", "piso": PISO, "sectores": S, "pasos": [list(p) for p in PASOS], "cajas": [list(p) for p in CAJAS], "vertical": VERTICAL, "salidas": SALIDAS, "barrios": [[b[0], b[1], b[2]] for b in BARRIOS]}, open(os.path.join(RAIZ, "data", "mundo.json"), "w"), indent=1, ensure_ascii=False)
    for a in S:                                                   # el mismo módulo, nunca en pisos vecinos
        for b in S:
            if a is not b and a["tipo"] not in "nx" and a["modulo"] == b["modulo"]: assert abs(a["nivel"] - b["nivel"]) >= 2, "%s repetido en %s y %s" % (a["modulo"], a["id"], b["id"])
    m2 = sum(s["rect"][2] * s["rect"][3] * (s["pisos"] if s["id"] != "subte" else 1) for s in S); mods = {}
    for s in S: mods.setdefault(s["estado"], set()).add(s["modulo"])
    print("%d sectores en %d pisos · %d m² · módulos: %d nuevos, %d versiones, %d hechos · %d arenas posibles · %d salidas" % (len(S), TORRE[1] + 4, m2, len(mods["nuevo"]), len(mods["version"]), len(mods["hecho"]), sum(len(s["rapidas"]) for s in S), len(SALIDAS)))
