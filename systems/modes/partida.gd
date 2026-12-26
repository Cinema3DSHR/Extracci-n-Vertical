extends Node
## ÁRBITRO de una partida en los mapas de combate: arma los equipos (vos + bots), aplica el modo elegido (data/modos.json), reparte órdenes a los
## bots, cuenta puntos, hace reaparecer y decide el final. El dibujo del marcador va aparte (systems/ui/hud_partida.gd).
## Rendimiento: sólo se anima a los bots que podés ver o que están cerca; el resto se mueve y pelea con cuentas (bot_tactico.lejos).
## Lo crea systems/core/c90_game.gd cuando se elige un modo. Sin class_name (paquete de código).

signal termino(resultado: Dictionary)
signal aviso(texto: String, color: Color)
signal baja(quien, victima, cabeza: bool)
signal medalla(q: Dictionary)                ## bajaste a uno (sólo partidas rápidas): systems/modes/medallas.gd

const NAV := preload("res://systems/ai/nav_mapa.gd")
const BOT := preload("res://systems/ai/bot_tactico.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
const MED := preload("res://systems/modes/medallas.gd")
const NOMBRES := ["Rulo", "Tano", "Negra", "Flaco", "Chispa", "Turco", "Vasco", "Pampa", "Lince", "Bagual", "Zorro", "Cóndor", "Puma", "Ñandú", "Sombra", "Rayo", "Yarará", "Mate", "Tigra", "Halcón"]
const ARMAS := ["m4a1", "ak47", "mp5_1", "g36c", "scarh", "p90"]
const COLOR := {0: Color(0.86, 0.88, 0.9), 1: Color(0.36, 0.72, 1.0), 2: Color(1.0, 0.42, 0.32)}
const ACTIVA_M := 13.0                       ## a esta distancia el cuerpo está siempre vivo
const MAX_ACTIVOS := 7
const CUERPO_S := 9.0                        ## s que queda el caído antes de volver a usarse

static var _datos := {}

var juego                                    ## c90_game
var mapa
var nav
var modo := "duelo"
var cfg := {}
var por_equipo := 5
var nivel := 4
var gente: Array = []                        ## todos (el del jugador primero)
var yo                                       ## participante del jugador
var puntos := {1: 0.0, 2: 0.0}
var tiempo := 0.0
var fin := false
var zonas: Array = []                        ## {id, n, rect, y, duenio, prog (−1 rojo … +1 azul), c}
var ronda := {}                              ## bomba
var colina_i := 0
var colina_t := 0.0
var maletin := {}
var presa = null
var transcurrido := 0.0
var medallas = null                          ## null en la extracción
var _seg := 0.0
var _lod_t := 0.0
var _rng := RandomNumberGenerator.new()
var _rect := []                              ## límites del tamaño elegido ([] = todo)
var _lados := {1: "A", 2: "B"}               ## qué base usa cada equipo
var _reap := []
var _solto_uso := true
var plantar := 0.0                           ## 0..1 progreso de plantar / desactivar del jugador (lo dibuja el HUD)
var _avisado := {}
var sin_premio := false                      ## (pruebas) no toca el perfil

static func modos() -> Dictionary:
	if _datos.is_empty():
		_datos = JSON.parse_string(FileAccess.get_file_as_string("res://data/modos.json"))
	return _datos

func preparar(j) -> void:
	juego = j
	mapa = j.map
	cfg = modos().modos[modo].duplicate()
	cfg.merge(j.reglas, true)                               # lo que se eligió antes de jugar pisa lo de siempre
	tiempo = float(cfg.min) * 60.0
	_rng.randomize()
	var d: Dictionary = mapa.d
	var tm = d.get("tamanos", {}).get(mapa.tam)
	_rect = tm.rect if tm != null else []
	nav = NAV.new()
	nav.cargar(mapa.dir_nav() + "nav%s.json" % mapa.variante, tm.cierres if tm != null else [], _rect)
	for r in d.get("reaparecer", []):
		var v := Vector3(float(r[0]), float(r[2]), float(r[1]))
		if _se_juega(v):
			_reap.append(v)
	for e in ["A", "B"]:
		for q in d.equipos[e].puntos:
			var v := Vector3(float(q[0]), float(d.equipos[e].y), float(q[1]))
			if _se_juega(v):
				_reap.append(v)
	var ids = tm.get("captura") if tm != null else null
	for q in d.get("captura", []):
		if ids is Array and not (q.id in ids):
			continue
		var rc: Array = q.rect
		zonas.append({"id": str(q.id), "n": str(q.n), "rect": rc, "y": float(q.y), "duenio": 0, "prog": 0.0, "pelea": false,
			"c": Vector3((float(rc[0]) + float(rc[2])) * 0.5, float(q.y), (float(rc[1]) + float(rc[3])) * 0.5)})
	if modo == "conquista" and zonas.size() > 3 and por_equipo <= 4:
		zonas = zonas.slice(0, 3)
	if modo == "vagones":
		var n := zonas.size()
		for i in n:                                          # los de cada punta ya tienen dueño; el del medio es de nadie
			var k := signi(i * 2 - (n - 1))
			zonas[i].duenio = 0 if k == 0 else (1 if k < 0 else 2)
			zonas[i].prog = float(-k)
	NoiseBus.heard.connect(_ruido)

## ¿Ese lugar es parte de la partida? Adentro de los límites del tamaño elegido y donde se llega caminando: estar adentro del rectángulo no alcanza, hay rincones
## que quedan del otro lado de una persiana (nav_mapa._una_sola_zona).
func _se_juega(v: Vector3) -> bool:
	if not _rect.is_empty() and (v.x < _rect[0] or v.x > _rect[2] or v.z < _rect[1] or v.z > _rect[3]):
		return false
	var i: int = nav.cerca(v)
	return i >= 0 and nav.punto(i).distance_to(v) < 1.3

func espacio() -> PhysicsDirectSpaceState3D:
	return juego.get_world_3d().direct_space_state

func equipos() -> bool:
	return bool(cfg.equipos)

# ------------------------------------------------------------------------------------------------ gente

func armar(jugador) -> void:
	DOTACION.gasto = {}
	yo = BOT.new()
	yo.a = jugador
	yo.m = self
	yo.nav = nav
	yo.es_jugador = true
	yo.nombre = "VOS"
	yo.eq = 1
	jugador.team = 1
	gente.append(yo)
	if modo != "incursion":
		medallas = MED.new()
		medallas.yo = yo
	var nombres := NOMBRES.duplicate()
	nombres.shuffle()
	var total := por_equipo * 2
	if modo == "practica":
		total = 5
	for i in range(1, total):
		var b = BOT.new()
		b.m = self
		b.nav = nav
		b.nombre = nombres[i % nombres.size()]
		if equipos():
			b.eq = 1 if (i < por_equipo and modo != "practica") else 2
		else:
			b.eq = 10 + i
		b.arma = ARMAS[_rng.randi() % ARMAS.size()]
		b.cuerpo = ["alfa", "doc"][i % 2] if b.eq == 1 else ["vigia", "fantasma", "mortero"][i % 3]
		if not _existe(b.cuerpo):
			b.cuerpo = "alfa" if b.eq == 1 else "vigia"
		b.destreza(nivel if modo != "practica" else 1)
		gente.append(b)
		_crear_cuerpo(b)
		await juego.respiro()
	for b in gente:
		if b != yo:
			_poner(b, _lugar(b))
	if modo == "caza":
		presa = gente[_rng.randi() % gente.size()]
	if modo == "bomba":
		_ronda_nueva(true)
	if modo == "maletin":
		_maletin_al_centro()

static func _existe(id: String) -> bool:
	return str(CharacterModel.find(id).id) == id

func _crear_cuerpo(b) -> void:
	var a = ActorS.new()
	a.name = "Bot_%s_%d" % [b.nombre, _rng.randi() % 10000]
	a.character_id = b.cuerpo
	a.team = b.eq
	a.max_health = 100.0
	a.vista_persona = true                         # el arma también apunta arriba y abajo
	juego.add_child(a)
	b.a = a
	b.a.give_weapon("primary", b.arma)
	cargar_arma(b)
	a.equip_now("primary")
	if b.eq != 1:
		a.add_to_group("enemies")
	a.died.connect(func(info: Dictionary): _murio(b, info))
	if medallas != null:
		a.damaged.connect(func(info: Dictionary): medallas.pego(b, info, transcurrido))
	juego.npcs.append(a)
	juego.proteger(a)
	for o in gente:                                # los compañeros se atraviesan: nadie tapa una puerta
		if o != b and o.a != null and is_instance_valid(o.a) and o.eq == b.eq:
			a.add_collision_exception_with(o.a)
			o.a.add_collision_exception_with(a)

const PZ := preload("res://systems/actor/piezas.gd")
## El arma del bot con sus piezas y su tipo de bala.
func cargar_arma(b) -> void:
	var w: Firearm = b.a.weapons.primary
	if b.piezas.is_empty() and modo != "incursion":
		b.piezas = PZ.al_azar(b.arma, 0.30, _rng)
	PZ.poner(w, b.piezas)
	if b.bala != "std":
		w.reserves.clear()
		w.reserve = 0
		w.reserves[b.bala] = w.mag_cap() * 6
		w.set_ammo(b.bala)
		PZ.al_dia(w)
	w.mag = w.mag_cap()

func _poner(b, donde: Vector3) -> void:
	b.vivo = true
	b.set_meta("juntado", false)
	b.reiniciar()
	b.a.global_position = donde
	b.a.visible = true
	var c := foco(b) - donde
	if Vector2(c.x, c.z).length() > 0.1:
		b.a.aim_dir = Vector2(c.x, -c.z).normalized()
		b.a._yaw = atan2(b.a.aim_dir.x, -b.a.aim_dir.y)
	b.activo = true
	b.a.process_mode = Node.PROCESS_MODE_INHERIT

func rivales(b) -> Array:
	var r := []
	for o in gente:
		if o.vivo and o.eq != b.eq:
			r.append(o)
	return r

## Un bot vio a alguien: los compañeros cercanos se enteran.
func avisar(b, quien) -> void:
	if not equipos():
		return
	for o in gente:
		if o != b and o.eq == b.eq and o.vivo and not o.ve and o.pos().distance_to(b.pos()) < 9.0:
			o.alerta = maxf(o.alerta, 3.0)
			if o._oido == null:
				o._oido = quien.pos()

func _ruido(donde: Vector3, fuerza: float, quien) -> void:
	for o in gente:
		if o != yo and o.vivo and o.a != quien and not (quien is Actor and (quien as Actor).team == o.eq):
			o.oir(donde, fuerza)

## A dónde mira alguien que está quieto en su puesto.
func foco(b) -> Vector3:
	if b.orden.has("pos") and b.pos().distance_to(b.orden.pos) > 4.0:
		return b.orden.pos
	var md := 1e9
	var f := Vector3.ZERO
	for r in rivales(b):
		var d: float = r.pos().distance_to(b.pos())
		if d < md:
			md = d
			f = r.pos()
	return f + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))

