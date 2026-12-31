extends "res://systems/ai/bot_humano.gd"
## UN MERCENARIO DE LA CAMPAÑA. En calma hace su ronda o charla con el de al lado; no ve de golpe: va sospechando (`sos`, 0 … 1) según la luz, la distancia y la postura del
## otro. A media sospecha pregunta y va a mirar; si está seguro, grita, y recién cuando termina de gritar se enteran los demás: el que lo baja antes, sigue en silencio.
## Encuentra cuerpos, nota que el compañero no contesta y, con la alarma dada, pelea como los rivales de la extracción (bot_humano.gd). Nunca sabe dónde está el jugador:
## busca donde alguien lo vio u oyó. Sin class_name (paquete de código).

const LEJOS_M := 27.0                    ## más allá, en calma, no distingue a nadie
var est := "afuera"                      ## calma · duda (va a mirar) · alarma
var sos := 0.0
var _t_duda := 0.0                        ## s desde que algo le llamó la atención
var ronda: Array = []                    ## [punto, hacia dónde mira] …
var ri_r := 0
var pareja = null
var letra := "a"
var tramo := 0
var _quieto := 0.0                       ## s que le quedan en el puesto
var _duda_t := 0.0
var _duda_p := Vector3.INF
var _fue := false
var _grito := -1.0                       ## > 0: está gritando; al llegar a 0, se enteran todos
var _llama := -1.0                       ## s para extrañarse de que el compañero no contesta
var _ojo_a := Vector3.INF

func dice(que: String, cada := 0.0) -> bool:
	if not m.voces.tiene("merc_%s.%s" % [letra, que]):
		return false
	return m.voces.en("merc_%s.%s" % [letra, que], ojo(), cada, self, 2 if que in GRAVE else 0)
const GRAVE := ["descubre", "cuerpo", "herido", "cae_uno", "cae_pelado", "cae_rubio", "tiros", "suerte"]

## Dice dónde fue («He oído algo... en la escalera»): el lugar es el de verdad, así que escucharlo sirve.
const DONDE := {"escalera": "escalera", "núcleo": "escalera", "andén": "anden", "vía": "anden", "estación": "anden", "coche": "cocheras", "estaciona": "cocheras", "archivo": "archivo", "máquina": "maquinas", "caldera": "maquinas",
	"tablero": "maquinas", "pasillo": "pasillo", "corredor": "pasillo", "muelle": "muelles", "carga": "muelles", "ascensor": "ascensor", "banco": "banco", "sala": "sala", "hall": "sala", "vestuario": "habitacion",
	"celda": "habitacion", "oficina": "habitacion", "dormitorio": "habitacion", "baño": "habitacion"}
func dice_donde(p: Vector3) -> bool:
	var n: String = m.torre.nombre_amb(p).to_lower()
	for k in DONDE:
		if n.contains(k):
			var c: String = "en_" + DONDE[k]
			return m.voces.tiene("merc_%s.%s" % [letra, c]) and m.voces.hace("merc_%s.%s" % [letra, c]) > 25.0 and dice(c)
	return false

func puesto(l: Array, con = null) -> void:
	est = "calma"
	sos = 0.0
	ronda = l
	ri_r = 0
	pareja = con
	_grito = -1.0
	_llama = -1.0
	_quieto = randf_range(1.0, 5.0)
	_duda_p = Vector3.INF
	lugares = 0                            # no junta nada: trabaja
	orden = {"tipo": "patrulla", "radio": 0.6}

func tranquilo() -> bool:
	return vivo and not afuera and est == "calma" and sos < 0.35

func _pensar(dt: float) -> void:
	if _grito > 0.0:
		_grito -= dt
		if _grito <= 0.0:
			m.alarma(self)
	if est == "alarma":
		super._pensar(dt)
		return
	_linternas()
	if a.stunned > 0.4:
		return
	_mirar(dt)
	if est == "alarma":
		return
	_cuerpos()
	alerta = 0.0 if est == "calma" else 2.0
	if _llama > 0.0 and est == "calma":
		_llama -= dt
		if _llama <= 0.0 and pareja != null and not pareja.vivo:
			dice("sin_respuesta")
			dudar(pareja.pos() if pareja.a.global_position.y > -50.0 else pareja.get_meta("tirado", pos()), 0.0)
	if est == "duda":
		_dudando(dt)
	else:
		_hace_ronda(dt)

# ------------------------------------------------------------------------------------------------ ver y oír en calma

