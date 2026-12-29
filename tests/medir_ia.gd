extends Node
## LÍNEA DE BASE DE LA IA (evolución de los rivales, fase 0): juega sola una partida siempre igual y anota, en una línea de JSON, cuánto tarda cada parte de la cabeza de
## los bots y qué hacen cuando pierden a alguien de vista. Para comparar dos versiones: python3 tools/ia/comparar.py antes.jsonl después.jsonl
##   godot --headless --path . --fixed-fps 60 tests/medir_ia.tscn -- ext <contrato 0-5> <segundos> <quieto|juega|encima> <semilla> <salida.jsonl> [sin]
##   godot --headless --path . --fixed-fps 60 tests/medir_ia.tscn -- rap <mapa> <segundos> <modo:por equipo> <semilla> <salida.jsonl> [sin]
## quieto: el jugador espera a la entrada (casi todos simulados). juega: lo lleva la cabeza de un bot y no cae (cuerpos de verdad alrededor). encima: tres grupos
## arrancan en el piso del jugador, a menos de 16 m, y nadie cae: es lo más caro que puede pasar. «sin»: sin el reloj, para
## saber cuánto pesa el reloj. Los milisegundos son de la máquina donde corre: NO son los del teléfono. Los del teléfono salen de AJUSTES › MEDIR.
const GameS := preload("res://systems/core/c90_game.gd")
const MED := preload("res://systems/ai/medidor.gd")
class Mundo extends "res://systems/torre/mundo_map.gd":
	func linea(a: Vector3, b: Vector3) -> bool:
		if MED.R.n.has("rayos_vista"):
			MED.R.n.rayos_vista += 1
		return super(a, b)

