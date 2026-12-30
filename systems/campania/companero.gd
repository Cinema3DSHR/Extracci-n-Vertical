extends "res://systems/ai/bot_humano.gd"
## ALEX. Va con el jugador: busca un lugar cubierto cerca de él, nunca más adelante; se agacha si el otro se agacha; en silencio no tira por su cuenta: espera el disparo del
## jugador para bajar al suyo (`tiro`). En las puertas hace el relevo: el que llega primero abre y el otro cubre. Con la alarma dada pelea como un operador, pegado al
## jugador. Cae y se lo levanta; levanta al jugador. Lo que dice lo decide mision.gd. Sin class_name (paquete de código).

var tiro = null                          ## el mercenario que le toca
var _ya_tiro := -1.0                     ## s para disparar (el jugador ya tiró)
var ancla := Vector3.INF                 ## dónde está cubriendo
var _ancla_de := Vector3.INF             ## dónde estaba el jugador cuando la eligió
var _ancla_t := 0.0
var puerta = null                        ## relevo: {v, de: oliver|alex, fase, t}
var caido := false
var lleva := Vector3.INF                 ## a dónde tiene que ir sí o sí (guion)
var _sector := 0.0

func listo_para_tirar() -> bool:
	return tiro != null and tiro.vivo and not caido and torre.linea(ojo(), tiro.pecho())

## El jugador tiró: ahora él.
func dispara_ya(seg: float) -> void:
	if tiro != null and tiro.vivo:
		_ya_tiro = seg

func _pensar(dt: float) -> void:
	if caido:
		return
	if m.en_alarma():
		tiro = null
		_pelea_con_el(dt)
		return
	_fija = Vector3.INF
	alerta = 0.0
	blanco = null
	ve = false
	if tiro != null and (not tiro.vivo or tiro.afuera):
		tiro = null
	_ancla_t -= dt
	var j = m.yo
	if lleva != Vector3.INF:
		_ve_a(lleva)
		if pos().distance_to(lleva) < 1.0:
			_mirar_sector(dt)
		return
	if tiro != null:
		_fija = tiro.ojo()
		if torre.linea(ojo(), tiro.pecho()):                              # ya lo tiene: ni un paso
			_parar()
			ancla = pos()
			_ancla_de = j.pos()
			return
	if puerta != null and _en_la_puerta(dt):
		return
	var d: float = j.pos().distance_to(_ancla_de) if _ancla_de != Vector3.INF else 99.0
	if ancla == Vector3.INF or d > 2.6 or (_ancla_t <= 0.0 and d > 1.2) or absf(ancla.y - j.pos().y) > 1.4:
		_elegir_ancla()
	_ve_a(ancla)
	if llego() or pos().distance_to(ancla) < 0.7:
		_mirar_sector(dt)

func _ve_a(p: Vector3) -> void:
	if pos().distance_to(p) > 0.6 and (_destino.distance_to(p) > 0.5 or ri >= ruta.size()) and m.transcurrido > _ir_t:
		_ir(p)

## Un lugar cerca del jugador: a dos o tres metros, sin taparle la mira ni la salida, contra algo que lo cubra y en lo oscuro.
func _elegir_ancla() -> void:
	var j = m.yo
	var w: Vector3 = j.pos()
	var fw: Vector3 = j.a.aim_world()
	var va: Vector3 = j.a.velocity
	va.y = 0.0
	var de: Vector3 = m.amenaza()
	var mejor := Vector3.INF
	var mv := -1e9
	for i in 12:
		var p: Vector3 = nav.azar_cerca(w + va * 0.5, 4.2) if i > 1 else nav.al_lado(w, 2.2)
		if absf(p.y - w.y) > 1.0:
			continue
		var u := p - w
		u.y = 0.0
		var l := u.length()
		if l < 1.1:
			continue
		var v := -absf(l - 2.6) * 1.2 - pos().distance_to(p) * 0.22
		var al := u.normalized().dot(fw)
		if al > 0.55:                                                     # adelante, en su línea de tiro
			v -= 3.0 + (2.0 if al > 0.85 else 0.0)
		var n: int = nav.cerca(p)
		if de != Vector3.INF:
			v += nav.cobertura(n, de - p) * 1.3
			if p.distance_to(de) < w.distance_to(de) - 0.6:               # nunca más cerca del peligro que el jugador
				v -= 2.5
		v += (1.0 - torre.claridad(p)) * 0.8
		if not nav.recto(w, p):
			v -= 0.8
		if v > mv:
			mv = v
			mejor = p
	if mejor != Vector3.INF:
		ancla = mejor
		_ancla_de = w
		_ancla_t = randf_range(5.0, 9.0)
		_ir_t = 0.0

