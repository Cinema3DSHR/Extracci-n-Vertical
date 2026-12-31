extends RefCounted
## QUÉ SE PUEDE JUGAR EN LAS PARTIDAS RÁPIDAS y qué está elegido. Lo lee de los datos (docs/REGLAMENTO_MAPAS.md): sumar un mapa, un modo o una regla no toca este archivo.
##   data/modos.json: los modos y sus reglas · data/fichas.json: qué mapa está APROBADO para qué modo, con qué tamaño y cuántos · data/mapas.json: nombre, fotos y plano.
## Lo elegido se guarda por modo (user://menu.cfg › [rapidas]) y siempre pasa por `ajustar`: lo que ya no existe o ya no está aprobado cae en lo más parecido.
## La pantalla es systems/ui/elegir_partida.gd. Sin class_name (paquete de código).

const PaqS := preload("res://systems/core/paquetes.gd")
const GUARDADO := "user://menu.cfg"
const SIN_RELOJ := "SIN RELOJ"

static var carpeta := "res://data/"          ## (pruebas) de dónde se leen los tres archivos
static var _ult_azar := ["", ""]             ## para no repetir el último sorteo

var modos := {}
var fichas := {}
var mapas := {}
var grupo := ""                              ## qué mapas se están mirando: "meridiano" (la torre), "operaciones" (con misión), "extra" (genéricos) o "" = todos
var modo := ""                               ## el modo elegido
var por_modo := {}                           ## {modo: {mapa, tam, variante, n, reglas: {clave: valor}}}

func _init() -> void:
	modos = _json("modos")
	fichas = _json("fichas").get("mapas", {})
	mapas = _json("mapas")
	sumar_sueltos()

## Los mapas sueltos que hay en la lista (systems/core/paquetes.gd): ficha y datos del menú vienen con cada uno. El que se sacó de la lista deja de ofrecerse.
func sumar_sueltos() -> void:
	var l := _lista(mapas.get("orden"))
	for id in l.duplicate():
		if str(id).begins_with("s_"):
			l.erase(id)
			fichas.erase(id)
			mapas.mapas.erase(id)
	for id in PaqS.sueltos:
		fichas[id] = PaqS.sueltos[id].ficha
		mapas.mapas[id] = PaqS.sueltos[id].menu
		l.append(id)
	for m in por_modo.keys():                          # lo elegido pudo irse con su mapa
		if lista_mapas(m).is_empty():
			por_modo.erase(m)
			if modo == m:
				modo = ""
		else:
			por_modo[m] = ajustar(m, por_modo[m])

static func _json(n: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(carpeta + n + ".json"))
	return d if d is Dictionary else {}

## Un número venga como venga (los guardados pueden traer cualquier cosa).
static func entero(v, d := 0) -> int:
	return int(v) if v is int or v is float else d

static func _dic(v) -> Dictionary:
	return v if v is Dictionary else {}

static func _lista(v) -> Array:
	return v if v is Array else []

## Los números del JSON son decimales y los guardados pueden ser enteros: 3 y 3.0 son lo mismo.
static func igual(a, b) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	return str(a) == str(b)

# ------------------------------------------------------------------------------------------------ qué hay

func def(m: String) -> Dictionary:
	return _dic(modos.get("modos", {}).get(m))

func mapa(id: String) -> Dictionary:
	return _dic(mapas.get("mapas", {}).get(id))

func ficha(id: String) -> Dictionary:
	return _dic(fichas.get(id))

## Las fotos del mapa, la portada primero. A un mapa nuevo que todavía no las tiene anotadas se le busca la portada igual.
func fotos(id: String) -> Array:
	var l := _lista(mapa(id).get("fotos"))
	return l if not l.is_empty() else ["portada"]

## Tamaños, variantes y cantidades aprobadas de ese mapa en ese modo; [] = no se muestra.
func opciones(m: String, id: String) -> Array:
	var f := _dic(_dic(ficha(id).get("modos")).get(m))
	if str(f.get("estado", "")) != "APROBADA" or mapa(id).is_empty():
		return []
	var r := []
	for o in _lista(f.get("opciones")):
		if not o is Dictionary:
			continue
		var n := []
		for x in _lista(o.get("n")):
			if entero(x) > 0 and not entero(x) in n:
				n.append(entero(x))
		n.sort()
		if not n.is_empty():
			r.append({"tam": str(o.get("tam", "")), "variante": str(o.get("variante", "")), "n": n})
	return r

func lista_mapas(m: String) -> Array:
	return _lista(mapas.get("orden")).filter(func(id): return (grupo == "" or grupo_de(str(id)) == grupo) and not opciones(m, str(id)).is_empty())

