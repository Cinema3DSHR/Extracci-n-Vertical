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
	m.menu.equipo()
	await _w(5)
	var pr = m.menu.find_children("*", "Control", true, false).filter(func(c): return c.get_script() == load("res://systems/ui/preparar_rapida.gd") and not c.is_queued_for_deletion())[-1]
	for q in ["primary", "secondary", "balas:primary", "balas:secondary", "helmet", "vest", "lateral", "cuello", "hombros", "ingle", "camuflaje", "operador", "inj_life", "g_frag", "g_smoke", "g_stun", "g_incendiary"]:
		pr.elegir(q)
		await _w(1)
	pr._abrir_banco("m4a1")
	await _w(3)
	ok(pr._banco._lista.get_child_count() > 0 and pr._banco._op.get_child_count() > 1 and pr._banco._lugares.get_child_count() > 3 and pr._banco._mod != null, "el banco se abre lleno (no en negro)")
	Profile.credits = 30000
	pr._banco.lugar = "mira"
	pr._banco.refrescar()
	await _w(1)
	var T = load("res://systems/inventory/tienda.gd")
	T.comprar_para("m4a1", "mira_punto")
	await _w(2)
	ok(str(T.piezas("m4a1").get("mira", "")) == "mira_punto", "se le cambia una pieza al arma de las rápidas")
	pr._atras()
	await _w(2)
	ok(pr._banco == null and m.menu._en == "equipo", "MI EQUIPO: todas las casillas y el banco de armas")
	pr.volver.emit()
	await _w(3)
	ok(m.menu._en == "elegir", "y vuelve a PARTIDAS RÁPIDAS")
	await _armeria()
	for q in ["equipo", "torre"]:
		if q == "equipo": m.menu.equipo()
		else: m.menu.torre()
		m._abrir("tienda")
		await _w(3)
		var ti = m.ui.get_child(m.ui.get_child_count() - 1)
		ok(ti is Market and ti.mundo == ("rapidas" if q == "equipo" else "extraccion"), "la tienda abre del lado de donde venís (%s)" % ti.mundo)
		for w in ["rapidas", "extraccion"]:
			ti._cambiar_mundo(w)
			for r in ti._de_mundo():
				ti._show(str(r[0]))
				await _w(1)
		var D = load("res://systems/modes/dotacion.gd")
		Profile.credits = 9000
		var j0: int = D.hay("inj_life")
		var al := str(Profile.supplies)
		ti._cambiar_mundo("rapidas", "kits")
		await _w(3)
		var bc: Array = ti.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion() and str(b.text).strip_edges().begins_with("COMPRAR"))
		if not bc.is_empty():
			bc[0].pressed.emit()
		await _w(3)
		ok(Profile.credits < 9000 and D.hay("inj_life") > j0 and str(Profile.supplies) == al, "un kit comprado en la tienda va a la bolsa (%d → %d jeringas, %d CR)" % [j0, D.hay("inj_life"), Profile.credits])
		ti.closed.emit()
		await _w(3)
		ok(m.menu != null and m.menu._en == q, "y vuelve a " + q)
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
	Profile.reset()
	print("FLUJO: %d fallas" % mal)
	get_tree().quit(mal)
## ARMERÍA desde los tres lados: comprarla la deja puesta donde corresponde, con sus piezas a mano; armada se paga todo junto y viene con lo elegido.
func _armeria() -> void:
	var D = load("res://systems/modes/dotacion.gd")
	var T = load("res://systems/inventory/tienda.gd")
	for q in [["equipo", "ak47", true], ["torre", "mp5_1", false], ["portada", "g36c", true]]:
		match q[0]:
			"equipo": m.menu.equipo()
			"torre": m.menu.torre()
			_: m.menu.portada()
		await _w(3)
		m._abrir("armeria")
		await _w(3)
		var ar = m.ui.get_child(m.ui.get_child_count() - 1)
		Profile.credits = 30000
		var otra: String = str(Profile.equipped.primary) if q[0] == "equipo" else D.arma("primary")
		ar._select(q[1])
		await _w(2)
		var pz := {}
		if q[2]:
			ar._btn_armada.pressed.emit()
			await _w(2)
			var b = ar._hoja.get_node("Banco")
			b.find_child("Recomendada", true, false).pressed.emit()
			await _w(2)
			for i in ["mira_abierta", "mira_punto"]:                    # se prueba una y se cambia por otra: queda la última
				b.lugar = "mira"
				b._carro["mira"] = i
				b.refrescar()
				await _w(1)
			pz = b._carro.duplicate()
			ok(not Profile.owned.has(q[1]) and Profile.credits == 30000 and pz.size() > 1, "%s: armar %s no cobra nada todavía: %s" % [q[0], q[1], pz.values()])
			var pies: Array = b._pie.find_children("Asi*", "Button", true, false).filter(func(x): return not x.is_queued_for_deletion())
			var v: int = T.precio_asi(q[1], pz)
			b._comprar(pz.duplicate())
			await _w(3)
			ok(Profile.credits == 30000 - v and v > Profile.weapon_price(q[1]) and pies.size() == 1, "COMPRAR ASÍ cobra lo que dice (%d)" % v)
		else:
			ar._btn_buy.pressed.emit()
			await _w(3)
			ok(Profile.credits == 30000 - Profile.weapon_price(q[1]), "%s: comprar sola cobra el arma" % q[0])
		ok(Profile.owned.has(q[1]) and T.piezas(q[1]) == pz, "es tuya con %s" % [T.piezas(q[1]).values()])
		ok(ar._hoja != null and ar._hoja.get_node("Banco").arma == q[1] and ar._hoja.get_node("Banco")._op.get_child_count() > 1, "y sigue en sus piezas")
		ok((D.arma("primary") == q[1]) == (q[0] != "torre") and (str(Profile.equipped.primary) == q[1]) == (q[0] != "equipo"), "puesta donde corresponde (rápidas %s · extracción %s, la otra era %s)" % [D.arma("primary"), Profile.equipped.primary, otra])
		ar._cerrar_banco()
		await _w(2)
		ok(ar._hoja == null and ar.sel == q[1] and ar._btn_piezas.visible, "y vuelve a la armería con CAMBIAR PIEZAS")
		ar.closed.emit()
		await _w(3)
		ok(m.menu != null and m.menu._en == q[0], "y a " + q[0])
	Profile.credits = 100
	ok(not T.comprar_asi("hk416" if Firearm.all_stats().has("hk416") else "smg_3", {}) and Profile.credits == 100, "sin plata no se compra")
	Profile.reset()
	m.menu.elegir()
	await _w(2)
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1
func _w(n: int) -> void:
	for i in n: await get_tree().process_frame