## Parado, cuida lo que el jugador no está mirando; si hay alguien a la vista, a ése.
func _mirar_sector(dt: float) -> void:
	var de: Vector3 = m.amenaza()
	if de != Vector3.INF and de.distance_to(pos()) < 24.0:
		_fija = de + Vector3(0, 1.2, 0)
		return
	_sector -= dt
	if _sector <= 0.0:
		_sector = randf_range(2.5, 5.0)
		var am: Array = torre.ambiente(pos())
		var l: PackedVector3Array = SALAS.entradas(am[0], am[1]) if am[1] >= 0 else PackedVector3Array()
		var fw: Vector3 = m.yo.a.aim_world()
		var mejor: Vector3 = pos() - fw * 5.0
		var mv := -9.0
		for p in l:
			var u := Vector3(p.x - pos().x, 0, p.z - pos().z)
			var v := -u.normalized().dot(fw) + randf() * 0.7
			if u.length() > 1.0 and v > mv:
				mv = v
				mejor = p
		set_meta("sector", mejor)
	_fija = (get_meta("sector", pos() + a.aim_world() * 4.0) as Vector3) + Vector3(0, 1.2, 0)

# ------------------------------------------------------------------------------------------------ la puerta, por relevo

func _en_la_puerta(dt: float) -> bool:
	var u: Dictionary = puerta
	u.t += dt
	var v: Dictionary = u.v
	var j = m.yo
	if v.abierta or v.rota or j.pos().distance_to(v.p) > 9.0 or u.t > 40.0:
		if v.abierta and u.de == "oliver" and u.fase == "va":
			m.voces.radio("alex.espera_puerta", 1, 20.0)
		puerta = null
		ancla = Vector3.INF
		return false
	_fija = v.p + Vector3(0, 1.2, 0)
	if u.de == "oliver":                                                  # cubre: al costado del marco, del otro lado que el jugador
		if not u.has("pos"):
			u.pos = _flanco(v, j.pos())
		_ve_a(u.pos)
		if u.fase == "va" and (pos().distance_to(u.pos) < 1.0 or (llego() and u.t > 2.0)):
			u.fase = "cubre"
			m.voces.radio("alex.te_cubro", 1, 0.0)
		return true
	var cubre: bool = j.pos().distance_to(v.p) < 8.5 and j.a.aim_world().dot(Vector3(v.p.x - j.pos().x, 0, v.p.z - j.pos().z).normalized()) > 0.86 and torre.linea(j.ojo(), v.p + (j.pos() - v.p).normalized() * 0.4 + Vector3(0, 1.2, 0))
	_parar()
	match str(u.fase):
		"va":
			u.fase = "pide"
			u.t = 0.0
			m.voces.radio("alex.puerta", 1, 0.0)
		"pide":
			if cubre and u.t > 1.3:
				u.fase = "abre"
				u.t = 0.0
				if randf() < 0.5:
					m.voces.radio("oliver.listo_puerta", 1, 0.0)
				m.voces.contesta("alex.abro", 0.25)
			elif u.t > 7.0:
				u.t = 1.3
				u.n = int(u.get("n", 0)) + 1
				m.voces.radio("alex.me_cubres", 1, 6.0)
				if u.n > 2:                                              # no lo deja plantado para siempre
					u.fase = "abre"
		"abre":
			if u.t > 1.7 and not a.busy():
				var n = torre.nodo_puerta(v)
				if n != null:
					a.door_open(n)
	return true

func _flanco(v: Dictionary, de: Vector3) -> Vector3:
	var mejor := nav.al_lado(v.p, 1.4) as Vector3
	var mv := -1e9
	var e := 2 if str(v.ori) == "h" else 0
	for _i in 12:
		var p: Vector3 = nav.azar_cerca(v.p, 2.6)
		if (p[e] - v.p[e]) * (de[e] - v.p[e]) <= 0.0 or absf(p.y - v.p.y) > 1.0:      # del mismo lado que el jugador
			continue
		var x := p.distance_to(v.p)
		var s := -absf(x - 1.6) + minf(p.distance_to(de), 2.2) - (1.5 if absf(p[2 - e] - v.p[2 - e]) < 0.55 else 0.0)
		if s > mv:
			mv = s
			mejor = p
	return mejor