# ------------------------------------------------------------------------------------------------ dónde aparecer

func base(eq: int) -> Vector3:
	var s := -1.0 if _lados.get(eq, "A") == "A" else 1.0
	var e: Dictionary = mapa.d.equipos[_lados.get(eq, "A")]
	var v := Vector3(float(e.puntos[0][0]), float(e.y), float(e.puntos[0][1]))
	if _se_juega(v):
		return v
	var mejor: Vector3 = nav.punto(nav.activos[0]) if not nav.activos.is_empty() else Vector3.ZERO
	var mx := -1e9
	for r in _reap:
		if r.x * s > mx:
			mx = r.x * s
			mejor = r
	return mejor

## DÓNDE VUELVE CADA UNO (dueño 24/12/2026: «si sale en el mismo sitio, apenas sale lo elimino»). Al empezar, cada equipo en su base. Después: lejos de los rivales, donde
## ninguno tenga línea de tiro (mire para donde mire), y nunca donde se apareció o se murió hace poco. Todos contra todos reparte por TODO el mapa, no sólo por los
## puntos marcados: con ésos solos, si te quedabas quieto, el más lejano era siempre el mismo.
const LEJOS_OK := 18.0                 ## m: de ahí para arriba da igual cuánto más lejos
const MEMORIA_S := 25.0
var _usados: Array = []                ## [lugar, momento, quién] de las últimas apariciones y muertes

