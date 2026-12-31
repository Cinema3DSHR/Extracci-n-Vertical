extends "res://systems/ai/bot_humano.gd"
## ALEX, un operador más. El rumbo y el ritmo los pone el jugador, pero no va detrás: donde hay lugar avanza EN PARALELO (`_a_la_par`), de reparo en reparo, por el costado
## que lo deja menos a la vista; en un pasillo o corriendo, va por las huellas (`_seguir`). SABE dónde está cada mercenario (`m.sabe`), y eso sólo le sirve para esconderse,
## agacharse y elegir por dónde cruzar: lo que DICE sale de lo que vio de verdad, de frente y sin nada en el medio (`veo`, `_mirar_yo`). Si para juntarse tiene que cruzar
## delante de alguien, se queda tapado y pide que lo cubran (`cruce`). En silencio no tira por su cuenta: espera el disparo del jugador (`tiro`). Con la alarma dada
## pelea como un operador, pegado al jugador. Cae y se lo levanta; levanta al jugador. Lo que dice lo decide mision.gd. Sin class_name (paquete de código).

var tiro = null                          ## el mercenario que le toca
var _ya_tiro := -1.0                     ## s para disparar (el jugador ya tiró)
var ancla := Vector3.INF                 ## dónde está cubriendo
var puerta = null                        ## {v, de: oliver|alex}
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
		puerta = null
		_pelea_con_el(dt)
		return
	_fija = Vector3.INF
	alerta = 0.0
	blanco = null
	ve = false
	if tiro != null and (not tiro.vivo or tiro.afuera):
		tiro = null
	var j = m.yo
	if lleva != Vector3.INF:
		sigue = false
		_ve_a(lleva)
		if pos().distance_to(lleva) < 1.0:
			_mirar_sector(dt)
		return
	if tiro != null:
		_fija = tiro.ojo()
		if j.a.velocity.length() > 1.0 and pos().distance_to(j.pos()) > 4.0:      # el jugador siguió de largo: ese ya no importa
			tiro = null
		elif torre.linea(ojo(), tiro.pecho()):                            # ya lo tiene: ni un paso
			sigue = false
			_parar()
			ancla = pos()
			return
		elif _busca_angulo(dt):                                           # no lo tiene: da los pasos que hagan falta para tenerlo
			sigue = false
			_ve_a(ancla)
			return
	_entro_a_otro_lado()
	if puerta != null and _en_la_puerta(dt):
		sigue = false
		par = false
		return
	if not cruce.is_empty() and _cruzando(dt):
		return
	if anda_el:
		if not _a_la_par(dt):
			_seguir()
		return
	sigue = false
	if par and ancla != Vector3.INF and (_en_marco(ancla) or not torre.linea(ancla + Vector3(0, 1.3, 0), m.yo.ojo())):
		ancla = Vector3.INF                                                 # el jugador paró: si iba a quedar en una puerta o del otro lado, elige de nuevo
	par = false
	_cubrir(dt)

# ------------------------------------------------------------------------------------------------ lo que ve y lo que sabe

const CAMPO := 0.42                      ## coseno de medio campo de visión (65° para cada lado)
var veo := {}                            ## mercenario → s que hace que lo tiene a la vista, de frente
var vistos := {}                         ## mercenario → cuándo lo vio por última vez
func _mirar_yo(dt: float) -> void:
	var o := ojo()
	var fw: Vector3 = a.aim_world()
	for b in m._mercs:
		var si := false
		if b.vivo and not b.afuera and absf(b.pos().y - pos().y) < 3.2:
			var d: Vector3 = b.pecho() - o
			var l := d.length()
			si = l < 34.0 and (d / l).dot(fw) > CAMPO and (torre.linea(o, b.pecho()) or torre.linea(o, b.ojo()))
		if si:
			veo[b] = float(veo.get(b, 0.0)) + dt
			if veo[b] > 0.25:                                             # reconocerlo lleva un instante
				vistos[b] = m.transcurrido
		else:
			veo.erase(b)

func lo_vio(b, hace := 6.0) -> bool:
	return m.transcurrido - float(vistos.get(b, -99.0)) < hace

