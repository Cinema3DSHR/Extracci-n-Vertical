extends RefCounted
## EL DIRECTOR DE LA EXTRACCIÓN (30/12/2026; nació como ritmo.gd, que hacía sólo lo de EL RITMO). Mira el edificio desde arriba y reparte: quién entra, a qué se dedica cada
## grupo, dónde se cruzan y cada cuánto se calcula al que nadie ve. NO decide por nadie: ver, oír, recordar, pelear, revisar y escaparse son cosa de cada uno (bot_humano.gd).
##  · PERSONAS: las pide al padrón (systems/ai/padron.gd) y al final le anota lo que hizo cada una. Estar en la lista no es estar jugando: en el edificio hay a lo sumo tantas
##    como cuerpos tenga el contrato (9 a 18), y con el cuerpo despierto, las que están cerca del jugador (hasta 7).
##  · ACTIVIDADES: cada grupo anda en algo con principio, final y resultado, y lo que sigue sale de cómo le fue. Un tiroteo lo corta; si sobrevive, puede retomarlo.
##  · CRUCES: manda gente a LUGARES. Nunca le pasa a nadie dónde está otro. De vos sólo corre el último sitio donde alguien te vio, te oyó o vio lo que dejaste abierto; dónde estás de verdad se mira nada más
##    que para dejarte en paz un rato después de pelear.
##  · AGENDA: al que está lejos se lo calcula cuando le toca (cerca de vos, 8 veces por segundo; tranquilo y lejos, una por segundo) y no en todos los cuadros.
## Sin class_name (paquete de código). Todo lo demás: docs/DIRECTOR.md.

const PAD := preload("res://systems/ai/padron.gd")
const RIV := preload("res://systems/ai/rivales.gd")
const EQ := preload("res://systems/ai/equipado.gd")
const RIESGO := preload("res://systems/ai/riesgo.gd")

## Para apagar una parte (docs/DIRECTOR.md, «Cómo se apaga»): cada una vuelve a lo de la 0.99.32 sin tocar las otras.
const CON_PADRON := true                     ## false: gente nueva en cada incursión, sin ficha
const CON_ACTIVIDADES := true                ## false: cada grupo sube de piso al azar cuando termina
const CON_AGENDA := true                     ## false: todos en todos los cuadros

const CADA := [22.0, 42.0]                   ## s entre un cruce y otro (uno solo por vez en todo el edificio)
const ALCANCE := 62.0                        ## cuánto está dispuesto a caminar alguien (un piso vale 6)
const DEJA := 60.0                           ## s que un grupo lleva en lo suyo antes de que valga la pena que lo deje para ir a mirar otra cosa
const CALMA := 110.0                         ## s sin mandar a nadie a tu piso ni a los de al lado después de tu última pelea
const ESTILO := {"saco": 1.5, "tactico": 1.0, "solo": 0.9, "emboscada": 0.45, "saqueo": 0.35}
const PATRULLA := {"saco": 1.6, "tactico": 1.1, "solo": 0.8, "emboscada": 0.5, "saqueo": 0.3}
const CUPO := {"saqueo": 1.0, "armarse": 0.8, "golpe": 0.5, "patrulla": 0.35, "disputa": 0.5}      ## cuánto revisa en ese piso según a qué fue
const GORDO := ["caja_fuerte", "cajero", "vitrina_joyas", "caja_armas", "caja_militar"]
const PRESUPUESTO := 1500                    ## millonésimas de s por cuadro para los que están lejos; lo que no entra, al cuadro siguiente

var m                                        ## incursion.gd
var inc := ""                                ## número de esta incursión (con ése se cierra, una sola vez)
var padron := true                           ## false en AJUSTES › MEDIR: gente armada con semillas fijas, para comparar una pasada con otra
var barrio := -1                             ## primer piso de la franja caliente (−1: el mapa no tiene)
var idas := 0
var hizo := {}                               ## número → lo que hizo en esta incursión
var act := {}                                ## grupo → a qué se dedica
var historia := []                           ## actividades terminadas: [s, grupo, qué, piso, cómo le fue]
var combates := []                           ## peleas entre grupos: {n, a, b, t0, t1, sim, cayeron, fin}
var altas := []                              ## grupos que entraron con la incursión empezada: [s, grupo, cuántos]
var agotado := false                         ## no queda nadie disponible en el padrón

