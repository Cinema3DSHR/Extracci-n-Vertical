extends "res://systems/modes/reglas/regla.gd"
## CONFLICTO (dueño 31/12/2026): los dos equipos atacan y el frente se mueve vagón por vagón.
##  · Cada equipo es dueño de la mitad del tren al empezar; los dos del medio son de nadie. Sólo se puede tomar el vagón pegado a lo propio.
##  · REAPARICIÓN: en lo tomado que esté unido a la punta propia. El jugador elige cualquiera de sus vagones viendo dónde está cada uno (frente_ui.gd),
##    también uno con rivales adentro: el riesgo es suyo. Si no elige, el más cercano a la pelea que esté libre. Los bots no entran donde hay rivales.
##  · CAÍDOS: mientras esperan pueden ser levantados donde cayeron: no gasta refuerzo. Cualquiera puede; los MÉDICOS (dos por equipo) van a buscarlos, tardan menos y los dejan enteros.
##  · PEDIDOS del jugador: médico (caído o herido) y balas. Viene el que lo hace, si está cerca y no está peleando; si no puede, se dice por qué. Dos y dos por equipo.
##  · REFUERZOS por equipo: uno por cada vuelta. Gana el que toma la punta rival o deja al otro sin refuerzos y sin nadie. Por tiempo, el que tiene más vagones.
##  · El que va perdiendo vuelve antes: un segundo menos por vagón de diferencia.

const POR_CABEZA := 10.0
const LEVANTA_S := 4.0                   ## s que se tarda en levantar a uno…
const MEDICO_S := 2.2                    ## …y un médico
const VA_MEDICO := 38.0                  ## m: hasta dónde va un médico a buscar a un caído
const VA_OTRO := 11.0                    ## …y cualquier otro, si le queda de paso
const AGUANTA := 14.0                    ## s de más que espera el caído si alguien lo está yendo a buscar
const LARGO := 20.0                      ## de vagón a vagón

var refuerzos := {1: 0, 2: 0}
const VA_PEDIDO := 34.0                  ## m: hasta dónde viene el que se pide
const OTRO_PEDIDO := 12.0                ## s hasta poder pedir de nuevo

var medicos: Array = []
var alzo := {}                           ## {bot: cuándo lo levantaron}: ése no eligió dónde volver (lo mira medir_partidas)
var de_balas: Array = []                 ## los que reparten munición
var pedido := {}                         ## {que, va, t}: lo que pidió el jugador y quién viene
var _pedi_t := {"medico": -99.0, "balas": -99.0}
var caidos := {}                         ## quién → {p, t, va, k}: dónde está, hace cuánto, quién va, cuánto lleva
var elegido := -1                        ## el vagón que eligió el jugador (−1 = el más adelantado)
var _en := {}                            ## al que están levantando: vuelve ahí, sin gastar refuerzo
var _firma := {1: [], 2: []}
var levantados := {1: 0, 2: 0}
var levantaste := 0

func preparar() -> void:
	m._lados = {1: "A", 2: "B"}
	var n: int = m.zonas.size()
	for i in n:
		var de := 1 if i < n / 2 - 1 else (2 if i > n / 2 else 0)
		m.zonas[i].duenio = de
		m.zonas[i].prog = [0.0, 1.0, -1.0][de]
	for eq in [1, 2]:
		refuerzos[eq] = roundi(m.por_equipo * POR_CABEZA * float(m.cfg.get("refuerzos", 1.0)))
	_marcador()

func empezar() -> void:
	for eq in [1, 2]:
		var l: Array = m.gente.filter(func(b): return b.eq == eq and b != m.yo)
		for i in l.size():
			if i % 4 == (1 if l.size() > 1 else 0) and medicos.filter(func(b): return b.eq == eq).size() < 2:
				medicos.append(l[i])
			elif i % 4 == 3 or (i == l.size() - 1 and l.size() < 4 and l.size() > 1):
				if de_balas.filter(func(b): return b.eq == eq).size() < 2:
					de_balas.append(l[i])

