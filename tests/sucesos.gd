extends Node
## SUCESOS y DÍA de Nightfall (números): los diez días son válidos, lo que venga del servidor queda dentro de límites, y cada suceso hace lo suyo.
const GameS := preload("res://systems/core/c90_game.gd")
const DIA := preload("res://systems/modes/dia.gd")
var mal := 0
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1
func _ready() -> void:
	seed(5)
	DirAccess.remove_absolute(DIA.RUTA)
	preload("res://tests/alijo.gd").perfil()
	var ids := {}
	for m in JSON.parse_string(FileAccess.get_file_as_string("res://data/torre.json")).muebles.values():
		for e in m.l:
			ids[e[0]] = true
	ok(DIA.DIAS.all(func(d): return d.get("peso", {}).keys().all(func(k): return ids.has(k) or k == "MUNP")), "lo que abunda cada día existe en los muebles")
	ok(DIA.PEDIDOS.all(func(q): return Inventory.defs().has(q[0]) and int(Inventory.def(q[0]).get("value", 0)) > 0), "los pedidos existen y valen")
	var raro: Dictionary = DIA._del_servidor({"id": "oro", "mult": 99, "valijas": 500, "peso": {"cash": 1000, "x": "y"}, "pedido": ["nada", 3, 9], "n": "HOLA"}, {"id": "cobro", "pedido": ["reloj", 1, 2.0]})
	ok(raro.mult == 1.5 and raro.valijas == 6.0 and raro.peso.cash == 4.0 and raro.pedido[0] == "reloj" and raro.n == "HOLA" and raro.id == "oro", "lo raro del servidor queda en límites")
	print("  hoy: ", DIA.hoy().n, " · ", DIA.texto_pedido())
	var p: Array = DIA.hoy().pedido
	var e: Array = DIA.entregar([[p[0], 50, 0]])
	ok(int(e[0]) == int(p[1]) and int(e[1]) == int(p[1]) * DIA.extra(p[0]) and DIA.faltan() == 0, "el pedido se paga una vez (+$ %d)" % e[1])
	ok(int(DIA.entregar([[p[0], 5, 0]])[0]) == 0, "no se paga dos veces")
	var g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "8:4"
	g.modo = "incursion"
	g.modo_n = 1
	add_child(g)
	var m = g.partida
	m.sin_premio = true
	g.controller.set_physics_process(false)
	for b in m.gente:
		b.a.max_health = 1e6
		b.a.health = 1e6
	for i in 30: await get_tree().physics_frame
	var su = m.sucesos
	ok(su != null and su.agenda.size() >= 2, "hay agenda: " + ", ".join(su.agenda.map(func(q): return "%d s %s" % [q[0], q[1]])))
	var avisos := []
	m.aviso.connect(func(t: String, _c): avisos.append(t))
	su.agenda.clear()
	su.valija()
	var c: Dictionary = su.valijas[0]
	ok(c.nodo.get_child_count() == 1 and c.items.size() >= 2 and not c.hecho, "valija en %s: %s" % [c.donde, c.items])
	ok(m.torre.ambiente(m.botin.frente(c))[1] >= 0 and not m.nav.camino(m.yo.pos(), m.botin.frente(c)).is_empty(), "se llega caminando")
	var van: int = m.gente.filter(func(b): return b != m.yo and b.has_meta("valija")).size()
	print("  la quieren %d de %d" % [van, m.gente.size() - 1])
	# el jugador la abre
	m.yo.a.global_position = m.botin.frente(c)
	m.torre.set_focus(m.yo.a.global_position)
	m.torre.enfocar(c.inst.piso, true)
	for i in 10: await get_tree().physics_frame
	var fw: Vector3 = c.p - m.yo.a.global_position
	fw = Vector3(fw.x, 0, fw.z).normalized() if Vector2(fw.x, fw.z).length() > 0.05 else Vector3.FORWARD
	ok(m.botin.a_mano(m.yo.a.global_position, fw) == c, "queda a mano")
	var gana := 0                                               # al lado de un mueble, primero lo que está tirado
	var hay := 0
	for mu in m.torre.inst_en(m.yo.pos()).botines.slice(0, 12):
		if mu.hecho:
			continue
		var fr: Vector3 = m.botin.frente(mu)
		var hacia: Vector3 = ((mu.p - fr) * Vector3(1, 0, 1)).normalized()
		if m.botin.a_mano(fr, hacia) != mu:
			continue
		var v: Dictionary = m.botin.cuerpo(fr + hacia.rotated(Vector3.UP, 0.7) * 0.5, "", [["cash", 1]])
		v.t = "entrega"
		v.d = [0.5, 0.4, 0.4]
		hay += 1
		gana += int(m.botin.a_mano(fr, hacia) == v)
		m.botin.sueltos.erase(v)
	ok(hay > 0 and gana == hay, "la valija le gana al mueble de al lado (%d de %d)" % [gana, hay])
	var antes: int = m.valor_llevado()
	m.revisar(c)
	for i in 360: await get_tree().physics_frame
	ok(c.hecho, "se abre")
	m.tomar_todo(c)
	ok(m.valor_llevado() > antes, "lo que había pasa a la mochila ($ %d)" % m.valor_llevado())
	# ascensor fuera de servicio
	var asc = m.torre.ascensores[0]
	asc.clausurar(3.0)
	var k0: int = asc.piso
	asc.pedir(clampi(k0 + 3, 0, 8), m.yo.a)
	for i in 60: await get_tree().physics_frame
	ok(asc.piso == k0 and asc.cola.is_empty() and avisos.has("EL ASCENSOR NO ANDA: POR LA ESCALERA"), "ascensor clausurado: no se mueve y avisa")
	for i in 200: await get_tree().physics_frame
	asc.pedir(clampi(k0 + 3, 0, 8), m.yo.a)
	for i in 60: await get_tree().physics_frame
	ok(asc.estado == "viaja", "después vuelve a andar")
	# alarma
	su.alarma(m.yo.pos() + Vector3(4, 0, 0), 2.0, null)
	await get_tree().process_frame
	ok(su.alarmas.size() == 1, "alarma sonando")
	for i in 150: await get_tree().physics_frame
	ok(su.alarmas.is_empty(), "y se apaga")
	# la voz se corre
	m.yo.a.inventory.add("oro_lingote", 6)
	su._soplo = 0.0
	m.yo.a.posture = "stand"
	var fueron := 0
	for i in 40:
		su._soplo = 0.0
		for b in m.gente:
			if b != m.yo:
				b._viaje = {}
				b._huye_t = 0.0
				b.ve = false
		su._la_voz(0.1)
	fueron = m.gente.filter(func(b): return b != m.yo and b.plan.get("t", "") == "ver").size()
	ok(su.riesgo >= 1 and avisos.any(func(t): return "VOZ" in t or "SABEN" in t or "PREMIO" in t), "riesgo %d con $ %d encima; van %d" % [su.riesgo, m.valor_llevado(), fueron])
	print("SUCESOS %d fallas" % mal)
	DirAccess.remove_absolute(DIA.RUTA)
	get_tree().quit()