## Los mundos de las partidas rápidas (dueño 30/12/2026: «quiero separar mis mapas contra los mapas de la torre»; 31/12: OPERACIONES es sólo para mapas con misión, lo genérico va en EXTRA).
func grupo_de(id: String) -> String:
	return str(mapa(id).get("grupo", "meridiano"))

## [{id, n, desc, foto: mapa, mapas: [ids], modos: [ids]}] de los que tienen algo para jugar.
func mundos() -> Array:
	var antes := grupo
	var r := []
	for q in [["operaciones", "OPERACIONES", "Misiones en un lugar único: se ataca o se defiende, sector por sector."], ["meridiano", "MERIDIANO", "Combates cerrados adentro de la torre, con todos los modos de juego."],
			["extra", "EXTRA", "Mapas sueltos para pelear sin misión. Acá aparecen los nuevos."]]:
		grupo = q[0]
		var ms := lista_modos()
		var ids := []
		for m in ms:
			for id in lista_mapas(m):
				if not id in ids:
					ids.append(id)
		if not ids.is_empty():
			r.append({"id": q[0], "n": q[1], "desc": q[2], "mapas": ids, "modos": ms})
	grupo = antes
	return r

func lista_modos() -> Array:
	return _lista(modos.get("orden")).filter(func(m): return not def(m).is_empty() and not lista_mapas(m).is_empty())

func por_equipos(m: String) -> bool:
	return bool(def(m).get("equipos", true))

## A una sola vida: no se vuelve a entrar hasta la ronda siguiente (0; los negativos son oleadas).
func por_rondas(m: String) -> bool:
	return por_equipos(m) and is_zero_approx(float(def(m).get("reaparece", 1)))

## Los modos juntados como se muestran: [[título, [modos]], …], cada grupo en el orden de los datos.
func grupos() -> Array:
	var g := [["POR EQUIPOS", []], ["RONDAS A UNA SOLA VIDA", []], ["CADA UNO POR SU CUENTA", []], ["SIN RELOJ", []]]
	for m in lista_modos():
		var i := 0
		if float(def(m).get("min", 1)) <= 0.0:
			i = 3
		elif not por_equipos(m):
			i = 2
		elif por_rondas(m):
			i = 1
		g[i][1].append(m)
	return g.filter(func(q): return not q[1].is_empty())

func reglas_de(m: String) -> Array:
	return _lista(def(m).get("reglas")).filter(func(r): return r is Dictionary and r.has("k") and not _lista(r.get("ops")).is_empty())

static func _de_regla(r: Dictionary) -> Variant:
	for o in r.ops:
		if igual(o[0], r.get("def")):
			return o[0]
	return r.ops[0][0]

## En PRÁCTICA la gente es siempre la misma: no se elige.
func gente_fija(m: String) -> String:
	return str(def(m).get("gente", "VOS Y 4 RIVALES" if m == "practica" else ""))

func gente(m: String, n: int) -> String:
	if gente_fija(m) != "":
		return gente_fija(m)
	return "%d VS %d" % [n, n] if por_equipos(m) else "%d JUGADORES" % (n * 2)

## Cuántos entran en esos mapas jugando a ese modo, contando todos sus tamaños.
func rango(m: String, ids: Array) -> String:
	if gente_fija(m) != "":
		return gente_fija(m)
	var n := []
	for id in ids:
		for o in opciones(m, id):
			for x in o.n:
				if not x in n:
					n.append(x)
	n.sort()
	return rango_de(n, m)

## «DE 1 A 6 POR EQUIPO», o cuáles si son sólo algunas cantidades.
func rango_de(n: Array, m := modo) -> String:
	var k := 1 if por_equipos(m) else 2
	if n.size() == 1:
		return "SÓLO " + gente(m, n[0])
	var de := " POR EQUIPO" if por_equipos(m) else " JUGADORES"
	if n.back() - n[0] == n.size() - 1 and n.size() > 2:
		return "DE %d A %d%s" % [n[0] * k, n.back() * k, de]
	var t: Array = n.map(func(x): return str(x * k))
	return "SÓLO %s Y %s%s" % [", ".join(t.slice(0, -1)), t.back(), de]

## Modos que se pelean por las zonas marcadas del mapa (se dibujan en el plano).
func con_zonas(m: String) -> bool:
	return bool(def(m).get("zonas", m in ["conquista", "vagones", "colina", "cuartel"]))

# ------------------------------------------------------------------------------------------------ qué está elegido

func c() -> Dictionary:
	return por_modo.get(modo, {})

static func _cerca(n: int, l: Array) -> int:
	var r: int = l[0]
	for x in l:
		if absi(x - n) < absi(r - n):
			r = x
	return r

