extends RefCounted
## CAMINOS de la torre: misma interfaz que systems/ai/nav_mapa.gd (punto, cerca, camino, recto, cobertura, buscar_cobertura, azar_cerca) pero sobre módulos
## apilados. Cada módulo trae su propia red (nav.json) y se comparte entre pisos; entre módulos se pasa por los portales (pasos de las alas, escaleras).
## Un punto se nombra con un número: instancia × 4096 + punto del módulo. Sin class_name (paquete de código).

const BASE := 4096
var t                                    ## torre_map.gd
var _legs := {}                          ## módulo → {i·BASE + j → PackedVector3Array} (tramos entre portales, ya calculados)

func _init(torre) -> void:
	t = torre

func punto(i: int) -> Vector3:
	var s = t.insts[i / BASE]
	return s.xf * (s.mod.nav.p as PackedVector3Array)[i % BASE]

func cerca(q: Vector3) -> int:
	var s = t.inst_en(q)
	if s == null:
		return -1
	var j: int = s.mod.cerca(s.inv * q)
	if j < 0:                                             # en el borde entre dos módulos: el vecino
		for o in t.planta(s.piso):
			if o != s:
				j = o.mod.cerca(o.inv * q)
				if j >= 0:
					return o.i * BASE + j
		return -1
	if s.piso > 0 and q.y < s.piso * t.ALTO - 0.15:       # los últimos escalones ya cuentan como el piso de arriba, pero son de la escalera de abajo
		var n = t.nucleo(s.piso - 1)
		var k: int = n.mod.cerca(n.inv * q)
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
	if a.piso == b.piso:
		_en_piso(r, a, i % BASE, b, j % BASE)
		return r
	# de un piso a otro: la escalera que dé menos vuelta
	var pa: Vector3 = de
	var mejor := 0
	var mc := 1e9
	for e in 2:
		var c: float = pa.distance_to(t.boca(a.piso, e)) + t.boca(b.piso, e).distance_to(hasta)
		if c < mc:
			mc = c
			mejor = e
	var na = t.nucleo(a.piso)
	var nb = t.nucleo(b.piso)
	_en_piso(r, a, i % BASE, na, na.mod.nav.q[na.esc[mejor]])
	var sube: bool = b.piso > a.piso
	var k: int = a.piso
	while k != b.piso:                                    # el tramo de escalera es del piso de ABAJO
		var bajo = t.nucleo(k if sube else k - 1)
		var p0: int = bajo.mod.nav.q[bajo.esc[mejor]]
		var p1: int = bajo.mod.nav.q[bajo.esc[mejor] + 2]
		_sumar(r, bajo, _tramo(bajo, p0, p1) if sube else _tramo(bajo, p1, p0))
		k += 1 if sube else -1
	_en_piso(r, nb, nb.mod.nav.q[nb.esc[mejor]], b, j % BASE)
	return r

func _en_piso(r: PackedVector3Array, a, i: int, b, j: int) -> void:
	if a == b:
		_sumar(r, a, _local(a, i, j))
		return
	var nu = t.nucleo(a.piso)
	if a != nu and b != nu:                               # de un ala a la otra: por el núcleo
		var m: Vector3 = nu.xf * (nu.mod.nav.p as PackedVector3Array)[nu.mod.nav.q[nu.paso(b, 0)]]
		var m2: Vector3 = nu.xf * (nu.mod.nav.p as PackedVector3Array)[nu.mod.nav.q[nu.paso(b, 1)]]
		var pa: Vector3 = a.xf * (a.mod.nav.p as PackedVector3Array)[i]
		var pb: Vector3 = b.xf * (b.mod.nav.p as PackedVector3Array)[j]
		var h := 0 if pa.distance_to(m) + m.distance_to(pb) < pa.distance_to(m2) + m2.distance_to(pb) else 1
		var c: int = nu.mod.nav.q[nu.paso(b, h)]
		_en_piso(r, a, i, nu, c)
		_en_piso(r, nu, c, b, j)
		return
	var ala = a if a != nu else b
	var li := i if a == ala else j
	var ni := j if a == ala else i
	var pal: Vector3 = ala.xf * (ala.mod.nav.p as PackedVector3Array)[li]
	var pnu: Vector3 = nu.xf * (nu.mod.nav.p as PackedVector3Array)[ni]
	var mh := 0
	var mc := 1e9
	for h in 2:
		var q: Vector3 = nu.xf * (nu.mod.nav.p as PackedVector3Array)[nu.mod.nav.q[nu.paso(ala, h)]]
		var c := pal.distance_to(q) + q.distance_to(pnu)
		if c < mc:
			mc = c
			mh = h
	var pn: int = nu.mod.nav.q[nu.paso(ala, mh)]
	var pl: int = ala.mod.nav.q[ala.union_de(mh)]
	if a == ala:
		_sumar(r, ala, _local(ala, li, pl))
		_sumar(r, nu, _local(nu, pn, ni))
	else:
		_sumar(r, nu, _local(nu, ni, pn))
		_sumar(r, ala, _local(ala, pl, li))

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
