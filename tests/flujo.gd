extends Node
## Recorre el juego como un jugador: portada → PARTIDAS RÁPIDAS (modo → mapa → reglas → jugar, tocando la pantalla de verdad) → partida (carga) → pausa → seguir → fin →
## OTRA VEZ → fin → CAMBIAR MAPA → AL AZAR → salir. También guardados viejos y datos raros.
##   godot --headless --path . --fixed-fps 60 tests/flujo.tscn [-- menu [carpeta/]]          («menu»: sólo las pantallas de partidas rápidas, sin jugar;
##   con una carpeta que termine en «/», leyendo de ahí modos.json, fichas.json y mapas.json: para probar datos que todavía no están en el juego)
const OPC := preload("res://systems/ui/opciones_partida.gd")
const K := preload("res://systems/ui/kit_ui.gd")
var m
var mal := 0
var datos := ""                              ## de dónde lee el menú mientras dura la prueba
func _ready() -> void:
	OS.set_environment("EV_SUELTOS_URL", "http://127.0.0.1:9/")        # sin los mapas sueltos publicados: esos los prueba tools/test_sueltos.sh
	Profile.reset()
	print("con los datos del juego se ofrecen: ", OPC.new().lista_modos())
	_todo_aprobado()
	for q in OS.get_cmdline_user_args():
		if q.ends_with("/"):
			OPC.carpeta = q
	datos = OPC.carpeta
	DirAccess.remove_absolute(OPC.GUARDADO)
	load("res://systems/net/en_linea.gd").poner(Online)
	Online.jugar_local()                                          # ya eligió cómo jugar
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _w(5)
	_pantalla(1600)
	ok(m.menu != null and m.menu._en == "portada", "portada")
	_guardados()
	await _rapidas()
	if "menu" in OS.get_cmdline_user_args():
		print("FLUJO (menú): %d fallas" % mal)
		get_tree().quit(mal)
		return
	# a jugar con lo elegido: Las Cocheras, 2 contra 2, con las reglas cambiadas
	await _paso(0)
	await _modo("duelo")
	await _mapa("mer_cocheras")
	await _opcion("2 VS 2")
	var elegidas := {}
	for r in m.menu.ops.reglas_de("duelo"):
		await _opcion(str(r.ops[-1][1]), str(r.t))
		elegidas[str(r.k)] = r.ops[-1][0]
	await _boton("RESUMEN")
	var gana: String = m.menu.ops.objetivo()[0]
	var jugada: Dictionary = m.menu.ops.cfg()
	await _tocar(m.menu._elegir._cuerpo.get_node("Jugar").boton)
	await _w(110)
	ok(m.partida != null and m.partida.partida != null and m.partida.map.id_mapa == "mer_cocheras" and m.partida.modo_n == 2, "arranca lo elegido")
	ok(m._cfg.reglas == elegidas and m.partida.reglas == elegidas and elegidas.keys().all(func(k): return m.partida.partida.cfg[k] == elegidas[k]), "con sus reglas (%s para ganar): %s" % [gana, elegidas])
	ok(is_equal_approx(ceilf(m.partida.partida.tiempo / 60.0), float(elegidas.min)), "y su reloj: %.1f min" % (m.partida.partida.tiempo / 60.0))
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
	ok(m.partida != null and m.partida != g and m.partida.modo == "duelo" and m.partida.modo_n == 2 and m.partida.reglas == elegidas, "OTRA VEZ, con las mismas reglas")
	m.partida.partida._final(2)
	await _w(5)
	m.partida.match_over.emit({"result": "elegir"})
	await _w(5)
	ok(m.partida == null and m.menu != null and m.menu._en == "elegir" and m.menu._elegir.etapa == 0 and m.menu._elegir._hecho == 3 and _igual_a(jugada), "CAMBIAR MAPA O MODO: vuelve al modo, con lo jugado puesto (mapa, cantidad y reglas)")
	await _paso(3)
	await _tocar(m.menu._elegir._cuerpo.get_node("MiEquipo"))
	await _w(5)
	var pr = m.menu.find_children("*", "Control", true, false).filter(func(c): return c is StashScreen and not c.is_queued_for_deletion())[-1]
	ok(pr.rapida, "MI EQUIPO es la misma pantalla que la de la extracción")
	for q in ["helmet", "vest", "ingle", "ojos", "oidos", "cara", "belt", "bolsa", "inj_life", "g_frag", "g_smoke", "g_stun", "g_incendiary"]:
		pr._para = q
		pr._marcar()
		await _w(1)
		ok(pr._lista != null and pr._lista.get_child_count() > 0, "tocar %s muestra qué ponerse o comprar" % q)
	Profile.credits = 30000
	for q in ["primary", "secondary"]:
		pr._ir("equipo")
		pr._tocar(pr._puestos[q].e, "slot:" + q, 0)
		await _w(3)
		ok(pr._banco != null and pr._banco.lugar == "balas" and pr._banco._op.get_child_count() > 3, "tocar el arma (%s) abre su hoja en la munición" % q)
	pr._ir("equipo")
	pr._al_banco("m4a1")
	await _w(3)
	await _cargadores_rapidos(pr)
	pr._banco.find_child("Solapa_piezas", true, false).pressed.emit()
	await _w(3)
	ok(pr._banco._lista.get_child_count() > 0 and pr._banco._op.get_child_count() > 1 and pr._banco._lugares.get_child_count() > 3 and pr._banco._visor._mod != null, "el banco se abre lleno (no en negro)")
	Profile.credits = 30000
	pr._banco.lugar = "mira"
	pr._banco.refrescar()
	await _w(1)
	var T = load("res://systems/inventory/tienda.gd")
	T.comprar_para("m4a1", "mira_punto")
	await _w(2)
	ok(str(T.piezas("m4a1").get("mira", "")) == "mira_punto", "se le cambia una pieza al arma de las rápidas")
	pr._ir("equipo")
	await _w(2)
	ok(pr._modo == "equipo" and m.menu._en == "equipo", "MI EQUIPO: todas las casillas y el banco de armas")
	pr.closed.emit()
	await _w(3)
	ok(m.menu._en == "elegir" and m.menu._elegir.etapa == 3, "y vuelve al resumen de PARTIDAS RÁPIDAS")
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
			await _carta_si()
		await _w(3)
		ok(Profile.credits < 9000 and D.hay("inj_life") > j0 and str(Profile.supplies) == al, "un kit comprado en la tienda va a la bolsa (%d → %d jeringas, %d CR)" % [j0, D.hay("inj_life"), Profile.credits])
		ti.closed.emit()
		await _w(3)
		ok(m.menu != null and m.menu._en == q, "y vuelve a " + q)
	for k in 3:
		m.menu.portada()
		await _w(20)
		await _tocar(m.menu._pag.get_node("AlAzar"))
		await _w(110)
		await _cargada(func(): return m.partida != null and m.partida.match_over.is_connected(m._fin_partida))      # recién ahí se puede salir
		ok(m.partida != null and m.partida.partida != null and _aprobada(m._cfg), "AL AZAR desde la portada: %s · %s · %d" % [m._cfg.nombre, m._cfg.modo, m._cfg.n])
		m.partida.match_over.emit({"result": "menu"})
		await _w(5)
		ok(m.menu != null and m.menu._en == "portada" and _igual_a(jugada), "vuelve a la portada, y PARTIDAS RÁPIDAS sigue con lo último que se eligió")
	await _valores_raros()
	for q in ["armeria", "deposito", "tienda", "ranking", "cuenta", "ajustes"]:
		m._abrir(q)
		await _w(4)
		m.ui.get_child(m.ui.get_child_count() - 1).closed.emit()
		await _w(3)
	ok(m.menu != null, "cuartel")
	Profile.reset()
	print("FLUJO: %d fallas" % mal)
	get_tree().quit(mal)
