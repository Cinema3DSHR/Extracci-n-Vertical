extends RefCounted
## DÓNDE VUELVE CADA UNO en las partidas rápidas (docs/REGLAMENTO_MAPAS.md, R11 a R16). Lo usa systems/modes/partida.gd; la torre no.
##  · CATÁLOGO (R11): los puntos marcados del mapa más otros sacados de la red de caminos, repartidos por todos los sectores. Cada uno sabe a qué lado queda, cuántas
##    salidas tiene, cuánto reparo hay y qué tan lejos está de lo que se disputa. Se arma al cargar, así que un mapa nuevo no tiene que marcar nada.
##  · PELIGRO (R12): distancia y línea de tiro de los rivales, si miran para ahí, cuánto tardan en llegar caminando, tiros y caídos recientes, compañeros cerca, salidas.
##  · HISTORIAL (R13): lo propio pesa más que lo de los demás y se olvida solo. Entre los mejores se elige al azar, para que nadie lo aprenda.
##  · POR EQUIPOS se vuelve detrás de los propios, no siempre en la base. Las bases se dan vuelta sólo si la propia está tomada.
##  · TODOS CONTRA TODOS es otra cuenta (R16): reparte por densidad y sectores, sin bases.
##  · PROTECCIÓN (R14): PROTEGE_S al volver, y se corta apenas el que volvió apunta, tira, golpea o lanza algo. Nadie pega siendo invulnerable.
## Barato: la cuenta liviana se hace una vez por vuelta y los rayos y caminos se reparten en los cuadros anteriores (`pensar`): nunca más de unas decenas en un cuadro.
## Sin class_name (paquete de código).

const PASTO := preload("res://systems/map/pastizal.gd")
const MEMORIA_S := 25.0                  ## s que se recuerda un lugar usado o una muerte
const TOPE := 110                        ## candidatos por mapa, como mucho
const SECTOR := 7.0                      ## m
const CERCA := 10.0                      ## m: con un rival más cerca que esto no se vuelve si hay otra
const JUSTO := 17.0                      ## m: de acá para arriba un rival ya no molesta
const ALCANCE := 28.0                    ## m caminando: un rival a menos que esto llega (o se lo cruza) antes de los cinco segundos
const PROTEGE_S := 1.5                   ## segundos sin recibir daño al volver (en la torre, los de c90_actor)
const PRONTO := 40.0                     ## lo que resta tener a los rivales a unos 13 m caminando: con más que esto conviene esperar otro lugar
const LEJOS := 34.0                      ## m: más lejos que esto, se pierde tiempo caminando
const MARGEN := 12.0                     ## puntos por debajo del mejor que todavía entran en el sorteo
const MIRA := 60.0                       ## m: hasta dónde importa que lo vean

var m                                    ## partida.gd
var nav
var sitios: Array = []                   ## {id, p, lado, k, sec, sal, rep, marcado}
var base_de := {}                        ## "A" / "B" → lugar
var usados: Array = []                   ## [lugar, momento, quién, qué]: 0 apareció · 1 cayó
var tiros: Array = []                    ## [lugar, momento] de los últimos tiroteos
var vuelta := false                      ## las bases están dadas vuelta (sólo para reaparecer)
var vueltas := 0                         ## cuántas veces se eligió lugar, cuántas quedó un rival a menos de CERCA y cuántas de ésas había otro posible (tests/medir_partidas)
var cerca := 0
var cerca_pudiendo := 0
var _vuelta_t := -99.0
var _tomada := 0.0
var _puestos := {}                       ## al empezar: quién ya tiene lugar
var _cola := {}                          ## quién → {l: [[puntaje, sitio]…], i, ok: [[puntaje, sitio]…]}
var _da := PackedFloat32Array()          ## m caminando desde la base A y desde la B
var _db := PackedFloat32Array()

func _init(partida) -> void:
	m = partida
	nav = m.nav

# ------------------------------------------------------------------------------------------------ catálogo

