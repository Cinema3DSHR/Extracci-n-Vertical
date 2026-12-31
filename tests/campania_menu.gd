extends Node
## La portada con la puerta de la CAMPAÑA, su pantalla y la foto para el menú (los dos en la rampa).
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 tests/campania_menu.tscn -- <carpeta> [foto | seguir]
var out := ""
func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	if a.has("foto"):
		var c = load("res://systems/campania/cine_avion.gd").new()
		add_child(c)
		await c.lista
		c.empezar()
		while c._t < 15.4:
			await get_tree().process_frame
		for h in c._capa.get_children():
			h.visible = h == c._noche
		await _snap("portada")
		get_tree().quit()
		return
	load("res://systems/net/en_linea.gd").poner(Online)
	Online.jugar_local()
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _w(30)
	await _snap("menu_1")
	for h in m.find_children("*", "", true, false):
		if h.get_script() != null and str(h.get_script().resource_path).ends_with("anuncio.gd"): h.queue_free()
	load("res://systems/campania/mision.gd").anotar_en({"paso": 3, "max": 3, "mejor": {"seg": 1284, "bajas": 11, "alarmas": 1}} if a.has("seguir") else {})
	m.menu.campania()
	await _w(30)
	await _snap("menu_2")
	get_tree().quit()
