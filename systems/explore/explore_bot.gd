class_name ExploreBot
extends ExplorePlayer
## IA del modo explorable (enemigos y amigos). Usa el mismo cuerpo que el jugador (ExplorePlayer): la IA sólo decide hacia dónde
## camina, adónde mira y cuándo dispara. Ve por rayos (campo de visión + línea de tiro), oye por NoiseBus (pasos, disparos),
## persigue, busca, dispara en ráfagas con puntería imperfecta y camina por la grilla A* de ExploreNav (puertas, escaleras).

enum B { PATROL, CHASE, ATTACK, SEARCH, FOLLOW }
var friendly := false
var nav: ExploreNav
var leader: Actor
var bstate := B.PATROL
var skill := 1.0                          ## 0,6 torpe · 1,3 muy bueno
var ai_on := true
var _target: Actor
var _last_seen := Vector3.ZERO
var _lost_t := 0.0
var _react_t := 0.0
var _path := PackedVector3Array()
var _pi := 0
var _repath := 0.0
var _wait := 0.0
var _burst := 0.0
var _rest := 0.0
var _sense_t := 0.0
var _stuck := 0.0
var _last_pos := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _strafe := 1.0
var _seed := 0.0

func _ready() -> void:
	super._ready()
	_rng.randomize()
	_seed = _rng.randf() * 10.0
	aim_error = lerpf(2.2, 0.8, clampf(skill - 0.5, 0.0, 1.0))
	add_to_group("explore_bots")
	NoiseBus.register(self)
	max_health = 100.0 if not friendly else 140.0
	health = max_health
	_last_pos = global_position

## La anatomía de cada bot se prepara de a uno cuando el jugador se acerca (ExploreGame): armar 20 anatomías juntas pesa demasiado en el teléfono.
func _prepare_anatomy() -> void:
	pass

func _exit_tree() -> void:
	NoiseBus.unregister(self)

func on_noise(pos: Vector3, k: float, source: Node) -> void:
	if state == State.DEAD or not ai_on or bstate == B.ATTACK:
		return
	if source is Actor and (source as Actor).team == team:
		return
	if source == null or k < 0.08:
		return
	_last_seen = pos
	bstate = B.CHASE
	_set_path(pos)

func _physics_process(delta: float) -> void:
	if state != State.DEAD and ai_on:
		_think(delta)
	else:
		move_in = Vector2.ZERO
		inp.fire = false
	super._physics_process(delta)

# ------------------------------------------------------------------ sentidos

func _can_see(t: Actor) -> bool:
	var from := eye_pos()
	var to := t.global_position + Vector3(0, 1.25, 0)
	var dv := to - from
	var dist := dv.length()
	if dist > 38.0:
		return false
	var fwd := view_dir()
	if dist > 3.5 and fwd.dot(dv.normalized()) < cos(deg_to_rad(62.0)):
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _find_target() -> Actor:
	var best: Actor = null
	var bd := INF
	for a in get_tree().get_nodes_in_group("actors"):
		var ac := a as Actor
		if ac == null or ac == self or ac.is_dead() or ac.team == team:
			continue
		var d := ac.global_position.distance_to(global_position)
		if d < bd and _can_see(ac):
			bd = d
			best = ac
	return best

# ------------------------------------------------------------------ decisión

func _think(delta: float) -> void:
	_sense_t -= delta
	if _sense_t <= 0.0:
		_sense_t = 0.18
		var t := _find_target()
		if t != null:
			if _target != t:
				_react_t = (0.45 if not friendly else 0.2) / skill
			_target = t
			_last_seen = t.global_position
			_lost_t = 0.0
		else:
			_lost_t += 0.18
			if _target != null and _lost_t > 0.6:
				_target = null
				if bstate == B.ATTACK:
					bstate = B.SEARCH
					_set_path(_last_seen)
					_wait = 7.0
	if _target != null and is_instance_valid(_target) and not _target.is_dead():
		_react_t -= delta
		if _react_t <= 0.0:
			bstate = B.ATTACK
	elif bstate == B.ATTACK:
		bstate = B.SEARCH
	inp.fire = false
	match bstate:
		B.ATTACK:
			_attack(delta)
		B.CHASE, B.SEARCH:
			_follow_path(delta, 0.9)
			if _path.is_empty() or _pi >= _path.size():
				_wait -= delta
				if _wait <= 0.0 or bstate == B.CHASE:
					bstate = B.FOLLOW if friendly else B.PATROL
					_wait = 0.0
		B.FOLLOW:
			_follow_leader(delta)
		_:
			_patrol(delta)

