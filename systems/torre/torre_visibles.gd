extends RefCounted
## QUÉ SE VE DEL PISO (para systems/torre/ de Extracción Vertical). Sigue la mirada de la cámara de ambiente en ambiente por los huecos: puertas abiertas, vidrios y
## pasos sin puerta. Lo que no se alcanza no se dibuja. No necesita hornear ni archivos nuevos: los huecos salen de los ambientes, los choques y las puertas del
## módulo. Ante la duda, se ve: nunca falta nada; a lo sumo sobra. Probado con los módulos reales: imagen idéntica punto por punto (prueba_visibles.gd). Sin class_name.

const PASA := ["vidriada", "vidrio", "reja"]          ## hojas por las que se ve aunque estén cerradas
var amb: Array = []                                    ## [instancia, índice en su módulo, Rect2 (x, z) en el mundo, piso, techo]
var huecos: Array = []                                 ## {a, b, q: esquinas en el mundo, n: normal de a hacia b, r: registro de la puerta o null, pared: no se pasa}
var ve := PackedByteArray()                            ## ambiente → 0 no se ve · 1 se ve · 2 sólo su pared, desde el otro lado
var _marcos := {}                                      ## instancia → {pieza: [lugares en `ve`]}: las que tienen el marco de una puerta cerrada que da a otro sector
var _de: Array = []                                    ## ambiente → sus huecos
var _base := {}                                        ## instancia → número de su primer ambiente
var _caja: Array = []                                  ## [Rect2 de la instancia, primer ambiente, último + 1]: la mirada empieza buscando sólo donde está la cámara
var _inv := Transform3D()
var _ojo := Vector3.ZERO
var _tx := 1.0
const JUNTA := 1.1                                    ## m que puede haber entre dos sectores que se tocan: cada uno trae su pared (medio metro) y el paso es un túnel cortito
var _ty := 1.0

