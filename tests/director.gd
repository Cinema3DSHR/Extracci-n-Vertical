extends Node
## EL DIRECTOR DE LA EXTRACCIÓN (systems/modes/director.gd) y EL PADRÓN (systems/ai/padron.gd): las pruebas de aceptación que se pueden hacer en una máquina.
##   godot --headless --path . --fixed-fps 30 tests/director.tscn [-- <semilla>]     (unos 40 s; escribe en el HOME que se le dé)
## Lo que dice acá es de la lógica y de esta máquina. Cuánto aguanta un teléfono se mide en el teléfono (AJUSTES › MEDIR).
const GameS := preload("res://systems/core/c90_game.gd")
const PAD := preload("res://systems/ai/padron.gd")
const DIR := preload("res://systems/modes/director.gd")
const ESC := preload("res://systems/ai/escuadra.gd")
var g
var p
var d
var yo
var bien := 0
var mal := 0
var sem := 7

func ok(si: bool, que: String, dato := "") -> void:
	bien += int(si)
	mal += int(not si)
	print("  %s %s%s" % ["ok   " if si else "FALLA", que, "  [%s]" % dato if dato != "" else ""])

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	sem = int(a[0]) if a.size() > 0 else 7
	seed(sem)
	_padron()
	_muchas_incursiones()
	g = GameS.new()
	g.map_estilo = "mapa"
	g.map_script = preload("res://systems/torre/mundo_map.gd")
	g.map_id = "nightfall"
	g.map_variante = "29:%d:3" % sem
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	d = p.director
	yo = p.yo
	g.controller.set_physics_process(false)
	yo.a.max_health = 1e6
	yo.a.health = 1e6
	for i in 10:
		await get_tree().process_frame
	p.set_process(false)
	_quienes()
	_agenda()
	_costo()
	await _niveles()
	_actividades()
	_sin_vos()
	_combate()
	_relevo()
	_cierre()
	print("DIRECTOR %d bien · %d mal" % [bien, mal])
	get_tree().quit(int(mal > 0))

# ------------------------------------------------------------------------------------------------ el padrón solo

func _rng(s := 1) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r

