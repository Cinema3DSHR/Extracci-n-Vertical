extends Actor
## LA FIGURA QUIETA DEL MENÚ (portada, PREPARAR EQUIPO, ALIJO): el operador parado, con el arma al hombro apuntando al frente o con los brazos al costado.

## Hacia dónde apunta (x = al frente, y = arriba): en la portada, el arma baja porque está esperando.
func fire_dir() -> Vector3:
	return Vector3(aim_dir.x, aim_dir.y, 0.0).normalized()

func _physics_process(delta: float) -> void:
	_time += delta
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	move_and_slide()

func _process(delta: float) -> void:
	if model == null:
		return
	var w := weapon()
	_play("pistol_idle" if w != null and w.is_pistol else ("idle_aim" if w != null else "idle"), 0.2)
	model.rotation.y = PI * 0.5
	_ik_w = move_toward(_ik_w, 1.0 if w != null else 0.0, delta * 6.0)
	var mb := model.global_basis.orthonormalized()
	ik.body_fwd = mb.z
	ik.body_right = -mb.x
	ik.body_up = Vector3.UP
	ik.enabled_arms = w != null
	if w == null or _ik_w <= 0.001:
		ik.weapon_aim_dir = Vector3.ZERO
		ik.weapon_target_w = 0.0
		ik.spine_pitch = 0.0
		ik.head_pitch = 0.0
		return
	# culata en el hombro (fusiles) o brazos estirados (pistola)
	var d := fire_dir()
	var b := Basis.looking_at(d, Vector3.UP)
	var r := ik.shoulder_world(true)
	if w.is_pistol:
		ik.weapon_target = Transform3D(b, (r + ik.shoulder_world(false)) * 0.5 + Vector3(0, -0.05, 0) + d * 0.48 - b * w.grip)
	else:
		ik.weapon_target = Transform3D(b, r + d * 0.06 + Vector3(0, -0.03, 0) - b * w.butt)
	ik.weapon_aim_dir = d
	ik.weapon_butt = w.butt
	ik.weapon_aim_facing = 1.0
	ik.weapon_target_w = _ik_w
	ik.left_grip_weight = 1.0
	ik.shoulder_open = deg_to_rad(10.0) * _ik_w
	# el tronco acompaña al arma y la cabeza un poco menos
	var alza := asin(clampf(d.y, -1.0, 1.0))
	ik.spine_pitch = alza * (0.5 + 0.2 * absf(alza) / deg_to_rad(80.0)) * _ik_w
	ik.head_pitch = alza * 0.25 * _ik_w
