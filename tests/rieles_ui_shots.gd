extends Node
## Fotos de cómo se arman los rieles y cómo se mira por la segunda mira.
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 tests/rieles_ui_shots.tscn -- <carpeta> armeria|hoja|mira|juego1|juego3|inclina|lados [arma] [cuántas] [mira]
const PZ := preload("res://systems/actor/piezas.gd")
const RI := preload("res://systems/actor/rieles.gd")
const T := preload("res://systems/inventory/tienda.gd")
const M := preload("res://systems/ui/por_la_mira.gd")
const BANCO := preload("res://systems/ui/banco_armas.gd")
var _d := ""
var _n := 3
var _m := "mira_prisma"
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_d = a[0]
	DirAccess.make_dir_recursive_absolute(_d)
	_n = int(a[3]) if a.size() > 3 else 3
	_m = a[4] if a.size() > 4 else _m
	var arma: String = a[2] if a.size() > 2 else "m4a1"
	preload("res://tests/alijo.gd").perfil()
	if not Profile.owned.has(arma): Profile.owned.append(arma)
	Profile.credits = 90000
	Profile.selected["pzt:" + arma] = ["mira_holo", "mira_prisma", "mira_resp", "linterna", PZ.LASER.get(str(Firearm.all_stats()[arma]["class"]), "laser_r"), "grip_v", "laser_s"]
	Profile.selected.erase("pz:" + arma)
	await get_tree().process_frame
	match a[1]:
		"armeria": await _armeria(arma)
		"hoja": await _hoja(arma)
		"mira": await _mira(arma)
		"lados": await _lados(arma)
		"inclina": await _inclina(arma)
		"juego1", "juego3": await _juego(arma, int(a[1].right(1)))
	get_tree().quit()
func _foto(n: String, cuadros := 40) -> void:
	for k in cuadros:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_d, n])
func _armeria(arma: String) -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var ar := Armory.new()
	ui.add_child(ar)
	ar._select(arma)
	await _foto("armeria_0")
	var lz: String = PZ.LASER.get(str(Firearm.all_stats()[arma]["class"]), "laser_r")
	for q in [["arr", "mira_prisma"], ["enc", "mira_resp"], ["der", "linterna"], ["izq", lz], ["aba", "linterna"], ["dd", "mira_resp"]]:
		ar.ver_lugar(q[0])
		ar.elegir_pieza(q[1])
		if q[0] == "der":
			ar.correr(-1)
			ar.correr(-1)
		await _foto("armeria_" + q[0])
	print("QUEDÓ ", T.piezas(arma))
func _hoja(arma: String) -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(c)
	T.dejar(arma, RI.poner(arma, RI.poner(arma, {"mira": "mira_holo", "abajo": "grip_v"}, "linterna", "der").pz, PZ.LASER.get(str(Firearm.all_stats()[arma]["class"]), "laser_r"), "izq").pz)
	var h := BANCO.hoja(c, arma, false, 60.0)
	var b = h.get_node("Banco")
	for q in ["der", "dd", "aba"]:
		b.lugar = q
		b._toco_lugar = true
		if q == "dd":
			b._prueba = "mira_resp"
		b.refrescar()
		await _foto("hoja_" + q)
		b._prueba = ""
func _mira(arma: String) -> void:
	for q in [["enc", "mira_prisma", 5], ["dd", "mira_prisma", 5], ["di", "mira_prisma", 5], ["dd", "mira_holo", 10], ["dd", "mira_prisma", 25]]:
		var pz: Dictionary = RI.poner(arma, {"mira": q[1], "abajo": "grip_v"}, "mira_resp", q[0]).pz
		M.metros = 10
		var m = M.abrir(get_tree(), arma, pz)
		await get_tree().process_frame
		m.poner_a(q[2])
		if not PZ.con_segunda(PZ.mira_de(m._yo.weapon()), m._cam._lejos) and int(q[2]) < 25:
			m._otra()
		await _foto("mira_%s_%s_%d" % q)
		m.queue_free()
		await get_tree().process_frame
## Adentro de la partida: el botón 2.ª MIRA, el hombro y dónde quedan las manos.
func _juego(arma: String, vista: int) -> void:
	var opt = preload("res://systems/map/c90_options.gd")
	opt.load_opts()
	opt.vista = vista
	var g = preload("res://systems/core/c90_game.gd").new()
	g.map_script = preload("res://systems/map/laboratorio_map.gd")
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.controller.set_physics_process(false)
	g.hud.touch_mode = true
	g.hud._layout()
	var p = g.player
	for q in ["dd", "di", "enc"].slice(0, _n) if _n > 0 else ["enc", "laser"]:
		var pz: Dictionary = RI.poner(arma, {"mira": _m}, "laser_s", "enc").pz if q == "laser" else RI.poner(arma, RI.poner(arma, {"mira": _m}, "mira_resp", q).pz, "linterna", "aba").pz
		p.dar_arma("primary", arma, pz)
		p.equip_now("primary")
		p.global_position = Vector3(37, 0, 15)
		p.aim_dir = Vector2(-1, 0)
		p.pitch = 0.0
		g._vista()
		await _foto("juego%d_%s_suelta" % [vista, q], 25)
		g._boton("ads")
		await _foto("juego%d_%s_mira1" % [vista, q], 30)
		g._boton("mira2")
		await _foto("juego%d_%s_mira2" % [vista, q], 40)
		print(q, " canto=", p.canto, " izq=", p._sh_left, " lejos=", g.camera._lejos, " 2.ª=", PZ.con_segunda(PZ.mira_de(p.weapon()), g.camera._lejos))
		if p._sh_left:
			g._boton("shoulder")
		g._boton("ads")
		await _foto("_", 25)

