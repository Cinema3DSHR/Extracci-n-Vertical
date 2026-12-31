extends RefCounted
## Cabeza de un BOT de los mapas de combate (aliado o rival). Llena la misma entrada que un jugador (ActorInput): camina por los puntos de
## nav.json, mira hacia donde va, revisa lo que ve por turnos, reacciona con demora humana, tira ráfagas con error que se achica al seguir
## el blanco, se mueve de costado en el tiroteo y se cubre para recargar o cuando está mal herido.
## Lejos del jugador y fuera de su vista no se anima nada: `lejos()` lo mueve y resuelve los tiroteos con cuentas simples (casi gratis).
## Lo maneja systems/modes/partida.gd. Sin class_name (paquete de código).

const PROTE := preload("res://systems/actor/proteccion.gd")
const PASOS := preload("res://systems/audio/c90_pasos.gd")
const SONS := preload("res://systems/audio/c90_sonidos.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
const GRANADAS := preload("res://systems/fx/granadas.gd")
const PASTO := preload("res://systems/map/pastizal.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const OJO := 1.5

var a                                   ## c90_actor (el cuerpo)
var m                                   ## partida.gd
var nav
var eq := 1
var nombre := "Bot"
var arma := "m4a1"
var vivo := true
var bajas := 0
var cabezas := 0
var muertes := 0
var puntos := 0
var reaparece_t := 0.0
var activo := true                      ## false = simulado
var es_jugador := false

# destreza
var reac := 0.5
var err0 := 0.07
var err1 := 0.022
var vista := 34.0
var pausa_k := 1.0
var mejora = null                       ## sus habilidades y su especialidad (systems/modes/datos.gd › formar): van al cuerpo
var contra_jugador := 1.7
var solo_filo := false                  ## JUEGO DE ARMAS, último escalón: va al cuerpo a cuerpo con el cuchillo

# lo que sabe
var blanco = null                       ## otro bot (o el del jugador)
var piezas := {}                       ## las que trae puestas su arma (systems/actor/piezas.gd)
var bala := "std"                      ## tipo de munición que usa
var ve := false
var visto_t := 0.0
var perdido_t := 99.0
var ult := Vector3.ZERO
var alerta := 0.0
var _oido = null

# a dónde va
var orden := {}                         ## {tipo, pos, radio, …} lo da el modo
var orden_t := 0.0
var ruta := PackedVector3Array()
var ri := 0
var _destino := Vector3.INF
var _piensa := randf() * 0.4                ## s hasta que vuelve a pensar (repartidos desde el principio)
var _mov_t := 0.0
var _mov := Vector3.ZERO
var _agacha := false
var _cubre_t := 0.0
var _raf := 0.0
var _pausa := 0.0
var _err := Vector2.ZERO
var _err_t := 0.0
var encandilado := 1.0                 ## > 1: le están dando con una linterna en la cara
var _trabado := 0.0
var _pos0 := Vector3.ZERO
var _mira_t := 0.0
var _mira := Vector3.ZERO
var _lejos_t := 0.0
var _semi := false

func pos() -> Vector3:
	return a.global_position

func ojo() -> Vector3:
	return a.global_position + Vector3(0, OJO if a.posture == "stand" else 1.0, 0)

func pecho() -> Vector3:
	return a.global_position + Vector3(0, 1.22 if a.posture == "stand" else 0.72, 0)

func destreza(nivel: int) -> void:
	var t := clampf((nivel - 1) / 9.0, 0.0, 1.0)
	reac = lerpf(0.62, 0.22, t) * randf_range(0.85, 1.2)
	err0 = lerpf(0.085, 0.035, t)
	err1 = lerpf(0.024, 0.008, t)
	vista = lerpf(26.0, 44.0, t)
	pausa_k = lerpf(1.25, 0.7, t)
	contra_jugador = lerpf(2.1, 1.15, t)
	se_aviva = 99 if nivel < 4 else roundi(lerpf(6.0, 2.0, t))

## DÓNDE APUNTA: al pecho, hasta que ve que las placas se lo frenan. El que sabe, a los pocos tiros baja a las piernas (o, cada tanto, sube a la cara), si las ve.
var se_aviva := 99                         ## tiros frenados que necesita para darse cuenta (99 = nunca)
var _parte := 0                            ## 0 pecho · 1 piernas · 2 cara
var _parte_de = null
func _adonde() -> Vector3:
	if blanco != _parte_de:
		_parte_de = blanco
		_parte = 0
		a.set_meta("frenadas", 0)
	elif _parte == 0 and int(a.get_meta("frenadas", 0)) >= se_aviva:
		_parte = 2 if se_aviva <= 3 and randf() < (0.08 if blanco.es_jugador else 0.3) else 1      # (a la cara de una persona, casi nunca: sería morir sin poder hacer nada)
	if _parte == 0:
		return blanco.pecho()
	var p: Vector3 = blanco.ojo() if _parte == 2 else blanco.pos() + Vector3(0, 0.62 if blanco.a.posture == "stand" else 0.36, 0)
	return p if a.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ojo(), p, 1 | 8 | 16)).is_empty() else blanco.pecho()