func _lugar(b) -> Vector3:
	var inicio := transcurrido < 1.0 or modo == "bomba"
	var libre := not equipos()
	var bs := Vector3.ZERO if libre else base(b.eq)
	_usados = _usados.filter(func(u): return transcurrido - u[1] < MEMORIA_S)
	var sitios_ := _reap.duplicate()
	if libre and not nav.activos.is_empty():
		for i in 150:
			sitios_.append(nav.p[nav.activos[_rng.randi() % nav.activos.size()]])
	var cand := []
	for r in sitios_:
		var v := 0.0
		if not libre:
			v -= r.distance_to(bs) * (4.0 if inicio else 0.6)
			if modo == "vagones" and not inicio:
				v -= r.distance_to(_frente(b.eq)) * 1.6
		var md := 99.0
		for o in gente:
			if o.a == null or o == b or not o.vivo:
				continue
			var d: float = o.pos().distance_to(r)
			if d < 1.2:
				v -= 60.0                                  # ocupado (también por un rival: en el tamaño chico los puntos no alcanzan para todos)
			if o.eq != b.eq:
				md = minf(md, d)
		if not inicio:
			v += minf(md, LEJOS_OK) * 3.0 - (50.0 if md < 8.0 else 0.0)
			for u in _usados:
				var d: float = (u[0] as Vector3).distance_to(r)
				if d < 7.0:
					v -= (7.0 - d) * (8.0 if u[2] == b else 3.0) * (1.0 - (transcurrido - u[1]) / MEMORIA_S * 0.6)
				if u[2] == b and d < 5.5 and transcurrido - u[1] < 16.0:
					v -= 70.0                                # nunca donde recién apareció o cayó: quien lo mató sigue mirando ahí
		cand.append([v + _rng.randf() * (3.0 if inicio else 12.0), r])
	cand.sort_custom(func(x, y): return x[0] > y[0])
	var p: Vector3 = cand[0][1] if not cand.is_empty() else mapa.start
	if not inicio:
		var mejor := -1e9
		for c in cand.slice(0, 80):                        # de mejor a peor; se corta cuando ni sin que lo vea nadie podría ganarle al elegido
			if c[0] <= mejor:
				break
			var t: float = c[0] - _lo_ven(b, c[1] + Vector3(0, 1.3, 0))
			if t > mejor:
				mejor = t
				p = c[1]
	var i: int = nav.cerca(p)
	p = _libre(b, nav.p[i] if i >= 0 else p)
	_usados.append([p, transcurrido, b])
	return p

## Lo que resta que haya rivales con línea de tiro a ese punto (0 = no lo ve nadie): de cerca pesa más.
func _lo_ven(b, p: Vector3) -> float:
	var n := 0.0
	for o in rivales(b):
		if o.a == null:
			continue
		var ojo: Vector3 = o.pos() + Vector3(0, 1.55, 0)
		var d := ojo.distance_to(p)
		if d < 60.0 and espacio().intersect_ray(PhysicsRayQueryParameters3D.create(ojo, p, 1 | 16)).is_empty():
			n += 60.0 if d < 18.0 else 45.0
	return n

