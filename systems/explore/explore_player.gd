class_name ExplorePlayer
extends Actor
## Jugador (y base de los bots) del modo «Torre explorable»: primera / tercera persona en un mundo 3D sin el plano z = 0.
## Reutiliza TODO lo del Actor (modelo, animaciones, brazos con IK, arma, anatomía, heridas); cambia el movimiento, el apuntado, el
## disparo, los pasos y la granada. El nodo gira en Y: el «frente» local del Actor (+X, facing = 1) apunta hacia donde se mira.

var look_yaw := 0.0                  ## 0 mira a −Z; crece girando a la izquierda
var look_pitch := 0.0                ## + arriba
var move_in := Vector2.ZERO          ## x: derecha (+) / izquierda (−) · y: adelante (+) / atrás (−), proporcional a lo que se estira el joystick
var want_jump := false
var ads := false
var aim_point := Vector3.ZERO        ## adónde apunta la mira del centro de la pantalla (lo calcula la cámara)
var has_aim_point := false
var first_person := true
var ads_blend := 0.0                 ## 0 = arma en la cadera/hombro · 1 = la mira del arma frente al ojo
var use_target: Node = null          ## lo que se puede USAR ahora (caja, arma del suelo, botiquín…)
var _cut_mats: Array = []
var _step_dist := 0.0
var _was_air := false
var _fall_v := 0.0
var _throw_pending := false

func _ready() -> void:
	free_world = true
	facing = 1.0
	super._ready()
	laser_enabled = false
	# materiales propios de la piel (para recortar el cuerpo propio en primera persona sin tocar a los demás)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as ShaderMaterial
		if m != null and m.shader != null and m.shader.resource_path.ends_with("tech_color_vc.gdshader"):
			var m2 := m.duplicate() as ShaderMaterial
			if m.next_pass is ShaderMaterial:
				m2.next_pass = (m.next_pass as ShaderMaterial).duplicate()
			(mi as MeshInstance3D).material_override = m2
			_cut_mats.append(m2)

func forward() -> Vector3:
	return Vector3(-sin(look_yaw), 0.0, -cos(look_yaw))

func right() -> Vector3:
	return Vector3(cos(look_yaw), 0.0, -sin(look_yaw))

func view_dir() -> Vector3:
	return Vector3(-sin(look_yaw) * cos(look_pitch), sin(look_pitch), -cos(look_yaw) * cos(look_pitch))

func eye_height() -> float:
	return 0.98 if crouching else 1.62

func eye_pos() -> Vector3:
	return global_position + Vector3(0, eye_height(), 0)

func _physics_process(delta: float) -> void:
	_time += delta
	recoil_angle = move_toward(recoil_angle, 0.0, delta * deg_to_rad(18.0))
	rotation.y = look_yaw + PI * 0.5
	aim_dir = Vector2(cos(look_pitch), sin(look_pitch))
	facing = 1.0
	if state != State.DEAD:
		_handle_weapon_input(delta)
		var on_floor := is_on_floor()
		crouching = on_floor and inp.crouch
		var mag := clampf(move_in.length(), 0.0, 1.0)
		var sp := speed_for(mag)
		if crouching:
			sp = minf(sp, CROUCH_MAX)
		elif ads:
			sp = minf(sp, 1.6)
		elif move_in.y < -0.3:
			sp = minf(sp, BACK_MAX)
		var dir := (forward() * move_in.y + right() * move_in.x)
		if dir.length() > 0.01:
			dir = dir.normalized()
		velocity.x = move_toward(velocity.x, dir.x * sp, 30.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * sp, 30.0 * delta)
		if on_floor:
			if _was_air:
				_land()
			velocity.y = 0.0
			if want_jump and not crouching:
				velocity.y = JUMP_V
				Sfx.play("jump_up", global_position, -4.0, 1.0, 5.0, self)
		else:
			velocity.y -= GRAVITY * delta
			_fall_v = velocity.y
		_was_air = not on_floor
		want_jump = false
		state = State.GROUND if on_floor else State.AIR
		move_and_slide()
		_aim_still = _aim_still + delta if move_in.length() < 0.1 else 0.0
		_steps(delta)
	_update_action(delta)
	_find_use_target()
	inp.clear_edges()

func _land() -> void:
	if _fall_v < -9.0:
		Sfx.play("land_hard", global_position, -2.0, 1.0, 14.0, self)
	elif _fall_v < -3.0:
		Sfx.play("land_soft", global_position, clampf(-14.0 - _fall_v * 0.5, -14.0, -4.0), 1.0, 7.0, self)
	_fall_v = 0.0