func _marcador() -> void:
	for eq in [1, 2]:
		m.puntos[eq] = float(refuerzos[eq])

# ------------------------------------------------------------------------------------------------ el frente

## Cuántos vagones seguidos tiene desde su punta.
func largo(eq: int) -> int:
	var n: int = m.zonas.size()
	for i in n:
		if m.zonas[i if eq == 1 else n - 1 - i].duenio != eq:
			return i
	return n

func _z(eq: int, i: int) -> Dictionary:                ## el vagón i contando desde la punta de ese equipo
	return m.zonas[i if eq == 1 else m.zonas.size() - 1 - i]

func ataca(eq: int) -> Dictionary:
	return _z(eq, mini(largo(eq), m.zonas.size() - 1))

func zonas_vivas() -> Array:
	var a := ataca(1)
	var b := ataca(2)
	return [a] if a == b else [a, b]

func disputado(eq: int) -> Array:
	return [ataca(eq).c]

func dentro(p: Vector3, z: Dictionary) -> bool:
	var x := p.x - float(z.rect[0]) + 3.4
	return x >= 0.0 and x < LARGO

func hay_rival(eq: int, z: Dictionary) -> bool:
	return m.gente.any(func(b): return b.vivo and b.eq != eq and dentro(b.pos(), z))

## Los vagones (números de m.zonas) donde ese equipo puede volver a entrar ahora, del más adelantado a su punta.
func elegibles(eq: int) -> Array:
	var r := []
	for i in range(largo(eq) - 1, -1, -1):
		if not hay_rival(eq, _z(eq, i)):
			r.append(i if eq == 1 else m.zonas.size() - 1 - i)
	return r if not r.is_empty() else [0 if eq == 1 else m.zonas.size() - 1]

## Donde puede entrar el jugador: todo lo propio unido a su punta, con rivales o sin.
func mios() -> Array:
	return range(maxi(largo(1), 1))

func elegir(i: int) -> void:
	elegido = i
	m.ap._cola.erase(m.yo)

## Adónde va a volver el jugador.
func destino() -> int:
	return elegido if elegido in mios() else elegibles(1)[0]

func vale_lugar(eq: int, p: Vector3) -> bool:
	return elegibles(eq).slice(0, 2).any(func(i): return dentro(p, m.zonas[i]))

func vale_para(b, p: Vector3) -> bool:
	return dentro(p, m.zonas[destino()]) if b == m.yo else vale_lugar(b.eq, p)

func lugar(b) -> Vector3:
	return _en.get(b, Vector3.INF)

# ------------------------------------------------------------------------------------------------ cuadro a cuadro

func tic(dt: float) -> void:
	for z in zonas_vivas():
		m._tomar(z, dt * 0.85)
	for eq in [1, 2]:
		var f := elegibles(eq)
		if f != _firma[eq]:                              # cambió el frente: lo que cada uno tenía pensado para volver quedó viejo
			_firma[eq] = f
			for b in m.gente:
				if b.eq == eq and not b.vivo:
					m.ap._cola.erase(b)
	_atender(dt)
	for b in caidos.keys():
		var c: Dictionary = caidos[b]
		c.t += dt
		if b.vivo:
			caidos.erase(b)
		elif c.va != null and c.va != m.yo:
			if not c.va.vivo:
				c.va = null
				c.k = 0.0
			elif c.va.pos().distance_to(c.p) < 1.9 and not c.va.ve:
				if c.k == 0.0:
					_agachado(c.va, _tarda(c.va))
				c.k += dt / _tarda(c.va)
				if c.k >= 1.0:
					levantar(b, c.va)
	var n: int = m.zonas.size()
	for eq in [1, 2]:
		if _z(3 - eq, 0).duenio == eq or largo(eq) >= n:
			m._final(eq)
		elif refuerzos[3 - eq] <= 0 and not m.gente.any(func(b): return b.eq == 3 - eq and b.vivo):
			m._final(eq)