var g
var p
var ext := true
var ep := {}                             ## bot → a quién perdió de vista y qué viene haciendo
var eps := []
var maneja := false

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	ext = a[0] == "ext"
	var seg := float(a[2])
	var sem := int(a[4])
	var con: bool = not (a.size() > 6 and a[6] == "sin")
	seed(sem)
	g = GameS.new()
	g.map_estilo = "mapa"
	if ext:
		g.map_script = Mundo
		g.map_id = "nightfall"
		g.map_variante = "29:%d:%s" % [sem, a[1]]
		g.modo = "incursion"
		g.modo_n = 0
	else:
		g.map_script = preload("res://systems/map/cual.gd").de(a[1])
		g.map_id = a[1]
		if a[1] == "lab":
			g.map_estilo = "laboratorio"
		g.modo = a[3].get_slice(":", 0)
		g.modo_n = int(a[3].get_slice(":", 1))
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	p.sin_premio = true
	g.controller.set_physics_process(false)
	maneja = not ext or a[3] in ["juega", "encima"]
	p.yo.a.max_health = 1e6
	p.yo.a.health = 1e6
	if maneja:
		p.yo.destreza(6)
		if ext:
			p.yo.lugares = 12
			p.yo.meta = 999999
			p.yo.quiere = 1e9
	if con:
		MED.poner(p)
	seed(sem)
	p._rng.seed = sem
	if ext and a[3] == "encima":
		MED.encima(p)
	var fin := {}
	p.termino.connect(func(r): fin.merge({"x": r}))
	var bajas := [0]
	p.baja.connect(func(_q, _v, _c): bajas[0] += 1)
	for i in 30:
		await get_tree().process_frame
	MED.R.empezar()
	var t0: float = p.transcurrido
	var u0 := Time.get_ticks_usec()
	var cuadro := PackedFloat64Array()
	var mem := 0.0
	var ant := u0
	while p.transcurrido - t0 < seg and fin.is_empty():
		await get_tree().process_frame
		var u := Time.get_ticks_usec()
		cuadro.append((u - ant) / 1000.0)
		if con:
			MED.cuadro(p)
		if ext:
			_perdidas()
		mem = maxf(mem, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
		ant = Time.get_ticks_usec()
	var dur: float = p.transcurrido - t0
	for b in ep.keys():
		_cierra(b, "quedó abierta")
	var r := {"clave": "|".join(a.slice(0, 5)), "reloj": con, "seg": snappedf(dur, 0.1), "bots": p.gente.size() - 1, "bajas": bajas[0], "cuadro_ms": MED.curva(cuadro), "mem_mb": roundi(mem)}
	if con:
		r["ia"] = MED.resumen(dur)
	if ext:
		r["hicieron"] = p.cuenta
		r["perdidas"] = _resumir()
		if p.ritmo != null:
			r["ritmo"] = [p.ritmo.idas, p.ritmo.idas_a_vos]
	var f := FileAccess.open(a[5], FileAccess.READ_WRITE) if FileAccess.file_exists(a[5]) else FileAccess.open(a[5], FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify(r))
	f.close()
	print("MEDIR_IA ", JSON.stringify(r))
	get_tree().quit()

func _physics_process(dt: float) -> void:
	if not maneja or p == null or g.player == null or p.yo == null or not p.yo.vivo or not is_instance_valid(g.player):
		return
	p.yo.activo = true
	p.yo.tick(dt)
	var pl = g.player
	if pl.inp.aim.length() > 0.1:
		pl.aim_dir = Vector2.from_angle(rotate_toward(pl.aim_dir.angle(), pl.inp.aim.angle(), dt * 3.0))
	pl.inp.aim = Vector2.ZERO
	pl.inp.move = (pl.inp.move as Vector2).rotated(pl.cam_yaw)

# ------------------------------------------------------------------------------------------------ perder a alguien de vista

func _perdidas() -> void:
	for b in p.gente:
		if b == p.yo:
			continue
		var veia: bool = b.get_meta("veia", false)
		b.set_meta("veia", b.ve)
		if ep.has(b):
			var e: Dictionary = ep[b]
			var t: float = p.transcurrido - e.t
			if not b.vivo or b.afuera:
				_cierra(b, "cayó o se fue")
			elif b.ve:
				_cierra(b, "lo volvió a ver" if b.blanco == e.a else "vio a otro")
			elif t > 90.0:
				_cierra(b, "seguía a los 90 s")
			else:
				var q := str(b.plan.get("t", ""))
				var busca: bool = q in ["caza", "ver"] or int(b.plan.get("busca", 0)) > 0
				if busca:
					e.busco = t
					if int(b.plan.get("busca", 0)) > 0 and b._en_sala != e.sala:
						e.sala = b._en_sala
						e.cuartos += 1
				if e.hizo == "" and t > 1.0:
					e.hizo = "rodea" if b.plan.get("rodeo", false) else (q if q != "" else "nada")
				if b.blanco == null and not busca and not q in ["acecho", "sale"]:
					_cierra(b, "lo dejó")
		elif veia and not b.ve and b.blanco != null and b.blanco.vivo:
			ep[b] = {"t": p.transcurrido, "a": b.blanco, "busco": 0.0, "cuartos": 0, "sala": b._en_sala, "hizo": ""}

func _cierra(b, como: String) -> void:
	var e: Dictionary = ep[b]
	ep.erase(b)
	eps.append([como, p.transcurrido - e.t, e.busco, e.cuartos, e.hizo])

## Las que duraron menos de un segundo son un parpadeo (pasó por atrás de una columna): se cuentan aparte.
func _resumir() -> Dictionary:
	var l := eps.filter(func(e): return e[1] >= 1.0)
	var r := {"parpadeos": eps.size() - l.size(), "n": l.size(), "terminan": {}, "primero": {}, "s_buscando": [0.0, 0.0], "cuartos": 0.0}
	for e in l:
		r.terminan[e[0]] = int(r.terminan.get(e[0], 0)) + 1
		r.primero[e[4]] = int(r.primero.get(e[4], 0)) + 1
	var s := PackedFloat64Array(l.map(func(e): return e[2]))
	var c := MED.curva(s)
	r.s_buscando = [c.p50, c.max]
	r.cuartos = snappedf(l.reduce(func(x, e): return x + e[3], 0.0) / maxf(l.size(), 1.0), 0.01)
	return r
