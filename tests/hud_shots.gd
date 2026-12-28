extends Node
## Fotos de la interfaz en partida (botones táctiles, marca de impacto, de dónde te tiran, pausa, editor). Uso:
## xvfb-run … godot --path . --rendering-driver opengl3 --resolution 1600x720 --fixed-fps 30 tests/hud_shots.tscn -- <carpeta> [mapa] [modo]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var g = load("res://systems/core/c90_game.gd").new()
	if a.size() > 1 and a[1] != "lab":
		g.map_script = preload("res://systems/map/cual.gd").de(a[1])
		g.map_id = a[1]
		g.modo = a[2] if a.size() > 2 else "duelo"
	else:
		g.map_estilo = "laboratorio"
	add_child(g)
	preload("res://systems/map/c90_options.gd").fire2 = true
	g.hud.touch_mode = true
	g.hud._layout()
	for i in 60: await get_tree().process_frame
	await foto(out, "1_hud")
	var y = g.player
	y.weapon().mag = 5
	g._boton("ads")
	g._inclinar(-1)
	g.hud.crouch_toggle = true
	for i in 20: await get_tree().process_frame
	# impactos de muestra: un rival adelante, y a vos desde la izquierda
	var riv = null
	for q in get_tree().get_nodes_in_group("actors"):
		if q != y and q.team != y.team:
			riv = q
			break
	if riv:
		var f: Vector3 = y.aim_world()
		riv.process_mode = Node.PROCESS_MODE_INHERIT
		riv.global_position = y.global_position + f * 3.5 + f.cross(Vector3.UP) * 0.3
		riv.visible = true
		await get_tree().physics_frame
		g.golpes._busca = 0.0
		await get_tree().process_frame
		riv.take_damage({"type": "bullet", "zone": "head", "bone": "mixamorig_Head", "damage": 8.0, "dir": f, "point": riv.global_position + Vector3(0, 1.55, 0), "shooter": y, "normal": -f})
		y.take_damage({"type": "bullet", "zone": "torso", "bone": "mixamorig_Spine2", "damage": 60.0, "dir": f.cross(Vector3.UP), "point": y.global_position + Vector3(0, 1.3, 0), "shooter": null, "normal": -f})
		y.health = 24.0
		await get_tree().process_frame
		await get_tree().process_frame
	await foto(out, "2_golpes")
	if riv:                                                        # se lo frena el casco y la bala sale desviada; sin marca: se oye
		var f: Vector3 = y.aim_world()
		for k in ["helmet_3", "cara_5", "cuello_5", "vest_4"]:
			riv.armor[str(Gear.def(k).kind)] = Gear.piece(k)
		riv.health = riv.max_health
		preload("res://systems/actor/equipo.gd").vestir(riv, preload("res://systems/actor/equipo.gd").de_piezas(riv.armor.values()))
		for i in 50: await get_tree().process_frame
		var h: Vector3 = riv.skel.global_transform * riv.skel.get_bone_global_pose(riv.skel.find_bone("mixamorig_Head")).origin + Vector3(0, 0.15, 0)
		var de: Vector3 = y.global_position + Vector3(0, 1.55, 0)
		preload("res://systems/map/c90_shots.gd").fire(get_tree(), de, h - de, 28.0, y, y.hitbox_rids(), {"cal": 5.7})
		await get_tree().process_frame
		await get_tree().process_frame
		await foto(out, "2b_frena")
		for i in 40: await get_tree().process_frame
		y.health = y.max_health                                    # y ahora a vos: te pega en la placa. Sacudón y borde rojo, sin herida
		y.armor["vest"] = Gear.piece("vest_4")
		var p: Vector3 = y.skel.global_transform * y.skel.get_bone_global_pose(y.skel.find_bone("mixamorig_Spine2")).origin
		preload("res://systems/map/c90_shots.gd").fire(get_tree(), p + f * 0.55, -f, 28.0, riv, riv.hitbox_rids(), {"cal": 5.7})
		print("LA FRENÓ: vida %.0f de %.0f · heridas %d · placas %.0f y %.0f" % [y.health, y.max_health, y.injuries.bleeds.size(), y.armor.vest.get("df", -1), y.armor.vest.get("dt", -1)])
		for i in 3: await get_tree().process_frame
		await foto(out, "2c_me_frena")
	g._toggle_panel()
	for i in 4: await get_tree().process_frame
	await foto(out, "3_pausa")
	g._panel._abrir("CÁMARA")
	for i in 3: await get_tree().process_frame
	await foto(out, "4_ajustes")
	g._panel._abrir("CONTROLES")
	for i in 3: await get_tree().process_frame
	await foto(out, "4_controles")
	g._panel._editor()
	for i in 3: await get_tree().process_frame
	await foto(out, "5_editor")
	get_tree().quit()

func foto(d: String, n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(d + "/" + n + ".jpg", 0.9)
	print("FOTO ", n)
