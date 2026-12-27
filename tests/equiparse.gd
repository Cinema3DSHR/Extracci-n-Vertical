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
		f[0].hace.call()
		await get_tree().process_frame
		await get_tree().process_frame
		_ok(Profile.worn.get(k) is Dictionary and str(Profile.worn[k].id) == id, "%s: se compró %s y no quedó puesto" % [k, id])
	await _foto("eq_todo")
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
