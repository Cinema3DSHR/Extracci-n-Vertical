extends Node
## TOMA (systems/modes/reglas/toma.gd) en el avión, con las reglas de verdad: orden de los sectores, quién vuelve y dónde, refuerzos y las cuatro maneras de terminar.
##   godot --headless --path . tests/toma.tscn
const GameS := preload("res://systems/core/c90_game.gd")
var fallas := 0
var g
var p
var r
var fin := {}

func ok(b: bool, t: String) -> void:
	print(("ok      " if b else "FALLA   "), t)
	fallas += int(not b)

func _armar(bando: String) -> void:
	if g != null:
		g.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	fin = {}
	g = GameS.new()
	g.map_script = preload("res://systems/map/cual.gd").de("avion")
	g.map_estilo = "mapa"
	g.map_id = "avion"
	g.modo = "toma"
	g.modo_n = 5
	g.reglas = {"bando": bando}
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	r = p.regla
	p.sin_premio = true
	p.set_process(false)                                 # el reloj lo lleva la prueba
	p.set_physics_process(false)
	g.controller.set_physics_process(false)
	p.termino.connect(func(q): fin = q)
	p.transcurrido = 5.0

func _en(b, z: Dictionary) -> void:
	b.a.global_position = z.c

func _lejos() -> void:
	for b in p.gente:
		b.a.global_position = Vector3(0, -40, 0)

func _tomar(z: Dictionary) -> float:
	_lejos()
	_en(p.gente.filter(func(b): return b.eq == r.ata)[0], z)
	var t := 0.0
	while t < 60.0 and fin.is_empty() and r.zona() == z and z.duenio != r.ata:
		p._reglas(0.1)
		t += 0.1
	return t

func _ready() -> void:
	await _armar("ataque")
	ok(p.zonas.map(func(z): return z.id) == ["A", "B", "C", "D"] and r.ata == 1 and p._lados[1] == "A", "atacás: A → B → C → cabina, desde la rampa")
	ok(p.gente.all(func(b): return b.pos().x < -26.0 if b.eq == 1 else b.pos().x > 22.0), "cada bando arranca en su punta")
	ok(p.puntos[1] == r.refuerzos and p.puntos[2] == 4.0 and r.rotulos()[0] == "REFUERZOS", "marcador: %d refuerzos contra 4 sectores" % r.refuerzos)
	for k in 3:
		var z: Dictionary = r.zona()
		var antes: int = r.refuerzos
		for n in 12:                                         # dónde se vuelve en esta etapa
			for eq in [1, 2]:
				var b = p.gente.filter(func(q): return q.eq == eq)[1]
				b.vivo = false
				p.ap._cola.erase(b)
				var s: Vector3 = p.ap.lugar(b)
				b.vivo = true
				if not r.vale_lugar(eq, s) and s.distance_to(p.base(eq)) > 3.0:
					ok(false, "etapa %s: el equipo %d vuelve en %s" % [z.id, eq, s])
		var t := _tomar(z)
		ok(z.duenio == 1 and r.i == k + 1 and r.refuerzos > antes, "%s cae en %.0f s con uno solo (con la espera de %d s) y suma refuerzos (%d)" % [z.id, t, int(r.ABRE), r.refuerzos])
		ok(not p.zonas[k] in p.zonas_vivas(), "   y no se puede recuperar")
	ok(not r.puede_volver(p.gente.filter(func(b): return b.eq == 2)[0]) and r.puede_volver(p.yo), "caído C, los defensores no vuelven y los atacantes sí")
	_tomar(r.zona())
	ok(fin.get("gano", false) and fin.equipo == 1, "tomar la cabina gana")
	await _armar("ataque")
	for k in 3:
		_tomar(r.zona())
	for b in p.gente:
		if b.eq == 2:
			b.vivo = false
	p._reglas(0.1)
	ok(fin.get("equipo", 0) == 1, "bajar al último defensor gana sin pisar la cabina")
	await _armar("defensa")
	ok(r.ata == 2 and p._lados[1] == "B" and p.yo.pos().x > 22.0 and r.rotulos()[1] == "REFUERZOS", "defendés: arrancás en la cabina")
	r.refuerzos = 0
	p._reglas(0.1)
	ok(fin.is_empty(), "sin refuerzos pero con gente viva, sigue")
	for b in p.gente:
		if b.eq == 2:
			b.vivo = false
	p._reglas(0.1)
	ok(fin.get("gano", false), "dejarlos sin refuerzos y sin nadie gana")
	await _armar("defensa")
	_lejos()
	r.abre = 0.0
	_en(p.gente.filter(func(b): return b.eq == 2)[0], r.zona())
	p.tiempo = 0.05
	p._reglas(0.1)
	ok(fin.is_empty() and r.extra, "se acaba el reloj con uno adentro: prórroga")
	_lejos()
	p._reglas(0.1)
	ok(fin.get("gano", false), "sale del sector: gana la defensa")
	print("%d fallas" % fallas)
	get_tree().quit(int(fallas > 0))