func _init(incursion) -> void:
	m = incursion
	inc = "%d-%06d" % [int(Time.get_unix_time_from_system()), randi() % 1000000]
	padron = CON_PADRON and not (m.juego != null and m.juego.has_meta("medir"))
	if padron:
		if m.mundo.is_empty():
			PAD.de_aca()
			PAD.abrir()
			PAD.sembrar(m._rng)
		else:
			PAD.del_mundo(m.mundo.get("rivales", []))

# ------------------------------------------------------------------------------------------------ personas

## Uno para ese lugar del grupo: su número, o "" si no queda nadie. `con`: alguien que ya está en el grupo.
func toma(pide: Dictionary, con := "") -> String:
	return PAD.reservar(pide.merged({"con": con}), m._rng) if padron else ""

## Entró de verdad: desde acá, lo que haga cuenta.
func entra(b) -> void:
	if b.id != "" and PAD.pasar(b.id, PAD.EN_INCURSION):
		hizo[b.id] = {"res": "sigue", "bajas": 0, "cabezas": 0, "valor": 0, "mano": 0.0, "bolsillo": 0.0, "por": "", "te_bajo": 0, "lo_bajaste": 0}
	if not act.has(b.eq):
		act[b.eq] = _nueva("saqueo", b.piso(), b.pos(), b)

## Lo que se mueve la mano de cada uno cuando `x` le gana a `y`: mucho si nadie lo esperaba, casi nada si era lo lógico.
static func _gana(x: float, y: float) -> float:
	return 0.25 * (1.0 - 1.0 / (1.0 + pow(10.0, (y - x) / 4.0)))

func _mano(b) -> float:
	return float(m.nivel) if b == m.yo else float(PAD.ficha(b.id).get("h", 5.0))

## Cayó uno. Cada persona cae una sola vez por incursión: si llega dos veces la misma noticia, la segunda no cuenta.
func cayo(b, por, cabeza: bool) -> void:
	if b != m.yo and b.id != "":
		if not hizo.has(b.id) or hizo[b.id].res != "sigue":
			return
		PAD.pasar(b.id, PAD.NO_DISPONIBLE)
	var d: float = _gana(_mano(por), _mano(b)) if por != null and por != b and padron else 0.0
	if b != m.yo and b.id != "":
		var q: Dictionary = hizo[b.id]
		q.res = "cayo"
		q.mano -= d
		q.bolsillo -= 0.22
		q.por = "vos" if por == m.yo else (por.id if por != null and por != b else "")
		q.lo_bajaste += int(por == m.yo)
	if por != null and por != b and por != m.yo and hizo.has(por.id):
		var q: Dictionary = hizo[por.id]
		q.bajas += 1
		q.cabezas += int(cabeza)
		q.mano += d
		q.te_bajo += int(b == m.yo)
	if por != null and por != b:
		var c = _peleas.get(_par(b.eq, por.eq))
		if c != null:
			c.cayeron.append([b.nombre, por.nombre])
	if b.esc != null and b.esc.vivos() == 0:
		_terminar(b.eq, "cayeron")

## Se fue con lo que juntó.
func salio(b) -> void:
	if b.id == "" or not hizo.has(b.id) or hizo[b.id].res != "sigue":
		return
	PAD.pasar(b.id, PAD.NO_DISPONIBLE)
	var q: Dictionary = hizo[b.id]
	q.res = "salio"
	q.valor = b.valor()
	q.bolsillo += 0.15 + clampf(q.valor / 20000.0, 0.0, 0.5) + (clampf((EQ.valor(b) - int(b.get_meta("entro_con", 0))) / 6000.0, 0.0, 0.4) if b.has_meta("equipo") else 0.0)
	if b.esc != null and not b.esc.l.any(func(o): return o != b and o.vivo and not o.afuera):
		_terminar(b.eq, "se fueron")

