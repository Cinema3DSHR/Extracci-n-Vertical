extends Node
## Captura del menú de configuración en la página «Efectos» (selector de anatomía). Uso: tests/menu_anatomia.tscn -- <carpeta>
func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var g := Game.new()
	add_child(g)
	for i in 30:
		await get_tree().process_frame
	g.open_settings()
	for i in 10:
		await get_tree().process_frame
	var tabs := g.settings_menu.find_children("*", "TabContainer", true, false)
	if not tabs.is_empty():
		var tc := tabs[0] as TabContainer
		for i in tc.get_tab_count():
			if tc.get_tab_title(i).contains("Efectos"):
				tc.current_tab = i
	else:
		for b in g.settings_menu.find_children("*", "Button", true, false):
			if (b as Button).text.contains("Efectos"):
				(b as Button).pressed.emit()
	for i in 10:
		await get_tree().process_frame
	# elegir «Paquete comprado» como lo haría el jugador
	Settings.set_value("anatomy", 3)
	for i in 5:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join("menu_anatomia.png"))
	print("anatomy=", Settings.anatomy, " fit_dir=", AnatomyBody.fit_dir)
	Settings.set_value("anatomy", 1)        # no dejar la configuración del usuario cambiada
	get_tree().quit()
