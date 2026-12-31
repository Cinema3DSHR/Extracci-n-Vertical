extends Node
## ÁRBITRO de una partida en los mapas de combate: arma los equipos (vos + bots), aplica el modo elegido (data/modos.json), reparte órdenes a los
## bots, cuenta puntos, hace reaparecer y decide el final. El dibujo del marcador va aparte (systems/ui/hud_partida.gd).
## Rendimiento: sólo se anima a los bots que podés ver o que están cerca; el resto se mueve y pelea con cuentas (bot_tactico.lejos).
## Lo crea systems/core/c90_game.gd cuando se elige un modo. Sin class_name (paquete de código).

signal termino(resultado: Dictionary)
signal aviso(texto: String, color: Color)
signal ruido(donde: Vector3, fuerza: float, tipo: String)       ## algo que el jugador alcanza a oír (indicador del HUD)
signal baja(quien, victima, cabeza: bool)
signal medalla(q: Dictionary)                ## bajaste a uno (sólo partidas rápidas): systems/modes/medallas.gd

const NAV := preload("res://systems/ai/nav_mapa.gd")
const BOT := preload("res://systems/ai/bot_tactico.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
const MED := preload("res://systems/modes/medallas.gd")
const APARICION := preload("res://systems/modes/aparicion.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
## Los modos con clase propia (systems/modes/reglas/): lo demás sigue acá adentro.
const REGLAS := {"baja": "chapas", "cuartel": "cuartel", "armas": "escalera", "rondas": "rondas", "duelo1": "rondas", "duelo2": "rondas", "toma": "toma", "conflicto": "conflicto"}
## ARMAS PERMITIDAS: {regla: [clases, lo que llevan los bots, la que se te presta si no tenés ninguna]}
const PERMITIDAS := {"pistolas": [["pistol"], ["m1911", "pistol_2", "pistol_4", "deagle", "revolver_1", "flat_pistol_f"], "m1911"],
	"escopetas": [["shotgun"], ["shotgun_1", "shotgun_2", "shotgun_3", "shotgun_4", "flat_shotgun_p"], "shotgun_2"],
	"precision": [["sniper", "dmr"], ["sniper_1", "sniper_2", "sniper_3", "sniper_6", "m4dmr", "flat_sniper_r"], "sniper_1"]}
const NOMBRES := ["Rulo", "Tano", "Negra", "Flaco", "Chispa", "Turco", "Vasco", "Pampa", "Lince", "Bagual", "Zorro", "Cóndor", "Puma", "Ñandú", "Sombra", "Rayo", "Yarará", "Mate", "Tigra", "Halcón"]
const ARMAS := ["m4a1", "ak47", "mp5_1", "g36c", "scarh", "p90"]
const COLOR := {0: Color(0.86, 0.88, 0.9), 1: Color(0.36, 0.72, 1.0), 2: Color(1.0, 0.42, 0.32)}
const ACTIVA_M := 13.0                       ## a esta distancia el cuerpo está siempre vivo
const MAX_ACTIVOS := 7
var max_activos := MAX_ACTIVOS                ## cuerpos de bots animados a la vez (tests/medir_partidas lo pone en 0 para jugar todo con cuentas)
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
var ap = null                                ## quién aparece dónde (systems/modes/aparicion.gd); null en la extracción
var regla = null                             ## lo propio del modo (systems/modes/reglas/); null en los de siempre
var oleada := 0.0                            ## > 0: se vuelve todos juntos cada tantos segundos
var subita := false                          ## empatados al terminar el reloj: el que se pone adelante, gana
var _subita_t := 0.0
var _bases := {}                             ## los puntos de cada base en el tamaño elegido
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
	oleada = maxf(-float(cfg.reaparece), 0.0)               # un tiempo negativo es «por oleadas, cada tanto»
	SHOTS.fuego_amigo = int(cfg.get("fuego_amigo", 0))
	_rng.randomize()
	var d: Dictionary = mapa.d
	var tm = d.get("tamanos", {}).get(mapa.tam)
	_rect = tm.rect if tm != null else []
	nav = NAV.new()
	nav.cargar(mapa.dir_nav() + "nav%s.json" % mapa.variante, tm.cierres if tm != null else [], _rect)
	_bases = tm.equipos if tm != null and tm.has("equipos") else d.equipos       # el tamaño chico puede tener sus propias bases
	for r in d.get("reaparecer", []):
		var v := Vector3(float(r[0]), float(r[2]), float(r[1]))
		if _se_juega(v):
			_reap.append(v)
	for e in ["A", "B"]:
		for q in _bases[e].puntos:
			var v := Vector3(float(q[0]), float(_bases[e].y), float(q[1]))
			if _se_juega(v):
				_reap.append(v)
	for q in _zonas_del_modo(d, tm):
		var rc: Array = q.rect
		zonas.append({"id": str(q.id), "n": str(q.n), "rect": rc, "y": float(q.y), "duenio": 0, "prog": 0.0, "pelea": false,
			"c": Vector3((float(rc[0]) + float(rc[2])) * 0.5, float(q.y), (float(rc[1]) + float(rc[3])) * 0.5)})
	if modo == "vagones":
		var n := zonas.size()
		for i in n:                                          # los de cada punta ya tienen dueño; el del medio es de nadie
			var k := signi(i * 2 - (n - 1))
			zonas[i].duenio = 0 if k == 0 else (1 if k < 0 else 2)
			zonas[i].prog = float(-k)
	ap = APARICION.new(self)
	ap.armar(_reap)
	regla = null
	if REGLAS.has(modo):
		regla = load("res://systems/modes/reglas/%s.gd" % REGLAS[modo]).new()
		regla.m = self
		regla.preparar()
	NoiseBus.heard.connect(_ruido)

func _exit_tree() -> void:
	SHOTS.fuego_amigo = -1
	if regla != null:
		regla.terminar()
		regla.m = null
	if ap != null:
		ap.m = null

## Las zonas de este modo en este mapa: `d.juego.<modo>` (o el del tamaño elegido) dice cuáles y en qué orden; sin eso, las de captura. La conquista es siempre de
## tres, A B y C (reglamento, «Dominación»); si el mapa no eligió, la primera, la del medio y la última yendo de una base a la otra.
func _zonas_del_modo(d: Dictionary, tm) -> Array:
	var todas := {}
	for q in d.get("captura", []):
		todas[str(q.id)] = q
	var ids: Array = todas.keys()
	if tm != null and tm.get("captura") is Array and not tm.captura.is_empty():
		ids = tm.captura.map(func(x): return str(x))
	var que: Dictionary = (tm if tm != null else d).get("juego", {})
	var suyo: String = {"conquista": "conquista", "vagones": "vagones"}.get(modo, "colina")
	if que.get(suyo) is Array:
		ids = que[suyo].map(func(x): return str(x))
	ids = ids.filter(func(i): return todas.has(i))
	if modo != "conquista":
		return ids.map(func(i): return todas[i])
	var r: Array = ids.map(func(i): return (todas[i] as Dictionary).duplicate())
	if r.size() > 3:
		var a := Vector2(float(_bases.A.puntos[0][0]), float(_bases.A.puntos[0][1]))
		var b := Vector2(float(_bases.B.puntos[0][0]), float(_bases.B.puntos[0][1]))
		r.sort_custom(func(x, y): return Vector2((x.rect[0] + x.rect[2]) * 0.5, (x.rect[1] + x.rect[3]) * 0.5).dot(b - a) < Vector2((y.rect[0] + y.rect[2]) * 0.5, (y.rect[1] + y.rect[3]) * 0.5).dot(b - a))
		r = [r[0], r[r.size() / 2], r[-1]]
	for i in r.size():
		r[i].id = "ABC"[i]
	return r

## La zona que el mapa (o el tamaño elegido) marca como centro; "" si no marca ninguna.
func _centro() -> String:
	var tm = mapa.d.get("tamanos", {}).get(mapa.tam)
	return str(tm.centro if tm != null and tm.has("centro") else mapa.d.get("centro", ""))

## La zona del medio del mapa (punto final de las rondas): la que está a distancia más pareja de las dos bases. En un mapa sin zonas marcadas se arma una de 6 × 6 m
## en el lugar que queda a la mitad del camino.
func zona_centro() -> Dictionary:
	var mejor := {}
	var md := 1e9
	var a := base_fija("A")
	var b := base_fija("B")
	for z in zonas:
		var v: float = absf(a.distance_to(z.c) - b.distance_to(z.c)) + (0.0 if str(z.id) == _centro() else 2.0)
		if v < md:
			md = v
			mejor = z
	if mejor.is_empty():
		var da: PackedFloat32Array = nav.distancias(a)
		var db: PackedFloat32Array = nav.distancias(b)
		var q := a.lerp(b, 0.5)
		for i in nav.activos:
			var v: float = absf(da[i] - db[i]) + (da[i] + db[i]) * 0.2
			if v < md:
				md = v
				q = nav.p[i]
		mejor = {"id": "•", "n": "EL MEDIO", "rect": [q.x - 3.0, q.z - 3.0, q.x + 3.0, q.z + 3.0], "y": q.y, "duenio": 0, "prog": 0.0, "pelea": false, "c": q}
	return mejor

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
		b.arma = _arma_al_azar()
		var niv: int = DATOS.reparte(nivel, _rng) if modo != "practica" else 1      # cada uno el suyo, alrededor del que te toca por tu promedio
		b.destreza(niv)
		DATOS.formar(b, niv, _rng)
		if str(cfg.get("armas", "")) == "precision":
			b.vista = 80.0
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
	if regla != null:
		regla.empezar()
		for b in gente:
			regla.volvio(b)

func _arma_al_azar() -> String:
	var l: Array = PERMITIDAS[str(cfg.armas)][1] if PERMITIDAS.has(str(cfg.get("armas", ""))) else ARMAS
	return l[_rng.randi() % l.size()]

## ARMAS PERMITIDAS: lo tuyo que no esté permitido queda afuera; si no te queda nada, se te presta una. Lo llama c90_game al crear al jugador, antes de cargarlo.
func permitir(a) -> void:
	var q = PERMITIDAS.get(str(cfg.get("armas", "")))
	if q == null:
		return
	var hay := false
	for k in a.weapons.keys():
		var w: Firearm = a.weapons[k]
		if str(w.stats.get("class", "")) in q[0]:
			hay = true
		else:
			w.queue_free()
			a.weapons.erase(k)
			if a.current == k:
				a.current = "fists"
	var lugar := "secondary" if q[0][0] == "pistol" else "primary"
	if not hay:
		a.give_weapon(lugar, q[2])
	a.equip_now(lugar)

func _crear_cuerpo(b) -> void:
	var a = ActorS.new()
	a.name = "Bot_%s_%d" % [b.nombre, _rng.randi() % 10000]
	a.character_id = "oliver"
	a.team = b.eq
	a.max_health = 100.0
	a.vista_persona = true                         # el arma también apunta arriba y abajo
	juego.add_child(a)
	b.a = a
	if b.mejora != null:
		a.mej = b.mejora
	b.a.give_weapon("primary", b.arma)
	cargar_arma(b)
	a.equip_now("primary")
	if b.eq != 1:
		a.add_to_group("enemies")
	a.died.connect(func(info: Dictionary): _murio(b, info))
	a.damaged.connect(func(info: Dictionary):
		if int(info.get("freno", -1)) == 2:
			b.dolio(info)
		if yo != null and is_instance_valid(yo.a) and info.get("shooter") == yo.a:
			ESP.pego(yo.a, info))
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
	var c := (_hacia(b, donde) if ap != null else foco(b)) - donde
	if Vector2(c.x, c.z).length() > 0.1:
		b.a.aim_dir = Vector2(c.x, -c.z).normalized()
		b.a._yaw = atan2(b.a.aim_dir.x, -b.a.aim_dir.y)
	b.activo = true
	b.a.process_mode = Node.PROCESS_MODE_INHERIT
	if ap != null:
		b.a.protegido = APARICION.PROTEGE_S if transcurrido > 1.0 and vuelve_solo() else 0.0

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
	if ap != null and fuerza > 24.0:
		ap.tiro(donde)
	for o in gente:
		if o != yo and o.vivo and o.a != quien and not (quien is Actor and (quien as Actor).team == o.eq):
			o.oir(donde, fuerza)
	if yo != null and yo.vivo and quien is Actor and quien != yo.a and (quien as Actor).team != yo.eq:
		_oye_el_jugador(donde, fuerza, "tiro" if fuerza > 28.0 else "paso", quien)

## De dónde vino: con auriculares, o con la especialidad ESCUCHA (en la extracción, siempre: incursion.gd).
func _oye_el_jugador(donde: Vector3, fuerza: float, tipo: String, quien = null) -> void:
	if EQUIPO.oye <= 0 and yo.a.mej.esp != "escucha":
		return
	var p: Vector3 = yo.pos()
	var ef: float = Vector2(donde.x - p.x, donde.z - p.z).length() + absf(donde.y - p.y) * 1.6
	var oi: float = fuerza * [1.0, 1.25, 1.6][clampi(EQUIPO.oye, 0, 2)] * yo.a.mej.oye()
	if ef < oi and ef > 1.0:
		ESP.oyo(yo.a, donde, quien)
		ruido.emit(donde, 1.0 - ef / oi, tipo)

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

# ------------------------------------------------------------------------------------------------ dónde aparecer (systems/modes/aparicion.gd)

func base(eq: int) -> Vector3:
	return base_fija(str(_lados.get(eq, "A")))

## La base «A» o «B» del mapa en el tamaño elegido.
func base_fija(l: String) -> Vector3:
	for q in _bases[l].puntos:
		var v := Vector3(float(q[0]), float(_bases[l].y), float(q[1]))
		if _se_juega(v):
			return nav.punto(nav.cerca(v))
	var s := -1.0 if l == "A" else 1.0
	var mejor: Vector3 = nav.punto(nav.activos[0]) if not nav.activos.is_empty() else Vector3.ZERO
	var mx := -1e9
	for r in _reap:
		if r.x * s > mx:
			mx = r.x * s
			mejor = r
	return mejor

## Dónde se para cada uno al empezar.
func puntos_base(eq: int) -> Array:
	var e: Dictionary = _bases[_lados.get(eq, "A")]
	var r := []
	for q in e.puntos:
		var v := Vector3(float(q[0]), float(e.y), float(q[1]))
		if _se_juega(v):
			r.append(v)
	return r if not r.is_empty() else [base(eq)]

func al_empezar() -> bool:
	return transcurrido < 1.0 or por_rondas()
func por_rondas() -> bool:
	return modo in ["bomba", "rondas", "duelo1", "duelo2"]
func vuelve_solo() -> bool:
	return not por_rondas()
## ¿Se pueden dar vuelta las bases si la propia está tomada? En los modos donde la base es la meta, no.
func bases_giran() -> bool:
	return modo in ["duelo", "conquista", "colina", "baja", "cuartel", "franco"]
## Dónde está la pelea ahora, para volver cerca pero nunca encima.
func disputado(eq: int) -> Array:
	if regla != null:
		return regla.disputado(eq)
	match modo:
		"colina": return [zonas_vivas()[0].c] if not zonas.is_empty() else []
		"vagones": return [_frente(eq)]
		"maletin": return [maletin.pos] if maletin.get("lleva") != null else []
	return []

func _lugar(b) -> Vector3:
	var q: Vector3 = regla.lugar(b) if regla != null and b != null else Vector3.INF
	if q != Vector3.INF:
		return q
	return ap.lugar(b)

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
	return [p, _hacia(yo, p) - p]

## Hacia dónde mira el que aparece: por donde se sale, no contra una pared. Se sigue unos metros el camino hacia la pelea.
func _hacia(b, p: Vector3) -> Vector3:
	var q := Vector3.INF
	var md := 1e9
	for z in disputado(b.eq) if b != null else []:
		if p.distance_to(z) < md:
			md = p.distance_to(z)
			q = z
	if q == Vector3.INF and b != null:
		for r in rivales(b):
			if r.a != null and r.pos().distance_to(p) < md:
				md = r.pos().distance_to(p)
				q = r.pos()
	if q == Vector3.INF:
		q = Vector3.ZERO
	var c: PackedVector3Array = nav.camino(p, q)
	var l := 0.0
	for i in range(1, c.size()):
		l += c[i].distance_to(c[i - 1])
		if l > 4.5:
			return c[i]
	return c[-1] if c.size() > 1 else q

# ------------------------------------------------------------------------------------------------ bajas

func _de(a) -> Variant:
	for b in gente:
		if b.a == a:
			return b
	return null

func _murio(b, info: Dictionary) -> void:
	if not b.vivo:
		return
	ap.cayo(b, b.pos())
	_contar(b, _de(info.get("shooter")), str(info.get("zone", "")) == "head", info)
	b.reaparece_t = _espera(b)
	b.set_meta("cuerpo_t", CUERPO_S)

func baja_lejos(b, por) -> void:
	ap.cayo(b, b.pos())
	_contar(b, por, randf() < 0.2)
	b.a.visible = false
	b.a.process_mode = Node.PROCESS_MODE_DISABLED
	b.a.global_position.y -= 60.0                          # fuera de todo hasta que vuelva
	b.activo = false
	b.reaparece_t = _espera(b)
	b.set_meta("cuerpo_t", 0.0)

func murio_jugador(info: Dictionary) -> void:
	ap.cayo(yo, yo.pos())
	_contar(yo, _de(info.get("shooter")), str(info.get("zone", "")) == "head", info)
	yo.reaparece_t = _espera(yo)

## Lo que falta para volver: el tiempo elegido o, por oleadas, hasta la próxima (con 1,5 s como mínimo: caer justo antes no es volver enseguida).
func _espera(b = null) -> float:
	if regla != null and b != null and regla.espera(b) >= 0.0:
		return regla.espera(b)
	if oleada <= 0.0:
		return maxf(float(cfg.reaparece), 0.1)
	var f := oleada - fmod(transcurrido, oleada)
	return f if f > 1.5 else f + oleada

func sumar(eq: int, n: float) -> void:
	puntos[eq] = maxf(puntos[eq] + n, 0.0)

func _contar(b, por, cabeza: bool, info := {}) -> void:
	b.vivo = false
	b.muertes += 1
	if por != null and por != b and por.eq == b.eq:           # fuego amigo
		por.puntos -= 100
		if modo in ["duelo", "franco"]:
			sumar(por.eq, -1.0)
		if por == yo:
			aviso.emit("BAJASTE A UN COMPAÑERO", COLOR[2])
	if por != null and por != b and por.eq != b.eq:
		por.bajas += 1
		por.puntos += 100 + (25 if cabeza else 0)
		por.cabezas += 1 if cabeza else 0
		match modo:
			"duelo", "franco": puntos[por.eq] += 1.0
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
	if regla != null:
		regla.cayo(b, por, info)
	DATOS.cayo(yo, b, por, info)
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
	if regla != null:
		regla.volvio(b)

## Rondas: todos otra vez en su base, de pie y con todo.
func todos_a_su_lugar() -> void:
	for t in TRAMPA.puestas:
		t.queue_free()
	ap.otra_ronda()
	for b in gente:
		if b != yo:
			_volver(b)
	yo.vivo = true
	juego.volver_jugador()
	yo.a.protegido = 0.0
	if regla != null:
		regla.volvio(yo)

# ------------------------------------------------------------------------------------------------ cuadro a cuadro

func _physics_process(dt: float) -> void:
	if fin or yo == null:
		return
	for b in _en_orden():
		if b == yo or not b.vivo:
			continue
		if b.activo:
			b.tick(dt)

## Todos, un cuadro del derecho y otro del revés: si dos se tiran en el mismo cuadro, no gana siempre el que está primero en la lista (o sea, el equipo 1).
## La torre hereda este recorrido y sigue como siempre, en su orden (`ap` es null).
func _en_orden() -> Array:
	if ap == null or Engine.get_process_frames() % 2 == 0:
		return gente
	var r := gente.duplicate()
	r.reverse()
	return r

const DOTACION := preload("res://systems/modes/dotacion.gd")
const DATOS := preload("res://systems/modes/datos.gd")
const RIV := preload("res://systems/ai/rivales.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const TRAMPA := preload("res://systems/weapons/trampa.gd")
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
	for b in _en_orden():
		if b.vivo and not b.activo and not b.es_jugador:
			b.lejos(dt)
	ap.tic(dt)
	_volver_los_que_tocan(dt)
	_lod(dt)
	_reglas(dt)
	_seg += dt
	if _seg >= 1.0:
		_seg -= 1.0
		_cada_segundo()

func _volver_los_que_tocan(dt: float) -> void:
	if not vuelve_solo():
		return
	var listo := false
	for b in _en_orden():
		if b.vivo:
			continue
		b.reaparece_t -= dt
		if listo:
			continue
		if regla != null and not regla.puede_volver(b):       # el que tiene el cuartel no vuelve: cuando se termina, enseguida y no todos en el mismo cuadro
			b.reaparece_t = maxf(b.reaparece_t, 0.5)
			continue
		if b != yo:
			b.set_meta("cuerpo_t", float(b.get_meta("cuerpo_t", 0.0)) - dt)
			# el cuerpo queda un rato; si lo estás mirando espera un poco más
			if b.reaparece_t <= 0.0 and (float(b.get_meta("cuerpo_t")) <= 0.0 or not _a_la_vista(b.a.global_position + Vector3(0, 0.4, 0))) and not ap.conviene_esperar(b):
				_volver(b)
				listo = true                               # uno por cuadro: sin tirones (a los demás igual les corre el reloj)
		elif b.reaparece_t <= 0.0 and not ap.conviene_esperar(b):
			b.vivo = true
			juego.volver_jugador()
			b.a.protegido = APARICION.PROTEGE_S
			if regla != null:
				regla.volvio(b)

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
		var on := i < max_activos
		if on != b.activo:
			b.activo = on
			b.a.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

# ------------------------------------------------------------------------------------------------ reglas

func en_zona(b, z: Dictionary) -> bool:
	var p: Vector3 = b.pos()
	return b.vivo and p.x >= z.rect[0] and p.x <= z.rect[2] and p.z >= z.rect[1] and p.z <= z.rect[3] and absf(p.y - z.y) < 1.4

## Zonas que se pueden tomar ahora.
func zonas_vivas() -> Array:
	if regla != null:
		return regla.zonas_vivas()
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
	if int(z.duenio) != 0 and n[3 - int(z.duenio)] > 0 and int(z.get("n%d" % (3 - int(z.duenio)), 0)) == 0:
		_a_defender(z)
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

## Se le metieron a un equipo en lo suyo: los dos más cercanos que no estén en otra pelea dejan lo que hacían y van a sacarlos.
func _a_defender(z: Dictionary) -> void:
	var l: Array = gente.filter(func(b): return b != yo and b.vivo and b.eq == int(z.duenio) and not b.ve and not en_zona(b, z) and b.orden.get("zona") != z)
	l.sort_custom(func(a, b): return a.pos().distance_squared_to(z.c) < b.pos().distance_squared_to(z.c))
	for b in l.slice(0, 2):
		b.orden = orden_zona(b, z)
		b.orden_t = _rng.randf_range(6.0, 9.0)
		b._destino = Vector3.INF                               # que rehaga el camino en el próximo pensamiento
		b.ri = b.ruta.size()

const COLINA_S := 60.0
const COLINA_AVISO := 10.0
## La que viene, cuando falta poco para la mudanza ({} = todavía no).
func colina_proxima() -> Dictionary:
	return zonas[(colina_i + 1) % zonas.size()] if modo == "colina" and zonas.size() > 1 and colina_t > COLINA_S - COLINA_AVISO else {}

func _reglas(dt: float) -> void:
	if regla != null:
		regla.tic(dt)
	else:
		for z in zonas_vivas():
			_tomar(z, dt)
	match modo:
		"colina":
			var antes := colina_t
			colina_t += dt
			if zonas.size() > 1 and antes < COLINA_S - COLINA_AVISO and colina_t >= COLINA_S - COLINA_AVISO:
				aviso.emit("EN %d S SE MUDA A: %s" % [int(COLINA_AVISO), str(colina_proxima().n).to_upper()], Color(1.0, 0.8, 0.3))
				for b in gente:                                # una parte se adelanta; el resto exprime la que está
					if b != yo and not en_zona(b, zonas_vivas()[0]):
						b.orden_t = _rng.randf_range(0.0, 3.0)
			if colina_t >= COLINA_S:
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
	if subita:
		_subita_t -= dt
		if puntos[1] != puntos[2] or _subita_t <= 0.0:
			_final(1 if puntos[1] > puntos[2] else (2 if puntos[2] > puntos[1] else 0))
	elif not por_rondas():
		tiempo -= dt
		if tiempo <= 0.0:
			tiempo = 0.0
			_por_tiempo()

func _cada_segundo() -> void:
	match modo:
		"conquista":                                             # un punto cada dos segundos por zona: da tiempo a recuperarlas
			_par = not _par
			for z in zonas if _par else []:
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
	if regla != null:
		regla.segundo()
	var meta := float(cfg.meta)
	if meta <= 0.0 or fin:
		return
	if modo in ["duelo", "conquista", "colina", "baja", "cuartel", "franco"]:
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
var presa_s := {}                            ## quién → segundos que aguantó siendo la presa
var _par := false
func segundos_presa(b) -> int:
	return int(presa_s.get(b, 0))

## Se terminó el reloj. Por equipos y empatados: MUERTE SÚBITA, el primero que se pone adelante gana (90 s como mucho).
func _por_tiempo() -> void:
	if regla != null and regla.por_tiempo():
		return
	if not equipos():
		_final_solo(tabla()[0])
	elif puntos[1] == puntos[2] and modo != "vagones":
		subita = true
		_subita_t = 90.0
		aviso.emit("MUERTE SÚBITA: EL PRÓXIMO PUNTO GANA", Color(1.0, 0.8, 0.3))
	else:
		_final(1 if puntos[1] > puntos[2] else (2 if puntos[2] > puntos[1] else 0))

## El número que vale para ganar en los modos sin equipos: bajas, segundos de presa o escalón.
func valor(b) -> int:
	if regla != null:
		return regla.valor(b)
	return segundos_presa(b) if modo == "caza" else b.bajas

func tabla() -> Array:
	var t := gente.duplicate()
	var solo := not equipos()
	t.sort_custom(func(x, y):
		var vx := valor(x) if solo else 0
		var vy := valor(y) if solo else 0
		if vx != vy:
			return vx > vy
		return x.puntos > y.puntos if x.puntos != y.puntos else x.muertes < y.muertes)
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
		r["esp"] = DATOS.cierre(yo.a)
	if medallas != null:
		r.merge({"medallas": medallas.ganadas.duplicate(), "racha": medallas.racha_max, "dano": roundi(medallas.dano)})
	if modo != "practica" and not sin_premio:
		DATOS.sumar(modo, yo.bajas, yo.muertes, yo.cabezas, bool(r.gano))
		RIV.guardar()
		preload("res://systems/modes/premios.gd").cobrar(r)
	termino.emit(r)

# ------------------------------------------------------------------------------------------------ bomba

func sitios() -> Array:
	var r := []
	var tm = mapa.d.get("tamanos", {}).get(mapa.tam)
	for q in tm.bombas if tm != null and tm.has("bombas") else mapa.d.get("bombas", []):
		r.append({"id": str(q.id), "c": Vector3(float(q.c[0]), float(q.y), float(q.c[1]))})
	return r

func atacan() -> int:
	return int(ronda.get("ataca", 1))

func _ronda_nueva(primera := false) -> void:
	var n := 1 if primera else int(ronda.n) + 1
	var tramo := maxi(int(float(cfg.meta)) - 1, 1)             # se cambia de lado cuando alguien puede estar a una de ganar, no siempre en la cuarta
	var at := 1 if ((n - 1) / tramo) % 2 == 0 else 2
	var cambio: bool = not primera and at != int(ronda.ataca)
	ronda = {"n": n, "ataca": at, "t": float(cfg.min) * 60.0, "estado": "libre", "plantada": null, "bt": 0.0, "prog": {}, "espera": 0.0, "lleva": null, "alarma": -1, "alarma_t": 0.0,
		"sitio": _rng.randi() % maxi(sitios().size(), 1)}
	if not primera:
		_lados = {1: "A", 2: "B"} if at == 1 else {1: "B", 2: "A"}
		todos_a_su_lugar()
	if cambio:
		aviso.emit("CAMBIO DE LADO · %s" % ("PLANTÁ LA CARGA EN A O B" if at == 1 else "DEFENDÉ A Y B"), Color(1.0, 0.8, 0.3))
		return
	aviso.emit("RONDA %d · %s" % [n, "PLANTÁ LA CARGA EN A O B" if at == 1 else "DEFENDÉ A Y B"], COLOR[1])

func _fin_ronda(eq: int, motivo: String) -> void:
	if ronda.estado == "fin":
		return
	ronda.estado = "fin"
	ronda.gana = eq
	ronda.motivo = motivo
	ronda.espera = 4.5
	puntos[eq] += 1.0
	aviso.emit("%s · %s" % ["RONDA GANADA" if eq == 1 else "RONDA PERDIDA", motivo], COLOR[eq])

func _bomba(dt: float) -> void:
	juego.pide_uso = false
	_en_el_piso("c4", ronda.plantada.c if ronda.plantada != null else null)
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
		if not yo.vivo:
			ronda.t = minf(ronda.t, 45.0)                       # caíste: que no te quedes mirando la ronda entera
		if vat == 0:
			_fin_ronda(de, "ATACANTES ELIMINADOS")
		elif vde == 0:
			_fin_ronda(at, "DEFENSORES ELIMINADOS")
		elif ronda.t <= 0.0:
			_fin_ronda(de, "SE TERMINÓ EL TIEMPO")
		_alarma(de, dt)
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
			Explosion.efecto(ronda.plantada.c + Vector3.UP * 0.4, 1.8)
			Sfx.play("explosion", ronda.plantada.c, 4.0)
			TimeFx.shake(0.7)
			_fin_ronda(at, "LA CARGA EXPLOTÓ")
		elif vde == 0:
			_fin_ronda(at, "DEFENSORES ELIMINADOS")
		else:
			_accion_bomba(de, ronda.plantada, 5.0, dt, func(b):
				b.puntos += 250
				_fin_ronda(de, "CARGA DESACTIVADA"))

## Los que defienden se avisan: si uno está a los tiros cerca de un sitio, a los dos segundos los demás dejan el otro y van a ayudar.
func _alarma(de: int, dt: float) -> void:
	if int(ronda.alarma) >= 0:
		return
	var ss := sitios()
	var k := -1
	for b in gente:
		if b.vivo and b.eq == de and b.ve:
			for i in ss.size():
				if b.pos().distance_to(ss[i].c) < 14.0 and (k < 0 or b.pos().distance_to(ss[i].c) < b.pos().distance_to(ss[k].c)):
					k = i
	if k < 0:
		return
	ronda.alarma_t += dt
	if float(ronda.alarma_t) > 2.0:
		ronda.alarma = k
		for b in gente:
			if b.eq == de:
				b.orden_t = minf(b.orden_t, _rng.randf_range(0.1, 1.2))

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
	var c := Vector3.INF
	var id := _centro()
	for q in mapa.d.get("captura", []):
		if str(q.id) == id:
			c = Vector3((float(q.rect[0]) + float(q.rect[2])) * 0.5, float(q.y), (float(q.rect[1]) + float(q.rect[3])) * 0.5)
	if c == Vector3.INF or not _se_juega(c):                    # el mapa no lo dice, o esa zona queda afuera del tamaño elegido
		c = zona_centro().c
	var i: int = nav.cerca(c)
	maletin = {"pos": nav.p[i] if i >= 0 else c, "lleva": null, "t": 0.0}

const COSAS := preload("res://systems/actor/equipo.gd")
var _cosa: Node3D                            ## lo que está en el piso: el maletín suelto o la carga plantada
func _en_el_piso(id: String, donde) -> void:
	if donde == null:
		if _cosa != null:
			_cosa.visible = false
		return
	if _cosa == null:
		_cosa = Node3D.new()
		juego.add_child(_cosa)
		var o = COSAS.objeto(id)
		if o != null:
			var b: AABB = o.mesh.get_aabb()
			o.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z)
			_cosa.add_child(o)
	_cosa.visible = true
	_cosa.global_position = donde

func _maletin(dt: float) -> void:
	var l = maletin.lleva
	_en_el_piso("maletin", maletin.pos if l == null else null)
	for b in gente:
		if b.a != null and is_instance_valid(b.a):
			b.a.lastre = 0.8 if b == l else 1.0                    # con el maletín no se corre a fondo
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
	if regla != null and not regla.orden_vale(b, o):
		return false
	if o.has("zona"):
		var z: Dictionary = o.zona
		return z in zonas_vivas() or z == colina_proxima()
	if o.has("persona"):
		return o.persona.vivo
	return true

func _orden(tipo: String, p: Vector3, radio := 1.0, extra := {}) -> Dictionary:
	var o := {"tipo": tipo, "pos": p, "radio": radio}
	o.merge(extra)
	return o

## Un punto cerca de ahí donde no haya parado (ni esté por pararse) uno de los propios: dos en el mismo lugar se ven uno adentro del otro.
## `a_la_vista`: además, desde donde se vea ese lugar (el que cuida un sitio desde el cuarto de al lado no cuida nada).
func _hueco(b, c: Vector3, r: float, a_la_vista := false) -> Vector3:
	var q: Vector3 = nav.azar_cerca(c, r)
	for k in 12 if a_la_vista else 5:
		if _suelto(b, q) and (not a_la_vista or _cuida(q, c, k < 7)):
			break
		q = nav.azar_cerca(c, r)
	return q

## Desde `q` se cuida `c`: lo ve y, si se puede pedir, tiene algo al lado donde cubrirse.
func _cuida(q: Vector3, c: Vector3, con_reparo: bool) -> bool:
	if con_reparo and nav.cob[maxi(nav.cerca(q), 0)] == 0:
		return false
	return espacio().intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 1.5, 0), c + Vector3(0, 0.9, 0), 1 | 16)).is_empty()

