extends RefCounted
## Navegación de los mapas de combate: lee nav.json (lo escribe tools/mapas/validar.py: puntos que se pueden pisar, conexiones y coberturas) y
## da caminos para los bots con AStar3D. Los puntos ya respetan paredes, muebles y altura libre: un camino de acá se puede caminar.
## Sin class_name (paquete de código).

const CELDA := 1.5
var a := AStar3D.new()
var p := PackedVector3Array()
var cob := PackedInt32Array()                 ## 8 direcciones × 2 bits (dirección k = k·45° desde +x, horario visto de arriba): 1 baja, 2 alta
var _grilla := {}

func cargar(ruta: String, cierres := [], rect := []) -> bool:
	if not FileAccess.file_exists(ruta):
		return false
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	var fl: Array = d.p
	var n := fl.size() / 3
	p.resize(n)
	cob.resize(n)
	a.reserve_space(n)
	for i in n:
		var q := Vector3(float(fl[i * 3]), float(fl[i * 3 + 1]), float(fl[i * 3 + 2]))
		p[i] = q
		cob[i] = int(d.c[i])
		a.add_point(i, q)
		var k := _celda(q)
		if not _grilla.has(k):
			_grilla[k] = PackedInt32Array()
		_grilla[k].append(i)
	var e: Array = d.e
	for i in range(0, e.size(), 2):
		a.connect_points(int(e[i]), int(e[i + 1]))          # se guarda una vez: vale para los dos lados
	for c in cierres:                                  # persianas del tamaño chico: por ahí no se pasa
		var ww := float(c.w) * 0.5 + 0.35
		var v := str(c.ori) == "v"
		var pc := Vector3(float(c.c[0]), float(c.y), float(c.c[1]))
		for i in n:
			var o := p[i] - pc
			var de := o.x if v else o.z                       # de frente y de costado a la persiana
			var co := o.z if v else o.x
			if absf(o.y) > 1.2 or absf(de) > 2.6 or absf(co) > ww + 2.6:
				continue
			if absf(de) <= 0.75 and absf(co) <= ww:
				a.set_point_disabled(i, true)
				continue
			for j in a.get_point_connections(i):              # un paso largo (hasta 2,4 m) también puede cruzarla sin pisar cerca
				var o2 := p[j] - pc
				var de2 := o2.x if v else o2.z
				if de * de2 < 0.0 and absf(lerpf(co, o2.z if v else o2.x, de / (de - de2))) <= ww:
					a.disconnect_points(i, j)
	if rect.size() == 4:                               # fuera del tamaño elegido no se juega
		for i in n:
			if p[i].x < rect[0] or p[i].x > rect[2] or p[i].z < rect[1] or p[i].z > rect[3]:
				a.set_point_disabled(i, true)
	_una_sola_zona()
	return n > 0

## LO QUE QUEDA ENCERRADO NO SE USA (0.99.9). El rectángulo de un tamaño chico puede abarcar rincones que quedaron del otro lado de una persiana (las puntas del
## coronamiento de la represa, las bodegas del barco): ahí no se llega, y el que aparecía en uno quedaba afuera de la partida. Vale sólo el pedazo más grande que
## se puede recorrer caminando; el resto se apaga, así que nadie aparece, patrulla ni busca cobertura ahí.
var activos := PackedInt32Array()             ## los puntos donde se juega
func _una_sola_zona() -> void:
	var grupo := PackedInt32Array()
	grupo.resize(p.size())
	var mayor := 0
	var gana := 0
	var k := 0
	for s in p.size():
		if grupo[s] != 0 or a.is_point_disabled(s):
			continue
		k += 1
		grupo[s] = k
		var cola := PackedInt32Array([s])
		var i := 0
		while i < cola.size():
			for j in a.get_point_connections(cola[i]):
				if grupo[j] == 0 and not a.is_point_disabled(j):
					grupo[j] = k
					cola.append(j)
			i += 1
		if cola.size() > mayor:
			mayor = cola.size()
			gana = k
			activos = cola
	for s in p.size():
		if grupo[s] != gana and not a.is_point_disabled(s):
			a.set_point_disabled(s, true)