## Las pantallas se prueban con todos los modos y tamaños abiertos, estén o no aprobados hoy (eso cambia con cada medición y lo cuida tools/run_tests.sh fichas).
func _todo_aprobado() -> void:
	var d := "user://datos_flujo/"
	DirAccess.make_dir_recursive_absolute(d)
	var j := {}
	for q in ["modos", "fichas", "mapas"]:
		j[q] = JSON.parse_string(FileAccess.get_file_as_string(OPC.carpeta + q + ".json"))
	for id in j.fichas.mapas:
		var suyos: Dictionary = j.fichas.mapas[id].modos
		if not suyos.has("practica"):                          # hecho para un solo modo (el avión): queda como está
			continue
		var todas: Array = suyos.practica.opciones
		for k in j.modos.orden:
			var q: Dictionary = j.modos.modos[k]
			if not q.has("solo") or id in q.solo:
				suyos[k] = {"estado": "APROBADA", "nota": "", "opciones": todas.map(func(o): return {"tam": o.tam, "variante": o.variante, "n": q.get("cupo", o.n)})}
	for q in j:
		FileAccess.open(d + q + ".json", FileAccess.WRITE).store_string(JSON.stringify(j[q]))
	OPC.carpeta = d

## Reglas que no son un número positivo: reaparición por oleadas (−10) y armas («pistolas»). Se lee siempre el texto de la opción y el valor llega tal cual a la partida.
## Usa una copia de los datos con las dos opciones puestas, estén o no en data/modos.json.
func _valores_raros() -> void:
	var d := "user://datos_prueba/"
	DirAccess.make_dir_recursive_absolute(d)
	for q in ["modos", "fichas", "mapas"]:
		var j = JSON.parse_string(FileAccess.get_file_as_string(datos + q + ".json"))
		if q == "modos":
			var rr: Array = j.modos.duelo.reglas.filter(func(r): return not r.k in ["reaparece", "armas"])
			rr.append({"k": "reaparece", "t": "VOLVER A ENTRAR", "ops": [[3, "3 S"], [5, "5 S"], [-10, "OLEADAS"]], "def": 3})
			rr.append({"k": "armas", "t": "ARMAS", "ops": [["todas", "TODAS"], ["pistolas", "PISTOLAS"], ["escopetas", "ESCOPETAS"]], "def": "todas"})
			j.modos.duelo.reglas = rr
		FileAccess.open(d + q + ".json", FileAccess.WRITE).store_string(JSON.stringify(j))
	OPC.carpeta = d
	m.menu.ops = OPC.new()
	m.menu.ops.cargar()
	m.menu.elegir(0)
	await _w(20)
	await _modo("duelo")
	await _mapa("mer_cocheras")
	if not m.menu.ops.es_recomendada():                # venía con lo de la partida de antes
		await _boton("RECOMENDADO")
	await _opcion("OLEADAS", "VOLVER A ENTRAR")
	await _opcion("PISTOLAS", "ARMAS")
	var c: Dictionary = m.menu.ops.cfg()
	ok(c.reglas.reaparece == -10 and c.reglas.armas is String and c.reglas.armas == "pistolas" and _igual_a(c), "OLEADAS (−10) y PISTOLAS («pistolas») se eligen y se guardan tal cual")
	await _boton("RESUMEN")
	var t := " ".join(m.menu._elegir._cuerpo.find_children("*", "Label", true, false).map(func(x): return x.text))
	ok(m.menu.ops.cambios() == [["VOLVER A ENTRAR", "OLEADAS"], ["ARMAS", "PISTOLAS"]] and "OLEADAS" in t and "PISTOLAS" in t and not "10 S" in t and not "-10" in t, "el resumen dice OLEADAS y PISTOLAS, nunca el número: %s" % t)
	await _tocar(m.menu._elegir._cuerpo.get_node("Jugar").boton)
	await _w(110)
	var g: Dictionary = m.partida.partida.cfg
	ok(m.partida.reglas == c.reglas and g.reaparece == -10 and g.armas is String and g.armas == "pistolas", "y llegan intactos a la partida: reaparece %s, armas «%s»" % [g.reaparece, g.armas])
	m.partida.match_over.emit({"result": "elegir"})
	await _w(5)
	ok(m.menu.ops.c().reglas.reaparece == -10 and m.menu.ops.c().reglas.armas == "pistolas", "y siguen puestos al volver")
	OPC.carpeta = datos
	for q in ["modos", "fichas", "mapas"]:
		DirAccess.remove_absolute(d + q + ".json")
	DirAccess.remove_absolute(d)
	m.menu.ops = OPC.new()
	m.menu.ops.cargar()
	m.menu.portada()
	await _w(5)

