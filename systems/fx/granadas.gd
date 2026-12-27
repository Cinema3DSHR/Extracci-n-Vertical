extends Node3D
## HUMO, ATURDIDORA E INCENDIARIA para los mapas de verdad (varios pisos, vista desde el operador). Las de antes eran del juego de costado: el fuego medía la distancia sólo
## a lo ancho, el humo no les tapaba la vista a los rivales de ahora y el destello era una luz del motor, que en un mapa prerenderizado no va. La de fragmentación sigue igual.
##   HUMO: 14 s. Doce copos que llenan el lugar sin pasar las paredes. Lo que cruza la nube no se ve: vale para el rival que te busca y para vos.
##   ATURDIDORA: al que la tiene a la vista lo deja ciego y quieto hasta 4 s; de espaldas, la mitad. A tus compañeros no; a vos sí.
##   INCENDIARIA: 8 s de fuego en el piso, sin pasar paredes. Quema mientras estás adentro y un segundo más. Los rivales salen corriendo; a tus compañeros no los toca.
## Todo con los grupos fijos de systems/fx/humo.gd: ni luces ni nodos nuevos por granada. Es hija de la granada hasta que revienta. Sin class_name (paquete de código).
const HUMO := preload("res://systems/fx/humo.gd")
const TIROS := preload("res://systems/map/c90_shots.gd")
const COPOS := 12
const COPO_R := 0.95                         ## radio que de verdad tapa la vista
const TAPA_M := 1.1                          ## metros de humo de por medio que alcanzan para no ver
const FUEGO_R := 2.3
const CIEGO := 0.6                           ## con más aturdimiento que esto, no ve (un balazo deja 0,25)

static var nubes := []                       ## [centros, cuándo empezó (ms de juego), dura]
static var fuegos := []                      ## los nodos que están quemando
static var _reloj := 0.0

var tipo := ""
var quien: Node
var _t := 0.0
var _mecha := 1.6
var _prende := false
var _dura := 0.0
var _dano := 0.0
var _puntos := []
var _pulso := 0.0
var _llama := 0.0

## Le saca la espoleta de fábrica a esa granada y le pone la nuestra.
static func armar(g: Node3D, kind: String, por: Node) -> void:
	if not kind in ["smoke", "stun", "incendiary"]:
		return
	var y = load("res://systems/fx/granadas.gd").new()
	y.tipo = kind
	y.quien = por
	y._mecha = float(Explosion.defs()[kind].fuse)
	g.fuse = 1e9
	g.add_child(y)

static func limpiar() -> void:
	nubes.clear()
	fuegos.clear()

func _exit_tree() -> void:
	fuegos.erase(self)

func _physics_process(dt: float) -> void:
	_t += dt
	if _prende:
		_quema(dt)
	elif _t >= _mecha:
		var g := get_parent()
		var p := global_position
		match tipo:
			"smoke":
				_humo(p)
				g.queue_free()
			"stun":
				_aturde(p)
				g.queue_free()
			_:
				reparent(g.get_parent())
				g.queue_free()
				_incendia(p)

func _rayo(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1 | 16))

## Hasta dónde se puede ir desde `p` en esa dirección sin tocar una pared.
func _hasta(p: Vector3, d: Vector3) -> float:
	var r := _rayo(p, p + d)
	return d.length() if r.is_empty() else maxf(p.distance_to(r.position) - 0.05, 0.0)

# ------------------------------------------------------------------------------------------------ humo

static func _ms() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)

func _humo(p: Vector3) -> void:
	var d: Dictionary = Explosion.defs().smoke
	Sfx.play("smoke_hiss", p, 0.0, 1.0, float(d.noise), quien)
	var o := p + Vector3(0, minf(_hasta(p + Vector3(0, 0.1, 0), Vector3(0, 1.0, 0)), 0.9), 0)
	var c := PackedVector3Array()
	var alto := o.y + _hasta(o, Vector3(0, 4.0, 0))
	var techo := alto - 0.95                                   # contra el techo se aplasta
	var gira := randf() * TAU
	for i in COPOS:
		var v := Vector3.ZERO
		if i > 0:
			var a := gira + i * 2.39996
			v = Vector3(cos(a), 0, sin(a)) * (1.15 + 1.25 * float(i) / COPOS) + Vector3(0, [0.1, 0.9, -0.35, 1.25][i % 4], 0)
		var l := v.length()
		var libre := _hasta(o, v * (1.0 + 0.55 / maxf(l, 0.1))) if l > 0.0 else 0.0
		var q := o + (v / l * clampf(libre - 0.55, 0.0, l) if l > 0.0 else Vector3.ZERO)
		q.y = minf(q.y, maxf(techo, o.y - 0.35))
		c.append(q)
		HUMO.copo(q, o, 2.45 * randf_range(0.92, 1.12), float(d.smoke), (i + randf()) / COPOS, alto if alto < o.y + 3.99 else 1e4, p.y - 0.05)
	nubes = nubes.filter(func(n): return _ms() < float(n[1]) + float(n[2]))
	nubes.append([c, _ms(), float(d.smoke) - 1.6])

## ¿Hay humo de por medio entre esos dos puntos? Suma lo que el rayo cruza de cada copo.
static func tapa(a: Vector3, b: Vector3) -> bool:
	if nubes.is_empty():
		return false
	var u := b - a
	var largo := u.length()
	if largo < 0.9:                                            # encima, se lo ve igual
		return false
	u /= largo
	for n in nubes:
		var t := _ms() - float(n[1])
		if t < 0.5 or t > float(n[2]) or t < 0.0:
			continue
		var hay := 0.0
		for c in n[0]:
			var x: Vector3 = c - a
			var k := x.dot(u)
			var h2 := COPO_R * COPO_R - (x.length_squared() - k * k)
			if h2 > 0.0:
				var h := sqrt(h2)
				hay += maxf(minf(k + h, largo) - maxf(k - h, 0.0), 0.0)
				if hay >= TAPA_M:
					return true
	return false

