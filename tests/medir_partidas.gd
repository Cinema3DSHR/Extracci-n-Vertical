extends Node
## MEDIR PARTIDAS (reglamento de mapas, R10 a R16): juega solas partidas de cualquier mapa × modo × tamaño × cantidad y anota, una línea de JSON por partida, lo que
## hace que un modo ande o frustre. Sirve igual para los mapas que vengan. Los umbrales que deciden si se aprueba están en tools/mapas/ficha.py, no acá.
##   godot --headless --path . --fixed-fps 20 tests/medir_partidas.tscn -- <mapa|lab> <chico|-> <variante|-> <modo,modo…> <por equipo,…> <segundos> <salida.jsonl> \
##       [jugador: persona|parejo|quieto|cuentas] [semilla[,semilla…]]
##  · persona: al jugador lo lleva la cabeza de un bot, dos niveles mejor que los rivales y con las ayudas de siempre (le erran más, le pegan menos).
##  · parejo: mismo nivel que los demás y sin ayudas, pero con su cuerpo y su mira. NO sirve para saber si el mapa favorece a un lado: el equipo 1 gana casi siempre.
##  · quieto: el jugador no se mueve ni tira: se ve qué le pasa al que se queda parado.
##  · cuentas: nadie tiene cuerpo, los diez pelean con las cuentas de lejos (bot_tactico.lejos), todos iguales. Diez veces más rápido: para juntar muchas partidas y
##    poder decir algo con margen de error (lados, apariciones, zonas). Con --fixed-fps 10 alcanza. Una semilla con x («4x») cambia los lados de base: así se separa el
##    mapa del equipo.
## Una partida que ya está en la salida no se repite (se puede cortar y seguir).
const GameS := preload("res://systems/core/c90_game.gd")
const DOTACION := preload("res://systems/modes/dotacion.gd")
const NIVEL := 4
const PRONTO := 5.0                    ## s después de volver: la prueba de los cinco segundos (R15)
const CELDA := 7.0                     ## m: lado de un sector

var g
var p
var salida := ""
var quien := "persona"
var r := {}
var vidas := {}                        ## bot → la vida que está viviendo
var antes := {}                        ## bot → estaba vivo
var lista := []                        ## vidas terminadas (o cortadas por el final)
var ap := []                           ## apariciones: [quién, eq, lugar, momento]
var bajas := []                        ## [t, quién, eq, víctima, eq]
var pisado := {}
var sect := {}
var quieto_t := {}
var ultimo := {}
var trab := []
var zonas := {}
var fin := {}
var rondas := []
var _ronda_n := -1
var _ronda_e := ""
var _ronda_t := 0.0
var _plantada := false
var entregas := 0
var mal := {"lleva": 0.0, "suelto": 0.0, "eq": {}}
var lider := 0
var cambios := 0
var lento := 0.0
var _duenio := {}
var pz := {}                           ## s con alguna zona viva, con alguna peleada (uno adentro y un rival a menos de 6 m) y con los dos equipos adentro
var juntos := 0.0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	salida = a[6]
	quien = a[7] if a.size() > 7 else "persona"
	if not quien in ["persona", "parejo", "quieto", "cuentas"]:
		push_error("medir_partidas: no existe «%s» (persona, parejo, quieto o cuentas)" % quien)
		get_tree().quit(1)
		return
	var sems: PackedStringArray = a[8].split(",") if a.size() > 8 else PackedStringArray(["1"])
	var hechas := {}
	if FileAccess.file_exists(salida):
		for l in FileAccess.get_file_as_string(salida).split("\n", false):
			var q = JSON.parse_string(l)
			if q is Dictionary:
				hechas[q.clave] = true
	for m in a[3].split(","):
		for n in a[4].split(","):
			for q in sems:
				var sem := int(q)
				var clave := "%s|%s|%s|%s|%s|%s|%s" % [a[0], a[1], a[2], m, n, quien, q]
				if hechas.has(clave):
					continue
				seed(sem * 131 + hash(clave) % 1000)
				await _jugar(a[0], "" if a[1] == "-" else a[1], "" if a[2] == "-" else a[2], m, int(n), float(a[5]), clave)
	get_tree().quit()