## ARMERÍA desde los tres lados: comprarla la deja puesta donde corresponde, con sus piezas a mano; armada se paga todo junto y viene con lo elegido.
## La tarjeta de compra: está, no cobró nada todavía, y se le dice que sí.
func _carta_si() -> void:
	await _w(1)
	var l := get_tree().root.find_children("Tarjeta", "", true, false)
	var cr: int = Profile.credits
	ok(l.size() == 1 and not l[0]._si.disabled, "aparece la tarjeta de compra antes de cobrar")
	if not l.is_empty():
		l[0]._si.pressed.emit()
		ok(Profile.credits < cr, "y COMPRAR cobra")
## Todo desde el arma: comprar cargadores, llenarlos todos y cambiar uno. Lo mismo para la extracción (tests/preparar.gd).
func _cargadores_rapidos(pr) -> void:
	var D = load("res://systems/modes/dotacion.gd")
	var MC = load("res://systems/inventory/mis_cargadores.gd")
	Profile.equip("m4a1")
	await _w(2)
	for l in MC.todos("m4a1", ["vest", "belt"]):
		MC.llevar(l, "alijo")
	var c = pr._banco._carg
	c.agregar()
	await _w(1)
	pr._banco._op.find_child("Tam_a", true, false).find_child("Boton", true, false).pressed.emit()
	await _w(1)
	var t = load("res://systems/ui/comprar_ui.gd")._abierta.get_ref()
	t.find_child("n3", true, false).pressed.emit()
	t._si.pressed.emit()
	await _w(2)
	var a: Array = D.a_mano("m4a1")
	ok(a.size() == 3 and a.all(func(e): return int(e.n) == 40) and MC.todos("m4a1", ["vest", "belt"]).all(func(l): return int(MC.en(l).n) == 0), "comprar 3 ampliados de una vez: van al chaleco y entran llenos gratis")
	var cr: int = Profile.credits
	Profile.ammo.erase("556_tr")
	pr._banco._op.find_child("Bala_tr", true, false).find_child("Boton", true, false).pressed.emit()
	await _w(1)
	load("res://systems/ui/comprar_ui.gd")._abierta.get_ref()._si.pressed.emit()
	await _w(2)
	ok(D.a_mano("m4a1").all(func(e): return str(e.id).contains(":tr") and int(e.n) == 40) and Profile.credits < cr, "COMPRAR Y LLENAR los deja a todos con trazante (%d CR)" % (cr - Profile.credits))
	c.tocar(c._mios()[1])
	await _w(1)
	cr = Profile.credits
	pr._banco._op.find_child("Bala_std", true, false).find_child("Boton", true, false).pressed.emit()
	await _w(1)
	ok(D.a_mano("m4a1").filter(func(e): return str(e.id).contains(":std")).size() == 1 and Profile.credits == cr and int(Profile.ammo.get("556_tr", 0)) >= 40, "tocar uno y poner la estándar: gratis, sólo ése, y la trazante vuelve al alijo")
