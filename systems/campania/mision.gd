extends "res://systems/modes/incursion.gd"
## UNA MISIÓN DE LA CAMPAÑA (docs/CAMPANIA.md). Usa el motor de la extracción (cuerpos, botín, puertas, luces, sonido con lugar) con otro guion: Oliver y Alex entran callados y los
## mercenarios aparecen POR TRAMOS (capitulo1.gd · GENTE): sólo están los del lugar donde se juega; los cuerpos son siempre los mismos dieciséis. Acá se decide:
##   · los pasos y los puntos de control (`_paso_*`, `reintentar`)
##   · la alarma, los refuerzos y cuándo se calma
##   · lo que Alex dice: se adelanta a lo que el jugador está por hacer (`_anticipa`), canta lo que ve y elige al otro cuando son dos
##   · que Alex y Oliver caen heridos y se levantan uno al otro
## Entra con equipo de la misión (prestado.gd): lo del jugador queda guardado y no se gana ni se pierde nada. Sin class_name (paquete de código).

signal cambio_paso(i: int)
signal cayo_oliver                                   ## se terminó este intento

const CAP := preload("res://systems/campania/capitulo1.gd")
const VOCES := preload("res://systems/campania/voces.gd")
const MERC := preload("res://systems/campania/mercenario.gd")
const COMPA := preload("res://systems/campania/companero.gd")
const TREN := preload("res://systems/campania/tren_pasa.gd")
const MANO_M := preload("res://systems/campania/mano_mision.gd")
const TENSION := preload("res://systems/campania/tension.gd")
const CUERPOS := 15                                  ## mercenarios a la vez, como mucho (los cuerpos se reusan)
const ACTIVOS := 7                                   ## animados a la vez
const GUARDADO := "user://campania.json"
const KIT := {"n": "MISIÓN", "t": "", "arma": "m4a1", "pistola": "pistol_1", "puesto": ["helmet_3", "noche_1", "vest_3", "belt_3", "bolsa_3", "pack_3", "oidos_1", "ojos_1", "cara_1", "cuello_4"]}
const PZ_FUSIL := {"mira": "mira_term", "mira2": "mira_resp", "boca": "silenciador", "laser": "laser_v", "abajo": "grip_v", "culata": "culata_amort"}
const PZ_PISTOLA := {"boca": "silenciador_c", "laser": "laser_p", "mira": "mira_rmr"}

var voces
var alex = null
var paso := -1
var andando := false                                ## ya se abrió el telón
var pasos: Array = CAP.PASOS
var caidos: Array = []                               ## [{b, p, visto}] mercenarios que quedaron en el piso
var sabido := Vector3.INF                            ## dónde creen los mercenarios que está
var sabido_t := -99.0
var dureza := 1.0
var intocable := false                               ## cine o recién vuelto: nadie lo nota
var tren = null
var usables: Array = []                              ## [{p, tx, r, fn}] lo que se puede usar en este paso (mano_mision.gd)
var veces_alarma := 0
var intentos := 0
var tension
var estado_oliver := ""                              ## "" · caido
var _mercs: Array = []
var _faltan: Array = []                              ## puestos del tramo que todavía no salieron
var _tramo := 0
var _busca := 0.0                                   ## > 0: están buscando (s que faltan para que desistan)
var _refuerzo_t := 0.0
var _olas := 0
var _foto := {}                                      ## cómo estaba el equipo en el punto de control
var _t5 := 0.0
var _dichos := {}
var _levanta := 0.0
var _caido_t := 0.0
var _ayudas := 1                                     ## veces que Alex lo puede levantar hasta el próximo punto de control
var _alex_t := 0.0
var _peligro = null                                  ## el mercenario que más preocupa
var _peligro_t := 0.0
var _frenado := 0.0                                  ## Alex le dijo que espere (y hasta cuándo vale)
var _frenado_a = null
var _mira_a = null                                   ## a quién apunta el jugador
var _mira_s := 0.0
var _parado_s := 0.0
var _hablo_ruta := 0.0

# ------------------------------------------------------------------------------------------------ armado

func preparar(j) -> void:
	juego = j
	mapa = j.map
	torre = mapa
	sin_premio = true
	cfg = {"n": CAP.NOMBRE, "que": "", "corto": "CAMPAÑA", "meta": 0, "equipos": false}
	_rng.randomize()
	contrato = [4, 29, CUERPOS, 60, 1.0, CAP.NOMBRE]
	tiempo = 5999.0
	dura = tiempo
	nav = torre.nav
	dia = {"oscuro": 0.0}
	botin = BOTIN.new(torre, torre.semilla * 31 + 7, 1.0)
	botin.dia = DIA.hoy()
	botin.municion = ["556", "9x19", "762x39"]
	encargos = ENCARGOS.new(self)
	torre.quien_tiene = _tiene
	torre.cambio_piso.connect(_cambio_piso)
	torre.abrio_llave.connect(_abrio_llave)
	NoiseBus.heard.connect(_ruido)
	voces = VOCES.new()
	tension = TENSION.new()
	tension.m = self
	var g := leer()
	if int(g.get("paso", 0)) > 0 and not j.has_meta("desde_cero"):
		paso = int(g.paso)

static func leer() -> Dictionary:
	if not FileAccess.file_exists(GUARDADO):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(GUARDADO))
	return d if d is Dictionary else {}
