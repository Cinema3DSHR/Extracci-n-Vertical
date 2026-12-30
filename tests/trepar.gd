extends Node
## TREPAR nunca deja al operador adentro de un piso o de un mueble: se para frente a todo lo que se pueda trepar y mira dónde termina.
##   godot --headless --path . --fixed-fps 60 tests/trepar.tscn -- [mapa] [saltos]
const GameS := preload("res://systems/core/c90_game.gd")
const PASOS := preload("res://systems/audio/c90_pasos.gd")

func _ready() -> void:
	seed(5)
	var ar := OS.get_cmdline_user_args()
	var id: String = ar[0] if ar.size() > 0 else "mer_expreso"
	var tope := int(ar[1]) if ar.size() > 1 else 60
	var g = GameS.new()
	g.map_script = preload("res://systems/map/cual.gd").de(id)
	g.map_estilo = "mapa"
	g.map_id = id
	g.modo = "duelo"
	g.modo_n = 2
	add_child(g)
	if not g.armada:
		await g.lista
	g.partida.sin_premio = true
	for b in g.partida.gente:
		b.a.process_mode = Node.PROCESS_MODE_DISABLED
	g.partida.set_physics_process(false)
	g.partida.set_process(false)
	g.controller.set_physics_process(false)
	var a = g.player
	a.process_mode = Node.PROCESS_MODE_INHERIT
	a.max_health = 1e6
	a.health = 1e6
	for k in 20:
		await get_tree().physics_frame
	var esp: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	var adentro := func(p: Vector3) -> bool:
		var q := PhysicsPointQueryParameters3D.new()
		q.position = p + Vector3(0, 0.8, 0)
		q.collision_mask = 1
		return not esp.intersect_point(q, 1).is_empty()
	var c: Vector3 = a.global_position
	var rc: Array = [c.x - 32, c.z - 32, c.x + 32, c.z + 32]
	for r in ["res://assets/mapas/nightfall/%s/juego.json" % id, "res://assets/mapas/%s/juego.json" % id]:
		if FileAccess.file_exists(r):
			rc = JSON.parse_string(FileAccess.get_file_as_string(r)).get("rect", rc)
			break
	var hechos := 0
	var suben := 0
	var mal := 0
	for i in 60000:
		if hechos >= tope:
			break
		var x := randf_range(rc[0], rc[2])
		var z := randf_range(rc[1], rc[3])
		var y := PASOS.altura(x, z, c.y + 0.6)
		var p := Vector3(x, y, z)
		if absf(y - c.y) > 2.5 or adentro.call(p) or absf(PASOS.altura(x, z, c.y + 0.61) - y) > 0.005:
			continue
		var d := Vector3.FORWARD.rotated(Vector3.UP, randi() % 8 * PI / 4.0)
		if esp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.55, 0), p + Vector3(0, 0.55, 0) + d * 0.85, 1)).is_empty():
			continue
		a.global_position = p
		a.velocity = Vector3.ZERO
		a.aim_dir = Vector2(d.x, -d.z)
		if a.aim_world().dot(d) < 0.99:
			a.aim_dir = Vector2(d.x, d.z)
		if not a.vault_window():
			continue
		hechos += 1
		for k in 130:
			await get_tree().physics_frame
		var f: Vector3 = a.global_position
		suben += 1 if f.y > y + 0.3 else 0
		var enc := PASOS.altura(f.x, f.z, f.y + 1.0)                 # devuelve lo que se le pasa si ahí no hay ningún piso
		if adentro.call(f) or (enc > f.y + 0.3 and absf(enc - f.y - 1.0) > 0.001) or a.collision_mask == 0:      # en un mueble, o debajo de un piso
			mal += 1
			if mal < 6:
				print("  FALLA desde %s hacia %s termina en %s (piso %.2f, encima %.2f, adentro %s, choque %d)" % [p, d, f, PASOS.altura(f.x, f.z, f.y), PASOS.altura(f.x, f.z, f.y + 1.0), adentro.call(f), a.collision_mask])
	print("TREPAR %s: %d hechos, %d subiendo a otro nivel, %d fallas" % [id, hechos, suben, mal])
	get_tree().quit(mal)