## La opción (tamaño y variante) pedida o la más parecida; si no se pide nada, el mapa completo en su largo medio.
func _opcion(l: Array, tam: String, variante: String) -> Dictionary:
	for f in [func(o): return o.tam == tam and o.variante == variante, func(o): return o.tam == tam and tam != "", func(o): return o.variante == variante and variante != ""]:
		var q := l.filter(f)
		if not q.is_empty():
			return q[0]
	var q := l.filter(func(o): return o.tam == l[0].tam)
	return q[(q.size() - 1) / 2]

func recomendada(m: String, id: String) -> Dictionary:
	var o := _opcion(opciones(m, id), "", "")
	var rec := entero(_dic(ficha(id).get("jugadores")).get("rec"), 10)
	var r := {}
	for q in reglas_de(m):
		r[str(q.k)] = _de_regla(q)
	return {"mapa": id, "tam": o.tam, "variante": o.variante, "n": _cerca(maxi(rec / 2, 1), o.n), "reglas": r}

## El mapa con que arranca un modo que nunca se jugó: el que se hizo para eso, si está bajado.
func _primer_mapa(m: String) -> String:
	var l := lista_mapas(m)
	for f in [func(id): return str(mapa(id).get("modo", "")) == m and PaqS.esta(id), func(id): return PaqS.esta(id)]:
		var q := l.filter(f)
		if not q.is_empty():
			return q[0]
	return l[0]

## Deja válida cualquier configuración, venga de donde venga (un guardado viejo, un mapa que ya no está, una cantidad que no se aprobó).
func ajustar(m: String, v) -> Dictionary:
	var g := _dic(v)
	var id := str(g.get("mapa", ""))
	if not id in lista_mapas(m):
		id = _primer_mapa(m)
	var r := recomendada(m, id)
	if id == str(g.get("mapa", "")):
		var o := _opcion(opciones(m, id), str(g.get("tam", "")), str(g.get("variante", "")))
		r.tam = o.tam
		r.variante = o.variante
		r.n = _cerca(entero(g.get("n"), r.n), o.n)
	var gr := _dic(g.get("reglas"))
	for q in reglas_de(m):
		for o in q.ops:
			if gr.has(str(q.k)) and igual(o[0], gr[str(q.k)]):
				r.reglas[str(q.k)] = o[0]
	return r

func elegir_modo(m: String) -> void:
	modo = m
	por_modo[m] = ajustar(m, por_modo.get(m))
	guardar()

## Otro mapa: todo en lo recomendado para ese mapa; las reglas son del modo y quedan como estaban.
func elegir_mapa(id: String) -> void:
	if id != str(c().get("mapa", "")):
		var r := recomendada(modo, id)
		r.reglas = _dic(c().get("reglas"))
		por_modo[modo] = ajustar(modo, r)
	guardar()

func recomendar() -> void:
	por_modo[modo] = recomendada(modo, str(c().mapa))
	guardar()

func es_recomendada() -> bool:
	var r := recomendada(modo, str(c().mapa))
	return r.tam == c().tam and r.variante == c().variante and r.n == c().n and cambios().is_empty()

## Las cantidades aprobadas para el tamaño y la variante elegidos.
func cantidades() -> Array:
	return _opcion(opciones(modo, str(c().mapa)), str(c().tam), str(c().variante)).n

func poner_n(n: int) -> void:
	c().n = _cerca(n, cantidades())
	guardar()

func poner_regla(k: String, v) -> void:
	c().reglas[k] = v
	guardar()

## Tamaño o variante («tam» / «variante»). Devuelve true si la cantidad elegida no entraba y hubo que moverla.
func poner_lugar(k: String, v: String) -> bool:
	var a := c().duplicate()
	a[k] = v
	var antes: int = c().n
	por_modo[modo] = ajustar(modo, a)
	guardar()
	return c().n != antes

## Lo que hay para elegir de tamaño o de variante, sin repetir.
func lugares(k: String) -> Array:
	var r := []
	for o in opciones(modo, str(c().mapa)):
		if not o[k] in r:
			r.append(o[k])
	return r

# ------------------------------------------------------------------------------------------------ cómo se cuenta

static func texto_de(r: Dictionary, v) -> String:
	for o in r.ops:
		if igual(o[0], v):
			return str(o[1] if o.size() > 1 else o[0])
	return str(v)

func _regla(k: String) -> Dictionary:
	for r in reglas_de(modo):
		if str(r.k) == k:
			return r
	return {}

## [«30», «BAJAS PARA GANAR»]; [] si el modo no se gana juntando algo.
func objetivo() -> Array:
	var r := _regla("meta")
	if not r.is_empty():
		return [texto_de(r, c().reglas.meta), str(r.get("t", ""))]
	return [str(entero(def(modo).get("meta"))), "PARA GANAR"] if entero(def(modo).get("meta")) > 0 else []

