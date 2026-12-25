extends Node
## La torre de verdad, con y sin `por_puertas`: misma imagen, menos dibujos. Uso: godot --path . tests/visibles_torre.tscn -- <piso> <vistas> <semilla> [carpeta]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var rg := RandomNumberGenerator.new(); rg.seed = int(a[2]); seed(int(a[2]))
	var t = load("res://systems/torre/torre_map.gd").new(); t.variante = "12:77"; add_child(t); t.build(); var k := int(a[0])
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; cam.fov = 75; cam.near = .05; cam.far = 600; add_child(cam); cam.make_current(); t.set_focus(Vector3(0, k * t.ALTO, 0)); t.enfocar(k, true); t.set_process(false)
	for i in 5: await get_tree().process_frame
	var S := []; var mal := 0; var giro := 0; var n := 0
	while n < int(a[1]):
		var s = t._pisos[k][rg.randi() % t._pisos[k].size()]; var P: PackedVector3Array = s.mod.nav.p; var p: Vector3 = P[rg.randi() % P.size()]
		if absf(p.y) > .2: continue
		n += 1; cam.global_position = s.xf * p + Vector3(0, [1.62, 1.10][rg.randi() % 2], 0); cam.rotation = Vector3(rg.randf_range(-.4, .3), rg.randf() * TAU, 0)
		if n % 4 == 0:          # una puerta a medio abrir o a medio cerrar
			var d = s.puertas[rg.randi() % maxi(s.puertas.size(), 1)] if s.puertas.size() else null
			if d != null: d._rotate_to(0.0 if d.is_open() else 95.0, .6); giro += 1; await get_tree().create_timer(.2).timeout; d._tw.pause()
		var f := []; var im := []
		for m in 2:
			t.por_puertas = m == 1
			for ins in t._pisos[k]:          # hoy: las hojas con el pedazo de piso escondido
				for d in ins.puertas:
					var i: int = d.HOJA.get(d._tipo, 1); var mo = t.MOD.de("puertas")
					for q in d._dibujos: q[0].mesh = d._sola(mo, i) if m == 1 else mo.zonas[mo.orden_z[i]].malla
			await get_tree().process_frame; await RenderingServer.frame_post_draw; await get_tree().process_frame; await RenderingServer.frame_post_draw
			f.append_array([RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]); im.append(get_viewport().get_texture().get_image()); im[-1].convert(Image.FORMAT_RGB8)
		var x: PackedByteArray = im[0].get_data(); var y: PackedByteArray = im[1].get_data(); var dif := 0
		if x != y: for b in range(0, x.size(), 3): dif += int(absi(x[b] - y[b]) + absi(x[b + 1] - y[b + 1]) + absi(x[b + 2] - y[b + 2]) > 12)
		if dif > 0: mal += 1; print("  distinto: ", dif, " puntos en ", cam.global_position, " ", cam.rotation)
		if dif > 0:          # ¿qué pieza faltó? se prende de a una
			var L := []
			for ins in t._pisos[k]:
				for q in ins.mallas: if not q[0].visible: L.append([q[0], "%s %s %s" % [ins.mod.id, q[1], ins.mod.zonas[q[1]].n], ins.mod.zonas[q[1]].ambs])
				for d in ins.puertas: if not d.hinge.visible: L.append([d.hinge, "%s puerta %s" % [ins.mod.id, d.reg.c], [d.reg.abierta, d.reg.rota, d.reg.get("giro"), d.reg.lados]])
			for q in L:
				t.get_child(0).que = func(): pass
				q[0].visible = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; var z: Image = get_viewport().get_texture().get_image(); z.convert(Image.FORMAT_RGB8); q[0].visible = false
				if z.get_data() != y: print("  distinto: faltaba ", q[1], " ", q[2])
			t.get_child(0).que = t._recortar
		if a.size() > 3 and (dif > 0 or n == 3): im[0].save_png("%s/%d_%d_a.png" % [a[3], k, n]); im[1].save_png("%s/%d_%d_b.png" % [a[3], k, n])
		S.append(f)
	var q := func(c: int) -> String: var l := S.map(func(f): return f[c]); l.sort(); return "%.1f (%d)" % [l.reduce(func(u, v): return u + v, 0) / float(l.size()), l[int(l.size() * .95)]]
	print("TORRE REAL piso %d %s · %d vistas (%d con una puerta moviéndose) · promedio (p95) · dibujos %s → %s · triángulos %s → %s · imágenes distintas %d" % [k, t.plano[k].mods, S.size(), giro, q.call(0), q.call(2), q.call(1), q.call(3), mal]); get_tree().quit()
