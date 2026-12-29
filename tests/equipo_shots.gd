extends Node
## FOTOS de los menús de equipo, con los toques de verdad: lo mismo en la extracción (PREPARAR EQUIPO) y en las partidas rápidas (MI EQUIPO).
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 tests/equipo_shots.tscn -- <carpeta> [nombre,…]
const RAP := preload("res://systems/ui/preparar_rapida.gd")
var _dir := ""
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[0]
	DirAccess.make_dir_recursive_absolute(_dir)
	var q: PackedStringArray = (a[1] if a.size() > 1 else "ext,ext_arma,ext_lleno,ext_cargs,ext_sinc,ext_carg,ext_otra,ext_piezas,ext_pistola,ext_vacio,ext_casco,ext_traje,ext_color,ext_tarjeta,rap,rap_arma,rap_piezas,rap_casco,rap_vest,rap_traje,rap_tarjeta").split(",")
	preload("res://tests/alijo.gd").perfil()
	Profile.xp = 9000
	await _w(40)
	for n in q:
		StashScreen.hoja = "equipo"
		RAP._que = "vest"
		StashScreen._solo = ""
		var p: Control = StashScreen.new() if n.begins_with("ext") else RAP.new()
		if p is StashScreen:
			p.contrato = {"nombre": "MERIDIANO", "n": 9}
		var cv := CanvasLayer.new()
		add_child(cv)
		cv.add_child(p)
		await _w(30)
		await _hacer(p, n.get_slice("_", 1) if "_" in n else "", n)
		await _w(45)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, n])
		cv.queue_free()
		await _w(3)
	print("EQUIPO LISTO")
	get_tree().quit()
func _hacer(p: Control, que: String, _n: String) -> void:
	var ext := p is StashScreen
	match que:
		"arma", "piezas", "lleno", "pistola", "vacio", "cargs", "sinc", "otra":
			if que == "vacio":                               # un fusil sin nada cargado y pocas balas
				Profile.equipped.primary = "m4a1"
				for k in Profile.contents:
					for i in Profile.contents[k].size():
						if Profile.contents[k][i] is Dictionary and str(Profile.contents[k][i].id).begins_with("carg:"):
							Profile.contents[k][i] = null
				Profile.ammo["556_std"] = 90
				p._marcar()
				await _w(4)
			if que == "pistola":
				if ext: p._tocar(p._puestos.secondary.e, "slot:secondary", 0)
				else: p.elegir("secondary")
			elif ext:
				p._tocar(p._puestos.primary.e, "slot:primary", 0)
			else:
				p.elegir("primary")
			await _w(6)
			if que == "piezas":
				p.find_child("Solapa_piezas", true, false).pressed.emit()
			if que == "lleno":
				var t = p.find_child("Tira_mano", true, false)
				t.tocado.emit(t.lista[0][0])
			if que == "cargs":                               # los tamaños que hay para esta arma
				p.find_child("Tira_alijo", true, false).suma.emit()
			if que == "sinc":                                # el fusil sin cargador y uno del alijo elegido
				p.find_child("Puesto", true, false).tocado.emit()
				await _w(2)
				p.find_child("Sacar", true, false).pressed.emit()
				await _w(4)
				var ta = p.find_child("Tira_alijo", true, false)
				if not ta.lista.is_empty(): ta.tocado.emit(ta.lista[0][0])
			if que == "otra":                                # una que no se lleva puesta
				p._banco.elegir("shotgun_1")
		"carg":                                              # un cargador del alijo elegido
			for x in p._alijo.cosas:
				if str(x.e.t) == "carg": p._tocar(x.e, "alijo", 0)
		"bala":                                              # la ficha más larga: contra chalecos y contra cascos
			for x in p._alijo.cosas:
				if str(x.e.id).begins_with("ammo:"): p._tocar(x.e, "alijo", 0)
		"puesto":                                            # todo el cuerpo ocupado y nada elegido
			for k in ["guilli_1", "ojos_1", "cuello_2"]:
				Profile.worn[str(Gear.def(k).kind)] = Gear.piece(k)
			p._marcar()
		"casco", "traje", "color", "vest", "tarjeta", "guilli":
			var k: String = {"casco": "helmet", "tarjeta": "guilli", "color": "vest"}.get(que, que)      # (guilli: después de «puesto», para verlo con SACARSE)
			if que == "tarjeta" and not ext:
				p.elegir("g_frag")
			elif ext:
				p._tocar(p._puestos[k].e, "slot:" + k, 0)
			else:
				p.elegir(k)
			if que == "color":
				await _w(4)
				p.find_child("tela_oliva", true, false).pressed.emit()
				await _w(4)
				p.find_child("tela_urbano", true, false).pressed.emit()
			if que == "tarjeta":
				await _w(4)
				if ext:
					load("res://systems/ui/comprar_ui.gd").de_tienda(p, "ammo:" + Ammo.item_id(str(Profile.equipped.primary), "std"))
				else:
					p._der.get_child(0).hace.call()
				await _w(2)
				var c = get_tree().root.find_child("Tarjeta", true, false)
				c.find_child("n3", true, false).pressed.emit()
func _w(n: int) -> void:
	for i in n: await get_tree().process_frame