func _jugar(mapa: String, tam: String, vari: String, modo: String, n: int, seg: float, clave: String) -> void:
	vidas = {}; antes = {}; lista = []; ap = []; bajas = []; pisado = {}; sect = {}; quieto_t = {}; ultimo = {}; trab = []; zonas = {}; fin = {}; rondas = []
	_ronda_n = -1; _ronda_e = ""; _plantada = false; entregas = 0; mal = {"lleva": 0.0, "suelto": 0.0, "eq": {}}; lider = 0; cambios = 0; lento = 0.0; _duenio = {}
	pz = {"viva": 0.0, "pelea": 0.0, "dos": 0.0}; juntos = 0.0
	g = GameS.new()
	g.map_script = preload("res://systems/map/cual.gd").de(mapa)
	g.map_estilo = "laboratorio" if mapa == "lab" else "mapa"
	if mapa != "lab":
		g.map_id = mapa
		g.map_tam = tam
		g.map_variante = vari
	g.modo = modo
	g.modo_n = n
	if OS.has_environment("REGLAS"):
		g.reglas = JSON.parse_string(OS.get_environment("REGLAS"))
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	p.sin_premio = true
	g.controller.set_physics_process(false)
	for b in p.gente:
		b.destreza(NIVEL + (2 if b == p.yo and quien == "persona" else 0))
		if quien in ["parejo", "cuentas"]:
			b.contra_jugador = 1.0
	if quien == "cuentas":
		p.max_activos = 0
		Engine.physics_ticks_per_second = 20                                 # no hay cuerpos que mover: alcanza y sobra
		g.hud.process_mode = Node.PROCESS_MODE_DISABLED                      # nadie mira la pantalla
		g.hud.visible = false
		p.yo.es_jugador = false
		p.yo.activo = false
		p.yo.a.process_mode = Node.PROCESS_MODE_DISABLED
	if clave.ends_with("x"):
		p._lados = {1: "B", 2: "A"}
		p.todos_a_su_lugar()
	p.termino.connect(func(q): fin = q)
	p.baja.connect(func(q, v, _c): if p != null: bajas.append([p.transcurrido, q.nombre if q != null else "", q.eq if q != null else 0, v.nombre, v.eq]))
	for i in p.nav.activos:
		sect[_celda(p.nav.p[i])] = true
	var t0 := Time.get_ticks_msec()
	while p.transcurrido < seg and fin.is_empty():
		await get_tree().process_frame
		_mirar(get_process_delta_time())
	_anotar(clave, mapa, tam, vari, modo, n, seg, (Time.get_ticks_msec() - t0) / 1000.0)
	g.queue_free()
	g = null
	p = null
	for i in 4:
		await get_tree().process_frame

func _celda(q: Vector3) -> Vector3i:
	return Vector3i(floori(q.x / CELDA), roundi(q.y / 3.0), floori(q.z / CELDA))

func _physics_process(dt: float) -> void:
	if p == null or g.player == null or not fin.is_empty() or quien in ["quieto", "cuentas"]:
		return
	var y = p.yo
	if y == null or not y.vivo or not is_instance_valid(g.player):
		return
	y.tick(dt)
	var pl = g.player
	if pl.inp.aim.length() > 0.1:
		pl.aim_dir = Vector2.from_angle(rotate_toward(pl.aim_dir.angle(), pl.inp.aim.angle(), dt * 3.0))
	pl.inp.aim = Vector2.ZERO
	pl.inp.move = (pl.inp.move as Vector2).rotated(pl.cam_yaw)

# ------------------------------------------------------------------------------------------------ mirar

func _linea(o, q: Vector3) -> bool:
	return p.espacio().intersect_ray(PhysicsRayQueryParameters3D.create(o.pos() + Vector3(0, 1.55, 0), q, 1 | 16)).is_empty() and not load("res://systems/map/pastizal.gd").corta(o.pos() + Vector3(0, 1.55, 0), q)