## Ese punto, o el más cercano donde no haya nadie parado (dos cuerpos en el mismo lugar se empujan sin fin).
func _libre(b, p: Vector3) -> Vector3:
	var ocup := []
	for o in gente:
		if o != b and o.a != null and o.vivo and o.pos().distance_to(p) < 6.0:
			ocup.append(o.pos())
	var tomado := func(q: Vector3) -> bool:
		for u in ocup:
			if u.distance_to(q) < 0.8:
				return true
		return false
	if not tomado.call(p):
		return p
	var mejor := p
	var md := 1e9
	for i in nav.activos:
		var q: Vector3 = nav.p[i]
		var d: float = q.distance_to(p)
		if d < md and d < 5.0 and absf(q.y - p.y) < 0.3 and not tomado.call(q):
			md = d
			mejor = q
	return mejor

func _frente(eq: int) -> Vector3:
	var u := base(eq)
	for z in zonas:
		if z.duenio == eq and (z.c.x > u.x) == (eq == 1):
			u = z.c
	return u

func _a_la_vista(p: Vector3) -> bool:
	var cam: Camera3D = juego.camera
	if cam == null or not cam.is_inside_tree() or cam.is_position_behind(p) or not cam.is_position_in_frustum(p):
		return false
	return espacio().intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, p, 1 | 16)).is_empty()

func lugar_jugador() -> Array:
	var p := _lugar(yo) if yo != null else base(1)
	var f := foco(yo) if yo != null else -p
	return [p, f - p]

# ------------------------------------------------------------------------------------------------ bajas

func _de(a) -> Variant:
	for b in gente:
		if b.a == a:
			return b
	return null

func _murio(b, info: Dictionary) -> void:
	if not b.vivo:
		return
	_usados.append([b.pos(), transcurrido, b])
	_contar(b, _de(info.get("shooter")), str(info.get("zone", "")) == "head", info)
	b.reaparece_t = maxf(float(cfg.reaparece), 0.1)
	b.set_meta("cuerpo_t", CUERPO_S)

func baja_lejos(b, por) -> void:
	_usados.append([b.pos(), transcurrido, b])
	_contar(b, por, randf() < 0.2)
	b.a.visible = false
	b.a.process_mode = Node.PROCESS_MODE_DISABLED
	b.a.global_position.y -= 60.0                          # fuera de todo hasta que vuelva
	b.activo = false
	b.reaparece_t = maxf(float(cfg.reaparece), 0.1)
	b.set_meta("cuerpo_t", 0.0)

func murio_jugador(info: Dictionary) -> void:
	_usados.append([yo.pos(), transcurrido, yo])
	_contar(yo, _de(info.get("shooter")), str(info.get("zone", "")) == "head", info)
	yo.reaparece_t = maxf(float(cfg.reaparece), 0.1)

func _contar(b, por, cabeza: bool, info := {}) -> void:
	b.vivo = false
	b.muertes += 1
	if por != null and por != b and por.eq != b.eq:
		por.bajas += 1
		por.puntos += 100 + (25 if cabeza else 0)
		por.cabezas += 1 if cabeza else 0
		match modo:
			"duelo": puntos[por.eq] += 1.0
			"caza":
				if b == presa:
					presa = por
					aviso.emit("LA PRESA AHORA ES %s" % por.nombre, Color(1.0, 0.8, 0.3))
	if modo == "caza" and b == presa:
		var vivos := gente.filter(func(o): return o.vivo)
		presa = vivos[_rng.randi() % vivos.size()] if not vivos.is_empty() else null
	if modo == "maletin" and maletin.get("lleva") == b:
		maletin.lleva = null
		maletin.pos = b.pos() if b.pos().y > -30.0 else maletin.pos
		maletin.t = 0.0
		aviso.emit("MALETÍN SUELTO", Color(1.0, 0.8, 0.3))
	if modo == "bomba" and ronda.get("lleva") == b:
		ronda.lleva = null
	baja.emit(por, b, cabeza)
	if medallas != null:
		var q: Dictionary = medallas.baja(por, b, info, transcurrido)
		if not q.is_empty():
			medalla.emit(q)

func _volver(b) -> void:
	var p := _lugar(b)
	if b.a == null or not is_instance_valid(b.a) or not b.a.revivir(p):
		if b.a != null and is_instance_valid(b.a):
			juego.npcs.erase(b.a)
			b.a.queue_free()
		_crear_cuerpo(b)
	_poner(b, p)
	juego.vestir(b.a)
	juego.proteger(b.a)

# ------------------------------------------------------------------------------------------------ cuadro a cuadro

func _physics_process(dt: float) -> void:
	if fin or yo == null:
		return
	for b in gente:
		if b == yo or not b.vivo:
			continue
		if b.activo:
			b.tick(dt)

const DOTACION := preload("res://systems/modes/dotacion.gd")
var _junta_t := 0.0
## Pasar por encima de un caído te devuelve balas (una vez cada uno).
func _juntar(dt: float) -> void:
	_junta_t -= dt
	if _junta_t > 0.0 or not yo.vivo or modo == "incursion":
		return
	_junta_t = 0.2
	DOTACION.seguir(yo.a)
	for b in gente:
		if b == yo or b.vivo or b.get_meta("juntado", false) or not is_instance_valid(b.a) or b.a.global_position.distance_squared_to(yo.pos()) > 1.7:
			continue
		if DOTACION.recoger(yo.a):
			b.set_meta("juntado", true)
			preload("res://systems/audio/espacio.gd").sonar("nf_mochila", yo.pos() + Vector3.UP * 0.6, -9.0, 1.15, 3.0, yo.a)
			juego.hud.toast("MUNICIÓN DEL CAÍDO")

