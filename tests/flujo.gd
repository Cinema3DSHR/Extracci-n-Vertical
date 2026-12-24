extends Node
## Recorre el juego como un jugador: portada → elegir → jugar (carga) → pausa → seguir → fin → OTRA VEZ → fin → CAMBIAR MAPA → partida rápida → salir.
##   godot --headless --path . --fixed-fps 60 tests/flujo.tscn
var m
var mal := 0
func _ready() -> void:
	Profile.reset()
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _w(5)
	ok(m.menu != null and m.menu._en == "portada", "portada")
	m.menu.elegir()
	for id in m.menu._mapas.orden:
		m.menu._elegir_mapa(id)
		for q in m.menu._modos_de(id):
			m.menu.sel.modo = q
			m.menu._armar_panel()
		await _w(1)
	ok(m.menu._modos_de("tren").has("vagones") and not m.menu._modos_de("represa").has("vagones"), "vagones sólo en el tren")
	m.menu._elegir_mapa("contenedores")
	m.menu.sel.modo = "duelo"
	m.menu.sel.n = 2
	m.menu._lanzar()
	await _w(110)
	ok(m.partida != null and m.partida.partida != null and m.partida.map.id_mapa == "contenedores" and m.partida.modo_n == 2, "arranca lo elegido")
	ok(m.menu == null and not m.has_node("Cargando"), "sin menú debajo")
	var g = m.partida
	g._toggle_panel()
	ok(get_tree().paused, "pausa")
	g._panel.closed.emit()
	ok(not get_tree().paused, "seguir")
	var x0 := Profile.xp
	var c0 := Profile.credits
	g.partida.yo.bajas = 3
	g.partida.yo.puntos = 340
	g.partida._final(1)
	await _w(5)
	print("xp %d → %d · créditos %d → %d" % [x0, Profile.xp, c0, Profile.credits])
	ok(Profile.xp > x0 and Profile.credits > c0, "la partida paga")
	m.partida.match_over.emit({"result": "otra"})
	await _w(110)
	ok(m.partida != null and m.partida != g and m.partida.modo == "duelo", "OTRA VEZ")
	m.partida.partida._final(2)
	await _w(5)
	m.partida.match_over.emit({"result": "elegir"})
	await _w(5)
	ok(m.partida == null and m.menu != null and m.menu._en == "elegir", "CAMBIAR MAPA O MODO")
	for k in 3:
		m.menu.portada()
		m.menu._rapida()
		await _w(110)
		ok(m.partida != null and m.partida.partida != null, "PARTIDA RÁPIDA: %s · %s" % [m._cfg.nombre, m._cfg.modo])
		m.partida.match_over.emit({"result": "menu"})
		await _w(5)
		ok(m.menu != null and m.menu._en == "portada", "vuelve a la portada")
	for q in ["armeria", "deposito", "tienda", "ranking", "cuenta", "ajustes"]:
		m._abrir(q)
		await _w(4)
		m.ui.get_child(m.ui.get_child_count() - 1).closed.emit()
		await _w(3)
	ok(m.menu != null, "cuartel")
	m._abrir("animaciones")
	await _w(20)
	m.anim_lab.match_over.emit({})
	await _w(5)
	Profile.reset()
	print("FLUJO: %d fallas" % mal)
	get_tree().quit(mal)
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1
func _w(n: int) -> void:
	for i in n: await get_tree().process_frame
