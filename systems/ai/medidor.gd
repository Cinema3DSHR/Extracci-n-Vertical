extends RefCounted
## MEDIDOR DE LA IA (evolución de los rivales, fase 0): cuánto tarda cada parte de la cabeza de los bots, cuadro por cuadro. No cambia lo que deciden: a los bots de UNA
## partida les pone una versión que hereda de la suya, y lo único que agrega es el reloj. Sin llamar a `poner`, el juego no lo usa para nada.
##  · El tiempo de cada parte es el propio: lo que pide a otra (un camino, una mirada) se anota en la otra. La suma de las partes es el total.
##  · Lo usan tests/medir_ia.gd y AJUSTES › MEDIR (systems/core/medir.gd). Sin class_name (paquete de código).

const HUMANO := preload("res://systems/ai/bot_humano.gd")
const TACTICO := preload("res://systems/ai/bot_tactico.gd")
const ESCUADRA := preload("res://systems/ai/escuadra.gd")
enum {VER, OIR, DECIDIR, CAMINOS, GRUPO, CUERPO, LEJOS}
const PARTE := ["ver", "oir", "decidir", "caminos", "grupo", "cuerpo", "lejos"]
const CUENTA := ["miradas", "ruidos", "decisiones", "rutas", "coberturas", "rayos_vista", "rayos_paso", "maniobras"]
## El reloj: qué parte está corriendo ahora y lo que se lleva cada una.
class R:
	static var _pila := PackedInt32Array()
	static var _t := 0
	static var _us := PackedInt64Array()          ## lo de este cuadro, por parte
	static var n := {}                            ## cuántas veces, en total
	static var cuadros: Array[PackedInt64Array] = []
	static var activos := 0.0
	static var con := PackedByteArray()            ## cuántos había cerca en cada cuadro
	static var simulados := 0.0
	static var lentas := []                       ## las cinco cuentas de camino que más tardaron: [ms, cuál, metros en planta, metros de altura]

	static func empezar() -> void:
		_pila.clear()
		_us.resize(PARTE.size())
		_us.fill(0)
		cuadros.clear()
		n = {}
		for k in CUENTA:
			n[k] = 0
		activos = 0.0
		con.clear()
		simulados = 0.0
		lentas = []

	## Una cuenta de camino que tardó `us`.
	static func anota(us: int, cual: String, de: Vector3, a: Vector3) -> void:
		if us < 1000 or (lentas.size() > 4 and us / 1000.0 <= lentas[-1][0]):
			return
		lentas.append([snappedf(us / 1000.0, 0.1), cual, roundi(Vector2(a.x - de.x, a.z - de.z).length()), roundi(absf(a.y - de.y))])
		lentas.sort_custom(func(x, y): return x[0] > y[0])
		lentas.resize(mini(lentas.size(), 5))

	static func entra(k: int) -> void:
		var u := Time.get_ticks_usec()
		if not _pila.is_empty():
			_us[_pila[-1]] += u - _t
		_pila.append(k)
		_t = u

	static func sale() -> void:
		var u := Time.get_ticks_usec()
		_us[_pila[-1]] += u - _t
		_pila.resize(_pila.size() - 1)
		_t = u

## Una vez por cuadro, cuando ya pensaron todos.
static func cuadro(p) -> void:
	R.cuadros.append(R._us.duplicate())
	R._us.fill(0)
	var hay := 0
	for b in p.gente:
		if b != p.yo and b.vivo and not (b.get("afuera") == true):
			if b.activo:
				R.activos += 1.0
				hay += 1
			else:
				R.simulados += 1.0
			if b.get("esc") != null and not b.esc is Escuadra:   # el grupo que llegó después
				_grupo(b.esc)
	R.con.append(hay)

# ------------------------------------------------------------------------------------------------ ponerlo

## A todos los bots de la partida `p` (no al jugador).
static func poner(p) -> void:
	R.empezar()
	for b in p.gente:
		if b == p.yo or b is Humano or b is Tactico:
			continue
		_cambia(b, Humano if b is HUMANO else Tactico)
		b.nav = Nav.new(b.nav)
		if b.get("esc") != null and not b.esc is Escuadra:
			_grupo(b.esc)