func _tarda(b) -> float:
	return MEDICO_S if b in medicos else LEVANTA_S

## Una vez por segundo se ve quién va a buscar a quién: el médico más cercano o, si le queda de paso, cualquiera que no esté peleando.
func segundo() -> void:
	for b in caidos:
		var c: Dictionary = caidos[b]
		if (c.va != null and (c.va == m.yo or c.va.vivo)) or (b == m.yo and not c.get("pidio", false)):      # al jugador, si lo pide
			continue
		var md := 1e9
		var q = null
		for o in m.gente:
			if o == m.yo or not o.vivo or o.eq != b.eq or o.ve or caidos.values().any(func(x): return x.va == o):
				continue
			var med: bool = o in medicos
			var d: float = o.pos().distance_to(c.p) + absf(o.pos().y - c.p.y) * 3.0
			if d < (VA_MEDICO if med else VA_OTRO) and d - (12.0 if med else 0.0) < md:
				md = d - (12.0 if med else 0.0)
				q = o
		c.va = q
		c.k = 0.0
		if q != null:
			_manda(q)

# ------------------------------------------------------------------------------------------------ caídos

func cayo(b, _por, _info: Dictionary) -> void:
	var p: Vector3 = b.pos()
	var i: int = m.nav.cerca(p)
	caidos[b] = {"p": m.nav.p[i] if i >= 0 else p, "t": 0.0, "va": null, "k": 0.0}
	if b == m.yo:
		elegido = -1
		pedido = {}
		_pedi_t.medico = -99.0

## El compañero caído que el jugador tiene al lado (c90_game: botón LEVANTAR).
func caido_cerca():
	for b in caidos:
		if b.eq == 1 and b != m.yo and not b.vivo and (caidos[b].p as Vector3).distance_to(m.yo.pos()) < 1.9:
			return b
	return null

func empezar_a_levantar(b) -> void:
	if not caidos.has(b) or not m.yo.a._proc.is_empty():
		return
	var c: Dictionary = caidos[b]
	c.va = m.yo
	c.k = 0.0
	var a = m.yo.a
	a._start_proc("rcp", (MEDICO_S if a.mej.esp == "medico" else LEVANTA_S) * float(a.mej.cura), {"anim": "lab_a_cpr", "lock": true, "stow_first": true, "done": func():
		if m != null and caidos.has(b) and not b.vivo:
			levantar(b, m.yo)})

func levantar(b, por) -> void:
	_en[b] = caidos[b].p
	caidos.erase(b)
	levantados[b.eq] += 1
	por.puntos += 75
	if b == m.yo:
		b.vivo = true
		m.juego.volver_jugador()
		b.a.protegido = 2.5
		volvio(b)
		m.aviso.emit("TE LEVANTÓ %s" % str(por.nombre).to_upper(), m.COLOR[1])
	else:
		m._volver(b)
		if por == m.yo:
			levantaste += 1
			m.aviso.emit("LEVANTASTE A %s   +75" % str(b.nombre).to_upper(), m.COLOR[1])
	if not (por in medicos or (por == m.yo and por.a.mej.esp == "medico")):
		b.a.health = b.a.max_health * 0.6

func puede_volver(b) -> bool:
	if caidos.has(b):
		var c: Dictionary = caidos[b]
		if c.va == m.yo and m.yo.a._proc.is_empty():          # el jugador lo soltó
			c.va = null
		if c.va != null and c.t < _espera(b.eq) + AGUANTA:
			return false
	return refuerzos[b.eq] > 0

func _espera(eq: int) -> float:
	return float(m.cfg.reaparece) - clampf(float(largo(3 - eq) - largo(eq)), 0.0, 4.0)