func _mirar(dt: float) -> void:
	var r = m.yo
	var ve_algo := false
	if r != null and r.vivo and not m.intocable:
		var o := ojo()
		var c: Vector3 = r.pecho()
		var d := o.distance_to(c)
		if d < LEJOS_M and absf(c.y - o.y) < 3.4:
			var p := Vector3(c.x - o.x, 0, c.z - o.z).normalized()
			var f: float = p.dot(a.aim_world())
			if (f > 0.55 or d < 1.4) and (_seve(o, c) or _seve(o, r.ojo())):
				ve_algo = true
				var k := se_nota(r, d)
				sos += dt * k * lerpf(1.05, 0.06, pow(clampf((d - 2.0) / 22.0, 0.0, 1.0), 0.7)) * (1.0 if f > 0.85 else 0.35) * m.dureza
				if d < 2.2 and f > 0.55:
					sos += dt * 1.5
				if sos >= 0.35:
					_ojo_a = r.pos()
	if not ve_algo:
		sos = maxf(sos - dt * (0.10 if est == "calma" else 0.03), 0.0)
	_t_duda = _t_duda + dt if est == "duda" else 0.0
	if est == "duda" and _t_duda < 1.8 and r != null and r.pos().distance_to(pos()) > 4.0:
		sos = minf(sos, 0.97)                                            # recién se dio vuelta: un momento para que el otro se esconda o lo baje
	if sos >= 1.0:
		descubre(m.yo)
	elif sos >= 0.42 and est == "calma":
		if randf() > 0.4 or not dice_donde(_ojo_a if _ojo_a != Vector3.INF else pos()):
			dice("oye")
		dudar(_ojo_a if _ojo_a != Vector3.INF else pos() + a.aim_world() * 4.0, 1.3)

func _seve(o: Vector3, c: Vector3) -> bool:
	return torre.linea(o, c) and not GRANADAS.tapa(o, c)

func oir_de(donde: Vector3, fuerza: float, quien) -> void:
	if est == "alarma":
		super.oir_de(donde, fuerza, quien)
		return
	if not vivo or afuera or _grito > 0.0:
		return
	var mio: bool = m.alex != null and quien == m.alex.a
	var tiro: bool = quien is Actor and quien.weapon() != null and quien.calor > 0.02 and fuerza > 5.5 and absf(quien.noise_level - fuerza) > 0.01
	if mio and not tiro:                                                 # el compañero sabe andar callado: no los delata él
		return
	var f: float = fuerza * a.mej.oye() * (1.0 - 0.8 * m.tapa())
	var ef: float = Vector2(donde.x - pos().x, donde.z - pos().z).length() + torre.losas(donde, pos()) * 5.0
	if ef > f:
		return
	if fuerza > 28.0:                                                    # un tiro sin silenciador: no hay nada que pensar
		_ojo_a = donde
		descubre(null, donde)
		return
	var x := 1.0 - ef / maxf(f, 0.1)
	sos = minf(sos + (0.45 + 0.4 * x if tiro else (0.30 if fuerza >= 9.0 else 0.12) * (0.4 + x)), 0.95)
	var e := ef * 0.12
	_ojo_a = donde + Vector3(randf_range(-e, e), 0, randf_range(-e, e))
	if est == "duda":
		_duda_p = _ojo_a
	elif sos >= 0.42:
		dice("puerta" if fuerza >= 9.0 and not tiro and not (quien is Actor and absf(quien.noise_level - fuerza) < 0.01) else "oye", 2.0)
		dudar(_ojo_a, 1.2)

## Un compañero en el piso, a la vista: grita y se enteran todos (si no lo callan antes).
func _cuerpos() -> void:
	for c in m.caidos:
		if c.visto:
			continue
		var p: Vector3 = c.p + Vector3(0, 0.35, 0)
		var d := pos().distance_to(p)
		if d > lerpf(2.5, 9.0, clampf(torre.claridad(c.p), 0.0, 1.0)) or absf(p.y - pos().y) > 1.5:
			continue
		var u := Vector3(p.x - pos().x, 0, p.z - pos().z).normalized()
		if (d < 1.5 or u.dot(a.aim_world()) > 0.4) and torre.linea(ojo(), p):
			c.visto = true
			_ojo_a = c.p
			dice("cuerpo")
			m.sabido = c.p
			est = "alarma"
			alerta = 7.0
			_grito = 1.8
			return

func dudar(donde: Vector3, espera: float) -> void:
	est = "duda"
	_duda_p = donde
	_duda_t = espera
	_fue = false
	plan = {}
	_parar()