func _suelto(b, q: Vector3) -> bool:
	for o in gente:
		if o != b and o.vivo and o.eq == b.eq and (o.pos().distance_to(q) < 1.1 or (o != yo and (o.orden.get("pos", Vector3.INF) as Vector3).distance_to(q) < 1.1)):
			return false
	return true

## Ir a esa zona: los primeros, adentro; si ya hay dos propios sosteniéndola, los demás se plantan en los accesos en vez de amontonarse.
func orden_zona(b, z: Dictionary) -> Dictionary:
	var adentro := 0
	for o in gente:
		if o != b and o.eq == b.eq and o.vivo and (en_zona(o, z) or (o != yo and o.orden.get("zona") == z and not o.orden.get("cubre", false))):
			adentro += 1
	if z.duenio == b.eq and adentro >= 2 and not z.pelea:
		return _orden("zona", _hueco(b, z.c, maxf(float(z.rect[2]) - float(z.rect[0]), float(z.rect[3]) - float(z.rect[1])) * 0.5 + 4.0), 1.0, {"zona": z, "cubre": true})
	var i := -1
	for _k in 5:
		i = nav.cerca(Vector3(_rng.randf_range(z.rect[0] + 0.4, z.rect[2] - 0.4), z.y, _rng.randf_range(z.rect[1] + 0.4, z.rect[3] - 0.4)))
		if i >= 0 and _suelto(b, nav.p[i]):
			break
	var o := _orden("zona", nav.p[i] if i >= 0 else z.c, 0.8, {"zona": z})
	if z.duenio != b.eq or z.pelea:
		o["entra"] = _rng.randf_range(7.0, 16.0)
	return o

