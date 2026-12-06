class_name BotBrain
extends Node
## IA de un enemigo (PvE). Llena el ActorInput de su Actor igual que lo haría un jugador (mismas reglas, mismo código).
## Estados: PATRULLA → ALERTA (oyó algo: va a mirar) → COMBATE (ve al jugador: apunta con tiempo de reacción y error que
## se achica, dispara ráfagas, mantiene distancia, golpea si está pegado) → BÚSQUEDA (lo perdió: va al último lugar
## conocido) → vuelve a patrullar.
## Sentidos: vista con rayo contra el mundo (las paredes y el humo tapan), alcance menor si el jugador está agachado y
## quieto; oído por NoiseBus (los pasos al correr, disparos, cajas forzadas, ascensores y explosiones lo alertan).

enum S { PATROL, ALERT, COMBAT, SEARCH, LOOT, TRAVEL }

var actor: Actor
var home_x := 0.0
var floor_y := 0.0
var state := S.PATROL
var target: Actor
var last_seen := Vector3.ZERO
var alert_pos := Vector3.ZERO
var _t := 0.0
var _patrol_dir := 1.0
var _pause := 0.0
var _seen_t := 0.0
var _lost_t := 0.0
var _burst := 0
var _burst_cool := 0.0
var _aim := Vector2(-1, 0)
var _think := 0.0
var _sees := false
var reaction := 0.45            ## segundos desde que lo ve hasta que empieza a disparar
const SIGHT := 17.0
const VISION_MASK := 1 | 8 | 128    ## el mundo, los destructibles y las coberturas que sólo tapan la vista (árboles, arbustos de la HISTORIA)
const SIGHT_CROUCH := 8.0
## Habilidad (ver BotLevel): se fija al crear el enemigo según el nivel del jugador.
var level := 5
var sight := SIGHT
var err0 := 0.35
var err1 := 0.04
var hear_k := 0.05
var greed := 0.5
var roams := true
var burst_k := 1.0
## Saqueo y recorrido: va a abrir cajas, recoger objetos y cambia de piso por escaleras de mano, como un jugador.
var _goal: Node3D
var _goal_t := 0.0
var _stuck_t := 0.0
var _stuck_x := 0.0
var _ignore := {}               ## instancia → hasta cuándo no insistir (no llegó o estaba trabado)
var _ladder_dir := 0.0
var _from_y := 0.0
var _idle_t := 0.0
## Rutina fija (HISTORIA): puntos [x, segundos de espera, hacia dónde mira al esperar (±1, 0 = el sentido de la marcha)].
## Con rutina no patrulla al azar ni sale a saquear: camina de punto en punto en bucle (ver docs/CAMPANA_CAP1.md).
var route: Array = []
var route_i := 0
var _route_wait := 0.0
var walk_tilt := 0.3
func set_skill(lv: int, p: Dictionary) -> void:
	level = lv
	reaction = float(p.reaction)
	err0 = float(p.err0)
	err1 = float(p.err1)
	sight = float(p.sight)
	hear_k = float(p.hear)
	greed = float(p.greed)
	roams = bool(p.roam)
	burst_k = float(p.burst)

func _ready() -> void:
	process_physics_priority = -10
	NoiseBus.register(self)
	_patrol_dir = -1.0 if randf() < 0.5 else 1.0
	_aim = actor.aim_dir

func _exit_tree() -> void:
	NoiseBus.unregister(self)

## NoiseBus necesita una posición para medir la distancia.
var global_position: Vector3:
	get:
		return actor.global_position if is_instance_valid(actor) else Vector3.ZERO

func get_world_3d() -> World3D:
	return actor.get_world_3d()

func on_noise(pos: Vector3, k: float, source: Node) -> void:
	if actor.is_dead() or state == S.COMBAT:
		return
	if source is Actor and (source as Actor).team == actor.team:
		return
	if k > hear_k:
		_drop_goal()
		state = S.ALERT
		alert_pos = pos
		_t = 0.0

## Sólo el benchmark enciende `BenchMetrics.ai_on` para medir cuánto tarda la IA; fuera de él es una comprobación de un booleano.
func _physics_process(delta: float) -> void:
	if BenchMetrics.ai_on:
		var t0 := Time.get_ticks_usec()
		_physics_process_impl(delta)
		BenchMetrics.ai_add(Time.get_ticks_usec() - t0)
	else:
		_physics_process_impl(delta)

