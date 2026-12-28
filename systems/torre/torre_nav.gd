extends RefCounted
## CAMINOS de la torre: misma interfaz que systems/ai/nav_mapa.gd (punto, cerca, camino, recto, cobertura, buscar_cobertura, azar_cerca) pero sobre módulos
## apilados. Cada módulo trae su propia red (nav.json) y se comparte entre pisos; entre módulos se pasa por los portales (pasos de las alas, escaleras).
## Los módulos pueden ser de cualquier tamaño y tener las puertas que sean: los pasos salen de torre_map.cruces.
## Un punto se nombra con un número: instancia × 4096 + punto del módulo. Sin class_name (paquete de código).

const BASE := 4096
var t                                    ## torre_map.gd
var _legs := {}                          ## módulo → {i·BASE + j → PackedVector3Array} (tramos entre portales, ya calculados)
var g := Grafo.new()                     ## los pasos entre módulos (torre_map.cruces): por acá se decide el recorrido y después cada módulo pone su tramo

## Los nodos son los pasos; dos se unen si dan al mismo módulo y lo que cuesta ir de uno a otro se mide UNA vez, cuando alguien lo pregunta.
class Grafo extends AStar3D:
	var de := {}                          ## [nodo menor, nodo mayor] → [[Inst, punto, punto], …]
	var costo := {}
	var nav
	func _compute_cost(a: int, b: int) -> float:
		if a < 2 or b < 2:                 # las puntas del pedido
			return get_point_position(a).distance_to(get_point_position(b)) * 1.25
		var k := Vector2i(mini(a, b), maxi(a, b))
		if not costo.has(k):
			var m := 1e6
			for q in de.get(k, []):
				m = minf(m, nav.largo_tramo(q[0], q[1], q[2]))
			costo[k] = m
		return costo[k]
	func _estimate_cost(a: int, b: int) -> float:
		return get_point_position(a).distance_to(get_point_position(b))

func _init(torre) -> void:
	t = torre
	g.nav = self
	g.add_point(0, Vector3.ZERO)
	g.add_point(1, Vector3.ZERO)
	for i in t.cruces.size():
		var c: Dictionary = t.cruces[i]
		g.add_point(i + 2, c.w)
		for x in c.l:
			var s = x[0]
			if not s.has_meta("cruces"):
				s.set_meta("cruces", [])
			var p: int = s.mod.nav.q[x[1]]
			if p < 0:
				continue
			for o in s.get_meta("cruces"):          # [nodo, punto del módulo]
				var k := Vector2i(o[0], i + 2)
				if not g.de.has(k):
					g.de[k] = []
				g.de[k].append([s, o[1], p])
				g.connect_points(o[0], i + 2)
			s.get_meta("cruces").append([i + 2, p])

func largo_tramo(s, a: int, b: int) -> float:
	var l := _tramo(s, a, b)
	return _largo(l) if _llega(l, s, b) else 1e6

static func _llega(l: PackedVector3Array, s, b: int) -> bool:      # _local() da lo que pueda aunque no haya camino
	return not l.is_empty() and l[-1].distance_squared_to((s.mod.nav.p as PackedVector3Array)[b]) < 0.01

## Deja medidos los tramos de un módulo (al cargar, para que no se note jugando).
func medir(s) -> void:
	var l: Array = s.get_meta("cruces", [])
	for i in l.size():
		for j in range(i + 1, l.size()):
			g._compute_cost(l[i][0], l[j][0])

func punto(i: int) -> Vector3:
	var s = t.insts[i / BASE]
	return s.xf * (s.mod.nav.p as PackedVector3Array)[i % BASE]

func cerca(q: Vector3) -> int:
	var s = t.inst_en(q)
	if s == null:
		return -1
	var j: int = s.mod.cerca(s.inv * q)
	if j < 0 and s.piso > 0 and q.y < s.piso * t.ALTO - 0.15:      # en los últimos escalones, y arriba no hay piso tan cerca: es la escalera de abajo (un grupo quedaba ahí clavado para siempre)
		for o in t.planta(s.piso - 1):
			j = o.mod.cerca(o.inv * q)
			if j >= 0:
				return o.i * BASE + j
	if j < 0:                                             # en el borde entre dos módulos: el vecino
		for o in t.planta(s.piso):
			if o != s:
				j = o.mod.cerca(o.inv * q)
				if j >= 0:
					return o.i * BASE + j
		return -1
	if s.piso > 0 and q.y < s.piso * t.ALTO - 0.15:       # los últimos escalones ya cuentan como el piso de arriba, pero son de la escalera de abajo
		var n = t._en(s.piso - 1, q.x, q.z)
		var k: int = n.mod.cerca(n.inv * q) if n != null and n != s else -1
		if k >= 0 and punto(n.i * BASE + k).distance_squared_to(q) < punto(s.i * BASE + j).distance_squared_to(q):
			return n.i * BASE + k
	return s.i * BASE + j