## ¿Cuánto se lo ve a `p` (pies) desde donde están los que él sabe? 0 = tapado de todos.
func expuesto(p: Vector3, alto := 1.15, cuantos := 4) -> float:
	var v := 0.0
	var l: Array = m.sabe(p, 26.0)
	for i in mini(l.size(), cuantos):
		var b = l[i]
		var o: Vector3 = b.ojo()
		var d := p + Vector3(0, alto, 0) - o
		if torre.linea(o, p + Vector3(0, alto, 0)):
			v += (1.0 if d.normalized().dot(b.a.aim_world()) > 0.25 else 0.35) * clampf(1.6 - d.length() / 22.0, 0.4, 1.4)
	return v

# ------------------------------------------------------------------------------------------------ a la par, cada uno por su lado

var par := false                         ## avanza en paralelo
var _par_t := 0.0                        ## s hasta volver a elegir
var _par_no := 0.0                       ## s sin lugar para ir a la par
var rumbo := Vector3.ZERO                ## para dónde va el jugador, alisado
func _a_la_par(dt: float) -> bool:
	var j = m.yo
	var w: Vector3 = j.pos()
	var u: Vector3 = Vector3(j.a.velocity.x, 0, j.a.velocity.z)
	rumbo = rumbo.lerp(u.normalized(), minf(dt * 2.5, 1.0)) if u.length() > 0.3 else rumbo
	_par_no -= dt
	_par_t -= dt
	var cerca_e: bool = not m.sabe(w, 26.0).is_empty()
	if _par_no > 0.0 or rumbo.length() < 0.5 or j.a.gait == "run" or absf(pos().y - w.y) > 0.8 or pos().distance_to(w) > (9.0 if cerca_e else 6.5):
		par = false
		return false
	var r := rumbo.normalized()
	var falta := pos().distance_to(ancla) if ancla != Vector3.INF else 0.0
	if not par or ancla == Vector3.INF or _par_t <= 0.0 or falta < 0.5 or (ancla - w).dot(r) < -1.6:
		_par_t = 1.6
		var p := _puesto(w + r * 1.6, r, cerca_e)
		if p == Vector3.INF:                                              # un pasillo: de a uno
			par = false
			_par_no = 1.2
			return false
		if cerca_e and expuesto(pos()) < 0.4 and _camino_malo(p):         # para ir hasta ahí lo verían: espera tapado
			if pos().distance_to(w) > 6.0:
				_pedir_cruce()
			ancla = pos()
			_parar()
		else:
			ancla = p
			_ir_t = 0.0
			_ir(p)
	par = true
	sigue = false
	_ve_a(ancla)
	_mira_a_la_par(r)
	return true

## Un puesto para Alex cerca de `c`: abierto del jugador, tapado de los que él sabe, sin cruzarse en la línea de tiro ni meterse en una puerta. INF = no hay lugar.
func _puesto(c: Vector3, r: Vector3, con_gente: bool) -> Vector3:
	var j = m.yo
	var w: Vector3 = j.pos()
	var fw: Vector3 = j.a.aim_world()
	var lado := r.cross(Vector3.UP)
	var am: Array = torre.ambiente(w)
	var mio := signf((pos() - w).dot(lado))
	var gente: Array = m.sabe(w, 26.0) if con_gente else []
	var l := []
	for i in 18:
		var p: Vector3 = nav.azar_cerca(c + lado * (2.6 if i % 2 == 0 else -2.6), 2.4 if not con_gente else 3.4)
		var d := p - w
		d.y = 0.0
		var x := d.dot(lado)
		var y := d.dot(r)
		if absf(p.y - w.y) > 0.7 or absf(x) < 1.1 or d.length() > 7.5 or y > 4.2 or y < -2.0:
			continue
		if d.normalized().dot(fw) > 0.86 or _en_marco(p) or l.any(func(q): return q[1].distance_to(p) < 0.4):
			continue
		var v := -absf(absf(x) - 2.8) * 0.5 - absf(y - 0.8) * 0.35 - pos().distance_to(p) * 0.3
		v += 0.9 if signf(x) == mio else 0.0                              # no cruza de un lado al otro porque sí
		v += (1.0 - torre.claridad(p)) * 0.8
		if am[1] >= 0:                                                    # ni del otro lado de una pared: en un lugar abierto partido en dos, sí
			var ap: Array = torre.ambiente(p)
			if (ap[0] != am[0] or ap[1] != am[1]) and not torre.linea(p + Vector3(0, 1.3, 0), w + Vector3(0, 1.3, 0)):
				continue
		var n: int = nav.cerca(p)
		for k in mini(gente.size(), 3):
			v += nav.cobertura(n, gente[k].pos() - p) * 0.7
		l.append([v, p])
	l.sort_custom(func(q, z): return q[0] > z[0])
	var mejor := Vector3.INF
	var mv := -1e9
	for i in mini(l.size(), 5):
		var p: Vector3 = l[i][1]
		if not nav.recto(pos(), p):                                       # tiene que llegar caminando casi derecho
			var cam: PackedVector3Array = nav.camino(pos(), p)
			var largo := 0.0
			for k in range(1, cam.size()):
				largo += cam[k].distance_to(cam[k - 1])
			if cam.is_empty() or largo > pos().distance_to(p) * 1.5 + 1.5:
				continue
		var v: float = l[i][0] - (expuesto(p) * 3.2 if con_gente else 0.0)
		if v > mv:
			mv = v
			mejor = p
	return mejor