func armar(marcados: Array) -> void:
	sitios.clear()
	for l in ["A", "B"]:
		base_de[l] = m.base_fija(l)
	_da = nav.distancias(base_de["A"])
	_db = nav.distancias(base_de["B"])
	var ocup := {}
	var vistos := {}
	for q in marcados:
		_sumar(q, true, ocup, vistos)
	# el resto, de la red de caminos: uno cada 3,4 m, en lugar plano, con aire alrededor y donde se pueda salir para más de un lado
	var orden := range(nav.activos.size())
	var az := RandomNumberGenerator.new()
	az.seed = 7
	for i in range(orden.size() - 1, 0, -1):
		var j := az.randi() % (i + 1)
		var t = orden[i]
		orden[i] = orden[j]
		orden[j] = t
	for pasada in [2, 1]:                                          # primero los de más de una salida; los otros sólo si falta gente que ubicar
		for o in orden:
			if sitios.size() >= TOPE:
				break
			var i: int = nav.activos[o]
			var ve: PackedInt64Array = nav.a.get_point_connections(i)
			if ve.size() < 5:
				continue
			var plano := true
			for j in ve:
				if absf(nav.p[j].y - nav.p[i].y) > 0.06:
					plano = false
					break
			if plano and (pasada == 1 or _salidas(i) >= 2):
				_sumar(nav.p[i], false, ocup, vistos)
		if sitios.size() >= 40:
			break

func _sumar(q: Vector3, marcado: bool, ocup: Dictionary, vistos: Dictionary) -> void:
	var i: int = nav.cerca(q)
	if i < 0 or vistos.has(i):
		return
	var c := Vector3i(floori(q.x / 3.4), roundi(q.y), floori(q.z / 3.4))
	if not marcado:
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for u in ocup.get(c + Vector3i(dx, 0, dz), []):
					if (u as Vector3).distance_to(q) < 3.4:
						return
	if not ocup.has(c):
		ocup[c] = []
	ocup[c].append(q)
	vistos[i] = true
	var a := _da[i]
	var b := _db[i]
	var rep := 0
	for d in 8:                                                   # direcciones con algo alto que tape
		rep += int(((nav.cob[i] >> (d * 2)) & 3) == 2)
	sitios.append({"id": sitios.size(), "p": nav.p[i], "i": i, "k": (a - b) / maxf(a + b, 1.0), "lado": 1 if a < b * 0.72 else (2 if b < a * 0.72 else 0), "sec": sector(q),
		"sal": _salidas(i), "rep": rep / 8.0, "marcado": marcado})

static func sector(q: Vector3) -> Vector3i:
	return Vector3i(floori(q.x / SECTOR), roundi(q.y / 3.0), floori(q.z / SECTOR))

## Por cuántos lados se puede salir de ahí: los puntos a unos 5 m caminando, juntados por dirección.
func _salidas(i: int) -> int:
	var o: Vector3 = nav.p[i]
	var visto := {i: true}
	var cola := [i]
	var dirs := {}
	var k := 0
	while k < cola.size() and cola.size() < 90:
		for j in nav.a.get_point_connections(cola[k]):
			if visto.has(j) or nav.a.is_point_disabled(j):
				continue
			visto[j] = true
			var d: Vector3 = nav.p[j] - o
			if Vector2(d.x, d.z).length() > 4.6:
				dirs[posmod(roundi(atan2(d.z, d.x) / (TAU / 6.0)), 6)] = true
			else:
				cola.append(j)
		k += 1
	var n := 0                                                    # direcciones pegadas cuentan como una sola salida, salvo que sea medio mundo (un ambiente abierto)
	for s in 6:
		if dirs.has(s) and not dirs.has((s + 5) % 6):
			n += 1
	return maxi(n, dirs.size() / 2)

# ------------------------------------------------------------------------------------------------ lo que va pasando

func tiro(donde: Vector3) -> void:
	if tiros.is_empty() or m.transcurrido - tiros.back()[1] > 0.25 or (tiros.back()[0] as Vector3).distance_to(donde) > 4.0:
		tiros.append([donde, m.transcurrido])
		if tiros.size() > 24:
			tiros.pop_front()

func cayo(b, donde: Vector3) -> void:
	usados.append([donde, m.transcurrido, b, 1])

## Cada cuadro: la protección de los que volvieron, si las bases se dan vuelta, y el trabajo adelantado de los que están por volver.
var _base_t := 0.0
func tic(dt: float) -> void:
	for b in m.gente:
		var a = b.a
		if a == null or not is_instance_valid(a) or a.protegido <= 0.0:
			continue
		if a.process_mode == Node.PROCESS_MODE_DISABLED:          # dormido no le corre el reloj: quedaba invulnerable hasta que lo encontrabas, y tus primeros tiros no le hacían nada
			a.protegido = maxf(a.protegido - dt, 0.0)
		if a.apunta_mira > 0.3 or a._grenade_hold or (b != m.yo and b.ve and b.visto_t > b.reac * 0.5):
			a.protegido = 0.0
	if m.equipos():
		_base_t += dt
		if _base_t >= 0.25:                                        # (era en todos los cuadros: buscar el lugar de cada uno era lo más caro del árbitro)
			_mirar_bases(_base_t)
			_base_t = 0.0
	for b in m._en_orden():
		if not b.vivo and b.reaparece_t < 0.9 and m.vuelve_solo():
			pensar(b, maxi(1, roundi(dt * 70.0)), false)
			break                                                  # de a uno