func _padron() -> void:
	print("EL PADRÓN")
	for f in [PAD.RUTA, PAD.RUTA + ".ant"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	PAD._d = {}
	PAD.abrir()
	PAD.sembrar(_rng())
	var ids: Array = PAD.datos().gente.keys()
	ok(ids.size() == PAD.BASE, "arranca con %d personas" % PAD.BASE)
	ok(ids.all(func(i): return PAD.ficha(i).x == 0 and PAD.ficha(i).b == 0 and PAD.ficha(i).r.is_empty() and PAD.nivel(i) == 1), "todas en nivel 1 y sin historia inventada")
	var nom := {}
	for i in ids:
		nom[str(PAD.ficha(i).n).to_lower()] = true
	ok(nom.size() == ids.size(), "ningún nombre repetido")
	var pide := {"perso": "tactico", "sirven": ["tactico", "prudente"], "mano": 5.0, "bolsillo": 2.0}
	var r := _rng(3)
	var tomados := []
	for i in 40:
		tomados.append(PAD.reservar(pide, r))
	var u := {}
	for i in tomados:
		u[i] = true
	ok(u.size() == 40 and not u.has(""), "J · 40 pedidos iguales reservan a 40 personas distintas")
	ok(not PAD.pasar(tomados[0], PAD.RESERVADO) and not PAD.pasar(tomados[0], PAD.NO_DISPONIBLE), "a un reservado no se lo puede volver a reservar ni dar por caído")
	ok(PAD.pasar(tomados[0], PAD.EN_INCURSION) and PAD.pasar(tomados[0], PAD.NO_DISPONIBLE) and not PAD.pasar(tomados[0], PAD.EN_INCURSION) and not PAD.pasar(tomados[0], PAD.RESERVADO), "H · el que cayó no vuelve a entrar en la misma incursión")
	var antes: Dictionary = PAD.ficha(tomados[0]).duplicate(true)
	var hizo := {tomados[0]: {"res": "cayo", "bajas": 2, "mano": -0.1, "bolsillo": -0.22, "por": "vos", "lo_bajaste": 1}, tomados[1]: {"res": "salio", "bajas": 1, "valor": 4000, "mano": 0.1, "bolsillo": 0.4, "por": ""}}
	ok(PAD.cerrar("x-1", hizo), "se anota el resultado")
	var f := PAD.ficha(tomados[0])
	ok(f.b == 2 and f.m == 1 and f.e == 0 and f.i == 1 and f.lo == 1 and f.x == 2 * 40 + 30 and f.n == antes.n and f.p == antes.p and f.z == antes.z, "cambia lo que hizo; el número, el nombre y la personalidad no", "xp %d" % f.x)
	ok(PAD.ficha(tomados[1]).x == 40 + 150 + 200 and PAD.ficha(tomados[1]).t == 4000, "el que salió suma con la misma tabla que vos", "xp %d" % PAD.ficha(tomados[1]).x)
	ok(PAD.estado(tomados[0]) == PAD.DISPONIBLE and PAD.libres() == PAD.cuantos(), "I · cerrada la incursión, el que cayó vuelve a estar disponible")
	var foto := JSON.stringify(PAD.datos())
	ok(PAD.cerrar("x-1", hizo) and JSON.stringify(PAD.datos()) == foto, "M · cerrarla dos veces no cambia nada")
	hizo[tomados[1]].bajas = 9
	ok(not PAD.cerrar("x-1", hizo) and JSON.stringify(PAD.datos()) == foto, "otro resultado para la misma incursión se rechaza")
	PAD._d = {}
	ok(JSON.stringify(PAD.datos()) == JSON.stringify(JSON.parse_string(foto)), "A · cerrado y vuelto a abrir el juego, son los mismos con lo mismo")
	PAD.reservar(pide, r)
	PAD._d = {}
	PAD._est.clear()
	ok(PAD.libres() == PAD.cuantos(), "si el juego se cierra de golpe, nadie queda tomado")
	var eran := PAD.cuantos()
	PAD._toca = true
	PAD.guardar()
	var fa := FileAccess.open(PAD.RUTA, FileAccess.WRITE)
	fa.store_string("{\"v\": 1, \"gente\": {\"L0")
	fa.close()
	PAD._d = {}
	ok(PAD.cuantos() == eran, "si el archivo se rompió, sirve el de la vez anterior")
	var otro := PAD.rasgos(tomados[3])
	ok(otro == PAD.rasgos(tomados[3]), "los rasgos de cada uno son siempre los mismos")

## Cien incursiones de números (sin cuerpos): quiénes juegan, cuánto se repiten, cuánto crece la lista y qué pesa.
func _muchas_incursiones() -> void:
	print("CIEN INCURSIONES EN NÚMEROS")
	var r := _rng(sem)
	PAD.de_prueba()
	PAD.sembrar(r)
	var ant := {}
	var rep := 0.0
	var us := 0
	var peor := 0
	var n := 0
	for k in 100:
		PAD.abrir()
		var va := {}
		for e in 16:                                               # unas cincuenta personas en total
			var esc: Dictionary = PAD.RIV.escuadra(4, 29, r)
			var gr := r.randi_range(0, 4)
			var con := ""
			for q in esc.gente:
				var pide := {"perso": q, "sirven": PAD.RIV.ESTILOS[esc.estilo].p if PAD.RIV.ESTILOS.has(esc.estilo) else [], "mano": clampf(r.randf_range(2.0, 8.0) + gr - 2.0, 1.0, 10.0), "bolsillo": float(clampi(gr - int(r.randf() < 0.4 and con != ""), 0, 4)), "con": con}
				var u := Time.get_ticks_usec()
				var id := PAD.reservar(pide, r)
				u = Time.get_ticks_usec() - u
				us += u
				peor = maxi(peor, u)
				n += 1
				if con == "":
					con = id
				va[id] = {"res": "cayo" if r.randf() < 0.6 else ("salio" if r.randf() < 0.6 else "sigue"), "bajas": int(r.randf() < 0.5), "valor": r.randi_range(500, 9000)}
				va[id].bolsillo = -0.22 if va[id].res == "cayo" else (0.15 + va[id].valor / 20000.0 + 0.1 if va[id].res == "salio" else 0.0)
				PAD.pasar(id, PAD.EN_INCURSION)
		if k >= 20:
			rep += float(va.keys().filter(func(i): return ant.has(i)).size()) / va.size()
		ant = va
		PAD.cerrar("n-%d" % k, va)
	var gente: Array = PAD.datos().gente.values()
	var niv: Array = PAD.datos().gente.keys().map(func(i): return PAD.nivel(i))
	niv.sort()
	var gs := [0, 0, 0, 0, 0]
	for f in gente:
		gs[clampi(roundi(f.g), 0, 4)] += 1
	var t := JSON.stringify(PAD.datos())
	var u := Time.get_ticks_usec()
	JSON.parse_string(t)
	u = Time.get_ticks_usec() - u
	ok(gente.size() <= PAD.TOPE, "AA · la lista crece sólo hasta el tope", "%d personas" % gente.size())
	ok(rep / 80.0 < 0.5, "no juegan siempre los mismos", "se repite el %d %% de una a la siguiente" % roundi(rep / 0.8))
	ok(gs.min() >= gente.size() / 20, "sigue habiendo de todos los niveles de equipo", str(gs))
	print("      niveles de experiencia: mitad %d, máximo %d · elegir a uno %d µs (peor %d) · archivo %d KB, leerlo %.1f ms" % [niv[niv.size() / 2], niv[-1], us / n, peor, t.length() / 1024, u / 1000.0])
	PAD._d = {}                                                    # vuelve al del disco
	PAD._est.clear()

# ------------------------------------------------------------------------------------------------ en el edificio

func _vivos() -> Array:
	return p.gente.filter(func(b): return b != yo and b.vivo and not b.afuera)

func _pasa(seg: float) -> void:
	var t := 0.0
	while t < seg:
		p.transcurrido += 1.0 / 30.0
		t += 1.0 / 30.0
		d.simular(1.0 / 30.0)

func _quienes() -> void:
	print("QUIÉNES ESTÁN")
	ok(d.donde_te_notaron(300.0).distance_to(yo.pos()) < 2.0, "de vos se sabe por dónde entraste, como de cualquiera")
	var l: Array = p.gente.filter(func(b): return b != yo)
	var ids := {}
	for b in l:
		ids[b.id] = true
	ok(ids.size() == l.size() and not ids.has(""), "cada cuerpo es una persona distinta del padrón", "%d" % l.size())
	ok(l.all(func(b): return b.nombre == PAD.nombre(b.id) and b.perso == PAD.ficha(b.id).p and b.grado == clampi(roundi(PAD.ficha(b.id).g), 0, 4)), "con su nombre, su personalidad y su nivel de equipo")
	ok(_vivos().all(func(b): return PAD.estado(b.id) == PAD.EN_INCURSION) and l.filter(func(b): return b.afuera).all(func(b): return PAD.estado(b.id) == PAD.RESERVADO), "adentro: en incursión; los que todavía no llegaron: reservados")
	ok(p.gente.filter(func(b): return b != yo and b.activo).size() <= p.MAX_ACTIVOS, "60 fichas no son 60 cuerpos despiertos", "%d fichas, %d cuerpos, %d despiertos" % [PAD.cuantos(), l.size(), l.filter(func(b): return b.activo).size()])
	var gr := {}
	for b in l:
		gr[b.grado] = true
	ok(gr.size() >= 3, "hay de distintos niveles de equipo en la misma incursión", str(gr.keys()))

func _agenda() -> void:
	print("LA AGENDA")
	p._lod_t = 0.0
	p._lod(1.0)
	var n0: int = d.despertares
	var f0 := 0
	var antes := 0                                                 # lo que se calculaba cuando era en todos los cuadros
	for i in 600:                                                  # veinte segundos
		p.transcurrido += 1.0 / 30.0
		var x: int = d.despertares
		d.simular(1.0 / 30.0)
		f0 += int(d.despertares == x)
		antes += p.gente.reduce(func(t, b): return t + int(b != yo and b.vivo and not b.afuera and not b.activo), 0)
		if i % 6 == 0:
			d.al_dia(yo.piso())
	var v := _vivos().size()
	var n: int = d.despertares - n0
	ok(n < antes / 4, "al que nadie ve no se lo calcula en todos los cuadros", "%d veces en 600 cuadros (antes, %d); quedaron %d vivos; %d cuadros sin ninguno" % [n, antes, v, f0])
	ok(_vivos().all(func(b): return b.activo or p.transcurrido - b.sim_u < 1.6), "y nadie queda olvidado")
	var b = _lejano()
	d._anota(b, p.transcurrido + 0.9)
	d.despierta(b)
	ok(b.sim_t <= p.transcurrido + 0.11, "si le pasa algo no espera a su turno")

func _lejano():
	for b in _vivos():
		if absi(b.piso() - yo.piso()) > 3 and not b.activo:
			return b
	return null

func _niveles() -> void:
	print("DE CUENTAS A CUERPO Y AL REVÉS")
	var b = _lejano()
	var id: String = b.id
	b._armarse(b.arma)                                              # (por si acaba de encontrar otra y todavía no se la puso)
	b.a.injuries.cerrar_todo()
	b.a.health = 57.0
	b.a.weapon().mag = 11
	b.bolsa = [["cash", 2]]
	b.plan = {}
	b.ve = false
	b.blanco = null
	var sitio: Vector3 = p.nav.azar_cerca(yo.pos(), 6.0)
	b.a.global_position = sitio
	b.ruta = PackedVector3Array()
	p._lod_t = 0.0
	p._lod(1.0)
	ok(b.activo and b.a.process_mode != Node.PROCESS_MODE_DISABLED, "al lado tuyo tiene cuerpo")
	ok(b.id == id and is_equal_approx(b.a.health, 57.0) and b.a.weapon().mag == 11 and b.bolsa == [["cash", 2]], "A·B·X · es el mismo, con su vida, sus balas y lo que juntó", "vida %d, balas %d" % [b.a.health, b.a.weapon().mag])
	ok(b.pos().distance_to(sitio) < 0.6, "y en el mismo lugar")
	b.blanco = yo
	b.ve = true
	b.a.global_position = p.nav.azar_cerca(yo.pos(), 12.0)
	p._lod_t = 0.0
	p._lod(1.0)
	ok(b.activo, "E · peleando con vos no se le va el cuerpo")
	b.blanco = null
	b.ve = false
	var lejos: Vector3 = p.torre.boca(clampi(yo.piso() + 9, 0, 28), 0)
	b.a.global_position = lejos
	p._lod_t = 0.0
	p._lod(1.0)
	ok(not b.activo and not b.a.visible and is_equal_approx(b.a.health, 57.0) and b.a.weapon().mag == 11 and b.vivo and b.sim_t > 0.0, "C · lejos vuelve a ser cuentas, sin perder nada, y queda en la agenda")
	# camino: por donde se puede
	var malo := 0
	var pasos := 0
	var ant: Vector3 = b.pos()
	b._ir(d.lugar(b.piso() + 2))
	var largo: int = b.ruta.size()
	var peor := 0.0
	for i in 200:
		b._camina_lejos(1.0)
		var cerca := 1e9                                             # a cuánto quedó del camino que calcula el mapa
		var q0: Vector3 = lejos
		for q in b.ruta:
			cerca = minf(cerca, Geometry3D.get_closest_point_to_segment(b.pos(), q0, q).distance_to(b.pos()))
			q0 = q
		peor = maxf(peor, cerca)
		malo += int(cerca > 0.5) + int(Vector2(b.pos().x - ant.x, b.pos().z - ant.z).length() > 2.9)
		ant = b.pos()
		if b.ri >= b.ruta.size():
			break
		pasos += 1
	ok(largo > 2 and malo == 0 and b.piso() == p.torre.piso_en(b.ruta[-1]), "D · a un turno por segundo sigue el camino, por las escaleras y las puertas, sin saltos", "%d puntos, %d turnos, a lo sumo a %.2f m del camino" % [largo, pasos, peor])
	await get_tree().process_frame

func _actividades() -> void:
	print("ACTIVIDADES")
	var js := {}
	for b in _vivos():
		if b.guia and not b.activo:
			js[b.eq] = b
	ok(js.values().all(func(b): return d.act.has(b.eq)), "todos los grupos andan en algo", "%d grupos" % js.size())
	var b = js.values()[0]
	b.bolsa = []
	b.a.health = 100.0
	b.meta = 999999
	var pasa := {}
	var va := {}
	for i in 300:
		d.act[b.eq] = {"t": "saqueo", "k": b.piso(), "p": b.pos(), "desde": p.transcurrido, "limite": p.transcurrido + 100.0, "corte": "", "tenia": 0, "falta": 0.6, "peleo": false, "eran": b.esc.vivos()}
		var h0: int = d.historia.size()
		var x: Dictionary = d.sigue(b, b.piso())
		pasa[d.act[b.eq].t] = int(pasa.get(d.act[b.eq].t, 0)) + 1
		va[d.act[b.eq].k] = true
		if x.is_empty() or not x.has("pos") or not x.t in ["subir", "ver", "mueble"] or d.historia.size() != h0 + 1:
			ok(false, "T · siempre hay una actividad después de otra", str(x))
			return
	ok(pasa.size() >= 3 and va.size() >= 3, "T · termina de saquear y sigue con otra cosa, en distintos pisos", str(pasa))
	d.act[b.eq] = d._nueva("golpe", b.piso() + 2, d.lugar(b.piso() + 2), b)
	d.act[b.eq].corte = "combate"
	var ret := 0
	for i in 60:
		d.act[b.eq].corte = "combate"
		d.act[b.eq].t = "golpe"
		var k: int = d.act[b.eq].k
		d.sigue(b, b.piso())
		if d.act[b.eq].t == "golpe" and d.act[b.eq].k == k and d.act[b.eq].corte == "":
			ret += 1
		else:
			d.act[b.eq] = d._nueva("golpe", b.piso() + 2, d.lugar(b.piso() + 2), b)
	ok(ret > 25 and ret < 60, "después de una pelea casi siempre retoma lo que hacía", "%d de 60" % ret)
	d.act[b.eq] = d._nueva("patrulla", b.piso(), b.pos(), b)
	d.act[b.eq].eran += 1                                          # perdió a uno
	b.meta = 8000
	d.sigue(b, b.piso())
	ok(b.meta < 8000 and d.historia[-1][4] == "con bajas", "si perdió gente se conforma con menos")
	var vacios: int = range(p.torre.plantas).filter(func(k): return not _vivos().any(func(o): return o.piso() == k)).size()
	ok(vacios > 8, "F · hay pisos vacíos, y está bien", "%d de %d" % [vacios, p.torre.plantas])
	d.act.erase(b.eq)

## El director no usa dónde estás: con vos en dos lugares distintos y la misma suerte, manda a la gente a los mismos lugares.
func _sin_vos() -> void:
	print("SIN SABER DÓNDE ESTÁS")
	var donde := []
	var casa: Vector3 = yo.pos()
	var lejos_de: Vector3 = p.torre.boca(9, 0)                      # el último lugar donde te notaron: ni donde estás en una vuelta ni en la otra
	d._calma = -1.0
	for q in [casa, p.torre.boca(18, 0)]:
		yo.a.global_position = q
		p._rng.seed = 99
		d.te_notaron(lejos_de)
		d._rastro_v = 0.0
		for e in d.act:
			d.act[e].desde = -1e3                                    # que nadie esté recién empezando
		var l := []
		var va: Dictionary = d.act.duplicate(true)
		for i in 40:
			d._t = 0.0
			d._va = {}
			d._calma = -1.0
			d.tic(0.01)
			for e in d._va:
				l.append([e, d.act[e].k, d.act[e].p.snapped(Vector3.ONE)])
			d.act = va.duplicate(true)
			for b in _vivos():
				b.plan = {}
		donde.append(l)
	yo.a.global_position = casa
	ok(donde[0].size() > 10 and donde[0] == donde[1], "9 · estés donde estés, los manda a los mismos lugares", "%d viajes" % donde[0].size())
	d._rastro = Vector3.INF
	d._rastro_t = -1e9
	ok(d.donde_te_notaron(150.0) == Vector3.INF, "si nadie te vio ni te oyó, no hay dato para pasar")
	d.se_oyo(casa, 40.0)
	yo.a.global_position = p.torre.boca(18, 0)
	ok(d.donde_te_notaron(150.0) == casa, "si te oyeron y te moviste, el dato es de donde estabas")
	p.transcurrido += 151.0
	ok(d.donde_te_notaron(150.0) == Vector3.INF, "y se olvida")
	d._rastro = Vector3.INF
	for b in _vivos():
		b.a.global_position = p.torre.boca(26, 0) if not b.activo else b.a.global_position
	yo.a.global_position = p.torre.boca(9, 0)
	d.se_oyo(yo.pos(), 12.0)
	ok(d.donde_te_notaron(150.0) == Vector3.INF, "un ruido chico que no oyó nadie no se sabe")
	var asc = p.torre.ascensores[0]
	var hall: Vector3 = asc.to_global(asc.puerta_en(20))
	var otro = _vivos().filter(func(b): return not b.activo)[0]
	for b in _vivos():
		if not b.activo:
			b.a.global_position = hall + Vector3(40, 0, 0)
	d.ascensor(asc, [yo.a])
	ok(d.donde_te_notaron(150.0) == Vector3.INF, "viajás en ascensor y no hay nadie en ningún hall: no se sabe")
	otro.a.global_position = hall + Vector3(3, 0, 0)
	d.ascensor(asc, [otro.a])
	ok(d.donde_te_notaron(150.0) == Vector3.INF, "si el que viaja es otro, de vos no se sabe nada")
	d.ascensor(asc, [yo.a])
	ok(d.donde_te_notaron(150.0).distance_to(asc.to_global(asc.puerta_en(asc.piso))) < 0.1, "si alguien está mirando el cartel, sabe en qué piso paró (no dónde estás)")
	d._rastro_t = -1e9                                              # y lo que dejás abierto
	var caja: Vector3 = p.torre.boca(9, 0)
	for b in _vivos():
		if not b.activo:
			b.a.global_position = caja + Vector3(30, 0, 0)
	d.abriste(caja)
	d.al_dia(yo.piso())
	ok(d.donde_te_notaron(150.0) == Vector3.INF, "abriste un mueble y no pasó nadie: no se sabe")
	otro.a.global_position = caja + Vector3(4, 0, 0)
	d.al_dia(yo.piso())
	ok(d.donde_te_notaron(150.0) == caja and d._abiertos.is_empty(), "el que pasa al lado se da cuenta, y el dato es el mueble")
	d.abriste(caja)
	d._abiertos[0][1] = p.transcurrido - d.FRESCO - 1.0
	d._rastro_t = -1e9
	d.al_dia(yo.piso())
	ok(d.donde_te_notaron(150.0) == Vector3.INF and d._abiertos.is_empty(), "si ya pasaron cuatro minutos, no dice nada")
	yo.a.global_position = casa
	d._calma = 100.0
	ok(d._evita(yo.piso()) and d._evita(yo.piso() + 1) and not d._evita(yo.piso() + 4), "después de una pelea tuya, un rato sin mandar a nadie a tu piso")

func _duelo(x, y, dist: float, seg := 40.0) -> float:
	var c: Vector3 = p.torre.boca(12, 0)
	for b in [x, y]:
		b.vivo = true
		b.afuera = false
		b.activo = false
		b.plan = {}
		b.ruta = PackedVector3Array()
		b.ri = 0
		b.visto_t = 0.0
		b._lejos_t = randf() * 0.4
		b._en_raf = 0.0
		b._parte_de = null
		b.a.injuries.cerrar_todo()
		b.a.injuries = Injuries.new()
		b.a.max_health = 100.0
		b.a.health = 100.0
		b.a.weapon().mag = b.a.weapon().mag_cap()
		b.a.weapon().reserve = 300
		b.a.weapon().reloading = false
	var alla := c + Vector3(dist, 0, 0)
	var da := randf() < 0.5                                          # que no decida el lugar
	x.a.global_position = c if da else alla
	y.a.global_position = alla if da else c
	x.blanco = y
	y.blanco = x
	x.ve = true
	y.ve = true
	var t := 0.0
	while t < seg and x.vivo and y.vivo:
		p.transcurrido += 0.25
		t += 0.25
		for b in ([x, y] if randf() < 0.5 else [y, x]):
			b.blanco = y if b == x else x
			if b.vivo and b.blanco.vivo:
				b.ve = true
				b.visto_t += 0.25
				b._huye_t = 0.0                                     # que no se retiren: se mide el tiroteo
				b._ciego_t = 0.0
				if b.a.weapon().reloading:
					b.a.weapon().tick(0.25)
				b._tirotea_lejos(0.25)
	return t

func _armado(b, arma: String, mano: int, grado: int) -> void:
	b.grado = grado
	b.destreza(mano)
	p.EQ.vestir(b, 0.5, p._rng)
	b.arma = arma
	b.piezas = {}
	b.bala = "std"
	b.a.give_weapon("primary", arma)
	b.a.equip_now("primary")
	b.a.armor.clear()
	var q: Dictionary = b.get_meta("equipo")
	for k in [q.helmet, q.vest] + q.extra:
		if k != null and preload("res://systems/actor/proteccion.gd").frena(k):
			b.a.armor[str(Gear.def(str(k.id)).kind)] = k

func _combate() -> void:
	print("COMBATE SIMULADO")
	var l: Array = _vivos().filter(func(b): return not b.activo)
	var x = l[0]
	var y = l.filter(func(b): return b.eq != x.eq)[0]
	for b in [x, y]:
		b.esc = ESC.new(p, "solo")
		b.esc.l = [b]
	var guarda: bool = d.padron
	y.a.mej = x.a.mej
	# lo que se espera sale de los mismos duelos con cuerpos (tests/duelo.tscn, docs/DIRECTOR.md): el de 9 de puntería le gana al de 2 del 47 al 57 % de las veces
	var casos := [["iguales", "m4a1", 5, 2, "m4a1", 5, 2, 9.0, 0.38, 0.62], ["9 de puntería contra 2", "m4a1", 9, 2, "m4a1", 2, 2, 9.0, 0.4, 0.75], ["fusil contra pistola", "m4a1", 5, 2, "m1911", 5, 2, 9.0, 0.62, 1.0],
		["con buen chaleco contra sin nada", "m4a1", 5, 4, "m4a1", 5, 0, 9.0, 0.62, 1.0], ["escopeta contra fusil, de cerca", "shotgun_1", 5, 2, "m4a1", 5, 2, 4.0, 0.12, 0.8], ["escopeta contra fusil, de lejos", "shotgun_1", 5, 2, "m4a1", 5, 2, 24.0, 0.0, 0.35]]
	for c in casos:
		var gana := 0
		var tt := []
		for i in 160:
			_armado(x, c[1], c[2], c[3])
			_armado(y, c[4], c[5], c[6])
			d._peleas.clear()
			tt.append(_duelo(x, y, c[7]))
			gana += int(x.vivo) if x.vivo != y.vivo else 0
		tt.sort()
		var fr := gana / 160.0
		ok(fr >= c[8] and fr <= c[9], "W · %s" % c[0], "gana el %d %%, en %.1f s la mitad de las veces" % [roundi(fr * 100.0), tt[80]])
	# consecuencias
	_armado(x, "m4a1", 8, 3)
	_armado(y, "ak47", 3, 1)
	y.bolsa = [["cash", 3]]
	y.piezas = {}
	y.id = _presente()
	x.id = _presente()
	var n0: int = p.botin.sueltos.size()
	var c0: int = d.combates.size()
	d._peleas.clear()
	d.pelea(x, y)
	d.pelea(y, x)
	d.pelea(x, y)
	ok(d.combates.size() == c0 + 1 and d.combates[-1].sim, "una pelea entre dos grupos se anota una sola vez, como SIMULADA")
	x.a.weapon().mag = 30
	while y.vivo:
		_duelo(x, y, 6.0)
		if not x.vivo:
			x.vivo = true
	ok(x.a.weapon().mag < 30 or x.a.weapon().reserve < 300, "gastó balas de su cargador", "%d en el cargador" % x.a.weapon().mag)
	var cu: Array = p.botin.sueltos.slice(n0).filter(func(c): return c.n == y.nombre and c.t == "cuerpo")
	ok(cu.size() >= 1 and cu[-1].items.any(func(i): return str(i[0]) == "cash") and cu[-1].items.any(func(i): return str(i[0]).contains("ak47")), "Y·G · queda su cuerpo, con su arma y lo que llevaba (y nada más)")
	ok(d.hizo[y.id].res == "cayo" and d.hizo[x.id].bajas >= 1 and PAD.estado(y.id) == PAD.NO_DISPONIBLE, "a cada uno se le anota lo suyo")
	var baj: int = d.hizo[x.id].bajas
	d.cayo(y, x, false)
	ok(d.hizo[x.id].bajas == baj, "la misma muerte dos veces cuenta una")
	d.padron = guarda

func _presente() -> String:
	var id: String = PAD.reservar({"perso": "tactico", "sirven": [], "mano": 5.0, "bolsillo": 2.0}, p._rng)
	PAD.pasar(id, PAD.EN_INCURSION)
	d.hizo[id] = {"res": "sigue", "bajas": 0, "cabezas": 0, "valor": 0, "mano": 0.0, "bolsillo": 0.0, "por": "", "te_bajo": 0, "lo_bajaste": 0}
	return id

func _relevo() -> void:
	print("GENTE NUEVA EN MITAD DE LA INCURSIÓN")
	var cuerpos: int = p.gente.size()
	var usados := {}
	for b in p.gente:
		if b != yo:
			usados[b.id] = true
	for b in _vivos().slice(0, 5):                                  # se van cinco
		d.salio(b)
		b.extrajo = true
		b.set_meta("fin_t", p.transcurrido - 60.0)
		p._afuera(b)
	p.tiempo = p.dura * 0.6
	p._relevo_t = 0.0
	var n0: int = d.altas.size()
	for i in 40:
		p.transcurrido += 1.0
		p._relevos()
		if d.altas.size() > n0:
			break
	ok(d.altas.size() > n0, "Z · entra un grupo nuevo cuando hay lugar", str(d.altas[-1]) if not d.altas.is_empty() else "")
	var nue: Array = p.gente.filter(func(b): return b != yo and b.eq == p._eq_max)
	ok(not nue.is_empty() and nue.all(func(b): return b.id != "" and not usados.has(b.id)), "Z·H · son otros: ninguno de los que ya jugaron", str(nue.map(func(b): return b.nombre)))
	ok(p.gente.size() == cuerpos, "sin sumar cuerpos")
	var al: int = d.altas.size()
	for i in 12:
		p.transcurrido += 1.0
		p._relevos()
	ok(d.altas.size() == al, "AA · y no entra otro enseguida")
	var est: Dictionary = PAD._est.duplicate()
	for id in PAD.datos().gente:
		PAD._est[id] = PAD.RESERVADO
	var tope: Dictionary = PAD._d
	var n := PAD.cuantos()
	while PAD.cuantos() < PAD.TOPE:
		PAD._est[PAD._nuevo("tactico", 5.0, 2.0, "", "x%d" % PAD.cuantos(), p._rng)] = PAD.RESERVADO
	d._cola = {}
	for i in 5:
		d.llamar(true)
	ok(d.agotado and d.proximo(4).is_empty(), "K · si no queda nadie, no inventa a nadie y la incursión sigue", "%d personas, todas ocupadas" % PAD.cuantos())
	for id in PAD.datos().gente.keys().slice(n):
		PAD.datos().gente.erase(id)
	PAD._est = est
	d.agotado = false

## Cuánto cuesta el que está lejos (B) contra el que tiene cuerpo (A), acá.
func _costo() -> void:
	print("CUÁNTO CUESTA (esta máquina, no el teléfono)")
	var l := _vivos()
	for b in l:
		b.activo = false
	d.al_dia(yo.piso())
	var u0: int = d.gasto
	var n0: int = d.despertares
	_pasa(30.0)
	var lejos: float = (d.gasto - u0) / 30.0 / maxf(l.size(), 1)
	var u := Time.get_ticks_usec()
	for b in l:
		b.activo = true
	for i in 900:
		p.transcurrido += 1.0 / 30.0
		for b in l:
			b.tick(1.0 / 30.0)
	var cerca := (Time.get_ticks_usec() - u) / 30.0 / maxf(l.size(), 1)
	for b in l:
		b.activo = false
		d.simula(b)
	ok(lejos < cerca, "O · uno lejos cuesta menos que la cabeza sola de uno con cuerpo", "%.2f contra %.2f ms por segundo; %d turnos por segundo entre %d" % [lejos / 1000.0, cerca / 1000.0, (d.despertares - n0) / 30, l.size()])

func _cierre() -> void:
	print("EL CIERRE")
	var hizo: Dictionary = d.hizo.duplicate(true)
	var antes := {}
	for id in hizo:
		antes[id] = PAD.ficha(id).duplicate(true)
	d.cerrar()
	ok(hizo.keys().all(func(id): return PAD.ficha(id).i == antes[id].i + 1 and PAD.ficha(id).n == antes[id].n), "cada uno suma una incursión y sigue siendo el mismo", "%d personas" % hizo.size())
	ok(PAD.libres() == PAD.cuantos(), "I · todos disponibles otra vez")
	var s := JSON.stringify(PAD.datos())
	d.cerrar()
	ok(JSON.stringify(PAD.datos()) == s, "M · y si se cierra dos veces, no pasa nada")
	print("      ", JSON.stringify(d.resumen()))