func duracion() -> Array:
	var r := _regla("min")
	if not r.is_empty():
		return [texto_de(r, c().reglas.min), str(r.get("t", ""))]
	var s := roundi(float(def(modo).get("min", 0)) * 60.0)
	if s <= 0:
		return [SIN_RELOJ, "DURACIÓN"]
	return [("%d MIN" % (s / 60)) if s % 60 == 0 else "%d:%02d" % [s / 60, s % 60], "CADA RONDA" if por_rondas(modo) else "DURACIÓN"]

## Las reglas que no están como se recomienda: [[título, valor], …].
func cambios() -> Array:
	var l := []
	for r in reglas_de(modo):
		if not igual(c().reglas[str(r.k)], _de_regla(r)):
			l.append([str(r.get("t", r.k)), texto_de(r, c().reglas[str(r.k)])])
	return l

func es_cambio(r: Dictionary) -> bool:
	return not igual(c().reglas[str(r.k)], _de_regla(r))

func nombre_lugar(k: String, v: String) -> String:
	if k == "variante":
		return v.trim_prefix("_")
	return "COMPLETO" if v == "" else v.to_upper()

## Lo que recibe la partida (scenes/main.gd › start_partida). `resumen` es para la pantalla de carga.
func cfg() -> Dictionary:
	var m := mapa(str(c().mapa))
	var t := [gente(modo, c().n)]
	if not objetivo().is_empty():
		t.append("%s: %s" % [objetivo()[1], objetivo()[0]])
	t.append(duracion()[0] if duracion()[1] == "DURACIÓN" else "%s: %s" % [duracion()[1], duracion()[0]])
	return {"mapa": str(c().mapa), "modo": modo, "n": int(c().n), "tam": str(c().tam), "variante": str(c().variante), "nombre": str(m.nombre), "lema": str(m.get("lema", "")), "fotos": fotos(str(c().mapa)),
		"reglas": c().reglas.duplicate(), "resumen": "   ·   ".join(t)}

## AL AZAR: un modo cualquiera (menos la práctica) y un mapa aprobado que ya esté bajado, con lo recomendado y distinto del último sorteo. No cambia lo guardado. {} = no hay.
func al_azar() -> Dictionary:
	var g := grupo
	grupo = ""                                       # de todos los mundos
	var hay := []
	for m in lista_modos().filter(func(q): return gente_fija(q) == ""):
		var l := lista_mapas(m).filter(func(id): return PaqS.esta(id))
		if not l.is_empty():
			hay.append([m, l])
	grupo = g
	if hay.is_empty():
		return {}
	if hay.size() > 1:
		hay = hay.filter(func(q): return q[0] != _ult_azar[0])
	var q: Array = hay.pick_random()
	var l: Array = q[1].filter(func(id): return id != _ult_azar[1]) if q[1].size() > 1 else q[1]
	_ult_azar = [q[0], l.pick_random()]
	var antes := [modo, por_modo.get(q[0])]
	modo = q[0]
	por_modo[modo] = recomendada(modo, _ult_azar[1])
	var r := cfg()
	modo = antes[0]
	if antes[1] == null:
		por_modo.erase(q[0])
	else:
		por_modo[q[0]] = antes[1]
	return r

# ------------------------------------------------------------------------------------------------ guardado

## Lee lo último elegido. Un guardado de antes de la 0.99.9 (sección [jugar]: un solo modo con su mapa) se toma como lo último de ese modo.
func cargar() -> void:
	grupo = ""
	var f := ConfigFile.new()
	f.load(GUARDADO)
	modo = str(f.get_value("rapidas", "modo", ""))
	por_modo = _dic(f.get_value("rapidas", "por_modo", {})).duplicate(true)
	if not f.has_section("rapidas"):
		modo = str(f.get_value("jugar", "modo", ""))
		var id := str(f.get_value("jugar", "mapa", ""))
		if mapa(id).has("torre"):                     # estaba parado en la extracción: el de las rápidas era el otro
			id = str(f.get_value("jugar", "rap", ""))
		por_modo[modo] = {"mapa": id, "tam": str(f.get_value("jugar", "tam", "")), "variante": "_%d" % entero(f.get_value("jugar", "vagones", 7)), "n": f.get_value("jugar", "n", 0)}
	var hay := lista_modos()
	for m in por_modo.keys():
		if not m in hay:
			por_modo.erase(m)
		else:
			por_modo[m] = ajustar(m, por_modo[m])
	if not por_modo.has(modo):
		modo = ""
	if modo != "":
		grupo = grupo_de(str(c().mapa))

func guardar() -> void:
	var f := ConfigFile.new()
	f.load(GUARDADO)                                 # lo demás del archivo (el contrato de la extracción) queda como está
	f.set_value("rapidas", "modo", modo)
	f.set_value("rapidas", "por_modo", por_modo)
	f.save(GUARDADO)
