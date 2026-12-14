extends Actor
## Operador (o NPC) del mapa C90, visto DESDE ARRIBA (cámara cenital 90°). Hereda TODO de Actor (anatomía, lesiones, armas, animaciones,
## cadena de IK de los brazos) pero se mueve en el plano del piso (x, z) en vez del plano vertical del 2.5D:
##  * aim_dir sigue siendo (x = este, y = NORTE = −z en el mundo): así los joysticks, el mouse y la IA no cambian.
##  * el cuerpo mira hacia donde apunta; el movimiento y el apuntado son independientes (joystick izquierdo / derecho).
##  * los disparos salen por C90Shots (rayo horizontal a la altura del cañón; puede dar en cabeza, torso o piernas según la zona de impacto).
## Sin class_name (se carga con preload): viaja en el paquete de código, sin APK nueva.

const SHOTS := preload("res://systems/map/c90_shots.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const WEAPON_LEN := 1.0                 ## cuánto sobresale el fusil por delante del pecho (m): si hay pared más cerca, el cuerpo «retrocede» visualmente
const STRAFE_SPEED := 1.25              ## m/s a los que corresponde el ciclo de las animaciones de caminar de costado

var lean_in := 0.0                      ## -1 = asomarse a la izquierda, +1 = a la derecha (lo manda el juego: botones / teclas Q y E)
var _lean := 0.0
var lab_anim := ""                     ## LABORATORIO DE ANIMACIONES: fuerza este clip (vacío = juego normal)
var lab_speed := 1.0
var lab_free := false                   ## laboratorio: sin IK de brazos (muertes, clips que traen su propia pose)
var gait := "idle"                      ## idle / sneak / walk / run
const SNEAK_MAX := 0.85
var _push := 0.0
var _lean_ray_cd := 0.0

func _ready() -> void:
	super._ready()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_mask = 1 | 8 | 2
	floor_snap_length = 0.0
	facing = 1.0
	var cs := _cap.shape as CapsuleShape3D
	cs.radius = 0.36                    # más ancho que en el 2.5D: el cuerpo (hombros, fusil) no debe meterse en paredes ni muebles

func _physics_process(delta: float) -> void:
	_time += delta
	if injuries.deaf > 0.0:
		injuries.deaf = maxf(injuries.deaf - delta, 0.0)
		if is_player:
			Sfx.set_deaf(injuries.deaf)
	if injuries.bleeding > 0.0 and state != State.DEAD:
		health -= injuries.bleeding * delta
		if health <= 0.0:
			_die({"type": "bleed", "zone": "torso", "dir": Vector3.DOWN})
	stunned = maxf(stunned - delta, 0.0)
	_combo_t = maxf(_combo_t - delta, 0.0)
	recoil_angle = move_toward(recoil_angle, 0.0, delta * deg_to_rad(18.0))
	if aim_dir.distance_to(_aim_prev) < 0.01 and velocity.length() < 0.5:
		_aim_still += delta
	else:
		_aim_still = maxf(_aim_still - delta * 3.0, 0.0)
	_aim_prev = aim_dir
	if state != State.DEAD:
		_update_aim(delta)
		_handle_weapon_input(delta)
	if state == State.GROUND or state == State.AIR:
		state = State.GROUND
		_move_top(delta)
	else:
		_move_stopped(delta)
	global_position.y = 0.0
	velocity.y = 0.0
	_update_action(delta)
	inp.clear_edges()

# ---------------------------------------------------------------- apuntado (sin el «espejo» del 2.5D)

func _update_aim(delta := 1.0 / 60.0) -> void:
	var mag := inp.aim.length()
	var dz := Settings.aim_deadzone if is_player else 0.2
	if mag > dz and stunned <= 0.0:
		var tgt := inp.aim.normalized()
		if inp.aim_snap:
			aim_dir = tgt
		else:
			var a := aim_dir.angle()
			var diff := angle_difference(a, tgt.angle())
			var t := clampf((mag - dz) / maxf(1.0 - dz, 0.05), 0.0, 1.0)
			t = pow(t, Settings.aim_curve if is_player else 1.0)
			var sens := Settings.aim_sens_h if is_player else Settings.aim_sensitivity
			var rate := deg_to_rad(Settings.aim_max_speed * 1.5 if is_player else AIM_RATE) * (0.15 + 0.85 * t) * sens
			rate *= clampf(0.3 + 0.7 * absf(diff) / deg_to_rad(12.0), 0.3, 1.0)          # freno de precisión cerca del objetivo
			var step := clampf(diff, -rate * delta, rate * delta)
			step = lerpf(step, _aim_step_prev, Settings.aim_smooth if is_player else 0.0)
			_aim_step_prev = step
			aim_dir = Vector2.from_angle(a + step)
	else:
		_aim_step_prev = 0.0
	facing = 1.0

## Dirección del disparo en el MUNDO (horizontal): aim_dir = (este, norte) → (x, 0, −norte).
func aim_world() -> Vector3:
	return Vector3(aim_dir.x, 0.0, -aim_dir.y).normalized()

func fire_dir() -> Vector3:
	var sway := 0.0
	if injuries.arm > 0.0 or injuries.head > 0.0 or injuries.hand > 0.0:
		sway = (sin(_time * 2.1) * 0.6 + sin(_time * 5.3) * 0.4) * deg_to_rad(2.5) * (injuries.aim_penalty() - 1.0)
	return aim_world().rotated(Vector3.UP, sway)

func aim_pitch() -> float:
	return 0.0

# ---------------------------------------------------------------- movimiento en el plano del piso

func _move_top(delta: float) -> void:
	var raw := inp.move if stunned <= 0.0 and _action_anim == "" else inp.move * 0.3
	if _action_anim in ["punch_jab", "punch_cross", "punch_hook", "kick_front", "kick_side", "stab", "stab_reverse", "throw_grenade"]:
		raw *= 0.25
	crouching = inp.crouch and state == State.GROUND
	var tilt := clampf(raw.length(), 0.0, 1.0)
	var dir := Vector3(raw.x, 0.0, -raw.y).normalized() if tilt > 0.01 else Vector3.ZERO
	# Tres marchas según cuánto se inclina el joystick: despacito = SIGILO (paso corto, silueta baja, apuntando), medio = paso táctico, a fondo = corre
	var k := clampf((tilt - 0.12) / 0.88, 0.0, 1.0)
	var spd := 0.0
	if k < 0.38:
		gait = "sneak"
		spd = lerpf(0.25, SNEAK_MAX, k / 0.38)
	elif k < 0.8:
		gait = "walk"
		spd = lerpf(0.9, Opt.vel, (k - 0.38) / 0.42)
	else:
		gait = "run"
		spd = lerpf(Opt.vel * 1.3, Opt.vel * 2.1, (k - 0.8) / 0.2)
	if tilt <= 0.01:
		gait = "idle"
		spd = 0.0
	spd *= (1.0 if is_player else 0.8) * (1.5 if boost_t > 0.0 else 1.0) * injuries.speed_mult()
	if crouching:
		spd = minf(spd, 1.0)
	elif weapon() != null and dir.length() > 0.0 and gait != "run":
		var fwd_k := dir.dot(aim_world())
		if fwd_k < 0.35:
			spd *= lerpf(0.72, 1.0, clampf((fwd_k + 1.0) / 1.35, 0.0, 1.0))        # de costado y de espaldas: más lento
	if stunned > 0.0:
		spd *= 0.4
	if injuries.paralysis:
		spd = minf(spd, 0.35)
	elif injuries.leg_broken:
		spd = minf(spd, 0.9)
	elif injuries.breath:
		spd = minf(spd, 1.3)
	speed_target = spd
	var want := dir * spd
	var v := Vector3(velocity.x, 0.0, velocity.z)
	var rate := 7.0 if want.length() > v.length() else 9.0
	v = v.move_toward(want, rate * delta)
	velocity = v
	move_and_slide()
	_crouch_shape(crouching)
	noise_level = lerpf(noise_level, v.length() * (0.8 if gait == "sneak" else 2.0), 0.1)

func _move_stopped(delta: float) -> void:
	velocity = Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, DECEL * delta)
	move_and_slide()
	if state == State.DOWN:
		_down_t -= delta
		if _down_t <= 0.0:
			state = State.ACTION
			_action("getting_up", 1.4, func(): state = State.GROUND)