## Terminó la incursión: a cada uno, lo suyo. Los que seguían adentro no ganan ni pierden la salida.
func cerrar() -> void:
	if not padron:
		return
	if m.sin_premio:                                              # no contó para vos: para ellos tampoco
		PAD.abrir()
		return
	PAD.cerrar(inc, hizo)

## Lo que hizo cada rival del mundo, como lo espera el servidor (centésimas, sin decimales).
func parte() -> Dictionary:
	var o := {}
	for id in hizo:
		if str(id).begins_with("W"):
			var q: Dictionary = hizo[id]
			o[str(id).substr(1)] = {"res": q.res, "bajas": int(q.bajas), "cabezas": int(q.cabezas), "valor": int(q.valor), "mano_c": roundi(float(q.mano) * 100.0), "bolsillo_c": roundi(float(q.bolsillo) * 100.0),
				"te_bajo": int(q.te_bajo), "lo_bajaste": int(q.lo_bajaste), "por": str(q.por)}
	return o

# ---- los que van llegando

var _cola := {}                              ## el próximo grupo: se lo llama de a uno por segundo, así nadie lo nota

## Una vez por segundo. `falta`: si hay lugar para gente nueva.
func llamar(falta: bool) -> void:
	if not falta or agotado or (not _cola.is_empty() and _cola.gente.size() == _cola.pide.size() and _cola.get("ya", 0) >= _cola.pide.size()):
		return
	if _cola.is_empty():
		_cola = RIV.escuadra(4, m.torre.plantas, m._rng)
		_cola.pide = m._quieren(_cola)
		_cola.ids = []
		_cola.ya = 0
		return
	var id := toma(_cola.pide[_cola.ya], _cola.ids[0] if not _cola.ids.is_empty() else "")
	if id == "" and padron:                                      # no queda nadie más: entran los que haya
		for k in ["pide", "gente"]:
			_cola[k] = _cola[k].slice(0, _cola.ids.size())
		if _cola.ids.is_empty():
			_cola = {}
			agotado = true
			m.anota("no quedan rivales disponibles")
		return
	_cola.ids.append(id)
	_cola.ya += 1

## El grupo que ya está en la puerta, de a lo sumo `n`. {} si todavía no hay.
func proximo(n: int) -> Dictionary:
	if _cola.is_empty() or _cola.ya < _cola.pide.size() or n < 1:
		return {}
	var e := _cola
	_cola = {}
	for id in e.ids.slice(n):                                    # no hay lugar para todos: los demás quedan para otra vez
		PAD.pasar(id, PAD.DISPONIBLE)
	for k in ["pide", "gente", "ids"]:
		e[k] = e[k].slice(0, n)
	if e.gente.size() == 1:
		e.estilo = "solo"
	return e

# ------------------------------------------------------------------------------------------------ el edificio

var _pisos := []                             ## piso → {v: cuánto promete, armas, gordo: [muebles que valen el viaje], hay: [muebles sin llave]}
var _vmax := 1.0
var _amax := 1.0

## Lo que cualquiera que conoce el edificio sabe de cada piso. Sale de los muebles, nunca de lo que alguien ya abrió. Lo hace la pantalla de carga.
func mirar_edificio() -> void:
	var hoy = m.torre._por.get(str(m.dia.get("lugar", {}).get("en", ""))) if m.torre.get("_por") != null else null      # el lugar del día lo sabe todo el mundo: tira un poco más
	for k in m.torre._pisos.size():
		var p := {"v": 0.0, "armas": 0.0, "gordo": [], "hay": []}
		for s in m.torre.planta(k):
			for c in s.botines:
				if m.botin.en_llave(c):
					continue
				p.v += m.interes(c.t) * (1.6 if s == hoy else 1.0)
				p.armas += float(EQ.DONDE.get(c.t, 0.0))
				p.hay.append(c)
				if c.t in GORDO:
					p.gordo.append(c)
		_vmax = maxf(_vmax, p.v)
		_amax = maxf(_amax, p.armas)
		_pisos.append(p)