## ¿Cruza por donde alguien lo tendría de frente?
func _camino_malo(p: Vector3) -> bool:
	var cam: PackedVector3Array = nav.camino(pos(), p)
	var de := pos()
	var malo := 0
	for q in cam:
		if q.distance_to(de) < 1.4:
			continue
		de = q
		if expuesto(q, 1.15, 3) >= 0.9:
			malo += 1
	return malo > 0

func _mira_a_la_par(r: Vector3) -> void:
	var de: Vector3 = m.amenaza()
	if de != Vector3.INF:
		_fija = de + Vector3(0, 1.2, 0)
		return
	_atras_t -= 0.2
	var w: Vector3 = m.yo.pos()
	var s := signf((pos() - w).dot(r.cross(Vector3.UP)))
	if _atras_t < 0.0:                                                    # un vistazo atrás, cada tanto
		_fija = pos() - r * 5.0 + r.cross(Vector3.UP) * s * 2.0 + Vector3(0, 1.2, 0)
		if _atras_t < -1.2:
			_atras_t = randf_range(7.0, 12.0)
	else:
		_fija = pos() + r.rotated(Vector3.UP, -0.42 * s) * 7.0 + Vector3(0, 1.2, 0)      # adelante y hacia afuera: su mitad

## Quedó lejos y para juntarse lo verían: pide que lo cubran y espera a que miren para allá, o a que el otro no mire.
var cruce := {}                          ## {t, ok}
func _pedir_cruce() -> void:
	if cruce.is_empty() and m.pide_cruce():
		cruce = {"t": m.transcurrido, "ok": false}

func _cruzando(_dt: float) -> bool:
	var w: Vector3 = m.yo.pos()
	var d := pos().distance_to(w)
	var t: float = m.transcurrido - float(cruce.t)
	if d < 3.2 or t > 16.0 or absf(pos().y - w.y) > 1.5 or m.yo.a.gait == "run" or m.sabe(pos(), 26.0).is_empty():      # llegó, el jugador salió corriendo o ya no hay de quién cuidarse
		cruce = {}
		ancla = Vector3.INF
		return false
	sigue = false
	par = false
	if not cruce.ok:
		_parar()
		ancla = pos()
		var de: Vector3 = m.amenaza()
		_fija = (de if de != Vector3.INF else w) + Vector3(0, 1.2, 0)
		if t > 1.2 and m.cubre_cruce() or t > 7.0:
			cruce.ok = true
			var p: Vector3 = _puesto(w, rumbo.normalized() if rumbo.length() > 0.5 else m.yo.a.aim_world(), true)
			cruce.p = p if p != Vector3.INF else nav.al_lado(w, 2.0)
			_ir_t = 0.0
		return true
	_ve_a(cruce.p)
	if pos().distance_to(cruce.p) < 0.8:
		ancla = cruce.p
		cruce = {}
		return false
	_fija = cruce.p + Vector3(0, 1.2, 0)
	return true

# ------------------------------------------------------------------------------------------------ el ritmo lo pone el jugador