## La base propia está TOMADA: la mitad de los rivales adentro de tu tercio y menos compañeros que ellos, durante 4 s. Recién ahí se dan vuelta los dos lados.
func _mirar_bases(dt: float) -> void:
	if not m.bases_giran():
		return
	var t := false
	for eq in [1, 2]:
		var ellos := 0
		var propios := 0
		var total := 0
		for b in m.gente:
			if not b.vivo:
				continue
			var k := lado_de(b.pos(), eq)
			if b.eq == eq:
				propios += int(k < -0.4)
			else:
				total += 1
				ellos += int(k < -0.4)
		if total > 0 and ellos * 2 >= total and ellos >= mini(2, total) and ellos > propios:
			t = true
	_tomada = _tomada + dt if t else maxf(_tomada - dt * 2.0, 0.0)
	if _tomada > 4.0 and m.transcurrido - _vuelta_t > 20.0:
		vuelta = not vuelta
		_vuelta_t = m.transcurrido
		_tomada = 0.0

## −1 = en la base de ese equipo · 0 = a mitad de camino · 1 = en la del rival (contando si están dadas vuelta).
func lado_de(q: Vector3, eq: int) -> float:
	var i: int = nav.cerca(q)
	if i < 0:
		return 0.0
	return _de_equipo((_da[i] - _db[i]) / maxf(_da[i] + _db[i], 1.0), eq)

func _de_equipo(k: float, eq: int) -> float:
	var en_a: bool = str(m._lados.get(eq, "A")) == "A"
	return k if en_a != vuelta else -k

# ------------------------------------------------------------------------------------------------ elegir

## Lugar para `b`, ya mismo. Si hubo tiempo de pensarlo antes, sólo se confirma el elegido.
func lugar(b) -> Vector3:
	usados = usados.filter(func(u): return m.transcurrido - u[1] < MEMORIA_S)
	if m.al_empezar():
		return _inicial(b)
	b.set_meta("espero", 0.0)
	if not _cola.has(b):
		pensar(b, 8)
	var k := 0
	while k < 5 and not _cola[b].ok.any(func(e): return float(e[2]) <= 0.0 and _cerca(b, e[1].p) >= CERCA):      # nada bueno todavía: unos cuantos más, con tope
		pensar(b, 8)
		k += 1
	var ok: Array = _cola[b].ok
	_cola.erase(b)
	var p: Vector3 = m.base(b.eq) if m.equipos() else _por_las_dudas()
	while not ok.is_empty():
		ok.sort_custom(func(x, y): return x[0] > y[0])
		var e: Array = _sorteo(ok)
		p = e[1].p
		if _ocupado(b, p) or (ok.size() > 1 and _cerca(b, p) < CERCA and ok.any(func(x): return x[1] != e[1] and float(x[2]) <= 0.0 and _cerca(b, x[1].p) >= CERCA)) or (ok.size() > 1 and _lo_ven(b, p + Vector3(0, 1.3, 0)) > float(e[2]) + 1.0):      # mientras lo pensaba, alguien se asomó
			ok.erase(e)
			continue
		break
	p = _libre(b, p)
	vueltas += 1
	if _cerca(b, p) < CERCA:                                       # para medir: con un rival a menos de 10 m, ¿había otro lugar bueno?
		cerca += 1
		cerca_pudiendo += int(ok.any(func(e): return float(e[2]) <= 0.0 and _cerca(b, e[1].p) >= CERCA and not _ocupado(b, e[1].p)))
	usados.append([p, m.transcurrido, b, 0])
	return p

