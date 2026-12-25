extends RefCounted
## LOS CUARTOS vistos por un rival: qué entradas tiene cada uno, qué esquinas hay que mirar al entrar, dónde esperar sin que te vean desde la puerta, y por
## dónde dar la vuelta para aparecer del otro lado. Los datos salen solos del mapa (tools/mapas/torre_juego.py → modulo.json «salas»): si cambian los
## muebles, cambian ellos. Lo usa bot_humano.gd. Sin class_name (paquete de código).

const AFUERA := ["Ascensor", "Escalera"]                          ## por acá se pasa, no se revisa

static func clave(s, a: int) -> int:
	return s.i * 64 + a

static func sala(s, a: int) -> Dictionary:
	var l: Array = s.mod.d.get("salas", [])
	return l[a] if a >= 0 and a < l.size() else {}

static func en(s, q: Array, y := 0.0) -> Vector3:                 ## punto [x, z] del módulo → mundo
	return s.xf * Vector3(float(q[0]), y, float(q[1]))

static func centro(s, a: int) -> Vector3:
	return en(s, sala(s, a).c, float(s.mod.ambientes[a][4]))

## Las entradas de un cuarto, en el mundo.
static func entradas(s, a: int) -> PackedVector3Array:
	var r := PackedVector3Array()
	for v in sala(s, a).get("v", []):
		r.append(en(s, [v[1], v[2]], float(s.mod.ambientes[a][4])))
	return r

static func esquinas(s, a: int) -> PackedVector3Array:
	var r := PackedVector3Array()
	for v in sala(s, a).get("m", []):
		r.append(en(s, v, float(s.mod.ambientes[a][4])))
	return r

## ¿Se puede ir a revisar? (con techo, con lugar donde pararse, que no sea caja de ascensor ni escalera, y sin llave)
static func sirve(torre, s, a: int, tarjeta: bool) -> bool:
	var q := sala(s, a)
	if not q.get("c") is Array or bool(s.mod.ambientes[a][7]):
		return false
	var n := str(s.mod.ambientes[a][6])
	return not AFUERA.any(func(x): return n.begins_with(x)) and (tarjeta or not n in ["BÚNKER", "Bóveda"]) and s.piso <= torre.plantas

## El próximo cuarto de este piso: el más a mano de los que no vio, con algo de azar; el que está pegado al que se encuentra sale primero, como quien va
## puerta por puerta. `gana` = cuánto le importa lo que haya adentro. [instancia, ambiente] o [].
static func proxima(torre, p: Vector3, k: int, vistas: Dictionary, tarjeta: bool, gana: Callable) -> Array:
	var aca: Array = torre.ambiente(p)
	var pegadas := {}
	for v in sala(aca[0], aca[1]).get("v", []):
		if int(v[0]) >= 0:
			pegadas[clave(aca[0], int(v[0]))] = true
	var mejor := []
	var mv := 1e9
	for s in torre.planta(k):
		for a in s.mod.ambientes.size():
			var c := clave(s, a)
			if vistas.has(c) or (s == aca[0] and a == aca[1]) or not sirve(torre, s, a, tarjeta):
				continue
			var d := 1e9
			for e in entradas(s, a):
				d = minf(d, e.distance_to(p))
			if d > 1e8:
				continue
			var v: float = d + (0.0 if s == aca[0] else 9.0) - (6.0 if pegadas.has(c) else 0.0) - float(gana.call(s, a)) + randf() * 5.0
			if v < mv:
				mv = v
				mejor = [s, a]
	return mejor

## El cuarto pegado a `p` por donde más probablemente se fue alguien que iba hacia `hacia`.
static func escape(torre, p: Vector3, hacia: Vector3, vistas: Dictionary, tarjeta: bool) -> Array:
	var aca: Array = torre.ambiente(p)
	var mejor := []
	var mv := -1e9
	for v in sala(aca[0], aca[1]).get("v", []):
		if int(v[0]) < 0 or vistas.has(clave(aca[0], int(v[0]))) or not sirve(torre, aca[0], int(v[0]), tarjeta):
			continue
		var d := en(aca[0], [v[1], v[2]], 0.0) - p
		d.y = 0.0
		var x: float = d.normalized().dot(hacia.normalized()) * 3.0 - d.length() * 0.35 + randf() * 1.2
		if x > mv:
			mv = x
			mejor = [aca[0], int(v[0])]
	return mejor

## Dónde esperar a alguien que anda por `de`: un punto que no se ve desde afuera de la puerta por la que entraría y desde el que se ve a quien la cruza.
## {pos, mira} o {} si en este cuarto (y en los pegados) no hay ninguno.
static func emboscada(torre, p: Vector3, de: Vector3) -> Dictionary:
	var aca: Array = torre.ambiente(p)
	if aca[1] < 0:
		return {}
	var l := [int(aca[1])]
	for v in sala(aca[0], aca[1]).get("v", []):
		if int(v[0]) >= 0 and not int(v[0]) in l:
			l.append(int(v[0]))
	var mejor := {}
	var mv := -1e9
	for a in l:
		var q := sala(aca[0], a)
		var y := float(aca[0].mod.ambientes[a][4])
		for r in q.get("r", []):
			var w := en(aca[0], r, y)
			var e := en(aca[0], [q.v[int(r[2])][1], q.v[int(r[2])][2]], y)
			if w.distance_to(de) < 3.0:
				continue
			var x: float = (1.0 - torre.claridad(w)) * 4.0 - w.distance_to(p) * 0.45 - e.distance_to(de) * 0.30 + (2.5 if a == int(aca[1]) else 0.0) + randf() * 1.5
			if x > mv:
				mv = x
				mejor = {"pos": w, "mira": e}
	return mejor