var anda_el := false                     ## el jugador está caminando (con un respiro: un alto de un cuarto de segundo no cuenta)
var sigue := false                       ## va por las huellas del jugador
var _quieto := 9.0                       ## s que lleva parado el jugador
var _huella: PackedVector3Array = []     ## por dónde pasó, cada medio metro
var _cambio_t := 0.0                       ## s desde que el jugador cambió de postura
var _bajo := false
var _amb = null                          ## en qué ambiente está el jugador
var _entrada := {}                       ## {p, u, t}: por dónde entró a este ambiente, hacia dónde y cuándo

func _pisadas(dt: float) -> void:
	var j = m.yo
	var w: Vector3 = j.pos()
	_quieto = 0.0 if Vector2(j.a.velocity.x, j.a.velocity.z).length() > 0.35 else _quieto + dt
	anda_el = _quieto < 0.25
	if _huella.is_empty() or _huella[-1].distance_to(w) > 6.0:            # apareció en otro lado
		_huella = PackedVector3Array([w])
	elif _huella[-1].distance_to(w) > 0.5:
		_huella.append(w)
		if _huella.size() > 40:
			_huella = _huella.slice(10)
	var b: bool = j.a.posture != "stand"
	_cambio_t = 0.0 if b == _bajo else _cambio_t + dt
	if _cambio_t > 0.22:
		_bajo = b

## Si lo ve derecho, va hacia él corrido medio cuerpo para no pisarle los talones. Si no, toma el camino una sola vez y le va sumando las huellas nuevas, cortando
## camino apenas puede (rehacer el camino a cada paso lo frenaba). La distancia la cuida la velocidad (`_paso`), no los altos.
var _atras := 1.8                        ## a cuánto lo sigue
var _tras := false                       ## la ruta de ahora es la de las huellas
func _seguir() -> void:
	var w: Vector3 = m.yo.pos()
	_atras = 2.1 if m.yo.a.gait == "run" else (1.5 if m.yo.a.gait == "sneak" or _bajo else 1.8)
	var d := pos().distance_to(w)
	sigue = true
	ancla = Vector3.INF
	var ve_lo: bool = absf(pos().y - w.y) < 0.5 and torre.linea(ojo(), m.yo.ojo())
	if ve_lo and d < _atras - 0.6:                                        # lo tiene al lado (recién sale, o dio la vuelta): que se adelante
		_parar()
		_tras = false
	elif ve_lo and nav.recto(pos(), w) and _libre(w):
		var u := (pos() - w) / d
		var meta := w + u * 0.6
		var c := meta + u.cross(Vector3.UP) * 0.45 * _lado
		if nav.pisable(c) and nav.recto(pos(), c):
			meta = c
		else:
			_lado = -_lado
		ruta = PackedVector3Array([meta])
		ri = 0
		_destino = meta
		_tras = false
	elif not _tras or ri >= ruta.size() or ruta.size() > 60 or _trabado > 0.6 or ruta[-1].distance_to(w) > 3.0:
		_ir(w)
		_tras = true
	else:
		if ruta[-1].distance_to(w) > 0.5:
			ruta.append(w)
			_destino = w
		for k in range(mini(ruta.size() - 1, ri + 14), ri, -1):
			if absf(ruta[k].y - pos().y) < 0.4 and nav.recto(pos(), ruta[k]) and _libre(ruta[k]):
				ri = k
				break
	_mira_andando()

var _lado := 1.0
## Caminando, uno mira para donde va el otro no: a un costado y, cada tanto, atrás. Corriendo, adelante.
var _atras_t := 5.0
func _mira_andando() -> void:
	var de: Vector3 = m.amenaza()
	if m.yo.a.gait == "run" or pos().distance_to(m.yo.pos()) > 4.5:
		return
	if de != Vector3.INF:
		_fija = de + Vector3(0, 1.2, 0)
		return
	_atras_t -= 0.2
	var u: Vector3 = m.yo.a.velocity.normalized()
	if _atras_t < 0.0:
		_fija = pos() - u * 5.0 + Vector3(0, 1.2, 0)
		if _atras_t < -0.9:
			_atras_t = randf_range(6.0, 10.0)
	else:
		_fija = pos() + u.rotated(Vector3.UP, -0.55 * _lado) * 6.0 + Vector3(0, 1.2, 0)