## `insts`: las instancias que se ven unas a otras (un piso de la torre; en la base, los dos pisos que comparte una doble altura), con su xf y sus puertas (`vivas`).
## Una vez por bloque.
func armar(insts: Array) -> void:
	var muros := {}                                    # instancia → [Rect2, desde, hasta]
	var hojas := {}
	for s in insts:
		_regs.append_array(s.vivas)
		muros[s] = []
		hojas[s] = []
		var todo := Rect2()
		_base[s] = amb.size()
		for i in s.mod.ambientes.size():
			var a: Array = s.mod.ambientes[i]
			var p: Vector3 = s.xf * Vector3(a[0], a[4], a[1])
			var q: Vector3 = s.xf * Vector3(a[2], a[4] + a[5], a[3])
			amb.append([s, i, Rect2(minf(p.x, q.x), minf(p.z, q.z), absf(q.x - p.x), absf(q.z - p.z)), p.y, q.y])
			_de.append([])
			todo = amb[-1][2] if i == 0 else todo.merge(amb[-1][2])
		_caja.append([todo.grow(0.7), _base[s], amb.size()])
		for c in s.mod.d.choques:                      # sólo tapan las paredes enteras: de su piso a más de 2,2 m y que no sean de vidrio
			if str(c[9]) == "glass" or float(c[4]) < 1.8 or int(c[7]) == 1:
				continue
			var g := fposmod(float(c[6]), 180.0)
			if absf(g - 90.0) > 1.0 and minf(g, 180.0 - g) > 1.0:
				continue                                # en diagonal: no tapa
			var m: Vector3 = s.xf * Vector3(float(c[0]), float(c[2]), float(c[1]))
			var t := Vector2(float(c[5]), float(c[3])) if absf(g - 90.0) < 1.0 else Vector2(float(c[3]), float(c[5]))
			muros[s].append([Rect2(m.x - t.x * 0.5, m.z - t.y * 0.5, t.x, t.y), m.y, m.y + float(c[4])])
		for r in s.vivas:
			r.lados = []
			hojas[s].append([r.p, str(r.ori) == "h", float(r.w) * 0.5, float(r.alto), r])
	var aire := []                                     # las dobles alturas: un ambiente de aire sobre el de abajo, a la altura de los balcones
	for s in insts:
		for v in s.mod.d.get("vacios", []):
			var u: int = _base[s] + int(v[0])
			var p: Vector3 = s.xf * Vector3(v[1], 0, v[2])
			var q: Vector3 = s.xf * Vector3(v[3], 0, v[4])
			amb.append([s, -1, Rect2(minf(p.x, q.x), minf(p.z, q.z), absf(q.x - p.x), absf(q.z - p.z)), amb[u][4], amb[u][4] + 3.6])
			_de.append([])
			aire.append([u, amb.size() - 1])
			_caja.append([(amb[-1][2] as Rect2).grow(0.7), amb.size() - 1, amb.size()])      # en la escalera del hueco los ojos están ahí, no en el balcón que quedó atrás
	for i in amb.size():
		var a: Rect2 = (amb[i][2] as Rect2).grow(0.36)
		var a2: Rect2 = (amb[i][2] as Rect2).grow(JUNTA + 0.01)
		for j in range(i + 1, amb.size()):
			if (a if amb[i][0] == amb[j][0] else a2).intersects(amb[j][2]) and amb[i][3] < amb[j][4] - 0.3 and amb[j][3] < amb[i][4] - 0.3:      # se tocan y comparten altura
				var si = amb[i][0]
				var sj = amb[j][0]
				_borde(i, j, muros[si] if si == sj else muros[si] + muros[sj], hojas[si] if si == sj else hojas[si] + hojas[sj])
	for o in aire:                                     # y se baja (o se sube) por el hueco de la losa
		var r: Rect2 = amb[o[1]][2]
		var y: float = amb[o[1]][3]
		_hueco(o[1], o[0], [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)], null, Vector3.DOWN, false)
	for s in insts:                                    # una escalera adentro del sector (el COMANDO del subte): por su hueco se ven las dos plantas
		for r in s.mod.rampas:
			var p: Vector3 = s.xf * Vector3(r[0] - 0.2, 0, r[1] - 0.2)
			var q: Vector3 = s.xf * Vector3(r[2] + 0.2, 0, r[3] + 0.2)
			var e := Rect2(minf(p.x, q.x), minf(p.z, q.z), absf(q.x - p.x), absf(q.z - p.z))
			for i in range(_base[s], _base[s] + s.mod.ambientes.size()):
				for j in range(_base[s], _base[s] + s.mod.ambientes.size()):
					var c := (amb[i][2] as Rect2).intersection(amb[j][2]).intersection(e)
					if amb[j][3] >= amb[i][4] and amb[j][3] < amb[i][4] + 0.6 and c.size.x > 0.5 and c.size.y > 0.5:
						var y: float = (amb[j][3] + amb[i][4]) * 0.5
						_hueco(j, i, [Vector3(c.position.x, y, c.position.y), Vector3(c.end.x, y, c.position.y), Vector3(c.end.x, y, c.end.y), Vector3(c.position.x, y, c.end.y)], null, Vector3.DOWN, false)
	for s in insts:                                    # espacios sin ambiente propio por los que igual se ve de un lado al otro (la vía entre dos andenes)
		for v in s.mod.d.get("vista", []):
			var p: Vector3 = s.xf * Vector3(v[0], v[4], v[1])
			var q: Vector3 = s.xf * Vector3(v[2], v[5], v[3])
			var u := amb.size()
			amb.append([s, -1, Rect2(minf(p.x, q.x), minf(p.z, q.z), absf(q.x - p.x), absf(q.z - p.z)), p.y, q.y])
			_caja.append([(amb[-1][2] as Rect2).grow(0.7), u, u + 1])
			_de.append([])
			for i in u:
				if (amb[i][2] as Rect2).grow(0.36).intersects(amb[u][2]) and amb[i][3] < q.y - 0.3 and p.y < amb[i][4] - 0.3:
					var o = amb[i][0]
					_borde(i, u, muros[s] if o == s else muros[o] + muros[s], hojas[s] if o == s else hojas[o] + hojas[s])
	var n := amb.size()                                # después de los ambientes, un lugar por marco
	for h in huecos:
		if h.r == null or not h.tunel:
			continue
		h.marco = n
		for i: int in [h.a, h.b]:
			var s = amb[i][0]
			var p: Vector3 = (s.xf as Transform3D).affine_inverse() * (h.r.p as Vector3)
			for zid in s.mod.zonas:
				for f in s.mod.zonas[zid].cab.get("fuera", []):
					if absf(f[0] - p.x) < 1.6 and absf(f[2] - p.z) < 1.6 and f[1] > p.y - 0.4 and f[1] < p.y + 3.1:
						((_marcos.get_or_add(s, {}) as Dictionary).get_or_add(zid, []) as Array).append(n)
						break
		n += 1
	ve.resize(n)
	_vr.resize(amb.size())
	_vn.resize(amb.size())
	_vt.resize(amb.size())
	_mr.resize(huecos.size())
	_mt.resize(huecos.size())
	_aplanar()