func _armeria() -> void:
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
		var otra: String = str(Profile.equipped.primary)
		ar._select(q[1])
		await _w(2)
		ok(ar._btn_buy.visible and not ar._btn_buy.disabled and ar._btn_armada.visible and ar._btn_armada.disabled and not ar._btn_equip.visible, "sin comprar: DE FÁBRICA prendido, CON MEJORAS espera que elijas algo")
		var pz := {}
		if q[2]:
			ar._visor.toco.emit("mira")                              # tocar la mira en el arma: abajo, todas las que le van
			await _w(2)
			var hay: Array = ar._piezas.get_children().map(func(c): return str(c.name))
			ok(hay.has("Pieza_Fabrica") and load("res://systems/actor/piezas.gd").para(q[1], "mira").all(func(i): return hay.has("Pieza_" + i)) and not ar._balas.visible, "tocar la mira muestra la de fábrica y las %d que le van" % (hay.size() - 1))
			for i in ["mira_abierta", "mira_punto"]:                    # se prueba una y se cambia por otra: queda la última
				ar._piezas.get_node("Pieza_" + i).pressed.emit()
				await _w(1)
			var niv: int = T.nivel_pide("pz_silenciador")
			ar.ver_lugar("boca")
			await _w(1)
			ar._piezas.get_node("Pieza_silenciador").pressed.emit()
			await _w(1)
			ok(ar._ver().get("boca") == "silenciador" and ar._visor.piezas.get("boca") == "silenciador" and ar._btn_armada.disabled == (Progression.level() < niv), "una de nivel %d se ve puesta pero no se vende antes" % niv)
			ar._piezas.get_node("Pieza_Fabrica").pressed.emit()
			await _w(1)
			ar.ver_lugar("abajo")
			await _w(1)
			ar._piezas.get_node("Pieza_grip_v").pressed.emit()
			await _w(2)
			pz = ar._carro.duplicate()
			ok(not Profile.owned.has(q[1]) and Profile.credits == 30000 and pz.values() == ["mira_punto", "grip_v"], "%s: armar %s no cobra nada todavía: %s" % [q[0], q[1], pz.values()])
			var v: int = T.precio_asi(q[1], pz)
			ok(ar._btn_armada.text.contains(Armory._fmt(v)) and not ar._btn_armada.disabled, "CON MEJORAS dice %d" % v)
			ar._btn_armada.pressed.emit()
			await _carta_si()
			await _w(3)
			ok(Profile.credits == 30000 - v and v > Profile.weapon_price(q[1]), "y cobra lo que dice")
		else:
			ar._btn_buy.pressed.emit()
			await _carta_si()
			await _w(3)
			ok(Profile.credits == 30000 - Profile.weapon_price(q[1]), "%s: comprar de fábrica cobra el arma" % q[0])
		ok(Profile.owned.has(q[1]) and T.piezas(q[1]) == pz and ar._carro.is_empty(), "es tuya con %s" % [T.piezas(q[1]).values()])
		ok(not ar._btn_buy.visible and not ar._btn_armada.visible and ar._btn_equip.visible and not ar._btn_piezas.visible, "y ya no se vende: queda EQUIPAR")
		ok(str(Profile.equipped.primary) == q[1], "y queda puesta para los dos modos (antes, %s)" % otra)
		ar._set_class("mias")                                          # una tuya: se elige otra mira, se paga sólo la mira
		ar._select(q[1])
		ar.ver_lugar("mira")
		await _w(1)
		var c1: int = Profile.credits
		ar._piezas.get_node("Pieza_mira_holo").pressed.emit()
		await _w(1)
		ok(ar.cls == "mias" and Profile.credits == c1 and ar._btn_piezas.visible and ar._visor.piezas.get("mira") == "mira_holo" and T.piezas(q[1]).get("mira", "") != "mira_holo", "en una tuya, tocarla la muestra puesta y no cobra")
		ar._btn_piezas.pressed.emit()
		await _carta_si()
		await _w(2)
		ok(Profile.credits == c1 - T.precio("pz_mira_holo") and T.piezas(q[1]).mira == "mira_holo" and not ar._btn_piezas.visible, "COMPRAR MEJORAS cobra la mira y la pone")
		ar._piezas.get_node("Pieza_Fabrica").pressed.emit()
		await _w(1)
		ok(not T.piezas(q[1]).has("mira") and "mira_holo" in T.propias(q[1]), "DE FÁBRICA la saca y queda guardada con el arma")
		ar._piezas.get_node("Pieza_mira_holo").pressed.emit()
		await _w(1)
		ok(T.piezas(q[1]).get("mira", "") == "mira_holo" and Profile.credits == c1 - T.precio("pz_mira_holo"), "y se vuelve a poner gratis")
		var po = load("res://systems/ui/por_la_mira.gd")
		if po.se_puede():
			var pm = po.abrir(get_tree(), q[1], ar._ver())
			await _w(4)
			ok(not ar.visible and is_instance_valid(pm) and pm._br.jugador == pm._yo, "POR LA MIRA se abre encima")
			pm.queue_free()
			await _w(2)
			ok(ar.visible, "y al cerrarla vuelve la armería")
		ar.closed.emit()
		await _w(3)
		ok(m.menu != null and m.menu._en == q[0], "y a " + q[0])
	Profile.credits = 100
	ok(not T.comprar_asi("hk416" if Firearm.all_stats().has("hk416") else "smg_3", {}) and Profile.credits == 100, "sin plata no se compra")
	Profile.reset()
	m.menu.elegir()
	await _w(2)

# ------------------------------------------------------------------------------------------------ PARTIDAS RÁPIDAS, tocando la pantalla

## Un toque en el medio de ese control, como lo haría el dedo (si está más abajo, primero se desplaza la lista).
func _tocar(c: Control) -> void:
	var p := c.get_parent()
	while p != null and not p is ScrollContainer:
		p = p.get_parent()
	if p != null:
		p.ensure_control_visible(c)
		await _w(2)
	var o := c.get_global_rect().get_center()
	for q in [0, 1, 2]:
		var ev: InputEventMouse = InputEventMouseMotion.new() if q == 0 else InputEventMouseButton.new()
		ev.position = o
		ev.global_position = o
		if q > 0:
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = q == 1
		get_viewport().push_input(ev, true)
		await _w(1)
	await _w(14)                                     # que termine de entrar la pantalla siguiente

func _de(n: Node, que: Callable) -> Array:
	return n.find_children("*", "BaseButton", true, false).filter(func(b): return b.is_visible_in_tree() and not b.is_queued_for_deletion() and que.call(b))

func _modo(q: String) -> void:
	await _tocar(_de(m.menu._elegir._cuerpo, func(b): return b.get("m") == q)[0])

func _mapa(q: String) -> void:
	await _tocar(_de(m.menu._elegir._cuerpo, func(b): return b.get("id") == q)[0])

func _boton(t: String) -> void:
	await _tocar(_de(m.menu._elegir, func(b): return b is Button and b.text.strip_edges() == t)[0])

func _paso(i: int) -> void:
	await _tocar(m.menu._elegir._pasos[i])

## La fila de esa regla (la de JUGADORES si no se dice).
func _fila(t: String) -> Node:
	for h in m.menu._elegir._filas.get_children():
		if h is HBoxContainer and not h.is_queued_for_deletion() and h.get_child(0).get_child(0).text == t:
			return h
	return null

func _opcion(texto: String, fila := "JUGADORES") -> void:
	await _tocar(_de(_fila(fila), func(b): return b.text == texto)[0])

func _aprobada(c: Dictionary) -> bool:
	var f: Dictionary = m.menu.ops.fichas if m.menu else OPC.new().fichas
	var q: Dictionary = f.get(c.mapa, {}).get("modos", {}).get(c.modo, {})
	return q.get("estado") == "APROBADA" and q.opciones.any(func(o): return str(o.tam) == c.tam and str(o.variante) == c.variante and o.n.any(func(x): return int(x) == c.n))