func _process(dt: float) -> void:
	if fin or yo == null:
		return
	transcurrido += dt
	_juntar(dt)
	for b in gente:
		if b == yo:
			continue
		if b.vivo and not b.activo:
			b.a.protegido = maxf(b.a.protegido - dt, 0.0)             # dormido no corre su reloj: llegaba protegido hasta vos y tus primeros tiros no le hacían nada
			b.lejos(dt)
	_volver_los_que_tocan(dt)
	_lod(dt)
	_reglas(dt)
	_seg += dt
	if _seg >= 1.0:
		_seg -= 1.0
		_cada_segundo()

func _volver_los_que_tocan(dt: float) -> void:
	if modo == "bomba":
		return
	for b in gente:
		if b.vivo:
			continue
		b.reaparece_t -= dt
		if b != yo:
			b.set_meta("cuerpo_t", float(b.get_meta("cuerpo_t", 0.0)) - dt)
			# el cuerpo queda un rato; si lo estás mirando espera un poco más
			if b.reaparece_t <= 0.0 and (float(b.get_meta("cuerpo_t")) <= 0.0 or not _a_la_vista(b.a.global_position + Vector3(0, 0.4, 0))):
				_volver(b)
				return                                     # uno por cuadro: sin tirones
		elif b.reaparece_t <= 0.0:
			b.vivo = true
			juego.volver_jugador()

func _lod(dt: float) -> void:
	_lod_t -= dt
	if _lod_t > 0.0:
		return
	_lod_t = 0.2
	var pj: Vector3 = juego.camera.target.global_position if juego.camera.target != null and is_instance_valid(juego.camera.target) else yo.pos()
	var l := []
	for b in gente:
		if b == yo or not b.vivo:
			continue
		if not b.activo and b.a.process_mode != Node.PROCESS_MODE_DISABLED:
			b.activo = true                                    # lo despertó un tiro
		var d: float = b.pos().distance_to(pj)
		var ojos: bool = _a_la_vista(b.pecho()) or _a_la_vista(b.ojo()) or bool(b.a.get_meta("asoma", false))      # (o cualquier parte: c90_game._update_vision)
		var ver: bool = d < ACTIVA_M or ojos or (b.blanco == yo and b.ve)
		if ver or (b.activo and d < ACTIVA_M + 4.0):
			# el cupo es primero para los rivales que tenés a la vista; los compañeros, después
			l.append([d - (200.0 if ojos and b.eq != yo.eq else 0.0), b])
		elif b.activo:
			b.activo = false
			b.a.process_mode = Node.PROCESS_MODE_DISABLED
	l.sort_custom(func(x, y): return x[0] < y[0])
	for i in l.size():
		var b = l[i][1]
		var on := i < MAX_ACTIVOS
		if on != b.activo:
			b.activo = on
			b.a.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

# ------------------------------------------------------------------------------------------------ reglas

func en_zona(b, z: Dictionary) -> bool:
	var p: Vector3 = b.pos()
	return b.vivo and p.x >= z.rect[0] and p.x <= z.rect[2] and p.z >= z.rect[1] and p.z <= z.rect[3] and absf(p.y - z.y) < 1.4

## Zonas que se pueden tomar ahora.
func zonas_vivas() -> Array:
	match modo:
		"conquista": return zonas
		"colina": return [zonas[colina_i % zonas.size()]] if not zonas.is_empty() else []
		"vagones":
			var r := []
			for i in zonas.size():
				var ant: int = zonas[i - 1].duenio if i > 0 else 1
				var sig: int = zonas[i + 1].duenio if i < zonas.size() - 1 else 2
				if (zonas[i].duenio != 1 and ant == 1) or (zonas[i].duenio != 2 and sig == 2):
					r.append(zonas[i])
			return r
	return []

func _tomar(z: Dictionary, dt: float) -> void:
	var n := {1: 0, 2: 0}
	for b in gente:
		if en_zona(b, z):
			n[b.eq] = n.get(b.eq, 0) + 1
	z.pelea = n[1] > 0 and n[2] > 0
	z.n1 = n[1]
	z.n2 = n[2]
	if z.pelea or (n[1] == 0 and n[2] == 0):
		if n[1] == 0 and n[2] == 0 and z.duenio != 0 and modo != "colina":
			z.prog = move_toward(z.prog, 1.0 if z.duenio == 1 else -1.0, dt * 0.08)
		return
	var q := 1 if n[1] > 0 else 2
	var antes: int = z.duenio
	z.prog = clampf(z.prog + (1.0 if q == 1 else -1.0) * dt * (0.16 + 0.07 * (mini(n[q], 4) - 1)), -1.0, 1.0)
	if z.duenio != 0 and ((z.duenio == 1 and z.prog <= 0.0) or (z.duenio == 2 and z.prog >= 0.0)):
		z.duenio = 0
	if absf(z.prog) >= 1.0:
		z.duenio = q
	if z.duenio != antes and z.duenio != 0:
		aviso.emit("%s %s" % ["TOMAMOS" if z.duenio == 1 else "PERDIMOS", str(z.n).to_upper()], COLOR[z.duenio])
		for b in gente:
			if b.eq == z.duenio and en_zona(b, z):
				b.puntos += 150