func _local(s, a: int, b: int) -> PackedVector3Array:
	return (s.mod.nav.a as AStar3D).get_point_path(a, b, true)

func _tramo(s, a: int, b: int) -> PackedVector3Array:     # entre portales: se calcula una vez por módulo
	var d: Dictionary = _legs.get_or_add(s.mod.id, {})
	var k := a * BASE + b
	if not d.has(k):
		d[k] = _local(s, a, b)
	return d[k]

func _sumar(ruta: PackedVector3Array, s, tr: PackedVector3Array) -> void:
	for q in tr:
		var w: Vector3 = s.xf * q
		if ruta.is_empty() or ruta[-1].distance_squared_to(w) > 0.01:
			ruta.append(w)

func camino(de: Vector3, hasta: Vector3) -> PackedVector3Array:
	var i := cerca(de)
	var j := cerca(hasta)
	var r := PackedVector3Array()
	if i < 0 or j < 0:
		return r
	var a = t.insts[i / BASE]
	var b = t.insts[j / BASE]
	if a == b:
		var l := _local(a, i % BASE, j % BASE)
		var derecho := de.distance_to(hasta)
		if _llega(l, a, j % BASE) and _largo(l) < derecho * 2.5 + 14.0:      # si adentro da toda la vuelta, quizá por el sector de al lado sea más corto
			_sumar(r, a, l)
			return r
	var ca: Array = a.get_meta("cruces", [])
	var cb: Array = b.get_meta("cruces", [])
	if ca.is_empty() or cb.is_empty():
		if a == b:
			_sumar(r, a, _local(a, i % BASE, j % BASE))
		return r
	for k in 2:
		for o in g.get_point_connections(k):
			g.disconnect_points(k, o)
	g.set_point_position(0, punto(i))
	g.set_point_position(1, punto(j))
	for c in ca:
		g.connect_points(0, c[0])
	for c in cb:
		g.connect_points(1, c[0])
	var v := g.get_id_path(0, 1)
	if v.size() < 3:
		return r
	var q: int = i % BASE                                 # el punto donde está parado, del módulo que viene cruzando
	var s = a
	for n in range(1, v.size() - 1):
		var tr: Array = [s, q, -1]
		if n == 1:
			for c in ca:
				if c[0] == v[1]:
					tr[2] = c[1]
			_sumar(r, a, _local(a, q, tr[2]))
		else:
			var mejor := 1e9
			for o in g.de[Vector2i(mini(v[n - 1], v[n]), maxi(v[n - 1], v[n]))]:
				var m := largo_tramo(o[0], o[1], o[2])
				if m < mejor:
					mejor = m
					tr = [o[0], o[1], o[2]] if v[n - 1] < v[n] else [o[0], o[2], o[1]]
			_sumar(r, tr[0], _tramo(tr[0], tr[1], tr[2]))
	for c in cb:
		if c[0] == v[-2]:
			_sumar(r, b, _local(b, c[1], j % BASE))
	if a == b:                                            # al final convenía por adentro
		var l := _local(a, i % BASE, j % BASE)
		if _llega(l, a, j % BASE) and _largo(l) <= _largo(r) * 1.05:
			r = PackedVector3Array()
			_sumar(r, a, l)
	return r

## DAR LA VUELTA: un camino que no sea el derecho y llegue al mismo lugar por otro lado (por otra puerta, por atrás de los muebles). Vacío si no hay otro que
## valga la pena. Se le sube el costo a la mitad del camino corto, se busca de nuevo y se deja todo como estaba.
func rodeo(de: Vector3, hasta: Vector3) -> PackedVector3Array:
	var corto := camino(de, hasta)
	if corto.size() < 5 or absf(de.y - hasta.y) > 1.0:
		return PackedVector3Array()
	var tocados := []
	for f in [0.35, 0.5, 0.65, 0.8]:
		var w: Vector3 = corto[int(corto.size() * f)]
		var s = t.inst_en(w)
		if s == null:
			continue
		var q: Vector3 = s.inv * w
		var c: Vector3i = s.mod.celda(q)
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for i in s.mod.nav.celdas.get(c + Vector3i(dx, 0, dz), PackedInt32Array()):
					if (s.mod.nav.p as PackedVector3Array)[i].distance_to(q) < 1.9 and s.mod.nav.a.get_point_weight_scale(i) < 2.0:
						s.mod.nav.a.set_point_weight_scale(i, 12.0)
						tocados.append([s.mod.nav.a, i])
	var r := camino(de, hasta)
	for x in tocados:
		x[0].set_point_weight_scale(x[1], 1.0)
	var aparte := 0.0
	for p in r:
		var d := 1e9
		for q in corto:
			d = minf(d, p.distance_squared_to(q))
		aparte = maxf(aparte, d)
	return r if aparte > 9.0 and _largo(r) < _largo(corto) * 2.6 + 6.0 else PackedVector3Array()

