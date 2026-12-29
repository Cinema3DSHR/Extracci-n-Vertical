extends Node
## EQUIPARSE (dueño 27/12/2026: «¿cómo equipo a mi operador con cascos, cubre ingle y demás?»): un jugador nuevo toca cada lugar del cuerpo y sale con qué cubrirse, tuyo o de la tienda.
##   godot --headless --path . tests/equiparse.tscn           · con fotos (xvfb, 1600×720): … -- <carpeta>
var malas := 0
var dir := ""
func _ok(si: bool, q: String) -> void:
	if not si:
		malas += 1
		print("FALLA  ", q)
func _foto(n: String) -> void:
	for i in 30: await get_tree().process_frame
	if dir != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
func _carta() -> Node:
	var l := get_tree().root.find_children("Tarjeta", "", true, false).filter(func(x): return not x.get_parent().is_queued_for_deletion())
	return null if l.is_empty() else l[0]
func _w(n := 3) -> void:
	for i in n: await get_tree().process_frame
## Un toque de verdad, por la pantalla: si hay algo encima, lo recibe eso.
func _dedo(c: Control, donde := Vector2(0.5, 0.5)) -> void:
	var hasta := Time.get_ticks_msec() + 420                    # dos toques seguidos son otra cosa (por reloj: con --fixed-fps el tiempo del juego vuela)
	while Time.get_ticks_msec() < hasta:
		await _w(1)
	for si in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = si
		e.position = c.get_global_transform_with_canvas() * (c.size * donde)
		e.global_position = e.position
		get_viewport().push_input(e, true)
		await _w(1)
	await _w(4)
