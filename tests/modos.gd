extends Node
## MODOS Y REGLAS de las partidas rápidas (data/modos.json, systems/modes/partida.gd y systems/modes/reglas/): que cada regla que se puede elegir haga lo que dice, y lo
## propio de los siete modos nuevos. La partida se arma de verdad, con su gente, y se empuja a mano: no hay azar ni hay que esperar a que se peleen.
##   godot --headless --fixed-fps 60 --path . tests/modos.tscn
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const PARTIDA := preload("res://systems/modes/partida.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
const PREMIOS := preload("res://systems/modes/premios.gd")
var g
var p
var r := {}
var fallas := 0

func ok(c: bool, t: String) -> void:
	print("  ", "ok    " if c else "FALLA ", t)
	fallas += int(not c)

func armar(modo: String, n: int, reglas := {}) -> void:
	if g != null:
		g.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	r = {}
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	g.modo = modo
	g.modo_n = n
	g.reglas = reglas
	add_child(g)
	if g.partida == null or g.player == null:
		await g.lista
	p = g.partida
	p.sin_premio = true
	p.set_process(false)
	p.set_physics_process(false)
	g.controller.set_physics_process(false)
	p.termino.connect(func(q): r = q)
	for i in 3:
		await get_tree().process_frame

func otros(eq: int) -> Array:
	return p.gente.filter(func(b): return b != p.yo and b.eq == eq)

## `por` baja a `b` con las cuentas de lejos (no hace falta que se vean).
func cae(b, por) -> void:
	p.baja_lejos(b, por)

func clases(a) -> Array:
	return a.weapons.values().map(func(w): return str(w.stats.get("class", "")))

func _ready() -> void:
	seed(5)
	var M: Dictionary = PARTIDA.modos().modos
	print("REGLAS")
	await armar("duelo", 3, {"meta": 30, "min": 5, "reaparece": 7})
	ok(p.gente.size() == 6 and p.cfg.meta == 30 and p.tiempo == 300.0 and is_equal_approx(p._espera(), 7.0), "3 contra 3, meta 30, 5 minutos y 7 s para volver")
	p.puntos[2] = 30.0
	p._cada_segundo()
	ok(r.get("equipo") == 2 and not r.gano and r.has("xp") and r.has("cr"), "al llegar a la meta elegida termina y gana ese equipo")
	await armar("duelo", 3, {"reaparece": -10})
	p.transcurrido = 12.0
	var e1: float = p._espera()
	p.transcurrido = 16.0
	var e2: float = p._espera()
	p.transcurrido = 19.5
	ok(is_equal_approx(12.0 + e1, 20.0) and is_equal_approx(16.0 + e2, 20.0) and is_equal_approx(19.5 + p._espera(), 30.0), "por oleadas: los que caen a los 12 y a los 16 s vuelven juntos a los 20; el que cae a los 19,5, a los 30")
	p.tiempo = 0.01
	p.puntos[1] = 4.0
	p.puntos[2] = 4.0
	p._reglas(0.1)
	ok(r.is_empty() and p.subita, "empatados al terminar el reloj: muerte súbita")
	for q in PARTIDA.PERMITIDAS:
		await armar("duelo", 3, {"armas": q})
		var bien := true
		for b in p.gente:
			var c := clases(b.a)
			bien = bien and not c.is_empty() and c.all(func(x): return x in PARTIDA.PERMITIDAS[q][0]) and b.a.weapon() != null
		ok(bien, "armas «%s»: nadie lleva otra cosa, y todos tienen una en la mano" % q)
	for fa in [0, 1]:
		await armar("duelo", 3, {"fuego_amigo": fa})
		ok(SHOTS.fuego_amigo == fa and SHOTS.amigos(p.yo.a, otros(1)[0].a) == (fa == 0) and not SHOTS.amigos(p.yo.a, otros(2)[0].a), "fuego amigo %s" % ["apagado: la bala no le hace nada al compañero", "prendido: sí"][fa])
	g.queue_free()
	g = null
	await get_tree().process_frame
	await get_tree().process_frame
	ok(SHOTS.fuego_amigo == -1, "al salir de la partida el fuego amigo vuelve a lo de la torre")

	print("BAJA CONFIRMADA")
	await armar("baja", 3)
	var a1 = otros(1)[0]
	var a2 = otros(2)[0]
	cae(a2, a1)
	ok(p.puntos[1] == 0.0 and p.regla.chapas.size() == 1 and p.regla.chapas[0].eq == 2, "la baja sola no suma: queda la chapa del caído")
	p.regla._levanta(a1, p.regla.chapas[0])
	ok(p.puntos[1] == 1.0 and p.regla.chapas.is_empty(), "levantada por un rival del caído, un punto")
	cae(a1, otros(2)[1])
	p.regla._levanta(otros(1)[1], p.regla.chapas[0])
	ok(p.puntos[2] == 0.0 and p.regla.n_neg == 1, "levantada por un compañero, se niega")

	print("CUARTEL GENERAL")
	await armar("cuartel", 3)
	var cu = p.regla
	ok(cu.estado == "aviso" and p.zonas_vivas().size() == 1, "un cuartel por vez, avisado antes de abrir")
	cu.t = 0.0
	cu.tic(0.1)
	var z: Dictionary = cu.zona()
	z.duenio = 1
	z.prog = 1.0
	cu.estado = "tomado"
	cu.t = 40.0
	cu.segundo()
	ok(p.puntos[1] == 1.0 and not cu.puede_volver(otros(1)[0]) and cu.puede_volver(otros(2)[0]), "el que lo tiene suma y no vuelve a entrar; el rival sí")
	cae(otros(1)[0], otros(2)[0])
	var caido = otros(1)[0]
	caido.reaparece_t = 0.0
	p._volver_los_que_tocan(0.1)
	var espera: bool = not caido.vivo
	cu.t = 0.0
	cu.tic(0.1)
	caido.reaparece_t = 0.0
	for i in 12:
		p._volver_los_que_tocan(0.5)
	ok(espera and caido.vivo and cu.zona() != z, "al terminar se muda y ahí vuelven todos")

	print("JUEGO DE ARMAS")
	await armar("armas", 3, {"meta": 6})
	var es = p.regla
	var x = p.gente[1]
	var y = p.gente[2]
	ok(es.l.size() == 6 and p.gente.all(func(b): return b.a.weapon() != null and b.a.weapon().id == es.l[0]), "todos arrancan con la misma arma")
	cae(y, x)
	await get_tree().process_frame
	ok(x.a.weapon().id == es.l[1] and es.valor(x) == 2, "cada baja te da la siguiente")
	es.cayo(x, y, {"type": "knife"})
	ok(es.valor(x) == 1, "con el cuchillo te bajan un escalón")
	es.nivel[x] = es.l.size() - 1
	es._dar(x)
	cae(p.gente[3], x)
	ok(r.get("ganador") == x.nombre, "con la última, el cuchillo, se gana")

	print("RONDAS")
	await armar("rondas", 3, {"meta": 3})
	var ro = p.regla
	ok(not p.vuelve_solo(), "una sola vida por ronda")
	for b in otros(2) + [otros(1)[0]]:
		cae(b, p.yo if b.eq == 2 else otros(2)[0])
	ro.tic(0.1)
	ok(p.puntos[1] == 1.0 and p.ronda.estado == "fin", "gana el equipo que queda en pie")
	ro.tic(10.0)
	ok(int(p.ronda.n) == 2 and p.gente.all(func(b): return b.vivo), "ronda siguiente: todos de pie otra vez")
	p.ronda.t = 0.0
	ro.tic(0.1)
	ok(p.ronda.estado == "final" and p.zonas_vivas().size() == 1, "sin reloj, se abre un punto final")
	p.puntos[1] = 3.0
	ro._fin(1, "x")
	p.ronda.espera = 0.0
	ro.tic(0.1)
	ok(r.get("equipo") == 1, "al llegar a las rondas elegidas, termina")
	for q in [["duelo1", 1], ["duelo2", 2]]:
		await armar(q[0], q[1])
		ok(p.gente.size() == q[1] * 2 and otros(1).size() == q[1] - 1 and otros(2).size() == q[1] and p.regla != null, "%s: %d contra %d" % [M[q[0]].n, q[1], q[1]])

	print("FRANCOTIRADORES")
	await armar("franco", 3)
	ok(p.gente.all(func(b): return clases(b.a).all(func(c): return c in PARTIDA.PERMITIDAS.precision[0]) and b.a.weapon() != null), "sólo armas de precisión, aunque no se elija nada")

	print("PREMIOS Y CONTRATOS")
	Profile.reset()
	var raros := []
	for q in M:
		if q == "incursion" or q == "practica":
			continue
		Progression.contracts()
		Profile.contracts.list = [{"kind": "modo", "modo": q, "goal": 1, "prog": 0, "done": false, "cr": 100, "xp": 50, "text": "Ganá %d vez"}]
		var res := {"gano": true, "modo": q, "mapa": "laboratorio", "bajas": 3, "cabezas": 1, "xp": 500, "cr": 600}
		var antes: int = Profile.credits
		PREMIOS.cobrar(res)
		if not Profile.contracts.list[0].done or Profile.credits <= antes:
			raros.append(q)
	ok(raros.is_empty(), "ganar en cualquiera de los modos paga y cumple su contrato %s" % [raros])
	Profile.reset()

	print("MODOS: %d fallas" % fallas)
	get_tree().quit(mini(fallas, 1))
