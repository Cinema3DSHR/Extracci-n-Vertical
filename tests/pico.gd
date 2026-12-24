extends Node
## Qué tarda la PRIMERA vez (tirones): se provoca cada cosa una por una y se mide.  godot --headless --path . --fixed-fps 30 tests/pico.tscn
func _ready() -> void:
	await preload("res://systems/ui/cargando.gd").calentar()
	var g = preload("res://systems/core/c90_game.gd").new()
	g.map_script = preload("res://systems/map/mapa_horneado.gd")
	g.map_id = "contenedores"
	g.map_estilo = "mapa"
	g.modo = "duelo"
	g.modo_n = 3
	add_child(g)
	for i in 5: await get_tree().process_frame
	g.partida.set_physics_process(false)
	g.partida.set_process(false)
	var v = g.partida.gente.filter(func(b): return b.eq == 2)
	var a = v[0].a
	var p: Vector3 = a.global_position + Vector3(0, 1.2, 0)
	for q in [["tiro", func(): g.partida.yo.a.inp.fire = true],
			["impacto pared", func(): Fx.impact(p, Vector3.UP, "concrete")], ["impacto carne", func(): Fx.impact(p, Vector3.UP, "flesh")],
			["salpicadura", func(): Blood.instance.spray(p, Vector3.FORWARD, true, true)], ["mancha", func(): Blood.instance.stain(p, Vector3.UP, 0.3)],
			["herida", func(): Blood.instance.wound(a, "Spine1", p, Vector3.FORWARD, 1.0)], ["herida 2", func(): Blood.instance.wound(a, "Spine1", p, Vector3.FORWARD, 1.0)],
			["daño", func(): a.take_damage({"damage": 20.0, "type": "bullet", "zone": "torso", "bone": "Spine1", "point": p, "dir": Vector3.FORWARD, "from": g.partida.yo.a})],
			["muerte", func(): a.take_damage({"damage": 900.0, "type": "bullet", "zone": "torso", "bone": "Spine1", "point": p, "dir": Vector3.FORWARD, "from": g.partida.yo.a})],
			["muerte 2", func(): v[1].a.take_damage({"damage": 900.0, "type": "bullet", "zone": "torso", "bone": "Spine1", "point": p, "dir": Vector3.FORWARD, "from": g.partida.yo.a})],
			["volver", func(): g.partida._volver(v[0])]]:
		var t := Time.get_ticks_usec()
		q[1].call()
		var u := Time.get_ticks_usec()
		await get_tree().process_frame
		print("%-16s llamada %6.1f ms · cuadro %6.1f ms" % [q[0], (u - t) / 1000.0, (Time.get_ticks_usec() - u) / 1000.0])
		for i in 6: await get_tree().process_frame
	get_tree().quit()