var _al_cuerpo := Vector3.ZERO             ## desde el pecho hasta esa parte (se fija cada vez que corrige la puntería)

## LE DUELE: la placa lo salvó, pero el golpe le corta la ráfaga y le corre la mira; en el casco, bastante más.
func dolio(info: Dictionary) -> void:
	var f := 1.0 if str(info.get("pieza", "")) in ["helmet", "cara"] else 0.4
	_pausa = maxf(_pausa, 0.45 * f)
	_err += Vector2(randfn(0.0, 0.09), randfn(0.03, 0.05)) * f
	_err_t = maxf(_err_t, 0.25 * f)

func reiniciar() -> void:
	blanco = null
	ve = false
	visto_t = 0.0
	perdido_t = 99.0
	alerta = 0.0
	orden = {}
	ruta = PackedVector3Array()
	ri = 0
	_destino = Vector3.INF
	_cubre_t = 0.0
	_mov_t = 0.0
	_oido = null
	_trabado = 0.0

## Un ruido fuerte cerca: mira hacia ahí (y si no tenía nada que hacer, va a ver).
func oir(donde: Vector3, fuerza: float) -> void:
	if ve or not vivo:
		return
	var d := pos().distance_to(donde)
	if d < fuerza * 1.6 * a.mej.oye():
		_oido = donde
		alerta = maxf(alerta, 3.0)

# ------------------------------------------------------------------------------------------------ percepción

func _ver(dt: float) -> void:
	if a.stunned > GRANADAS.CIEGO:                              # una aturdidora: no ve nada
		ve = false
		visto_t = 0.0
		perdido_t += dt
		return
	var o := ojo()
	var fw: Vector3 = a.aim_world()
	var mejor = null
	var md := 1e9
	var espacio: PhysicsDirectSpaceState3D = m.espacio()
	var cand := []
	for r in m.rivales(self):
		var d := o.distance_to(r.pos())
		if d < vista:
			cand.append([d * (0.6 if r == blanco else 1.0), r])
	cand.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(cand.size(), 3):
		var r = cand[i][1]
		var c: Vector3 = r.pecho()
		var dir := c - o
		var d := dir.length()
		var plano := Vector3(dir.x, 0, dir.z).normalized()
		if d > 3.0 and plano.dot(fw) < (-0.2 if alerta > 0.0 else 0.25):
			continue
		var q := PhysicsRayQueryParameters3D.create(o, c, 1 | 16)
		if espacio.intersect_ray(q).is_empty() and not GRANADAS.tapa(o, c) and not PASTO.tapa(o, r.a):
			mejor = r
			md = d
			break
	if mejor != null:
		if mejor != blanco:
			blanco = mejor
			visto_t = 0.0
		ve = true
		visto_t += dt
		perdido_t = 0.0
		ult = blanco.pos()
		alerta = 6.0
		m.avisar(self, blanco)
	else:
		ve = false
		visto_t = maxf(visto_t - dt * 1.5, 0.0)
		perdido_t += dt
		if perdido_t > 6.0 or (blanco != null and not blanco.vivo):
			blanco = null

# ------------------------------------------------------------------------------------------------ decisión

## Alguien (o su detector) le dice dónde hay uno.
func dato(donde: Vector3) -> void:
	_oido = donde
	alerta = maxf(alerta, 3.0)

