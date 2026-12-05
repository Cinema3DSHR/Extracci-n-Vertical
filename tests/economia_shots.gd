extends Node
## Capturas de la progresión y la tienda: menú con nivel y contratos, pestañas de la TIENDA, resultado de partida y HISTORIA.
## Uso: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/economia_shots.tscn -- <carpeta>
func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Profile.reset()
	Profile.credits = 4200
	Profile.xp = 1500
	Profile.worn["vest"].dur = 22.0
	Profile.owned.append_array(["ak47", "mp5_1"])
	Profile.supplies["medkit"] = 2
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _w(60)
	await _snap(out, "menu")
	m._market()
	for tab in ["ofertas", "medicina", "equipo", "vender", "premium"]:
		var mk: Market = m.ui.get_child(m.ui.get_child_count() - 1)
		mk._show(tab)
		await _w(30)
		await _snap(out, "tienda_" + tab)
	m.ui.get_child(m.ui.get_child_count() - 1).closed.emit()
	await _w(5)
	var prog := Progression.record({"mode": "extraccion", "result": "extraido", "kills": 4, "loot": 1900, "map": "torre"})
	m.show_result({"result": "extraido", "where": "Azotea", "value": 1650, "kills": 4, "time": 312.0, "map": "torre", "bot_level": 3,
		"found": {"kept": ["ak47"], "sold": ["m4a1"], "cr": 750}, "progress": prog}, "torre", {}, "extraccion")
	await _w(20)
	await _snap(out, "resultado")
	m.ui.get_child(m.ui.get_child_count() - 1).go.emit("menu")
	await _w(5)
	m._story()
	await _w(20)
	await _snap(out, "historia")
	m.ui.get_child(m.ui.get_child_count() - 1).closed.emit()
	await _w(30)
	Profile.contents = {"vest": [], "belt": [], "pack": []}
	Profile._fit_contents()
	m._go_raid("torre")
	await _w(20)
	await _snap(out, "aviso_vacio")
	for c in m.ui.get_children():
		if c is ColorRect or c is PanelContainer:
			c.queue_free()
	m.start_game("torre", {}, "rapida")
	await _w(120)
	await _snap(out, "rapida_hud")
	get_tree().quit()

func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _snap(out: String, name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name_ + ".png"))
	print("captura ", name_)