func _puertas() -> void:
	if m.en_alarma() or lleva != Vector3.INF:
		super._puertas()
		return
	if puerta != null or ri >= ruta.size():
		return
	var v = torre.puerta_cerrada(pos() + a.velocity.normalized() * 0.4, 1.15)
	if v != null and not v.has("llave"):
		puerta = {"v": v, "de": "alex", "fase": "va", "t": 0.0}
		_parar()

# ------------------------------------------------------------------------------------------------ pelear

func _pelea_con_el(dt: float) -> void:
	var j = m.yo
	if not ve and pos().distance_to(j.pos()) > 8.0 and _cubre_t <= 0.0:       # no se queda lejos
		_linternas()
		_ver(dt)
		if not ve:
			plan = {}
			_ve_a(nav.al_lado(j.pos(), 2.5))
			return
	super._pensar(dt)

func _que_hago() -> Dictionary:
	return {"t": "cuida", "pos": nav.al_lado(m.yo.pos(), 3.0), "hasta": m.transcurrido + 2.5}

func _perseguir(_r: float) -> void:
	plan = {"t": "acecho", "pos": nav.al_lado(m.yo.pos(), 3.0), "hasta": m.transcurrido + 3.0, "mira": ult}

func _registrar(_p: Vector3, _n: int) -> bool:
	return false

func _irse(de: Vector3, _con := Vector3.INF) -> void:
	_soltar_manos()
	plan = {"t": "acecho", "pos": _rincon(de), "hasta": m.transcurrido + 4.0, "mira": de, "eq": true}
	_ir(plan.pos)
	_cubre_t = 1.0

func _linternas() -> void:
	a.linterna = false
	encandilado = 1.0

func oir_de(donde: Vector3, fuerza: float, quien) -> void:
	if m.en_alarma():
		super.oir_de(donde, fuerza, quien)
	elif vivo and not caido:
		m.alex_oye(donde, fuerza, quien)

func _prisa() -> float:
	if m.en_alarma():
		return maxf(super._prisa(), 0.8)
	var d: float = pos().distance_to(m.yo.pos())
	if d > 7.0:
		return 1.0 if m.yo.a.gait == "run" else 0.8
	return 0.62 if m.yo.a.posture == "stand" and d > 3.0 else 0.45

func tick(dt: float) -> void:
	if caido:
		a.inp.move = Vector2.ZERO
		a.inp.fire = false
		return
	super.tick(dt)
	if not m.en_alarma():
		a.inp.crouch = m.yo.a.posture != "stand" or (tiro != null and llego())
		a.inp.fire = false
		a.apunta_mira = move_toward(a.apunta_mira, 1.0 if tiro != null else 0.0, dt * 3.0)
		if _fija != Vector3.INF:
			var c := _fija - ojo()
			a.pitch = move_toward(a.pitch, clampf(atan2(c.y, maxf(Vector2(c.x, c.z).length(), 0.3)), -0.8, 0.8), dt * 3.0)
	if _ya_tiro >= 0.0:
		_ya_tiro -= dt
		if _ya_tiro < 0.0:
			_un_tiro()

## El suyo: una bala, a la cabeza. Si algo se le cruzó en el medio, no tira.
func _un_tiro() -> void:
	var b = tiro
	tiro = null
	if b == null or not b.vivo or not torre.linea(ojo(), b.pecho()):
		return
	var w = a.weapon()
	if w == null:
		return
	var dir: Vector3 = (b.ojo() - ojo()).normalized()
	a.aim_dir = Vector2(dir.x, -dir.z).normalized()
	SONS.disparo(a, w, w.muzzle_world(), false)
	Fx.muzzle(w.muzzle_world(), dir)
	b.a.take_damage({"type": "bullet", "zone": "head", "bone": "mixamorig_Head", "damage": 400.0, "dir": dir, "point": b.ojo() + Vector3(0, 0.12, 0), "distance": pos().distance_to(b.pos()), "shooter": a, "force": 3.0})
