extends Node
## MAPAS SUELTOS de punta a punta (docs/MAPAS_SUELTOS.md), con la carpeta servida acá al lado: tools/test_sueltos.sh la prepara.
##   el juego lee la lista → el mapa aparece en EXTRA con su foto → se baja → se monta → se juega → se saca de la lista y desaparece
const PAQ := preload("res://systems/core/paquetes.gd")
const OPS := preload("res://systems/ui/opciones_partida.gd")
var mal := 0
func ok(b: bool, t: String) -> void:
	print("  OK    " if b else "  FALLA ", t)
	if not b: mal += 1
func _hasta(f: Callable, seg := 20.0) -> void:
	var t := Time.get_ticks_msec()
	while not f.call() and Time.get_ticks_msec() - t < seg * 1000.0:
		await get_tree().process_frame

func _ready() -> void:
	var id := "s_prueba"
	ok(not PAQ.esta(id) and PAQ.sueltos.is_empty(), "al principio no hay nada")
	var o = OPS.new()
	o.cargar()
	o.grupo = "extra"
	ok(o.lista_modos() == [] and not o.mundos().any(func(q): return q.id == "extra"), "sin conexión y sin mapas sueltos, EXTRA no se muestra")
	var p = PAQ.new()
	add_child(p)
	await _hasta(func(): return PAQ.sueltos.has(id))
	ok(PAQ.sueltos.keys() == [id], "leyó la lista y descartó lo mal escrito y lo que pide un juego más nuevo: %s" % [PAQ.sueltos.keys()])
	o.sumar_sueltos()
	ok("duelo" in o.lista_modos() and id in o.lista_mapas("duelo"), "aparece en EXTRA: %s" % [o.lista_modos()])
	ok(o.mapa(id).nombre != "" and PAQ.tapa(id) != null and load("res://systems/ui/menu_principal.gd").foto(id, "portada") != null, "con su nombre y su foto, antes de bajarlo")
	ok(p.estado(id) == "falta" and p.mb(id) > 0.0, "falta bajarlo (%.2f MB)" % p.mb(id))
	o.elegir_modo("duelo")
	o.elegir_mapa(id)
	p.bajar(id)
	await _hasta(func(): return p.estado(id) in ["listo", "error"], 30.0)
	ok(p.estado(id) == "listo", "se bajó y se montó: %s %s" % [p.estado(id), p.error.get(id, "")])
	var g = load("res://systems/core/c90_game.gd").new()
	g.map_script = load("res://systems/map/cual.gd").de(id)
	g.map_estilo = "mapa"
	g.map_id = id
	g.modo = "duelo"
	g.modo_n = 3
	add_child(g)
	if not g.armada: await g.lista
	g.partida.sin_premio = true
	ok(g.map.pasto != null and g.map._caras.size() == 1 and g.map._caras.all(func(m): return m.get_shader_parameter("img") != null) and g.map._cielo != null and g.map.pasto._sones.size() == 4, "el mapa se arma con sus imágenes, su cielo, su pasto y sus sonidos")
	for i in 240: await get_tree().process_frame
	ok(g.partida.gente.size() == 6 and g.partida.gente.any(func(b): return b != g.partida.yo and b.pos().distance_to(g.map.start) > 1.0), "y se juega")
	g.queue_free()
	await get_tree().process_frame
	var f := FileAccess.open(OS.get_environment("CARPETA") + "/lista.json", FileAccess.WRITE)
	f.store_string('{"mapas": []}')
	f.close()
	p.pedir_sueltos()
	await _hasta(func(): return PAQ.sueltos.is_empty())
	o.sumar_sueltos()
	ok(PAQ.sueltos.is_empty() and o.lista_modos() == [] and o.modo == "", "sacado de la lista, el menú deja de ofrecerlo")
	p._retirar({"packs": [{"name": "mapa_nightfall"}]})
	ok(not FileAccess.file_exists("user://content/mapa_%s.pck" % id), "y se borra del teléfono")
	print("%d fallas" % mal)
	get_tree().quit(mal)