# ---------------------------------------------------------------- disparo desde arriba

func _shoot(w: Firearm) -> void:
	var st := w.stats
	var dirv := fire_dir()
	var from := w.muzzle_world()
	var chest := global_position + Vector3(0, 1.35 if not crouching else 0.95, 0) + _lean_vec()
	var wall := _ray(chest, from, 1)
	if not wall.is_empty():
		from = (wall.position as Vector3) - dirv * 0.05
	var exclude := hitbox_rids()
	var move_k := clampf(velocity.length() / 4.0, 0.0, 1.0)
	var settle := clampf(_aim_still / 0.35, 0.0, 1.0)
	var chaos := clampf(move_k * 1.2 + (1.0 - settle) * 0.9, 0.0, 1.5)
	for n in int(st.pellets):
		var spread := deg_to_rad(float(st.spread)) * (0.6 if crouching else 1.0) * (1.0 + chaos * 2.2) * injuries.aim_penalty()
		var d := dirv.rotated(Vector3.UP, randf_range(-spread, spread) * 0.5)
		d = d.rotated(d.cross(Vector3.UP).normalized(), randf_range(-spread, spread) * 0.35)        # un poco de dispersión vertical
		SHOTS.fire(get_tree(), from, d, float(st.damage), self, exclude, {"penetration": st.penetration, "range": float(st.get("range", 0.0)),
			"pellets": int(st.pellets), "ammo": w.ammo_type, "ammo_fx": w.ammo_fx, "speed": float(st.speed)})
	recoil_angle = minf(recoil_angle + deg_to_rad(float(st.recoil)) * (0.6 if crouching else 1.0), deg_to_rad(14.0))
	Fx.muzzle(w.muzzle_world(), dirv)
	Sfx.play(str(st.sound), from, -14.0 if st.get("suppressed", false) else 0.0, 1.25 if st.get("suppressed", false) else 1.0, float(st.noise), self)
	shot_fired.emit(-1, w)
	if is_player:
		TimeFx.shake(0.03 + float(st.recoil) * 0.006)