func _rapidas() -> void:
	var o = m.menu.ops
	var an = m.menu.get_node_or_null("Anuncio")                 # la tarjeta del día tapa la portada hasta que se cierra
	if an != null:
		an.cerrar()
		await _w(20)
	await _tocar(_de(m.menu._pag, func(b): return b.get("tit") == "PARTIDAS RÁPIDAS")[0])
	var e = m.menu._elegir
	var mu: Array = _de(e._cuerpo, func(b): return b.get("q") is Dictionary and b.q.has("mapas"))
	ok(m.menu._en == "elegir" and e.etapa == -1 and mu.map(func(b): return b.q.id) == ["operaciones", "meridiano"], "PARTIDAS RÁPIDAS empieza por OPERACIONES o MERIDIANO")
	await _tocar(mu[0])
	ok(e.etapa == 0 and o.lista_modos() == ["toma", "conflicto", "duelo", "vagones"], "OPERACIONES → sus modos %s" % [o.lista_modos()])
	await _modo("toma")
	ok(e.etapa == 1 and o.lista_mapas("toma") == ["avion", "tren_carga"] and o.lista_mapas("conflicto") == ["tren_carga"], "TOMA → el avión y el tren de carga; CONFLICTO, sólo el tren")
	await _tocar(e.get_node("Atras"))
	await _tocar(e.get_node("Atras"))
	ok(e.etapa == -1, "ATRÁS → otra vez los mundos")
	await _tocar(_de(e._cuerpo, func(b): return b.get("q") is Dictionary and b.q.has("mapas"))[1])
	ok(e.etapa == 0 and not "toma" in o.lista_modos(), "MERIDIANO → sus modos")
	var l: Array = o.lista_modos()
	var vistos: Array = _de(e._cuerpo, func(b): return b.get("m") != null).map(func(b): return b.m)
	vistos.sort()
	var pide := l.duplicate()
	pide.sort()
	ok(vistos == pide and not "incursion" in vistos and l.size() >= 9, "están los %d modos con algún mapa aprobado: %s" % [l.size(), l])
	var ic: Array = l.map(func(q): return str(o.def(q).get("icono", "")))
	ok(ic.all(func(q): return q != "" and (K.icono(q) != null or K.LAM.has(q)) and ic.count(q) == 1), "cada modo con su icono, sin repetir: %s" % [ic])
	await _paso(2)
	ok(e.etapa == 0, "un paso que todavía no se hizo no se puede tocar")
	# un modo que se queda sin mapas aprobados desaparece
	var f0: Dictionary = o.fichas
	o.fichas = f0.duplicate(true)
	for id in o.fichas:
		if o.fichas[id].modos.has("bomba"):
			o.fichas[id].modos.bomba.estado = "CONDICIONAL"
	e.ir(0)
	await _w(3)
	ok(_de(e._cuerpo, func(b): return b.get("m") == "bomba").is_empty() and _de(e._cuerpo, func(b): return b.get("m") != null).size() == l.size() - 1, "BOMBA sin ningún mapa APROBADO no se muestra (los otros %d sí)" % (l.size() - 1))
	o.fichas = f0
	e.ir(0)
	await _w(3)
	for q in l:
		await _modo(q)
		var mapas: Array = _de(e._cuerpo, func(b): return b.get("id") != null).map(func(b): return b.id)
		ok(e.etapa == 1 and o.modo == q and mapas == o.lista_mapas(q) and mapas.all(func(id): return o.ficha(id).modos[q].estado == "APROBADA"), "%s → MAPA: sólo los aprobados %s" % [q, mapas])
		for id in [mapas[0], mapas[-1]]:
			await _mapa(id)
			var c: Dictionary = o.c()
			var botones: int = _de(_fila("JUGADORES"), func(_b): return true).size()
			var pide_b: int = 0 if o.cantidades().size() == 1 or o.gente_fija(q) != "" else o.cantidades().size()
			var filas: bool = o.reglas_de(q).all(func(r): return _fila(str(r.t)) != null and _de(_fila(str(r.t)), func(_b): return true).size() == (r.ops.size() if r.ops.size() > 1 else 0))
			ok(e.etapa == 2 and c.mapa == id and o.es_recomendada() and _aprobada(o.cfg()) and botones == pide_b and filas, "%s · %s → REGLAS: %s, %d reglas, todo en lo recomendado" % [q, id, o.gente(q, c.n), o.reglas_de(q).size()])
			for r in o.reglas_de(q):                       # se toca la última opción de cada regla
				if r.ops.size() > 1:
					await _opcion(str(r.ops[-1][1]), str(r.t))
			ok(o.reglas_de(q).all(func(r): return OPC.igual(o.c().reglas[str(r.k)], r.ops[-1][0])), "   las opciones que se tocan quedan: %s" % [o.cambios()])
			if not o.es_recomendada():
				await _boton("RECOMENDADO")
			ok(o.es_recomendada() and not e._recomendado.visible, "   RECOMENDADO vuelve atrás")
			await _boton("RESUMEN")
			ok(e.etapa == 3 and e._cuerpo.has_node("Jugar") and e._cuerpo.has_node("MiEquipo"), "   RESUMEN: %s" % o.cfg().resumen)
			await _paso(1)
		await _paso(0)
	# tamaño
	var con: Array = l.filter(func(q): return o.lista_mapas(q).any(func(id): return o.mapa(id).has("tamanos") and o.opciones(q, id).size() > 1 and o.opciones(q, id)[0].n.back() > o.opciones(q, id)[-1].n.back()))
	if not con.is_empty():
		var id: String = o.lista_mapas(con[0]).filter(func(x): return o.mapa(x).has("tamanos") and o.opciones(con[0], x).size() > 1)[0]
		await _modo(con[0])
		await _mapa(id)
		var tope: int = o.cantidades().back()
		await _opcion(o.gente(con[0], tope))
		await _opcion("CHICO", "TAMAÑO")
		ok(o.c().tam == "chico" and o.c().n == o.cantidades().back() and o.c().n < tope and e._nota != "", "CHICO: de %d a %d por equipo, y avisa «%s»" % [tope, o.c().n, e._nota])
		await _opcion("COMPLETO", "TAMAÑO")
		ok(o.c().tam == "" and e._nota == "", "y vuelta a COMPLETO")
		await _paso(0)
	if "vagones" in l:
		await _modo("vagones")
		await _mapa("mer_expreso")
		ok(o.cfg().mapa == "mer_expreso" and _aprobada(o.cfg()), "los vagones se juegan en el túnel de MERIDIANO")
		await _paso(0)
	# se acuerda de lo último de cada modo, y ATRÁS desanda los pasos
	await _modo("duelo")
	await _mapa("mer_cocheras")
	await _opcion("3 VS 3")
	var rg: Dictionary = o.reglas_de("duelo")[0]
	await _opcion(str(rg.ops[-1][1]), str(rg.t))
	var puesto: Dictionary = o.cfg()
	await _paso(0)
	await _modo("bomba")
	await _paso(0)
	await _modo("duelo")
	await _paso(3)
	ok(o.c().mapa == "mer_cocheras" and o.c().n == 3 and _igual_a(puesto), "DUELO se acuerda de LAS COCHERAS y 3 VS 3 después de mirar otro modo")
	var otro = OPC.new()
	otro.cargar()
	ok(otro.modo == "duelo" and otro.cfg() == o.cfg(), "y queda guardado")
	for i in [2, 1, 0]:
		m.menu.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _w(14)
		ok(m.menu._en == "elegir" and e.etapa == i and _igual_a(puesto), "ATRÁS del teléfono → %s, sin perder lo elegido" % e.PASOS[i])
	await _paso(3)
	for i in [2, 1, 0]:
		await _tocar(e.get_node("Atras"))
		ok(m.menu._en == "elegir" and e.etapa == i and _igual_a(puesto), "ATRÁS de la pantalla → %s, sin perder lo elegido" % e.PASOS[i])
	await _tocar(e.get_node("Atras"))
	ok(e.etapa == -1, "ATRÁS desde el modo → los mundos")
	await _tocar(e.get_node("Atras"))
	ok(m.menu._en == "portada", "ATRÁS desde ahí → portada")
	# al azar: siempre aprobado y bajado
	var salen := {}
	var bien := true
	for i in 300:
		var c: Dictionary = o.al_azar()
		bien = bien and _aprobada(c) and c.modo != "practica" and m.paquetes.estado(c.mapa) in ["listo", "nuevo"] and o.modo == "duelo"
		salen[c.modo] = int(salen.get(c.modo, 0)) + 1
	ok(bien and o.cfg() == otro.cfg() and salen.has("toma") and salen.has("conflicto") and salen.size() == l.filter(func(q): return q != "practica").size() + 2, "AL AZAR 300 veces: todo aprobado y bajado, sin tocar lo guardado %s" % salen)
	await _descarga()
	await _sin_foto()
	await _sin_datos()
	for w in [1600, 1280]:
		_pantalla(w)
		m.menu.elegir(0)
		await _w(20)
		await _medidas()
	_pantalla(1600)
	m.menu.elegir(0)
	await _w(20)

