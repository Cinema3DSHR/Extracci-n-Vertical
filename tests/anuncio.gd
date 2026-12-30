extends Node
## LA TARJETA AL ENTRAR y EL LUGAR DEL DÍA (dueño 30/12/2026): sale una vez, sólo en la portada, se cierra con la X y no vuelve ese día; un regalo va en la tarjeta; y lo que
## promete está de verdad en ese lugar, con y sin cuenta.   godot --headless --path . tests/anuncio.tscn [-- <carpeta de fotos>]
const GameS := preload("res://systems/core/c90_game.gd")
const DIA := preload("res://systems/modes/dia.gd")
const AN := preload("res://systems/ui/anuncio.gd")
const PZ := preload("res://systems/actor/piezas.gd")
var mal := 0
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1
func _w(n: int) -> void:
	for _i in n: await get_tree().process_frame
func _foto(n: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty(): return
	DirAccess.make_dir_recursive_absolute(a[0])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [a[0], n], 0.92)
func _hay(b, l: Dictionary) -> int:                          # cuántos muebles de ese lugar tienen lo prometido
	var n := 0
	for c in b.del_lugar:
		var s = b.torre._por[l.en]
		var va := false
		for it in c.items:
			var id := str(it[0]).get_slice("@", 0)
			match str(l.id):
				"negro": va = va or PZ.es_negra(id) or (id.begins_with("eq_") and int(Gear.def(id.substr(3)).lvl) == 6)
				"nivel4": va = va or (id.begins_with("eq_") and int(Gear.def(id.substr(3)).lvl) == 4)
				"armas": va = va or (id.begins_with("w_") and PZ.de_id(id).size() >= 2)
				"piezas": va = va or (id.begins_with("pz_") and int(PZ.ficha(id.substr(3)).tier) == 5)
				"balas": va = va or id.ends_with("_ap")
		n += int(va and c.inst == s and not b.en_llave(c))
	return n
func _ready() -> void:
	seed(5)
	for r in [DIA.RUTA, AN.RUTA]:
		DirAccess.remove_absolute(r)
	preload("res://tests/alijo.gd").perfil()
	# --- lo que se anuncia
	ok(DIA.DONDE.all(func(e): return DIA.LUGARES.all(func(q): return DIA._lugar(q.id, e).donde != "") and AN.FOTO.has(e) and ResourceLoader.exists("res://systems/ui/fotos/%s.webp" % AN.FOTO[e])), "todos los lugares existen y tienen foto")
	ok(DIA.LUGARES.all(func(q): return AN.MUESTRA.has(q.id) and q.get("de", []).all(func(i): return Inventory.defs().has(i) or i == "pz_negra" or Gear.data().has(str(i).substr(3)) or not PZ.ficha(str(i).substr(3)).is_empty())), "todo lo que se promete existe")
	var s: Dictionary = DIA._del_servidor({"id": "oro", "lugar": ["negro", "t04_e"]}, {"pedido": ["reloj", 1, 1.5]})
	ok(s.lugar.n == "EQUIPO NEGRO" and s.lugar.donde == "CASINO" and s.lugar.piso == "PISO 4", "lo decide el servidor: %s en %s, %s" % [s.lugar.n, s.lugar.donde, s.lugar.piso])
	ok(DIA._del_servidor({"lugar": ["nada", "luna"]}, DIA.hoy()).lugar == DIA.hoy().lugar, "un lugar que no existe no se acepta")
	# --- la tarjeta
	load("res://systems/net/en_linea.gd").poner(Online)
	Online.jugar_local()
	DIA._guardado().servidor = {"dia": DIA.fecha(), "id": "apagon", "lugar": ["negro", "t04_e"]}
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _w(40)
	var a = m.menu.get_node_or_null("Anuncio")
	ok(a != null and a.find_child("X", true, false) != null, "al entrar sale la tarjeta, con su X")
	await _foto("tarjeta")
	if a != null: a.find_child("X", true, false).pressed.emit()
	await _w(3)
	m.menu.portada()
	await _w(3)
	ok(m.menu.get_node_or_null("Anuncio") == null, "cerrada, no vuelve a salir ese día")
	await _foto("portada")
	m._cartel("RECIBISTE 5.000 CR")
	await _w(5)
	a = m.menu.get_node_or_null("Anuncio")
	ok(a != null and m._cart == null, "un regalo va en la tarjeta y no en el cartel")
	await _foto("regalo")
	if a != null: a.cerrar()
	await _w(3)
	m._abrir("tienda")
	await _w(5)
	m._cartel("RECIBISTE 100 CR")
	await _w(3)
	ok(m.menu == null or not is_instance_valid(m.menu) or m.menu.get_node_or_null("Anuncio") == null, "mientras se prepara el equipo no aparece nada")
	m._cartel("LOGRO: UNO")
	m._cartel("LOGRO: DOS")
	await _w(3)
	ok(m._cart.get_child(0).get_child_count() == 1, "los demás carteles, de a uno")
	m.queue_free()
	AN.regalos.clear()
	await _w(3)
	# --- lo prometido está
	for con in [false, true]:
		for q in DIA.LUGARES:
			var g = GameS.new()
			g.map_script = load("res://systems/torre/mundo_map.gd")
			g.map_estilo = "mapa"
			g.map_id = "nightfall"
			g.map_variante = "29:%d" % (randi() % 900 + 1)
			g.modo = "incursion"
			var en: String = DIA.DONDE[randi() % DIA.DONDE.size()]
			DIA._guardado().servidor = {"dia": DIA.fecha(), "id": "oro", "lugar": [q.id, en]}
			if con:
				var l := [["eq_vest_6", 1]]
				for i in int(q.k) if q.has("de") else 0: l.append([q.de[i], 1, "L"])
				g.set_meta("mundo", {"id": "x", "gente": 9, "rivales": [], "botin": l})
			add_child(g)
			var n := _hay(g.partida.botin, DIA.hoy().lugar)
			ok(n == int(q.k), "%s · %s en %s: %d de %d" % ["con cuenta" if con else "sin cuenta", q.n, DIA.hoy().lugar.donde, n, q.k])
			g.free()
			await _w(2)
	for r in [DIA.RUTA, AN.RUTA]:
		DirAccess.remove_absolute(r)
	Profile.reset()
	print("== ANUNCIO: %d fallas ==" % mal)
	get_tree().quit(1 if mal else 0)