func _filas(s) -> Array:
	return (s._lista.find_child("rollo", true, false).get_child(0).get_children() if s._lista else []).filter(func(x): return x is StashScreen.RAP.Renglon)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		dir = a[0]
	Profile.reset()
	Profile.credits = 9000
	StashScreen.abre_con = "helmet"                        # se tocó CABEZA en la pantalla del contrato
	var s := StashScreen.new()
	add_child(s)
	await _foto("eq_cabeza")
	_ok(s._lista != null and s._para == "helmet", "tocar CABEZA en el contrato no abre la lista")
	for k in ["oidos", "helmet", "vest", "ingle", "ojos", "cara"]:            # los auriculares primero: el casco reglamentario tapa las orejas
		s._tocar({}, "slot:" + k, 0)
		await get_tree().process_frame
		await get_tree().process_frame
		var f := _filas(s).filter(func(x): return x.d.get("boton", "") == "COMPRAR" and x.d.puede)
		_ok(not f.is_empty(), "%s: de nuevo, no hay nada para comprarse" % k)
		if f.is_empty():
			continue
		var id: String = f[0].d.e.id
		var antes := Profile.credits
		f[0].hace.call()
		await _w()
		_ok(_carta() != null and Profile.credits == antes, "%s: se cobró sin preguntar" % k)
		_carta()._si.pressed.emit()
		await _w()
		_ok(_carta() == null and Profile.credits < antes, "%s: COMPRAR en la tarjeta no compra" % k)
		_ok(Profile.worn.get(k) is Dictionary and str(Profile.worn[k].id) == id, "%s: se compró %s y no quedó puesto" % [k, id])
	await _foto("eq_todo")
	# cada prenda con su color: casco gris, chaleco oliva; y una tela que hay que comprar
	for q in [["helmet", "gris"], ["vest", "oliva"]]:
		s._tocar(s._puestos[q[0]].e, "slot:" + q[0], 0)
		await _w()
		s._lista.find_child("tela_" + q[1], true, false).pressed.emit()
		await _w()
	_ok(str(Profile.worn.helmet.col) == "gris" and str(Profile.worn.vest.col) == "oliva" and str(Profile.worn.ingle.get("col", "")) == "", "los colores no son de a uno: %s" % [Profile.worn])
	var cr := Profile.credits
	s._lista.find_child("tela_bosque", true, false).pressed.emit()
	await _w()
	_ok(s._probando == ["vest", "bosque"] and Profile.credits == cr and str(Profile.worn.vest.col) == "oliva", "una tela ajena se prueba, no se cobra")
	s._lista.find_child("Comprar", true, false).pressed.emit()
	await _w()
	_carta().find_child("No", true, false).pressed.emit()
	await _w()
	_ok(_carta() == null and Profile.credits == cr, "NO en la tarjeta no gasta nada")
	s._lista.find_child("Comprar", true, false).pressed.emit()
	await _w()
	_carta()._si.pressed.emit()
	await _w()
	_ok(Profile.credits == cr - 600 and str(Profile.worn.vest.col) == "bosque" and s._probando.is_empty(), "la tela comprada no quedó en el chaleco")
	s._tocar(s._puestos.traje.e, "slot:traje", 0)
	await _w()
	s._lista.find_child("tela_oliva", true, false).pressed.emit()
	await _w()
	_ok(str(Profile.selected.traje) == "oliva" and str(Profile.worn.helmet.col) == "gris", "el traje no se pinta aparte")
	# la munición: cuántas cajas y cuánto sale
	Profile.stash_cap = 400
	Profile.credits = 5000
	var bala := "ammo:" + Ammo.item_id(str(Profile.equipped.primary), "std")
	var T := StashScreen.TIENDA
	var habia := Profile._stash_have(bala)
	StashScreen.COMPRAR.de_tienda(s, bala)
	await _w()
	_carta().find_child("n4", true, false).pressed.emit()
	_ok(Profile.credits == 5000 and _carta().n == 4, "elegir la cantidad no compra")
	_carta()._si.pressed.emit()
	await _w()
	_ok(Profile.credits == 5000 - 4 * T.precio(bala) and Profile._stash_have(bala) == habia + 4 * T.caja_de(bala), "4 cajas: cuatro precios y cuatro cajas")
	Profile.credits = T.precio(bala) * 2 + 5
	StashScreen.COMPRAR.de_tienda(s, bala)
	await _w()
	_ok(_carta()._tope() == 2 and _carta().find_child("n3", true, false).disabled and not _carta().find_child("n2", true, false).disabled, "no deja elegir más de lo que alcanza")
	_carta().cerrar()
	await _w()
	Profile.credits = 4000
	# sacarse el casco y volver a ponérselo desde el alijo
	var casco := str(Profile.worn.helmet.id)
	s._tocar({}, "slot:helmet", 0)
	for i in 3: await get_tree().process_frame
	_filas(s).filter(func(x): return x.d.get("boton", "") == "SACARSE")[0].hace.call()
	for i in 3: await get_tree().process_frame
	_ok(not Profile.worn.has("helmet"), "SACARSE no saca el casco")
	_filas(s).filter(func(x): return x.d.get("boton", "") == "PONERSE")[0].hace.call()
	for i in 3: await get_tree().process_frame
	_ok(Profile.worn.get("helmet") is Dictionary and str(Profile.worn.helmet.id) == casco and Profile.gear.all(func(g): return str(g.id) != casco), "PONERSE no lo pone o lo duplica")
	s._para = ""
	s._marcar()
	for i in 3: await get_tree().process_frame
	_ok(s._lista == null, "la lista no se cierra")
	# con el dedo, en pantalla ancha y en 16:9: nada tapa los puestos del cuerpo (dueño 28/12/2026: el cartel tapaba el guilli y no se lo podía sacar)
	for id in ["belt_3", "bolsa_2", "pack_3", "ingle_2"]:       # con todo encima, como el dueño: es cuando menos lugar queda
		Profile.gear.append(Gear.piece(id))
		StashScreen.REJ.vestir(Profile.gear.size() - 1)
	for ancho in [1600, 1280]:
		get_window().size = Vector2i(ancho, 720)
		Profile.worn.guilli = Gear.piece("guilli_1")
		s._sel = {}
		s._marcar()
		await _w(6)
		for con in ["nada elegido", "una bala elegida"]:
			for k in s._puestos:
				s._para = ""
				s._ir("equipo")
				s._sel = {}
				if con != "nada elegido":
					s._sel = s._alijo.cosas.filter(func(x): return str(x.e.id).begins_with("ammo:"))[0].e
				s._marcar()
				await _w(4)
				await _dedo(s._puestos[k])
				_ok(s._modo == "armas" if k in ["primary", "secondary"] else s._para == k, "%d de ancho, %s: se toca %s y no responde" % [ancho, con, k])
		s._ir("equipo")
		await _dedo(s._puestos.guilli)
		var sale: bool = not _filas(s).is_empty() and _filas(s)[0].d.get("boton", "") == "SACARSE"
		_ok(sale, "tocar el guilli no ofrece SACARSE")
		if sale:
			await _dedo(_filas(s)[0], Vector2(0.86, 0.5))
		_ok(not Profile.worn.get("guilli") is Dictionary and Profile.gear.any(func(g): return str(g.id) == "guilli_1"), "SACARSE no saca el guilli")
	s._para = ""
	s.queue_free()
	for q in ["helmet", "vest", "ingle"]:
		var m := Market.new()
		Market._parte = q
		add_child(m)
		m._cambiar_mundo("extraccion", "proteccion")
		await _foto("tienda_" + q)
		_ok(m._items.size() >= 3 and m._items.all(func(x): return str(Gear.def(str(x.k).trim_prefix("eq_")).get("kind", "")) == q), "la tienda, filtrada por %s, muestra %s" % [q, m._items.map(func(x): return x.k)])
		m.queue_free()
	Market._parte = ""
	Profile.reset()
	print("EQUIPARSE %d fallas" % malas)
	get_tree().quit(1 if malas else 0)