func _nace(b, inicial: bool) -> void:
	if quien == "cuentas" and b == p.yo:                                     # todos iguales: sin tu chaleco, que es mejor que el de los demás
		DOTACION.proteger_otro(b.a)
	var q: Vector3 = b.pos()
	var v := {"b": b.nombre, "eq": b.eq, "yo": b == p.yo, "t": p.transcurrido, "ini": inicial, "p": q, "contacto": -1.0, "lo_ven": 0, "cerca": 99.0, "vida": -1.0, "hp": b.a.health, "sin_ver": true}
	var alzado: bool = p.regla != null and p.regla.get("alzo") is Dictionary and p.transcurrido - float(p.regla.alzo.get(b, -9.0)) < 1.0      # CONFLICTO: al que levantan vuelve donde cayó, a la vista o no
	for o in p.rivales(b):
		var d: float = o.pos().distance_to(q)
		v.cerca = minf(v.cerca, d)
		if not alzado and d < 60.0 and _linea(o, q + Vector3.UP * 1.2):
			v.lo_ven += 1
	vidas[b] = v
	if not inicial:
		ap.append([b.nombre, b.eq, q, p.transcurrido])

func _mirar(dt: float) -> void:
	if quien == "cuentas":
		p.yo.activo = false
		p.yo.a.process_mode = Node.PROCESS_MODE_DISABLED
	lento = maxf(lento, dt)
	var r_nueva := false
	if p.ronda is Dictionary and p.ronda.has("n"):
		if int(p.ronda.n) != _ronda_n:
			_ronda_n = int(p.ronda.n)
			_ronda_t = p.transcurrido
			_plantada = false
			r_nueva = true
			_ronda_e = ""
		if str(p.ronda.get("estado", "")) == "plantada":
			_plantada = true
		if str(p.ronda.get("estado", "")) == "fin" and _ronda_e != "fin":
			_ronda_e = "fin"
			rondas.append({"s": p.transcurrido - _ronda_t, "plantada": _plantada, "gana": int(p.ronda.get("gana", 0)), "ataca": int(p.ronda.get("ataca", 0)), "motivo": str(p.ronda.get("motivo", ""))})
	for b in p.gente:
		if not is_instance_valid(b.a):
			continue
		if r_nueva and vidas.has(b):
			vidas[b].vida = -2.0                                         # la cortó el cambio de ronda, no una baja
			lista.append(vidas[b])
			vidas.erase(b)
			antes[b] = false
		if b.vivo and not antes.get(b, false):
			_nace(b, p.transcurrido < 1.0 or r_nueva or _ronda_n >= 0)
		antes[b] = b.vivo
		if not b.vivo:
			if vidas.has(b):
				vidas[b].vida = p.transcurrido - vidas[b].t
				vidas[b].muere = b.pos()
				lista.append(vidas[b])
				vidas.erase(b)
			continue
		var v: Dictionary = vidas[b]
		if b.ve:
			v.sin_ver = false
		if b != p.yo and b.a.protegido > 0.0 and p.transcurrido - v.t > 2.0 and b.a.process_mode != Node.PROCESS_MODE_DISABLED:
			v.inmune = true                                              # lo tenés a mano y todavía no le entra ningún tiro
		if v.contacto < 0.0 and (b.ve or b.a.health < v.hp - 0.5):
			v.contacto = p.transcurrido - v.t
		if b != p.yo and v.contacto < 0.0 and p.yo.vivo == false:
			pass
		var q: Vector3 = b.pos()
		pisado[_celda(q)] = float(pisado.get(_celda(q), 0.0)) + dt
		if quien == "quieto" and b == p.yo:
			continue
		var quiere: bool = b.ri < b.ruta.size() and not b.ve and b._cubre_t <= 0.0
		if quiere and q.distance_to(ultimo.get(b, Vector3.INF)) < 0.5:
			quieto_t[b] = float(quieto_t.get(b, 0.0)) + dt
			if quieto_t[b] > 5.0 and quieto_t[b] - dt <= 5.0:
				trab.append("%s (%.1f %.1f %.1f)" % [b.nombre, q.x, q.y, q.z])
		else:
			quieto_t[b] = 0.0
			ultimo[b] = q
	# dos del mismo equipo parados uno adentro del otro
	for i in p.gente.size():
		var x = p.gente[i]
		for j in range(i + 1, p.gente.size()):
			var y = p.gente[j]
			if x.vivo and y.vivo and p.equipos() and x.eq == y.eq and x.ri >= x.ruta.size() and y.ri >= y.ruta.size() and x.pos().distance_to(y.pos()) < 0.4:
				juntos += dt
	# ---- lo que se disputa
	var alguna := false
	var alguna_d := false
	for z in p.zonas_vivas():
		if not zonas.has(z.id):
			zonas[z.id] = {"tomas": 0, "disputa": 0.0, "gente": 0.0, "viva": 0.0, "cerco": 0.0}
		var k: Dictionary = zonas[z.id]
		k.viva += dt
		var n1 := 0
		var n2 := 0
		var c1 := 0
		var c2 := 0
		var rr := Rect2(z.rect[0], z.rect[1], z.rect[2] - z.rect[0], z.rect[3] - z.rect[1]).grow(6.0)
		for b in p.gente:
			if p.en_zona(b, z):
				if b.eq == 1: n1 += 1
				else: n2 += 1
			if b.vivo and rr.has_point(Vector2(b.pos().x, b.pos().z)) and absf(b.pos().y - z.y) < 1.4:
				if b.eq == 1: c1 += 1
				else: c2 += 1
		if n1 + n2 > 0 and c1 > 0 and c2 > 0:                                # hay alguien adentro y un rival a menos de 6 m: se está peleando por ella
			k.cerco += dt
			alguna = true
		if n1 + n2 > 0: k.gente += dt
		if n1 > 0 and n2 > 0:
			k.disputa += dt
			alguna_d = true
	pz.viva += dt * int(not p.zonas_vivas().is_empty())
	pz.pelea += dt * int(alguna)
	pz.dos += dt * int(alguna_d)
	for z in p.zonas:
		var de: int = _duenio.get(z.id, z.duenio)
		if z.duenio != de:
			if z.duenio != 0 and zonas.has(z.id):
				zonas[z.id].tomas += 1
			_duenio[z.id] = z.duenio
		elif not _duenio.has(z.id):
			_duenio[z.id] = z.duenio
	if p.maletin is Dictionary and not p.maletin.is_empty():
		var l = p.maletin.get("lleva")
		if l == null: mal.suelto += dt
		else:
			mal.lleva += dt
			mal.eq[l.eq] = float(mal.eq.get(l.eq, 0.0)) + dt
	if p.equipos():
		var li := signi(int(p.puntos[1]) - int(p.puntos[2]))
		if li != 0 and li != lider:
			cambios += int(lider != 0)
			lider = li

