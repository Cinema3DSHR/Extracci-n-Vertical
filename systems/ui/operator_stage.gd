class_name OperatorStage
extends SubViewportContainer
## Operador de pie en una plataforma blanca (3D real, como en la Armería): se le pone un arma en la mano o se lo deja sin nada.
## Sirve para la pantalla de equipo y para el panel de heridas. Arrastrar gira la cámara.

var plataforma := true               ## false: parado sobre lo que haya detrás (la portada), sin el disco blanco
var vp: SubViewport
var op: Actor
var _cam: Camera3D
var _yaw := 18.0
var _pitch := 4.0
var _dist := 6.0
var _target := Vector3(0, 0.86, 0)
var _drag := false

func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_PASS

func _ready() -> void:
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	add_child(vp)
	var env := WorldEnvironment.new()
	env.set_meta("no_tech", true)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	env.environment = e
	vp.add_child(env)
	var fl := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(8, 0.4, 8)
	cs.shape = bx
	cs.position.y = -0.2
	fl.add_child(cs)
	vp.add_child(fl)
	var pod := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.95
	cm.bottom_radius = 1.0
	cm.height = 0.1
	cm.radial_segments = 48
	pod.mesh = cm
	pod.position.y = -0.05
	pod.visible = plataforma
	vp.add_child(pod)
	var shadow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.8, 1.8) if plataforma else Vector2(1.5, 1.5)
	shadow.mesh = qm
	shadow.rotation_degrees.x = -90
	shadow.position.y = 0.01
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(0, 0, 0, 0.32 if plataforma else 0.5), Color(0, 0, 0, 0.0)])
	gt.gradient = gr
	sm.albedo_texture = gt
	shadow.material_override = sm
	shadow.set_meta("no_tech", true)
	vp.add_child(shadow)
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_cam.near = 0.05
	vp.add_child(_cam)
	op = Actor.new()
	op.name = "Operador"
	op.character_id = Settings.character_id
	op.team = 0
	op.laser_enabled = false
	vp.add_child(op)
	op.global_position = Vector3(0, 0.05, 0)
	op.facing = 1.0
	op.aim_dir = Vector2(1, 0)
	LinedBake.style_tree(vp)
	_update_cam()

## Pone el arma en la mano (id vacío = sin arma, parado con los brazos al costado).
func hold(weapon_id: String, pz := {}) -> void:
	if op == null:
		return
	for k in op.weapons.keys():
		(op.weapons[k] as Node).queue_free()
	op.weapons.clear()
	if weapon_id == "":
		op.equip("fists")
		return
	var slot := Profile.slot_for(weapon_id)
	var w := op.give_weapon(slot, weapon_id)
	if not pz.is_empty():
		preload("res://systems/actor/piezas.gd").poner(w, pz)
	op.equip(slot)
	op.inp.aim_snap = true
	op.inp.aim = Vector2(1, 0.0)

## Lo da vuelta de a poco hasta ese ángulo (sólo si cambió lo que se quiere mirar).
var _giro := 18.0
func girar(y: float) -> void:
	if absf(y - _giro) < 1.0:
		return
	_giro = y
	var t := create_tween()
	t.tween_method(func(v: float):
		_yaw = v
		_update_cam(), _yaw, y, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _update_cam() -> void:
	if _cam == null:
		return
	var y := deg_to_rad(_yaw)
	var p := deg_to_rad(_pitch)
	_cam.global_position = _target + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * _dist
	_cam.look_at(_target, Vector3.UP)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = (ev as InputEventMouseButton).pressed
	elif ev is InputEventMouseMotion and _drag:
		_yaw -= (ev as InputEventMouseMotion).relative.x * 0.4
		_update_cam()

## Posición en pantalla (dentro de este control) de un punto del mundo del visor.
func project(world_pos: Vector3) -> Vector2:
	return _cam.unproject_position(world_pos) if _cam else Vector2.ZERO

## Acerca la cámara al tronco (para ver las zonas dañadas con rayos X).
func focus(target_y: float, dist: float) -> void:
	_target = Vector3(0, target_y, 0)
	_dist = dist
	_update_cam()

## Mira a un punto del mundo del visor desde cerca (para ver el daño de una zona).
func focus_world(p: Vector3, dist: float) -> void:
	_target = p
	_dist = dist
	_update_cam()