## Ya le toca volver pero todo lo bueno está a la vista de alguien, o a pocos pasos: se vuelve a mirar en un ratito (los rivales se mueven). Nunca mucho: el jugador, un segundo y medio como tope.
func conviene_esperar(b) -> bool:
	var lleva: float = b.get_meta("espero", 0.0)
	if lleva >= (1.5 if b == m.yo else 2.5):
		return false
	if not _cola.has(b):
		pensar(b, 3)
	var ok: Array = _cola[b].ok                                    # lo que tic() ya estuvo mirando; sólo si nada sirve se miran tres más (eran ocho en cada intento: un tirón por regreso)
	for e in ok:
		if float(e[2]) <= 0.0 and float(e[3]) < PRONTO and _cerca(b, e[1].p) >= CERCA and not _ocupado(b, e[1].p) and _lo_ven(b, e[1].p + Vector3(0, 1.3, 0)) <= 0.0:
			return false
	pensar(b, 3)
	var falta: bool = _cola[b].i < _cola[b].l.size()               # todavía quedan lugares sin mirar: se sigue con ésos antes de empezar de nuevo
	if not falta:
		_cola.erase(b)
	b.reaparece_t = 0.15 if falta else 0.4
	b.set_meta("espero", lleva + b.reaparece_t)
	return true

## Si no hubiera ningún lugar: el comienzo del mapa o, si queda afuera del tamaño elegido, una base.
func _por_las_dudas() -> Vector3:
	return m.mapa.start if m._se_juega(m.mapa.start) else m.base_fija("A")

func _cerca(b, p: Vector3) -> float:
	var md := 99.0
	for o in m.gente:
		if o.vivo and o.eq != b.eq and o.a != null:
			md = minf(md, o.pos().distance_to(p))
	return md

func _sorteo(ok: Array) -> Array:
	var tope: float = ok[0][0]
	var suma := 0.0
	var pes := []
	for e in ok:
		var w := exp((float(e[0]) - tope) / 5.0) if tope - float(e[0]) <= MARGEN else 0.0
		pes.append(w)
		suma += w
	var x: float = m._rng.randf() * suma
	for i in ok.size():
		x -= pes[i]
		if x <= 0.0:
			return ok[i]
	return ok[0]

## Trabajo adelantado: primero la cuenta liviana de todos los lugares; después, `n` candidatos por llamada con rayos y camino. Sin apuro (`ya` = false) la liviana se
## reparte en varios cuadros: hecha de una sola vez, cada rival que estaba por volver trababa el juego un instante (28/12/2026, tests/tirones).
const DE_A := 14
func pensar(b, n: int, ya := true) -> void:
	if not _cola.has(b):
		_cola[b] = {"l": [], "i": 0, "ok": [], "j": 0, "x": _contexto(b)}      # ok: [puntaje, sitio, cuánto lo ven, cuánto resta todo]
	var c: Dictionary = _cola[b]
	if c.j < sitios.size():
		for _k in (sitios.size() if ya else DE_A):
			if c.j >= sitios.size():
				break
			if m.regla == null or m.regla.vale_lugar(b.eq, sitios[c.j].p):
				c.l.append([_liviano(sitios[c.j], c.x), sitios[c.j]])
			c.j += 1
		if c.j < sitios.size():
			return
		c.l.sort_custom(func(x, y): return x[0] > y[0])
		if not ya:
			return
	for _k in n:
		if c.i >= c.l.size():
			return
		var e: Array = c.l[c.i]
		c.i += 1
		var v: Array = _pesado(b, e[1])
		c.ok.append([float(e[0]) - v[0], e[1], v[1], v[0]])

## Lo que es igual para todos los lugares: dónde está cada uno, qué se disputa, dónde cayeron. Se saca una sola vez.
func _contexto(b) -> Dictionary:
	var g := []
	for o in m.gente:
		if o.vivo and o != b and o.a != null:
			g.append([o.pos(), o.eq == b.eq, o.ve])
	var u_ := []
	for u in usados:
		var viejo: float = 1.0 - (m.transcurrido - u[1]) / MEMORIA_S
		if u[2] == b:                                              # donde recién apareció o cayó: el que lo bajó sigue mirando ahí
			u_.append([u[0], 8.0 * viejo, 70.0 if m.transcurrido - u[1] < 18.0 else 0.0])
		elif u[3] == 1:                                            # acá están cayendo
			u_.append([u[0], 4.0 * viejo * (1.0 if u[2].eq == b.eq else 0.5), 0.0])
		else:
			u_.append([u[0], 2.5 * viejo, 0.0])
	var t_ := []
	for t in tiros:
		if m.transcurrido - t[1] < 5.0:
			t_.append(t[0])
	var eqs: bool = m.equipos()
	return {"gente": g, "equipos": eqs, "eq": b.eq, "retaguardia": _retaguardia(b.eq) if eqs else 0.0, "disputado": m.disputado(b.eq), "usados": u_, "tiros": t_}

