class_name ExploreCamera
extends SideCamera
## Cámara del modo explorable: primera persona (desde los ojos; el arma se lleva al ojo al apuntar) o tercera persona de costado
## sobre el hombro. Respeta paredes y presta la cámara a la cámara de muerte (override_target). Se actualiza cada cuadro de
## dibujo con la posición INTERPOLADA del jugador (sin tirones aunque los FPS no sean 60).

var third := false
var player: ExplorePlayer
var sight_info := {}                     ## mira del arma en mano al apuntar (Sights.info)
var _ads_k := 0.0
var _hid_weapon: Firearm
var _shake_k := 0.0

func _ready() -> void:
	near = 0.05
	far = float(ExploreConfig.get_v("far"))
	fov = float(ExploreConfig.get_v("fov"))
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	third = bool(ExploreConfig.get_v("third"))
	TimeFx.shake_requested.connect(func(a: float): _shake_k = minf(_shake_k + a, 1.0))

func toggle_view() -> void:
	third = not third

func _process(delta: float) -> void:
	var rd := minf(delta / maxf(Engine.time_scale, 0.05), 0.05)
	if override_active:
		global_position = global_position.lerp(override_pos, clampf(rd * 4.0, 0.0, 1.0))
		_look = _look.lerp(override_look, clampf(rd * 6.0, 0.0, 1.0))
		fov = lerpf(fov, override_fov, clampf(rd * 3.0, 0.0, 1.0))
		look_at(_look, Vector3.UP)
		return
	if player == null or not is_instance_valid(player):
		return
	player.first_person = not third
	var vd := player.view_dir()
	var base := player.get_global_transform_interpolated().origin
	var eye := base + Vector3(0, player.eye_height(), 0)
	var fov0 := float(ExploreConfig.get_v("fov"))
	var want_fov := fov0 if not third else fov0 - 12.0
	var w := player.weapon()
	var pos: Vector3
	if not third:
		pos = eye + vd * 0.1
		if player.ads and w != null:
			sight_info = Sights.info(w)                 # la mira del arma se lleva al ojo (ExplorePlayer)
			_ads_k = move_toward(_ads_k, 1.0, rd * 6.0)
			want_fov = lerpf(fov0, float(sight_info.fov), _ads_k)
			if str(sight_info.type) == "scope" and _ads_k > 0.85:
				w.visible = false                    # por el visor no se ve el arma
				_hid_weapon = w
		else:
			_ads_k = move_toward(_ads_k, 0.0, rd * 8.0)
	else:
		_ads_k = 0.0
		if player.ads:
			want_fov -= 12.0
		var side := 0.45 if player.ads else 0.7
		var back := 1.25 if player.ads else 2.0
		pos = eye + Vector3(0, 0.12, 0) + player.right() * side - vd * back
		var q := PhysicsRayQueryParameters3D.create(eye + player.right() * side * 0.5, pos, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			pos = (hit.position as Vector3) + (eye - (hit.position as Vector3)).normalized() * 0.12
	if _hid_weapon != null and (not player.ads or w != _hid_weapon or third):
		if is_instance_valid(_hid_weapon):
			_hid_weapon.visible = true
		_hid_weapon = null
	fov = lerpf(fov, want_fov, clampf(rd * 10.0, 0.0, 1.0))
	var off := Vector3.ZERO
	if _shake_k > 0.001:
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake_k * 0.012
		_shake_k = move_toward(_shake_k, 0.0, rd * 2.5)
	global_position = pos + off
	look_at(pos + vd, Vector3.UP)
	# punto que marca el centro de la pantalla
	var q2 := PhysicsRayQueryParameters3D.create(pos, pos + vd * 80.0, 1 | 4)
	q2.collide_with_areas = true
	q2.exclude = player.hitbox_rids() + [player.get_rid()]
	var h2 := get_world_3d().direct_space_state.intersect_ray(q2)
	player.aim_point = (h2.position as Vector3) if not h2.is_empty() else pos + vd * 80.0
	player.has_aim_point = true