func orden_para(b) -> Dictionary:
	if regla != null:
		var q: Dictionary = regla.orden(b)
		if not q.is_empty():
			return q
	match modo:
		"conquista", "colina", "vagones":
			var z := _zona_para(b)
			if not z.is_empty():
				return orden_zona(b, z)
		"bomba":
			var ss := sitios()
			if not ss.is_empty():
				if ronda.estado == "plantada":
					var primero = _mas_cerca(3 - atacan(), ronda.plantada.c)
					if b.eq != atacan():
						if b == primero:
							return _orden("accion", ronda.plantada.c, 0.6)
						return _orden("zona", _hueco(b, ronda.plantada.c, 5.0), 1.0)
					return _orden("zona", _hueco(b, ronda.plantada.c, 8.0), 1.0)
				if b.eq == atacan():
					var s: Dictionary = ss[int(ronda.sitio) % ss.size()]
					if b == _mas_cerca(b.eq, s.c):
						return _orden("accion", s.c, 0.6)
					if _puesto(b) >= 3 and ronda.t > float(cfg.min) * 30.0:            # de cinco van tres; los otros aprietan por el otro sitio, así no se lo dejan solo
						s = ss[(int(ronda.sitio) + 1) % ss.size()]
					return _orden("zona", _hueco(b, s.c, 6.0), 1.0)
				var k: int = _puesto(b) % ss.size()
				if int(ronda.alarma) >= 0 and _puesto(b) != 4:             # se sabe por dónde vienen: van todos ahí menos uno, que cuida el otro
					k = int(ronda.alarma)
				return _orden("zona", _hueco(b, ss[k].c, 6.5, true), 1.0)
		"maletin":
			var l = maletin.lleva
			if l == b:
				return _orden("base", base(b.eq), 0.8, {"urgente": b.pos().distance_to(base(b.eq)) < 14.0})
			if l == null:
				if b == _mas_cerca(b.eq, maletin.pos) or b.pos().distance_to(maletin.pos) < 5.0:
					return _orden("maletin", maletin.pos, 0.4)
				return _orden("zona", _hueco(b, maletin.pos, 7.0), 1.0)      # el resto cubre al que lo va a buscar
			if l.eq == b.eq:
				return _orden("escolta", l.pos(), 1.0, {"sigue": l, "persona": l, "al": Vector3(2.4, 0, 0).rotated(Vector3.UP, TAU * float(gente.find(b) % 5) / 5.0)})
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
	return _orden("patrulla", _hueco(b, mejor, 2.2), 1.2)