func _reglas(dt: float) -> void:
	for z in zonas_vivas():
		_tomar(z, dt)
	match modo:
		"colina":
			colina_t += dt
			if colina_t >= 60.0:
				colina_t = 0.0
				colina_i += 1
				var z: Dictionary = zonas[colina_i % zonas.size()]
				z.duenio = 0
				z.prog = 0.0
				aviso.emit("NUEVA COLINA: %s" % str(z.n).to_upper(), Color(1.0, 0.8, 0.3))
				for b in gente:
					b.orden_t = _rng.randf_range(0.0, 1.0)
		"vagones":
			for eq in [1, 2]:
				if zonas.all(func(z): return z.duenio == eq):
					_final(eq)
			puntos[1] = float(zonas.filter(func(z): return z.duenio == 1).size())
			puntos[2] = float(zonas.filter(func(z): return z.duenio == 2).size())
		"bomba": _bomba(dt)
		"maletin": _maletin(dt)
	if modo == "practica":
		return
	if modo != "bomba":
		tiempo -= dt
		if tiempo <= 0.0:
			tiempo = 0.0
			_por_tiempo()

func _cada_segundo() -> void:
	match modo:
		"conquista":
			for z in zonas:
				if z.duenio != 0:
					puntos[z.duenio] += 1.0
		"colina":
			var z: Dictionary = zonas_vivas()[0]
			if z.duenio != 0 and not z.pelea:
				puntos[z.duenio] += 1.0
		"caza":
			if presa != null and presa.vivo:
				presa.puntos += 1
				presa_s[presa] = int(presa_s.get(presa, 0)) + 1
	var meta := float(cfg.meta)
	if meta <= 0.0 or fin:
		return
	if modo in ["duelo", "conquista", "colina"]:
		for eq in [1, 2]:
			if puntos[eq] >= meta:
				_final(eq)
				return
	elif modo == "todos":
		for b in gente:
			if b.bajas >= meta:
				_final_solo(b)
				return
	elif modo == "caza":
		for b in gente:
			if segundos_presa(b) >= meta:
				_final_solo(b)
				return

## Los segundos se cuentan aparte: sacados de los puntos, cada tiro a la cabeza valía 25 segundos de presa y la partida se terminaba sola.
var presa_s := {}
func segundos_presa(b) -> int:
	return int(presa_s.get(b, 0))

func _por_tiempo() -> void:
	if equipos():
		_final(1 if puntos[1] > puntos[2] else (2 if puntos[2] > puntos[1] else 0))
	else:
		_final_solo(tabla()[0])

func tabla() -> Array:
	var t := gente.duplicate()
	t.sort_custom(func(x, y): return x.puntos > y.puntos if x.puntos != y.puntos else x.muertes < y.muertes)
	return t

func _final(eq: int) -> void:
	_cerrar({"gano": eq == 1, "empate": eq == 0, "equipo": eq})

func _final_solo(b) -> void:
	_cerrar({"gano": b == yo, "empate": false, "ganador": b.nombre})

func _cerrar(r: Dictionary) -> void:
	if fin:
		return
	fin = true
	for b in gente:
		if b != yo and is_instance_valid(b.a):
			b.a.inp.fire = false
			b.a.inp.move = Vector2.ZERO
	r.merge({"modo": modo, "mapa": mapa.id_mapa, "bajas": yo.bajas, "cabezas": yo.cabezas, "muertes": yo.muertes, "puntos": yo.puntos, "p1": int(puntos[1]), "p2": int(puntos[2]), "seg": transcurrido, "nivel": nivel})
	r.xp = int(yo.puntos * 0.6 + (400 if r.gano else 150) + minf(transcurrido, 900.0) * 0.4)
	r.cr = int(yo.bajas * 35 + (500 if r.gano else 180))
	if modo != "incursion":
		DOTACION.anotar(yo.a)
		r["gasto"] = DOTACION.gasto.duplicate()
	if medallas != null:
		r.merge({"medallas": medallas.ganadas.duplicate(), "racha": medallas.racha_max, "dano": roundi(medallas.dano)})
	if modo != "practica" and not sin_premio:
		preload("res://systems/modes/premios.gd").cobrar(r)
	termino.emit(r)

# ------------------------------------------------------------------------------------------------ bomba

func sitios() -> Array:
	var r := []
	for q in mapa.d.get("bombas", []):
		r.append({"id": str(q.id), "c": Vector3(float(q.c[0]), float(q.y), float(q.c[1]))})
	return r

func atacan() -> int:
	return int(ronda.get("ataca", 1))

func _ronda_nueva(primera := false) -> void:
	var n := 1 if primera else int(ronda.n) + 1
	var at := 1 if n <= 3 else 2
	ronda = {"n": n, "ataca": at, "t": float(cfg.min) * 60.0, "estado": "libre", "plantada": null, "bt": 0.0, "prog": {}, "espera": 0.0, "lleva": null,
		"sitio": _rng.randi() % maxi(sitios().size(), 1)}
	if n == 4:
		aviso.emit("CAMBIO DE LADO", Color(1.0, 0.8, 0.3))
	if not primera:
		_lados = {1: "A", 2: "B"} if at == 1 else {1: "B", 2: "A"}
		for b in gente:
			if b == yo:
				continue
			_volver(b)
		yo.vivo = true
		juego.volver_jugador()
	aviso.emit("RONDA %d · %s" % [n, "PLANTÁ LA CARGA EN A O B" if at == 1 else "DEFENDÉ A Y B"], COLOR[1])