## El jugador pasó a otro ambiente: se acuerda por dónde, para ir al costado que quedó libre.
func _entro_a_otro_lado() -> void:
	var am: Array = torre.ambiente(m.yo.pos())
	if _amb != null and am[1] >= 0 and (am[0] != _amb[0] or am[1] != _amb[1]) and _huella.size() > 2:
		var u: Vector3 = _huella[-1] - _huella[-3]
		u.y = 0.0
		if u.length() > 0.3:
			_entrada = {"p": _huella[-1], "u": u.normalized(), "t": m.transcurrido}
	if am[1] >= 0:
		_amb = am

## El jugador se paró. Si acaba de entrar, toma el costado contrario; si no, se queda donde está mientras no estorbe.
func _cubrir(dt: float) -> void:
	var j = m.yo
	var w: Vector3 = j.pos()
	if not _entrada.is_empty():
		if m.transcurrido - float(_entrada.t) < 3.5 and w.distance_to(_entrada.p) < 5.0:
			var r: Vector3 = (_entrada.u as Vector3).cross(Vector3.UP)
			var s := -signf((w - _entrada.p).dot(r)) if absf((w - _entrada.p).dot(r)) > 0.25 else -signf(j.a.aim_world().dot(r) + 0.001)
			for k in [2.0, 1.4, 0.9]:
				var p: Vector3 = _entrada.p + _entrada.u * 1.2 + r * s * k
				if nav.pisable(p) and nav.recto(_entrada.p, p) and p.distance_to(w) > 1.0 and not _en_marco(p):
					ancla = p
					set_meta("sector", p + r * s * 3.0 + _entrada.u * 1.5)
					_sector = 3.5
					break
		_entrada = {}
	var d := pos().distance_to(w)
	var u := pos() - w
	u.y = 0.0
	var lo_ve: bool = torre.linea(ojo(), j.ojo())
	var hay: bool = not m.sabe(pos(), 24.0).is_empty()
	var estorba: bool = not lo_ve and not hay or d < 0.85 or d > (7.0 if hay else 5.2) or absf(pos().y - w.y) > 1.2 or d > 0.1 and d < 6.0 and u.normalized().dot(j.a.aim_world()) > 0.72
	_ves_t -= dt
	if hay and _ves_t <= 0.0 and pos().distance_to(ancla if ancla != Vector3.INF else pos()) < 0.7:      # parado, se tapa: si lo tienen a tiro de vista, busca otro lugar
		_ves_t = 2.4
		if expuesto(pos()) >= 0.9:
			var p := _puesto(w, j.a.aim_world(), true)
			if p != Vector3.INF and expuesto(p) < expuesto(pos()) - 0.4:
				ancla = p
				_ir_t = 0.0
	var marco := ancla == Vector3.INF and (_en_marco(pos()) or _otro_ambiente(w))      # el jugador frenó apenas pasó la puerta: ni en el marco ni del otro lado
	if ancla == Vector3.INF or ancla.distance_to(w) > (7.6 if hay else 5.6) or estorba and pos().distance_to(ancla) < 0.7:
		if estorba or marco:
			_elegir_ancla()
		else:
			ancla = pos()
			_parar()
	_ve_a(ancla)
	_mirar_sector(dt)

var _ves_t := 0.0
func _otro_ambiente(w: Vector3) -> bool:
	var x: Array = torre.ambiente(pos())
	var y: Array = torre.ambiente(w)
	return x[1] >= 0 and y[1] >= 0 and (x[0] != y[0] or x[1] != y[1])

func _en_marco(p: Vector3) -> bool:
	for s in torre._pisos[torre.piso_en(p)]:
		for v in s.vivas:
			if absf(v.p.y - p.y) < 1.5 and Vector2(v.p.x - p.x, v.p.z - p.z).length() < 1.0:
				return true
	return false

