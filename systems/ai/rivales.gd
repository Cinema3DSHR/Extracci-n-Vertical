extends RefCounted
## QUIÉNES SON los rivales de una incursión: personalidades, nombres que no se repiten y dificultad que se acomoda a cómo te va.
##  · PERSONALIDAD: rasgos de 0 a 1 que mueven cada decisión del bot (systems/ai/bot_humano.gd), con un desvío propio: dos agresivos no juegan igual.
##  · GRUPOS: de a 1, 2, 3 o 4 al azar, cada grupo con un estilo (escuadra.gd) y con gente que va con ese estilo. Suelen llevar la misma sigla.
##  · NOMBRES: miles de apodos armados con estilos distintos; los que ya salieron quedan anotados y no vuelven.
##  · TEMPLE: si una clase de rival te mata seguido, aparece menos y con menos filo; si te va bien, vuelve de a poco.
## Se guarda en user://rivales.json. Sin class_name (paquete de código).

const RUTA := "user://rivales.json"
## caza: va hacia el ruido y persigue · codicia: cuánto revisa · sigilo: despacio, a oscuras, cierra puertas · huye: se retira herido o superado ·
## granada: la usa y desaparece · espera: se queda esperando · peso: cuán común es
const PERSO := {
	"agresivo": {"n": "AGRESIVO", "caza": 0.95, "codicia": 0.35, "sigilo": 0.12, "huye": 0.08, "granada": 0.40, "espera": 0.08, "peso": 1.0},
	"tactico": {"n": "TÁCTICO", "caza": 0.60, "codicia": 0.60, "sigilo": 0.60, "huye": 0.30, "granada": 0.40, "espera": 0.35, "peso": 1.4},
	"prudente": {"n": "PRUDENTE", "caza": 0.20, "codicia": 0.75, "sigilo": 0.75, "huye": 0.70, "granada": 0.20, "espera": 0.45, "peso": 1.2},
	"oculto": {"n": "OCULTO", "caza": 0.28, "codicia": 0.45, "sigilo": 0.95, "huye": 0.35, "granada": 0.25, "espera": 0.95, "peso": 0.8},
	"saqueador": {"n": "SAQUEADOR", "caza": 0.12, "codicia": 1.0, "sigilo": 0.40, "huye": 0.80, "granada": 0.10, "espera": 0.10, "peso": 1.2},
	"fantasma": {"n": "FANTASMA", "caza": 0.50, "codicia": 0.50, "sigilo": 0.80, "huye": 0.55, "granada": 1.0, "espera": 0.35, "peso": 0.7},
	"emboscador": {"n": "EMBOSCADOR", "caza": 0.40, "codicia": 0.35, "sigilo": 0.85, "huye": 0.30, "granada": 0.45, "espera": 1.0, "peso": 0.45},
	"corredor": {"n": "CORREDOR", "caza": 0.35, "codicia": 0.60, "sigilo": 0.05, "huye": 0.60, "granada": 0.20, "espera": 0.0, "peso": 0.8}}
## peso de cada estilo de grupo y quiénes lo forman
const ESTILOS := {
	"saco": {"peso": 1.0, "p": ["agresivo", "agresivo", "corredor", "fantasma"]},
	"tactico": {"peso": 1.3, "p": ["tactico", "tactico", "fantasma", "prudente"]},
	"emboscada": {"peso": 0.8, "p": ["emboscador", "oculto", "tactico", "oculto"]},
	"saqueo": {"peso": 1.0, "p": ["saqueador", "prudente", "corredor", "saqueador"]}}
const DE_A := [[1, 0.32], [2, 0.30], [3, 0.21], [4, 0.17]]
const FEROCES := ["agresivo", "emboscador", "fantasma"]

static var _d := {}

static func datos() -> Dictionary:
	if _d.is_empty():
		var q = JSON.parse_string(FileAccess.get_file_as_string(RUTA)) if FileAccess.file_exists(RUTA) else null
		_d = q if q is Dictionary else {}
		_d.merge({"temple": 1.0, "racha": 0, "muertes": {}, "usados": [], "incursiones": 0})
	return _d

static func guardar() -> void:
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(datos()))

static func temple() -> float:
	return float(datos().temple)

## `n` personalidades para esta incursión. Lo que te viene matando pesa cada vez menos; hay a lo sumo un emboscador, y ninguno en los contratos chicos.
static func elegir(n: int, plantas: int, rng: RandomNumberGenerator) -> Array:
	var d := datos()
	var t := temple()
	var r := []
	for _i in n:
		var total := 0.0
		var l := []
		for p in PERSO:
			var w: float = PERSO[p].peso * exp(-0.8 * float(d.muertes.get(p, 0.0))) * (t if p in FEROCES else 2.0 - t)
			w *= pow(0.55, r.count(p))                        # variedad: cuesta que se repita la misma en una partida
			if p == "emboscador" and (r.has(p) or plantas < 8):
				w = 0.0
			if p == "agresivo" and t < 0.75 and r.has(p):
				w = 0.0
			l.append([p, w])
			total += w
		var x := rng.randf() * total
		for q in l:
			x -= q[1]
			if x <= 0.0:
				r.append(q[0])
				break
	return r

