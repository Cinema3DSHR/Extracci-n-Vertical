extends Node
## FOTOS de la entrada al juego: las tres maneras de jugar, registrarse, invitado, la cuenta, el ranking y la portada con un evento (con datos de mentira, sin tocar el servidor).
##   xvfb-run -a -s "-screen 0 2400x1080x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 --fixed-fps 30 tests/entrada_shots.tscn -- <carpeta>
var out := ""
func _w(n: int) -> void:
	for i in n: await get_tree().process_frame
func _foto(n: String) -> void:
	await _w(20)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.remove_absolute("user://quien.json")
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	Online.set_process(false)
	await _foto("1_primera_vez")
	var a = m.ui.get_child(m.ui.get_child_count() - 1)
	for q in ["register", "invitado", "login"]:
		a._mode = q
		a._build()
		await _foto("2_" + q)
	Online.q = {"modo": "invitado", "uid": "x", "rev": 1, "cargado": true, "sucio": false}
	a._mode = "elegir"
	a.primera = false
	a._build()
	await _foto("3_sin_red")
	Online.signed = true
	Online.player_name = "Ñandú 7"
	Online.player_no = 10042
	a._build()
	await _foto("3_cuenta_invitado")
	a.queue_free()
	Online.mundo = {"evento": {"n": "DOBLE EXPERIENCIA", "t": "Todo lo que hagas adentro enseña el doble.", "hasta": Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 7 * 3600)}}
	m.show_menu()
	Online.aviso.emit("RECIBISTE 50.000 CR  ·  AK-47 ×1\nPara probar")
	await _foto("4_portada")
	Online.signed = false
	Online.set_script(load("res://tests/entrada_falso.gd"))
	Online.q = {"modo": "invitado"}
	m._ranking()
	await _foto("5_ranking")
	var c = load("res://systems/ui/cargando.gd").new()
	c.cfg = {"mapa": "nightfall", "modo": "incursion", "nombre": "MERIDIANO", "fotos": ["mer_galeria"]}
	add_child(c)
	c.evento({"n": "CARGAMENTO NEGRO", "t": "Entró mercadería que no figura en ningún papel. Está bien guardada."})
	await _foto("6_cargando")
	DirAccess.remove_absolute("user://quien.json")
	get_tree().quit()