## Lo que se sabe sin tirar rayos.
func _liviano(s: Dictionary, x: Dictionary) -> float:
	var p: Vector3 = s.p
	var v: float = float(s.rep) * 5.0 - (12.0 if int(s.sal) < 2 else 0.0) + m._rng.randf() * 6.0
	var md := 99.0
	var amigos := 0
	var junto := 0
	var eqs: bool = x.equipos
	for o: Array in x.gente:
		var d: float = p.distance_to(o[0])
		if d < 1.2:
			v -= 60.0
		if o[1]:
			amigos += int(d > 3.0 and d < 16.0 and not o[2])      # al lado de un compañero tranquilo; al que está a los tiros, no
			junto += int(d < 7.0)
		else:
			md = minf(md, d)
			if not eqs:
				v -= maxf(14.0 - d, 0.0) * 1.6                    # todos contra todos: cuenta cuánta gente hay alrededor, no sólo el más cercano
	if md < CERCA:                                                # sólo si no queda otra; aun así, a 8 m con una pared en el medio es mejor que a la vista de alguien
		v -= 100.0 if md > 7.0 else 150.0
	elif md < JUSTO:
		v -= (JUSTO - md) * 5.0
	elif md > LEJOS and md < 99.0:
		v -= (md - LEJOS) * 1.4
	v += minf(amigos, 2) * 4.0 - maxi(junto - 2, 0) * 8.0
	if eqs:
		var k := _de_equipo(s.k, x.eq)
		v -= maxf(k - float(x.retaguardia), 0.0) * 70.0           # más adelante que los propios, no
		v -= maxf(-0.25 - k, 0.0) * 10.0                          # y tan atrás tampoco hace falta
	for z in x.disputado:                                         # cerca de lo que se disputa, pero nunca encima
		var d := p.distance_to(z)
		v -= (45.0 if d < 8.0 else 0.0) + maxf(d - 28.0, 0.0) * 0.8
	for u: Array in x.usados:
		var d := (u[0] as Vector3).distance_to(p)
		if d < 9.0:
			v -= (9.0 - d) * float(u[1]) + (float(u[2]) if d < 6.0 else 0.0)
	for t: Vector3 in x.tiros:
		if t.distance_squared_to(p) < 121.0:
			v -= 5.0
	return v

## Lo caro: quién lo ve desde donde está y cuánto tarda en llegar el más cercano. [cuánto resta, cuánto de eso es porque lo ven]
func _pesado(b, s: Dictionary) -> Array:
	var ven := _lo_ven(b, s.p + Vector3(0, 1.3, 0))
	var r := ven
	if ven > 0.0:
		return [ven + 100.0, ven]                                  # sólo si no hay otra: no vale la pena buscarle caminos, y tiene que quedar peor que el más incómodo de los que no se ven
	for q in _rivales_cerca(b, s.p):
		var d: float = q.pos().distance_to(s.p)
		if d < ALCANCE:
			var c: PackedVector3Array = nav.camino(q.pos(), s.p)
			var l := 0.0
			for i in range(1, c.size()):
				l += c[i].distance_to(c[i - 1])
			if c.size() > 1 and l < ALCANCE:                       # caminando los dos se encuentran en l / 6 segundos: con menos de cinco, volver es volver a caer
				r += (ALCANCE - l) * 2.2 + maxf(16.0 - l, 0.0) * 2.5
			elif l > d * 1.8:                                      # cerca en línea recta pero lejos caminando: es buen lugar
				r -= 6.0
	return [r, ven]

## Los dos rivales más cercanos.
func _rivales_cerca(b, p: Vector3) -> Array:
	var l := []
	for o in m.gente:
		if o.vivo and o.eq != b.eq and o.a != null:
			l.append([o.pos().distance_squared_to(p), o])
	l.sort_custom(func(x, y): return x[0] < y[0])
	return l.slice(0, 2).map(func(e): return e[1])