func _pensar(dt: float) -> void:
	_ver(dt)
	ESP.bot(self, dt)
	alerta = maxf(alerta - dt, 0.0)
	orden_t -= dt
	if orden.is_empty() or orden_t <= 0.0 or not m.orden_vale(self, orden):
		orden = m.orden_para(self)
		orden_t = randf_range(5.0, 9.0)
		_destino = Vector3.INF
	var w = a.weapon()
	var sin_balas: bool = w != null and (w.mag == 0 or w.reloading)
	var mal: bool = a.health < a.max_health * 0.35
	var sale: Vector3 = GRANADAS.salir(pos())
	if sale != Vector3.INF:                                     # se está quemando: afuera, y después se verá
		_ir(nav.punto(maxi(nav.cerca(sale), 0)))
		_cubre_t = 0.9
	elif _cubre_t > 0.0:
		_cubre_t -= dt
	elif blanco != null and perdido_t < 2.0 and (sin_balas or (mal and randf() < 0.3)):
		var c: Array = nav.buscar_cobertura(pos(), blanco.pos())
		if c[0] >= 0:
			_ir(nav.punto(c[0]))
			_agacha = c[1] == 1
			_cubre_t = randf_range(1.6, 3.0)
	if _cubre_t <= 0.0:
		_agacha = false
		if ve and not _empuja():
			return                                           # en tiroteo: lo mueve _pelear
		var d: Vector3 = orden.get("pos", pos())
		if orden.get("sigue") != null and orden.sigue.vivo:
			d = orden.sigue.pos()
			if orden.has("al"):                                    # la escolta va alrededor, no encima
				d = nav.punto(maxi(nav.cerca(d + orden.al), 0))
		elif blanco != null and perdido_t > 0.4 and orden.get("tipo", "") in ["patrulla", "caza"]:
			d = ult                                            # lo persigue hasta donde lo vio
		elif _oido != null and orden.get("tipo", "") == "patrulla":
			d = _oido
			if pos().distance_to(_oido) < 3.0:
				_oido = null
		if d.distance_to(_destino) > 1.0 and (pos().distance_to(d) > float(orden.get("radio", 1.0)) or ruta.is_empty()) \
				and (m.transcurrido > _ir_t or ri >= ruta.size()):      # al que se mueve no se le rehace el camino todo el tiempo
			_ir(d)

var _ir_t := 0.0
func _ir(d: Vector3) -> void:
	_ir_t = m.transcurrido + 0.7
	_destino = d
	ruta = nav.camino(pos(), d)
	ri = 0
	_atajo_t = 0.0
	for k in [2, 1]:                                          # el primer punto suele quedar atrás: si se llega derecho a uno de los siguientes, va a ese
		if k < ruta.size() and nav.recto(pos(), ruta[k]):
			ri = k
			break
	if ri == 0 and ruta.size() > 1 and pos().distance_to(ruta[1]) <= ruta[0].distance_to(ruta[1]) + 0.05:      # ya lo pasó (en una escalera no hay atajo recto que mirar)
		ri = 1

## Sigue de largo aunque le tiren: va a lo urgente, o le falta poco para meterse en la zona que tiene que tomar (parado en la puerta no se toma nada).
func _empuja() -> bool:
	return bool(orden.get("urgente", false)) or (orden.has("entra") and not llego() and pos().distance_to(orden.pos) < float(orden.entra))

func llego() -> bool:
	return ri >= ruta.size()

# ------------------------------------------------------------------------------------------------ cuerpo cerca del jugador

## PIENSAN DE A UNO: como cada uno lo hace cada tanto, a veces caían todos en el mismo cuadro (hasta 20 ms de golpe). Hasta `n` por cuadro; el que no entra espera al
## siguiente. El que está peleando no espera a nadie.
static var _cuadro := -1
static var _van := 0
static func hay_turno(n: int) -> bool:
	var c := Engine.get_process_frames()
	if c != _cuadro:
		_cuadro = c
		_van = 0
	if _van >= n:
		return false
	_van += 1
	return true