static func _largo(r: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, r.size()):
		l += r[i - 1].distance_to(r[i])
	return l

## ¿Se puede ir derecho pisando siempre puntos del mapa?
func recto(de: Vector3, hasta: Vector3) -> bool:
	if absf(de.y - hasta.y) > 0.3:
		return false
	var n := ceili(de.distance_to(hasta) / 0.45)
	for k in range(1, n):
		if not pisable(de.lerp(hasta, float(k) / n)):
			return false
	return true

func pisable(w: Vector3, r2 := 0.42) -> bool:
	var s = t.inst_en(w)
	if s == null:
		return false
	var q: Vector3 = s.inv * w
	var pts: PackedVector3Array = s.mod.nav.p
	var c: Vector3i = s.mod.celda(q)
	for dx in [0, -1, 1]:
		for dz in [0, -1, 1]:
			for i in s.mod.nav.celdas.get(c + Vector3i(dx, 0, dz), PackedInt32Array()):
				if Vector2(pts[i].x - q.x, pts[i].z - q.z).length_squared() < r2 and absf(pts[i].y - q.y) < 0.3:
					return true
	return false

## Cobertura del punto i mirando hacia `dir` (mundo): 0 nada · 1 baja · 2 alta.
func cobertura(i: int, dir: Vector3) -> int:
	var s = t.insts[i / BASE]
	return _cob(s, i % BASE, s.inv.basis * dir)

func _cob(s, j: int, dl: Vector3) -> int:
	var c: PackedInt32Array = s.mod.nav.c
	if j >= c.size():
		return 0
	return (c[j] >> (posmod(roundi(atan2(dl.z, dl.x) / (PI * 0.25)), 8) * 2)) & 3

func buscar_cobertura(w: Vector3, amenaza: Vector3, radio := 7.0, ocupados := {}) -> Array:
	var s = t.inst_en(w)
	if s == null:
		return [-1, 0]
	var q: Vector3 = s.inv * w
	var am: Vector3 = s.inv * amenaza
	var pts: PackedVector3Array = s.mod.nav.p
	var c: Vector3i = s.mod.celda(q)
	var r := ceili(radio / 1.5)
	var mejor := -1
	var mt := 0
	var mv := 1e9
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			for i in s.mod.nav.celdas.get(c + Vector3i(dx, 0, dz), PackedInt32Array()):
				var d := pts[i].distance_to(q)
				if d > radio or ocupados.has(s.i * BASE + i):
					continue
				var tipo := _cob(s, i, am - pts[i])
				if tipo == 0:
					continue
				var v := d + (0.0 if tipo == 1 else 1.2) + (6.0 if pts[i].distance_to(am) < 5.0 else 0.0)
				if v < mv:
					mv = v
					mejor = i
					mt = tipo
	return [s.i * BASE + mejor if mejor >= 0 else -1, mt]

## Un lugar al azar al lado de `q`, sin pared de por medio (en el mismo cuarto): para seguir a alguien o pararse junto a él.
func al_lado(q: Vector3, radio: float) -> Vector3:
	var am: Array = t.ambiente(q)
	for _i in 7:
		var w := azar_cerca(q, radio)
		var o: Array = t.ambiente(w)
		if o[1] == am[1] and o[0] == am[0]:
			return w
	var j := cerca(q)
	return punto(j) if j >= 0 else q

func azar_cerca(q: Vector3, radio: float) -> Vector3:
	for _i in 12:
		var g := randf() * TAU
		var i := cerca(q + Vector3(cos(g), 0, sin(g)) * radio * sqrt(randf()))
		if i >= 0:
			var w := punto(i)
			if absf(w.y - q.y) < 1.0 and Vector2(w.x - q.x, w.z - q.z).length() < radio + 0.8:      # afuera de la pared, «el más cercano» puede ser de la otra punta
				return w
	var j := cerca(q)
	return punto(j) if j >= 0 else q