## Los huecos entre dos ambientes que se tocan: el borde común, menos las paredes; cada puerta, aparte.
func _borde(i: int, j: int, muros: Array, hojas: Array) -> void:
	var a: Rect2 = amb[i][2]
	var b: Rect2 = amb[j][2]
	var c := a.intersection(b)
	if c.size.x > 0.3 and c.size.y > 0.3:              # uno adentro del otro: el mismo espacio
		_hueco(i, j, [], null, Vector3.ZERO, false)
		return
	for x: bool in [true, false]:                      # x: se tocan por una línea a lo largo de z
		var a0 := a.position.x if x else a.position.y
		var a1 := a.end.x if x else a.end.y
		var b0 := b.position.x if x else b.position.y
		var b1 := b.end.x if x else b.end.y
		var u0 := maxf(a.position.y, b.position.y) if x else maxf(a.position.x, b.position.x)
		var u1 := minf(a.end.y, b.end.y) if x else minf(a.end.x, b.end.x)
		var k := NAN
		var s := 1.0
		var g := 0.0                                     # medio ancho del túnel entre dos sectores
		var tope := 0.35 if amb[i][0] == amb[j][0] else JUNTA
		if absf(a1 - b0) < tope:
			k = (a1 + b0) * 0.5
			g = absf(a1 - b0) * 0.5
		elif absf(b1 - a0) < tope:
			k = (b1 + a0) * 0.5
			g = absf(b1 - a0) * 0.5
			s = -1.0
		if u1 - u0 < 0.08 or is_nan(k):
			continue
		var libre: Array = [[u0, u1]]
		var alto: Array = [[u0, u1]]                     # lo mismo, sólo con las paredes que llegan arriba
		var bajos := []
		var y0: float = maxf(amb[i][3], amb[j][3])
		var y1: float = minf(amb[i][4], amb[j][4])
		for w: Array in muros:
			if w[1] > y0 + 0.1 or w[2] < y0 + 2.2:
				continue
			var m: Rect2 = w[0]
			if (m.position.x if x else m.position.y) < k + maxf(g, 0.12) and (m.end.x if x else m.end.y) > k - maxf(g, 0.12):
				var d := m.position.y if x else m.position.x
				var h := m.end.y if x else m.end.x
				libre = _sacar(libre, d, h)
				if y1 - w[2] > 1.5:                         # un vagón en un andén alto: tapa abajo, pero por arriba se ve
					bajos.append([maxf(d, u0), minf(h, u1), w[2]])
				else:
					alto = _sacar(alto, d, h)
		var n := Vector3(s, 0, 0) if x else Vector3(0, 0, s)
		for h in hojas:
			var u: float = h[0].z if x else h[0].x
			if h[1] == x or absf((h[0].x if x else h[0].z) - k) > maxf(g + 0.1, 0.35) or u < u0 - 0.1 or u > u1 + 0.1 or h[0].y < y0 - 0.6 or h[0].y > y0 + 1.0:
				continue
			h[4].lados.append_array([i, j])
			if str(h[4].hoja) in PASA:
				continue
			libre = _sacar(libre, u - h[2] - 0.03, u + h[2] + 0.03)
			_hueco(i, j, _esquinas(x, k, maxf(u - h[2], u0), minf(u + h[2], u1), y0, y0 + h[3]), h[4], n, false)
			huecos[-1].tunel = g >= 0.18
		for l in libre:
			if l[1] - l[0] > 0.06:
				_hueco(i, j, _esquinas(x, k, l[0], l[1], y0, y1), null, n, false)
		for w: Array in bajos:
			for l in alto:
				if minf(l[1], w[1]) - maxf(l[0], w[0]) > 0.06:
					_hueco(i, j, _esquinas(x, k, maxf(l[0], w[0]), minf(l[1], w[1]), w[2], y1), null, n, false)
		if g < 0.18:
			_hueco(i, j, _esquinas(x, k, u0, u1, y0, y1), null, n, true)      # la pared común: la cara que se ve de este lado puede estar en la pieza del otro