func tick(dt: float) -> void:
	var inp = a.inp
	inp.move = Vector2.ZERO
	inp.fire = false
	inp.crouch = _agacha and llego()
	a.apunta_mira = move_toward(a.apunta_mira, 1.0 if ve and a.velocity.length() < 1.3 else 0.0, dt * 3.0)       # al pelear, usa la mira
	_piensa -= dt
	if _piensa <= 0.0 and (ve or hay_turno(3)):
		var paso := randf_range(0.16, 0.24)
		_pensar(paso - _piensa)
		_piensa = paso
	var fw: Vector3 = a.aim_world()
	var w = a.weapon()
	if (a.current == "fists" or w == null) and not solo_filo:
		a.equip("primary")
	if w != null and w.mag == 0 and not w.reloading:
		if w.reserve <= 0:
			w.reserve = w.mag_cap() * 6                          # (iba a otra cuenta: el que gastaba todo no volvía a tirar)
		inp.reload = true
	elif w != null and not ve and perdido_t > 2.5 and w.mag < w.mag_cap() * 0.45 and not w.reloading:
		inp.reload = true
	# ---- mirar
	var tgt := Vector3.ZERO
	var pit := 0.0
	if blanco != null and (ve or perdido_t < 1.2):
		_err_t -= dt
		var c: Vector3 = blanco.pecho() + _al_cuerpo if ve else ult + Vector3(0, 1.2, 0)
		if _err_t <= 0.0:
			_al_cuerpo = _adonde() - blanco.pecho() if ve else Vector3.ZERO
			_err_t = randf_range(0.18, 0.34)
			var e: float = lerpf(err0, err1, clampf(visto_t / 1.8, 0.0, 1.0)) * (1.0 + a.velocity.length() * 0.18 + blanco.a.velocity.length() * 0.10) * encandilado * a.mej.spread * a.mej.a_spread
			if blanco.es_jugador:
				e *= contra_jugador                                  # contra una persona, más errático: se puede pelear
			_err = Vector2(randfn(0.0, 0.6), randfn(0.0, 0.45)) * e
		var dir := c - ojo()
		var dist := dir.length()
		tgt = Vector3(dir.x, 0, dir.z).normalized().rotated(Vector3.UP, _err.x)
		pit = atan2(dir.y, maxf(Vector2(dir.x, dir.z).length(), 0.3)) + _err.y
		_pelear(dt, dir, dist, fw, w)
	else:
		_andar(dt, inp)
		if ri < ruta.size():
			var ad := ruta[mini(ri + 2, ruta.size() - 1)] - pos()
			if Vector2(ad.x, ad.z).length() > 0.4:
				tgt = Vector3(ad.x, 0, ad.z).normalized()
				pit = clampf(atan2(ad.y, maxf(Vector2(ad.x, ad.z).length(), 1.0)), -0.5, 0.5)
		else:
			_mira_t -= dt
			if _mira_t <= 0.0:                                 # en su puesto: barre los accesos
				_mira_t = randf_range(1.2, 2.8)
				_mira = ((_oido if _oido != null else m.foco(self)) - pos()).normalized().rotated(Vector3.UP, randf_range(-0.9, 0.9))
			tgt = Vector3(_mira.x, 0, _mira.z).normalized()
	if tgt.length() > 0.5:
		inp.aim = Vector2(tgt.x, -tgt.z)
	a.pitch = move_toward(a.pitch, clampf(pit, -0.9, 0.9), dt * 2.6)

func _andar(dt: float, inp) -> void:
	while ri < ruta.size() and Vector2(ruta[ri].x - pos().x, ruta[ri].z - pos().z).length() < 0.22:
		ri += 1
	if ri >= ruta.size():
		return
	_atajo_t -= dt
	if _atajo_t <= 0.0 and _trabado <= 0.0:                    # atajo recto: sin zigzag de grilla
		_atajo_t = 0.12
		for k in [5, 3, 2, 1]:
			if ri + k < ruta.size() and nav.recto(pos(), ruta[ri + k]) and _libre(ruta[ri + k]):
				ri += k
				break
	var d := ruta[ri] - pos()
	var dir := Vector2(d.x, -d.z).normalized()
	inp.move = dir * _prisa()
	# trabado (otro cuerpo, un borde): prueba de costado y rehace el camino
	_trabado = _trabado + dt if a.velocity.length() < 0.35 else 0.0
	if _trabado > 0.35 and _trabado <= 1.0:                    # vuelve al punto pisable más cercano (se enganchó en una esquina)
		var i: int = nav.cerca(pos())
		if i >= 0:
			var q: Vector3 = nav.punto(i) - pos()
			inp.move = Vector2(q.x, -q.z).normalized() if Vector2(q.x, q.z).length() > 0.12 else Vector2(-dir.y, dir.x)
	elif _trabado > 1.0:
		inp.move = Vector2(-dir.y, dir.x) * (1.0 if randf() < 0.5 else -1.0)
		_trabado = 0.0
		_atajo_t = 0.8
		_ir(_destino)