func _dudando(dt: float) -> void:
	_duda_t -= dt
	_fija = _duda_p + Vector3(0, 1.2, 0)
	if _duda_t > 0.0:
		return
	if not _fue:
		_fue = true
		if randf() < 0.75:
			dice("va", 6.0)
		_ir(nav.punto(maxi(nav.cerca(_duda_p), 0)))
		_duda_t = 9.0
		set_meta("mirando", false)
		return
	if not bool(get_meta("mirando", false)) and (llego() or pos().distance_to(_duda_p) < 1.6):
		set_meta("mirando", true)
		_parar()
		_duda_t = randf_range(2.6, 4.2)
		return
	if bool(get_meta("mirando", false)):                                 # mira alrededor
		_duda_p = pos() + a.aim_world().rotated(Vector3.UP, randf_range(-1.6, 1.6)) * 4.0
		_duda_t = 0.9
		var n := int(get_meta("vueltas", 0)) + 1
		set_meta("vueltas", n)
		if n < 4:
			return
	set_meta("vueltas", 0)
	set_meta("mirando", false)
	dice("nada")
	est = "calma"
	sos = minf(sos, 0.15)
	_quieto = 0.5
	_parar()

## Está seguro. Grita; los demás se enteran al terminar.
func descubre(r, donde := Vector3.INF) -> void:
	if est == "alarma":
		return
	est = "alarma"
	sos = 1.0
	alerta = 7.0
	_soltar_manos()
	_grito = 1.15
	_piensa = 0.0
	if r != null or not dice("tiros"):
		dice("descubre")
	if r != null:
		m.sabido = r.pos()
		blanco = r
		ult = r.pos()
		perdido_t = 0.0
		m.descubierto.emit(self)
	elif donde != Vector3.INF:
		m.sabido = donde

## Los demás ya saben.
func enterado() -> void:
	if est == "alarma" or not vivo or afuera:
		return
	est = "alarma"
	alerta = 7.0
	sos = 1.0
	plan = {}
	_decide_t = 0.0

func calmar() -> void:
	if est == "alarma" and vivo:
		est = "calma"
		sos = 0.0
		blanco = null
		ve = false
		_grito = -1.0
		plan = {}
		_huye_t = 0.0
		_asoma = {}
		a.lean_in = 0.0
		_quieto = 1.0

func recibio(info: Dictionary) -> void:
	super.recibio(info)
	if vivo and est != "alarma" and not bool(info.get("lethal", false)):
		var dir: Vector3 = info.get("dir", Vector3.FORWARD)
		descubre(null, pos() - dir * 7.0)
		dice("herido")

# ------------------------------------------------------------------------------------------------ la ronda

func _hace_ronda(dt: float) -> void:
	if ronda.is_empty():
		return
	var q: Array = ronda[ri_r]
	var p: Vector3 = q[0]
	var l := pos().distance_to(p)
	if l > 0.9 and not llego():
		_fija = Vector3.INF
		return
	if l > 1.2:
		if m.transcurrido > _ir_t:
			_ir(p)
		return
	if q[1] != Vector3.INF:
		_fija = q[1] + Vector3(0, 1.2, 0)
	_quieto -= dt
	if _quieto <= 0.0:
		_quieto = randf_range(3.5, 8.0)
		if ronda.size() > 1:
			_fija = Vector3.INF
			ri_r = (ri_r + 1) % ronda.size()
			_ir(ronda[ri_r][0])

func foco_de() -> Vector3:
	return pos() + a.aim_world().rotated(Vector3.UP, randf_range(-0.9, 0.9)) * 5.0

# ------------------------------------------------------------------------------------------------ con la alarma dada

func _que_hago() -> Dictionary:
	if m.sabido != Vector3.INF and m.transcurrido - m.sabido_t < 30.0:
		return {"t": "ver", "pos": nav.azar_cerca(m.sabido, 5.0), "hasta": m.transcurrido + 14.0}
	if randf() < 0.2:
		dice("busca", 9.0)
	return {"t": "ver", "pos": nav.azar_cerca(pos(), 14.0), "hasta": m.transcurrido + 12.0}

## No se escapan del edificio: se cubren.
func _irse(de: Vector3, _con := Vector3.INF) -> void:
	_soltar_manos()
	plan = {"t": "acecho", "pos": _rincon(de), "hasta": m.transcurrido + randf_range(4.0, 8.0), "mira": de, "eq": true}
	_ir(plan.pos)
	_cubre_t = 1.0

func _elegir_mueble(_k: int, _aca := false) -> Variant:
	return null

func _curarse() -> bool:
	return false if est != "alarma" else super._curarse()

func _prisa() -> float:
	if est == "alarma":
		return super._prisa()
	return 0.36 if est == "calma" else 0.44

func _reojo(dt: float) -> void:
	if est == "alarma":
		super._reojo(dt)

func desperto() -> void:
	super.desperto()
	a._yaw = atan2(a.aim_dir.x, -a.aim_dir.y)