static func _esquinas(x: bool, k: float, d: float, h: float, y0: float, y1: float) -> Array:
	var q := []
	for e in [[d, y0], [h, y0], [h, y1], [d, y1]]:
		q.append(Vector3(k, e[1], e[0]) if x else Vector3(e[0], e[1], k))
	return q

static func _sacar(l: Array, d: float, h: float) -> Array:
	var r := []
	for q in l:
		if h <= q[0] or d >= q[1]:
			r.append(q)
			continue
		if d > q[0]:
			r.append([q[0], d])
		if h < q[1]:
			r.append([h, q[1]])
	return r

func _hueco(a: int, b: int, q: Array, r, n: Vector3, pared: bool) -> void:
	_de[a].append(huecos.size())
	_de[b].append(huecos.size())
	huecos.append({"a": a, "b": b, "q": q, "n": n, "r": r, "pared": pared, "tunel": false, "marco": -1})

static func abierta(r) -> bool:                       # `giro`: la hoja se está moviendo (lo pone la puerta mientras dura el movimiento)
	return r == null or r.abierta or r.rota or r.get("giro", false)

## ¿Cambió algo desde la última vez que se miró? Apuntando casi quieto la cuenta da siempre lo mismo: se la vuelve a hacer cuando la cámara se corrió 2 cm o giró un grado
## y medio (la ventana se mira un 6 % más ancha para cubrir justo eso), cambió el aumento o se movió una puerta.
const AIRE := 1.06
var _antes := Transform3D()
var _fov := 0.0
var _puertas := -1
func cambio(cam: Camera3D) -> bool:
	var n := 0
	for r in _regs:
		n = n * 31 + int(abierta(r))
	var t := cam.get_global_transform_interpolated()
	if n == _puertas and absf(cam.fov - _fov) < 0.2 and t.origin.distance_squared_to(_antes.origin) < 0.0004 and t.basis.z.dot(_antes.basis.z) > 0.99966 and t.basis.y.dot(_antes.basis.y) > 0.99966:
		return false
	_puertas = n
	_fov = cam.fov
	_antes = t
	return true

## Una vez por cuadro, con la cámara ya en su lugar. false = la cámara no está en ningún ambiente: dibujar todo, como siempre.
func mirar(cam: Camera3D, tam: Vector2) -> bool:
	var t := cam.get_global_transform_interpolated()   # la que de verdad usa el dibujo (el proyecto interpola la física)
	_ojo = t.origin
	_inv = t.affine_inverse()
	_ty = tan(deg_to_rad(cam.fov) * 0.5) * AIRE
	_tx = _ty * tam.x / maxf(tam.y, 1.0)
	ve.fill(0)
	_turno += 1
	_cupo = 900
	for h in _hr:
		_hc[h[0]] = ABRE if abierta(h[1]) else CIERRA
	return _donde(0.2) or _donde(0.65)                 # 20 cm de margen: parado en un vano, se está en los dos; en el túnel entre dos sectores, 65

