extends Node
## Rivales alrededor de la cámara en la torre, con y sin `por_puertas`: misma imagen, menos dibujos. PISO=3 SEM=2 xvfb-run -a godot --rendering-driver opengl3 --resolution 800x360 --path . tests/visibles_gente.tscn
const GameS := preload("res://systems/core/c90_game.gd")
var g
func _w(n): for i in n: await get_tree().process_frame
func _ready() -> void:
	seed(5)
	g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"; g.map_id = "nightfall"; g.map_variante = "12:77"
	g.modo = "incursion"; g.modo_n = 0
	add_child(g)
	g.partida.sin_premio = true
	g.controller.set_physics_process(false)
	g.partida.set_process(false); g.partida.set_physics_process(false)
	await _w(4)
	g.set_process(false); g.hud_layer.visible = false; g.player.visible = false
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; cam.fov = 64; cam.near = .05; cam.far = 600; add_child(cam); cam.make_current()
	var rg := RandomNumberGenerator.new(); rg.seed = int(OS.get_environment("SEM"))
	var k := int(OS.get_environment("PISO"))
	var en := []
	for a in get_tree().get_nodes_in_group("enemies"): if a != g.player: en.append(a)
	en = en.slice(0, 5)
	for a in get_tree().get_nodes_in_group("enemies"): a.process_mode = Node.PROCESS_MODE_DISABLED
	g.map.set_focus(Vector3(0, k * g.map.ALTO, 0)); g.map.enfocar(k, true); g.map._escalera = false; g.map.set_process(false)
	await _w(3)
	var S := []; var mal := 0; var n := 0; var t0 := Time.get_ticks_msec()
	while n < 14 and Time.get_ticks_msec() - t0 < 45000:
		var s = g.map._pisos[k][rg.randi() % g.map._pisos[k].size()]; var P: PackedVector3Array = s.mod.nav.p; var p: Vector3 = s.xf * P[rg.randi() % P.size()]
		if absf(p.y - k * g.map.ALTO) > .2 or (absf(p.x) < 3.6 and absf(p.z) > 9.6): continue
		n += 1
		cam.global_position = p + Vector3(0, 1.62, 0); cam.rotation = Vector3(rg.randf_range(-.2, .15), rg.randf() * TAU, 0)
		var cer := []
		for q in g.map._pisos[k]:
			for z in q.mod.nav.p:
				var w: Vector3 = q.xf * z
				var d := Vector2(w.x - p.x, w.z - p.z).length()
				if d > 1.5 and d < 6.8 and absf(w.y - p.y) < .3 and (w - p).normalized().dot(-cam.global_basis.z) > 0.4: cer.append(w)
		for a in en:
			a.global_position = cer[rg.randi() % cer.size()] if cer.size() else Vector3(0, -500, 0)
			a.set_meta("vis_t", -99999)
		if n % 3 == 0 and s.puertas.size():
			var dd = s.puertas[rg.randi() % s.puertas.size()]; dd._rotate_to(0.0 if dd.is_open() else 95.0, .3); await get_tree().create_timer(.4).timeout
		await get_tree().physics_frame; await get_tree().physics_frame
		g.luz_viva.process_mode = Node.PROCESS_MODE_INHERIT; g.map.por_puertas = false
		for a in en: a.visible = true
		await get_tree().create_timer(1.3).timeout
		g.luz_viva.process_mode = Node.PROCESS_MODE_DISABLED
		var f := []; var im := []
		for m in 2:
			g.map.por_puertas = m == 1; g.map._rehacer = true
			await _w(2)
			for a in en: a.set_meta("vis_t", -99999); a.visible = false; a.set_meta("tapado", false)
			g._update_vision(); g._update_vision()
			await _w(1); await RenderingServer.frame_post_draw
			f.append_array([RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), en.filter(func(a): return a.visible).size()]); im.append(get_viewport().get_texture().get_image()); im[-1].convert(Image.FORMAT_RGB8)
		var x: PackedByteArray = im[0].get_data(); var y: PackedByteArray = im[1].get_data(); var dif := 0
		if x != y: for b in range(0, x.size(), 3): dif += int(absi(x[b] - y[b]) + absi(x[b + 1] - y[b + 1]) + absi(x[b + 2] - y[b + 2]) > 12)
		if dif > 0:
			print("  distinto ", dif, " en ", cam.global_position, cam.rotation, " vistos ", f[2], "→", f[5])
			if dif > 20: mal += 1; im[0].save_png("user://g%d_%d_a.png" % [k, n]); im[1].save_png("user://g%d_%d_b.png" % [k, n])
		S.append(f)
	var M := func(c): return S.reduce(func(a, f): return a + f[c], 0.0) / S.size()
	print("GENTE piso %d · %d vistas · dibujos %.1f→%.1f · tri %.0f→%.0f · rivales dibujados %.1f→%.1f · distintas %d" % [k, S.size(), M.call(0), M.call(3), M.call(1), M.call(4), M.call(2), M.call(5), mal])
	get_tree().quit()