## Un grupo al azar que entra en `lugar` cupos: {estilo, gente: [personalidad, …]}. A los que te vienen yendo mal, menos grupos feroces.
static func escuadra(lugar: int, plantas: int, rng: RandomNumberGenerator, de_a := 0) -> Dictionary:
	var n := de_a
	if n <= 0:
		var x := rng.randf()
		for q in DE_A:
			x -= float(q[1])
			if x <= 0.0:
				n = int(q[0])
				break
	n = clampi(n, 1, maxi(lugar, 1))
	if n == 1:
		return {"estilo": "solo", "gente": elegir(1, plantas, rng)}
	var t := temple()
	var total := 0.0
	var l := []
	for e in ESTILOS:
		var w: float = float(ESTILOS[e].peso) * (t if e in ["saco", "emboscada"] else 1.0)
		if e == "emboscada" and plantas < 8:
			w *= 0.35
		l.append([e, w])
		total += w
	var x := rng.randf() * total
	var estilo := "tactico"
	for q in l:
		x -= q[1]
		if x <= 0.0:
			estilo = q[0]
			break
	var ps: Array = ESTILOS[estilo].p
	var g := [ps[0]]
	while g.size() < n:
		var p: String = ps[1 + rng.randi() % (ps.size() - 1)]
		g.append("oculto" if p == "emboscador" else p)
	return {"estilo": estilo, "gente": g}

static func sigla(rng: RandomNumberGenerator) -> String:
	var c := "BCDFGKLMNPRSTVXZ"
	var v := "AEIOUY"
	var medio := v if rng.randf() < 0.6 else c
	return c[rng.randi() % c.length()] + medio[rng.randi() % medio.length()] + c[rng.randi() % c.length()]

## Rasgos de una persona: los de su clase, con su desvío propio.
static func rasgos(p: String, rng: RandomNumberGenerator) -> Dictionary:
	var r := {}
	for k in ["caza", "codicia", "sigilo", "huye", "granada", "espera"]:
		r[k] = clampf(float(PERSO[p][k]) + rng.randfn(0.0, 0.10), 0.0, 1.0)
	r.caza = clampf(r.caza * lerpf(0.75, 1.05, clampf(temple(), 0.0, 1.0)), 0.0, 1.0)
	return r

## Escalones de destreza que se les saca (o suma) según cómo venís.
static func ajuste() -> int:
	return roundi((temple() - 1.0) * 5.0)

## LO QUE VAN APRENDIENDO: cada especialidad de los rivales sube cuando con ella te bajan (o salen con el botín) y baja cuando los bajás vos. −2 … +3 niveles.
static func aprendio(esp: String) -> float:
	return clampf(float(datos().get("apr", {}).get(esp, 0.0)), -2.0, 3.0)
static func aprende(esp: String, x: float) -> void:
	if esp == "":
		return
	var d := datos()
	if not d.has("apr"):
		d["apr"] = {}
	d.apr[esp] = clampf(aprendio(esp) + x, -2.0, 3.0)

static func murio(p: String) -> void:
	var d := datos()
	_enfriar(d)
	if p != "":
		d.muertes[p] = float(d.muertes.get(p, 0.0)) + 1.0
	d.racha = int(d.racha) + 1
	d.temple = maxf(float(d.temple) * (0.90 if int(d.racha) < 3 else 0.84), 0.45)
	guardar()

static func extrajo(bajas: int) -> void:
	var d := datos()
	_enfriar(d)
	d.racha = 0
	d.temple = minf(float(d.temple) + 0.08 + 0.02 * mini(bajas, 4), 1.3)
	guardar()

static func _enfriar(d: Dictionary) -> void:
	d.incursiones = int(d.incursiones) + 1
	for k in d.muertes.keys():
		d.muertes[k] = float(d.muertes[k]) * 0.72

# ------------------------------------------------------------------------------------------------ nombres

const NOM := ["Agus", "Alma", "Ámbar", "Ariel", "Bauti", "Beto", "Bruno", "Caro", "Cata", "Ciro", "Dami", "Dante", "Delfi", "Ema", "Enzo", "Euge", "Fede", "Flor", "Franco", "Gaby", "Gastón",
	"Gonza", "Guille", "Iara", "Ignacio", "Iván", "Jere", "Joaco", "Juli", "Kevin", "Lara", "Lauti", "Leandro", "Lola", "Luca", "Maca", "Marcos", "Martu", "Mica", "Milo", "Nahuel", "Nehuén", "Nerina",
	"Octavio", "Pancho", "Paz", "Rami", "Renzo", "Rocío", "Rodri", "Sabri", "Seba", "Simón", "Sol", "Tadeo", "Thiago", "Tobi", "Uma", "Valen", "Vicky", "Yago", "Zoe", "Anders", "Boris", "Chen", "Dimitri",
	"Erik", "Goran", "Hans", "Igor", "Jonas", "Kai", "Kenji", "Lars", "Marek", "Mika", "Niko", "Oleg", "Pavel", "Ravi", "Sasha", "Stefan", "Tariq", "Viktor", "Yuri", "Aiko", "Ingrid", "Katya", "Freya"]
