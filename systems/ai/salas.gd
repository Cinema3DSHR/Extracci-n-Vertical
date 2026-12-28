extends RefCounted
## LOS CUARTOS vistos por un rival: qué entradas tiene cada uno, qué esquinas hay que mirar al entrar, dónde esperar sin que te vean desde la puerta, y por
## dónde dar la vuelta para aparecer del otro lado. Los datos salen solos del mapa (tools/mapas/torre_juego.py → modulo.json «salas»): si cambian los
## muebles, cambian ellos. Lo usa bot_humano.gd. Sin class_name (paquete de código).

const AFUERA := ["Ascensor", "Escalera", "Rampa a la calle"]                          ## por acá se pasa, no se revisa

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
	return cuartos(s)[a][1] if a >= 0 and a < s.mod.ambientes.size() else PackedVector3Array()

## De cada cuarto del sector, una sola vez: [se revisa (0 no · 1 sí · 2 con llave), entradas en el mundo]. Elegir el próximo cuarto pasaba por todo esto con todos los del piso.
static func cuartos(s) -> Array:
	if not s.has_meta("cuartos"):
		var l := []
		for a in s.mod.ambientes.size():
			var r := PackedVector3Array()
			var q := sala(s, a)
			for v in q.get("v", []):
				r.append(en(s, [v[1], v[2]], float(s.mod.ambientes[a][4])))
			var n := str(s.mod.ambientes[a][6])
			var va := 1
			if not q.get("c") is Array or bool(s.mod.ambientes[a][7]) or AFUERA.any(func(x): return n.begins_with(x)):
				va = 0
			elif n in ["BÚNKER", "Búnker", "Bóveda"]:
				va = 2
			l.append([va, r])
		s.set_meta("cuartos", l)
	return s.get_meta("cuartos")

## La entrada de este cuarto que está a menos de `r` metros de `p`: {p, n (hacia afuera), w (ancho)} en el mundo, o {}.
static func puerta_cerca(s, a: int, p: Vector3, r: float) -> Dictionary:
	var mejor := {}
	for v in sala(s, a).get("v", []):
		var w := en(s, [v[1], v[2]], float(s.mod.ambientes[a][4]))
		var d := Vector2(w.x - p.x, w.z - p.z).length()
		if d < r and absf(w.y - p.y) < 0.6 and v.size() > 5:
			r = d
			mejor = {"p": w, "n": s.xf.basis * Vector3(float(v[4]), 0.0, float(v[5])), "w": float(v[3])}
	return mejor

## CORTAR EL PASTEL: los puntos por donde se rodea el marco de la puerta, desde afuera y a distancia, para ir viendo el cuarto por tajadas. Vacío si no hay
## lugar para hacerlo (un paso angosto, algo delante) o si viene de adentro.
static func arco(nav, v: Dictionary, p: Vector3) -> PackedVector3Array:
	var r := PackedVector3Array()
	var n: Vector3 = v.n
	if (p - v.p).dot(n) < -0.15:
		return r
	var t := n.cross(Vector3.UP)
	var lado := signf((p - v.p).dot(t))
	lado = lado if lado != 0.0 else 1.0
	var de := absf(n.signed_angle_to(Vector3(p.x - v.p.x, 0.0, p.z - v.p.z).normalized(), Vector3.UP))
	for g in [1.20, 0.90, 0.60, 0.30, 0.0, -0.30, -0.60, -0.90, -1.20]:
		if r.is_empty() and g > de + 0.12:                         # ya está más cerca del frente: arranca desde donde está
			continue
		var va := false
		for radio in [1.25, 1.5, 1.0]:
			var w: Vector3 = v.p + (n * cos(g) + t * lado * sin(g)) * radio
			w.y = p.y
			if nav.pisable(w, 0.13):
				r.append(w)
				va = true
				break
		if not va and r.size() > 1:
			break
	return r if r.size() >= 4 else PackedVector3Array()

## Los lugares que dominan un cuarto apenas se entra por `v`: las esquinas del lado de la puerta primero, después las del fondo. [{pos, mira}, …]
static func dominio(torre, nav, s, a: int, v: Dictionary) -> Array:
	var l := esquinas(s, a)
	var c := centro(s, a)
	var o := []
	for i in l.size():
		var w: Vector3 = v.p + (l[i] - v.p).limit_length(3.6)
		for _k in 10:
			if nav.pisable(w) and torre.ambiente(w)[1] == a:
				break
			w = w.move_toward(Vector3(c.x, w.y, c.z), 0.42)
		if o.any(func(x): return x[1].distance_to(w) < 1.0):
			continue
		o.append([absf((l[i] - v.p).dot(v.n)), w, l[(i + 2) % l.size()]])
	o.sort_custom(func(x, y): return x[0] < y[0])
	return o.map(func(x): return {"pos": x[1], "mira": x[2]})

static func esquinas(s, a: int) -> PackedVector3Array:
	var r := PackedVector3Array()
	for v in sala(s, a).get("m", []):
		r.append(en(s, v, float(s.mod.ambientes[a][4])))
	return r

## ¿Se puede ir a revisar? (con techo, con lugar donde pararse, que no sea caja de ascensor ni escalera, y sin llave)
static func sirve(torre, s, a: int, tarjeta: bool) -> bool:
	if a < 0 or a >= s.mod.ambientes.size():
		return false
	var va: int = cuartos(s)[a][0]
	return (va == 1 or (va == 2 and tarjeta)) and s.piso <= torre.plantas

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
## `tomados` = lugares ya ocupados por los compañeros y `misma` = la entrada que cuidan (para cruzar el fuego sobre la misma puerta).
static func emboscada(torre, p: Vector3, de: Vector3, tomados := [], misma = null) -> Dictionary:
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
			if w.distance_to(de) < 3.0 or tomados.any(func(o): return o.distance_to(w) < 1.4) or (misma != null and e.distance_to(misma) > 0.6):
				continue
			var x: float = (1.0 - torre.claridad(w)) * 4.0 - w.distance_to(p) * 0.45 - e.distance_to(de) * 0.30 + (2.5 if a == int(aca[1]) else 0.0) + randf() * 1.5
			if x > mv:
				mv = x
				mejor = {"pos": w, "mira": e}
	return mejor