## Un lugar a pasos del jugador desde donde le tire al suyo sin cruzarse en la línea del jugador. El más cercano a donde está.
var _ang_t := 0.0
var _ang = null
func _busca_angulo(dt: float) -> bool:
	_ang_t -= dt
	if _ang != tiro:
		_ang = tiro
		_ang_t = 0.0
	if _ang_t <= 0.0:
		_ang_t = 1.2
		var j = m.yo
		var w: Vector3 = j.pos()
		var alto: float = ojo().y - pos().y
		var mejor := Vector3.INF
		var mv := 1e9
		for i in 18:
			var p: Vector3 = nav.azar_cerca(pos() if i < 6 else w, 1.6 if i < 6 else 3.6)
			var u := p - w
			u.y = 0.0
			if u.length() < 0.8 or u.length() > 4.4 or absf(p.y - w.y) > 0.8 or u.normalized().dot(j.a.aim_world()) > 0.8 or not torre.linea(p + Vector3(0, alto, 0), tiro.pecho()):
				continue
			var v := pos().distance_to(p) + (1.5 if p.distance_to(tiro.pos()) < w.distance_to(tiro.pos()) - 1.0 else 0.0)
			if v < mv:
				mv = v
				mejor = p
		if mejor == Vector3.INF:
			_ang_t = 0.6
			return false
		ancla = mejor
		_ir_t = 0.0
	return ancla != Vector3.INF and pos().distance_to(ancla) > 0.6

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
	if not m.sabe(w, 24.0).is_empty():                                    # sabe que hay gente: primero, un lugar tapado
		var q := _puesto(w, fw, true)
		if q != Vector3.INF:
			ancla = q
			_ir_t = 0.0
			return
	var mejor := Vector3.INF
	var mv := -1e9
	var am: Array = torre.ambiente(w)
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
		if am[1] >= 0 and torre.ambiente(p) != am:                        # con él, en su mismo cuarto
			v -= 1.5
		if _en_marco(p):                                                  # una puerta no se tapa
			v -= 5.0
		if not nav.recto(w, p):                                           # del otro lado de una pared no acompaña a nadie
			v -= 4.0
		if v > mv:
			mv = v
			mejor = p
	if mejor != Vector3.INF:
		ancla = mejor
		_ir_t = 0.0

## Parado, cuida lo que el jugador no está mirando; si hay alguien a la vista, a ése.
func _mirar_sector(dt: float) -> void:
	var de: Vector3 = m.amenaza()
	if de != Vector3.INF and de.distance_to(pos()) < 24.0:
		_fija = de + Vector3(0, 1.2, 0)
		return
	_sector -= dt
	if _sector <= 0.0:
		_sector = randf_range(5.0, 9.0)
		var am: Array = torre.ambiente(pos())
		var l: PackedVector3Array = SALAS.entradas(am[0], am[1]) if am[1] >= 0 else PackedVector3Array()
		var fw: Vector3 = m.yo.a.aim_world()
		var mejor: Vector3 = pos() - fw * 5.0
		var mv := -9.0
		for p in l:
			var u := Vector3(p.x - pos().x, 0, p.z - pos().z)
			var v := -u.normalized().dot(fw) + randf() * 0.35
			if u.length() > 1.0 and v > mv:
				mv = v
				mejor = p
		set_meta("sector", mejor)
	_fija = (get_meta("sector", pos() + a.aim_world() * 4.0) as Vector3) + Vector3(0, 1.2, 0)

# ------------------------------------------------------------------------------------------------ la puerta, por relevo

## `de` oliver: la abre el jugador cuando quiere; Alex se pone del otro lado del marco y entra atrás. `de` alex: el jugador se quedó apuntándole de lejos, así que abre él.
func _en_la_puerta(_dt: float) -> bool:
	var u: Dictionary = puerta
	var v: Dictionary = u.v
	var j = m.yo
	u.t = m.transcurrido - float(u.get("t0", m.transcurrido))
	if not u.has("t0"):
		u.t0 = m.transcurrido
	if v.abierta or v.rota or j.pos().distance_to(v.p) > 7.0 or u.t > 14.0 or u.de == "oliver" and (j.pos().distance_to(v.p) > 2.6 and u.t > 1.0):
		puerta = null
		ancla = Vector3.INF
		return false
	_fija = v.p + Vector3(0, 1.2, 0)
	if not u.has("pos"):
		u.pos = _flanco(v, j.pos())
	if u.de == "alex":
		if j.pos().distance_to(v.p) < 1.7 or anda_el and u.t > 0.6:       # al final va él
			puerta = null
			return false
		if pos().distance_to(v.p) < 1.35:
			_parar()
			if not a.busy():
				var n = torre.nodo_puerta(v)
				if n != null:
					m.voces.radio("alex.abro", 1, 4.0)
					a.door_open(n)
			return true
		u.pos = nav.al_lado(v.p + (pos() - v.p).normalized() * 0.8, 0.3)
	_ve_a(u.pos)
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

## Una puerta cerrada entre él y el jugador: la abre y pasa, sin preguntar.
func _puertas() -> void:
	if puerta == null or m.en_alarma():
		super._puertas()