## Con cuánta prisa camina (0,35 agazapado … 1 corriendo).
func _prisa() -> float:
	var prisa := 1.0 if (alerta <= 0.0 or bool(orden.get("urgente", false)) or _cubre_t > 0.0) else 0.72
	if ruta.size() - ri <= 2 and orden.get("tipo", "") != "patrulla":
		prisa = minf(prisa, 0.6)
	return prisa

## ¿Pasa el cuerpo entero, derecho, hasta ahí? (dos rayos a la altura de las barandas, uno por cada hombro)
var _atajo_t := 0.0
func _libre(q: Vector3) -> bool:
	var d := q - pos()
	d.y = 0.0
	if d.length() < 0.1:
		return true
	var l := d.normalized().cross(Vector3.UP) * 0.35
	var sp: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	for s in [-1.0, 1.0]:
		var o: Vector3 = pos() + Vector3(0, 0.6, 0) + l * s
		var r := PhysicsRayQueryParameters3D.create(o, o + d, 1 | 2 | 8, [a.get_rid()])
		if not sp.intersect_ray(r).is_empty():
			return false
	return true

func _pelear(dt: float, dir: Vector3, dist: float, fw: Vector3, w) -> void:
	var inp = a.inp
	if solo_filo:
		if m.transcurrido > _ir_t or ri >= ruta.size():
			_ir(blanco.pos() if ve else ult)
		_andar(dt, inp)
		inp.melee = ve and dist < 1.7
		return
	if _cubre_t > 0.0 or _empuja():
		_andar(dt, inp)
	else:
		_mov_t -= dt
		if _mov_t <= 0.0:
			_mov_t = randf_range(0.7, 1.6)
			var lat := Vector3(-dir.z, 0, dir.x).normalized() * (1.0 if randf() < 0.5 else -1.0)
			var r := randf()
			_mov = Vector3.ZERO
			_agacha = false
			if dist > 16.0 and r < 0.55:
				_mov = Vector3(dir.x, 0, dir.z).normalized() + lat * 0.4
			elif r < 0.7:
				_mov = lat
			elif dist < 5.0 and r < 0.85:
				_mov = -Vector3(dir.x, 0, dir.z).normalized()
			else:
				_agacha = dist > 7.0
			if _mov != Vector3.ZERO:
				var q := pos() + _mov.normalized() * 1.3
				var i: int = nav.cerca(q)
				if i < 0 or Vector2(nav.punto(i).x - q.x, nav.punto(i).z - q.z).length() > 0.7 or absf(nav.punto(i).y - q.y) > 0.5:
					_mov = -_mov * 0.5
		if _mov != Vector3.ZERO:
			var mv := _mov.normalized()
			inp.move = Vector2(mv.x, -mv.z) * 0.62
		inp.crouch = _agacha
	if not ve or w == null or w.reloading or visto_t < reac or w.mag == 0:
		return
	# ---- ráfagas
	if _pausa > 0.0:
		_pausa -= dt
		return
	var ang := acos(clampf(Vector3(dir.x, 0, dir.z).normalized().dot(fw), -1.0, 1.0))
	if ang > maxf(0.09, 0.45 / maxf(dist, 1.0)):
		return
	if SHOTS.fuego_amigo == 1 and _compa_en_medio(dir, dist):       # con fuego amigo no tira a través de un compañero
		return
	_raf -= dt
	if _raf <= 0.0:
		_raf = randf_range(0.22, 0.55) if dist > 9.0 else randf_range(0.45, 0.9)
		_pausa = randf_range(0.18, 0.55) * pausa_k * clampf(dist / 14.0, 0.5, 1.8)
		return
	if bool(w.stats.auto):
		inp.fire = true
	else:
		_semi = not _semi
		inp.fire = _semi

# ------------------------------------------------------------------------------------------------ simulado (lejos y sin verse)

func _compa_en_medio(dir: Vector3, dist: float) -> bool:
	var u := dir / maxf(dist, 0.01)
	for o in m.gente:
		if o != self and o.vivo and o.eq == eq and o.a != null:
			var d: Vector3 = o.pecho() - ojo()
			var k := d.dot(u)
			if k > 0.3 and k < dist and (d - u * k).length() < 0.55:
				return true
	return false

