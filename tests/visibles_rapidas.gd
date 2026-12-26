extends Node
## Qué se dibuja en los mapas de partidas rápidas, sin y con `por_vista` (sólo lo que se puede ver): dibujos, triángulos y comparación de la imagen píxel por píxel.
## Mira a los cuatro lados desde las dos bases, el centro de cada zona de captura y puntos al azar, sin rivales y con cinco cerca (2–20 m, delante de la cámara).
## LUG=18 = cuántos lugares (SEG = tope de segundos). FOV=10 = como por una mira de mucho aumento (lo que falte se nota diez veces más).
## GUARDAR=<carpeta> guarda las fotos; REF=<carpeta> las compara con las de otra versión del mapa (p. ej. antes de recortar la geometría o reacomodar los atlas): ahí cuenta los que cambian más de 30 niveles por color.
##   MAPA=represa TAM=chico SEM=1 xvfb-run -a godot --rendering-driver opengl3 --resolution 800x360 --path . tests/visibles_rapidas.tscn
const GameS := preload("res://systems/core/c90_game.gd")
var g
func _w(n): for i in n: await get_tree().process_frame
func _info(k): return RenderingServer.get_rendering_info(k)
func _foto() -> Image:
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im
static func distintos(a: Image, b: Image, u := 12) -> int:
	var x: PackedByteArray = a.get_data(); var y: PackedByteArray = b.get_data(); var dif := 0
	if x != y: for q in range(0, x.size(), 3): dif += int(absi(x[q] - y[q]) + absi(x[q + 1] - y[q + 1]) + absi(x[q + 2] - y[q + 2]) > u)
	return dif