## Un mapa que falta: el botón dice cuánto pesa, lo baja, muestra el avance, se puede frenar y al terminar dice JUGAR.
class Bajador extends Node:
	signal sueltos_cambio
	func pedir_sueltos() -> void: pass
	signal cambio(id: String)
	signal listo(id: String)
	var actual := ""
	var error := {}
	var esta := false
	var instalando := -1.0
	const DE := preload("res://systems/core/paquetes.gd")      # todas las arenas vienen con MERIDIANO: falta una = faltan todas
	func estado(id: String) -> String: return "listo" if esta else ("bajando" if actual == DE.de(id) else ("error" if error.has(DE.de(id)) else "falta"))
	func mb(_id: String) -> float: return 118.4
	func avance() -> float: return 0.43
	func bajar(id: String) -> void:
		actual = DE.de(id)
		error = {}
		cambio.emit(actual)
	func cancelar(id: String) -> void:
		actual = ""
		cambio.emit(DE.de(id))
func _descarga() -> void:
	var b := Bajador.new()
	add_child(b)
	var de_verdad = m.menu.paquetes
	m.menu.paquetes = b
	m.menu.elegir(0)
	await _w(20)
	await _modo("duelo")
	# también se baja desde la tarjeta del mapa, sin salir de los mapas
	var tj = _de(m.menu._elegir._cuerpo, func(x): return x.get("id") == "mer_terraza")[0]
	var tt := [tj.bajar.text.strip_edges()]
	ok(_de(m.menu._elegir._cuerpo, func(x): return x.get("bajar") != null and x.bajar.visible).size() == m.menu.ops.lista_mapas("duelo").size() and tj.bajar.size.y >= 48.0 and Rect2(Vector2.ZERO, tj.size).encloses(tj.bajar.get_rect()), "en MAPA, sólo el que falta tiene el botón de bajar, de %d × %d" % [tj.bajar.size.x, tj.bajar.size.y])
	await _tocar(tj.bajar)
	tt.append(tj.bajar.text.strip_edges())
	ok(m.menu._elegir.etapa == 1 and b.actual == "nightfall", "se baja ahí mismo, sin salir de los mapas")
	b.instalando = 0.2
	b.cambio.emit("nightfall")
	tt.append(tj.bajar.text.strip_edges())
	b.instalando = -1.0
	await _tocar(tj.bajar)
	tt.append(tj.bajar.text.strip_edges())
	b.error = {"nightfall": "La descarga se cortó"}
	b.cambio.emit("nightfall")
	tt.append(tj.bajar.text.strip_edges())
	b.error = {}
	b.esta = true
	b.cambio.emit("nightfall")
	ok(tt == ["BAJAR · 118 MB", "BAJANDO 43 %", "INSTALANDO 43 %", "BAJAR · 118 MB", "SEGUIR · 118 MB"] and not tj.bajar.visible, "y dice por dónde va: %s; al terminar, el botón se va" % [tt])
	b.esta = false
	b.cambio.emit("nightfall")
	await _mapa("mer_terraza")
	await _opcion("2 VS 2")
	var rg: Dictionary = m.menu.ops.reglas_de("duelo")[0]
	await _opcion(str(rg.ops[-1][1]), str(rg.t))
	var puesto: Dictionary = m.menu.ops.cfg()
	var e = m.menu._elegir
	var j = e._cuerpo.get_node("Jugar")
	var t := [j.boton.text]
	await _tocar(j.boton)
	t.append(j.boton.text)
	await _tocar(j.boton)
	t.append(j.boton.text)
	b.error = {"nightfall": "La descarga se cortó"}
	b.cambio.emit("nightfall")
	t.append(j.boton.text + " / " + j._error.text)
	b.esta = true
	b.cambio.emit("nightfall")
	t.append(j.boton.text)
	t = t.map(func(x): return str(x).strip_edges())
	ok(t == ["BAJAR MAPA · 118 MB", "BAJANDO 43 %", "BAJAR MAPA · 118 MB", "SEGUIR BAJANDO · 118 MB / La descarga se cortó", "JUGAR"], "un mapa que falta se elige igual y se baja ahí mismo: %s" % [t])
	ok(_igual_a(puesto) and puesto.n == 2 and puesto.mapa == "mer_terraza", "y al terminar sigue lo elegido: %s" % puesto.resumen)
	b.esta = false
	b.error = {}
	m.menu.equipo()
	await _w(5)
	m.menu._pag.get_child(0).listo.emit()
	await _w(20)
	ok(m.menu._en == "elegir" and b.actual == "nightfall", "MI EQUIPO › BAJAR EL MAPA: vuelve y lo baja")
	m.menu.paquetes = de_verdad
	m.menu.portada()
	await _w(5)
	b.queue_free()

