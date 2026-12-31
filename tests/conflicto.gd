extends Node
## CONFLICTO (systems/modes/reglas/conflicto.gd) en el tren de 10 vagones, con las reglas de verdad: el frente, dónde se vuelve, levantar caídos, pedir médico y balas, y cómo termina.
##   godot --headless --path . tests/conflicto.tscn [-- <carpeta para las fotos>]
const GameS := preload("res://systems/core/c90_game.gd")
var fallas := 0
var g
var p
var r
var fin := {}
var dicho := ""

func ok(b: bool, t: String) -> void:
	print(("ok      " if b else "FALLA   "), t)
	fallas += int(not b)

func _armar() -> void:
	if g != null:
		g.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	fin = {}
	g = GameS.new()
	g.map_script = preload("res://systems/map/cual.gd").de("tren_carga")
	g.map_estilo = "mapa"
	g.map_id = "tren_carga"
	g.map_variante = "_10"
	g.modo = "conflicto"
	g.modo_n = 6
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	r = p.regla
	p.sin_premio = true
	p.set_process(false)
	p.set_physics_process(false)
	g.controller.set_physics_process(false)
	p.termino.connect(func(q): fin = q)
	p.aviso.connect(func(t, _c): dicho = t)
	p.transcurrido = 5.0

func _lejos(menos := []) -> void:
	for b in p.gente:
		if not b in menos:
			b.a.global_position = Vector3(0, -40, 0)

func _tomar(eq: int) -> float:
	var z: Dictionary = r.ataca(eq)
	_lejos()
	p.gente.filter(func(b): return b.eq == eq)[0].a.global_position = z.c
	var t := 0.0
	while t < 60.0 and fin.is_empty() and z.duenio != eq:
		p._reglas(0.1)
		t += 0.1
	return t

func _cae(b, donde: Vector3) -> void:
	b.a.global_position = donde
	p._contar(b, null, false)
	b.reaparece_t = p._espera(b)

func _pasa(s: float) -> void:
	var t := 0.0
	while t < s:
		p.transcurrido += 0.1
		p._reglas(0.1)
		p._volver_los_que_tocan(0.1)
		if int(t * 10.0 + 0.5) % 10 == 0:
			r.segundo()
		t += 0.1