static func anotar_en(d: Dictionary) -> void:
	var f := FileAccess.open(GUARDADO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

## El equipo de la misión: fusil con silenciador, mira de aumento con punto rojo encima, láser que sólo se ve con el visor; los colores de la ropa, los del jugador.
func equipar(p) -> void:
	LLEVAR.desplegar(p)
	for s in p.weapons:
		var w: Firearm = p.weapons[s]
		PZ.poner(w, PZ.limpias(w.id, PZ_FUSIL if s == "primary" else PZ_PISTOLA))
		_armas_ini.append(w.id)
	for x in [["inj_adrenaline", 1], ["analgesico", 1], ["g_smoke", 1]]:
		LLEVAR.guardar(p, x[0], x[1])
	EQUIPO.vestir(p, EQUIPO.de_perfil())
	p.laser_ir = true
	equipado = true

func armar(jugador) -> void:
	add_child(voces)
	add_child(tension)
	await voces.cargar(juego.respiro)
	director = DIRECTOR.new(self)
	director.padron = false
	yo = HUMANO.new()
	yo.a = jugador
	yo.m = self
	yo.nav = nav
	yo.torre = torre
	yo.es_jugador = true
	yo.nombre = "OLIVER"
	yo.eq = 1
	yo.q = RIV.rasgos("tactico", _rng)
	yo.esc = ESC.new(self)
	yo.esc.l = [yo]
	jugador.team = 1
	jugador.damaged.connect(_golpe_a_oliver)
	jugador.shot_fired.connect(_tiro_oliver)
	gente.append(yo)
	heli = HELI.new()
	heli.torre = torre
	torre.add_child(heli)
	mano = MANO_M.new()
	mano.inc = self
	mano.torre = torre
	torre.add_child(mano)
	_medir_interes()
	for s in torre.insts:
		if s.mod.d.has("salida") and str(s.mod.d.salida.id) == "tren":
			tren = TREN.new()
			tren.poner(self, s)
			torre.add_child(tren)
	alex = COMPA.new()
	_vestir_de(alex, "ALEX", 1, "m4a1", {"mira": "mira_holo", "mira2": "resp_solar", "boca": "silenciador", "laser": "laser_v", "abajo": "grip_a"}, "std",
		["helmet_3", "noche_1", "vest_3", "belt_3", "bolsa_3", "pack_1", "oidos_1", "ojos_5", "cara_3", "cuello_4", "ingle_2"], "negro")
	await juego.respiro()
	alex.destreza(9)
	alex.a.max_health = 150.0
	alex.a.health = 150.0
	alex.a.laser_ir = true
	alex.a.damaged.connect(_golpe_a_alex)
	alex.a.add_collision_exception_with(jugador)
	jugador.add_collision_exception_with(alex.a)
	_letras = ""
	for q in "abcm" + "abrc" + "hcab" + "cmar":                      # quién le toca a cada uno: una voz por cabeza, y nunca dos iguales seguidas
		if voces.tiene("merc_%s.rutina" % q) and not _letras.ends_with(q):
			_letras += q
	const ARMAS := ["ak47", "ar2_3", "m16", "mp5_1", "ak47", "shotgun_1", "ar_5", "smg_3"]
	const TELAS := ["oliva", "coyote", "multi", "desierto", "oliva", "tigre", "gris", "bosque"]
	for i in CUERPOS:
		var b = MERC.new()
		var pz := {"mira": "mira_punto"} if i % 3 == 0 else {}
		if i % 2 == 0:
			pz["lado"] = "linterna"
		b.letra = _letras[i % _letras.length()]
		_vestir_de(b, "MERCENARIO", 2, ARMAS[i % ARMAS.size()], PZ.limpias(ARMAS[i % ARMAS.size()], pz), "std", [["helmet_1", "gorro_1", "helmet_5", "gorro_3"][i % 4], ["vest_1", "vest_2", "vest_2"][i % 3], "belt_2", "bolsa_2",
			["pack_1", "pack_5", "pack_1"][i % 3], ["cara_1", "cara_3", "cara_2", ""][(i * 3 + 1) % 4], ["", "oidos_1", ""][i % 3]], TELAS[i % TELAS.size()])
		b.nombre = "MERCENARIO"
		b.destreza(4 + i % 3)
		b.a.damaged.connect(b.recibio)
		_mercs.append(b)
		_afuera(b)
		await juego.respiro()
	for k in torre._pisos.size():
		for s in torre.planta(k):
			HUMANO.prometer(self, torre, s)
			SALAS.cuartos(s)
		await juego.respiro()
	paso = clampi(paso, -1, pasos.size() - 1)
	botin.soltar(_piso(CAP.PASOS[4].p), [["tarjeta_boveda", 1]])
	_poner(alex, _junto(_lugar_punto()))

func _vestir_de(b, nom: String, eq: int, arma: String, pz: Dictionary, bala: String, ropa: Array, tela: String) -> void:
	b.m = self
	b.nav = nav
	b.torre = torre
	b.nombre = nom
	b.eq = eq
	b.perso = "tactico"
	b.q = RIV.rasgos("tactico", _rng)
	b.q.huye = 0.0
	b.q.codicia = 0.0
	b.grado = EQ.NORMAL if eq == 2 else EQ.VETERANO
	b.arma = arma
	b.piezas = pz
	b.bala = bala
	b.meds = _rng.randi_range(1, 2)
	b.gran = 1 if _rng.randf() < 0.35 else 0
	b.esc = ESC.new(self, "tactico")
	b.esc.l = [b]
	var q := {"pack": null, "belt": null, "helmet": null, "vest": null, "extra": []}
	for id in ropa:
		if id != "":
			var k: String = Gear.def(id).kind
			var z := Gear.piece(id)
			z["col"] = tela
			if q.has(k):
				q[k] = z
			else:
				q.extra.append(z)
	b.set_meta("equipo", q)
	b.set_meta("tela", tela)
	gente.append(b)
	_crear_cuerpo(b)
	_ponerle(b, tela)

func _tela_de(b) -> String:
	return str(b.get_meta("tela", "negro"))

func _ponerle(b, t: String) -> void:
	var q: Dictionary = b.get_meta("equipo")
	b.a.armor.clear()
	var l: Array = ([q.helmet, q.vest, q.pack, q.belt] + q.extra).filter(func(k): return k != null)
	for k in l:
		k["dur"] = Gear.def(str(k.id)).get("dur", 0.0)
		if PROTE.frena(k) and (b == alex or str(Gear.def(str(k.id)).kind) == "vest"):      # a la cabeza, cae: el que se acercó callado se lo ganó
			b.a.armor[str(Gear.def(str(k.id)).kind)] = k
	EQUIPO.vestir(b.a, EQUIPO.de_piezas(l, t), t)

func cargar_arma(b) -> void:
	super.cargar_arma(b)
	PZ.poner(b.a.weapons.primary, b.piezas)
	b.a.weapons.primary.mag = b.a.weapons.primary.mag_cap()

func _piso(p: Vector3) -> Vector3:
	return nav.punto(maxi(nav.cerca(p), 0))

## Al lado de `p` pero no encima (Alex, al empezar y al volver a un punto de control).
func _junto(p: Vector3) -> Vector3:
	var mejor := _piso(p)
	for i in 24:
		var w := _piso(nav.al_lado(p, 1.9))
		if absf(w.y - p.y) < 0.4 and w.distance_to(p) > mejor.distance_to(p):
			mejor = w
			if w.distance_to(p) > 1.2:
				break
	return mejor

func _lugar_punto() -> Vector3:
	return _piso(CAP.PUNTOS[clampi(paso, 0, CAP.PUNTOS.size() - 1)].p)

func lugar_jugador() -> Array:
	var q: Dictionary = CAP.PUNTOS[clampi(paso, 0, CAP.PUNTOS.size() - 1)]
	return [_piso(q.p), q.a]

## Lo llama hud_mision.gd cuando se abre el telón.
func empezar() -> void:
	andando = true
	_de_punta = paso <= 0
	_ponerse_en(maxi(paso, 0))

var _de_punta := false                                ## la hizo entera, sin entrar por la mitad: sólo así cuenta para «tu mejor vez»
var _al_empezar := [0, 0]                            ## alarmas e intentos cuando arrancó este paso
func _ponerse_en(n: int) -> void:
	if n > paso and paso >= 0 and int(_al_empezar[1]) == intentos:      # pasó limpio: los que siguen están más despiertos. Con alarmas, un respiro. Nunca les dice dónde está el jugador
		dureza = minf(dureza + 0.06, 1.25) if int(_al_empezar[0]) == veces_alarma else maxf(dureza - 0.04, 0.75)
	_al_empezar = [veces_alarma, intentos]
	paso = n
	usables.clear()
	_faltan = []
	_ayudas = 1
	_sacar_foto()
	anotar_en(leer().merged({"paso": n, "cap": 1, "max": maxi(n, int(leer().get("max", 0)))}, true))
	_llamar_tramo(int(pasos[n].tramo))
	cambio_paso.emit(n)
	call("_paso_" + str(pasos[n].id))

# ------------------------------------------------------------------------------------------------ la gente, por tramos

func _llamar_tramo(t: int) -> void:
	_tramo = t
	for g in CAP.GENTE.get(t, []):
		_faltan.append({"g": g, "t": t})

## Un grupo por vez: primero se levantan los cuerpos (fuera de la vista) y después se paran en su puesto, siempre lejos o tapados.
func _salir() -> void:
	if _faltan.is_empty():
		return
	var f: Dictionary = _faltan[0]
	var l: Array = f.g.g
	var libres := _libres()
	if libres.size() < l.size():
		return
	for r in l:
		var p: Vector3 = r[0][0]
		if _a_la_vista(p + Vector3.UP) and p.distance_to(yo.pos()) < 45.0 or p.distance_to(yo.pos()) < 9.0:
			_faltan.push_back(_faltan.pop_front())
			f.n = int(f.get("n", 0)) + 1
			if int(f.n) > 40:                              # el jugador ya está encima: ese grupo no sale
				_faltan.erase(f)
			return
	_faltan.pop_front()
	if str(f.g.id) == "archivo_p":                                # la escena de las cocheras: el brasileño y el argentino
		for q in ["c", "r"]:
			for b in libres:
				if b.letra == q:
					libres.erase(b)
					libres.push_front(b)
					break
	var g := []
	for i in l.size():
		var b = libres[i]
		_levantar_a(b)
		g.append(b)
	var esc = ESC.new(self, "tactico")
	esc.l = g
	for i in l.size():
		var b = g[i]
		b.esc = esc
		b.tramo = int(f.t)
		var ro := []
		for q in l[i]:
			ro.append([_piso(q[0]), q[1]])
		b.puesto(ro, (g[1 - i] if bool(f.g.get("par", false)) and g.size() == 2 else null))
		b.set_meta("grupo", str(f.g.id))
		b.set_meta("apodo", {"archivo_p": "pelado", "hall": "rubio"}.get(str(f.g.id), "") if i == 0 else "")
		_poner(b, ro[0][0])
		_dormir(b)
		if _busca > 0.0:
			b.enterado()

func _libres() -> Array:
	var r := []
	for b in _mercs:
		if b.afuera:
			r.append(b)
	if r.size() >= 2:
		return r
	var o := []                                                 # los que quedaron atrás: cuerpos viejos y rondas de un tramo anterior, lejos y sin nadie mirando
	for b in _mercs:
		if not b.afuera and not _a_la_vista(b.pos() + Vector3.UP * 0.5):
			var d: float = b.pos().distance_to(yo.pos()) if b.a.global_position.y > -50.0 else 999.0
			if (not b.vivo and (d > 12.0 or float(b.get_meta("cuerpo_t", 0.0)) < 0.0)) or (b.vivo and int(b.tramo) < _tramo and d > 30.0 and b.est == "calma"):
				o.append([d, b])
	o.sort_custom(func(x, y): return x[0] > y[0])
	for x in o:
		_afuera(x[1])
		x[1].est = "afuera"
		r.append(x[1])
		if r.size() >= 2:
			break
	return r

func _levantar_a(b) -> void:
	b.a.process_mode = Node.PROCESS_MODE_INHERIT
	b.a.revivir(b.pos())
	b.a.protegido = 0.0
	b.meds = _rng.randi_range(1, 2)
	b.bolsa = []
	_ponerle(b, _tela_de(b))
	if not b.arma_al_dia():
		b._armarse(b.arma)
	b.a.weapons.primary.mag = b.a.weapons.primary.mag_cap()

func foco(b) -> Vector3:
	if b == alex or b == yo:
		return super.foco(b)
	if b.est != "alarma":
		if not b.ronda.is_empty() and b.ronda[b.ri_r][1] != Vector3.INF:
			return b.ronda[b.ri_r][1]
		return b.foco_de()
	return super.foco(b)

func rivales(b) -> Array:
	var r := super.rivales(b)
	if intocable or b.eq == 2 and estado_oliver != "":
		r = r.filter(func(o): return o != yo)
	if b.eq == 2:
		r = r.filter(func(o): return o != alex or not alex.caido)
	return r

func avisar(b, quien) -> void:
	if b.eq == 2:
		sabido = quien.pos()
		sabido_t = transcurrido
		_busca = maxf(_busca, 26.0)
	super.avisar(b, quien)

func cayo_cerca(_b, _quien) -> void:
	pass

func _ruido(donde: Vector3, fuerza: float, quien) -> void:
	var eq := (quien as Actor).team if quien is Actor else 0
	for o in gente:
		if o != yo and o.vivo and not o.afuera and o.a != quien and o.eq != eq:
			o.oir_de(donde, fuerza, quien)
	if yo != null and yo.a != quien:
		_oye_el_jugador(donde, fuerza, "tiro" if fuerza > 28.0 else ("puerta" if fuerza >= 9.0 and not (quien is Actor and absf(quien.noise_level - fuerza) < 0.01) else "paso"), quien)

## Cuánto tapa el ruido lo que está pasando (0 … 1): el tren.
func tapa() -> float:
	return tren.sonido if tren != null else 0.0

# ------------------------------------------------------------------------------------------------ alarma

func en_alarma() -> bool:
	return _busca > 0.0

# ------------------------------------------------------------------------------------------------ lo que se gritan

var _letras := "abc"
var _grito_t := 6.0                                  ## s hasta el próximo grito: uno por vez para todos, y nunca seguidos
var _bajas_t: Array = []                             ## cuándo cayó cada uno, en la pelea
func _gritos(dt: float) -> void:
	_grito_t -= dt
	for b in _mercs:                                         # al que tenía a la vista se le fue
		if b.vivo and b.est == "alarma":
			if b.ve:
				b.set_meta("lo_tenia", 0.0)
			elif b.has_meta("lo_tenia"):
				b.set_meta("lo_tenia", float(b.get_meta("lo_tenia")) + dt)
				if float(b.get_meta("lo_tenia")) > 1.6:
					b.remove_meta("lo_tenia")
					if _grito_t < 3.0 and b.dice("perdio", 14.0):
						_grito_t = 5.0
						return
	if _grito_t > 0.0:
		return
	_bajas_t = _bajas_t.filter(func(t): return transcurrido - t < 18.0)
	var l := _mercs.filter(func(b): return b.vivo and not b.afuera and b.est == "alarma" and b._grito <= 0.0 and b.pos().distance_to(yo.pos()) < 45.0)
	if l.is_empty():
		_grito_t = 2.0
		return
	var b = l[_rng.randi() % l.size()]                       # cualquiera: el que pelea y el que viene corriendo desde otra sala, que se oye a través de la pared
	_grito_t = _rng.randf_range(6.0, 10.0)
	var x := _rng.randf()
	if _bajas_t.size() >= 3 and b.dice("acribillan", 30.0):
		return
	if b.ve and b.blanco == yo and x < 0.25 and b.dice("suerte", 60.0):
		return
	if x < 0.6:
		b.dice("insulto")
	elif b.ve or b.alerta > 5.0:
		b.dice("grita")
	else:
		b.dice("busca", 9.0)

## Cayó uno en la pelea: lo grita el que lo vio caer. Si era uno con apodo, lo nombra.
func _lo_gritan(b) -> void:
	_bajas_t.append(transcurrido)
	var c = null
	for o in _mercs:
		if o.vivo and not o.afuera and o.est == "alarma" and o.pos().distance_to(b.pos()) < 16.0 and torre.linea(o.ojo(), b.pos() + Vector3(0, 0.6, 0)):
			if c == null or o.pos().distance_to(b.pos()) < c.pos().distance_to(b.pos()):
				c = o
	if c == null:
		return
	get_tree().create_timer(_rng.randf_range(0.5, 1.0), false).timeout.connect(func():
		if fin or not c.vivo or c.est != "alarma":
			return
		var ap := str(b.get_meta("apodo", ""))
		if ap != "" and c.dice("cae_" + ap) or c.dice("cae_uno", 12.0):
			_grito_t = maxf(_grito_t, 5.0))

## `b` terminó de gritar.
func alarma(b) -> void:
	sabido_t = transcurrido
	if sabido == Vector3.INF:
		sabido = b.pos()
	if _busca <= 0.0:
		veces_alarma += 1
		_refuerzo_t = 14.0
		_olas = 0
		_frenado = 0.0
		voces.radio("alex.descubiertos", 2, 0.0)
		ESPACIO.sonar("nf_alarma", b.pos() + Vector3.UP * 2.0, -8.0, 1.0, 0.0)
	_busca = 40.0
	for o in _mercs:
		if o.vivo and not o.afuera and o.pos().distance_to(b.pos()) < 48.0:
			o.enterado()

func _tic_alarma(dt: float) -> void:
	if _busca <= 0.0:
		return
	_busca -= dt
	_gritos(dt)
	var pelean := false
	for b in _mercs:
		if b.vivo and not b.afuera and b.est == "alarma":
			pelean = true
			if b.ve:
				_busca = maxf(_busca, 20.0)
	_refuerzo_t -= dt
	if _refuerzo_t <= 0.0 and _olas < 3 and pelean and _faltan.is_empty():
		_refuerzo_t = 26.0
		_refuerzos()
	if not pelean and _busca > 6.0 and _refuerzo_t > 8.0:
		_busca = 6.0
	if _busca <= 0.0:
		for b in _mercs:
			if b.vivo and not b.afuera and b.est == "alarma":
				b.calmar()
				b.dice("desiste", 5.0)
		sabido = Vector3.INF
		voces.contesta("alex.calma", 1.6)

func _refuerzos() -> void:
	var mejor := Vector3.INF
	var mv := -1.0
	for p in CAP.REFUERZOS:
		if absf(p.y - yo.pos().y) > 1.5 or _a_la_vista(p + Vector3.UP):
			continue
		var d: float = p.distance_to(yo.pos())
		if d > 16.0 and d < 60.0 and (mv < 0.0 or absf(d - 28.0) < mv):
			mv = absf(d - 28.0)
			mejor = p
	var l := _libres()
	if mejor == Vector3.INF or l.size() < 2:
		return
	_olas += 1
	var esc = ESC.new(self, "saco" if _olas > 1 else "tactico")
	l = l.slice(0, 3)
	esc.l = l
	for i in l.size():
		var b = l[i]
		_levantar_a(b)
		b.esc = esc
		b.tramo = _tramo
		b.puesto([[_piso(mejor), Vector3.INF]])
		_poner(b, _piso(nav.al_lado(_piso(mejor), 0.8 + i * 0.9)))
		b.enterado()
	voces.radio("alex.refuerzos", 2, 8.0)

# ------------------------------------------------------------------------------------------------ bajas y heridos

func _murio(b, info: Dictionary) -> void:
	if not b.vivo:
		return
	b.vivo = false
	if b == alex:
		return
	b._grito = -1.0
	voces.corta(b)
	if en_alarma():
		_lo_gritan(b)
	_dejar_cuerpo(b)
	b.esc.cayo(b)
	var por = _de(info.get("shooter"))
	baja.emit(por, b, str(info.get("zone", "")) == "head")
	b.set_meta("cuerpo_t", 60.0)
	caidos.append({"b": b, "p": b.pos(), "visto": false})
	if b.pareja != null and b.pareja.vivo and b.pareja.est == "calma":
		b.pareja._llama = _rng.randf_range(14.0, 30.0)
	if por == yo:
		yo.bajas += 1
		_cayo_uno_mio(b)
	elif por == alex:
		alex.bajas += 1
		if not en_alarma():
			voces.contesta("alex.dos_abajo" if transcurrido - float(_dichos.get("mia", -9.0)) < 2.5 else "alex.abajo", 0.5)

func baja_lejos(b, por) -> void:
	super.baja_lejos(b, por)
	caidos.append({"b": b, "p": b.get_meta("tirado", b.pos()), "visto": false})

## El jugador bajó a uno: Alex tira al suyo, festeja o lo reta.
func _cayo_uno_mio(b) -> void:
	_dichos["mia"] = transcurrido
	if alex.tiro != null and alex.tiro.vivo:
		alex.dispara_ya(_rng.randf_range(0.12, 0.30))
		_frenado = 0.0
		return
	if en_alarma():
		return
	if _frenado > 0.0 and _frenado_a == b:
		_frenado = 0.0
		get_tree().create_timer(2.2, false).timeout.connect(func():
			if not en_alarma() and not fin: voces.radio("alex.te_dije", 1, 25.0))
	elif _dichos.has("espero") and transcurrido - float(_dichos.espero) < 25.0:
		_dichos.erase("espero")
		voces.contesta("alex.bien_visto", 0.7)
	elif _rng.randf() < 0.55:
		voces.contesta("alex.abajo", 0.6)
	elif _rng.randf() < 0.5:
		voces.contesta("oliver.abajo", 0.5)
	_dichos["cuerpo"] = transcurrido

func _golpe_a_oliver(info: Dictionary) -> void:
	INFORME.anotar(golpes, yo.a, info, transcurrido)
	if intocable:
		yo.a.health = maxf(yo.a.health, 1.0)
		return
	if yo.a.health > 0.0:
		return
	if estado_oliver == "caido":
		yo.a.health = 1.0 if _caido_t < 2.5 else yo.a.health
		return
	if _ayudas > 0 and not alex.caido and alex.vivo and str(info.get("type", "")) != "fall":
		_ayudas -= 1
		yo.a.health = 1.0
		_caer(yo)
		estado_oliver = "caido"
		_caido_t = 0.0
		_levanta = 0.0
		voces.radio("oliver.caido", 2, 0.0)
		voces.contesta("alex.aguanta", 0.3)

func _golpe_a_alex(_info: Dictionary) -> void:
	if alex.caido:
		alex.a.health = 1.0
		return
	if alex.a.health <= 0.0:
		alex.a.health = 1.0
		alex.caido = true
		_alex_t = 0.0
		alex.puerta = null
		alex.tiro = null
		_caer(alex)
		voces.radio("alex.me_dieron", 2, 0.0)
		if estado_oliver == "":
			voces.contesta("oliver.voy_por_ti", 0.5)

func _caer(b) -> void:
	var a = b.a
	a.injuries.cerrar_todo()
	a.state = Actor.State.DOWN
	a._down_t = 9999.0
	a.velocity = Vector3.ZERO
	a._action_anim = ""
	a._play("lab_a_cpr_receive", 0.3, 1.0, true)
	Sfx.play("body_fall", a.global_position, -3.0, 1.0, 0.0, a)

## Se levantan uno al otro.
func _tic_heridos(dt: float) -> void:
	if alex.caido:
		if alex.a.state != Actor.State.DOWN:                    # lo reanimó el jugador (c90_actor.revive)
			alex.caido = false
			alex.a.health = maxf(alex.a.health, 60.0)
			alex.ancla = Vector3.INF
			voces.radio("alex.curado", 1, 0.0)
		else:
			_alex_t += dt
			if _alex_t > 22.0 and not en_alarma() and yo.pos().distance_to(alex.pos()) > 25.0 or _alex_t > 70.0 and not en_alarma():
				alex.a._down_t = 0.0                                 # nadie lo fue a buscar y ya pasó todo: se arregla solo
			elif int(_alex_t) % 12 == 11:
				voces.radio("alex.me_dieron", 1, 11.0)
	if estado_oliver != "caido":
		return
	_caido_t += dt
	yo.a._down_t = 9999.0
	if alex.caido or not alex.vivo:
		_terminar_intento()
		return
	var d: float = alex.pos().distance_to(yo.pos())
	if d > 1.5:
		alex.lleva = _piso(nav.al_lado(yo.pos(), 0.9))
		_levanta = 0.0
	else:
		alex.lleva = alex.pos()
		if _levanta == 0.0 and not alex.a.busy():
			alex.a.revive(yo.a)
		_levanta += dt
	if _levanta > 4.0 or yo.a.state != Actor.State.DOWN:
		estado_oliver = ""
		alex.lleva = Vector3.INF
		yo.a._down_t = 0.0
		yo.a.health = maxf(yo.a.health, 55.0)
		yo.a.protegido = 1.5
		voces.contesta("oliver.gracias", 0.3)
	elif _caido_t > 26.0:
		_terminar_intento()

func murio_jugador(info: Dictionary) -> void:
	if fin or not yo.vivo:
		return
	var por = _de(info.get("shooter"))
	baja.emit(por, yo, str(info.get("zone", "")) == "head")
	_terminar_intento()

func _terminar_intento() -> void:
	if not yo.vivo:
		return
	yo.vivo = false
	yo.muertes += 1
	estado_oliver = ""
	voces.calla()
	voces.radio("alex.oliver_contesta", 2, 0.0)
	get_tree().create_timer(1.6, true, false, true).timeout.connect(func(): cayo_oliver.emit())

# ------------------------------------------------------------------------------------------------ punto de control

func _sacar_foto() -> void:
	var p = yo.a
	_foto = {"layout": p.layout.duplicate(true), "items": p.inventory.items.duplicate(true), "gren": p.grenades.duplicate(true), "armor": {}, "mags": {}}
	for k in p.armor:
		_foto.armor[k] = float(p.armor[k].dur)
	for s in p.weapons:
		_foto.mags[s] = [p.weapons[s].id, p.weapons[s].mag, PZ.de(p.weapons[s]).duplicate()]
	p.health = maxf(p.health, 70.0)

## Otra vez, desde el último punto de control: el tramo entero vuelve a estar como al llegar.
func reintentar() -> void:
	intentos += 1
	dureza = maxf(dureza - 0.12, 0.75)                       # se le hizo cuesta arriba: tardan un poco más en darse cuenta
	_charla = {}
	_bajas_t.clear()
	alex.vistos.clear()
	alex.veo.clear()
	_cantado.clear()
	voces.calla()
	_busca = 0.0
	sabido = Vector3.INF
	caidos.clear()
	_frenado = 0.0
	golpes.clear()
	for b in _mercs:
		if not b.afuera:
			_afuera(b)
			b.est = "afuera"
	for c in botin.sueltos:
		if c.t == "cuerpo":
			c.items = []
			c.hecho = true
			botin.vaciar(c)
	yo.vivo = true
	estado_oliver = ""
	juego.volver_jugador()
	var p = yo.a
	p.state = Actor.State.GROUND
	for s in _foto.mags:
		var q: Array = _foto.mags[s]
		if not p.weapons.has(s) or p.weapons[s].id != q[0]:
			p.give_weapon(s, q[0])
		PZ.poner(p.weapons[s], q[2])
		p.weapons[s].mag = maxi(int(q[1]), p.weapons[s].mag_cap() / 2)
	p.layout = _foto.layout.duplicate(true)
	p.inventory.items = _foto.items.duplicate(true)
	p.grenades = _foto.gren.duplicate(true)
	for k in _foto.armor:
		if p.armor.has(k):
			p.armor[k].dur = maxf(float(_foto.armor[k]), float(Gear.def(str(p.armor[k].id)).dur) * 0.5)
	EQUIPO.vestir(p, EQUIPO.de_perfil())
	p.laser_ir = true
	REJ.acomodar(p)
	p.equip_now("primary")
	alex.caido = false
	alex.lleva = Vector3.INF
	alex.tiro = null
	alex.puerta = null
	alex.cruce = {}
	alex.ancla = Vector3.INF
	_trato = {}
	_duda_p = {}
	_pidio = false
	alex.a.revivir(alex.pos())
	alex.a.health = alex.a.max_health
	alex.a.laser_ir = true
	if not alex.arma_al_dia():
		alex._armarse(alex.arma)
	_poner(alex, _junto(yo.pos()))
	_ponerse_en(paso)

# ------------------------------------------------------------------------------------------------ los pasos

func _una(k: String) -> bool:
	if _dichos.has("u_" + k):
		return false
	_dichos["u_" + k] = true
	return true

func _paso_estacion() -> void:
	if _una("ini"):
		voces.guion(["oliver.c1_trenes", "alex.c1_pasa_uno", "oliver.c1_arriba", "alex.c1_discuten", ["alex.c1_radios", 0.5], ["alex.c1_recibes", 1.2], "oliver.c1_claro",
			"alex.c1_equipo_dos", "bruno.c1_suerte", ["alex.c1_laser", 0.8], ["oliver.c1_lo_veo", 0.6], ["alex.c1_mercenarios", 1.0], ["alex.avanzamos", 0.6]])

func _paso_cocheras() -> void:
	if _una("coch"):
		voces.guion(["alex.c1_cocheras"])

func _paso_tablero() -> void:
	if _una("cuadro"):
		voces.guion(["alex.c1_cuadro"])
	var g: Vector3 = pasos[2].p
	for s in torre.insts:
		if s.mod.d.has("general"):
			g = s.xf * TREN._v(s.mod.d.general)
	usables.append({"p": g, "tx": "Cortar la luz", "r": 1.7, "fn": func():
		usables.clear()
		ESPACIO.sonar("nf_corte", g + Vector3.UP, 2.0, 1.0, 9.0, yo.a)
		torre.cortar_luz(99999.0, true)
		voces.calla()
		voces.guion([["oliver.c1_luz_fuera", 0.6], ["alex.c1_ventaja", 0.5]])
		var l := _mercs.filter(func(b): return b.tranquilo())
		l.sort_custom(func(x, y): return x.pos().distance_to(yo.pos()) < y.pos().distance_to(yo.pos()))
		for i in mini(l.size(), 3):
			var b = l[i]
			get_tree().create_timer(1.6 + i * 1.7, false).timeout.connect(func():
				if b.tranquilo():
					b.dice("sin_luz")
					if i == 0:
						b.dudar(_piso(g), 1.6))
		_ponerse_en(3)})

func _paso_armeria() -> void:
	if torre.apagon <= 0.0:
		torre.cortar_luz(99999.0, true)

func _paso_tarjeta() -> void:
	if torre.apagon <= 0.0:
		torre.cortar_luz(99999.0, true)
	if _una("armeria"):
		voces.guion(["alex.c1_armeria"])

func _paso_salida() -> void:
	if torre.apagon <= 0.0:
		torre.cortar_luz(99999.0, true)
	if yo.a.inventory.count("tarjeta_boveda") <= 0:
		LLEVAR.guardar(yo.a, "tarjeta_boveda", 1)
	if _una("tarjeta"):
		voces.guion(["oliver.c1_tarjeta", "alex.c1_clave"])

## ¿Se cumplió el paso?
func _mirar_paso() -> void:
	if paso < 0 or not yo.vivo or estado_oliver != "":
		return
	var q: Dictionary = pasos[paso]
	var w: Vector3 = yo.pos()
	var cerca: bool = absf(w.y - q.p.y) < 1.6 and Vector2(w.x - q.p.x, w.z - q.p.z).length() < float(q.r)
	match str(q.id):
		"estacion":
			_la_columna()
			if cerca and _una("escalera"):
				voces.radio("alex.c1_escalera", 1, 0.0)
			if w.y > 5.8:
				_ponerse_en(1)
		"cocheras":
			if cerca or (w.y > 5.0 and w.z < 12.6 and w.x < -4.0 and w.x > -30.0):
				_ponerse_en(2)
		"tablero":
			if w.distance_to(q.p) < 7.0 and _una("corta") and not usables.is_empty():
				voces.radio("alex.c1_corta", 1, 0.0)
		"armeria":
			if not en_alarma() and _una_pareja_a_la_vista() and _una("cruce"):
				voces.radio("alex.c1_cruce", 1, 0.0)
			if cerca or (w.x > 30.6 and w.z < 12.0):
				_ponerse_en(4)
		"tarjeta":
			if yo.a.inventory.count("tarjeta_boveda") > 0:
				_ponerse_en(5)
		"salida":
			if (cerca or w.y > 9.0) and not en_alarma():
				_ganar()
			elif cerca:
				voces.radio("alex.refuerzos", 1, 10.0)

## El de la columna: el tren tapa el tiro.
func _la_columna() -> void:
	var b = null
	for o in _mercs:
		if o.vivo and not o.afuera and str(o.get_meta("grupo", "")) == "columna":
			b = o
	if b == null or en_alarma() or tren == null:
		return
	if yo.pos().distance_to(b.pos()) < 27.0 and torre.linea(yo.ojo(), b.pecho()) and _una("anden"):
		voces.calla()
		voces.guion(["alex.c1_anden", "alex.c1_tren", ["", 0.2, tren.pasar]])
		_frenado = 24.0
		_frenado_a = b
	elif _dichos.has("u_anden") and tren.sonido > 0.85 and _una("tren_ahora"):
		_frenado = 0.0
		_dichos["espero"] = transcurrido
		voces.radio("alex.c1_tren_ahora", 2, 0.0)

func _una_pareja_a_la_vista() -> bool:
	for b in _mercs:
		if b.tranquilo() and b.pareja != null and b.pareja.vivo and b.pos().distance_to(yo.pos()) < 22.0 and torre.linea(yo.ojo(), b.pecho()):
			return true
	return false

func _ganar() -> void:
	if fin or intocable:
		return
	intocable = true
	voces.calla()
	voces.guion(["dante.c1_azotea", ["alex.c1_fin", 0.6], ["", 1.0, func():
		fin = true
		var g := leer()
		g["paso"] = 0
		g["hechos"] = ((g.get("hechos", []) as Array).filter(func(x): return int(x) != 1) + [1])
		var me: Dictionary = g.get("mejor", {})
		if veces_alarma * 10000 + transcurrido < (float(me.alarmas) * 10000 + float(me.seg) if not me.is_empty() else INF) and _de_punta:
			g["mejor"] = {"seg": int(transcurrido), "bajas": yo.bajas, "alarmas": veces_alarma}
		anotar_en(g)
		termino.emit({"res": "extraido", "segundos": int(transcurrido), "bajas": yo.bajas, "alex": alex.bajas, "alarmas": veces_alarma, "intentos": intentos})]])

# ------------------------------------------------------------------------------------------------ lo que dice Alex

## Dónde está lo que preocupa ahora (para que Alex se cubra y apunte): el mercenario más cercano que alguno de los dos ve, o el último ruido.
func amenaza() -> Vector3:
	if _peligro != null and _peligro.vivo and not _peligro.afuera and transcurrido - _peligro_t < 6.0:
		return _peligro.pos()
	return Vector3.INF

func alex_oye(donde: Vector3, fuerza: float, quien) -> void:
	if not quien is Actor or fuerza > 28.0 or paso < 0:
		return
	var b = _de(quien)
	if b == null or b.eq != 2 or not b.vivo or torre.linea(yo.ojo(), b.pecho()):
		return
	if alex.pos().distance_to(donde) < fuerza * 1.2 and _t_sin(10.0):
		if voces.radio("alex.oigo", 0, 22.0):
			_peligro = b
			_peligro_t = transcurrido

func _t_sin(s: float) -> bool:
	if transcurrido - float(_dichos.get("hablo", -99.0)) < s:
		return false
	_dichos["hablo"] = transcurrido
	return true

func _anticipa(dt: float) -> void:
	_frenado = maxf(_frenado - dt, 0.0)
	if alex.caido or estado_oliver != "" or paso < 0 or intocable:
		return
	var p = yo.a
	var o: Vector3 = yo.ojo()
	var fw: Vector3 = p.fire_dir()
	var ven := []                                               # los que alguno de los dos tiene a la vista, de frente: [distancia, quién, lo ve el jugador]
	var apunta = null
	var ma := 0.9975
	for b in _mercs:
		if not b.vivo or b.afuera or absf(b.pos().y - yo.pos().y) > 3.0:
			continue
		var d: float = b.pos().distance_to(yo.pos())
		if d > 34.0:
			continue
		var k: float = (b.pecho() - o).normalized().dot(fw)
		var lo_veo: bool = k > 0.3 and (torre.linea(o, b.pecho()) or torre.linea(o, b.ojo()))
		if not lo_veo and not alex.lo_vio(b, 0.6):
			continue
		ven.append([d, b, lo_veo])
		if lo_veo and k > (ma if d > 6.0 else 0.985):
			ma = maxf(k, ma)
			apunta = b
	ven.sort_custom(func(x, y): return x[0] < y[0])
	if not ven.is_empty():
		_peligro = ven[0][1]
		_peligro_t = transcurrido
	if en_alarma():
		_trato = {}
		_en_pelea(dt, ven)
		return
	_canta()
	if apunta != _mira_a:
		_mira_a = apunta
		_mira_s = 0.0
	elif apunta != null:
		_mira_s += dt
	_parado_s = _parado_s + dt if p.velocity.length() < 0.4 else 0.0
	# ---- le está apuntando a uno: ¿es el momento?
	if apunta != null and apunta.est != "alarma" and _mira_s > 0.35:
		var apura: bool = apunta.sos > 0.3 or ven.any(func(x): return x[1].sos > 0.3)      # están por verlos: no hay tiempo para charlar
		var mudo: bool = p.weapon() != null and bool(PZ.ef(p.weapon(), "pz_fogonazo") < 0.5)
		var testigos := _testigos(apunta, mudo)
		var ocultos := testigos.filter(func(x): return not alex.lo_vio(x, 9.0) and not ven.any(func(y): return y[1] == x))      # los que Alex sabe que están y nadie vio
		if _frenado > 0.0 and _frenado_a == apunta and _dichos.has("u_anden") and not _dichos.has("u_tren_ahora"):
			if _mira_s > 0.8 and p.apunta_mira > 0.5:
				voces.radio("alex.no_espera", 1, 6.0)
			return
		if testigos.is_empty() and mudo:
			_trato = {}
			if alex.tiro == apunta:
				alex.tiro = null
			if _frenado > 0.0:
				_frenado = 0.0
				_dichos["espero"] = transcurrido
				voces.radio("alex.ahora_ya", 1, 3.0)
			elif _mira_s > 0.8 or apura:
				voces.radio("alex.ahora_ya" if apura else "alex.ahora", 2 if apura else 0, 4.0 if apura else 16.0)
			return
		if testigos.size() == 1 and ocultos.is_empty() and mudo:
			_reparten(apunta, testigos[0], fw, apura)
			return
		_trato = {}
		if (_frenado <= 0.0 or _frenado_a != apunta) and not apura:
			if not ocultos.is_empty():                              # no dice que hay otro, porque no lo vio: que no le cierra
				_frena(apunta, "alex.no_solos")
			else:
				_frena(apunta, "alex.mucho_ruido" if testigos.size() > 2 or not mudo else ("alex.no_espera" if _rng.randf() < 0.7 else "alex.todavia"))
		if not apura:
			return
	elif not _trato.is_empty() and transcurrido - float(_trato.t) > 9.0:
		_trato = {}
		alex.tiro = null
	# ---- alguien está por verlos
	for x in ven:
		var b = x[1]
		if b.sos > 0.30 and b.est == "calma" and x[2]:
			if p.velocity.length() > 0.8:
				voces.radio("alex.no_cruces", 1, 9.0)
			elif p.posture == "stand" and voces.hace("alex.agachate") > 20.0:
				voces.radio("alex.agachate", 1, 20.0)
			else:
				voces.radio("alex.sospecha", 1, 12.0)
			_dichos["miraba"] = transcurrido
			return
	if transcurrido - float(_dichos.get("miraba", -99.0)) < 9.0 and transcurrido - float(_dichos.get("miraba", -99.0)) > 1.5 and not ven.any(func(x): return x[1].sos > 0.1):
		_dichos.erase("miraba")
		voces.radio("alex.se_fue" if _rng.randf() < 0.5 else "alex.cruza", 1, 8.0)
		return
	if ven.any(func(x): return x[1].est == "duda"):
		voces.radio("alex.sospecha", 1, 14.0)
		return
	if alex.tiro != null and apunta == null and _trato.is_empty() and transcurrido - float(_dichos.get("par_t", 0.0)) > 9.0:
		alex.tiro = null
	if _se_juntan():
		return
	# ---- los tienen a la vista y el jugador todavía no eligió
	if not ven.is_empty():
		if p.gait == "run" and p.posture == "stand" and not ven.any(func(x): return x[0] > 16.0):
			voces.radio("alex.no_corras", 1, 30.0)
		elif _parado_s > 1.0 and _propone(ven):
			pass
		elif _parado_s > 5.0 and _t_sin(9.0):
			voces.radio(["alex.observa", "alex.tranquilo", "alex.observa", "alex.rodeamos", "alex.no_dispares" if ven.size() > 2 else "alex.tranquilo"][_rng.randi() % 5], 0, 30.0)
			if _rng.randf() < 0.3:
				voces.contesta("oliver.lo_estudio", 0.5)
		return
	# ---- nadie a la vista
	if transcurrido - float(_dichos.get("cuerpo", -99.0)) < 14.0 and transcurrido - float(_dichos.cuerpo) > 3.5:
		_dichos.erase("cuerpo")
		voces.radio(["alex.limpio", "alex.limpio", "oliver.limpio", "alex.municion", "alex.cuerpo"][_rng.randi() % 5], 0, 20.0)
	elif _parado_s > 22.0 and not _hay_cerca(18.0):
		voces.radio("alex.seguimos", 0, 45.0)
	elif _puerta_al_frente():
		pass
	elif p.velocity.length() > 1.0 and not voces.hablando() and transcurrido - _hablo_ruta > 30.0:
		_hablo_ruta = transcurrido
		if voces.radio("alex.avanzamos", 0, 40.0) and _rng.randf() < 0.35:
			voces.contesta("oliver.avanzo", 0.4)

# ------------------------------------------------------------------------------------------------ el trato: uno para cada uno

var _trato := {}                                     ## {a: el del jugador, b: el de Alex, fase, t, u}
## El jugador le apunta a `a` y el único que lo notaría es `t`: Oliver dice cuál toma, Alex va por el otro, avisa si todavía no lo tiene y avisa cuando está listo.
func _reparten(a, t, fw: Vector3, apura: bool) -> void:
	if alex.caido:
		return
	alex.tiro = t
	_dichos["par_t"] = transcurrido
	if _trato.is_empty() or _trato.a != a or _trato.b != t:
		var cambio: bool = not _trato.is_empty()                # cambió de blanco: Alex cambia también
		_trato = {"a": a, "b": t, "fase": 1 if cambio else 0, "t": transcurrido, "u": transcurrido}
		if cambio:
			voces.radio("alex.yo_el_otro", 1, 5.0)
	_trato.t = transcurrido
	var listo: bool = alex.listo_para_tirar()
	if apura:
		if listo and voces.radio("alex.ahora_ya", 2, 4.0):
			_frenado = 0.0
		return
	var der: bool = (t.pos() - a.pos()).dot(fw.cross(Vector3.UP)) > 0.0      # el de Alex está a la derecha
	match int(_trato.fase):
		0:
			if _mira_s > 0.8:
				if voces.radio("oliver.tomo_izq" if der else "oliver.tomo_der", 1, 6.0):
					voces.contesta("alex.yo_el_otro" if _rng.randf() < 0.5 else ("alex.voy_der" if der else "alex.voy_izq"), 0.3)
				_trato.fase = 1
				_trato.u = transcurrido
		1:
			if voces.hablando():
				_trato.u = maxf(float(_trato.u), transcurrido - 0.4)
			elif listo and transcurrido - float(_trato.u) > 0.7:
				if voces.radio("alex.lo_tengo" if _rng.randf() < 0.6 else ("alex.yo_der" if der else "alex.yo_izq"), 1, 3.0):
					_frenado = 0.0
					_dichos["espero"] = transcurrido
					_trato.fase = 2
			elif not listo and transcurrido - float(_trato.u) > 2.0:
				if voces.radio("alex.un_segundo", 1, 9.0):
					_frenado = 14.0
					_frenado_a = a
				_trato.u = transcurrido
		2:
			if listo:
				_trato.u = transcurrido
			elif transcurrido - float(_trato.u) > 1.5:              # lo perdió: vuelve a avisar
				_trato.fase = 1

## Están los dos quietos y miran: si son dos, que elija el jugador; si es uno y Alex lo tiene, que está listo.
func _propone(ven: Array) -> bool:
	var l := ven.filter(func(x): return x[1].tranquilo() and x[0] < 27.0)
	if l.size() != ven.size() or l.is_empty() or alex.tiro != null:
		return false
	if l.size() == 2 and _cantado.has(l[0][1]) and _cantado.has(l[1][1]) and l[0][1].pos().distance_to(l[1][1].pos()) < 11.0:
		var k := "que_%d_%d" % [mini(l[0][1].get_instance_id(), l[1][1].get_instance_id()) % 99991, _tramo]
		if not _dichos.has(k) and voces.radio("alex.izq_o_der", 1, 20.0):
			_dichos[k] = true
			return true
	elif l.size() == 1 and _parado_s > 2.5 and alex.veo.has(l[0][1]) and _testigos(l[0][1], true).is_empty():
		var b = l[0][1]
		if not _dichos.has("listo_%d" % b.get_instance_id()) and voces.radio("alex.listo_ejecutar", 1, 18.0):
			_dichos["listo_%d" % b.get_instance_id()] = true
			alex.tiro = b
			_dichos["par_t"] = transcurrido
			return true
	return false

func improviso() -> void:
	get_tree().create_timer(1.6, false).timeout.connect(func():
		if not en_alarma() and not fin: voces.radio("alex.improvise", 1, 20.0))

## El jugador tiró y el suyo no cayó: Alex baja igual al que le tocaba, antes de que grite.
func _tiro_oliver(_n: int, _w) -> void:
	if en_alarma() or _mira_a == null or alex.tiro == null or alex.tiro == _mira_a:
		return
	var a = _mira_a
	get_tree().create_timer(0.45, false).timeout.connect(func():
		if a.vivo and alex.tiro != null and alex.tiro.vivo and alex._ya_tiro < 0.0:
			alex.dispara_ya(0.0))

# ------------------------------------------------------------------------------------------------ juntos o separados

var _pidio := false                                  ## Alex pidió que lo esperen y todavía no se juntaron
func _se_juntan() -> bool:
	var d: float = alex.pos().distance_to(yo.pos())
	if d > 6.0 and yo.a.gait == "run" and not _pidio:
		if voces.radio("alex.esperame", 1, 25.0):
			_pidio = true
			return true
	elif d > 6.0 and yo.a.gait != "run" and yo.a.velocity.length() > 0.6 and not _pidio and alex.cruce.is_empty() and d > 8.5:
		if voces.radio("alex.voy_lento", 1, 40.0):
			_pidio = true
			return true
	elif _pidio and d < 3.4 and _parado_s > 0.4:
		_pidio = false
		return voces.radio("alex.contigo", 1, 12.0)
	elif _pidio and d < 2.6:
		_pidio = false
	return false

## Alex quiere cruzar y lo verían. false = todavía no se puede pedir.
func pide_cruce() -> bool:
	return not en_alarma() and voces.radio("alex.cubrime", 1, 30.0)

## ¿El jugador lo está cubriendo (quieto y mirando para donde está el peligro), o el que lo vería mira para otro lado?
func cubre_cruce() -> bool:
	var de: Vector3 = INF_V
	for b in sabe(alex.pos(), 26.0):
		de = b.pos()
		break
	if voces.hablando():                                     # primero termina de pedirlo
		return false
	if de == INF_V:
		return true
	if _parado_s > 0.7 and (de - yo.pos()).normalized().dot(yo.a.aim_world()) > 0.8:
		if voces.radio("oliver.te_cubro", 1, 6.0):
			voces.contesta("alex.voy", 0.2)
		return true
	return false

const INF_V := Vector3.INF
## Los mercenarios vivos a menos de `r` m de `w` en este piso, del más cercano al más lejano. Es lo que Alex SABE: le sirve para moverse, nunca para hablar.
func sabe(w: Vector3, r: float) -> Array:
	var l := []
	for b in _mercs:
		if b.vivo and not b.afuera and absf(b.pos().y - w.y) < 3.2 and b.pos().distance_to(w) < r:
			l.append(b)
	l.sort_custom(func(x, y): return x.pos().distance_squared_to(w) < y.pos().distance_squared_to(w))
	return l

## Una puerta cerrada por delante, que él ve: la avisa una sola vez.
func _puerta_al_frente() -> bool:
	if yo.a.velocity.length() < 0.6 or voces.hablando() or transcurrido - float(_dichos.get("pf", -99.0)) < 35.0:
		return false
	var fw: Vector3 = alex.a.aim_world()
	for k in [3.0, 4.5, 6.0]:
		var v = torre.puerta_cerrada(alex.pos() + fw * k, 0.9)
		if v != null and not v.has("avisada") and not v.has("llave") and torre.linea(alex.ojo(), v.p + (alex.pos() - v.p).normalized() * 0.5 + Vector3(0, 1.2, 0)):
			v.avisada = true
			_dichos["pf"] = transcurrido
			return voces.radio("alex.puerta_frente", 0, 30.0)
	return false

# ------------------------------------------------------------------------------------------------ en la pelea

var _recargaba := false
var _alex_rec := false
func _en_pelea(dt: float, ven: Array) -> void:
	var w = yo.a.weapon()
	if w == null:
		return
	if alex.a.weapon() != null and alex.a.weapon().reloading != _alex_rec:
		_alex_rec = alex.a.weapon().reloading
		if _alex_rec and voces.radio("alex.recargo", 1, 14.0):
			return
	var fw: Vector3 = yo.a.aim_world()
	for b in alex.veo:                                             # uno que Alex ve, que le apunta al jugador y que el jugador no tiene de frente
		if is_instance_valid(b) and b.vivo and b.ve and b.blanco == yo and not ven.any(func(x): return x[1] == b and x[2]):
			var d: Vector3 = b.pos() - yo.pos()
			d.y = 0.0
			d = d.normalized()
			var x := d.dot(fw.cross(Vector3.UP))
			if voces.radio("alex.detras" if d.dot(fw) < -0.6 else ("alex.derecha" if x > 0.0 else "alex.izquierda"), 1, 9.0):
				return
	if yo.a.gait == "run" and not ven.is_empty() and _rng.randf() < 0.12 * dt * 5.0:
		if voces.radio("oliver.cubreme", 1, 25.0):
			return
	if _rng.randf() < 0.05 * dt * 5.0:
		voces.radio("alex.combate", 1, 14.0)

## Lo que Oliver dice de lo que hace, y lo que Alex le recuerda: recargar, curarse, el visor, las balas. Una vez por segundo.
var _vis := -1
var _luz_s := 0.0
func _avisos() -> void:
	if fin or intocable or estado_oliver != "" or paso < 0:
		return
	var p = yo.a
	var w = p.weapon()
	var rec: bool = w != null and w.reloading
	if rec and not _recargaba:
		voces.radio("oliver.recargo", 1, 25.0)
	_recargaba = rec
	if str(p._proc.get("id", "")) == "curar":
		voces.radio("oliver.curo", 1, 30.0)
	var v: int = juego.luz_viva.vision if juego.luz_viva != null else 0
	if _vis >= 0 and v != _vis:
		voces.radio("oliver.visor_si" if v != 0 else "oliver.visor_no", 0, 20.0)
	_vis = v
	var k: float = torre.claridad(yo.pos())
	_luz_s = _luz_s + 1.0 if v != 0 and k > 0.75 or v == 0 and k < 0.3 else 0.0
	if _luz_s > 3.0 and not en_alarma():
		_luz_s = -20.0
		voces.radio("alex.luz" if v != 0 else "alex.oscuro", 0, 90.0)
	if w != null and not rec and w.mag + int(w.reserve) < w.mag_cap() and not en_alarma():
		voces.radio("alex.municion_baja", 0, 120.0)

func _frena(b, clave: String) -> void:
	if voces.radio(clave, 1, 5.0):
		_frenado = 14.0
		_frenado_a = b
		if _rng.randf() < 0.4:
			voces.contesta("oliver.vale_espero", 0.4)

## Informa a los que ENTRARON en su campo de visión (los que no había visto en los últimos veinte segundos). Cuenta los que tiene a la vista, no los que sabe.
var _cantado := {}
func _canta() -> void:
	var nuevos := []
	var n := 0
	for b in alex.veo:
		if not is_instance_valid(b) or not b.vivo or float(alex.veo[b]) < 0.3:
			continue
		n += 1
		if transcurrido - float(_cantado.get(b, -99.0)) > 20.0:
			nuevos.append(b)
		elif not _cantado.has(b):
			nuevos.append(b)
	for b in alex.veo:
		if _cantado.has(b):
			_cantado[b] = transcurrido
	if nuevos.is_empty() or transcurrido - float(_dichos.get("canto", -99.0)) < 5.0 or en_alarma():
		return
	var dicho := false
	if n == 1:
		dicho = voces.radio("alex.veo_uno" if _rng.randf() < 0.75 else "alex.detecto", 1, 5.0)
	else:
		dicho = voces.radio("alex.veo_dos" if n == 2 else ("alex.veo_tres" if n == 3 else "alex.veo_muchos"), 1, 5.0)
	if dicho:
		_dichos["canto"] = transcurrido
		for b in alex.veo:
			_cantado[b] = transcurrido
		if _rng.randf() < 0.3:
			voces.contesta(["oliver.veo_uno", "alex.me_oculto"][_rng.randi() % 2] if n == 1 else "alex.me_oculto", 0.4)

func _hay_cerca(r: float) -> bool:
	return _mercs.any(func(b): return b.vivo and not b.afuera and b.pos().distance_to(yo.pos()) < r and absf(b.pos().y - yo.pos().y) < 2.0)

## Los que se enterarían si cae `b`: lo tienen a la vista, o están tan cerca que oyen el tiro.
func _testigos(b, mudo: bool) -> Array:
	var r := []
	for o in _mercs:
		if o == b or not o.vivo or o.afuera:
			continue
		var d: float = o.pos().distance_to(b.pos())
		if absf(o.pos().y - b.pos().y) > 2.0:
			continue
		var lo_ve: bool = d < 16.0 and (b.pos() - o.pos()).normalized().dot(o.a.aim_world()) > 0.35 and torre.linea(o.ojo(), b.pecho())
		if lo_ve or d < (5.0 if mudo else 40.0) and torre.linea(o.ojo(), b.ojo()) or not mudo and d < 40.0:
			r.append(o)
	return r

## Los que están juntos charlan: dos a cuatro renglones, cada uno espera que el otro termine; si uno cae, sospecha o suena la alarma, la charla se corta ahí. Una vez cada una.
var _CH: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/campania/charlas.json"))
var _charla := {}                                    ## {l, i, a, b, t}
var _oidas := {}
func _charlas() -> void:
	if en_alarma():
		_charla = {}
		return
	if not _charla.is_empty():
		_charla_sigue()
		return
	if voces.hablando():
		return
	if not _oidas.has("escena"):                                  # ésta se tiene que oír: apenas el jugador anda cerca, sin esperar turno
		for b in _mercs:
			if str(b.get_meta("grupo", "")) == "archivo_p" and b.tranquilo() and b.pareja != null and b.pareja.tranquilo() and b.pos().distance_to(yo.pos()) < 17.0 and absf(b.pos().y - yo.pos().y) < 2.0:
				for x in _CH:
					if x.id == "escena" and _pueden(x, b, b.pareja):
						_oidas[x.id] = true
						_charla = {"l": x.l, "i": 0, "t": transcurrido, "g": {b.letra: b, b.pareja.letra: b.pareja}}
						_charla_sigue()
						return
	if transcurrido - float(_dichos.get("charla", -20.0)) < 13.0:
		return
	var l := _mercs.filter(func(b): return b.tranquilo() and b.pos().distance_to(yo.pos()) < 24.0 and absf(b.pos().y - yo.pos().y) < 2.0)
	l.sort_custom(func(x, y): return int(x.pareja != null and x.pareja.tranquilo()) * 100.0 - x.pos().distance_to(yo.pos()) > int(y.pareja != null and y.pareja.tranquilo()) * 100.0 - y.pos().distance_to(yo.pos()))
	if l.is_empty():
		return
	_dichos["charla"] = transcurrido + _rng.randf_range(0.0, 10.0)
	var b = l[0]
	var o = b.pareja
	if o != null and o.tranquilo() and o.pos().distance_to(b.pos()) < 5.0:
		var de: String = torre.nombre_amb(b.pos()).to_lower()
		if _tramo == 2:
			de += " cochera"
		var c := _CH.filter(func(x): return not _oidas.has(x.id) and _pueden(x, b, o) and (not x.has("donde") or Array(str(x.donde).split(",")).any(func(q): return de.contains(q))))
		if not c.is_empty():
			var x: Dictionary = c[_rng.randi() % c.size()]
			_oidas[x.id] = true
			_charla = {"l": x.l, "i": 0, "t": transcurrido, "g": {b.letra: b, o.letra: o}}
			_charla_sigue()
			return
		if b.letra in "amrh" and o.letra in "amrh" or b.letra == "b" and o.letra in "mrh":      # las otras preguntas no tienen una respuesta que les vaya
			b.dice("pregunta", 90.0)
			get_tree().create_timer(2.8, false).timeout.connect(func():
				if o.tranquilo() and b.vivo and voces.hace("merc_%s.pregunta" % b.letra) < 4.0: o.dice("respuesta"))
		else:
			b.dice("rutina", 25.0)
	elif _rng.randf() < 0.5:
		l[_rng.randi() % l.size()].dice("rutina", 25.0)

func _pueden(x: Dictionary, b, o) -> bool:
	if b.letra == o.letra:
		return false
	return x.l.all(func(r): return str(r[0]).right(1) in [b.letra, o.letra] and voces.tiene(r[1]))

func _charla_sigue() -> void:
	for q in _charla.g.values():
		if not q.tranquilo():
			for z in _charla.g.values():
				if z.est == "calma":
					voces.corta(z)
			_charla = {}
			return
		if voces.habla_de(q):
			_charla.t = transcurrido + 0.35
			return
	if transcurrido < float(_charla.t):
		return
	var r: Array = _charla.l[_charla.i]
	voces.en(r[1], _charla.g[str(r[0]).right(1)].ojo(), 0.0, _charla.g[str(r[0]).right(1)], 0)
	_charla.t = transcurrido + 0.6
	_charla.i += 1
	if _charla.i >= _charla.l.size():
		_charla = {}
		_dichos["charla"] = transcurrido + _rng.randf_range(4.0, 14.0)

# ------------------------------------------------------------------------------------------------ la puerta

## El jugador llegó primero a una puerta cerrada: pide que lo cubran.
## El jugador llega a una puerta: Alex se pone del otro lado y contesta en el acto; no hay que esperarlo. Si se queda apuntándole de lejos, la abre Alex.
var _apunta_p := 0.0
func _las_puertas() -> void:
	if en_alarma() or alex.puerta != null or alex.caido or alex.tiro != null or alex.lleva != Vector3.INF:
		_apunta_p = 0.0
		return
	var w: Vector3 = yo.pos()
	var fw: Vector3 = yo.a.aim_world()
	if alex.pos().distance_to(w) > 9.0:
		return
	if _con_gente(w, fw):
		return
	var v = torre.puerta_cerrada(w + fw * 0.8, 1.7)
	if v != null and not v.has("llave") and fw.dot(Vector3(v.p.x - w.x, 0, v.p.z - w.z).normalized()) > 0.5:
		if transcurrido - float(_dichos.get("puerta_t", -99.0)) < 6.0:
			return
		_dichos["puerta_t"] = transcurrido
		alex.puerta = {"v": v, "de": "oliver"}
		if voces.radio("oliver.puerta", 1, 14.0):
			voces.contesta("alex.te_cubro", 0.15)
		return
	if yo.a.velocity.length() > 0.3:
		_apunta_p = 0.0
		return
	v = null
	for k in [2.6, 3.6, 4.6, 5.6]:
		v = torre.puerta_cerrada(w + fw * k, 0.7)
		if v != null:
			break
	if v == null or v.has("llave") or not torre.linea(yo.ojo(), v.p + (w - v.p).normalized() * 0.5 + Vector3(0, 1.2, 0)):
		_apunta_p = 0.0
		return
	_apunta_p += 0.2
	if _apunta_p > 1.4:
		_apunta_p = 0.0
		voces.radio("oliver.te_cubro", 1, 6.0)
		alex.puerta = {"v": v, "de": "alex"}

## Una puerta con alguien del otro lado (se lo oye: está a pocos metros). Alex pregunta una sola vez por puerta; el jugador contesta moviéndose: arrimarse es entrar, alejarse es dejarla.
var _duda_p := {}                                    ## {v, d: a cuánto estaba, t}
func _con_gente(w: Vector3, fw: Vector3) -> bool:
	if not _duda_p.is_empty():
		var v: Dictionary = _duda_p.v
		var d: float = Vector2(v.p.x - w.x, v.p.z - w.z).length()
		if v.abierta or v.rota or transcurrido - float(_duda_p.t) > 14.0 or en_alarma():
			_duda_p = {}
			return false
		if d < 1.5 or d < float(_duda_p.d) - 1.0:
			_duda_p = {}
			voces.radio("oliver.entramos", 1, 5.0)
			voces.contesta("alex.entro_contigo" if _rng.randf() < 0.5 else "alex.listo_puerta", 0.3)
			alex.puerta = {"v": v, "de": "oliver"}
			_dichos["puerta_t"] = transcurrido
		elif d > float(_duda_p.d) + 1.6:
			alex.puerta = null
			if voces.radio("oliver.lo_dejamos", 1, 5.0):          # si Alex está hablando, le contesta cuando termina
				voces.contesta("alex.lo_dejamos", 0.3)
				_duda_p = {}
		return true
	for k in [1.0, 2.2, 3.4, 4.6]:
		var v = torre.puerta_cerrada(w + fw * k, 0.8)
		if v == null or v.has("pregunto") or v.has("llave"):
			continue
		if not torre.linea(yo.ojo(), v.p + (w - v.p).normalized() * 0.5 + Vector3(0, 1.2, 0)):
			return false
		var e := 2 if str(v.ori) == "h" else 0
		for b in _mercs:                                       # del otro lado, cerca, y que no lo hayan visto
			if b.tranquilo() and absf(b.pos().y - v.p.y) < 1.5 and b.pos().distance_to(v.p) < 7.5 and (b.pos()[e] - v.p[e]) * (w[e] - v.p[e]) < 0.0 and not alex.lo_vio(b, 4.0):
				var par: bool = b.pareja != null and b.pareja.tranquilo() and b.pareja.pos().distance_to(b.pos()) < 5.0
				if voces.radio("alex.se_oyen" if par else "alex.hay_alguien", 1, 8.0):
					voces.contesta("alex.entramos", 0.35)
					v.pregunto = true
					_duda_p = {"v": v, "d": Vector2(v.p.x - w.x, v.p.z - w.z).length(), "t": transcurrido}
					return true
				return false
	return false

# ------------------------------------------------------------------------------------------------ cuadro a cuadro

func _process(dt: float) -> void:
	if fin or yo == null or yo.a == null or not andando:
		return
	transcurrido += dt
	if yo.a.current != _en_mano:
		_en_mano = yo.a.current
		LLEVAR.repartir(yo.a)
	var nv: bool = juego.luz_viva != null and juego.luz_viva.vision == 1
	yo.a.laser_ir_ve = nv
	alex.a.laser_ir_ve = nv
	director.simular(dt)
	_lod(dt)
	if tren != null:
		tren.tic(dt)
	_tic_alarma(dt)
	_tic_heridos(dt)
	_t5 -= dt
	if _t5 <= 0.0:
		_t5 = 0.2
		if yo.vivo:
			_anticipa(0.2)
			_las_puertas()
			if not _charla.is_empty():
				_charla_sigue()
		_mirar_paso()
	_seg += dt
	if _seg >= 1.0:
		_seg = 0.0
		_salir()
		_charlas()
		_avisos()
		for b in _mercs:
			if not b.vivo and not b.afuera and b.a.visible:
				b.set_meta("cuerpo_t", float(b.get_meta("cuerpo_t", 0.0)) - 1.0)

func _dormir(b) -> void:
	if b == alex:
		return
	super._dormir(b)

## Los de este tramo que están cerca o a la vista, con cuerpo; Alex, siempre.
func _lod(dt: float) -> void:
	_lod_t -= dt
	if _lod_t > 0.0:
		return
	_lod_t = 0.2
	var pj: Vector3 = yo.a.global_position
	director.al_dia(torre.piso_en(pj))
	if not alex.activo:
		alex.activo = true
		alex.a.visible = true
		alex.a.process_mode = Node.PROCESS_MODE_INHERIT
	if alex.pos().distance_to(pj) > 26.0 and not _a_la_vista(alex.pecho()) and not alex.caido or alex.pos().y < -20.0:      # se quedó trabado lejos: aparece atrás
		alex.a.global_position = _piso(nav.al_lado(pj - yo.a.aim_world() * 4.0, 1.5))
		alex.ancla = Vector3.INF
	var l := []
	for b in _mercs:
		if not b.vivo or b.afuera:
			continue
		if absf(b.pos().y - pj.y) > 5.0 or not torre.listo_en(b.pos()):
			if b.activo or b.a.process_mode != Node.PROCESS_MODE_DISABLED:
				_dormir(b)
			continue
		var d: float = b.pos().distance_to(pj)
		var ojos: bool = _a_la_vista(b.pecho()) or _a_la_vista(b.ojo()) or bool(b.a.get_meta("asoma", false))
		if d < 20.0 or ojos or b.est == "alarma" and d < 32.0 or b.activo and d < 24.0:
			l.append([d - (200.0 if ojos else 0.0), b])
		elif b.activo or b.a.process_mode != Node.PROCESS_MODE_DISABLED:
			_dormir(b)
	l.sort_custom(func(x, y): return x[0] < y[0])
	for i in l.size():
		var b = l[i][1]
		if i < ACTIVOS and not b.activo:
			b.activo = true
			b.a.process_mode = Node.PROCESS_MODE_INHERIT
			b.a.global_position.y = torre.altura(b.pos().x, b.pos().z, b.pos().y) + 0.02
			b.desperto()
		elif i >= ACTIVOS and b.activo:
			_dormir(b)

func _abrio_llave(_llave: String, _quien) -> void:
	pass

func _fin_inc(_res: String, _por = null) -> void:
	pass