## Un piso para el que ya andaba adentro: la mitad abajo (el shopping y los subsuelos) y la mitad en la franja caliente.
func piso(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(0, 5) if rng.randf() < 0.55 else barrio + rng.randi_range(0, 6)

func caliente(k: int) -> bool:
	return barrio >= 0 and k >= barrio and k <= barrio + 6

## Un lugar cualquiera de ese piso para ir a ver (si se dice `cerca`, del mismo sector).
func lugar(k: int, cerca := Vector3.INF) -> Vector3:
	var l: Array = _pisos[k].hay if k >= 0 and k < _pisos.size() else []
	if cerca != Vector3.INF:
		var s = m.torre.inst_en(cerca)
		var d := l.filter(func(c): return c.inst == s)
		l = d if not d.is_empty() else l
	return m.botin.frente(l[m._rng.randi() % l.size()]) if not l.is_empty() else m.torre.boca(clampi(k, 0, m.torre.plantas), 0)

# ------------------------------------------------------------------------------------------------ actividades

func _nueva(que: String, k: int, p: Vector3, b) -> Dictionary:
	return {"t": que, "k": k, "p": p, "desde": m.transcurrido, "limite": m.transcurrido + 200.0 + absi(k - b.piso()) * 12.0, "corte": "", "tenia": b.valor(), "falta": EQ.falta(b), "peleo": false, "eran": b.esc.vivos()}

## El que manda ya hizo lo que venía a hacer acá: ¿y ahora? {} = que lo decida solo.
func sigue(b, k: int) -> Dictionary:
	if _pisos.is_empty() or not CON_ACTIVIDADES:
		return {}
	var x: Dictionary = act.get(b.eq, {})
	if not x.is_empty() and x.corte != "" and x.k != k and m.transcurrido < x.limite and b.vida() > 0.6 and b.esc.vivos() >= x.eran and randf() < 0.75:
		x.corte = ""                                               # lo habían interrumpido y está entero: vuelve a lo suyo
		m.anota("retoma lo que hacía")
		return _ir_a(b, x, k)
	var fue := _como_fue(b, x)
	if not x.is_empty():
		_terminar(b.eq, fue)
	x = _proxima(b, k, x, fue)
	act[b.eq] = x
	m.anota("actividad: " + x.t)
	return _ir_a(b, x, k)

## Ya está: se va con lo que tiene. También es una actividad, y si se le cierra la salida vuelve a decidir.
func se_va(b) -> void:
	var x: Dictionary = act.get(b.eq, {})
	if x.get("t", "") == "salir":
		return
	if not x.is_empty():
		_terminar(b.eq, _como_fue(b, x))
	act[b.eq] = _nueva("salir", b.piso(), b.pos(), b)
	m.anota("actividad: salir")

func _como_fue(b, x: Dictionary) -> String:
	if x.is_empty():
		return ""
	if b.esc.vivos() < x.eran:
		return "con bajas"
	match x.t:
		"armarse": return "logrado" if EQ.falta(b) < x.falta - 0.04 else "en vano"
		"patrulla", "disputa": return "logrado" if x.peleo else "no había nadie"
		"salir": return "no pudo"
	return "logrado" if b.valor() > x.tenia + 150 else "en vano"

func _terminar(eq: int, fue: String) -> void:
	var x: Dictionary = act.get(eq, {})
	if x.is_empty():
		return
	act.erase(eq)
	historia.append([roundi(m.transcurrido), eq, x.t, x.k, fue])

## Qué hace después: sale de cómo es, de lo que le falta y de cómo le fue con lo anterior.
func _proxima(b, k: int, antes: Dictionary, fue: String) -> Dictionary:
	var f := EQ.falta(b)
	var carga: float = RIESGO.carga(b)
	var w := {
		"saqueo": 0.55 + b.q.codicia * 0.9,
		"armarse": 0.25 + f * 1.8 if f > 0.30 else 0.0,
		"golpe": (0.15 + b.q.codicia * 0.7) * (0.4 + 0.2 * b.grado),
		"patrulla": b.q.caza * float(PATRULLA.get(b.esc.estilo, 0.8)) * (1.0 - 0.5 * clampf(carga, 0.0, 1.0)) * (0.4 if b.vida() < 0.6 else 1.0)}
	if w.has(antes.get("t", "")):
		w[antes.t] *= 0.35 if fue != "logrado" else 0.6
	if antes.get("t", "") == "armarse" and fue == "logrado":       # ahora sí
		w.patrulla *= 1.5
		w.golpe *= 1.4
	if fue == "con bajas":                                          # perdió gente: se cuida, y se conforma con menos
		w.patrulla *= 0.3
		b.meta = int(b.meta * 0.7)
		b.quiere *= 0.6
	var que := "saqueo"
	var total := 0.0
	for q in w:
		total += w[q]
	var az := randf() * total
	for q in w:
		az -= w[q]
		if az <= 0.0:
			que = q
			break
	var j := _piso_para(que, b, k)
	return _nueva(que, j, lugar(j), b)

var _fueron := {}
func _piso_para(que: String, b, k: int) -> int:
	if not _fueron.has(b.eq):
		_fueron[b.eq] = {}
	var ya: Dictionary = _fueron[b.eq]                             # los pisos que este grupo ya revisó
	ya[k] = true
	var l := []
	var total := 0.0
	for j in range(maxi(k - 2, 0), mini(k + 4, m.torre.plantas) + 1):
		if j == k and que != "patrulla" or _pisos[j].hay.is_empty() or que == "golpe" and _pisos[j].gordo.is_empty():
			continue
		var v := 0.7
		match que:
			"saqueo": v = 0.2 + _pisos[j].v / _vmax
			"armarse": v = 0.1 + _pisos[j].armas / _amax
			"golpe": v = 0.4 + 0.15 * _pisos[j].gordo.size()
		v /= 1.0 + 0.5 * maxi(absi(j - k) - 1, 0)
		v *= (0.35 if j < k else 1.0) * (0.3 if ya.has(j) and que != "patrulla" else 1.0) * (1.6 if caliente(j) else 1.0)
		l.append([j, v])
		total += v
	var az := randf() * total
	for q in l:
		az -= q[1]
		if az <= 0.0:
			return q[0]
	return mini(k + 1, m.torre.plantas)

func _ir_a(b, x: Dictionary, k: int) -> Dictionary:
	var t: float = m.transcurrido
	if x.t == "golpe":
		var l: Array = _pisos[x.k].gordo
		if not l.is_empty():
			var c: Dictionary = l[randi() % l.size()]
			x.p = m.botin.frente(c)
			if not c.hecho and (c.get("quien") == null or not c.quien.vivo or c.quien == b):
				c.quien = b
				return {"t": "mueble", "c": c, "pos": x.p, "hasta": t + 60.0 + absi(k - x.k) * 11.0}
	if x.k == k:
		return {"t": "ver", "pos": x.p, "hasta": t + 40.0, "registra": 2}
	return {"t": "subir", "k": x.k, "pos": x.p}

## Cuánto revisa en el piso al que acaba de llegar, según a qué vino.
func cupo(b, normal: int) -> int:
	var x: Dictionary = act.get(b.eq, {})
	return maxi(roundi(normal * float(CUPO.get(x.get("t", ""), 1.0))), 1) if not x.is_empty() and x.k == b._piso_v else normal

# ---- lo que las corta

var _peleas := {}                            ## las que siguen: par de grupos → combate
static func _par(x: int, y: int) -> int:
	return mini(x, y) * 100000 + maxi(x, y)

## Uno está viendo a alguien de otro grupo (lo avisa él, cuando piensa): empieza o sigue un combate. Hay uno solo por par de grupos.
func pelea(b, quien) -> void:
	var k := _par(b.eq, quien.eq)
	var c = _peleas.get(k)
	if c == null:
		c = {"n": combates.size() + 1, "a": b.eq, "b": quien.eq, "t0": m.transcurrido, "t1": 0.0, "sim": true, "cayeron": [], "fin": ""}
		_peleas[k] = c
		combates.append(c)
	c.t1 = m.transcurrido
	if quien == m.yo or b == m.yo:
		_calma = maxf(_calma, CALMA)
		if quien == m.yo:
			te_notaron(quien.pos())
	if b.activo or quien.activo or quien == m.yo:                  # hay un cuerpo de por medio: se resuelve con balas
		c.sim = false
	for e in [b.eq, quien.eq]:
		if act.has(e):
			act[e].corte = "combate"
			act[e].peleo = true

func _mirar_peleas() -> void:
	for k in _peleas.keys():
		var c: Dictionary = _peleas[k]
		if m.transcurrido - c.t1 > 12.0:
			c.fin = "se separaron" if c.cayeron.is_empty() else "cayeron %d" % c.cayeron.size()
			_peleas.erase(k)

# ------------------------------------------------------------------------------------------------ el ritmo

var _t := 25.0
var _calma := 60.0
var _va := {}                                ## grupo → hasta cuándo anda en eso

## Que en un edificio enorme la gente se cruce. Cada tanto un grupo que está libre se va a un lugar donde otro grupo tiene lo suyo, o a dar una vuelta por la franja caliente. Ninguno
## de los dos sabe del otro hasta que lo ve o lo oye; si para cuando llega no hay nadie, no hay nadie.
func tic(dt: float) -> void:
	_calma -= dt
	_t -= dt
	if _t > 0.0:
		return
	_t = m._rng.randf_range(CADA[0], CADA[1])
	_mirar_peleas()
	var grupos := {}
	for b in m.gente:
		if b == m.yo or not b.vivo or b.afuera:
			continue
		if not grupos.has(b.eq):
			grupos[b.eq] = b.esc.jefe()
	for e in _va.keys():
		if m.transcurrido > _va[e] or not grupos.has(e):
			_va.erase(e)
	var mejor = null
	var mv := 0.12
	for e in grupos:
		var j = grupos[e]
		if _va.has(e) or not libre(j) or m.transcurrido - float(act.get(e, {}).get("desde", -1e9)) < DEJA:
			continue
		var v: float = float(ESTILO.get(j.esc.estilo, 1.0)) * (0.35 + j.q.caza) * m._rng.randf()
		if v > mv:
			mv = v
			mejor = j
	if mejor == null or _pisos.is_empty():
		return
	var k0: int = mejor.piso()
	var k := -1
	var p := Vector3.INF
	var md := ALCANCE
	var vos := false
	if m._rng.randf() < 0.75:                                       # donde otro grupo fue a hacer lo suyo
		for e in grupos:
			var x: Dictionary = act.get(e, {})
			if e == mejor.eq or x.is_empty() or _evita(x.k):
				continue
			var d: float = Vector2(x.p.x - mejor.pos().x, x.p.z - mejor.pos().z).length() * 0.5 + absi(x.k - k0) * 6.0
			if d < md:
				md = d
				k = x.k
				p = x.p
		var r := donde_te_notaron(RASTRO)                              # a vos, igual que a los demás: el último lugar que alguien pudo saber. Si hace rato que no te cruzás con nadie, tira más
		if r != Vector3.INF and m.yo.vivo and _van < 2 and m.transcurrido > _rastro_v:
			var kr: int = m.torre.piso_en(r)
			var d: float = (Vector2(r.x - mejor.pos().x, r.z - mejor.pos().z).length() * 0.5 + absi(kr - k0) * 6.0) * clampf(1.0 + _calma / 120.0, 0.35, 1.0)
			if d < md and not _evita(kr):
				md = d
				k = kr
				p = r
				vos = true
	if k < 0:
		k = clampi(k0 + m._rng.randi_range(-3, 3), 0, m.torre.plantas)
		if caliente(k0) or barrio < 0 or absi(barrio + 3 - k0) > 8:
			pass
		else:
			k = clampi(barrio + m._rng.randi_range(0, 6), maxi(k0 - 6, 0), mini(k0 + 6, m.torre.plantas))
		if _evita(k):
			return
		md = absi(k - k0) * 6.0 + 20.0
	if vos:                                                        # de a uno, y a lo sumo dos: hasta que te vuelvan a notar, nadie más
		_van += 1
		_rastro_v = m.transcurrido + 45.0
	idas += 1
	_va[mejor.eq] = m.transcurrido + 70.0 + md
	_terminar(mejor.eq, "lo dejó")
	act[mejor.eq] = _nueva("disputa", k, lugar(k, p), mejor)
	m.anota("va a ver quién anda")
	mejor.soplo(act[mejor.eq].p, 2)

## Después de una pelea tuya, un rato de calma: a tu piso y a los de al lado no se manda a nadie.
func _evita(k: int) -> bool:
	return _calma > 0.0 and m.yo.vivo and absi(k - m.yo.piso()) <= 1

## DÓNDE FUE LA ÚLTIMA VEZ QUE ALGUIEN TE NOTÓ: por dónde entraste, dónde te vieron, dónde hiciste un ruido que alguien oyó. Es lo único tuyo que puede correr de boca en boca, y se olvida: si
## después te moviste, van a un lugar donde ya no estás; si no hacés ruido, no va nadie.
const RASTRO := 300.0
const HALL := 11.0                           ## m desde la puerta del ascensor hasta donde se lee el cartel
var _rastro := Vector3.INF
var _rastro_t := -1e9
var _rastro_v := 0.0                         ## hasta cuándo hay alguien yendo
var _van := 0                                ## cuántos fueron ya
func te_notaron(p: Vector3) -> void:
	_rastro = p
	_rastro_t = m.transcurrido
	_van = 0
## Un tiro o una explosión se oyen en medio edificio; lo demás cuenta sólo si había alguien al alcance.
func se_oyo(p: Vector3, fuerza: float) -> void:
	if fuerza < 28.0 and not m.gente.any(func(b): return b != m.yo and b.vivo and not b.afuera and Vector2(b.pos().x - p.x, b.pos().z - p.z).length() + absf(b.pos().y - p.y) / 3.6 * 5.0 < fuerza * 1.3):
		return
	te_notaron(p)
## Viajaste en el ascensor. El número del piso se ve arriba de la puerta en todos los halls: si justo hay alguien esperando o pasando por uno, sabe dónde paró. Por la escalera no se entera nadie.
func ascensor(asc, van: Array) -> void:
	if m.yo == null or not m.yo.a in van:
		return
	var p: Vector3 = asc.to_global(asc.puerta_en(asc.piso))
	if m.gente.any(func(b): return b != m.yo and b.vivo and not b.afuera and Vector2(b.pos().x - p.x, b.pos().z - p.z).length() < HALL):
		te_notaron(p)
## Revisaste un mueble: quedó abierto. El que pase al lado mientras está fresco se da cuenta de que anda alguien, y el dato es el mueble, no vos. Si después de eso ya te vieron en
## otra parte, no agrega nada.
const FRESCO := 240.0
var _abiertos := []                          ## [dónde, cuándo]
func abriste(p: Vector3) -> void:
	_abiertos.append([p, m.transcurrido])
func _ven_abiertos(b) -> void:
	for h in _abiertos:
		if absf(b.pos().y - h[0].y) < 2.0 and Vector2(b.pos().x - h[0].x, b.pos().z - h[0].z).length_squared() < 36.0:
			te_notaron(h[0])
			_abiertos.clear()
			return
func donde_te_notaron(seg: float) -> Vector3:
	return _rastro if m.transcurrido - _rastro_t < seg else Vector3.INF

## ¿Está para ir a mirar? Sano, sin pelea, sin apuro por irse ni las manos en otra cosa importante. Al grupo que está entrando a un cuarto no se lo saca por la mitad.
func libre(b) -> bool:
	return b.esc.asalto.is_empty() and not b.ve and b._huye_t <= 0.0 and b.vida() > 0.6 and b._viaje.is_empty() and not str(b.plan.get("t", "")) in ["bordo", "sale", "salida", "auto", "caza", "ver"] and b.valor() < b.meta

# ------------------------------------------------------------------------------------------------ la agenda de los que nadie ve

var _ts := PackedFloat64Array()              ## cuándo le toca a cada uno, ordenado
var _bs := []                                ## a quién
var _mio := 0                                ## en qué piso estás (se mira cinco veces por segundo)
var _k := 1.0                                ## si el teléfono viene ahogado, a los de lejos se los calcula más espaciado
var _dt := 0.016
var despertares := 0
var gasto := 0                               ## millonésimas de s gastadas en los de lejos, en toda la incursión
var saltos := 0                              ## veces que alguien pasó de cuentas a cuerpo o al revés

## Lo pone en la agenda. `ya`: que le toque enseguida.
func simula(b, ya := true) -> void:
	b.sim_u = m.transcurrido
	_anota(b, m.transcurrido + (randf() * 0.1 if ya else cada(b)))

func _anota(b, t: float) -> void:
	b.sim_t = t
	var i := _ts.bsearch(t)
	_ts.insert(i, t)
	_bs.insert(i, b)

## Le pasó algo (le pegaron, lo llamaron): no espera a su turno.
func despierta(b) -> void:
	if b.sim_t > m.transcurrido + 0.15:
		_anota(b, m.transcurrido + 0.1)

## Cada cuánto conviene calcularlo.
func cada(b) -> float:
	if not CON_AGENDA:
		return 0.001
	var d := absi(b.piso() - _mio)
	if d <= 1:
		return 0.12
	if b.ve or b._huye_t > 0.0:
		return 0.25 * _k
	if b.alerta > 0.0 or b.blanco != null:
		return 0.40 * _k
	if not b._viaje.is_empty():                                     # las puertas del ascensor no esperan
		return 0.25
	if b._ocup > 0.0:                                               # con las manos en algo: justo cuando termina
		return clampf(b._ocup + 0.02, 0.1, 1.2)
	return (0.6 if d <= 3 else 1.0) * _k

## Una vez por cuadro: atiende a los que les toca, hasta donde alcance el tiempo. Si a nadie le toca es una sola comparación.
func simular(dt: float) -> void:
	_dt = lerpf(_dt, dt, 0.05)
	var t: float = m.transcurrido
	if _ts.is_empty() or _ts[0] > t:
		return
	var u := Time.get_ticks_usec()
	var g := 0
	while not _ts.is_empty() and _ts[0] <= t and g < PRESUPUESTO:
		var b = _bs[0]
		var s := _ts[0]
		_ts.remove_at(0)
		_bs.remove_at(0)
		if s != b.sim_t:                                            # se le cambió el turno después de anotarlo
			continue
		b.sim_t = -1.0
		if b.activo or not b.vivo or b.afuera:
			continue
		var d: float = minf(t - b.sim_u, 2.5)
		b.sim_u = t
		despertares += 1
		b.lejos(d)
		if b.vivo and not b.afuera and not b.activo:
			_anota(b, t + cada(b))
		g = Time.get_ticks_usec() - u
	gasto += Time.get_ticks_usec() - u

## Cinco veces por segundo, con la lista de cerca y lejos (incursion.gd · _lod).
func al_dia(piso_mio: int) -> void:
	_mio = piso_mio
	_k = 1.0 if _dt < 1.0 / 28.0 else 1.5
	while not _abiertos.is_empty() and _abiertos[0][1] < maxf(m.transcurrido - FRESCO, _rastro_t):
		_abiertos.pop_front()
	for b in m.gente:
		if b == m.yo or not b.vivo or b.afuera:
			continue
		if not b.activo and b.sim_t < m.transcurrido - 1.0:         # nadie se pierde de la agenda
			simula(b)
		if not _abiertos.is_empty():
			_ven_abiertos(b)

# ------------------------------------------------------------------------------------------------ para las pruebas y los registros

func resumen() -> Dictionary:
	var h := {}
	for x in historia:
		if not h.has(x[2]):
			h[x[2]] = {}
		h[x[2]][x[4]] = int(h[x[2]].get(x[4], 0)) + 1
	var con: Array = combates.filter(func(c): return not c.cayeron.is_empty())
	return {"idas": idas, "actividades": h, "combates": combates.size(), "simulados": combates.filter(func(c): return c.sim).size(), "con_bajas": con.size(), "altas": altas.size(),
		"padron": PAD.cuantos() if padron else 0, "usados": hizo.size(), "agotado": agotado, "despertares_s": snappedf(despertares / maxf(m.transcurrido, 1.0), 0.1),
		"us_por_despertar": roundi(gasto / maxf(despertares, 1)), "ms_por_s": snappedf(gasto / 1000.0 / maxf(m.transcurrido, 1.0), 0.01), "saltos": saltos}
