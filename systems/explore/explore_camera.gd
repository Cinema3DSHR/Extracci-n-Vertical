class_name ExploreCamera
extends SideCamera
## Cámara del modo explorable: primera persona (desde los ojos, se ve el arma) o tercera persona de costado sobre el hombro.
## Respeta paredes (la tercera persona se acerca si hay algo detrás) y presta la cámara a BulletTime (override_target).

var third := false
var _ads_k := 0.0
var _hid_weapon: Firearm
var sight_info := {}                     ## mira del arma en mano al apuntar (Sights.info)
var player: ExplorePlayer

func _ready() -> void:
	near = 0.05
	far = 90.0
	fov = 75.0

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
	var eye := player.global_position + Vector3(0, player.eye_height(), 0)
	var want_fov := 75.0 if not third else (50.0 if player.ads else 62.0)
	if not third and player.ads and not sight_info.is_empty():
		want_fov = float(sight_info.fov)
	elif third and not player.ads:
		want_fov = 62.0
	fov = lerpf(fov, want_fov, clampf(rd * 10.0, 0.0, 1.0))
	var pos: Vector3
	if not third:
		pos = eye + vd * 0.16
		# mirando por la mira: la cámara se sube a la línea de puntería del arma (por encima del riel, detrás de la mira trasera)
		var w := player.weapon()
		if player.ads and w != null:
			sight_info = Sights.info(w)                 # la mira del arma se lleva al ojo (ExplorePlayer._weapon_target)
			_ads_k = move_toward(_ads_k, 1.0, rd * 6.0)
			if str(sight_info.type) == "scope" and _ads_k > 0.85:
				w.visible = false                    # por el visor no se ve el arma
				_hid_weapon = w
		else:
			_ads_k = move_toward(_ads_k, 0.0, rd * 8.0)
		if _hid_weapon != null and (not player.ads or w != _hid_weapon):
			if is_instance_valid(_hid_weapon):
				_hid_weapon.visible = true
			_hid_weapon = null
	else:
		var side := 0.45 if player.ads else 0.7
		var back := 1.25 if player.ads else 2.0
		pos = eye + Vector3(0, 0.12, 0) + player.right() * side - vd * back
		var q := PhysicsRayQueryParameters3D.create(eye + player.right() * side * 0.5, pos, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			pos = (hit.position as Vector3) + (eye - (hit.position as Vector3)).normalized() * 0.12
	global_position = pos
	look_at(pos + vd, Vector3.UP)
	# punto que marca el centro de la pantalla
	var q2 := PhysicsRayQueryParameters3D.create(pos, pos + vd * 80.0, 1 | 4)
	q2.collide_with_areas = true
	q2.exclude = player.hitbox_rids() + [player.get_rid()]
	var h2 := get_world_3d().direct_space_state.intersect_ray(q2)
	player.aim_point = (h2.position as Vector3) if not h2.is_empty() else pos + vd * 80.0
	player.has_aim_point = true