func volvio(b) -> void:
	if _en.has(b):
		_en.erase(b)
		alzo[b] = m.transcurrido
		return
	caidos.erase(b)
	if m.transcurrido > 1.0:
		refuerzos[b.eq] = maxi(refuerzos[b.eq] - 1, 0)
		_marcador()
		if refuerzos[b.eq] == 0:
			m.aviso.emit("SIN REFUERZOS: LEVANTÁ A LOS CAÍDOS" if b.eq == 1 else "SE QUEDARON SIN REFUERZOS", m.COLOR[3 - b.eq])

## Cuánto espera el que cae (partida._espera).
func espera(b) -> float:
	return _espera(b.eq)

# ------------------------------------------------------------------------------------------------ pedidos

func _peleando(b) -> bool:
	return b.ve or b.perdido_t < 2.5

func _agachado(b, s: float) -> void:                      ## se lo ve trabajar, si tiene el cuerpo prendido
	if b.activo and b.a._proc.is_empty():
		b.a._start_proc("rcp", s, {"anim": "kneel_work", "lock": true})

## Botones PEDIR MÉDICO y PEDIR BALAS.
func pedir(que: String) -> void:
	if m.transcurrido - float(_pedi_t[que]) < OTRO_PEDIDO:
		return
	var quienes: Array = (medicos if que == "medico" else de_balas).filter(func(b): return b.eq == 1 and b.vivo)
	var donde: Vector3 = caidos[m.yo].p if caidos.has(m.yo) else m.yo.pos()
	quienes = quienes.filter(func(b): return b.pos().distance_to(donde) < VA_PEDIDO)
	var n := "EL MÉDICO" if que == "medico" else "EL DE LAS BALAS"
	if quienes.is_empty():
		m.aviso.emit("%s NO ESTÁ CERCA" % n, Color(1.0, 0.8, 0.3))
		_pedi_t[que] = m.transcurrido - OTRO_PEDIDO + 3.0
		return
	var libres: Array = quienes.filter(func(b): return not _peleando(b))
	if libres.is_empty():
		m.aviso.emit("%s ESTÁ PELEANDO" % n, m.COLOR[2])
		_pedi_t[que] = m.transcurrido - OTRO_PEDIDO + 3.0
		return
	libres.sort_custom(func(a, b): return a.pos().distance_to(donde) < b.pos().distance_to(donde))
	var q = libres[0]
	_pedi_t[que] = m.transcurrido
	if caidos.has(m.yo):
		for o in caidos:                                          # si iba por otro, deja eso
			if caidos[o].va == q:
				caidos[o].va = null
		caidos[m.yo].merge({"pidio": true, "va": q, "k": 0.0}, true)
	else:
		pedido = {"que": que, "va": q, "t": 0.0, "k": 0.0}
	_manda(q)
	m.aviso.emit("VIENE %s" % str(q.nombre).to_upper(), m.COLOR[1])

func _manda(q) -> void:
	q.orden = orden(q)
	q.orden_t = 14.0
	q._destino = Vector3.INF
	q.ri = q.ruta.size()

func _atender(dt: float) -> void:
	if pedido.is_empty():
		return
	var q = pedido.va
	pedido.t += dt
	if not q.vivo or not m.yo.vivo or pedido.t > 25.0:
		pedido = {}
		return
	if _peleando(q):
		m.aviso.emit("%s ENTRÓ EN COMBATE" % str(q.nombre).to_upper(), m.COLOR[2])
		_pedi_t[pedido.que] = m.transcurrido - OTRO_PEDIDO + 3.0
		pedido = {}
		return
	if q.pos().distance_to(m.yo.pos()) > 2.4:
		if q.orden.get("pide", false) and (q.orden.pos as Vector3).distance_to(m.yo.pos()) > 3.0:      # te moviste: te sigue
			_manda(q)
		return
	if pedido.k == 0.0:
		_agachado(q, 1.4)
	pedido.k += dt / 1.4
	if pedido.k < 1.0:
		return
	var a = m.yo.a
	if pedido.que == "medico":
		a.health = a.max_health
		a.injuries.bleeding = 0.0
		Sfx.play_ui("bandage", -6.0)
		m.aviso.emit("%s TE CURÓ" % str(q.nombre).to_upper(), Color(0.46, 0.90, 0.58))
	else:
		m.DOTACION._cargadores(a)
		Sfx.play_ui("nf_pieza", -6.0)
		m.aviso.emit("%s TE DIO BALAS" % str(q.nombre).to_upper(), Color(1.0, 0.8, 0.3))
	q.puntos += 25
	q.orden_t = 0.0
	pedido = {}