## Las dos miras de 45° con las tres inclinaciones: lo que ve el jugador en 1.ª persona y cómo se lo ve de frente en 3.ª.
func _inclina(arma: String) -> void:
	var opt = preload("res://systems/map/c90_options.gd")
	opt.load_opts()
	opt.vista = 1
	var g = preload("res://systems/core/c90_game.gd").new()
	g.map_script = preload("res://systems/map/laboratorio_map.gd")
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.controller.set_physics_process(false)
	g.hud.oculto = true
	g.hud._layout()
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	g.npcs.clear()
	var p = g.player
	var cam := Camera3D.new()
	cam.fov = 42
	add_child(cam)
	for q in ["dd", "di"] if _n != 1 else ["sola"]:                      # «sola» = la inclinación de siempre, para comparar
		p.dar_arma("primary", arma, RI.poner(arma, {"mira": _m}, "mira_resp", q).pz if q != "sola" else {"mira": _m})
		p.equip_now("primary")
		for v in [1, 3]:
			opt.vista = v
			p.global_position = Vector3(41, 0, 15)
			p.aim_dir = Vector2(-1, 0)
			p.pitch = 0.0
			g._vista()
			g.camera.current = true
			g._ads = true
			for k in 30: await get_tree().process_frame
			if q != "sola" and not PZ.con_segunda(PZ.mira_de(p.weapon()), g.camera._lejos):
				g._boton("mira2")
			for l in [["recto", 0], ["izq", -1], ["der", 1]]:
				g._lean_val = float(l[1])
				for k in 60: await get_tree().process_frame
				print("INCLINA %s vista %d %s: hombro izq=%s 2.ª=%s inclinación %.1f" % [q, v, l[0], p._sh_left, PZ.con_segunda(PZ.mira_de(p.weapon()), g.camera._lejos), p._lean])
				if v == 3:
					var f: Vector3 = p.aim_world()
					var c: Vector3 = p.global_position + Vector3.UP * 1.25
					cam.global_position = c + f * 2.6 + Vector3.UP * 0.15
					cam.look_at(c)
					cam.current = true
				await _foto("inc_%s_%d_%s" % [q, v, l[0]], 2)
				g.camera.current = true
			g._lean_val = 0.0
			g._ads = false
			for k in 40: await get_tree().process_frame

## 1.ª persona, los dos hombros: nada del arma cambia de costado (perillas de la mira, ventana, láser, letras).
func _lados(arma: String) -> void:
	var opt = preload("res://systems/map/c90_options.gd")
	opt.load_opts()
	opt.vista = 1
	var g = preload("res://systems/core/c90_game.gd").new()
	g.map_script = preload("res://systems/map/laboratorio_map.gd")
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.controller.set_physics_process(false)
	g.hud.oculto = true
	g.hud._layout()
	var p = g.player
	var lz: String = PZ.LASER.get(str(Firearm.all_stats()[arma]["class"]), "")
	var pz: Dictionary = PZ.limpias(arma, {"mira": _m, "lado": "linterna"})
	if lz != "": pz = RI.poner(arma, pz, lz, "izq").pz
	p.dar_arma("primary", arma, pz)
	p.equip_now("primary")
	p.global_position = Vector3(37, 0, 15)
	p.aim_dir = Vector2(-1, 0)
	p.pitch = 0.0
	for izq in [false, true]:
		var l := "izq" if izq else "der"
		p.shoulder_left = izq
		g._ads = false
		await _foto("lados_%s_%s_cadera" % [arma, l], 80)
		g._ads = true
		await _foto("lados_%s_%s_mira" % [arma, l], 60)
		g._ads = false
		for k in 40: await get_tree().process_frame
		var w = p.weapon()
		w.mag = 1
		w.reserve = 60
		if str(w.stats.get("class", "")) != "sniper": w.start_reload()
		var tot := maxf(w.reload_t, 0.1)
		while w.reloading and 1.0 - w.reload_t / tot < 0.5: await get_tree().process_frame
		await _foto("lados_%s_%s_recarga" % [arma, l], 1)
		while w.reloading: await get_tree().process_frame
		if str(w.stats.get("class", "")) == "sniper":
			for k in 30: await get_tree().process_frame
			w.cycle_left = 1.0
			w.stats.merge({"cycle_sound": ""})
			p._cycle_len = 1.0
			for k in 120:
				if w.cycle_left <= 0.52: break
				await get_tree().process_frame
			await _foto("lados_%s_%s_cerrojo" % [arma, l], 1)
	# 3.ª persona con las dos miras puestas: recto e inclinado a los dos lados
	if RI.tiene(arma):
		opt.vista = 3
		g.hud.oculto = false
		g.hud._layout()
		p.dar_arma("primary", arma, RI.poner(arma, {"mira": _m}, "mira_resp", "dd").pz)
		p.equip_now("primary")
		p.shoulder_left = false
		g._ads = true
		for l in [["recto", 0.0], ["izq", -1.0], ["der", 1.0]]:
			g._lean_val = l[1]
			await _foto("lados_%s_3a_%s" % [arma, l[0]], 90)
