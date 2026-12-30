extends RefCounted
## EL PADRÓN: quiénes son los rivales de extracción, siempre los mismos (30/12/2026). Cada uno tiene un número que no cambia nunca, su nombre, su personalidad y lo que
## lleva vivido: experiencia y nivel (con la misma cuenta que el jugador), bajas, muertes, extracciones y sus últimas incursiones. Morir cuesta, pero nadie desaparece.
##  · Es una lista en el disco: ninguno tiene cuerpo ni piensa por estar acá. El cuerpo se lo presta incursion.gd cuando le toca entrar.
##  · MANO (h, 1 a 10): qué tan bien juega. No es el nivel: sube o baja con cada pelea según contra quién (como el ajedrez; lo que gana uno lo pierde el otro).
##  · BOLSILLO (g, 0 a 4): con qué equipo puede entrar (equipado.gd). Extraerse lo sube, perder el equipo lo baja, y con el tiempo vuelve a lo suyo.
##  · Los historiales salen sólo de incursiones jugadas: todos arrancan en cero.
##  · SIN CONEXIÓN es LOCAL (user://padron.json). Con cuenta, los rivales son los del mundo: el servidor presta unos cuantos por incursión (`del_mundo`) y ésos no pasan por el
##    disco: lo que hicieron se lo lleva el cierre (systems/net/en_linea.gd). Reglas y estados: docs/DIRECTOR.md y docs/SERVIDOR.md.
## Lo usan systems/modes/director.gd e incursion.gd. Sin class_name (paquete de código).

const RIV := preload("res://systems/ai/rivales.gd")
const RUTA := "user://padron.json"
const BASE := 60                         ## con cuántos arranca
const TOPE := 180                        ## hasta cuántos crece, de a uno y sólo cuando no hay ninguno parecido al que hace falta
const LEJOS := 2.0                       ## qué tan distinto puede ser el que más se parece antes de sumar uno nuevo
const ULTIMAS := 6                       ## incursiones que recuerda cada uno

enum {DISPONIBLE, RESERVADO, EN_INCURSION, NO_DISPONIBLE, RETIRADO}
## De dónde se puede ir a dónde. El que cayó o se fue no vuelve hasta que la incursión se cierra.
const PASA := {DISPONIBLE: [RESERVADO, RETIRADO], RESERVADO: [EN_INCURSION, DISPONIBLE], EN_INCURSION: [NO_DISPONIBLE, DISPONIBLE], NO_DISPONIBLE: [DISPONIBLE], RETIRADO: []}

static var _d := {}
static var _est := {}                    ## número → estado en esta incursión (sin anotar = disponible). No se guarda: si el juego se cierra a mitad de camino, nadie quedó tomado
static var _toca := false                ## hay algo sin guardar

# ------------------------------------------------------------------------------------------------ el disco

static func datos() -> Dictionary:
	if _d.is_empty():
		_d = _leer(RUTA)
		if _d.is_empty():
			_d = _leer(RUTA + ".ant")            # el de la vez anterior, por si el último quedó a medio escribir
		if _d.is_empty():
			_d = {"v": 1, "sig": 1, "gente": {}, "cierres": [], "n": 0}
	return _d

static func _leer(r: String) -> Dictionary:
	if not FileAccess.file_exists(r):
		return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(r)) != OK or not j.data is Dictionary:
		return {}
	var q: Dictionary = j.data
	if int(q.get("v", 0)) != 1 or not q.get("gente") is Dictionary or not q.get("cierres") is Array:
		return {}
	for id in q.gente.keys():
		if not (q.gente[id] is Dictionary and RIV.PERSO.has(str(q.gente[id].get("p", ""))) and str(q.gente[id].get("n", "")) != ""):
			q.gente.erase(id)                       # una ficha rota no arrastra a las demás
	return q

## Se escribe al lado y recién después se cambia por el bueno; el anterior queda de respaldo.
static func guardar() -> void:
	if not _toca:
		return
	_toca = false
	var f := FileAccess.open(RUTA + ".nue", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(datos()))
	var bien := f.get_error() == OK
	f.close()
	if not bien:
		return
	var dir := DirAccess.open("user://")
	if dir.file_exists(RUTA.get_file()):
		dir.rename(RUTA.get_file(), RUTA.get_file() + ".ant")
	dir.rename(RUTA.get_file() + ".nue", RUTA.get_file())

## (pruebas y MEDIR) trabaja con una copia que nunca llega al disco. `q` vacío = padrón nuevo.
static func de_prueba(q := {}) -> void:
	_d = q if not q.is_empty() else {"v": 1, "sig": 1, "gente": {}, "cierres": [], "n": 0, "prueba": true}
	_est.clear()
	_toca = false