func _donde(margen: float) -> bool:
	var hay := false
	for c in _caja:
		if (c[0] as Rect2).has_point(Vector2(_ojo.x, _ojo.z)):
			for i in range(c[1], c[2]):
				if (amb[i][2] as Rect2).grow(margen).has_point(Vector2(_ojo.x, _ojo.z)) and _ojo.y > amb[i][3] - 0.3 and _ojo.y < amb[i][4] + 0.5:
					hay = true
					_paso(i, Rect2(-1, -1, 2, 2), 0, -1)
	return hay

## La mirada llega desde otro bloque (por el hueco de una escalera): sigue desde el ambiente `a` de la instancia `s`. Después de mirar().
func desde(s, a: int) -> void:
	_paso(_base[s] + a, Rect2(-1, -1, 2, 2), 0, -1)

## ¿Se ve ese ambiente?
func ambiente(s, a: int) -> bool:
	return a >= 0 and ve[_base[s] + a] == 1
var _vr: Array[Rect2] = []                             ## por dónde ya se miró cada ambiente en este cuadro (el marco más grande) y a cuántos pasos: por ahí no se vuelve
var _vn := PackedInt32Array()
var _vt := PackedInt32Array()
var _turno := 0
var _regs := []                                        ## las puertas de este bloque
var _mr: Array[Rect2] = []                             ## hueco → dónde cae en la pantalla en este cuadro
var _mt := PackedInt32Array()
var _cupo := 0                                         ## tope de pasos por cuadro: en un lugar muy abierto, lo que falte se da por visto

## Los huecos en listas planas (0.99.22): en una partida de diez ésta era la cuenta más cara del juego, y la mitad se iba en buscar por nombre en cada hueco.
var _ha := PackedInt32Array()                          ## hueco → sus dos ambientes
var _hb := PackedInt32Array()
var _hm := PackedInt32Array()                          ## el lugar de su marco en `ve` (−1: no tiene)
var _hn := PackedVector3Array()                        ## normal de a hacia b, y cuánto vale sobre el plano del hueco
var _hd := PackedFloat32Array()
var _hq := PackedVector3Array()                        ## las cuatro esquinas, seguidas
var _hc := PackedByteArray()                           ## qué es: ABRE (se pasa) · CIERRA (una puerta cerrada) · PARED (no se pasa, sólo se ve su cara) · JUNTO (el mismo espacio)
var _hr: Array = []                                    ## [hueco, puerta]: los que se abren y se cierran
var _dv: Array[PackedInt32Array] = []                  ## ambiente → sus huecos
enum {ABRE, CIERRA, PARED, JUNTO}

func _aplanar() -> void:
	for k in huecos.size():
		var h: Dictionary = huecos[k]
		var junto: bool = h.q.is_empty()
		_ha.append(h.a)
		_hb.append(h.b)
		_hm.append(h.marco)
		_hn.append(h.n)
		_hd.append(0.0 if junto else (h.n as Vector3).dot(h.q[0]))
		_hc.append(JUNTO if junto else (PARED if h.pared else ABRE))
		for i in 4:
			_hq.append(Vector3.ZERO if junto else h.q[i])
		if h.r != null:
			_hr.append([k, h.r])
	for l in _de:
		_dv.append(PackedInt32Array(l))