## Lo que resta que haya rivales con línea de tiro a ese punto (0 = no lo ve nadie). De cerca pesa más, y más si ya está mirando para ese lado. Un rayo por rival.
func _lo_ven(b, p: Vector3) -> float:
	var l := []
	for o in m.gente:
		if o.vivo and o.eq != b.eq and o.a != null:
			var d: float = o.pos().distance_squared_to(p)
			if d < MIRA * MIRA:
				l.append([d, o])
	l.sort_custom(func(x, y): return x[0] < y[0])
	var n := 0.0
	for i in l.size():
		var o = l[i][1]
		var ojo: Vector3 = o.pos() + Vector3(0, 1.55, 0)
		if m.espacio().intersect_ray(PhysicsRayQueryParameters3D.create(ojo, p, 1 | 16)).is_empty() and not PASTO.corta(ojo, p):
			var d := sqrt(l[i][0])
			var dir := p - ojo
			n += (100.0 if d < 18.0 else (80.0 if d < 40.0 else 60.0)) + (12.0 if Vector2(dir.x, dir.z).normalized().dot(Vector2(o.a.aim_dir.x, -o.a.aim_dir.y)) > 0.5 else 0.0)
	return n

## Hasta dónde llegan los propios, de −1 (la base) a 1: se vuelve detrás de eso.
func _retaguardia(eq: int) -> float:
	var s := 0.0
	var n := 0
	for o in m.gente:
		if o.vivo and o.eq == eq:
			s += lado_de(o.pos(), eq)
			n += 1
	return clampf(s / n if n > 0 else -0.5, -0.75, 0.2)

# ------------------------------------------------------------------------------------------------ al empezar

## Al empezar (y en cada ronda): por equipos, en la base; sin equipos, cada uno lo más lejos posible de los que ya están y donde ninguno lo vea.
func _inicial(b) -> Vector3:
	if m.transcurrido < 0.05 and _puestos.size() >= m.gente.size():
		_puestos.clear()
	var p: Vector3
	var mejor := -1e9
	if m.equipos():
		p = m.base(b.eq)
		for q in m.puntos_base(b.eq):
			var v: float = -(q as Vector3).distance_to(p) * 0.2 + m._rng.randf()
			for o in _puestos:
				if o != b and (_puestos[o] as Vector3).distance_to(q) < 1.1:
					v -= 60.0
			if v > mejor:
				mejor = v
				p = q
		mejor = -1e9
	else:
		p = _por_las_dudas()
		var l := []
		for s in sitios:
			var md := 40.0
			for o in _puestos:
				if o != b:
					md = minf(md, (_puestos[o] as Vector3).distance_to(s.p))
			l.append([md + float(s.rep) * 3.0 + m._rng.randf() * 7.0 - (10.0 if int(s.sal) < 2 else 0.0), s])
		l.sort_custom(func(x, y): return x[0] > y[0])
		for e in l:
			var v: float = e[0]
			if v <= mejor:
				break                                                # de acá para abajo ya no hay nada mejor
			for o in _puestos:
				var ojo: Vector3 = _puestos[o] + Vector3(0, 1.55, 0)
				if o != b and ojo.distance_to(e[1].p) < 50.0 and m.espacio().intersect_ray(PhysicsRayQueryParameters3D.create(ojo, e[1].p + Vector3(0, 1.3, 0), 1 | 16)).is_empty() and not PASTO.corta(ojo, e[1].p + Vector3(0, 1.3, 0)):
					v -= 80.0
			if v > mejor:
				mejor = v
				p = e[1].p
	p = _libre(b, p)
	_puestos[b] = p
	usados.append([p, m.transcurrido, b, 0])
	return p

func otra_ronda() -> void:
	_puestos.clear()
	_cola.clear()
	usados.clear()
	tiros.clear()
	vuelta = false
	_tomada = 0.0

func _ocupado(b, p: Vector3) -> bool:
	for o in m.gente:
		if o != b and o.vivo and o.a != null and o.pos().distance_to(p) < 0.8:
			return true
	return false

## Ese punto, o el más cercano donde no haya nadie parado (dos cuerpos en el mismo lugar se empujan sin fin).
func _libre(b, p: Vector3) -> Vector3:
	var ocup := []
	for o in m.gente:
		if o == b or o.a == null or not o.vivo:
			continue
		var q: Vector3 = _puestos[o] if m.al_empezar() and _puestos.has(o) else o.pos()
		if q.distance_to(p) < 6.0 and (not m.al_empezar() or _puestos.has(o)):
			ocup.append(q)
	var tomado := func(q: Vector3) -> bool:
		for u in ocup:
			if u.distance_to(q) < 0.9:
				return true
		return false
	var i0: int = nav.cerca(p)
	if i0 >= 0 and nav.p[i0].distance_to(p) < 1.5:
		p = nav.p[i0]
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