const APE := ["Acuña", "Barrios", "Benítez", "Bravo", "Cabrera", "Correa", "Duarte", "Farías", "Funes", "Godoy", "Ibarra", "Ledesma", "Luna", "Maidana", "Medina", "Molina", "Ojeda", "Paz", "Ponce", "Quiroga",
	"Ríos", "Roldán", "Sosa", "Toledo", "Vega", "Vera", "Zárate", "Kovač", "Ivanov", "Novak", "Petrov", "Schmidt", "Tanaka", "Weber", "Moreau", "Silva", "Rocha", "Larsen", "Bianchi", "Conti"]
const COSA := ["ceniza", "neblina", "plomo", "vidrio", "cobalto", "ruina", "eclipse", "navaja", "cuervo", "lobizón", "tormenta", "hueso", "grafito", "ámbar", "óxido", "trueno", "vértice", "fósforo", "lince", "yaguar",
	"mamba", "búho", "chacal", "tero", "carancho", "escarcha", "brasa", "niebla", "cráter", "abismo", "matrix", "píxel", "bisturí", "martillo", "colmillo", "garra", "espina", "relámpago", "medianoche", "azufre", "ónix",
	"ghost", "raven", "hollow", "vandal", "nomad", "reaper", "static", "cinder", "wraith", "saber", "echo", "frost", "havoc", "jinx", "omen", "quartz", "rogue", "torque", "venom", "zenith"]
const CUAL := ["negro", "rojo", "azul", "mudo", "ciego", "frío", "lento", "zurdo", "viejo", "fino", "roto", "perdido", "ronco", "sordo", "bravo", "quieto", "manso", "tuerto", "gris", "salado", "torcido", "nocturno"]
const COLA := ["ok", "uy", "ar", "cl", "mx", "br", "tv", "gg", "exe", "zzz", "sur", "norte", "7", "13", "99", "2k", "77", "404", "xx", "qba", "mdq"]

static func _uno(rng: RandomNumberGenerator) -> String:
	var no: String = NOM[rng.randi() % NOM.size()]
	var ap: String = APE[rng.randi() % APE.size()]
	var co: String = COSA[rng.randi() % COSA.size()]
	var cu: String = CUAL[rng.randi() % CUAL.size()]
	var cl: String = COLA[rng.randi() % COLA.size()]
	var c2: String = COSA[rng.randi() % COSA.size()]
	match rng.randi() % 14:
		0: return "%s %s" % [no, ap]
		1: return "%s. %s" % [no.left(1), ap]
		2: return "%s%d" % [no.to_lower(), rng.randi_range(2, 2010)]
		3: return "%s %s" % [co.capitalize(), cu]
		4: return "%s_%s" % [co, cl]
		5: return "%s.%s" % [no.to_lower(), co]
		6: return "%s%s" % [co.capitalize(), ap]
		7: return "x%sx" % co.capitalize() if rng.randf() < 0.5 else "%s-%d" % [co.to_upper(), rng.randi_range(1, 99)]
		8: return "el %s %s" % [co, cu]
		9: return "%s de %s" % [no, ["Luján", "Quilmes", "la 9", "Rosario", "Morón", "Salta", "Lugano", "Ushuaia", "Temperley", "Bahía"][rng.randi() % 10]]
		10: return "%s%s" % [co, c2.left(4)]
		11: return "%s %s" % [["Sgto.", "Cabo", "Tte.", "Dr.", "Don", "Doña", "Profe", "Tía", "Tío"][rng.randi() % 9], ap]
		12: return "%s_%s_%s" % [cl, no.to_lower(), cl]
		_: return NameGen.one(rng)

## `n` nombres nuevos. Los que ya salieron alguna vez quedan anotados y no se repiten.
static func nombres(n: int, rng: RandomNumberGenerator) -> Array:
	var d := datos()
	var ya := {}
	for h in d.usados:
		ya[int(h)] = true
	var r := []
	var vueltas := 0
	while r.size() < n and vueltas < 2000:
		vueltas += 1
		var s := _uno(rng).left(18)
		var h := hash(s.to_lower())
		if s.length() < 3 or ya.has(h):
			continue
		ya[h] = true
		d.usados.append(h)
		r.append(s)
	while d.usados.size() > 6000:                            # cientos de incursiones
		d.usados.pop_front()
	guardar()
	return r