## Los que prestó el servidor para esta incursión: [[id, nombre, sigla, personalidad, mano, bolsillo, bolsillo de siempre, semilla, xp, bajas, cabezas, muertes, incursiones,
## extracciones, botín, te bajó, lo bajaste, puntos], …]
static func del_mundo(l: Array) -> void:
	var g := {}
	for x in l:
		if x is Array and x.size() >= 17 and RIV.PERSO.has(str(x[3])):
			g["W%d" % int(x[0])] = {"n": str(x[1]), "s": str(x[2]), "p": str(x[3]), "h": float(x[4]), "g": float(x[5]), "g0": float(x[6]), "z": int(x[7]), "x": int(x[8]), "b": int(x[9]), "c": int(x[10]),
				"m": int(x[11]), "i": int(x[12]), "e": int(x[13]), "t": int(x[14]), "te": int(x[15]), "lo": int(x[16]), "u": -9, "r": []}
	de_prueba({"v": 1, "sig": 1, "gente": g, "cierres": [], "n": 0, "prueba": true, "mundo": true})
static func es_mundo() -> bool:
	return _d.has("mundo")
## Otra vez los de este teléfono.
static func de_aca() -> void:
	if _d.has("mundo"):
		_d = {}
		_est.clear()
		_toca = false

# ------------------------------------------------------------------------------------------------ las fichas

static func ficha(id: String) -> Dictionary:
	return datos().gente.get(id, {})

static func nivel(id: String) -> int:
	return int(Progression.level_info(int(ficha(id).get("x", 0))).level)

static func kdr(id: String) -> float:
	var f := ficha(id)
	return float(f.get("b", 0)) / maxf(float(f.get("m", 0)), 1.0)

## Como sale en los carteles: con la sigla de su gente adelante.
static func nombre(id: String) -> String:
	var f := ficha(id)
	return (str(f.n) if str(f.get("s", "")) == "" else "%s·%s" % [f.s, f.n]).left(20)

static func cuantos() -> int:
	return datos().gente.size()

static func _nuevo(perso: String, mano: float, bolsillo: float, sigla: String, nom: String, rng: RandomNumberGenerator) -> String:
	var d := datos()
	var id := "L%05d" % int(d.sig)
	d.sig = int(d.sig) + 1
	d.gente[id] = {"n": nom, "s": sigla, "p": perso, "h": snappedf(clampf(mano, 1.0, 10.0), 0.01), "g": snappedf(clampf(bolsillo, 0.0, 4.4), 0.01), "g0": snappedf(clampf(bolsillo, 0.0, 4.4), 0.01),
		"z": rng.randi() % 1000000, "x": 0, "b": 0, "c": 0, "m": 0, "i": 0, "e": 0, "t": 0, "te": 0, "lo": 0, "u": -9, "r": []}
	_toca = true
	return id

## La primera vez se arma la base: gente suelta y grupos que se conocen, de todos los niveles, con más del medio que de las puntas.
static func sembrar(rng: RandomNumberGenerator) -> void:
	var faltan := BASE - cuantos()
	if faltan <= 0:
		return
	var nom: Array = RIV.nombres(faltan, rng)
	while not nom.is_empty():
		var e: Dictionary = RIV.escuadra(nom.size(), 29, rng)
		var sig := RIV.sigla(rng) if e.gente.size() > 1 and rng.randf() < 0.7 else ""
		var mano := rng.randf_range(1.0, 10.0)
		var g := clampf((mano - 1.0) / 9.0 * 4.0 + rng.randfn(0.0, 0.8), 0.0, 4.4)
		for p in e.gente:
			if nom.is_empty():
				break
			_nuevo(p, mano + rng.randfn(0.0, 0.9), g + rng.randfn(0.0, 0.4), sig, nom.pop_back(), rng)

# ------------------------------------------------------------------------------------------------ quién entra

static func estado(id: String) -> int:
	return int(_est.get(id, DISPONIBLE))

## Cambia de estado si se puede; si no, no toca nada.
static func pasar(id: String, a: int) -> bool:
	if not datos().gente.has(id) or not a in PASA[estado(id)]:
		return false
	if a == DISPONIBLE:
		_est.erase(id)
	else:
		_est[id] = a
	return true

static func libres() -> int:
	return cuantos() - _est.size()

## Empieza otra incursión: nadie quedó tomado de la anterior.
static func abrir() -> void:
	_est.clear()