func _physics_process_impl(delta: float) -> void:
	if actor == null or actor.is_dead():
		return
	var inp := actor.inp
	inp.fire = false
	inp.move = Vector2.ZERO
	inp.melee = false
	inp.interact = false
	inp.move.y = 0.0
	_t += delta
	_think -= delta
	_burst_cool -= delta
	if actor.stunned > 0.0:
		return
	if _think <= 0.0:
		_think = 0.15
		_sense()
	match state:
		S.PATROL:
			if route.is_empty():
				_patrol(delta)
			else:
				_route(delta)
		S.ALERT:
			_go_to(alert_pos.x, 0.45)
			_look_at(alert_pos + Vector3.UP * 1.2, delta, 2.0)
			if absf(actor.global_position.x - alert_pos.x) < 0.8 or _t > 7.0:
				state = S.SEARCH
				_t = 0.0
		S.COMBAT:
			_combat(delta)
		S.SEARCH:
			_go_to(last_seen.x if last_seen != Vector3.ZERO else home_x, 0.4)
			if _t > 6.0:
				state = S.PATROL
		S.LOOT:
			_loot(delta)
		S.TRAVEL:
			_travel(delta)
	inp.aim = _aim

func _sense() -> void:
	var p := get_tree().get_first_node_in_group("player") as Actor
	_sees = false
	if p == null or p.is_dead():
		if state == S.COMBAT:
			state = S.PATROL
		return
	var eye := actor.global_position + Vector3.UP * 1.55
	var chest := p.global_position + Vector3.UP * (0.8 if p.crouching else 1.3)
	var d := eye.distance_to(chest)
	var rng := minf(SIGHT_CROUCH, sight) if p.crouching and absf(p.velocity.x) < 0.5 else sight
	if state == S.COMBAT:
		rng *= 1.4
	if d > rng:
		return
	# hacia dónde mira: adelante (o cualquier lado si ya está en combate / alerta)
	var dx := chest.x - eye.x
	if state == S.PATROL and signf(dx) != actor.facing and absf(dx) > 1.5:
		return
	# la vista son 3 rayos: cabeza, pecho y pelvis (agachado, más bajos). Si al menos uno llega limpio, lo ve; una caja que sólo tapa
	# parte del cuerpo no lo oculta del todo, y agachado detrás de una caja de 1 m queda tapado.
	var heights := [1.1, 0.8, 0.5] if p.crouching else [1.62, 1.3, 0.95]
	var seen_any := false
	for hh in heights:
		var pt: Vector3 = p.global_position + Vector3.UP * float(hh)
		var q := PhysicsRayQueryParameters3D.create(eye, pt, VISION_MASK)
		q.exclude = actor.hitbox_rids()
		if not actor.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		var smoked := false
		for s in get_tree().get_nodes_in_group("smoke"):
			if s.has_method("blocks") and s.blocks(eye, pt):
				smoked = true
				break
		if not smoked:
			seen_any = true
			break
	if not seen_any:
		return
	_sees = true
	target = p
	last_seen = p.global_position
	if state != S.COMBAT:
		_drop_goal()
		state = S.COMBAT
		_seen_t = 0.0
		Sfx.play("breath_fast", actor.global_position + Vector3.UP * 1.5, -14.0)

func _patrol(delta: float) -> void:
	_idle_t += delta
	if _idle_t > 1.5 and (_pause > 0.0 or _idle_t > 4.0):
		_idle_t = 0.0
		if randf() < greed and _choose_goal():
			return
	if _pause > 0.0:
		_pause -= delta
		return
	var x := actor.global_position.x
	if absf(x - home_x) > 3.5 and signf(x - home_x) == _patrol_dir:
		_patrol_dir = -_patrol_dir
		_pause = randf_range(1.0, 3.0)
		return
	if not _floor_ahead(_patrol_dir) or _wall_ahead(_patrol_dir):
		_patrol_dir = -_patrol_dir
		_pause = 1.0
		return
	actor.inp.move.x = _patrol_dir * 0.3
	_aim = _aim.slerp(Vector2(_patrol_dir, -0.05).normalized(), clampf(delta * 3.0, 0.0, 1.0))

## Alerta desde afuera (vio un cuerpo, sonó una alarma): va a mirar ese lugar.
func alert_at(pos: Vector3) -> void:
	if actor.is_dead() or state == S.COMBAT:
		return
	_drop_goal()
	state = S.ALERT
	alert_pos = pos
	_t = 0.0