func lejos(dt: float) -> void:
	_piensa -= dt
	if _piensa <= 0.0 and hay_turno(2):
		_pensar(0.35 - _piensa)
		_piensa = randf_range(0.3, 0.42)
	var p: Vector3 = a.global_position
	if (not ve or (m.ap != null and _empuja())) and ri < ruta.size():
		var falta: float = 2.75 * dt * (1.0 if alerta <= 0.0 else 0.8) * a.lastre
		while falta > 0.0 and ri < ruta.size():
			var d := ruta[ri] - p
			var l := Vector2(d.x, d.z).length()                # en planta: al pie de una escalera el punto y el escalón no tienen la misma altura
			if l <= falta:
				p = ruta[ri]
				ri += 1
				falta -= l
			else:
				p += d / l * falta
				falta = 0.0
			var f := Vector2(d.x, -d.z)
			if f.length() > 0.05:
				a.aim_dir = f.normalized()
		p.y = PASOS.altura(p.x, p.z, p.y)
		a.global_position = p
	a.velocity = Vector3.ZERO
	if not ve or blanco == null or visto_t < reac:
		return
	if solo_filo:                                              # corre hacia él y, cuando llega, lo apuñala
		var hasta: Vector3 = blanco.pos()
		if hasta.distance_to(p) > 1.4:
			var i: int = nav.cerca(p.move_toward(hasta, 3.4 * dt))
			if i >= 0:
				a.global_position = p.move_toward(nav.punto(i) if hasta.distance_to(p) > 3.0 else hasta, 3.4 * dt)
			return
		a.protegido = 0.0
		if blanco.activo or blanco.es_jugador:
			blanco.a.take_damage({"damage": 120.0, "type": "knife", "zone": "torso", "bone": "mixamorig_Spine1", "point": blanco.pecho(), "dir": (hasta - p).normalized(), "shooter": a, "force": 2.0, "anim": "stab"})
		else:
			blanco.herido_lejos(120.0, self)
		return
	var dir: Vector3 = blanco.pecho() - ojo()
	a.aim_dir = Vector2(dir.x, -dir.z).normalized()
	_lejos_t -= dt
	if _lejos_t > 0.0:
		return
	_lejos_t = randf_range(0.45, 0.95) * pausa_k
	var w = a.weapon()
	a.protegido = 0.0                                          # el que tira deja de estar protegido, también de lejos
	if SHOTS.fuego_amigo == 1 and _compa_en_medio(dir, dir.length()):
		return
	if w != null:
		SONS.disparo(a, w, ojo())
	var dist := dir.length()
	if blanco.activo or blanco.es_jugador:                     # el otro está a la vista del jugador: bala de verdad
		var e := lerpf(err0, err1, clampf(visto_t / 1.8, 0.0, 1.0))
		var dd := dir.normalized().rotated(Vector3.UP, randfn(0.0, e)) + Vector3.UP * randfn(0.0, e * 0.6)
		if w == null:
			SHOTS.fire(a.get_tree(), ojo(), dd, 28.0, a, a.hitbox_rids())
			return
		var o: Dictionary = SHOTS.de_arma(w)
		for _i in int(o.pellets):
			SHOTS.fire(a.get_tree(), ojo(), dd if int(o.pellets) == 1 else dd.rotated(Vector3.UP, deg_to_rad(randfn(0.0, float(w.stats.spread) * 0.5))) + Vector3.UP * randfn(0.0, 0.02), float(w.stats.damage), a, a.hitbox_rids(), o)
	elif randf() < clampf(0.62 - dist * 0.014, 0.12, 0.6) * (1.0 - err1 * 6.0) * (0.6 if m.ap != null and blanco.a_cubierto(a.global_position) else 1.0):
		blanco.herido_lejos(randf_range(26.0, 58.0), self)

## Está parado y tiene algo que lo tapa para el lado de `de`: de lejos le pegan menos (de cerca lo resuelven la bala y la pared).
func a_cubierto(de: Vector3) -> bool:
	if ri < ruta.size():
		return false
	var i: int = nav.cerca(pos())
	return i >= 0 and nav.cobertura(i, de - nav.punto(i)) > 0

func herido_lejos(dano: float, por) -> void:
	if not vivo or (a.protegido > 0.0 and m.ap != null):
		return
	a.health -= dano * PROTE.simulada(a, por.a.weapon() if por.a != null else null, pos().distance_to(por.pos()), dano)
	alerta = 5.0
	_oido = por.pos()
	if a.health <= 0.0:
		m.baja_lejos(self, por)