func _ready() -> void:
	seed(5)
	var id := OS.get_environment("MAPA")
	var sem := int(OS.get_environment("SEM"))
	var lim := (float(OS.get_environment("SEG")) if OS.has_environment("SEG") else 50.0) * 1000.0
	g = GameS.new()
	g.map_script = load("res://systems/map/laboratorio_map.gd" if id == "lab" else "res://systems/map/mapa_horneado.gd")
	g.map_estilo = "laboratorio" if id == "lab" else "mapa"
	if id != "lab":
		g.map_id = id; g.map_tam = OS.get_environment("TAM"); g.map_variante = OS.get_environment("VAR")
	g.modo = "duelo"; g.modo_n = 5
	add_child(g)
	g.partida.sin_premio = true
	g.controller.set_physics_process(false)
	g.partida.set_process(false); g.partida.set_physics_process(false)
	await _w(4)
	g.set_process(false); g.hud_layer.visible = false; g.player.visible = false; g.brazos.visible = false      # sólo el mapa (y los rivales)
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; cam.fov = float(OS.get_environment("FOV")) if OS.has_environment("FOV") else 75.0; cam.near = .05; cam.far = g.camera.far; add_child(cam); cam.make_current()
	var m = g.map
	if m.has_method("_pedir_alta"): m._pedir_alta(true)
	var en := []
	for b in g.partida.gente:
		if b.a == g.player: continue
		b.a.process_mode = Node.PROCESS_MODE_DISABLED
		b.a.global_position = Vector3(0, -500, 0)
		if b.eq == 2: en.append(b.a)
		else: b.a.visible = false
	if "_shaders" in m:
		for c in m._shaders: m._shaders[c].code = str(c).replace("TIME", "7.0")
	m.set_process(false)
	Engine.time_scale = 0.0                                  # agua, nieve y paisaje quietos: las dos fotos son del mismo instante
	var nav = g.partida.nav
	if OS.has_environment("LISTA"):                              # qué más se dibuja, además del mapa
		var pend := [get_tree().root]
		while pend.size():
			var x = pend.pop_back()
			pend.append_array(x.get_children())
			if x is GeometryInstance3D and x.is_visible_in_tree() and not m.is_ancestor_of(x):
				var nt := 0
				if x is MeshInstance3D and x.mesh: for s in x.mesh.get_surface_count(): nt += (x.mesh.surface_get_array_index_len(s) if x.mesh is ArrayMesh and x.mesh.surface_get_array_index_len(s) > 0 else x.mesh.surface_get_array_len(s) if x.mesh is ArrayMesh else 0) / 3
				print("OTRO ", x.get_path(), " ", x.get_class(), " tri ", nt, " en ", x.global_position)
	var rg := RandomNumberGenerator.new(); rg.seed = 100 + sem
	var lug := []
	for t in ["A", "B"]:
		var e: Dictionary = m.d.equipos[t]
		lug.append(["base " + t, Vector3(e.puntos[0][0], e.y, e.puntos[0][1])])
	for z in m.d.captura: lug.append(["zona " + str(z.id), Vector3((z.rect[0] + z.rect[2]) * .5, z.y, (z.rect[1] + z.rect[3]) * .5)])
	for k in 40: lug.append(["azar", nav.p[rg.randi() % nav.p.size()]])
	if sem > 0: lug = lug.slice(2 + m.d.captura.size())           # SEM=0: los lugares fijos; otra: sólo al azar
	if OS.has_environment("LUG"): lug = lug.slice(0, int(OS.get_environment("LUG")))      # para comparar dos versiones: los mismos lugares
	var refs := 0; var ref_mal := 0; var ref_px := 0
	var S := []; var mal := 0; var t0 := Time.get_ticks_msec()
	for l in lug:
		if Time.get_ticks_msec() - t0 > lim: break
		var i: int = nav.cerca(l[1])
		if i < 0: continue
		var p: Vector3 = nav.p[i]
		m.set_focus(p); m._first = true
		for giro in 4:
			cam.global_position = p + Vector3(0, 1.62, 0); cam.rotation = Vector3(rg.randf_range(-.2, .1), giro * PI * .5 + (rg.randf() * TAU if sem > 0 else 0.0), 0)
			var cer := []
			for w in nav.p:
				var d := Vector2(w.x - p.x, w.z - p.z).length()
				if d > 2.0 and d < 20.0 and absf(w.y - p.y) < 4.5 and (w - p).normalized().dot(-cam.global_basis.z) > .7: cer.append(w)
			m._process(0.2)                                        # cielo y paisaje en su lugar, texturas en alta: no cambian entre las fotos
			if m.get("_movil") != null: m._movil.position.x = -fmod(S.size() * 13.7, 120.0)
			var f := []; var im := []
			for q in 4:                                            # antes sin rivales, después sin rivales, antes con, después con
				if q == 2:
					for a in en: a.global_position = cer[rg.randi() % cer.size()] if cer.size() else Vector3(0, -500, 0)
					await _w(2)
				if "por_vista" in m:
					m.por_vista = q % 2 == 1
					m._ver_celda()
					if q % 2 == 0 and id == "lab": m._actualizar(false)
				if q >= 2:
					for a in en: a.set_meta("vis_t", -99999); a.visible = false; a.set_meta("tapado", false)
					g._update_vision(); g._update_vision()
				else:
					for a in en: a.visible = false
				await _w(1); await RenderingServer.frame_post_draw
				f.append_array([_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), _info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), en.filter(func(a): return a.visible).size()])
				im.append(_foto())
			if OS.has_environment("GUARDAR"): im[0].save_png(OS.get_environment("GUARDAR") + "/%s_%d_%d.png" % [id, sem, S.size()])
			if OS.has_environment("REF") and FileAccess.file_exists(OS.get_environment("REF") + "/%s_%d_%d.png" % [id, sem, S.size()]):      # contra las fotos de otra versión del mapa
				var otra := Image.load_from_file(OS.get_environment("REF") + "/%s_%d_%d.png" % [id, sem, S.size()]); otra.convert(Image.FORMAT_RGB8)
				var dr := distintos(im[0], otra, 90); refs += 1; ref_mal += int(dr > 20); ref_px = maxi(ref_px, dr)
				if dr > 20: print("  contra la otra versión, distinto ", dr, " en ", l[0], " ", cam.global_position, cam.rotation); im[0].save_png(OS.get_environment("REF") + "/%s_%d_%d_nuevo.png" % [id, sem, S.size()])
			for q in [0, 2]:
				var dif := distintos(im[q], im[q + 1])
				if dif > 0:
					print("  distinto ", dif, " en ", l[0], " ", cam.global_position, cam.rotation, " rivales ", f[q * 3 + 2], "→", f[q * 3 + 5])
					if dif > 20:
						mal += 1
						im[q].save_png("user://r_%s_%d_%d_a.png" % [id, S.size(), q]); im[q + 1].save_png("user://r_%s_%d_%d_b.png" % [id, S.size(), q])
			S.append(f)
	var M := func(c): return S.reduce(func(a, f): return a + f[c], 0.0) / S.size()
	var X := func(c): return S.reduce(func(a, f): return maxi(a, f[c]), 0)
	print("RAPIDAS %s%s%s · %d vistas · SIN RIVALES dibujos %.0f→%.0f (peor %d→%d) · mil tri %.1f→%.1f (peor %.1f→%.1f) · CON RIVALES dibujos %.0f→%.0f (peor %d→%d) · mil tri %.1f→%.1f (peor %.1f→%.1f) · rivales dibujados %.1f→%.1f · vistas distintas %d" % [
		id, OS.get_environment("VAR"), " " + OS.get_environment("TAM"), S.size(), M.call(0), M.call(3), X.call(0), X.call(3), M.call(1) * .001, M.call(4) * .001, X.call(1) * .001, X.call(4) * .001,
		M.call(6), M.call(9), X.call(6), X.call(9), M.call(7) * .001, M.call(10) * .001, X.call(7) * .001, X.call(10) * .001, M.call(8), M.call(11), mal])
	if refs > 0: print("CONTRA LA OTRA VERSIÓN %s: %d vistas, %d con más de 20 píxeles distintos (peor %d)" % [id, refs, ref_mal, ref_px])
	get_tree().quit()