func _aim_at(p: Vector3, delta: float, speed := 5.0) -> float:
	var dv := p - eye_pos()
	var yaw := atan2(-dv.x, -dv.z)
	var pitch := atan2(dv.y, Vector2(dv.x, dv.z).length())
	var dy := angle_difference(look_yaw, yaw)
	var dp := pitch - look_pitch
	var k := clampf(delta * speed * skill, 0.0, 1.0)
	look_yaw += dy * k
	look_pitch += dp * k
	return absf(dy) + absf(dp)

func _attack(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var chest := _target.global_position + Vector3(0, 1.3, 0)
	var err := _aim_at(chest, delta, 6.0)
	var dist := chest.distance_to(eye_pos())
	var sway := sin(Time.get_ticks_msec() * 0.0013 + _seed) * 0.6
	# se mueve: avanza si está lejos, retrocede si está muy cerca, siempre lateral
	var fwd_in := 0.0
	if dist > 16.0:
		fwd_in = 0.7
	elif dist < 5.0:
		fwd_in = -0.5
	move_in = Vector2(sway * 0.7 * _strafe, fwd_in)
	if _rest > 0.0:
		_rest -= delta
	elif _burst > 0.0:
		_burst -= delta
		if err < 0.09 * (2.0 - skill * 0.5):
			inp.fire = true
		if _burst <= 0.0:
			_rest = _rng.randf_range(0.35, 1.0) / skill
			if _rng.randf() < 0.4:
				_strafe = -_strafe
	else:
		_burst = _rng.randf_range(0.35, 0.9)

func _patrol(delta: float) -> void:
	_wait -= delta
	if _path.is_empty() or _pi >= _path.size():
		if _wait > 0.0:
			move_in = Vector2.ZERO
			return
		_wait = _rng.randf_range(1.5, 4.0)
		var fl := nav.floor_of(global_position.y) if nav else 0
		_set_path(nav.random_free(fl, _rng))
		return
	_follow_path(delta, 0.45)

func _follow_leader(delta: float) -> void:
	if leader == null or not is_instance_valid(leader) or leader.is_dead():
		bstate = B.PATROL
		return
	var d := global_position.distance_to(leader.global_position)
	_repath -= delta
	if d > 6.0:
		if _repath <= 0.0 or _path.is_empty():
			_repath = 1.0
			_set_path(leader.global_position)
		_follow_path(delta, 0.95 if d > 12.0 else 0.65)
	else:
		move_in = Vector2.ZERO
		# mira hacia donde mira el líder
		look_yaw = lerp_angle(look_yaw, (leader as ExplorePlayer).look_yaw if leader is ExplorePlayer else look_yaw, delta * 2.0)
		look_pitch = lerpf(look_pitch, 0.0, delta * 3.0)

func _set_path(to: Vector3) -> void:
	if nav == null:
		return
	_path = nav.path(global_position, to)
	_pi = 0

func _follow_path(delta: float, speed: float) -> void:
	if _path.is_empty() or _pi >= _path.size():
		move_in = Vector2.ZERO
		return
	var wp := _path[_pi]
	var dv := wp - global_position
	var flat := Vector2(dv.x, dv.z)
	if flat.length() < 0.45 and absf(dv.y) < 0.9:
		_pi += 1
		return
	var yaw := atan2(-dv.x, -dv.z)
	look_yaw += angle_difference(look_yaw, yaw) * clampf(delta * 7.0, 0.0, 1.0)
	look_pitch = lerpf(look_pitch, 0.0, delta * 4.0)
	move_in = Vector2(0, speed)
	# atascado: vuelve a calcular el camino
	_stuck += delta
	if global_position.distance_to(_last_pos) > 0.3:
		_stuck = 0.0
		_last_pos = global_position
	elif _stuck > 1.6:
		_stuck = 0.0
		if _pi < _path.size() - 1:
			_pi += 1
		else:
			_path = PackedVector3Array()
