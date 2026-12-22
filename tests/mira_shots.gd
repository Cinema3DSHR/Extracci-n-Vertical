extends Node
## Primera persona en el laboratorio: captura normal (el arma abajo, se dispara sin apuntar) y APUNTANDO (la cámara en los aparatos de
## puntería). Mide la alineación: dónde cae en pantalla la boca del cañón (marcador Muzzle) al apuntar; debe quedar en el centro.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tests/mira_shots.tscn -- <carpeta> [arma ...]
const GameS := preload("res://systems/core/c90_game.gd")
const HMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	var g = GameS.new()
	g.map_script = HMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.player.global_position = Vector3(31.0, 0.0, 46.0)
	g.player.aim_dir = Vector2(0, 1)
	g._aplicar_vista(2)
	var ids: Array = args.slice(1) if args.size() > 1 else ["m4a1"]
	for id in ids:
		if id == "m1911":
			g.player.equip("secondary")                     # la pistola es la secundaria
		elif id != "m4a1":
			g.player.equip("secondary")                     # cambiar como en el juego: guardar, darle la nueva, sacarla
			for k in 40:
				await get_tree().process_frame
			g.player.give_weapon("primary", id)
			g.player.equip("primary")
			g._restyle()
		for k in 150:
			await get_tree().process_frame
		g._btn_ads.button_pressed = false
		for k in 60:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/1p_%s_normal.png" % [out, id])
		g._btn_ads.button_pressed = true
		for k in 90:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/1p_%s_mira.png" % [out, id])
		var w2: Firearm = g.player.weapon()
		var mz: Vector3 = w2.model.global_transform * w2.muzzle
		var sc: Vector2 = g.camera.unproject_position(mz)
		var c := get_viewport().get_visible_rect().size * 0.5
		print("MIRA ", id, " boca del cañón a ", snappedf(sc.distance_to(c), 0.1), " px del centro (", sc, ") apunta_ok=", g.player.apunta_ok, " fov=", snappedf(g.camera.fov, 0.1))
		g._btn_ads.button_pressed = false
	g._aplicar_vista(0)
	get_tree().quit()
