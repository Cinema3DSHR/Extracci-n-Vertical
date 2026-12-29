extends Node
## GRABAR a la IA jugando (tráiler): la cabeza de un bot maneja el cuerpo del jugador y se lo filma con las cámaras del juego, en 1.ª y en 3.ª persona, sin botones.
## Nada está preparado: las peleas, las coberturas, el saqueo y las muertes salen solos. Anota cada décima lo que pasa, para elegir después los mejores momentos.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 30 --write-movie toma.avi tests/trailer.tscn -- \
##       <nightfall|mapa> <modo> <por equipo> <semilla> <segundos> <anotaciones.jsonl> <operador 0…> [1|3: arranca en esa vista]
## Los videos no van al repositorio.
const GameS := preload("res://systems/core/c90_game.gd")
const Opt := preload("res://systems/map/c90_options.gd")
## arma, piezas en orden [cuál, riel ("" = no va en riel)], tela del traje, lo que lleva puesto. Todos con láser; casi todos con dos miras (la principal y la chica a 45° o encima).
const OPERADORES := [
	["m4a1", [["mira_prisma", "arr"], ["mira_resp", "dd"], ["laser_v", "izq"], ["grip_v", ""], ["silenciador", ""]], "multi", ["helmet_3", "vest_3", "pack_3", "cara_1", "oidos_1", "belt_3", "ingle_2"]],
	["ak47", [["mira_prisma", "arr"], ["mira_resp", "enc"], ["laser_v", "izq"], ["grip_a", ""]], "tigre", ["helmet_5", "vest_4", "pack_4", "cara_4", "cuello_4", "belt_3", "ingle_4"]],
	["scar", [["mira_lpvo", "arr"], ["mira_resp", "dd"], ["laser_v", "izq"], ["grip_a", ""]], "coyote", ["helmet_3", "vest_4", "pack_7", "ojos_3", "cuello_5", "belt_3", "ingle_5"]],
	["vector", [["mira_holo", "arr"], ["laser_s", "izq"], ["grip_corta", ""], ["silenciador", ""]], "urbano", ["helmet_5", "vest_2", "pack_1", "cara_5", "belt_2"]],
	["cqbm4", [["mira_holo", "arr"], ["mira_resp", "dd"], ["laser_v", "izq"], ["linterna", "der"], ["grip_v", ""]], "negro", ["helmet_8", "vest_6", "pack_8", "cuello_3", "cara_7", "belt_3"]],
	["aug", [["mira_punto", "arr"], ["laser_v", "izq"]], "nightfall", ["helmet_6", "vest_3", "pack_5", "belt_2", "ingle_4"]],
	["g36c", [["mira_prisma", "arr"], ["mira_resp", "dd"], ["laser_v", "izq"], ["grip_v", ""]], "bosque", ["gorro_2", "vest_2", "pack_2", "cara_3", "oidos_2", "belt_3"]],
	["mp5_1", [["mira_micro", "arr"], ["laser_s", "izq"], ["silenciador", ""]], "sombra", ["helmet_3", "vest_3", "pack_6", "cara_6", "belt_2"]],
	["m16", [["mira_lpvo", "arr"], ["mira_resp", "enc"], ["laser_v", "izq"], ["grip_panal", ""], ["freno", ""]], "digital", ["helmet_7", "vest_4", "pack_4", "cuello_5", "belt_3", "ingle_5"]],
	["m4a1", [["mira_holo", "arr"], ["mira_resp", "di"], ["laser_v", "der"], ["grip_v", ""], ["compensador", ""]], "astilla", ["gorro_3", "vest_3", "pack_3", "cara_2", "ojos_5", "belt_3"]],
]
const RI := preload("res://systems/actor/rieles.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
static func _piezas(o: Array) -> Dictionary:
	var pz := {}
	for q in o[1]:
		if not PZ.admite(o[0], q[0]) and q[1] == "":
			continue
		if q[1] == "":
			var r: Dictionary = pz.duplicate()
			r[str(PZ.ficha(q[0]).s)] = q[0]
			pz = PZ.limpias(o[0], r)
			continue
		var x: Dictionary = RI.poner(o[0], pz, q[0], q[1])
		if str(x.get("no", "")) != "":
			for otro in ["enc", "izq", "der"]:                     # en ese riel no entra: el que siga
				x = RI.poner(o[0], pz, q[0], otro)
				if str(x.get("no", "")) == "":
					break
		if str(x.get("no", "")) == "":
			pz = x.pz
	return pz
static func _ropa(o: Array) -> Array:
	var l := []
	for id in o[3]:
		var k: Dictionary = Gear.piece(id)
		k["col"] = o[2]
		l.append(k)
	return l
var g
var p
var _f: FileAccess
var _seg := 60.0
var _pitch := 0.0                       ## hacia dónde quiere mirar la IA (la vista lo sigue suave)
var _pv := 0.0
var _yv := 0.0
var _vista_t := 0.0
var _n := 0
var _t := 0.0
var _hp := 100.0
var _muerto_t := 0.0
var _bajas := 0
var _corre_t := 0.0
var _mira_t := 0.0
var _apunta_n := 0
var _dato_t := 0.0
var _botin := false                       ## 9.º dato «botin»: saquear, no buscar pelea

func _perfil(i: int) -> void:
	var o: Array = OPERADORES[i % OPERADORES.size()]
	Profile.reset()
	Profile.owned = [o[0], "m1911"]
	Profile.equipped = {"primary": o[0], "secondary": "m1911"}
	Profile.selected["pz:" + str(o[0])] = _piezas(o)
	Profile.selected["camo"] = o[2]
	Profile.worn = {}
	for k in _ropa(o):
		Profile.worn[str(Gear.def(str(k.id)).kind)] = k
	EQUIPO.pintar_todo(o[2])
	_op = i
var _op := 0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var mapa: String = a[0]
	seed(int(a[3]))
	_seg = float(a[4])
	_f = FileAccess.open(a[5], FileAccess.WRITE)
	if mapa == "equipo":
		await _menus()
		return
	_perfil(int(a[6]))
	_botin = a.size() > 8 and a[8] == "botin"
	Opt.load_opts()
	Opt.alto_3d = 0
	Opt.bordes = 2
	Opt.vista = int(a[7]) if a.size() > 7 else 1
	Opt.marca = 3
	Settings.haptics = false
	Settings.laser = true
	g = GameS.new()
	var techo: bool = mapa == "azotea"
	if techo:
		mapa = "nightfall"
	if mapa == "nightfall":
		g.map_script = load("res://systems/torre/mundo_map.gd")
		g.map_variante = "29:%s" % a[3]
	else:
		g.map_script = preload("res://systems/map/cual.gd").de(mapa)
	g.map_estilo = "mapa"
	g.map_id = mapa
	g.modo = a[1]
	g.modo_n = int(a[2])
	g.medir = true
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	p.sin_premio = true
	g.controller.set_physics_process(false)
	for h in g.get_children():                # camina en coordenadas del mundo, como los demás
		if h.get_script() != null and str(h.get_script().resource_path).ends_with("c90_camrot.gd"):
			h.queue_free()
	g.player.vista_persona = false
	g.player.cam_yaw = 0.0
	g.hud_layer.visible = false
	g.hud.oculto = true
	p.yo.destreza(9)
	if mapa == "nightfall":
		p.yo.lugares = 10
		p.yo.meta = 6000
	if mapa == "nightfall":
		for c in g.player.died.get_connections():         # al morir no se termina la incursión: se pasa a filmar a otro
			g.player.died.disconnect(c.callable)
		g.player.died.connect(_cayo)
		_ser(_otro(true))
	p.baja.connect(func(q, v, c): _anota({"ev": "baja", "q": q.nombre if q else "", "v": v.nombre, "cab": c, "yo": q == p.yo, "caigo": v == p.yo, "act": v.activo}))
	_pitch = g.player.pitch
	if techo:
		_azotea()

## El operador se equipa: la armería (cada pieza en su riel) y después lo que se pone.
func _menus() -> void:
	set_process(false)
	set_physics_process(false)
	preload("res://tests/alijo.gd").perfil()
	Profile.xp = 9000
	Profile.owned = ["m1911", "m4a1", "ak47", "vector", "aug", "scar"]
	for t in EQUIPO.telas().orden:
		Profile.selected["tela_" + str(t)] = "1"
	Profile.equipped = {"primary": "m4a1", "secondary": "m1911"}
	Profile.selected.erase("pz:m4a1")
	Profile.selected["pzt:m4a1"] = ["mira_prisma", "mira_resp", "linterna", "laser_v", "grip_v", "silenciador"]
	var cv := CanvasLayer.new()
	add_child(cv)
	var ar := Armory.new()
	cv.add_child(ar)
	ar._select("m4a1")
	await _s(1.0)
	for q in [["arr", "mira_prisma"], ["dd", "mira_resp"], ["izq", "laser_v"], ["der", "linterna"], ["aba", "grip_v"], ["boca", "silenciador"]]:
		ar.ver_lugar(q[0])
		await _s(0.25)
		ar.elegir_pieza(q[1])
		Sfx.play_ui("equip", -4.0)
		await _s(0.75)
	ar._visor.entera()
	await _s(1.2)
	cv.queue_free()
	cv = CanvasLayer.new()
	add_child(cv)
	StashScreen.hoja = "equipo"
	StashScreen._solo = ""
	var st := StashScreen.new()                                # la primera vez avisa lo que se le devolvió al perfil de prueba: se abre y se cierra
	cv.visible = false
	cv.add_child(st)
	await get_tree().process_frame
	st.queue_free()
	Profile.worn = {"belt": Gear.piece("belt_3")}
	st = StashScreen.new()
	st.contrato = {"nombre": "MERIDIANO", "n": 9}
	cv.add_child(st)
	cv.visible = true
	await _s(0.8)
	for i in [0, 4, 6, 8]:
		var o: Array = OPERADORES[i]
		EQUIPO.pintar_todo(o[2])
		Profile.selected["camo"] = o[2]
		Profile.worn = {}
		for k in _ropa(o):
			Profile.worn[str(Gear.def(str(k.id)).kind)] = k
			if i == 0:
				st._rehacer()
				Sfx.play_ui("equip", -4.0)
				await _s(0.3)
		st._rehacer()
		Sfx.play_ui("equip", -4.0)
		await _s(1.1)
	get_tree().quit()
func _s(t: float) -> void:
	for i in int(t * 30.0):
		await get_tree().process_frame

# ---------------------------------------------------------------------------------------------- incursión: a quién se filma

var _corte := 0.0                       ## s desde que se lo filma
var _calma := 0.0                       ## s sin nadie cerca
var _mato = null
func _cayo(info: Dictionary) -> void:
	var y = p.yo
	y.vivo = false
	_mato = p._de(info.get("shooter"))
	if y.esc != null:
		y.esc.cayo(y)
	if _mato != null and _mato != y:
		_mato.bajas += 1
	_muerto_t = 0.0
	p.baja.emit(_mato, y, str(info.get("zone", "")) == "head")

## El que está más cerca de encontrarse con alguien; mejor si va en grupo.
func _otro(equipo := false) -> Variant:
	var mejor = null
	var mv := 1e9
	for b in p.gente:
		if b == p.yo or not b.vivo or b.afuera or not b._viaje.is_empty():
			continue
		var d := 60.0
		for o in p.rivales(b):
			if o != p.yo and absf(o.pos().y - b.pos().y) < 3.0:
				d = minf(d, o.pos().distance_to(b.pos()))
		var v: float = d - 7.0 * minf(b.esc.vivos(), 3.0) * (2.0 if equipo else 1.0) + (6.0 if b.esc.jefe() == b else 0.0) + (15.0 if b.grado < 2 or not b.arma in Firearm.all_stats() or str(Firearm.all_stats()[b.arma].get("class", "")) == "pistol" else 0.0)
		if b == _mato and b.esc.vivos() > 0:
			v -= 12.0
		if b.ve or (b.blanco != null and b.perdido_t < 4.0):              # ya está en una pelea
			v -= 25.0
		if v < mv:
			mv = v
			mejor = b
	return mejor

## El cuerpo que se filma pasa a ser esa persona: su lugar, su grupo, su cabeza, su arma y su ropa.
func _ser(b) -> void:
	if b == null:
		return
	var y = p.yo
	var pl = g.player
	var donde: Vector3 = b.pos()
	var hacia: Vector3 = b.a.aim_world()
	var gr = b.esc
	y.esc.l = y.esc.l.filter(func(o): return o != y)
	for k in ["eq", "q", "perso", "grado", "reac", "err0", "err1", "vista", "pausa_k", "se_aviva", "bolsa", "lugares", "meds", "gran", "aturd", "humo", "entro", "quiere", "meta", "_hechos", "_vistas", "arma", "piezas", "bala"]:
		var v = b.get(k)
		y.set(k, v.duplicate() if v is Array or v is Dictionary else v)
	gr.l[gr.l.find(b)] = y
	y.esc = gr
	b.esc = preload("res://systems/ai/escuadra.gd").new(p)
	b.esc.l = [b]
	_op += 1
	var o: Array = OPERADORES[_op % OPERADORES.size()]
	var ropa := _ropa(o)
	var chapas := {}
	for k in ropa:
		if p.LLEVAR.PROTE.frena(k):
			chapas[str(Gear.def(str(k.id)).kind)] = k
	y.arma = o[0]
	y.piezas = _piezas(o)
	y.grado = maxi(y.grado, 3)
	y.q = y.q.duplicate()
	y.q.sigilo = maxf(y.q.sigilo, 0.7)                  # entra como los manuales: corta el pastel y se asoma
	y.gran = 2
	y.aturd = 2
	if gr.l.size() > 1 and gr.estilo in ["saco", "saqueo"]:
		gr.estilo = "tactico"
	y.destreza(9)
	var salud: float = b.a.health
	p._afuera(b)
	b.set_meta("fin_t", p.transcurrido)
	pl.revivir(donde)
	pl.protegido = 0.0
	pl.health = clampf(salud, 45.0, 100.0)
	pl.team = y.eq
	pl.armor = chapas
	PZ.poner(pl.give_weapon("primary", y.arma), y.piezas)
	pl.equip_now("primary")
	EQUIPO.vestir(pl, EQUIPO.de_piezas(ropa, o[2]), o[2])
	p._juntos(y)
	y.reiniciar()
	y.vivo = true
	y.afuera = false
	y.activo = true
	g._poner_jugador(donde, hacia)
	_pitch = 0.0
	_pmem = INF
	_pie = {}
	_ln = 0.0
	_yv = 0.0
	_corte = 0.0
	_dato_t = 0.0
	_calma = 0.0
	_muerto_t = 0.0
	_anota({"ev": "corte", "eq": y.eq, "estilo": gr.estilo, "n": gr.vivos(), "perso": y.perso, "piso": y.piso(), "arma": y.arma, "caigo": false, "yo": false, "act": false})

func _anota(d: Dictionary) -> void:
	d["t"] = snappedf(_t, 0.01)
	_f.store_line(JSON.stringify(d))

func _physics_process(dt: float) -> void:
	if p == null or not is_instance_valid(g.player) or _techo:
		return
	var y = p.yo
	var pl = g.player
	if y == null or not y.vivo or pl.is_dead():
		return
	y.activo = true
	pl.pitch = _pitch
	pl.lean_in = _ln_bot
	if _botin and g.modo == "incursion":                 # tomas de saqueo: es el codicioso del grupo
		y.q.codicia = 1.0
		y.lugares = 40
	y.tick(dt)
	_ln_bot = pl.lean_in if g.modo == "incursion" and (not y.ve or not y._asoma.is_empty()) else move_toward(_ln_bot, 0.0, dt * 4.0)
	_tactica(dt, y, pl)
	_pitch = pl.pitch
	if y.get("_ocup") != null and y._ocup > 0.3 and Opt.vista == 3:      # con las manos en algo la vista baja: se ve qué revisa
		_pitch = -0.5
	if pl.inp.aim.length() > 0.1:                    # la vista gira como la de una persona: arranca y frena suave, más rápido en la pelea
		var k := 15.0 if y.ve else 8.0
		var e: float = angle_difference(pl.aim_dir.angle(), pl.inp.aim.angle())
		_yv += (e * k * k - _yv * 2.0 * k) * dt
		_yv = clampf(_yv, -9.0, 9.0)
	else:
		_yv = move_toward(_yv, 0.0, dt * 20.0)
	pl.aim_dir = Vector2.from_angle(pl.aim_dir.angle() + _yv * dt)
	var kp := 14.0 if y.ve else 6.0
	if _pmem == INF:
		_pmem = _pitch
	_pv += ((_pitch - _pmem) * kp * kp - _pv * 2.0 * kp) * dt
	_pmem += _pv * dt
	pl.pitch = _pmem
	pl.inp.aim = Vector2.ZERO
	_ln = move_toward(_ln, _ln_q if _ln_q != 0.0 else _ln_bot, dt * 5.0)
	g._lean_val = _ln if absf(_ln) > 0.02 else 0.0
var _pmem := INF
var _ln := 0.0
var _ln_q := 0.0
var _ln_bot := 0.0

## Lo que agrega una persona que sabe: en cada puerta por la que está por pasar corta el pastel (rodea el marco inclinado, de a tajadas), y en el tiroteo se inclina para el lado
## al que se corre. Todo lo demás lo decide la cabeza de bot.
const SALAS := preload("res://systems/ai/salas.gd")
var _pie := {}
var _pie_v := {}                        ## puertas que ya cortó → cuándo
var _pie_t := 0.0
func _tactica(dt: float, y, pl) -> void:
	_ln_q = 0.0
	var inp = pl.inp
	if y.ve:
		_pie = {}
		var der: Vector3 = pl.aim_world().cross(Vector3.UP).normalized()
		var lat: float = pl.velocity.dot(der)
		if pl.gait != "run" and absf(lat) > 0.25 and pl.posture != "prone":
			if _lat_t < -0.9:                                   # se asoma, vuelve, se asoma
				_lat_t = 1.2
				_lat = signf(lat)
		_lat_t -= dt
		if _lat_t > 0.0:
			_ln_q = _lat
		return
	_pie_t -= dt
	if _pie.is_empty():
		if _pie_t > 0.0 or y.ruta.is_empty() or y.ri >= y.ruta.size() or (y.get("_huye_t") != null and (y._huye_t > 0.0 or y._ocup > 0.0 or not y._viaje.is_empty())) or not p.nav.has_method("pisable"):
			return
		_pie_t = 0.15
		var aca: Array = g.map.ambiente(y.pos())
		for k in range(y.ri, mini(y.ri + 5, y.ruta.size())):
			var q: Vector3 = y.ruta[k]
			if q.distance_to(y.pos()) > 3.2:
				break
			var alla: Array = g.map.ambiente(q)
			if alla[1] < 0 or (alla[0] == aca[0] and alla[1] == aca[1]):
				continue
			var v: Dictionary = SALAS.puerta_cerca(alla[0], alla[1], y.pos(), 2.3)
			if v.is_empty() or v.w > 2.2:
				return
			var id := (v.p as Vector3).snapped(Vector3.ONE * 0.5)
			if _pie_v.has(id) and _t - _pie_v[id] < 25.0:
				return
			if g.map.puerta_cerrada(v.p, 1.0) != null:          # cerrada: no hay nada que mirar
				return
			var arco: PackedVector3Array = SALAS.arco(p.nav, v, y.pos())
			if arco.size() < 5:
				return
			_pie_v[id] = _t
			_pie = {"v": v, "r": arco, "i": 0, "t": 6.0, "l": signf((arco[0] - v.p).dot((v.n as Vector3).cross(Vector3.UP)))}
			_anota({"ev": "pastel", "yo": false, "caigo": false, "act": false})
			break
		return
	_pie.t -= dt
	var d: Vector3 = _pie.r[_pie.i] - y.pos()
	d.y = 0.0
	if d.length() < 0.16:
		_pie.i += 1
	if _pie.t <= 0.0 or _pie.i >= _pie.r.size():
		_pie = {}
		_pie_t = 2.0
		return
	inp.move = Vector2(d.x, -d.z).normalized() * 0.42
	inp.fire = false
	inp.crouch = false
	var m: Vector3 = _pie.v.p - (_pie.v.n as Vector3) * 0.5 - y.pos()
	inp.aim = Vector2(m.x, -m.z).normalized()
	pl.pitch = move_toward(pl.pitch, -0.03, dt)
	if _pie.i > 0:
		_ln_q = float(_pie.l) * 0.95
var _lat := 0.0
var _lat_t := 0.0

func _process(dt: float) -> void:
	if p == null or _techo:
		return
	_t += dt
	_n += 1
	var y = p.yo
	var pl = g.player
	if not is_instance_valid(pl):
		return
	var w = pl.weapon()
	var d := 99.0
	if y.ve and y.blanco != null:
		d = y.blanco.pos().distance_to(y.pos())
	var manos: float = float(y.get("_ocup")) if y.get("_ocup") != null else 0.0
	g._ads = y.vivo and ((y.ve or y.perdido_t < 0.6) and d > 1.6 or not _pie.is_empty()) and w != null and not w.reloading and pl.gait != "run"
	_mira_t = _mira_t + dt if g._ads and Opt.vista == 1 else 0.0
	if _mira_t > 0.0 and _mira_t - dt <= 0.0:
		_apunta_n += 1
	var cambia := 0.55 if _apunta_n % 2 == 1 else 2.2
	if _mira_t > cambia and _mira_t - dt <= cambia and PZ.tiene_dos(w):      # botón 2.ª MIRA, como lo apretaría una persona
		g._boton("mira2")
	# ---- la vista cambia cada tanto: saqueando y corriendo se lo mira de afuera; despacio y en la pelea, las dos
	_vista_t += dt
	_corre_t = _corre_t + dt if pl.velocity.length() > 2.7 and not y.ve else 0.0
	var quiere: int = Opt.vista
	if not y.vivo:
		pass
	elif manos > 0.3 or _corre_t > 0.35:
		if _vista_t > (1.2 if Opt.vista == 1 else 99.0):
			quiere = 3
	elif Opt.vista == 3 and _vista_t > (4.5 if y.ve else 5.5):
		quiere = 1
	elif Opt.vista == 1 and _vista_t > (8.0 if y.ve else 10.0):
		quiere = 3
	if quiere != Opt.vista:
		Opt.vista = quiere
		_vista_t = 0.0
	if _n % 3 == 0:
		var pt: Dictionary = y.get("plan") if y.get("plan") != null else {}
		var otros := 0
		for b in p.gente:
			if b != y and b.vivo and b.activo and b.eq != y.eq and b.pos().distance_to(y.pos()) < 25.0:
				otros += 1
		_anota({"v": Opt.vista, "hp": roundi(pl.health), "ve": y.ve, "d": snappedf(d, 0.1), "f": pl.inp.fire, "man": manos > 0.0, "q": str(y.get("_ocup_que")) if manos > 0.0 else "", "pl": str(pt.get("t", "")), "pastel": pt.has("corta") or not _pie.is_empty(), "ads": g._ads, "m2": Opt.vista == 1 and g._ads and PZ.con_segunda(PZ.mira_de(w), g.camera._lejos), "rel": w != null and w.reloading,
			"pos": pl.posture, "x": snappedf(pl.global_position.x, 0.01), "z": snappedf(pl.global_position.z, 0.01), "dib": g.map.get("dibujadas"), "pm": g.map.get("piso"), "ln": snappedf(pl._lean, 0.1), "vel": snappedf(pl.velocity.length(), 0.1), "vivo": y.vivo, "y": snappedf(pl.global_position.y, 0.1), "riv": otros,
			"mag": w.mag if w != null else 0, "cub": y._cubre_t > 0.0, "aso": y.get("_asoma") != null and not y._asoma.is_empty(), "w": w.id if w != null else ""})
	if g.modo == "incursion":
		_corte += dt
		var cerca := 99.0
		var cual = null
		for o in p.rivales(y):
			if absf(o.pos().y - y.pos().y) < 3.0 and o.pos().distance_to(y.pos()) < cerca:
				cerca = o.pos().distance_to(y.pos())
				cual = o
		_dato_t -= dt
		if not _botin and cual != null and cerca < 60.0 and y.vivo and not y.ve and _corte > 2.0 and _dato_t <= 0.0:      # le pasan el dato de por dónde anda el otro (como en el juego): lo va a buscar con los suyos
			_dato_t = 18.0
			for b in y.esc.l:
				b.soplo(cual.pos(), 2)
			cual.dato(y.pos())
		_calma = 0.0 if cerca < 14.0 or y.ve else _calma + dt
		if not y.vivo:
			_muerto_t += dt
			if _muerto_t > 2.6:
				_ser(_otro())
		elif _calma > (26.0 if _botin else 16.0 if cerca < 45.0 else 5.0) and _corte > 9.0 and _pie.is_empty() and (y._ocup <= 0.0 or _corte > 16.0):
			var b = _otro()
			if b != null:
				_ser(b)
	if _t >= _seg or p.fin:
		_f.close()
		get_tree().quit()
		set_process(false)

var _techo := false
## El final: el grupo cubre la azotea mientras baja el helicóptero y sale corriendo cuando se posa.
func _azotea() -> void:
	_techo = true
	var m = g.map
	var pl = g.player
	var alto: float = (m.plantas + 1) * m.ALTO
	p.set_process(false)
	p.set_physics_process(false)
	var mios: Array = p.yo.esc.l.filter(func(b): return b != p.yo and b.vivo)
	for b in p.gente:
		if b != p.yo and not b in mios.slice(0, 2):
			b.a.global_position = Vector3(0, -400, 0)
	pl.global_position = Vector3(0, alto + 0.03, 4.4)
	m.set_focus(pl.global_position)
	m.enfocar(m.plantas + 1, true)
	var he = p.heli
	for i in mini(mios.size(), 2):
		var c = mios[i].a
		c.global_position = Vector3(-1.6 if i == 0 else 1.7, alto + 0.03, 2.2 if i == 0 else 1.6)
		c.set_physics_process(true)
		c.visible = true
		c.inp.crouch = true
		c.aim_dir = Vector2.from_angle(2.4 if i == 0 else 0.6)
	Opt.vista = 3
	he._ir("viene")
	he.t = he.VIENE_S - 15.0
	var t := 0.0
	while t < _seg:
		var dt := get_process_delta_time()
		t += dt
		for i in mini(mios.size(), 2):
			mios[i].a.visible = true
		var d: Vector3 = he.global_position + Vector3.UP * (1.4 if he.estado == "posado" else 0.4) - (pl.global_position + Vector3.UP * 1.5)
		var q := Vector2(d.x, d.z)
		pl.aim_dir = Vector2.from_angle(lerp_angle(pl.aim_dir.angle(), q.angle(), minf(dt * 2.2, 1.0)))
		pl.pitch = lerpf(pl.pitch, clampf(atan2(d.y, q.length()) * 0.75, -0.2, 0.6), minf(dt * 2.2, 1.0))
		if he.estado == "posado" and he.t > 0.8 and q.length() > 3.0:
			pl.inp.move = q.normalized() * Vector2(1, -1)
		else:
			pl.inp.move = Vector2.ZERO
		await get_tree().process_frame
	_f.close()
	get_tree().quit()