## Medidas y distancias: con el dato se ven; sin él (falta, en cero o cualquier cosa) no aparecen, y nada se rompe al dibujar.
func _sin_datos() -> void:
	var o = m.menu.ops
	var fichas0: Dictionary = o.fichas
	o.fichas = fichas0.duplicate(true)
	var f: Dictionary = o.fichas.mer_terraza
	f.medidas = [80.4, 40, 12]
	f.distancias = {"corta": 0.3, "media": 0.6, "larga": 1.4}
	m.menu.elegir(0)
	await _w(20)
	await _modo("duelo")
	var t = _de(m.menu._elegir._cuerpo, func(b): return b.get("id") == "mer_terraza")[0]
	var mp: Dictionary = o.mapa("mer_terraza")
	ok(t._medidas(mp, f).begins_with("80 × 40 m · 12 m de alto") and t._distancias(f) == [["CERCA", 0.3], ["MEDIA", 0.6], ["LEJOS", 1.0]], "con el dato: «%s» y %s" % [t._medidas(mp, f), t._distancias(f)])
	var bien := true
	for q in [{}, {"medidas": [0, 0, 0], "distancias": {"corta": 0, "media": 0, "larga": 0}}, {"medidas": null, "distancias": null, "rasgos": null}, {"medidas": "grande", "distancias": [1, 2], "rasgos": 3}, {"medidas": [80], "distancias": {"corta": "mucha"}}]:
		for k in ["medidas", "distancias", "rasgos"]:
			f.erase(k)
		f.merge(q, true)
		t.queue_redraw()
		await _w(2)
		bien = bien and not " m" in t._medidas(mp, f).replace(" ambientes", "").replace(" pisos", "") and t._distancias(f).is_empty() and t._medidas({}, f) == ""
	ok(bien, "sin el dato no hay medidas ni barras (queda «%s»)" % t._medidas(mp, f))
	o.fichas = fichas0

## Un mapa sin portada: se ve el color de su tema y un icono; cuando la foto llega con el paquete, aparece sola.
func _sin_foto() -> void:
	var o = m.menu.ops
	var mapas0: Dictionary = o.mapas
	var fichas0: Dictionary = o.fichas
	o.mapas = mapas0.duplicate(true)
	o.fichas = fichas0.duplicate(true)
	var q: Dictionary = o.mapas if o.mapas.has("mer_estacion") else o.mapas.mapas
	q.sin_foto = q.mer_estacion.duplicate(true)
	q.sin_foto.erase("fotos")
	o.fichas.sin_foto = o.fichas.mer_estacion.duplicate(true)
	if o.mapas.has("orden"):
		o.mapas.orden.append("sin_foto")
	m.menu.elegir(0)
	await _w(20)
	await _modo("duelo")
	var e = m.menu._elegir
	var t: Array = _de(e._cuerpo, func(b): return b.get("id") == "sin_foto")
	ok(t.size() == 1 and t[0].tapa == null and e.color_de("sin_foto").v > 0.2, "un mapa sin portada: color del tema %s" % e.color_de("sin_foto").to_html(false))
	if t.size() == 1:
		m.menu._tex["sin_foto_portada"] = m.menu.foto("mer_estacion", "portada")
		t[0]._cambio("sin_foto")
		await _w(5)
		ok(t[0].tapa != null, "y toma la portada sola cuando el paquete la trae")
		m.menu._tex.erase("sin_foto_portada")
		await _mapa("sin_foto")
		await _boton("RESUMEN")
		ok(e.etapa == 3 and m.menu._fondo.fotos.is_empty() and o.cfg().fotos == ["portada"], "el resumen sin foto no se rompe")
	o.mapas = mapas0
	o.fichas = fichas0
	o.cargar()

