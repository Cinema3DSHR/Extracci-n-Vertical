extends Node
## ¿Con qué choca un operador parado en un punto? godot --headless --path . tests/choque.tscn -- <mapa> x y z [x y z …]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var g = load("res://systems/core/c90_game.gd").new()
	g.map_script = load("res://systems/map/mapa_horneado.gd")
	g.map_id = a[0]
	g.modo = "practica"
	add_child(g)
	await get_tree().create_timer(0.5).timeout
	var p = g.player
	for i in range(1, a.size() - 2, 3):
		var w := Vector3(float(a[i]), float(a[i + 1]), float(a[i + 2]))
		p.global_position = w
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
		print("PUNTO ", w, "  forma ", p.get_children().filter(func(n): return n is CollisionShape3D).map(func(n): return [n.shape, n.shape.get("radius"), n.shape.get("height"), n.position]))
		for k in 8:
			var d := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0) * 0.25
			var c := KinematicCollision3D.new()
			p.global_position = w
			if p.test_move(p.global_transform, d, c):
				var o = c.get_collider()
				print("   hacia ", (d * 4.0).snapped(Vector3.ONE * 0.1), " choca a ", snappedf(c.get_travel().length(), 0.01), " con ", o.name, " ", (o as CollisionObject3D).collision_layer, " forma ", c.get_collider_shape().shape if c.get_collider_shape() else "?", " en ", c.get_position().snapped(Vector3.ONE * 0.01), " n ", c.get_normal().snapped(Vector3.ONE * 0.01), " ", c.get_collider_shape().shape.get("size") if c.get_collider_shape() else "")
	get_tree().quit()
