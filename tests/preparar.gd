extends Node
## LA EXTRACCIÓN PASO A PASO, tocando los botones de verdad: EXTRACCIÓN → contrato → PREPARAR EQUIPO → tocar el arma, cargar los cargadores → LISTO → avisos → corregir → entrar, y ya en la torre que
## RECARGAR use los del chaleco y no los de la mochila. También que una partida de extracción repetida vuelva a pasar por acá.
##   godot --headless --path . --fixed-fps 60 tests/preparar.tscn
const TIENDA := preload("res://systems/inventory/tienda.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const AVI := preload("res://systems/ui/avisos_salida.gd")
const LLEVAR := preload("res://systems/torre/llevar.gd")
var m
var mal := 0
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1
## La partida se carga en otro hilo y tarda según lo ocupada que esté la máquina: se espera por reloj (hasta 90 s), no por cuadros.
func _cargada(lista: Callable) -> void:
	var hasta := Time.get_ticks_msec() + 90000
	while not lista.call() and Time.get_ticks_msec() < hasta:
		await _w(5)
func _w(n: int) -> void:
	for i in n: await get_tree().process_frame
func _st() -> StashScreen:
	var l: Array = m.ui.find_children("*", "StashScreen", true, false).filter(func(x): return not x.is_queued_for_deletion())
	return null if l.is_empty() else l[-1]
func _toca(de: Node, n: String) -> bool:
	var l: Array = de.find_children(n, "Button", true, false).filter(func(x): return not x.is_queued_for_deletion() and not x.disabled)
	if l.is_empty():
		return false
	l[0].pressed.emit()
	return true
func _c() -> Node:
	return _st()._banco._carg
func _fila(n: String) -> void:                                   # el botón de esa fila de la derecha
	_st()._banco._op.find_child(n, true, false).find_child("Boton", true, false).pressed.emit()
	await _w(2)
func _si() -> void:
	load("res://systems/ui/comprar_ui.gd")._abierta.get_ref()._si.pressed.emit()
	await _w(2)
func _ids() -> Array:
	return AVI.lista().map(func(a): return str(a.id).get_slice(":", 0))

func _ready() -> void:
	seed(3)
	Profile.reset()
	Profile.xp = 9000
	Profile.stash_cap = 200
	Profile.owned = ["m4a1", "ak47", "m1911"]
	Profile.equipped = {"primary": "m4a1", "secondary": "m1911"}
	Profile.ammo = {"556_std": 260, "45acp_std": 60, "762x39_std": 60}
	Profile.supplies = {"bandage": 3, "g_frag": 1}
	Profile.worn = {"belt": Gear.piece("belt_1"), "pack": Gear.piece("pack_1")}
	Profile.gear = [Gear.piece("helmet_1")]
	Profile.contents = {}
	REJ.al_dia()
	StashScreen.hoja = "equipo"
	load("res://systems/net/en_linea.gd").poner(Online)
	Online.jugar_local()                                          # ya eligió cómo jugar
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _w(5)
	m.menu.torre()
	await _w(3)
	ok(m.menu._en == "torre" and "PREPARAR EQUIPO" in m.menu._jugar.text, "EXTRACCIÓN → contrato: el botón dice PREPARAR EQUIPO")
	var eq = m.menu.find_children("*", "", true, false).filter(func(x): return x.has_signal("toca") and x is Control)
	var ev := InputEventMouseButton.new()                    # un toque de verdad en CABEZA
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = Vector2(20, 160)
	if not eq.is_empty():
		eq[0]._gui_input(ev)
	await _w(6)
	ok(_st() != null and _st()._para == "helmet" and _st()._lista != null, "tocar CABEZA en el contrato abre qué ponerse en la cabeza")
	if _st() != null:
		_st().queue_free()
	m.show_menu()
	await _w(3)
	m.menu.torre()
	await _w(3)
	eq = m.menu.find_children("*", "", true, false).filter(func(x): return x.has_signal("toca") and x is Control and not x.is_queued_for_deletion())
	ev.position = Vector2(100, 50)
	eq[0]._gui_input(ev)
	await _w(6)
	ok(_st() != null and _st()._modo == "armas" and _st()._banco.arma == "m4a1" and _st()._banco.lugar == "balas", "tocar el fusil en el contrato abre su hoja, en la munición")
	if _st() != null:
		_st()._ir("equipo")
		_st().queue_free()
	m.show_menu()
	await _w(3)
	m.menu.torre()
	await _w(3)
	m.menu._jugar.pressed.emit()
	await _w(4)
	ok(_st() != null and str(_st().contrato.mapa) == "nightfall" and m.partida == null, "abre la preparación, no la partida")
	var a := _ids()
	print("  avisos con lo mínimo: ", a)
	ok("vacia" in a and not "vest" in a and "helmet" in a and "cura" in a, "sin preparar nada, avisa que faltan cargadores, casco y curación; el chaleco de entrada está siempre")
	_st()._tocar(_st()._puestos.primary.e, "slot:primary", 0)      # el arma: adentro están la munición y los cargadores
	await _w(3)
	ok(_st()._modo == "armas" and _c()._mios().size() == 1 and _st()._banco._op.find_child("Bala_std", true, false) != null, "tocar el arma abre su hoja: el cargador puesto, AGREGAR y las balas")
	_c().agregar()
	await _w(2)
	for i in 4:                                                  # tenía 5 vacíos guardados: PONER EN EL CHALECO
		await _fila("Tam_std")
	var c := CARG.cuenta(Profile.contents, "m4a1")
	ok(MC.todos("m4a1", CARG.A_MANO).size() == 4 and c.balas_mano == 0 and _c().agregando, "de los guardados pasan 4 al chaleco, vacíos y sin salir de ahí")
	_c().agregar()
	await _w(2)
	await _fila("Bala_std")
	c = CARG.cuenta(Profile.contents, "m4a1")
	ok(c.mano == 4 and c.balas_mano == 120 and int(Profile.ammo["556_std"]) == 140, "LLENAR LOS 5 CON estándar: un solo toque (%s)" % c)
	Profile.credits += 5000
	_c().tocar(_c()._mios()[1])
	await _w(2)
	var cr: int = Profile.credits
	await _fila("Bala_tr")
	await _si()
	ok(CARG.tipo(str(MC.en(_c()._sel).id)) == "tr" and int(MC.en(_c()._sel).n) == 30 and Profile.credits < cr and int(Profile.ammo["556_std"]) == 170, "tocar uno y COMPRAR Y LLENAR trazante: sólo ése, y las que tenía vuelven")
	await _fila("Bala_std")
	ok(CARG.tipo(str(MC.en(_c()._sel).id)) == "std" and int(Profile.ammo["556_std"]) == 140, "y se vuelve a la estándar")
	ok(MC.comprar_y_llevar("carg:556:m4:std", 2), "se compran dos más")
	for i in 2:
		_c()._sel = MC.todos("m4a1", CARG.A_MANO)[-1]
		_c()._a("lejos")
		await _w(2)
	_c()._sel = []
	_c().cambio.emit()
	await _w(2)
	await _fila("Bala_std")
	c = CARG.cuenta(Profile.contents, "m4a1")
	ok(c.lejos == 2, "y dos quedan en la mochila (%s)" % c)
	_c().tocar(MC.todos("m4a1", CARG.A_MANO)[0])
	await _w(2)
	_toca(_st(), "Vaciar")
	await _w(2)
	ok(CARG.cuenta(Profile.contents, "m4a1").mano == c.mano - 1 and int(Profile.ammo["556_std"]) == 80 + 30, "tocar uno lleno y VACIAR: las balas vuelven al alijo y el cargador queda (%d)" % int(Profile.ammo["556_std"]))
	_toca(_st(), "listo")
	await _w(3)
	ok(m.partida == null and _st()._avisos != null and "mochila" in _ids(), "LISTO avisa: hay cargadores en la mochila (%s)" % [_ids()])
	_toca(_st()._avisos, "corregir")
	await _w(3)
	ok(m.partida == null and _st()._avisos == null, "CORREGIR vuelve al equipo")
	_toca(_st(), "listo")
	await _w(3)
	for i in 8:                                                                  # arregla todo desde los avisos
		var l := AVI.lista().filter(func(x): return str(x.get("ir", "")) == "")
		if l.is_empty():
			break
		AVI.arreglar(l[0])
		await _w(2)
	c = CARG.cuenta(Profile.contents, "m4a1")
	ok(c.lejos == 0 and c.mano == 6 and AVI.lista().is_empty(), "con los botones queda todo corregido (%s, %s)" % [c, _ids()])
	ok(Profile.worn.get("vest") is Dictionary and Profile.worn.get("helmet") is Dictionary, "chaleco y casco puestos desde el aviso")
	# uno a la mochila a propósito y se entra igual
	for k in ["belt", "vest"]:
		for i in Profile.contents[k].size():
			if CARG.cuenta(Profile.contents, "m4a1").lejos == 0 and Profile.contents[k][i] is Dictionary and CARG.va_con(str(Profile.contents[k][i].id), "m4a1"):
				REJ.a_la_mochila(Profile.contents, k, i)
	Profile.changed.emit()
	c = CARG.cuenta(Profile.contents, "m4a1")
	_st()._cerrar_avisos()
	_toca(_st(), "listo")
	await _w(3)
	ok(_ids() == ["mochila"], "el aviso de la mochila vuelve a salir")
	_toca(_st()._avisos, "entrar")
	await _cargada(func(): return m.partida != null and m.partida.armada and m.partida.player != null)
	await _w(10)
	ok(m.partida != null and m.partida.modo == "incursion", "ENTRAR IGUAL entra a la torre")
	var p = m.partida.player
	var w: Firearm = p.weapons.primary
	ok(w.mag == 30 and w.reserve == c.balas_mano and p.inventory.count("carg:556:m4:std") == c.balas_lejos, "con lo que preparaste: %d a mano, %d en la mochila" % [w.reserve, p.inventory.count("carg:556:m4:std")])
	m.partida.controller.set_physics_process(false)
	for k in CARG.A_MANO:                                      # tiró todo lo de a mano
		for i in p.layout[k].size():
			if p.layout[k][i] is Dictionary and CARG.va_con(str(p.layout[k][i].id), "m4a1"):
				p.layout[k][i] = null
	w.mag = 5
	REJ.acomodar(p)
	var hud = get_tree().get_first_node_in_group("hud")
	p.inp.reload = true
	p._sin_t = -9.0
	p._sin_cargadores(0.0)
	await _w(2)
	ok(not w.reloading and w.mag == 5, "RECARGAR con todo en la mochila: no recarga")
	ok(hud != null and "MOCHILA" in str(hud.get("_toast_t") if hud.get("_toast_t") != null else hud._toasts), "y te lo dice")
	print("  cargadores a mano en pantalla: ", hud._carg)
	LLEVAR.todo_a_mano(p)
	ok(w.can_reload() and w.reserve == 30, "pasado al chaleco, sí")
	m.partida.match_over.emit({"result": "otra"})
	await _w(6)
	ok(m.partida == null and _st() != null and _st().contrato.modo == "incursion", "OTRA VEZ en la extracción vuelve a PREPARAR EQUIPO")
	_st().tienda.emit()
	await _w(4)
	var t = m.ui.get_child(m.ui.get_child_count() - 1)
	ok(t is Market and t.mundo == "extraccion", "de la preparación a la TIENDA de extracción")
	t.closed.emit()
	await _w(4)
	ok(_st() != null, "y de vuelta a la preparación")
	_st().closed.emit()
	await _w(4)
	ok(m.menu != null and m.menu._en == "torre", "atrás: el contrato")
	Profile.reset()
	print("PREPARAR: %d fallas" % mal)
	get_tree().quit(mal)