## Se inclina al doblar una esquina caminando, y parado cuando inclinándose ve lo que está cuidando.
var _inc := 0.0
var _inc_t := 0.0
func _esquina(dt: float) -> void:
	if m.en_alarma():
		super._esquina(dt)
		return
	_inc_t -= dt
	if _inc_t <= 0.0:
		_inc_t = 0.2
		_inc = 0.0
		if a.velocity.length() < 0.5:
			if _fija != Vector3.INF and not torre.linea(ojo(), _fija):
				var r: Vector3 = a.aim_world().cross(Vector3.UP) * 0.4
				for s in [1.0, -1.0]:
					if torre.linea(ojo() + r * s, _fija) and torre.linea(ojo(), ojo() + r * s):
						_inc = s
						break
		elif a.gait != "run":
			var i := _huella.size() - 1
			var u: Vector3 = Vector3(a.velocity.x, 0, a.velocity.z).normalized()
			var v: Vector3 = m.yo.pos() - pos()
			v.y = 0.0
			if i > 0 and v.length() < 4.5 and v.length() > 0.8:
				var g := u.signed_angle_to(v.normalized(), Vector3.UP)
				if absf(g) > 0.6 and absf(g) < 2.0:
					_inc = -signf(g) * 0.8
	a.lean_in = move_toward(a.lean_in, _inc, dt * 4.0)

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
	return maxf(super._prisa(), 0.8) if m.en_alarma() else 1.0

## A qué velocidad va en este cuadro: la del jugador, más lo que haga falta para no quedarse ni pasarse.
func _paso() -> float:
	if m.en_alarma():                                                     # peleando se mueve como cualquier operador
		return -1.0
	if lleva != Vector3.INF:
		return 3.4
	if not cruce.is_empty():
		return 3.3 if cruce.ok else 0.0
	var falta := 0.0
	var q := pos()
	for k in range(ri, ruta.size()):
		falta += Vector2(ruta[k].x - q.x, ruta[k].z - q.z).length()
		q = ruta[k]
	if sigue:
		var de_mas := maxf(falta + q.distance_to(m.yo.pos()), pos().distance_to(m.yo.pos())) - _atras      # lo que le falta para estar a su distancia
		var v: float = Vector2(m.yo.a.velocity.x, m.yo.a.velocity.z).length()
		if de_mas < 1.0:                                                  # a su lado: el paso del jugador, apenas corregido
			return maxf(v * (1.0 + clampf(de_mas * 0.5, -0.6, 0.2)), 0.0)
		return minf(v * 1.2 + (de_mas - 1.0) * 2.2, maxf(v * 1.45, 3.2) + 1.2)
	if par:                                                               # a la par: su paso, y un poco más si quedó atrás
		var v: float = Vector2(m.yo.a.velocity.x, m.yo.a.velocity.z).length()
		var atras: float = (m.yo.pos() - pos()).dot(rumbo.normalized())
		return minf(clampf(v * (1.0 + clampf(atras * 0.4, -0.45, 0.6)) + maxf(falta - 2.5, 0.0) * 0.3, 0.6, maxf(v * 1.2, 1.0) + 0.2 + clampf(pos().distance_to(m.yo.pos()) - 4.4, 0.0, 2.0) * 0.8), maxf(falta * 1.6, 0.4))
	return clampf(falta * 1.8, 0.5, 3.4 if puerta != null or falta > 2.5 else 2.2)

func tick(dt: float) -> void:
	if caido:
		a.inp.move = Vector2.ZERO
		a.inp.fire = false
		return
	_pisadas(dt)
	_mira_t2 -= dt
	if _mira_t2 <= 0.0:
		_mira_t2 = 0.15
		_mirar_yo(0.15)
		_agacho()
	var v := _paso()
	_rit = v if v < 0.0 or _rit < 0.0 else move_toward(_rit, v, dt * ((6.0 if m.yo.a.gait == "run" else 3.6) if v > _rit else 5.0))      # arranca y frena de a poco
	a.ritmo = _rit
	a.ritmo_bajo = m.yo.a.gait == "sneak" and a.ritmo < 1.6 and not m.en_alarma()
	super.tick(dt)
	_sereno(dt)
	if not m.en_alarma():
		a.inp.crouch = _bajo and pos().distance_to(m.yo.pos()) < 7.5 or _tapo
		a.inp.fire = false
		a.apunta_mira = move_toward(a.apunta_mira, 1.0 if tiro != null else 0.0, dt * 3.0)
		if _fija != Vector3.INF:
			var c := _fija - ojo()
			a.pitch = move_toward(a.pitch, clampf(atan2(c.y, maxf(Vector2(c.x, c.z).length(), 0.3)), -0.8, 0.8), dt * 3.0)
	if _ya_tiro >= 0.0:
		_ya_tiro -= dt
		if _ya_tiro < 0.0:
			_un_tiro()