## Metros caminando desde un lugar hasta cada punto (1e6 = no se llega). Una pasada por la red, en orden de llegada: para elegir dónde se aparece y medir lados.
func distancias(desde: Vector3) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(p.size())
	d.fill(1e6)
	var i := cerca(desde)
	if i < 0:
		return d
	d[i] = 0.0
	var cola := PackedInt32Array([i])
	var k := 0
	while k < cola.size():
		var u := cola[k]
		k += 1
		for j in a.get_point_connections(u):
			var n := d[u] + p[u].distance_to(p[j])
			if n < d[j] - 0.05 and not a.is_point_disabled(j):
				d[j] = n
				cola.append(j)
	return d

static func _celda(q: Vector3) -> Vector3i:
	return Vector3i(floori(q.x / CELDA), roundi(q.y / 1.0), floori(q.z / CELDA))

## Punto pisable más cercano (−1 = ninguno a menos de unos 3 m).
## Punto i del grafo (mismo nombre que en systems/torre/torre_nav.gd, donde no hay una lista única).
func punto(i: int) -> Vector3:
	return p[i]

func cerca(q: Vector3) -> int:
	var c := _celda(q)
	var mejor := -1
	var md := 1e9
	for r in [1, 2]:
		for dy in [0, -1, 1]:
			for dx in range(-r, r + 1):
				for dz in range(-r, r + 1):
					for i in _grilla.get(c + Vector3i(dx, dy, dz), PackedInt32Array()):
						if a.is_point_disabled(i):
							continue
						var d := p[i].distance_squared_to(q) + absf(p[i].y - q.y) * 2.0
						if d < md:
							md = d
							mejor = i
		if mejor >= 0:
			return mejor
	return mejor

func camino(de: Vector3, hasta: Vector3) -> PackedVector3Array:
	var i := cerca(de)
	var j := cerca(hasta)
	if i < 0:
		i = a.get_closest_point(de)
	if j < 0:
		j = a.get_closest_point(hasta)
	if i < 0 or j < 0:
		return PackedVector3Array()
	return a.get_point_path(i, j, true)

## ¿Se puede ir derecho de un lado a otro pisando siempre puntos del mapa? (para no caminar en zigzag)
func recto(de: Vector3, hasta: Vector3) -> bool:
	if absf(de.y - hasta.y) > 0.3:
		return false
	var l := de.distance_to(hasta)
	var n := ceili(l / 0.45)
	for k in range(1, n):
		var q := de.lerp(hasta, float(k) / n)
		var ok := false
		var c := _celda(q)
		for dx in [0, -1, 1]:
			for dz in [0, -1, 1]:
				for i in _grilla.get(c + Vector3i(dx, 0, dz), PackedInt32Array()):
					if not a.is_point_disabled(i) and Vector2(p[i].x - q.x, p[i].z - q.z).length_squared() < 0.42 and absf(p[i].y - q.y) < 0.3:
						ok = true
						break
				if ok:
					break
			if ok:
				break
		if not ok:
			return false
	return true

## Cobertura del punto i mirando hacia `dir` (mundo): 0 nada · 1 baja (agachado) · 2 alta.
func cobertura(i: int, dir: Vector3) -> int:
	var k := posmod(roundi(atan2(dir.z, dir.x) / (PI * 0.25)), 8)
	return (cob[i] >> (k * 2)) & 3

## Mejor cobertura cerca de `q` contra algo que está en `amenaza`: [índice, tipo] o [−1, 0].
func buscar_cobertura(q: Vector3, amenaza: Vector3, radio := 7.0, ocupados := {}) -> Array:
	var c := _celda(q)
	var r := ceili(radio / CELDA)
	var mejor := -1
	var mt := 0
	var mv := 1e9
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			for i in _grilla.get(c + Vector3i(dx, 0, dz), PackedInt32Array()):
				if a.is_point_disabled(i) or ocupados.has(i):
					continue
				var d := p[i].distance_to(q)
				if d > radio:
					continue
				var t := cobertura(i, amenaza - p[i])
				if t == 0:
					continue
				var da := p[i].distance_to(amenaza)
				var v := d + (0.0 if t == 1 else 1.2) + (6.0 if da < 5.0 else 0.0)        # la baja deja asomarse a tirar
				if v < mv:
					mv = v
					mejor = i
					mt = t
	return [mejor, mt]

func azar_cerca(q: Vector3, radio: float) -> Vector3:
	for _i in 12:
		var g := randf() * TAU
		var i := cerca(q + Vector3(cos(g), 0, sin(g)) * radio * sqrt(randf()))
		if i >= 0 and absf(p[i].y - q.y) < 1.0:
			return p[i]
	var j := cerca(q)
	return p[j] if j >= 0 else q