## Le cambia el guion sin que pierda nada de lo que sabe.
static func _cambia(o: Object, s: Script) -> void:
	var v := _sabe(o)
	o.set_script(s)
	for k in v:
		o.set(k, v[k])

static func _sabe(o: Object) -> Dictionary:
	var v := {}
	for q in o.get_property_list():
		if int(q.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and q.name != "guia":      # guia se calcula: no se guarda
			v[q.name] = o.get(q.name)
	return v

static func _grupo(e) -> void:
	var x := Escuadra.new(e.m, e.estilo)
	var v := _sabe(e)
	for k in v:
		x.set(k, v[k])
	for b in e.l:
		b.esc = x

## Lo más caro que puede pasar en una extracción: tres grupos a menos de `radio` metros del jugador, y nadie cae.
static func encima(p, radio := 16.0) -> void:
	p._relevo_t = 1e9
	var ya := []
	for b in p.gente:
		if b == p.yo:
			continue
		b.a.max_health = 1e5
		b.a.health = 1e5
		if not b.eq in ya:
			if ya.size() >= 3:
				continue
			ya.append(b.eq)
		b.entra_t = 0.0
		p._poner(b, p.nav.azar_cerca(p.yo.pos(), radio))

# ------------------------------------------------------------------------------------------------ lo medido

## {parte: {p50, p95, max, media}, total: {…}} en milésimas de segundo por cuadro · cuentas por segundo de partida · gente.
static func resumen(seg: float) -> Dictionary:
	var r := {"cuadros": R.cuadros.size(), "ms": {}, "por_s": {}}
	var c := maxi(R.cuadros.size(), 1)
	for k in PARTE.size() + 1:
		var l := PackedFloat64Array()
		for q in R.cuadros:
			var x := 0.0
			if k < PARTE.size():
				x = q[k]
			else:
				for y in q:
					x += y
			l.append(x / 1000.0)
		r.ms["total" if k == PARTE.size() else PARTE[k]] = curva(l.duplicate())
		if k == PARTE.size():                                          # lo mismo, separado por cuántos había cerca: dos corridas nunca tienen a la misma gente encima
			r["con"] = {}
			for h in range(1, 9):
				var q := PackedFloat64Array()
				for i in R.con.size():
					if R.con[i] == h:
						q.append(l[i])
				if q.size() >= 60:
					r.con[str(h)] = curva(q).merged({"n": q.size()})
	for k in R.n:
		r.por_s[k] = snappedf(R.n[k] / maxf(seg, 0.01), 0.1)
	r["lentas"] = R.lentas
	r["activos"] = snappedf(R.activos / c, 0.1)
	r["simulados"] = snappedf(R.simulados / c, 0.1)
	return r

static func curva(l: PackedFloat64Array) -> Dictionary:
	if l.is_empty():
		return {"p50": 0.0, "p95": 0.0, "max": 0.0, "media": 0.0}
	var s := 0.0
	for x in l:
		s += x
	l.sort()
	return {"p50": snappedf(l[l.size() / 2], 0.001), "p95": snappedf(l[mini(int(l.size() * 0.95), l.size() - 1)], 0.001), "max": snappedf(l[-1], 0.001), "media": snappedf(s / l.size(), 0.001)}

# ------------------------------------------------------------------------------------------------ las mismas cabezas, con reloj

class Humano extends "res://systems/ai/bot_humano.gd":
	func _ver(dt: float) -> void:
		R.n.miradas += 1
		R.entra(VER)
		super(dt)
		R.sale()
	func oir_de(donde: Vector3, fuerza: float, quien) -> void:
		R.n.ruidos += 1
		R.entra(OIR)
		super(donde, fuerza, quien)
		R.sale()
	func _pensar(dt: float) -> void:
		R.n.decisiones += 1
		R.entra(DECIDIR)
		super(dt)
		R.sale()
	func _libre(q: Vector3) -> bool:
		R.n.rayos_paso += 2
		return super(q)
	func tick(dt: float) -> void:
		R.entra(CUERPO)
		super(dt)
		R.sale()
	func lejos(dt: float) -> void:
		R.entra(LEJOS)
		super(dt)
		R.sale()

class Tactico extends "res://systems/ai/bot_tactico.gd":
	func _ver(dt: float) -> void:
		R.n.miradas += 1
		R.entra(VER)
		super(dt)
		R.sale()
	func oir(donde: Vector3, fuerza: float) -> void:
		R.n.ruidos += 1
		R.entra(OIR)
		super(donde, fuerza)
		R.sale()
	func _pensar(dt: float) -> void:
		R.n.decisiones += 1
		R.entra(DECIDIR)
		super(dt)
		R.sale()
	func _libre(q: Vector3) -> bool:
		R.n.rayos_paso += 2
		return super(q)
	func tick(dt: float) -> void:
		R.entra(CUERPO)
		super(dt)
		R.sale()
	func lejos(dt: float) -> void:
		R.entra(LEJOS)
		super(dt)
		R.sale()

class Escuadra extends "res://systems/ai/escuadra.gd":
	func contacto(b, quien) -> void:
		var antes := _contacto_t
		R.entra(GRUPO)
		super(b, quien)
		R.sale()
		R.n.maniobras += int(_contacto_t != antes)
	func retirada(b, de: Vector3) -> void:
		R.entra(GRUPO)
		super(b, de)
		R.sale()
	func emboscar(b, de: Vector3, seg: float) -> bool:
		R.entra(GRUPO)
		var r: bool = super(b, de, seg)
		R.sale()
		return r
	func apilar(b, s, a: int, v: Dictionary) -> bool:
		R.entra(GRUPO)
		var r: bool = super(b, s, a, v)
		R.sale()
		return r
	func entrar(b) -> Dictionary:
		R.entra(GRUPO)
		var r: Dictionary = super(b)
		R.sale()
		return r

## Los caminos de siempre (nav_mapa.gd o torre_nav.gd), pasando por el reloj.
class Nav extends RefCounted:
	var x
	func _init(de) -> void:
		x = de
	func _get(k: StringName) -> Variant:                          # p, cob, activos…
		return x.get(k)
	func punto(i: int) -> Vector3: return x.punto(i)
	func cobertura(i: int, dir: Vector3) -> int: return x.cobertura(i, dir)
	func pisable(w: Vector3, r2 := 0.42) -> bool: return x.pisable(w, r2)
	func cerca(q: Vector3) -> int:
		R.entra(CAMINOS)
		var r: int = x.cerca(q)
		R.sale()
		return r
	func camino(de: Vector3, hasta: Vector3) -> PackedVector3Array:
		R.n.rutas += 1
		R.entra(CAMINOS)
		var u := Time.get_ticks_usec()
		var r: PackedVector3Array = x.camino(de, hasta)
		R.anota(Time.get_ticks_usec() - u, "camino", de, hasta)
		R.sale()
		return r
	func rodeo(de: Vector3, hasta: Vector3) -> PackedVector3Array:
		R.n.rutas += 2
		R.entra(CAMINOS)
		var u := Time.get_ticks_usec()
		var r: PackedVector3Array = x.rodeo(de, hasta)
		R.anota(Time.get_ticks_usec() - u, "rodeo", de, hasta)
		R.sale()
		return r
	func recto(de: Vector3, hasta: Vector3) -> bool:
		R.entra(CAMINOS)
		var r: bool = x.recto(de, hasta)
		R.sale()
		return r
	func buscar_cobertura(w: Vector3, amenaza: Vector3, radio := 7.0, ocupados := {}) -> Array:
		R.n.coberturas += 1
		R.entra(CAMINOS)
		var r: Array = x.buscar_cobertura(w, amenaza, radio, ocupados)
		R.sale()
		return r
	func al_lado(q: Vector3, radio: float) -> Vector3:
		R.entra(CAMINOS)
		var r: Vector3 = x.al_lado(q, radio)
		R.sale()
		return r
	func azar_cerca(q: Vector3, radio: float) -> Vector3:
		R.entra(CAMINOS)
		var r: Vector3 = x.azar_cerca(q, radio)
		R.sale()
		return r
