extends Node
## DÓNDE APARECE CADA UNO en las partidas rápidas: en todos los modos, el jugador y los bots tienen que aparecer adentro de los límites del tamaño elegido, en piso
## firme y donde se pueda llegar caminando a todas las zonas; y nadie tiene que poder salir caminando del tamaño chico. A dónde se llega lo averigua la prueba por su
## cuenta, con el choque de verdad (un cuerpo que camina por la red de caminos), sin creerle a nav_mapa.gd.
##   godot --headless --path . --fixed-fps 30 tests/apariciones.tscn -- <mapa|lab> [tamaño|-] [variante]
const GameS := preload("res://systems/core/c90_game.gd")
const TIRADAS := 25
var g
var fallas := 0
var _p := PackedVector3Array()
var _ok := PackedByteArray()                 ## puntos a los que se llega caminando
var _limites: Array = []

func falla(t: String) -> void:
	fallas += 1
	if fallas <= 25:
		print("  FALLA ", t)

func _ready() -> void:
	seed(11)
	var a := OS.get_cmdline_user_args()
	g = GameS.new()
	g.map_script = load("res://systems/map/laboratorio_map.gd" if a[0] == "lab" else "res://systems/map/mapa_horneado.gd")
	g.map_estilo = "laboratorio" if a[0] == "lab" else "mapa"
	if a[0] != "lab":
		g.map_id = a[0]
		g.map_tam = a[1] if a.size() > 1 and a[1] != "-" else ""
		g.map_variante = a[2] if a.size() > 2 else ""
	g.modo = "todos"
	g.modo_n = 4
	add_child(g)
	var p = g.partida
	p.sin_premio = true
	p.set_process(false)
	p.set_physics_process(false)
	g.controller.set_physics_process(false)
	for b in p.gente:
		b.a.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().physics_frame
	await get_tree().physics_frame
	var tm = g.map.d.get("tamanos", {}).get(g.map_tam)
	_limites = tm.rect if tm != null else []
	var afuera := _recorrer(p)
	if afuera > 0:
		falla("se puede salir caminando del tamaño «%s»: %d puntos de afuera" % [g.map_tam, afuera])
	var modos: Dictionary = p.modos().modos
	var total := 0
	for m in modos:
		if m == "incursion" or (m == "vagones" and a[0] != "tren"):
			continue
		var antes := fallas
		NoiseBus.heard.disconnect(p._ruido)
		p.modo = m
		p._reap.clear()
		p.zonas.clear()
		p._usados.clear()
		p.preparar(g)
		for i in p.gente.size():
			var b = p.gente[i]
			b.nav = p.nav
			b.vivo = true
			b.eq = (1 if i < 4 else 2) if p.equipos() else (1 if i == 0 else 10 + i)
		for z in p.zonas:
			var i := _cerca(z.c, 3.0)
			if i < 0 or _ok[i] == 0:
				falla("%s: a la zona %s no se llega" % [m, z.n])
		if m == "bomba":
			for s in p.sitios():
				var i := _cerca(s.c, 2.0)
				if i < 0 or _ok[i] == 0: falla("bomba: al lugar %s no se llega" % s.id)
		if m == "maletin":
			p._maletin_al_centro()
			_vale(p.maletin.pos, "maletín")
		for lados in 2:
			p._lados = {1: "A", 2: "B"} if lados == 0 else {1: "B", 2: "A"}
			for eq in [1, 2]:
				_vale(p.base(eq), "%s: base %d" % [m, eq])
			for t in TIRADAS:
				p.transcurrido = 0.0 if t < 4 else 20.0 + t * 7.0
				for b in p.gente:
					var q: Vector3 = p.lugar_jugador()[0] if b == p.yo else p._lugar(b)
					total += 1
					_vale(q, "%s: aparece %s" % [m, "el jugador" if b == p.yo else "un bot"])
					b.a.global_position = q
				for b in p.gente:
					var e: Vector3 = p._lugar_lejos(b)
					if p._reap.has(e): _vale(e, m + ": huye a")
					var o: Dictionary = p.orden_para(b) if m not in ["bomba", "caza", "maletin"] else {}
					if o.has("pos"): _vale(o.pos, m + ": orden")
		if fallas > antes:
			print("  ", m, ": ", fallas - antes, " fallas")
	print("APARICIONES %s%s %s · %d apariciones · puntos a los que se llega %d de %d · %d fallas" % [a[0], g.map_variante, g.map_tam if g.map_tam != "" else "completo", total, _ok.count(1), _p.size(), fallas])
	get_tree().quit(0 if fallas == 0 else 1)