## RESERVA a uno para un lugar: el disponible que más se parece a lo que hace falta. {perso, sirven: [personalidades que van con ese grupo], mano, bolsillo, con: número de
## quien ya está en el grupo}. Con los conocidos tira más. Si el que más se parece es muy distinto y hay lugar, se suma uno nuevo. "" = no queda nadie.
static func reservar(q: Dictionary, rng: RandomNumberGenerator) -> String:
	var d := datos()
	var con := ficha(str(q.get("con", "")))
	var mejor := ""
	var mv := 1e9
	var real := 1e9
	for id in d.gente:
		if _est.has(id):
			continue
		var f: Dictionary = d.gente[id]
		var x := absf(float(f.h) - float(q.mano)) * 0.75 + absf(float(f.g) - float(q.bolsillo)) * 0.9
		if f.p != q.perso:
			x += 0.7 if f.p in q.sirven else 2.6
		var v := x + rng.randf() * 1.1
		if not con.is_empty():
			if f.s != "" and f.s == con.s:
				v -= 1.8
				x -= 1.0
			elif f.s != "" and con.s != "":        # de otro grupo conocido: rara vez se mezclan
				v += 0.7
		if int(d.n) - int(f.u) <= 1:                # jugó la anterior: que no sean siempre los mismos
			v += 0.8
		elif int(f.te) + int(f.lo) > 0:             # con vos ya tiene historia
			v -= 0.4
		if v < mv:
			mv = v
			mejor = id
			real = x
	if (mejor == "" or (real > LEJOS and not d.has("mundo"))) and d.gente.size() < TOPE:
		mejor = _nuevo(q.perso, float(q.mano), float(q.bolsillo) + rng.randfn(0.0, 0.2), str(con.get("s", "")) if rng.randf() < 0.7 else "", RIV.nombres(1, rng)[0], rng)
	if mejor != "":
		pasar(mejor, RESERVADO)
	return mejor

## Rasgos de una persona: siempre los mismos, salen de su propio número al azar.
static func rasgos(id: String) -> Dictionary:
	var f := ficha(id)
	return RIV.rasgos(str(f.p), azar(id))

static func azar(id: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(ficha(id).get("z", 1)) * 7919 + 13
	return r

# ------------------------------------------------------------------------------------------------ cerrar una incursión

## Lo que gana de experiencia, con la tabla del jugador (data/economy.json).
static func xp_de(q: Dictionary) -> int:
	var x := Progression.cfg("xp")
	var n: int = int(x.kill) * int(q.get("bajas", 0))
	match str(q.res):
		"salio": n += int(x.extract) + int(q.get("valor", 0)) / int(x.loot_div)
		"cayo": n += int(x.death)
	return n

## Anota de una vez lo que hizo cada uno: {número: {res: "salio" | "cayo" | "sigue", bajas, cabezas, valor, mano (lo que ganó o perdió), bolsillo, por, te_bajo, lo_bajaste}}. Cada incursión se anota UNA vez:
## repetir el mismo cierre no cambia nada (true); otro cierre con el mismo número se rechaza (false). Al terminar, todos vuelven a estar disponibles.
static func cerrar(inc: String, hizo: Dictionary) -> bool:
	var d := datos()
	var huella := JSON.stringify(hizo, "", true).md5_text()
	for c in d.cierres:
		if c[0] == inc:
			return c[1] == huella
	d.n = int(d.n) + 1
	for id in hizo:
		var f := ficha(id)
		var q: Dictionary = hizo[id]
		if f.is_empty():
			continue
		f.x = int(f.x) + xp_de(q)
		f.b = int(f.b) + int(q.get("bajas", 0))
		f.c = int(f.c) + int(q.get("cabezas", 0))
		f.m = int(f.m) + int(q.res == "cayo")
		f.e = int(f.e) + int(q.res == "salio")
		f.i = int(f.i) + 1
		f.t = int(f.t) + (int(q.get("valor", 0)) if q.res == "salio" else 0)
		f.te = int(f.te) + int(q.get("te_bajo", 0))
		f.lo = int(f.lo) + int(q.get("lo_bajaste", 0))
		f.u = int(d.n)
		f.h = snappedf(clampf(float(f.h) + float(q.get("mano", 0.0)), 1.0, 10.0), 0.01)
		var g := float(f.g) + float(q.get("bolsillo", 0.0))
		f.g = snappedf(clampf(lerpf(g, float(f.g0), 0.12), 0.0, 4.4), 0.01)
		f.r.append([q.res, int(q.get("bajas", 0)), int(q.get("valor", 0)), str(q.get("por", ""))])
		while f.r.size() > ULTIMAS:
			f.r.pop_front()
	d.cierres.append([inc, huella])
	while d.cierres.size() > 30:
		d.cierres.pop_front()
	_est.clear()
	_toca = true
	if not d.has("prueba"):
		guardar()
	return true