## Lo que se toca: ≥ 48 de alto y ≥ 8 entre uno y otro, en las cuatro etapas de todos los modos. Y ninguna letra de menos de 16.
func _medidas() -> void:
	var o = m.menu.ops
	var e = m.menu._elegir
	var alto := INF
	var ancho := INF
	var aire := INF
	var letra := 99
	var peor := ""
	var n := 0
	for md in o.lista_modos():
		for et in 4:
			if et == 1:
				e.elegir_modo(md)
			elif et == 2:
				e.elegir_mapa(o.lista_mapas(md)[0])
			else:
				e.ir(et)
			await _w(16)
			var r := []
			for b in _de(e, func(_b): return true):
				var q: Rect2 = b.get_global_rect()
				alto = minf(alto, q.size.y)
				ancho = minf(ancho, q.size.x)
				var p: Node = b.get_parent()                       # de lo que se desplaza cuenta sólo lo que se ve
				while p != null and not p is ScrollContainer:
					p = p.get_parent()
				if p != null:
					q = q.intersection(p.get_global_rect())
				if q.has_area():
					r.append([q, b])
			n += r.size()
			for i in r.size():
				for k in range(i + 1, r.size()):
					var a: Rect2 = r[i][0]
					if r[i][1].is_ancestor_of(r[k][1]) or r[k][1].is_ancestor_of(r[i][1]):
						continue                                    # el botón de bajar va adentro de la tarjeta de su mapa
					var c: Rect2 = r[k][0]
					var d := maxf(maxf(a.position.x, c.position.x) - minf(a.end.x, c.end.x), maxf(a.position.y, c.position.y) - minf(a.end.y, c.end.y))
					if d < aire:
						aire = d
						peor = "%s, etapa %d: %s y %s" % [md, et, a, c]
			for t in e.find_children("*", "Control", true, false):
				if (t is Label or t is Button) and t.is_visible_in_tree() and str(t.text).strip_edges() != "":
					letra = mini(letra, t.get_theme_font_size("font_size"))
	ok(alto >= 47.9 and ancho >= 47.9, "%s: lo que se toca mide ≥ 48 (el más bajo %.0f, el más angosto %.0f; %d botones)" % [get_viewport().get_visible_rect().size, alto, ancho, n])
	ok(aire >= 7.9, "%s: entre dos botones hay ≥ 8 (lo menos %.0f · %s)" % [get_viewport().get_visible_rect().size, aire, peor])
	ok(letra >= 16 and e.LEE >= 18 and e.DICE >= 16, "%s: ninguna letra de menos de 16 (la más chica %d)" % [get_viewport().get_visible_rect().size, letra])

## Guardados de la versión anterior y cosas que ya no existen: nunca rompe y siempre queda algo aprobado.
func _guardados() -> void:
	var r: String = OPC.GUARDADO
	for q in [["de la versión anterior", {"jugar": {"rap": "represa", "mapa": "represa", "modo": "conquista", "n": 3, "tam": "chico", "vagones": 7, "contrato": 2}}, "conquista", "", 0],
			["anterior, del tren", {"jugar": {"rap": "tren", "mapa": "tren", "modo": "vagones", "n": 6, "tam": "", "vagones": 11, "contrato": -1}}, "vagones", "mer_expreso", 5],
			["anterior, parado en la extracción", {"jugar": {"rap": "hospital", "mapa": "nightfall", "modo": "duelo", "n": 4, "tam": "", "vagones": 7, "contrato": 0}}, "duelo", "", 0],
			["un modo que no existe", {"rapidas": {"modo": "zombis", "por_modo": {"zombis": {"mapa": "represa", "n": 4}, "duelo": {"mapa": "hacienda", "n": 40, "tam": "enorme", "variante": 7, "reglas": {"meta": 9999, "nada": 1}}}}}, "", "", 0],
			["un mapa que no existe", {"rapidas": {"modo": "duelo", "por_modo": {"duelo": {"mapa": "hacienda", "n": 40, "tam": "enorme", "variante": 7, "reglas": {"meta": 9999, "nada": 1}}}}}, "duelo", "", 0],
			["una cantidad que no está aprobada", {"rapidas": {"modo": "duelo", "por_modo": {"duelo": {"mapa": "mer_cocheras", "n": 6, "tam": "", "variante": "", "reglas": {}}}}}, "duelo", "mer_cocheras", -1],
			["cualquier cosa", {"rapidas": {"modo": 7, "por_modo": [1, 2]}, "jugar": {"contrato": "x", "n": []}}, "", "", 0],
			["cualquier cosa por dentro", {"rapidas": {"modo": "duelo", "por_modo": {"duelo": {"mapa": 3, "n": "cuatro", "tam": null, "variante": [], "reglas": "no"}, "bomba": 5}}}, "duelo", "", 0],
			["vacío", {}, "", "", 0]]:
		var f := ConfigFile.new()
		for s in q[1]:
			for k in q[1][s]:
				f.set_value(s, k, q[1][s][k])
		f.save(r)
		var o = OPC.new()
		o.cargar()
		var bien: bool = o.modo == q[2]
		for md in o.por_modo:
			o.modo = md
			bien = bien and _aprobada(o.cfg()) and o.reglas_de(md).all(func(x): return o.cfg().reglas.has(str(x.k)))
		o.modo = q[2]
		if q[3] != "":
			bien = bien and o.c().mapa == q[3] and (o.c().n == q[4] or (q[4] < 0 and o.c().n == o.cantidades().back()))
		var mn = load("res://systems/ui/menu_principal.gd").new()          # y el menú abre igual
		add_child(mn)
		mn.elegir(3)
		mn.torre()
		mn.queue_free()
		ok(bien, "guardado %s → %s" % [q[0], [o.modo, o.c()]])
	DirAccess.remove_absolute(r)                       # y de acá en más, como un juego recién instalado
	m.menu.ops.cargar()

## La pantalla del teléfono (1600×720 lógicos) o la más angosta (1280×720), sin ventana.
func _pantalla(w: int) -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	get_window().content_scale_size = Vector2i(w, 720)

## Lo elegido en PARTIDAS RÁPIDAS es eso mismo, en la memoria y en lo guardado.
func _igual_a(c: Dictionary) -> bool:
	var g = OPC.new()
	g.cargar()
	return m.menu.ops.cfg() == c and g.cfg() == c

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
