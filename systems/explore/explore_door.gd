class_name ExploreDoor
extends Node3D
## Puerta del edificio explorable: corrediza, se abre con un botón (aquí: al acercarse, con luz de estado verde) y tiene
## colisión mientras está cerrada. Las bloqueadas (rojas) no se abren (salidas y el piso de arriba, que todavía no existe).
## Se arma con tres cajas lisas: hoja, marco y luz. Todo en línea + color sólido tenue.

var width := 1.4
var height := 2.4
var axis_x := true                 ## true: la hoja está en un muro a lo largo de X (se desliza en X)
var locked := false
var label := ""
var _leaf: Node3D
var _body: StaticBody3D
var _light: MeshInstance3D
var _open := 0.0
var _mats: Dictionary

func setup(mats: Dictionary) -> void:
	_mats = mats

func _ready() -> void:
	var sz := Vector3(width, height, 0.14) if axis_x else Vector3(0.14, height, width)
	_leaf = Node3D.new()
	add_child(_leaf)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.set_meta("surface", "metal")
	_body.set_meta("thickness_cm", 6.0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	_body.add_child(cs)
	_leaf.add_child(_body)
	_leaf.position.y = height * 0.5
	var mi := ExploreMap.box_mesh(sz, Color(0.78, 0.60, 0.15) if locked else Color(0.46, 0.52, 0.62))
	_leaf.add_child(mi)
	# panel central y ranura de lectura (detalle de puerta futurista, sin picaporte)
	var inset := Vector3(sz.x * 0.8, sz.y * 0.86, sz.z + 0.02) if axis_x else Vector3(sz.x + 0.02, sz.y * 0.86, sz.z * 0.8)
	_leaf.add_child(ExploreMap.box_mesh(inset, Color(0.40, 0.45, 0.54) if not locked else Color(0.70, 0.52, 0.10)))
	# luz de estado junto a la puerta
	_light = ExploreMap.box_mesh(Vector3(0.1, 0.1, 0.05) if axis_x else Vector3(0.05, 0.1, 0.1), Color(0.85, 0.2, 0.2) if locked else Color(0.3, 0.8, 0.45))
	_light.position = Vector3(width * 0.5 + 0.18, 1.35, 0.1) if axis_x else Vector3(0.1, 1.35, width * 0.5 + 0.18)
	add_child(_light)
	# marco
	var f := Color(0.30, 0.34, 0.42)
	var t := 0.1
	if axis_x:
		add_child(ExploreMap.box_mesh(Vector3(t, height, 0.22), f, Vector3(-width * 0.5 - t * 0.5, height * 0.5, 0)))
		add_child(ExploreMap.box_mesh(Vector3(t, height, 0.22), f, Vector3(width * 0.5 + t * 0.5, height * 0.5, 0)))
		add_child(ExploreMap.box_mesh(Vector3(width + t * 2, t, 0.22), f, Vector3(0, height + t * 0.5, 0)))
	else:
		add_child(ExploreMap.box_mesh(Vector3(0.22, height, t), f, Vector3(0, height * 0.5, -width * 0.5 - t * 0.5)))
		add_child(ExploreMap.box_mesh(Vector3(0.22, height, t), f, Vector3(0, height * 0.5, width * 0.5 + t * 0.5)))
		add_child(ExploreMap.box_mesh(Vector3(0.22, t, width + t * 2), f, Vector3(0, height + t * 0.5, 0)))
	add_to_group("explore_doors")

func _physics_process(delta: float) -> void:
	var near := false
	if not locked:
		for a in get_tree().get_nodes_in_group("actors"):
			if is_instance_valid(a) and (a as Node3D).global_position.distance_to(global_position) < 2.4:
				near = true
				break
	_open = move_toward(_open, 1.0 if near else 0.0, delta * 1.6)
	var shift := (width - 0.12) * _open
	_leaf.position = Vector3(shift if axis_x else 0.0, height * 0.5, 0.0 if axis_x else shift)
	_body.collision_layer = 1 if _open < 0.85 else 0
