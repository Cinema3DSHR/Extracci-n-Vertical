extends Node
## EMPUÑADURA DELANTERA (dueño 27/12/2026: «si agregó ese accesorio debe agarrar de ahí; y si lo saco, del guardamanos. Debe ser dinámico»): se pone, se cambia y se saca con el arma
## en la mano, y se mide dónde queda la mano de apoyo en los dos hombros y en 1.ª persona.
##   godot --headless --fixed-fps 60 --path . tests/manopla.tscn            · con fotos (xvfb): … -- <carpeta> <arma,arma> <pieza,pieza>
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const PZ := preload("res://systems/actor/piezas.gd")
var g
var malas := 0
var _mano := [Vector3.ZERO, Vector3.ZERO]
func _ok(si: bool, q: String) -> void:
	if not si:
		malas += 1
		print("FALLA  ", q)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var armas: Array = Array(a[1].split(",")) if a.size() > 1 else ["ak47", "scar", "g36c", "vector", "mp5_1"]
	var piezas: Array = Array(a[2].split(",")) if a.size() > 2 else ["grip_v", "grip_a", "grip_corta", "grip_panal", "grip_bip", "grip_tope", "kit_veil"]
	if a.size() > 0 and a[0] != "-":
		DirAccess.make_dir_recursive_absolute(a[0])
	Opt.load_opts()
	Opt.vista = 3
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(0.6).timeout
	g.controller.set_physics_process(false)
	g.hud.oculto = true
	g.hud._layout()
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	g.npcs.clear()
	var p = g.player
	var cam := Camera3D.new()
	cam.fov = 32
	add_child(cam)
	p.global_position = Vector3(41, 0, 15)
	p.aim_dir = Vector2(-1, 0)
	p.skel.skeleton_updated.connect(_mide.bind(p))
	var peor := 0.0
	for id in armas:
		p.equip_now("fists")
		p.give_weapon("primary", id)
		p.equip_now("primary")
		var w: Firearm = p.weapon()
		for izq in [false, true]:
			if izq and w.extended:                       # sin culata no se cambia de hombro
				continue
			p.shoulder_left = izq
			await _espera(60)
			var libre: Vector3 = _mano[0 if izq else 1]
			for z in piezas:
				if not PZ.admite(id, z):
					continue
				PZ.poner(w, {str(PZ.ficha(z).s): z})
				await _espera(16)
				var m: Vector3 = _mano[0 if izq else 1]
				var t: Dictionary = p.xik.manopla
				if z == "grip_tope":
					_ok(t.is_empty() and m.distance_to(libre) < 0.02, "%s %s: la mano no quedó en el guardamanos (%.0f mm)" % [id, z, m.distance_to(libre) * 1000])
				else:
					_ok(not t.is_empty(), "%s %s: no la reconoce" % [id, z])
					if not t.is_empty():
						var e: float = m.distance_to((t.xr if izq else t.xl).origin)
						peor = maxf(peor, e)
						_ok(e < 0.015, "%s %s hombro %s: la mano queda a %.0f mm de la empuñadura" % [id, z, "izquierdo" if izq else "derecho", e * 1000])
				if a.size() > 0 and a[0] != "-":
					await _foto(p, cam, "%s/%s_%s_%s" % [a[0], id, z, "izq" if izq else "der"])
			PZ.poner(w, {})
			await _espera(16)
			var v: Vector3 = _mano[0 if izq else 1]
			_ok((p.xik.manopla as Dictionary).is_empty() and v.distance_to(libre) < 0.02, "%s: al sacarla no volvió al guardamanos (%.0f mm)" % [id, v.distance_to(libre) * 1000])
		p.shoulder_left = false
		await _espera(50)
	# ---- 1.ª persona: el agarre cambia con la pieza y vuelve
	Opt.vista = 1
	g.camera.set("aim_k", 0.0)
	await _espera(30)
	var b = g.brazos
	for id in armas:
		p.give_weapon("primary", id)
		p.equip_now("primary")
		await _espera(30)
		var l0: Vector3 = b._ag.l[0].origin
		for z in piezas:
			if not PZ.admite(id, z):
				continue
			PZ.poner(p.weapon(), {str(PZ.ficha(z).s): z})
			await _espera(10)
			var d: float = (b._ag.l[0].origin as Vector3).distance_to(l0)
			_ok(d < 0.001 if z == "grip_tope" else (b._ag.l[0].origin as Vector3).distance_to(PZ.toma_de(id, {str(PZ.ficha(z).s): z})[1]) < 0.16 and d > 0.01, "1.ª %s %s: agarre a %.0f mm del de fábrica" % [id, z, d * 1000])
			if a.size() > 0 and a[0] != "-":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/1p_%s_%s.png" % [a[0], id, z])
		if a.size() > 0 and a[0] != "-" and "kit_veil" in piezas and PZ.admite(id, "kit_veil"):          # apuntando con las miras propias y con una puesta
			for q in [{"kit": "kit_veil"}, {"kit": "kit_veil", "mira": "mira_holo"}]:
				PZ.poner(p.weapon(), q)
				g._ads = true
				await _espera(40)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/apunta_%s_%d.png" % [a[0], id, q.size()])
			g._ads = false
		PZ.poner(p.weapon(), {})
		await _espera(10)
		_ok((b._ag.l[0].origin as Vector3).distance_to(l0) < 0.001, "1.ª %s: al sacarla no volvió" % id)
	# ---- qué va en cada arma: las de precisión no llevan manopla, y la que tenían guardada o puesta vuelve al alijo
	for x in Firearm.all_stats():
		if str(Firearm.all_stats()[x].get("class", "")) in ["sniper", "dmr"]:
			_ok(PZ.para(x, "abajo").all(func(i): return i == "bipode"), "%s admite manopla" % x)
			_ok(PZ.para(x, "lado").is_empty() and not PZ.para(x, "mira").is_empty() and not PZ.para(x, "boca").is_empty(), "%s: linterna, o se quedó sin mira o sin boca" % x)
	_ok(PZ.limpias("ak47", {"kit": "kit_veil", "abajo": "grip_v"}) == {"kit": "kit_veil"}, "la conversión convive con otra manopla")
	_ok(Firearm.all_stats().keys().filter(func(x): return PZ.admite(x, "kit_veil")) == ["ak47"], "la conversión entra en otra arma")
	var guarda := [Profile.selected.duplicate(true), Profile.supplies.duplicate(true)]
	var n0 := [Profile._stash_have("pz_grip_v"), Profile._stash_have("pz_linterna"), Profile._stash_have("pz_bipode")]
	Profile.selected["pz:sniper_1"] = {"abajo": "grip_v", "mira": "mira_larga"}
	Profile.selected["pzt:sniper_1"] = ["grip_v", "mira_larga", "linterna", "bipode"]
	for i in 2:
		_ok(TIENDA.piezas("sniper_1") == {"mira": "mira_larga"}, "sniper_1 quedó con %s" % [TIENDA.piezas("sniper_1")])
	_ok(Profile._stash_have("pz_grip_v") == n0[0] + 1 and Profile._stash_have("pz_linterna") == n0[1] + 1 and Profile._stash_have("pz_bipode") == n0[2], "la manopla y la linterna del fusil de precisión no volvieron una vez al alijo")
	_ok(Profile.selected["pzt:sniper_1"] == ["mira_larga", "bipode"], "guardadas: %s" % [Profile.selected["pzt:sniper_1"]])
	Profile.selected = guarda[0]
	Profile.supplies = guarda[1]
	Profile.save()
	print("MANOPLA %d armas, la mano a %.1f mm como mucho · %d fallas" % [armas.size(), peor * 1000, malas])
	get_tree().quit(1 if malas > 0 else 0)
func _espera(n: int) -> void:
	for j in n: await get_tree().physics_frame
func _mide(p) -> void:
	var sk: Skeleton3D = p.skel
	var w: Transform3D = p.xik.last_weapon_skel
	for i in 2:
		_mano[i] = w.affine_inverse() * sk.get_bone_global_pose(sk.find_bone("mixamorig_" + ["Right", "Left"][i] + "Hand")).origin
func _foto(p, cam: Camera3D, n: String) -> void:
	var f: Vector3 = p.aim_world()
	var de := f.cross(Vector3.UP) * (1.0 if n.ends_with("izq") else -1.0)
	var c: Vector3 = p.global_position + Vector3.UP * 1.35 + f * 0.35
	cam.global_position = c + de * 1.15 + f * 0.55
	cam.look_at(c)
	cam.current = true
	for j in 3: await RenderingServer.frame_post_draw          # (el primer cuadro del laboratorio sale negro)
	get_viewport().get_texture().get_image().save_png(n + ".png")
	g.camera.current = true if g.camera is Camera3D else false