## Pasos: cada tanto de distancia, con ruido para la IA (correr se oye de lejos, agachado casi nada).
func _steps(delta: float) -> void:
	var sp := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or sp < 0.4:
		return
	_step_dist += sp * delta
	var stride := 0.62 if crouching else (0.95 if sp < 3.0 else 1.25)
	if _step_dist < stride:
		return
	_step_dist = 0.0
	var loud := clampf(sp / 5.0, 0.0, 1.0)
	var noise := lerpf(1.5, 15.0, loud) * (0.35 if crouching else 1.0)
	var vol := lerpf(-20.0, -7.0, loud) - (6.0 if crouching else 0.0)
	var snd := "fs_concrete"
	if crouching:
		snd = "fs_sneak"
	elif global_position.y > 0.4 and global_position.y < ExploreMap.FH - 0.3:
		snd = "fs_metal"                          # en las escaleras
	elif (int(global_position.x / 6.0) + int(global_position.z / 6.0)) % 3 == 0:
		snd = "fs_tile"
	Sfx.play(snd, global_position, vol, 1.0 + (0.08 if loud > 0.8 else 0.0), noise, self)
	noise_made.emit(noise)

## Lo que se puede usar (cajas, armas del suelo, botiquines): el más cercano al frente a menos de 2,2 m.
func _find_use_target() -> void:
	var best: Node = null
	var bd := 2.2
	for n in get_tree().get_nodes_in_group("explore_use"):
		if not is_instance_valid(n) or not n.has_method("can_use") or not n.can_use():
			continue
		var p: Vector3 = (n as Node3D).global_position
		var d := p.distance_to(global_position + Vector3(0, 0.9, 0))
		if d < bd:
			bd = d
			best = n
	use_target = best

func use_pressed() -> void:
	if use_target != null and is_instance_valid(use_target):
		use_target.use(self)

func _process(delta: float) -> void:
	var w0 := weapon()
	var to_eye: bool = ads and first_person and state != State.DEAD and w0 != null and str(Sights.info(w0).type) != "dot"
	ads_blend = move_toward(ads_blend, 1.0 if to_eye else 0.0, delta * 7.0)
	_update_ads_pose()
	_update_visual(delta)
	# primera persona: se recorta el cuerpo propio (cabeza y torso) alrededor del eje; en tercera se ve entero
	var c := get_global_transform_interpolated().origin
	var fwd := forward() * 0.04
	var on := 1.0 if first_person and is_player else 0.0
	for m in _cut_mats:
		var sm := m as ShaderMaterial
		sm.set_shader_parameter("fp_on", on)
		sm.set_shader_parameter("fp_cut", Vector4(c.x - fwd.x, c.z - fwd.z, 0.3, 0.32))
		if sm.next_pass:
			(sm.next_pass as ShaderMaterial).set_shader_parameter("fp_on", on)
			(sm.next_pass as ShaderMaterial).set_shader_parameter("fp_cut", Vector4(c.x - fwd.x, c.z - fwd.z, 0.3, 0.32))

## Al apuntar en primera persona el arma se lleva al ojo: el punto de mira (holográfica, alza o visor) queda sobre la línea de la
## vista, con la culata hacia el hombro. ArmIK interpola hacia esta pose (ads_override_w).
func _update_ads_pose() -> void:
	var w := weapon()
	if w == null or ik == null:
		return
	if ads_blend > 0.001:
		var d := fire_dir()
		var b := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.97 else right())
		var eye := eye_pos() + d * 0.02
		var eye_local: Vector3 = Sights.info(w).eye
		ik.ads_override = Transform3D(b, eye - b * eye_local)
	ik.ads_override_w = ads_blend

## Dirección de disparo: de la boca del arma hacia el punto que marca la mira del centro de la pantalla (converge en 1.ª y en 3.ª).
func fire_dir() -> Vector3:
	var w := weapon()
	var d := view_dir()
	if has_aim_point and w != null:
		var m := w.muzzle_world()
		var to := aim_point - m
		if to.length() > 1.5 and to.normalized().dot(d) > 0.6:
			d = to.normalized()
	if recoil_angle != 0.0:
		d = d.rotated(right(), recoil_angle)
	return d