# ------------------------------------------------------------------------------------------------ sereno: ni giros de golpe ni pasos cortados

var _mira_t2 := 0.0
var _rit := 0.0
var _tapo := false                       ## se agachó él, porque de pie lo verían
var _ym := 0.0                           ## hacia dónde mira, alisado (rad), y a qué velocidad gira
var _yv := 0.0
var _mv := Vector2.ZERO
func _agacho() -> void:
	if m.en_alarma() or not cruce.is_empty() and cruce.ok or m.yo.a.gait == "run":
		_tapo = false
		return
	var de_pie := expuesto(pos(), 1.6, 3)
	if _tapo:
		_tapo = de_pie > 0.2 or a.velocity.length() < 0.4 and not m.sabe(pos(), 16.0).is_empty()
	else:
		_tapo = de_pie >= 0.9 and expuesto(pos(), 0.95, 3) < de_pie - 0.3 or a.velocity.length() < 0.3 and de_pie >= 0.6

func _sereno(dt: float) -> void:
	var q: Vector2 = a.inp.aim
	if q.length() > 0.2:
		var va: float = a.aim_dir.angle()
		if absf(angle_difference(_ym, va)) > 0.7:                         # otro lo giró (un tiro, una puerta): sigue desde ahí
			_ym = va
			_yv = 0.0
		var apuro := 14.0 if m.en_alarma() or tiro != null else 6.5       # resorte amortiguado: arranca suave, llega sin pasarse
		var e := angle_difference(_ym, q.angle())
		_yv += (e * apuro * apuro - 2.0 * apuro * _yv) * dt
		_yv = clampf(_yv, -5.5, 5.5) if apuro > 10.0 else clampf(_yv, -2.6, 2.6)
		_ym = wrapf(_ym + _yv * dt, -PI, PI)
		a.inp.aim = Vector2.from_angle(_ym)
	var mv: Vector2 = a.inp.move
	if mv.length() < 0.05 or a.velocity.length() > 1.9 or m.en_alarma() or _mv.dot(mv) < 0.2:      # corriendo no: con el giro alisado se pasaba de la esquina y daba vueltas alrededor
		_mv = mv
	else:
		_mv = _mv.lerp(mv, 1.0 - exp(-dt * 9.0))
	if mv.length() > 0.05 and _mv.length() > 0.05:
		a.inp.move = _mv.normalized() * mv.length()

## El suyo: una bala, a la cabeza. Si algo se le cruzó en el medio, no tira.
var _insiste := 0.0                      ## s que lleva buscando el tiro
func _un_tiro() -> void:
	var b = tiro
	if b != null and b.vivo and not b.afuera and _insiste < 1.6 and not torre.linea(ojo(), b.pecho()):      # el jugador se adelantó: improvisa mientras se pueda
		_insiste += 0.12
		_ya_tiro = 0.12
		return
	var tarde := _insiste > 0.2
	_insiste = 0.0
	tiro = null
	if b == null or not b.vivo or not torre.linea(ojo(), b.pecho()):
		return
	if tarde:
		m.improviso()
	var w = a.weapon()
	if w == null:
		return
	var dir: Vector3 = (b.ojo() - ojo()).normalized()
	a.aim_dir = Vector2(dir.x, -dir.z).normalized()
	SONS.disparo(a, w, w.muzzle_world(), false)
	Fx.muzzle(w.muzzle_world(), dir)
	b.a.take_damage({"type": "bullet", "zone": "head", "bone": "mixamorig_Head", "damage": 400.0, "dir": dir, "point": b.ojo() + Vector3(0, 0.12, 0), "distance": pos().distance_to(b.pos()), "shooter": a, "force": 3.0})