# ---------------------------------------------------------------- visual

## Sector (0 = adelante, 1 = adelante-derecha, 2 = derecha, 3 = atrás-derecha, 4 = atrás, 5.. = lado izquierdo) del movimiento respecto de hacia dónde mira el cuerpo.
func _sector() -> int:
	var v := Vector3(velocity.x, 0.0, velocity.z)
	var fwd := aim_world()
	var right := fwd.cross(Vector3.UP)
	var ang := atan2(v.dot(right), v.dot(fwd))
	return posmod(roundi(ang / (PI * 0.25)), 8)

const SUF := ["f", "fr", "r", "br", "b", "bl", "l", "fl"]

func _loco_anim() -> Array:
	var v := Vector3(velocity.x, 0.0, velocity.z)
	var aspeed := v.length()
	var w := weapon()
	var pistol := w != null and w.is_pistol
	if crouching:
		if aspeed < 0.12:
			return ["crouch_aim" if w else "crouch_idle", 1.0]
		return ["cwalk_" + SUF[_sector()], clampf(aspeed / 1.0, 0.5, 1.4)]
	if injuries.leg_broken:
		if aspeed < 0.12:
			return ["injured_idle" if w == null else ("pistol_idle" if pistol else "idle_aim"), 1.0]
		var fwd := _sector() in [0, 1, 7]
		var iw := "injured_walk_f" if fwd else "injured_walk_b"
		return [iw, clampf(aspeed / float(CLIP_SPEED[iw]), 0.5, 1.4)]
	if aspeed < 0.12:
		if w:
			return ["pistol_idle" if pistol else "idle_aim", 1.0]
		return ["knife_idle" if current == "knife" else "idle", 1.0]
	var sec := _sector()
	var n: String
	if gait == "sneak" and not crouching:
		# silueta baja, paso corto, caminando apuntando (las manos las pone el IK del arma): adelante / de lado; de espaldas no hay clip propio → paso corto de siempre
		if sec in [0, 1, 7]:
			n = "sneak_f"
		elif sec in [2, 3]:
			n = "sneak_r"
		elif sec in [5, 6]:
			n = "sneak_l"
		else:
			n = "walk_b"
		return [n, clampf(aspeed / 0.9, 0.5, 1.4)]
	if gait == "run":
		n = "run_" + SUF[sec]
		return [n, clampf(aspeed / float(CLIP_SPEED.get(n, 3.3)), 0.6, 1.4)]
	n = "walk_" + SUF[sec]
	var ref: float = float(CLIP_SPEED.get(n, STRAFE_SPEED))
	return [n, clampf(aspeed / ref, 0.45, 1.5)]

## Desplazamiento lateral (m) del cuerpo al asomarse hacia un costado, en el mundo.
func _lean_vec() -> Vector3:
	return aim_world().cross(Vector3.UP) * (_lean * Opt.inclina)