func _loco_anim() -> Array:
	var h := Vector2(velocity.x, velocity.z)
	var aspeed := h.length()
	var fwd := h.dot(Vector2(forward().x, forward().z)) >= -0.05 or aspeed < 0.05
	var w := weapon()
	var pistol := w != null and w.is_pistol
	if state == State.AIR:
		return ["jump_loop" if velocity.y > -4.0 else "falling", 1.0]
	if crouching:
		if aspeed < 0.12:
			return ["crouch_aim" if w else "crouch_idle", 1.0]
		var c := "cwalk_f" if fwd else "cwalk_b"
		return [c, aspeed / CLIP_SPEED[c]]
	if aspeed < 0.12:
		if w:
			return ["pistol_idle" if pistol else "idle_aim", 1.0]
		return ["idle", 1.0]
	var base := "walk"
	if aspeed >= 2.3:
		base = "run"
	if aspeed >= 4.4 and fwd:
		base = "sprint"
	var n := ("pistol_" if pistol and base != "sprint" else "") + base + ("_f" if fwd else "_b")
	if not CLIP_SPEED.has(n):
		n = base + ("_f" if fwd else "_b")
	return [n, clampf(aspeed / float(CLIP_SPEED.get(n, 1.4)), 0.45, 1.7)]

func _shoot(w: Firearm) -> void:
	var st := w.stats
	var from := w.muzzle_world()
	# si la boca del arma quedó metida en una pared, el disparo sale desde el pecho (el arma no atraviesa paredes)
	var chest := global_position + Vector3(0, 1.35 if not crouching else 0.95, 0)
	var wall := _ray(chest, from, 1)
	if not wall.is_empty():
		from = (wall.position as Vector3) - view_dir() * 0.05
	var exclude := hitbox_rids()
	var first := -1
	var move_k := clampf(Vector2(velocity.x, velocity.z).length() / 4.0, 0.0, 1.0)
	var settle := clampf(_aim_still / 0.35, 0.0, 1.0)
	var chaos := clampf(move_k * 1.2 + (1.0 - settle) * 0.5, 0.0, 1.5) * (0.45 if ads else 1.0)
	var base_dir := fire_dir()
	var side := base_dir.cross(Vector3.UP).normalized()
	var up := side.cross(base_dir).normalized()
	for n in int(st.pellets):
		var spread := deg_to_rad(float(st.spread)) * (0.6 if crouching else 1.0) * (1.0 + chaos * 2.2) * injuries.aim_penalty() * aim_error
		var d := base_dir.rotated(side, randf_range(-spread, spread) * 0.5).rotated(up, randf_range(-spread, spread) * 0.5)
		if Ballistics.instance:
			var idx := Ballistics.instance.fire(from, d, float(st.speed), float(st.damage), self, exclude,
				{"penetration": st.penetration, "drag": st.drag, "ricochet": st.ricochet, "range": float(st.get("range", 0.0)),
					"pellets": int(st.pellets), "ammo": w.ammo_type, "ammo_fx": w.ammo_fx})
			if first < 0:
				first = idx
	recoil_angle = minf(recoil_angle + deg_to_rad(float(st.recoil)) * (0.6 if crouching else 1.0) * (0.6 if ads else 1.0), deg_to_rad(10.0))
	Fx.muzzle(w.muzzle_world(), base_dir)
	Sfx.play(str(st.sound), from, -14.0 if st.get("suppressed", false) else 0.0, 1.25 if st.get("suppressed", false) else 1.0, float(st.noise), self)
	shot_fired.emit(first, w)
	if is_player:
		TimeFx.shake(0.04 + float(st.recoil) * 0.01)

var aim_error := 1.0                 ## multiplicador de dispersión (los bots lo suben para fallar más)

# ------------------------------------------------------------------ granada (3D, con la animación)

func throw_grenade_3d() -> void:
	if grenades.get(grenade_kind, 0) <= 0 or _throw_pending or state == State.DEAD:
		return
	_throw_pending = true
	var kind := grenade_kind
	Sfx.play("grenade_pin", global_position + Vector3.UP * 1.4, -6.0, 1.0, 4.0, self)
	_action("throw_grenade", 2.2, func():
		_throw_pending = false
		, [[0.58, func(): _release_grenade_3d(kind)]])

func _release_grenade_3d(kind: String) -> void:
	if grenades.get(kind, 0) <= 0:
		return
	grenades[kind] -= 1
	Sfx.play("grenade_throw", eye_pos(), -2.0, 1.0, 6.0, self)
	var d := view_dir()
	var o := eye_pos() + d * 0.55 + right() * 0.2 + Vector3(0, -0.25, 0)
	Grenade.spawn(get_parent(), kind, o, d * 11.5 + Vector3(0, 2.0, 0) + Vector3(velocity.x, 0, velocity.z) * 0.6, self, true)