func _paso(i: int, r: Rect2, n: int, vino: int) -> void:
	ve[i] = 1
	_cupo -= 1
	if _vt[i] != _turno or r.get_area() >= _vr[i].get_area():
		_vt[i] = _turno
		_vr[i] = r
		_vn[i] = n
	if n > 10:
		return
	if _cupo < 0:
		for k in _dv[i]:
			ve[_hb[k] if _ha[k] == i else _ha[k]] = 1
		return
	for k in _dv[i]:
		if k == vino:
			continue
		var c := _hc[k]
		if c == CIERRA:
			var mk := _hm[k]
			if mk >= 0 and ve[mk] == 0:                    # cerrada, pero alrededor se ve el marco, que es del otro sector
				if _mt[k] != _turno:
					_marco(k)
				var j := _mr[k].intersection(r)
				if j.size.x > 0.0005 and j.size.y > 0.0005:
					ve[mk] = 1
			continue
		var de_a := _ha[k] == i
		var otro := _hb[k] if de_a else _ha[k]
		if c == PARED and ve[otro] != 0:                 # la cara de esa pared ya está
			continue
		if c == JUNTO:
			if ve[otro] != 1:
				_paso(otro, r, n + 1, k)
			continue
		var s := _hd[k] - _hn[k].dot(_ojo)
		if (s if de_a else -s) < -0.25:                  # ya quedó atrás: la mirada no vuelve
			continue
		if _mt[k] != _turno:
			_marco(k)
		var m := _mr[k].intersection(r)
		if m.size.x <= 0.0005 or m.size.y <= 0.0005:
			continue
		if c == PARED:
			ve[otro] = 2
		elif _vt[otro] != _turno or _vn[otro] > n + 1 or not _vr[otro].encloses(m):
			_paso(otro, m, n + 1, k)

## El hueco en la pantalla (−1…1), una vez por cuadro. Lo que queda detrás de la cámara se corta en un plano a 2 cm.
func _marco(k: int) -> void:
	_mt[k] = _turno
	var d := Vector2(99, 99)
	var h := Vector2(-99, -99)
	var e := k * 4
	var a := _inv * _hq[e + 3]
	var va := a.z < -0.02
	for i in 4:
		var b := _inv * _hq[e + i]
		var vb := b.z < -0.02
		if va != vb:
			var c := a.lerp(b, (-0.02 - a.z) / (b.z - a.z))
			var p := Vector2(c.x / (-c.z * _tx), c.y / (-c.z * _ty))
			d = d.min(p)
			h = h.max(p)
		if vb:
			var p := Vector2(b.x / (-b.z * _tx), b.y / (-b.z * _ty))
			d = d.min(p)
			h = h.max(p)
		a = b
		va = vb
	_mr[k] = Rect2(d, h - d) if h.x >= d.x else Rect2(5, 5, 0, 0)

# ------------------------------------------------------------------------------------------------ preguntas

## Los ambientes que tiene una pieza horneada (el rojo de sus vértices). Una vez por pieza, al leer el módulo (en el mismo hilo).
static func ambientes_de(colores: PackedColorArray) -> PackedInt32Array:
	var hay := PackedByteArray()
	hay.resize(32)
	for c in colores:
		hay[int(c.r * 255.0 + 0.5) & 31] = 1
	var r := PackedInt32Array()
	for a in 32:
		if hay[a] == 1:
			r.append(a)
	return r

func pieza(s, zid: String, ambs: PackedInt32Array) -> bool:
	for a in ambs:
		if ve[_base[s] + a]:
			return true
	if _marcos.has(s):
		for i: int in _marcos[s].get(zid, []):
			if ve[i]:
				return true
	return false

func puerta(r: Dictionary) -> bool:                   # sin ambientes conocidos: se dibuja
	return r.get("lados", []).is_empty() or r.lados.any(func(a: int): return ve[a] == 1)

## ¿Se ve el lugar donde está p (una persona, algo tirado)? `aire`: cuánto puede asomar de su ambiente.
func punto(p: Vector3, aire := 0.6) -> bool:
	var adentro := false
	for i in amb.size():
		if p.y > amb[i][3] - 0.5 and p.y < amb[i][4] + 0.5 and (amb[i][2] as Rect2).grow(aire).has_point(Vector2(p.x, p.z)):
			if ve[i] == 1:
				return true
			adentro = true
	return not adentro