func _update_visual(delta: float) -> void:
	if model == null:
		return
	if _action_anim == "" and state in [State.GROUND, State.AIR]:
		var la := _loco_anim()
		if lab_anim != "":
			la = [lab_anim, lab_speed]
		_play(la[0], 0.2, la[1])
	# el cuerpo mira hacia donde apunta (sin arma: hacia donde camina)
	var look := aim_world()
	var w := weapon()
	if w == null and velocity.length() > 0.5:
		look = Vector3(velocity.x, 0, velocity.z).normalized()
	var target_yaw := atan2(look.x, look.z)
	_yaw = lerp_angle(_yaw, target_yaw, clampf(delta * 14.0, 0.0, 1.0))
	_lean = move_toward(_lean, clampf(lean_in, -1.0, 1.0) if state == State.GROUND else 0.0, delta * 2.0)
	_lean_ray_cd -= delta
	if _lean_ray_cd <= 0.0:                      # fusil contra una pared: el cuerpo se echa hacia atrás para que el cañón no la atraviese
		_lean_ray_cd = 0.05
		var o := global_position + Vector3(0, 1.2, 0) + _lean_vec()
		var hit := _ray(o, o + aim_world() * (WEAPON_LEN + 0.15), 1)
		_push = 0.0 if hit.is_empty() else clampf(WEAPON_LEN + 0.1 - (hit.position as Vector3).distance_to(o), 0.0, 0.7)
	model.basis = Basis(Vector3.UP, _yaw)                # el cuerpo y los pies no se mueven: sólo se inclina el TRONCO (ik.spine_roll)
	var want_pos := _lean_vec() - aim_world() * _push
	want_pos = Vector3(want_pos.x, 0.0, want_pos.z)
	model.position = model.position.lerp(want_pos, clampf(delta * 14.0, 0.0, 1.0))
	var aiming := w != null and not lab_free and not menu_pose and state in [State.GROUND, State.AIR] and _action_anim == "" and not w.reloading
	_ik_w = move_toward(_ik_w, 1.0 if aiming else 0.0, delta * 6.0)
	_update_laser(w, aiming and _ik_w > 0.6)
	if state == State.DEAD:
		_ik_w = 0.0
	var mb := model.global_basis.orthonormalized()
	ik.body_fwd = mb.z
	ik.body_right = -mb.x
	ik.body_up = Vector3.UP
	if w and _ik_w > 0.001:
		ik.weapon_target = _weapon_target(w)
		ik.weapon_aim_dir = fire_dir()
		ik.weapon_butt = w.butt
		ik.weapon_aim_facing = 1.0
		ik.weapon_target_w = _ik_w
		ik.spine_pitch = 0.0
		ik.head_pitch = 0.0
		ik.left_grip_weight = 1.0
		ik.shoulder_open = deg_to_rad(10.0) * _ik_w
	else:
		ik.weapon_aim_dir = Vector3.ZERO
		ik.weapon_target_w = 0.0
		ik.spine_pitch = 0.0
		ik.head_pitch = 0.0
	ik.spine_roll = _lean * deg_to_rad(30.0)
	ik.head_roll = _lean * deg_to_rad(6.0)
	ik.enabled_arms = w != null and state != State.DEAD and not lab_free
	if w and not ik.enabled_arms and state != State.DEAD:
		_stow_weapon(w, mb)

## Láser del fusil: línea roja desde la boca del cañón hasta lo primero que toca, en la dirección REAL del disparo (3D, no en el plano z = 0).
func _update_laser(w: Firearm, on: bool) -> void:
	if BulletTime.closeup_active or not laser_enabled:
		on = false
	if laser == null:
		laser = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.02, 0.02, 1.0)
		laser.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(1.0, 0.06, 0.03, 0.8) if is_player else Color(1.0, 0.55, 0.05, 0.5)
		laser.material_override = m
		laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laser.top_level = true
		laser.set_meta("no_tech", true)
		add_child(laser)
		laser_dot = MeshInstance3D.new()
		laser_dot.set_meta("no_tech", true)
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.radial_segments = 8
		sm.rings = 4
		laser_dot.mesh = sm
		var dm := m.duplicate() as StandardMaterial3D
		dm.albedo_color.a = 1.0
		laser_dot.material_override = dm
		laser_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laser_dot.top_level = true
		add_child(laser_dot)
	var show := on and w != null and Settings.laser and state != State.DEAD and (is_player or Settings.laser_enemies) and not TimeFx.active
	laser.visible = show
	laser_dot.visible = show
	if not show:
		return
	var from := w.muzzle_world()
	var d := fire_dir()
	var to := from + d * 40.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8)
	q.collide_with_areas = true
	q.exclude = hitbox_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		to = hit.position
	var seg := to - from
	var l := maxf(seg.length(), 0.01)
	laser.global_transform = Transform3D(Basis.looking_at(seg / l, Vector3.UP).scaled_local(Vector3(1, 1, l)), from + seg * 0.5)
	laser_dot.global_position = to
	laser_dot.visible = not hit.is_empty()

func _die(info: Dictionary) -> void:
	super._die(info)
	_cap.disabled = false