func _fin_ronda(eq: int, motivo: String) -> void:
	if ronda.estado == "fin":
		return
	ronda.estado = "fin"
	ronda.espera = 4.5
	puntos[eq] += 1.0
	aviso.emit("%s · %s" % ["RONDA GANADA" if eq == 1 else "RONDA PERDIDA", motivo], COLOR[eq])

func _bomba(dt: float) -> void:
	juego.pide_uso = false
	if ronda.estado == "fin":
		ronda.espera -= dt
		if ronda.espera <= 0.0:
			for eq in [1, 2]:
				if puntos[eq] >= float(cfg.meta):
					_final(eq)
					return
			_ronda_nueva()
		return
	var at := atacan()
	var de := 3 - at
	var vat := gente.filter(func(b): return b.vivo and b.eq == at).size()
	var vde := gente.filter(func(b): return b.vivo and b.eq == de).size()
	plantar = 0.0
	if ronda.estado == "libre":
		ronda.t -= dt
		if vat == 0:
			_fin_ronda(de, "ATACANTES ELIMINADOS")
		elif vde == 0:
			_fin_ronda(at, "DEFENSORES ELIMINADOS")
		elif ronda.t <= 0.0:
			_fin_ronda(de, "SE TERMINÓ EL TIEMPO")
		for s in sitios():
			_accion_bomba(at, s, 3.5, dt, func(b):
				ronda.estado = "plantada"
				ronda.plantada = s
				ronda.bt = 38.0
				b.puntos += 200
				aviso.emit("CARGA PLANTADA EN %s" % s.id, Color(1.0, 0.8, 0.3))
				for o in gente: o.orden_t = 0.0)
	elif ronda.estado == "plantada":
		var antes: float = ronda.bt
		ronda.bt -= dt
		var cada := 1.0 if ronda.bt > 12.0 else (0.5 if ronda.bt > 5.0 else 0.25)
		if int(antes / cada) != int(float(ronda.bt) / cada):
			Sfx.play("extract_beep", ronda.plantada.c + Vector3.UP * 0.3, -2.0, 1.2)
		if ronda.bt <= 0.0:
			Fx.flash(ronda.plantada.c + Vector3.UP, 6.0, 9.0, 0.4)
			Fx.smoke(ronda.plantada.c + Vector3.UP * 0.6, 2.5)
			Sfx.play("explosion", ronda.plantada.c, 4.0)
			TimeFx.shake(0.7)
			_fin_ronda(at, "LA CARGA EXPLOTÓ")
		elif vde == 0:
			_fin_ronda(at, "DEFENSORES ELIMINADOS")
		else:
			_accion_bomba(de, ronda.plantada, 5.0, dt, func(b):
				b.puntos += 250
				_fin_ronda(de, "CARGA DESACTIVADA"))

func _accion_bomba(eq: int, s: Dictionary, seg: float, dt: float, hecho: Callable) -> void:
	for b in gente:
		if not b.vivo or b.eq != eq:
			continue
		var cerca: bool = b.pos().distance_to(s.c) < 1.7
		var quiere: bool = cerca and ((Input.is_action_pressed("interact") or juego.hud.hold.use) if b == yo else (not b.ve and str(b.orden.get("tipo", "")) == "accion"))
		if b == yo and cerca:
			juego.pide_uso = true
		if not quiere:
			if cerca:
				ronda.prog.erase(b)
			continue
		ronda.prog[b] = float(ronda.prog.get(b, 0.0)) + dt / seg
		if b == yo:
			plantar = ronda.prog[b]
		if ronda.prog[b] >= 1.0:
			ronda.prog = {}
			plantar = 0.0
			hecho.call(b)
			return

# ------------------------------------------------------------------------------------------------ maletín

func _maletin_al_centro() -> void:
	var c := Vector3.ZERO
	var id := str(mapa.d.get("centro", ""))
	for q in mapa.d.get("captura", []):
		if str(q.id) == id:
			c = Vector3((float(q.rect[0]) + float(q.rect[2])) * 0.5, float(q.y), (float(q.rect[1]) + float(q.rect[3])) * 0.5)
	var i: int = nav.cerca(c)
	maletin = {"pos": nav.p[i] if i >= 0 else c, "lleva": null, "t": 0.0}

func _maletin(dt: float) -> void:
	var l = maletin.lleva
	if l == null:
		maletin.t += dt
		if maletin.t > 25.0:
			_maletin_al_centro()
		for b in gente:
			if b.vivo and b.pos().distance_to(maletin.pos) < 1.2:
				maletin.lleva = b
				b.puntos += 50
				aviso.emit("%s EL MALETÍN" % ("TENÉS" if b == yo else ("%s TIENE" % b.nombre)), COLOR[b.eq])
				for o in gente:
					o.orden_t = 0.0
				break
		return
	maletin.pos = l.pos()
	if l.pos().distance_to(base(l.eq)) < 3.0:
		puntos[l.eq] += 1.0
		l.puntos += 300
		aviso.emit("MALETÍN ENTREGADO" if l.eq == 1 else "EL RIVAL ENTREGÓ EL MALETÍN", COLOR[l.eq])
		_maletin_al_centro()
		if puntos[l.eq] >= float(cfg.meta):
			_final(l.eq)

# ------------------------------------------------------------------------------------------------ órdenes para los bots

func orden_vale(b, o: Dictionary) -> bool:
	if o.has("zona"):
		var z: Dictionary = o.zona
		return z in zonas_vivas()
	if o.has("persona"):
		return o.persona.vivo
	return true