func _ready() -> void:
	await _armar()
	var z: Array = p.zonas
	ok(z.size() == 10 and z.map(func(q): return q.duenio) == [1, 1, 1, 1, 0, 0, 2, 2, 2, 2], "10 vagones: cuatro de cada uno y dos de nadie (formación %s)" % g.map.variante)
	ok(r.medicos.filter(func(b): return b.eq == 1).size() >= 1 and r.de_balas.filter(func(b): return b.eq == 1).size() >= 1 and not p.yo in r.medicos, "hay médicos y hay quien lleva balas")
	ok(p.gente.all(func(b): return absf(b.pos().x) < 82.0), "arrancan adelantados, no en la punta")
	ok(r.zonas_vivas() == [z[4], z[5]], "sólo se pelean los dos del medio")
	var t := _tomar(1)
	ok(z[4].duenio == 1 and r.largo(1) == 5, "tomar %s: %.0f s con uno solo" % [z[4].n, t])
	_lejos()
	ok(r.elegibles(1)[0] == 4 and r.destino() == 4, "la entrada avanza con el frente")
	var malo = p.gente.filter(func(b): return b.eq == 2)[0]
	malo.a.global_position = z[4].c
	ok(r.elegibles(1)[0] == 3 and r.destino() == 3, "con un rival adentro, de fábrica se entra un vagón más atrás")
	r.elegir(4)
	ok(r.destino() == 4 and r.mios() == [0, 1, 2, 3, 4], "…pero el jugador puede elegir ése igual")
	r.elegir(1)
	p.yo.vivo = false
	p.ap._cola.erase(p.yo)
	var s: Vector3 = p.ap.lugar(p.yo)
	p.yo.vivo = true
	ok(r.dentro(s, z[1]), "elegir otro vagón: se vuelve en ése (%s)" % z[1].n)
	r.elegir(7)
	ok(r.destino() != 7, "en un vagón rival no se puede entrar")
	# ---- caídos
	_lejos()
	var am: Array = p.gente.filter(func(b): return b.eq == 1 and b != p.yo)
	var med = r.medicos.filter(func(b): return b.eq == 1)[0]
	var otro = am.filter(func(b): return not b in r.medicos and not b in r.de_balas)[0]
	var ref: int = r.refuerzos[1]
	_cae(otro, z[3].c)
	med.a.global_position = z[3].c + Vector3(6, 0, 0)
	r.segundo()
	ok(r.caidos[otro].va == med and med.orden.get("caido") == otro, "cae un compañero: el médico va a buscarlo")
	med.a.global_position = r.caidos[otro].p + Vector3(0.8, 0, 0)
	_pasa(2.6)
	ok(otro.vivo and otro.pos().distance_to(z[3].c) < 3.0 and r.refuerzos[1] == ref and otro.a.health == otro.a.max_health, "lo levanta donde cayó, entero y sin gastar refuerzo")
	_lejos()
	_cae(otro, z[3].c)
	_pasa(14.0)
	ok(otro.vivo and r.refuerzos[1] == ref - 1, "si nadie va, vuelve solo y gasta un refuerzo")
	_lejos()
	_cae(otro, z[3].c)
	p.yo.a.global_position = r.caidos[otro].p + Vector3(0.7, 0, 0)
	ok(r.caido_cerca() == otro and g._ctx_target()[0] == "LEVANTAR", "al lado de un caído aparece LEVANTAR")
	p.yo.a._proc = {}
	r.empezar_a_levantar(otro)
	(p.yo.a._proc.done as Callable).call()
	p.yo.a._proc = {}
	ok(otro.vivo and is_equal_approx(otro.a.health, otro.a.max_health * 0.6), "el jugador lo levanta (sin ser médico, al 60 %)")
	# ---- pedidos
	_lejos()
	p.yo.a.global_position = z[2].c
	p.yo.a.health = 30.0
	dicho = ""
	r.pedir("medico")
	ok(r.pedido.is_empty() and dicho.contains("NO ESTÁ CERCA"), "sin médico cerca: «%s»" % dicho)
	for q in r.medicos:
		if q.eq == 1:
			q.a.global_position = z[2].c + Vector3(8, 0, 0)
			q.ve = true
	r._pedi_t.medico = -99.0
	r.pedir("medico")
	ok(r.pedido.is_empty() and dicho.contains("PELEANDO"), "médico en combate: «%s»" % dicho)
	for q in r.medicos:
		q.ve = false
		q.perdido_t = 99.0
	r._pedi_t.medico = -99.0
	r.pedir("medico")
	ok(r.pedido.get("va") in r.medicos and dicho.begins_with("VIENE"), "libre y cerca: «%s»" % dicho)
	r.pedido.va.a.global_position = p.yo.pos() + Vector3(1.2, 0, 0)
	_pasa(1.8)
	ok(p.yo.a.health == p.yo.a.max_health and r.pedido.is_empty(), "te cura: «%s»" % dicho)
	var w = p.yo.a.weapon()
	w.mag = 2
	w.reserve = 0
	w.reserves.clear()
	p.yo.a.layout = {}
	ok(r.pocas_balas(), "con pocas balas aparece PEDIR BALAS")
	var mu = r.de_balas.filter(func(b): return b.eq == 1)[0]
	mu.a.global_position = p.yo.pos() + Vector3(1.2, 0, 0)
	r.pedir("balas")
	_pasa(1.8)
	ok(not r.pocas_balas(), "te dan balas: %d + %d" % [w.mag, w.reserve])
	# ---- cae el jugador
	_lejos()
	ref = r.refuerzos[1]
	_cae(p.yo, z[2].c)
	med.a.global_position = z[2].c + Vector3(5, 0, 0)
	r.segundo()
	ok(r.caidos[p.yo].va == null, "caído: nadie viene si no lo pedís")
	r.pedir("medico")
	ok(r.caidos[p.yo].va != null and r.caido().contains("LEVANTAR"), "PEDIR MÉDICO: «%s»" % r.caido())
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().size() > 0:
		malo.a.global_position = z[4].c
		await _foto("frente")
	r.caidos[p.yo].va.a.global_position = r.caidos[p.yo].p + Vector3(0.8, 0, 0)
	_pasa(2.6)
	ok(p.yo.vivo and p.yo.pos().distance_to(z[2].c) < 3.0 and r.refuerzos[1] == ref, "te levanta donde caíste, sin gastar refuerzo")
	# ---- finales
	for k in 5:
		_tomar(1)
	ok(fin.get("equipo", 0) == 1 and z[9].duenio == 1, "tomar la punta rival gana")
	await _armar()
	r.refuerzos[2] = 0
	_lejos()
	for b in p.gente:
		if b.eq == 2:
			b.vivo = false
	p._reglas(0.1)
	ok(fin.get("equipo", 0) == 1, "sin refuerzos y sin nadie de pie, pierden")
	await _armar()
	_tomar(2)
	_lejos()
	p.tiempo = 0.05
	p._reglas(0.1)
	ok(fin.get("equipo", 0) == 2, "por tiempo gana el que tiene más vagones")
	print("FALLAS: %d" % fallas)
	get_tree().quit(fallas)

func _foto(n: String) -> void:
	p.set_process(false)
	for k in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/%s.png" % n)