func _vale(q: Vector3, que: String) -> void:
	if not _limites.is_empty() and (q.x < _limites[0] - 0.05 or q.x > _limites[2] + 0.05 or q.z < _limites[1] - 0.05 or q.z > _limites[3] + 0.05):
		falla("%s FUERA DE LOS LÍMITES %s" % [que, q])
		return
	var i := _cerca(q, 1.3)
	if i < 0:
		falla("%s sin piso %s" % [que, q])
	elif _ok[i] == 0:
		falla("%s ENCERRADO donde no se llega %s" % [que, q])

func _cerca(q: Vector3, tope: float) -> int:
	var r := -1
	var md := tope
	for i in _p.size():
		var d := _p[i].distance_to(q)
		if d < md or (d < md + 0.4 and r >= 0 and _ok[i] == 1 and _ok[r] == 0):
			md = minf(d, md)
			r = i
	return r

## Camina desde la primera zona por toda la red, probando cada paso con un cuerpo contra paredes, barandas y persianas. Devuelve cuántos puntos quedan afuera.
func _recorrer(p) -> int:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(g.map.dir_nav() + "nav%s.json" % g.map_variante))
	for i in range(0, d.p.size(), 3):
		_p.append(Vector3(d.p[i], d.p[i + 1], d.p[i + 2]))
	_ok.resize(_p.size())
	var vec := []
	vec.resize(_p.size())
	for i in vec.size():
		vec[i] = PackedInt32Array()
	for i in range(0, d.e.size(), 2):
		vec[int(d.e[i])].append(int(d.e[i + 1]))
		vec[int(d.e[i + 1])].append(int(d.e[i]))
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.2
	c.height = 1.1
	q.shape = c
	q.collision_mask = 1 | 2
	q.exclude = p.gente.map(func(b): return b.a.get_rid())
	var esp: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var cola := []
	for z in p.zonas:                                          # la que más conecta es la zona de juego: se arranca de la primera que esté adentro
		if cola.is_empty():
			var i := _cerca(z.c, 3.0)
			if i >= 0:
				cola = [i]
				_ok[i] = 1
	if cola.is_empty():
		cola = [0]
		_ok[0] = 1
	while not cola.is_empty():
		var i: int = cola.pop_back()
		c.radius = 0.2
		q.motion = Vector3.ZERO
		q.transform = Transform3D(Basis.IDENTITY, _p[i] + Vector3.UP * 1.0)
		if not esp.intersect_shape(q, 1).is_empty():                # parado justo contra algo: con un cuerpo más finito, que no arranque adentro
			c.radius = 0.1
		for j in vec[i]:
			if _ok[j] == 1:
				continue
			q.transform = Transform3D(Basis.IDENTITY, _p[i] + Vector3.UP * 1.0)
			q.motion = _p[j] - _p[i]
			if esp.cast_motion(q)[0] >= 0.99:
				_ok[j] = 1
				cola.append(j)
				if _afuera(_p[j]) and not _afuera(_p[i]): print("  sale por ", _p[i], " → ", _p[j])
	var n := 0
	for i in _p.size():
		n += int(_ok[i] == 1 and _afuera(_p[i]))
	return n

func _afuera(q: Vector3) -> bool:
	return not _limites.is_empty() and (q.x < _limites[0] - 0.5 or q.x > _limites[2] + 0.5 or q.z < _limites[1] - 0.5 or q.z > _limites[3] + 0.5)