func _orden(tipo: String, p: Vector3, radio := 1.0, extra := {}) -> Dictionary:
	var o := {"tipo": tipo, "pos": p, "radio": radio}
	o.merge(extra)
	return o

func orden_para(b) -> Dictionary:
	match modo:
		"conquista", "colina", "vagones":
			var z := _zona_para(b)
			if not z.is_empty():
				var c := Vector3(_rng.randf_range(z.rect[0] + 0.4, z.rect[2] - 0.4), z.y, _rng.randf_range(z.rect[1] + 0.4, z.rect[3] - 0.4))
				var i: int = nav.cerca(c)
				return _orden("zona", nav.p[i] if i >= 0 else z.c, 0.8, {"zona": z})
		"bomba":
			var ss := sitios()
			if not ss.is_empty():
				if ronda.estado == "plantada":
					var primero = _mas_cerca(3 - atacan(), ronda.plantada.c)
					if b.eq != atacan():
						if b == primero:
							return _orden("accion", ronda.plantada.c, 0.6)
						return _orden("zona", nav.azar_cerca(ronda.plantada.c, 5.0), 1.0)
					return _orden("zona", nav.azar_cerca(ronda.plantada.c, 8.0), 1.0)
				if b.eq == atacan():
					var s: Dictionary = ss[int(ronda.sitio) % ss.size()]
					if b == _mas_cerca(b.eq, s.c):
						return _orden("accion", s.c, 0.6)
					return _orden("zona", nav.azar_cerca(s.c, 6.0), 1.0)
				var k: int = gente.find(b) % ss.size()
				return _orden("zona", nav.azar_cerca(ss[k].c, 6.5), 1.0)
		"maletin":
			var l = maletin.lleva
			if l == b:
				return _orden("base", base(b.eq), 0.8, {"urgente": b.pos().distance_to(base(b.eq)) < 14.0})
			if l == null:
				return _orden("maletin", maletin.pos, 0.4)
			if l.eq == b.eq:
				return _orden("escolta", l.pos(), 3.0, {"sigue": l, "persona": l})
			return _orden("caza", l.pos(), 2.0, {"sigue": l, "persona": l})
		"caza":
			if presa == b:
				return _orden("huida", _lugar_lejos(b), 1.0)
			if presa != null and presa.vivo:
				return _orden("caza", presa.pos(), 2.0, {"sigue": presa, "persona": presa})
	# duelo, todos, práctica: patrulla por los lugares calientes; en equipos se empuja hacia el rival, cada uno por un camino distinto
	var cand := []
	for z in zonas:
		cand.append(z.c)
	for r in _reap:
		if _rng.randf() < 0.5:
			cand.append(r)
	var rv := rivales(b)
	var mia := base(b.eq) if equipos() else Vector3.INF
	var suya := base(3 - b.eq) if equipos() else Vector3.INF
	var total := maxf(mia.distance_to(suya), 1.0) if equipos() else 1.0
	var mejor: Vector3 = b.pos()
	var mv := -1e9
	for c in cand:
		var v := _rng.randf() * 14.0 - absf(c.distance_to(b.pos()) - 14.0) * 0.4
		for r in rv:
			if r.pos().distance_to(c) < 10.0:
				v += 5.0
				break
		if equipos():
			var k: float = clampf((mia.distance_to(c) - suya.distance_to(c)) / total, -1.0, 1.0)      # −1 = en mi base · 0 = al medio · 1 = en la de ellos
			v -= absf(k - 0.1) * 26.0 + (4.0 if c.distance_to(b.pos()) < 4.0 else 0.0)
			for o in gente:
				if o != b and o.vivo and o.eq == b.eq and o.orden.has("pos") and (o.orden.pos as Vector3).distance_to(c) < 3.0:
					v -= 4.0
		if v > mv:
			mv = v
			mejor = c
	var j: int = nav.cerca(mejor)
	return _orden("patrulla", nav.p[j] if j >= 0 else mejor, 1.5)

func _mas_cerca(eq: int, p: Vector3) -> Variant:
	var r = null
	var md := 1e9
	for b in gente:
		if b.vivo and b.eq == eq and b != yo:
			var d: float = b.pos().distance_to(p)
			if d < md:
				md = d
				r = b
	return r

func _lugar_lejos(b) -> Vector3:
	var mejor: Vector3 = b.pos()
	var mv := -1e9
	for r in _reap:
		var md := 99.0
		for o in rivales(b):
			md = minf(md, o.pos().distance_to(r))
		var v: float = md - r.distance_to(b.pos()) * 0.3 + _rng.randf() * 4.0
		if v > mv:
			mv = v
			mejor = r
	return mejor

func _zona_para(b) -> Dictionary:
	var zs := zonas_vivas()
	var mejor := {}
	var mv := -1e9
	for z in zs:
		var asignados := 0
		for o in gente:
			if o != b and o.vivo and o.eq == b.eq and o.orden.get("zona") == z:
				asignados += 1
		var v := 0.0
		if z.duenio != b.eq:
			v += 14.0
		elif z.pelea:
			v += 16.0
		v -= b.pos().distance_to(z.c) * 0.35 + asignados * (7.0 if zs.size() > 1 else 0.0)
		v += _rng.randf() * 6.0
		if v > mv:
			mv = v
			mejor = z
	return mejor
