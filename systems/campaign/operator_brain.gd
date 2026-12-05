class_name OperatorBrain
extends Node
## Lobo, el operador que guía el jugador (HISTORIA). Llena el ActorInput de su Actor como lo haría un joystick.
## Órdenes (reglas de docs/CAMPANA_CAP1.md, tomadas de los puntos tácticos de Black Veil):
##   * MARCAR no lo mueve: sólo agrega puntos a la ruta (en orden).
##   * AVANZAR recorre los puntos en orden y se detiene en el último; si un punto queda en otro piso, va solo a la escalera de
##     mano que corresponde, sube o baja y sigue. Un punto inalcanzable se descarta y lo avisa por radio.
##   * ALTO lo detiene donde está (la ruta queda). SIGILO alterna caminar agachado (lento, casi sin ruido, se esconde detrás de
##     arbustos) y caminar de pie.
##   * Nunca contradice una orden, salvo para defenderse: si un guardia lo está viendo y le dispara, devuelve el fuego.

signal arrived(last: bool)
signal no_route
signal spotted(by: Actor)

var actor: Actor
var points: Array = []               ## Vector3 en el plano (ya apoyados en el piso)
var moving := false
var stealth := false
var ladders: Array = []              ## [x, y abajo, y arriba, salida]
var floor_h := 4.5
var x_min := -45.0
var x_max := 35.8
var busy := false                    ## abriendo la caja fuerte: quieto
var _climb_dir := 0.0
var _from_floor := 0
var _spot_t := 0.0
var _stuck_t := 0.0
var _stuck_x := 0.0
var engaged: Actor                   ## guardia con el que está peleando

func _ready() -> void:
	process_physics_priority = -10

func floor_of(y: float) -> int:
	return int(round(y / floor_h))

## Apoya un punto marcado en el piso que tiene debajo (o el más cercano). Devuelve Vector3.INF si no hay piso.
func snap_point(p: Vector3) -> Vector3:
	var x := clampf(p.x, x_min, x_max)
	if x < 0.0:
		return Vector3(x, 0.0, 0.0)          # exterior: sólo el suelo
	var fl := clampi(int(floor((p.y + 0.6) / floor_h)), 0, 4)
	return Vector3(x, float(fl) * floor_h, 0.0)

func add_point(p: Vector3) -> bool:
	var s := snap_point(p)
	if s == Vector3.INF or points.size() >= 8:
		return false
	points.append(s)
	return true

func clear_points() -> void:
	points.clear()
	moving = false

func _physics_process(delta: float) -> void:
	if actor == null or actor.is_dead():
		return
	var inp := actor.inp
	inp.fire = false
	inp.move = Vector2.ZERO
	inp.jump = false
	inp.crouch = stealth
	inp.interact = false
	if _defend(delta):
		return
	if busy:
		inp.crouch = true
		return
	if actor.state == Actor.State.LADDER or actor.state == Actor.State.CLIMB:
		inp.move.y = _climb_dir
		return
	if not moving or points.is_empty():
		moving = false
		return
	var t: Vector3 = points[0]
	var cf := floor_of(actor.global_position.y)
	var tf := floor_of(t.y)
	var goal_x := t.x
	_climb_dir = 0.0
	if tf != cf:
		var l := _ladder_for(cf, tf)
		if l.is_empty():
			points.pop_front()
			no_route.emit()
			return
		goal_x = float(l[0])
		_climb_dir = 1.0 if tf > cf else -1.0
	var dx := goal_x - actor.global_position.x
	if absf(dx) < (0.22 if _climb_dir != 0.0 else 0.4):
		if _climb_dir != 0.0:
			inp.move.y = _climb_dir                  # sobre la escalera: sube o baja
			inp.crouch = false
			return
		points.pop_front()
		arrived.emit(points.is_empty())
		if points.is_empty():
			moving = false
		return
	var dir := signf(dx)
	var tilt := 0.7 if stealth else 0.42
	if _climb_dir != 0.0 and absf(dx) < 0.6:
		tilt = 0.25
	inp.move.x = dir * tilt
	inp.aim = Vector2(dir, -0.05).normalized()
	if _wall_ahead(dir) and actor.is_on_floor() and not stealth:
		inp.jump = true
	# trabado (una caja en el camino): salta; si sigue trabado agachado, se para un momento
	_stuck_t += delta
	if _stuck_t > 1.5:
		if absf(actor.global_position.x - _stuck_x) < 0.2:
			inp.jump = actor.is_on_floor()
			inp.crouch = false
		_stuck_t = 0.0
		_stuck_x = actor.global_position.x

func _ladder_for(cf: int, tf: int) -> Array:
	var best: Array = []
	var bd := INF
	for l in ladders:
		var lo := floor_of(float(l[1]))
		var hi := floor_of(float(l[2]))
		var ok := (tf > cf and lo == cf) or (tf < cf and hi == cf)
		if not ok:
			continue
		var d := absf(float(l[0]) - actor.global_position.x)
		if d < bd:
			bd = d
			best = l
	return best

func _wall_ahead(dir: float) -> bool:
	var from := actor.global_position + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(dir * 0.7, 0, 0), 1 | 8)
	q.exclude = [actor.get_rid()]
	return not actor.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Si un guardia lo tiene en la mira, se agacha y le devuelve el fuego (única excepción a las órdenes).
func _defend(delta: float) -> bool:
	var foe: Actor = null
	var bd := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		var a := e as Actor
		if a == null or a.is_dead():
			continue
		var b := _brain(a)
		if b == null or b.state != BotBrain.S.COMBAT or b.target != actor:
			continue
		var d := a.global_position.distance_to(actor.global_position)
		if d < bd and d < 20.0:
			bd = d
			foe = a
	if foe == null:
		engaged = null
		_spot_t = 0.0
		return false
	if engaged != foe:
		engaged = foe
		spotted.emit(foe)
	_spot_t += delta
	var v := (foe.global_position + Vector3.UP * 1.2) - (actor.global_position + Vector3.UP * 1.4)
	actor.inp.aim = Vector2(v.x, v.y).normalized()
	actor.inp.crouch = absf(v.x) > 5.0
	var w := actor.weapon()
	if w and w.mag == 0:
		actor.inp.reload = true
	elif _spot_t > 0.6:
		actor.inp.fire = fmod(_spot_t, 0.7) < 0.1
	return true

static func _brain(a: Actor) -> BotBrain:
	for c in a.get_children():
		if c is BotBrain:
			return c
	return null