func pocas_balas() -> bool:
	var w = m.yo.a.weapon()
	return w != null and w.mag + w.reserve < w.mag_cap() * 2.2

# ------------------------------------------------------------------------------------------------ bots

func orden(b) -> Dictionary:
	for q in caidos:
		if caidos[q].va == b:
			return m._orden("zona", caidos[q].p, 0.8, {"caido": q})
	if pedido.get("va") == b:
		return m._orden("zona", m._hueco(b, m.yo.pos(), 1.6), 0.8, {"pide": true})
	var mia := _z(b.eq, maxi(largo(b.eq) - 1, 0))
	var k: int = m.gente.find(b) % 5
	if (hay_rival(b.eq, mia) and k < 3) or (k == 4 and m._rng.randf() < 0.6):          # sacar al que se metió · uno de cada cinco cuida lo ganado
		return m.orden_zona(b, mia)
	if b in medicos:                                                                     # el médico va un paso atrás
		return m._orden("zona", m._hueco(b, mia.c, 7.0), 1.0, {"cubre": true})
	return m.orden_zona(b, ataca(b.eq))

func orden_vale(b, o: Dictionary) -> bool:
	if o.has("caido"):
		return caidos.has(o.caido) and caidos[o.caido].va == b
	if o.has("pide"):
		return pedido.get("va") == b
	if o.has("zona"):
		return o.zona == ataca(b.eq) or o.zona == _z(b.eq, maxi(largo(b.eq) - 1, 0))
	return true

# ------------------------------------------------------------------------------------------------ pantalla

func marcas() -> Array:
	var r := []
	for b in caidos:
		if b.eq == 1 and b != m.yo:
			r.append({"p": (caidos[b].p as Vector3) + Vector3(0, 0.9, 0), "icono": "reanimar", "col": Color(0.46, 0.90, 0.58), "chica": true})
	return r

func frase() -> Array:
	var c = caido_cerca() if m.yo.vivo else null
	if c != null:
		return ["LEVANTÁ A %s" % str(c.nombre).to_upper(), Color(0.46, 0.90, 0.58)]
	var mia := _z(1, maxi(largo(1) - 1, 0))
	if m.yo.vivo and hay_rival(1, mia) and mia == zonas_vivas()[-1]:
		return ["SACALOS DE %s" % str(mia.n).to_upper(), m.COLOR[2]]
	return ["TOMÁ %s" % str(ataca(1).n).to_upper(), m.COLOR[1]]

func caido() -> String:
	var c: Dictionary = caidos.get(m.yo, {})
	if c.get("va") != null:
		return "%s TE VIENE A LEVANTAR" % str(c.va.nombre).to_upper() if c.k <= 0.0 else "%s TE ESTÁ LEVANTANDO" % str(c.va.nombre).to_upper()
	return "" if refuerzos[1] > 0 else "NO HAY REFUERZOS: QUE TE LEVANTEN"

func rotulos() -> Array:
	return ["REFUERZOS", "REFUERZOS"]

func por_tiempo() -> bool:
	var a := largo(1)
	var b := largo(2)
	if a == b:
		a = refuerzos[1]
		b = refuerzos[2]
	m._final(1 if a > b else (2 if b > a else 0))
	return true

func medir() -> Dictionary:
	return {"vagones": [largo(1), largo(2)], "refuerzos": refuerzos.duplicate(), "levantados": levantados.duplicate(), "levantaste": levantaste}
