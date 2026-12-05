class_name CampaignExterior
extends Node3D
## Exterior del capítulo 1 (x < 0): suelo, reja al fondo, árboles, arbustos y un auto. Árboles, arbustos y auto son
## COBERTURAS DE VISTA (capa 128): no frenan a nadie, sólo tapan los rayos de vista de los guardias (BotBrain.VISION_MASK).
## El tronco tapa al que está parado detrás; el arbusto, sólo al que está agachado. El auto tiene alarma (blanco de la mira).

const COVER_LAYER := 128
var car_target: Area3D

func _m(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _mesh(mesh: Mesh, pos: Vector3, m: Material, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _box(size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, pos, m)

func _cover(pos: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = COVER_LAYER
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	sb.add_child(cs)
	sb.position = pos
	sb.add_to_group("vision_cover")
	add_child(sb)

func build(d: Dictionary) -> void:
	var x0 := float(d.x0)
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	ground.set_meta("surface", "dirt")
	var cs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(-x0 + 0.2, 1.0, 6.0)
	cs.shape = gb
	ground.add_child(cs)
	ground.position = Vector3(x0 * 0.5, -0.5, -1.0)
	add_child(ground)
	_box(Vector3(-x0 + 60.0, 1.0, 30.0), Vector3(x0 * 0.5 - 20.0, -0.5, -8.0), _m(Color(0.22, 0.27, 0.2)))
	_box(Vector3(-x0, 0.04, 1.6), Vector3(x0 * 0.5, 0.0, 0.0), _m(Color(0.42, 0.40, 0.36)))        # sendero de grava
	# reja al fondo y pared del predio
	var fence := _m(Color(0.25, 0.26, 0.28), 0.5)
	var fx := float(d.fence[0])
	while fx < float(d.fence[1]):
		_box(Vector3(0.08, 2.4, 0.08), Vector3(fx, 1.2, -3.2), fence)
		fx += 2.5
	_box(Vector3(float(d.fence[1]) - float(d.fence[0]), 0.08, 0.06), Vector3((float(d.fence[0]) + float(d.fence[1])) * 0.5, 2.3, -3.2), fence)
	_box(Vector3(float(d.fence[1]) - float(d.fence[0]), 0.08, 0.06), Vector3((float(d.fence[0]) + float(d.fence[1])) * 0.5, 1.2, -3.2), fence)
	_box(Vector3(-x0, 3.6, 0.4), Vector3(x0 * 0.5, 1.8, -7.0), _m(Color(0.45, 0.44, 0.42)))
	# árboles: tronco + copa de esferas; la copa no tapa (sólo el tronco y la parte baja del follaje)
	var trunk := _m(Color(0.33, 0.24, 0.16))
	var leaf := _m(Color(0.17, 0.33, 0.17))
	var leaf2 := _m(Color(0.22, 0.40, 0.2))
	for x in d.trees:
		var tx := float(x)
		var c := CylinderMesh.new()
		c.top_radius = 0.2
		c.bottom_radius = 0.32
		c.height = 4.2
		_mesh(c, Vector3(tx, 2.1, -0.1), trunk)
		for k in [[0.0, 4.6, 1.9, leaf], [-1.0, 3.9, 1.3, leaf2], [1.1, 4.1, 1.4, leaf2], [0.3, 5.6, 1.4, leaf]]:
			var s := SphereMesh.new()
			s.radius = float(k[2])
			s.height = float(k[2]) * 1.8
			_mesh(s, Vector3(tx + float(k[0]), float(k[1]), -0.3), k[3])
		_cover(Vector3(tx, 1.4, 0.0), Vector3(0.9, 2.8, 0.9))
	# arbustos: tapan al operador agachado (rayos de vista bajos)
	for x in d.bushes:
		var bx := float(x)
		for k in [[-0.5, 0.55, 0.7], [0.3, 0.6, 0.8], [0.8, 0.45, 0.55]]:
			var s := SphereMesh.new()
			s.radius = float(k[2])
			s.height = float(k[2]) * 1.6
			_mesh(s, Vector3(bx + float(k[0]), float(k[1]), 0.35), leaf2)
		_cover(Vector3(bx, 0.62, 0.0), Vector3(1.8, 1.24, 0.9))
	# auto estacionado (alarma)
	var cx := float(d.car)
	var body := _m(Color(0.55, 0.08, 0.07), 0.35)
	_box(Vector3(4.2, 0.8, 1.8), Vector3(cx, 0.65, -0.9), body)
	_box(Vector3(2.3, 0.6, 1.6), Vector3(cx - 0.2, 1.35, -0.9), _m(Color(0.15, 0.18, 0.22), 0.1))
	for wx in [-1.4, 1.4]:
		var w := CylinderMesh.new()
		w.top_radius = 0.36
		w.bottom_radius = 0.36
		w.height = 0.3
		var wm := _mesh(w, Vector3(cx + wx, 0.36, 0.02), _m(Color(0.06, 0.06, 0.06)))
		wm.rotation.x = PI * 0.5
	_cover(Vector3(cx, 0.7, 0.0), Vector3(4.0, 1.4, 0.9))
	car_target = Area3D.new()
	car_target.collision_layer = CampaignTrap.TARGET_LAYER
	car_target.collision_mask = 0
	car_target.monitoring = false
	car_target.set_meta("car", true)
	var ccs := CollisionShape3D.new()
	var cb := BoxShape3D.new()
	cb.size = Vector3(4.2, 1.6, 1.8)
	ccs.shape = cb
	car_target.add_child(ccs)
	car_target.position = Vector3(cx, 0.8, -0.9)
	add_child(car_target)
	# cartel del edificio
	var lab := Label3D.new()
	lab.text = "MERIDIANO"
	lab.font_size = 160
	lab.modulate = Color(0.9, 0.92, 0.95)
	lab.position = Vector3(18.0, 19.8, -1.0)
	add_child(lab)