# ------------------------------------------------------------------------------------------------ aturdidora

func _aturde(p: Vector3) -> void:
	var d: Dictionary = Explosion.defs().stun
	var r := float(d.radius)
	Sfx.play("flashbang", p, 4.0, 1.0, float(d.noise), quien)
	HUMO.destello(p + Vector3.UP * 0.25, 3.4)
	HUMO.pega("yeso", p, Vector3.UP, 2.6)
	for a in get_tree().get_nodes_in_group("actors"):
		if a.is_dead() or _afuera(a) or _amigo(a):
			continue
		var ojo: Vector3 = a.global_position + Vector3.UP * (1.55 if not a.crouching else 1.0)
		var l := ojo.distance_to(p)
		if l > r or a.protegido > 0.0 or not _rayo(p + Vector3.UP * 0.15, ojo).is_empty():
			continue
		var h := p - ojo
		var mira: float = a.aim_world().dot(Vector3(h.x, 0, h.z).normalized()) if Vector2(h.x, h.z).length() > 0.6 else 1.0
		var k := (1.0 - l / r * 0.55) * (1.0 if mira > 0.15 else 0.5)
		if preload("res://systems/actor/equipo.gd").lleva(a, "ojos"):          # los lentes balísticos: encandila bastante menos
			k *= float(Gear.def(str(a.get_meta("puesto").ojos.id)).get("destello", 0.6)) if a.has_meta("puesto") else 0.6
		a.stun(float(d.stun) * k)
		if a.is_player:
			get_tree().call_group("hud", "flashbang", k)
	var yo := get_tree().get_first_node_in_group("player") as Node3D
	if yo:
		TimeFx.shake(float(d.shake) * clampf(1.0 - yo.global_position.distance_to(p) / 18.0, 0.0, 1.0))

## Ya salió de la partida (en la extracción). Que no se lo dibuje no alcanza: el juego esconde a los que no estás viendo.
func _afuera(a) -> bool:
	return not a.visible and a.process_mode == Node.PROCESS_MODE_DISABLED
func _amigo(a) -> bool:
	return a != quien and is_instance_valid(quien) and TIROS.amigos(quien, a)

# ------------------------------------------------------------------------------------------------ fuego

func _incendia(p: Vector3) -> void:
	var d: Dictionary = Explosion.defs().incendiary
	var o := p + Vector3(0, 0.25, 0)
	global_position = p
	_prende = true
	_t = 0.0
	_dura = float(d.fire)
	_dano = float(d.fire_dps)
	fuegos.append(self)
	Sfx.play("explosion", p, -7.0, 1.55, float(d.noise), quien)
	Sfx.play("fire_loop", p, -1.0, 1.0, 12.0)
	for i in 16:                                               # dónde arde: hasta la pared, y apoyado en el piso
		var a := i * 2.39996
		var v := Vector3(cos(a), 0, sin(a)) * FUEGO_R * sqrt((i + 0.4) / 16.0)
		var q := o + v.normalized() * minf(_hasta(o, v + v.normalized() * 0.25), v.length())
		var s := _rayo(q, q + Vector3(0, -1.6, 0))
		if not s.is_empty():
			_puntos.append(s.position)
	for q in _puntos:
		HUMO.llama(q + Vector3(0, 0.1, 0), Vector3.UP, randf_range(3.0, 4.4), 0.50)

func dentro(q: Vector3, de_mas := 0.0) -> bool:
	return absf(q.y - global_position.y) < 1.2 and Vector2(q.x - global_position.x, q.z - global_position.z).length() < FUEGO_R + de_mas

func _quema(dt: float) -> void:
	if _t >= _dura:
		queue_free()
		return
	var k := clampf((_dura - _t) / 1.5, 0.25, 1.0)              # al final se va apagando
	_llama -= dt
	if _llama <= 0.0 and not _puntos.is_empty():
		_llama = 0.030 / k
		var q: Vector3 = _puntos.pick_random() + Vector3(randf_range(-0.25, 0.25), 0.06, randf_range(-0.25, 0.25))
		HUMO.llama(q, Vector3.UP, randf_range(2.6, 4.8) * (0.6 + 0.4 * k), 0.70)
		if randf() < 0.08:
			HUMO.pega("ropa", q + Vector3.UP * 0.7, Vector3.UP, 2.2)
	_pulso -= dt
	if _pulso > 0.0:
		return
	_pulso = 0.25
	for a in get_tree().get_nodes_in_group("actors"):
		if a.is_dead() or _afuera(a) or not dentro(a.global_position, 0.15) or _amigo(a) or not a.has_method("arder"):
			continue
		if _rayo(global_position + Vector3.UP * 0.35, a.global_position + Vector3.UP * 0.35).is_empty():
			a.arder(1.0, _dano, quien if is_instance_valid(quien) else null)

## ¿Dónde pararse para salir del fuego? Vector3.INF = no está en el fuego.
static func salir(p: Vector3) -> Vector3:
	for f in fuegos:
		if is_instance_valid(f) and f.dentro(p, 0.35):
			var h: Vector3 = p - f.global_position
			h.y = 0.0
			return f.global_position + (h.normalized() if h.length() > 0.1 else Vector3(1, 0, 0)) * (FUEGO_R + 1.6)
	return Vector3.INF