func _route(delta: float) -> void:
	var p: Array = route[route_i % route.size()]
	var dx := float(p[0]) - actor.global_position.x
	if absf(dx) > 0.35:
		_route_wait = float(p[1]) if p.size() > 1 else 0.0
		_go_to(float(p[0]), walk_tilt)
		_aim = _aim.slerp(Vector2(signf(dx), -0.05).normalized(), clampf(delta * 3.0, 0.0, 1.0))
		return
	var face := float(p[2]) if p.size() > 2 else 0.0
	if face != 0.0:
		_aim = _aim.slerp(Vector2(face, -0.05).normalized(), clampf(delta * 3.0, 0.0, 1.0))
	_route_wait -= delta
	if _route_wait <= 0.0:
		route_i = (route_i + 1) % route.size()

func _combat(delta: float) -> void:
	if not _sees:
		_lost_t += delta
		if _lost_t > 2.5:
			state = S.SEARCH
			_t = 0.0
			_lost_t = 0.0
		_go_to(last_seen.x, 0.5)
		return
	_lost_t = 0.0
	_seen_t += delta
	var tp := target.global_position
	var dx := tp.x - actor.global_position.x
	var dist := absf(dx)
	# error de puntería que se achica mientras lo sigue viendo
	var err := lerpf(err0, err1, clampf(_seen_t / 3.0, 0.0, 1.0))
	var aim_pt := tp + Vector3.UP * (0.9 if target.crouching else 1.25) + Vector3(0, sin(_t * 3.1) * err * dist * 0.3, 0)
	_look_at(aim_pt, delta, 3.5)
	var w := actor.weapon()
	if dist < 1.3:
		actor.inp.melee = randf() < 0.08
		actor.inp.move.x = -signf(dx) * 0.2
		return
	# distancia preferida según el arma
	var want := 3.5 if w and str(w.stats["class"]) == "shotgun" else (8.0 if w and w.is_pistol else 10.0)
	if dist > want + 3.0:
		actor.inp.move.x = signf(dx) * 0.55
	elif dist < want - 3.0 and _floor_ahead(-signf(dx)):
		actor.inp.move.x = -signf(dx) * 0.45
	actor.inp.crouch = dist > 6.0 and fmod(_t, 7.0) < 3.0
	if not _floor_ahead(signf(actor.inp.move.x)):
		actor.inp.move.x = 0.0
	if w == null:
		return
	if w.mag == 0:
		actor.inp.reload = true
		return
	if _seen_t > reaction and _burst_cool <= 0.0:
		actor.inp.fire = true
		_burst += 1
		if _burst > (6 if bool(w.stats.auto) else 1):
			_burst = 0
			_burst_cool = randf_range(0.5, 1.2) * burst_k

func _go_to(x: float, tilt: float) -> void:
	var dx := x - actor.global_position.x
	if absf(dx) < 0.4:
		return
	var dir := signf(dx)
	if not _floor_ahead(dir):
		return
	actor.inp.move.x = dir * tilt
	if _wall_ahead(dir) and actor.is_on_floor():
		actor.inp.jump = true

func _look_at(p: Vector3, delta: float, rate: float) -> void:
	var v := Vector2(p.x - actor.global_position.x, p.y - (actor.global_position.y + 1.4))
	if v.length() < 0.1:
		return
	_aim = _aim.slerp(v.normalized(), clampf(delta * rate, 0.0, 1.0)).normalized()

func _floor_ahead(dir: float) -> bool:
	var from := actor.global_position + Vector3(dir * 0.7, 0.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -1.6, 0), 1 | 8)
	return not actor.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _wall_ahead(dir: float) -> bool:
	var from := actor.global_position + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(dir * 0.7, 0, 0), 1 | 8)
	q.exclude = [actor.get_rid()]
	return not actor.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# ---------------------------------------------------------------- saqueo y recorrido

func _drop_goal() -> void:
	if is_instance_valid(_goal):
		_goal.remove_meta("claimed")
	_goal = null
	_goal_t = 0.0

func _fl() -> float:
	return actor.global_position.y

func _free_for_me(n: Node3D) -> bool:
	if _ignore.has(n.get_instance_id()) and float(_ignore[n.get_instance_id()]) > _clock():
		return false
	var c = n.get_meta("claimed", null)
	return c == null or c == actor or not is_instance_valid(c)

func _clock() -> float:
	return Time.get_ticks_msec() / 1000.0

## Elige adónde ir: la caja u objeto sin tocar más cercano del piso; si no queda ninguno, una escalera de mano hacia un piso con botín.
func _choose_goal() -> bool:
	var best: Node3D = null
	var bd := 9999.0
	for n in get_tree().get_nodes_in_group("interactables"):
		var is_box := n is LootContainer and not (n as LootContainer).is_open
		var is_pick := n is WorldInteractables.Pickup
		if not (is_box or is_pick) or absf((n as Node3D).global_position.y - _fl()) > 1.6 or not _free_for_me(n):
			continue
		var d := absf((n as Node3D).global_position.x - actor.global_position.x)
		if is_pick and d > 14.0:
			continue
		if d < bd:
			bd = d
			best = n
	if best:
		_goal = best
		_goal.set_meta("claimed", actor)
		_goal_t = 0.0
		_stuck_t = 0.0
		_stuck_x = actor.global_position.x
		state = S.LOOT
		return true
	if not roams:
		return false
	return _choose_ladder()