## Qué número es en su equipo (0, 1, 2…).
func _puesto(b) -> int:
	return gente.filter(func(o): return o.eq == b.eq).find(b)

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
	var pr := colina_proxima()
	if not pr.is_empty() and not en_zona(b, zs[0]) and _rng.randf() < 0.6:
		return pr
	var mejor := {}
	var mv := -1e9
	var cuida: bool = gente.find(b) % 3 == 0                   # uno de cada tres se queda con lo que ya es suyo
	for z in zs:
		var asignados := 0
		var ajenos := 0
		for o in gente:
			if not o.vivo or o == b:
				continue
			if o.eq == b.eq:
				asignados += int(o.orden.get("zona") == z or (o == yo and en_zona(o, z)))
			else:
				ajenos += int(en_zona(o, z))
		var v := 0.0
		if z.duenio != b.eq:
			v += 14.0
		elif ajenos > 0:
			v += 24.0                                           # nos la están sacando
		elif cuida:
			v += 12.0
		if z.pelea:
			v += 18.0                                           # donde ya se está peleando hace falta uno más
		v -= b.pos().distance_to(z.c) * 0.25 + (maxi(asignados - 1, 0) * 6.0 if zs.size() > 1 else 0.0) - (6.0 if asignados == 1 else 0.0)       # de a dos: uno solo no toma nada
		v += _rng.randf() * 6.0
		if v > mv:
			mv = v
			mejor = z
	return mejor

## Para tests/medir_partidas: lo propio del modo, en números.
func medir() -> Dictionary:
	var r := {"subita": subita, "vuelta": ap != null and ap.vuelta}
	if ap != null:
		r["cerca"] = ap.cerca
		r["cerca_pudiendo"] = ap.cerca_pudiendo
	if regla != null:
		r.merge(regla.medir())
	return r