# ------------------------------------------------------------------------------------------------ cuentas

static func _med(l: Array, k := 0.5) -> float:
	if l.is_empty():
		return -1.0
	l.sort()
	return snappedf(l[mini(int(l.size() * k), l.size() - 1)], 0.1)

func _anotar(clave: String, mapa: String, tam: String, vari: String, modo: String, n: int, seg: float, cpu: float) -> void:
	for b in vidas:
		lista.append(vidas[b])
	var dur: float = maxf(p.transcurrido, 1.0)
	var gn: int = p.gente.size()
	var vuel: Array = lista.filter(func(v): return not v.ini)
	var pronto := func(l: Array) -> Array: return l.filter(func(v): return v.vida >= 0.0 and v.vida < PRONTO)
	var primero := []
	for v in lista:
		if v.t < 1.0 and v.contacto >= 0.0:
			primero.append(v.contacto)
	var con := func(l: Array) -> Array: return l.map(func(v): return v.contacto if v.contacto >= 0.0 else (dur - v.t if v.vida < 0.0 else v.vida)).filter(func(x): return x > 0.05)
	# lugares que se repiten: el propio (menos de 6 m de donde había vuelto o caído la vez anterior) y el de todos (el sector más usado de cada equipo)
	var repite := 0
	var ult := {}
	var porsec := {}
	for x in ap:
		if ult.has(x[0]) and (ult[x[0]] as Vector3).distance_to(x[2]) < 6.0:
			repite += 1
		ult[x[0]] = x[2]
		var ks := "%d %s" % [x[1] if p.equipos() else 0, _celda(x[2])]
		porsec[ks] = int(porsec.get(ks, 0)) + 1
	var mas := 0
	for ks in porsec:
		mas = maxi(mas, porsec[ks])
	var mio: Array = lista.filter(func(v): return v.yo)
	var tabla := []
	for b in p.gente:
		tabla.append([b.eq, b.bajas, b.muertes])
	var ord: Array = p.gente.map(func(b): return b.bajas)
	ord.sort()
	r = {"clave": clave, "mapa": mapa, "tam": tam, "var": vari, "modo": modo, "n": n, "quien": quien, "seg": snappedf(dur, 0.1), "fin": not fin.is_empty(), "gano": int(fin.get("equipo", -1)) if not fin.is_empty() else -1,
		"base1": "B" if clave.ends_with("x") else "A", "p1": int(p.puntos[1]), "p2": int(p.puntos[2]), "meta": float(p.cfg.meta), "min": float(p.cfg.min), "cambios": cambios,
		"bajas": bajas.size(), "bpm": snappedf(bajas.size() * 60.0 / dur, 0.1), "bpmj": snappedf(bajas.size() * 60.0 / dur / gn, 0.01),
		"max_bajas": ord.back(), "med_bajas": ord[ord.size() / 2],
		"primer": _med(primero, 0.0), "primer_med": _med(primero), "vuelta": _med(con.call(vuel)), "vuelta90": _med(con.call(vuel), 0.9),
		"apariciones": vuel.size(), "r15": pronto.call(vuel).size(), "r15_sin_ver": pronto.call(vuel).filter(func(v): return v.sin_ver).size(),
		"lo_ven": vuel.filter(func(v): return v.lo_ven > 0).size(), "encima": vuel.filter(func(v): return v.cerca < 10.0).size(),
		"ini_ven": lista.filter(func(v): return v.ini and v.lo_ven > 0).size(), "ini_n": lista.filter(func(v): return v.ini).size(),
		"inmunes": vuel.filter(func(v): return v.get("inmune", false)).size(), "repite": repite, "sector_top": snappedf(float(mas) / maxf(ap.size(), 1.0), 0.01), "lugares": porsec.size(),
		"sectores": sect.size(), "pisados": sect.keys().filter(func(k): return pisado.get(k, 0.0) > 0.5).size(), "trabados": trab,
		"yo": {"vidas": mio.size(), "bajas": p.yo.bajas, "muertes": p.yo.muertes, "r15": pronto.call(mio.filter(func(v): return not v.ini)).size(), "vuelta": _med(con.call(mio.filter(func(v): return not v.ini))),
			"vida": _med(mio.filter(func(v): return v.vida >= 0.0).map(func(v): return v.vida)), "primer": mio[0].contacto if not mio.is_empty() else -1.0},
		"zonas": zonas, "pz": pz, "juntos": snappedf(juntos, 0.1), "rondas": rondas, "maletin": mal, "tabla": tabla, "cpu": snappedf(cpu, 0.1), "codigo": OS.get_environment("CODIGO")}
	if p.has_method("medir"):
		r["extra"] = p.medir()
	for k in zonas:
		for j in ["disputa", "cerco", "gente", "viva"]:
			zonas[k][j] = snappedf(zonas[k][j], 0.1)
	var f := FileAccess.open(salida, FileAccess.READ_WRITE) if FileAccess.file_exists(salida) else FileAccess.open(salida, FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify(r))
	f.close()
	print("MEDIDA %s · %.0f s · %d-%d · bajas/min %.1f · primer %.0f · vuelta %.0f · R15 %d/%d · lo ven %d · repite %d · trabados %d · cpu %.0f" % [clave, dur, r.p1, r.p2, r.bpm, r.primer, r.vuelta, r.r15, r.apariciones, r.lo_ven, r.repite, trab.size(), cpu])