func _floors_with_loot() -> Dictionary:
	var f := {}
	for n in get_tree().get_nodes_in_group("interactables"):
		if n is LootContainer and not (n as LootContainer).is_open:
			f[int(round((n as Node3D).global_position.y / 4.5))] = true
	return f

func _choose_ladder() -> bool:
	var loot := _floors_with_loot()
	var best: Ladder = null
	var bs := -1.0
	for n in get_tree().get_nodes_in_group("ladders"):
		var l := n as Ladder
		if l == null or not _free_for_me(l):
			continue
		var up := absf(l.bottom_y - _fl()) < 1.5
		var down := absf(l.top_y - _fl()) < 1.5
		if not (up or down):
			continue
		var dest_y: float = l.top_y if up else l.bottom_y
		var score := randf() * 2.0 + (6.0 if loot.has(int(round(dest_y / 4.5))) else 0.0) - absf(l.global_position.x - actor.global_position.x) * 0.05
		if score > bs:
			bs = score
			best = l
			_ladder_dir = 1.0 if up else -1.0
	if best == null:
		return false
	_goal = best
	_goal.set_meta("claimed", actor)
	_goal_t = 0.0
	_stuck_t = 0.0
	_stuck_x = actor.global_position.x
	_from_y = _fl()
	state = S.TRAVEL
	return true

## Marca la meta como inalcanzable un rato y vuelve a patrullar.
func _give_up() -> void:
	if is_instance_valid(_goal):
		_ignore[_goal.get_instance_id()] = _clock() + 90.0
	_drop_goal()
	state = S.PATROL
	_idle_t = 0.0

func _stuck_check(delta: float) -> bool:
	_goal_t += delta
	_stuck_t += delta
	if _stuck_t > 4.0:
		if absf(actor.global_position.x - _stuck_x) < 0.4:
			return true
		_stuck_t = 0.0
		_stuck_x = actor.global_position.x
	return _goal_t > 40.0

func _loot(delta: float) -> void:
	if actor.state == Actor.State.ACTION:
		return                                               # forzando la caja: quieto
	if not is_instance_valid(_goal) or (_goal is LootContainer and (_goal as LootContainer).is_open) or absf(_goal.global_position.y - _fl()) > 1.8:
		_drop_goal()
		state = S.PATROL
		home_x = actor.global_position.x
		_pause = randf_range(0.3, 1.2)
		return
	var dx := _goal.global_position.x - actor.global_position.x
	if absf(dx) > 0.6:
		_go_to(_goal.global_position.x, 0.6)
		_aim = _aim.slerp(Vector2(signf(dx), -0.05).normalized(), clampf(delta * 4.0, 0.0, 1.0))
		if _stuck_check(delta):
			_give_up()
		return
	_aim = Vector2(signf(dx) if dx != 0.0 else actor.facing, -0.1).normalized()
	actor.inp.interact = true
	_goal_t += delta
	if _goal_t > 40.0:
		_give_up()

func _travel(delta: float) -> void:
	var l := _goal as Ladder
	if l == null or not is_instance_valid(l):
		_drop_goal()
		state = S.PATROL
		return
	if actor.state == Actor.State.LADDER or actor.state == Actor.State.CLIMB:
		actor.inp.move.y = _ladder_dir
		_goal_t += delta
		if _goal_t > 40.0:
			_give_up()
		return
	if absf(_fl() - _from_y) > 2.5 and actor.state == Actor.State.GROUND:
		_drop_goal()                                        # llegó al otro piso
		state = S.PATROL
		home_x = actor.global_position.x
		floor_y = _fl()
		_idle_t = 2.0
		return
	var dx := l.global_position.x - actor.global_position.x
	if absf(dx) > 0.25:
		if absf(dx) > 0.5:
			_go_to(l.global_position.x, 0.6)
		else:
			actor.inp.move.x = signf(dx) * 0.25                  # el último tramo: despacio, hasta quedar sobre la escalera
		if _stuck_check(delta):
			_give_up()
		return
	actor.inp.move.y = _ladder_dir
	_goal_t += delta
	if _goal_t > 25.0:
		_give_up()
