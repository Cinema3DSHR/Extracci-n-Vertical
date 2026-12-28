extends Node
## TIRONES: juega sola una partida rápida en tiempo real y anota los cuadros en que las cuentas del juego se pasan, con lo que estaba pasando en ese momento
## (qué rival cambió de versión, qué se cargó, cuántos nodos nacieron, cuántos se ven). Sirve para saber por qué «se traba» al acercarse a alguien.
##   godot --headless --path . tests/tirones.tscn -- <mapa> <modo> <por equipo> <segundos> [ms desde los que cuenta]
## Los milisegundos son de esta máquina: el teléfono es varias veces más lento. Lo que vale es QUÉ los causa y cuánto más que el cuadro común.
const GameS := preload("res://systems/core/c90_game.gd")
class Marca extends Node:                       ## reloj al principio y al final de cada vuelta de _process y _physics_process
	var d
	var ini := false
	func _process(_dt) -> void: d.marca(0, ini)
	func _physics_process(_dt) -> void: d.marca(1, ini)
var g
var _t0 := [0, 0]
var ms := [0.0, 0.0]
var antes := {}
var filas := []
var todos := []
var suma := {"solo": [0.0, 0], "cerca": [0.0, 0]}
var piso := 6.0
func marca(k: int, ini: bool) -> void:
	if ini: _t0[k] = Time.get_ticks_usec()
	else: ms[k] += (Time.get_ticks_usec() - _t0[k]) / 1000.0
func _estado() -> Dictionary:
	var c := {"nodos": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "rec": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), "niv": {}, "cerca": 0}
	for b in g.partida.gente:
		if b == g.partida.yo: continue
		var o = b.a
		if o == null or not is_instance_valid(o) or not o.is_inside_tree():
			c.niv[str(b.nombre)] = "lejos"
			continue
		c.niv[str(b.nombre)] = str(o._segun.nivel) if o._segun != null else "·"
		c.cerca += int(o.global_position.distance_to(g.player.global_position) < 14.0 and not o.is_dead())
	return c
var maneja := false
func _physics_process(dt: float) -> void:              ## al jugador lo lleva la cabeza de un bot
	var y = g.partida.yo if maneja else null
	if y == null or not y.vivo or not is_instance_valid(g.player): return
	y.tick(dt)
	var pl = g.player
	if pl.inp.aim.length() > 0.1: pl.aim_dir = Vector2.from_angle(rotate_toward(pl.aim_dir.angle(), pl.inp.aim.angle(), dt * 3.0))
	pl.inp.aim = Vector2.ZERO
	pl.inp.move = (pl.inp.move as Vector2).rotated(pl.cam_yaw)
var miradas := []
func _vista() -> Array:                               ## cuánto cuesta averiguar qué se ve por las puertas (torre_visibles.gd), repetido acá para medirlo solo
	var m = g.map
	if m.get("_ver") == null or not m._ver.has(m._bloque[m.piso]): return [0.0, 0]
	var v = m._ver[m._bloque[m.piso]]
	var copia: PackedByteArray = v.ve.duplicate()
	var t0 := Time.get_ticks_usec()
	v.mirar(get_viewport().get_camera_3d(), get_viewport().get_visible_rect().size)
	var r := [(Time.get_ticks_usec() - t0) / 1000.0, 900 - v._cupo]
	v.ve = copia
	miradas.append(r[0])
	return r
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(3)
	if a.size() > 4: piso = float(a[4])
	g = GameS.new()
	g.map_script = preload("res://systems/map/cual.gd").de(a[0]) if a[1] != "incursion" else load("res://systems/torre/mundo_map.gd")
	if a[1] == "incursion": g.map_variante = "29:7"
	g.map_estilo = "mapa"
	g.map_id = a[0]
	g.modo = a[1]
	g.modo_n = int(a[2])
	add_child(g)
	if not g.armada: await g.lista
	var carga = load("res://systems/ui/cargando.gd").new()                  # como en el juego: con la pantalla de carga, que deja todo leído
	add_child(carga)
	var tc := Time.get_ticks_msec()
	await carga._desfile(get_viewport().get_camera_3d(), g)
	carga.queue_free()
	print("DESFILE ", Time.get_ticks_msec() - tc, " ms")
	for ini in [true, false]:
		var m := Marca.new()
		m.d = self
		m.ini = ini
		m.process_priority = -100000 if ini else 100000
		m.process_physics_priority = m.process_priority
		add_child(m)
	Engine.max_fps = 60
	g.partida.sin_premio = true
	g.controller.set_physics_process(false)
	for b in g.partida.gente: b.destreza(6 if b == g.partida.yo else 4)
	maneja = true
	for i in 30: await get_tree().process_frame
	antes = _estado()
	var t0 := Time.get_ticks_msec()
	var ult := Time.get_ticks_usec()
	while Time.get_ticks_msec() - t0 < float(a[3]) * 1000.0:
		ms = [0.0, 0.0]
		await get_tree().process_frame
		var ya := Time.get_ticks_usec()
		var real := (ya - ult) / 1000.0
		ult = ya
		var e := _estado()
		var vi := _vista()
		var tot: float = ms[0] + ms[1]
		var k := "cerca" if e.cerca > 0 else "solo"
		suma[k][0] += tot
		suma[k][1] += 1
		todos.append(tot)
		if tot > piso or real > 40.0:
			var cam := []
			for n in e.niv:
				if antes.niv.get(n, -9) != e.niv[n]: cam.append("%s %s→%s" % [n.left(12), antes.niv.get(n, "·"), e.niv[n]])
			filas.append([tot, "%6.1f s · cuadro %5.1f ms · cuentas %5.1f (proceso %.1f · física %.1f) · nodos %+d · recursos %+d · cerca %d · mirada %.1f ms %d pasos · %s" % [(Time.get_ticks_msec() - t0) / 1000.0, real, tot, ms[0], ms[1], e.nodos - antes.nodos, e.rec - antes.rec, e.cerca, vi[0], vi[1], ", ".join(cam)]])
		antes = e
	todos.sort()
	print("CUENTAS por cuadro: media %.2f · 95 %% %.2f · peor %.1f ms · sin nadie cerca %.2f (%d) · con alguien a menos de 14 m %.2f (%d)" % [todos.reduce(func(x, y): return x + y) / todos.size(), todos[int(todos.size() * 0.95)], todos[-1], suma.solo[0] / maxi(suma.solo[1], 1), suma.solo[1], suma.cerca[0] / maxi(suma.cerca[1], 1), suma.cerca[1]])
	if not miradas.is_empty():
		miradas.sort()
		print("QUÉ SE VE POR LAS PUERTAS: media %.2f ms · 95 %% %.2f · peor %.2f" % [miradas.reduce(func(x, y): return x + y) / miradas.size(), miradas[int(miradas.size() * 0.95)], miradas[-1]])
	filas.sort_custom(func(x, y): return x[0] > y[0])
	print("TIRONES: %d" % filas.size())
	for f in filas.slice(0, 25): print(f[1])
	get_tree().quit()
