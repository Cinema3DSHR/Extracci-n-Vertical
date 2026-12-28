extends RefCounted
## Sangre del laboratorio: manchas planas en el PISO y en las PAREDES. Regla: una mancha sólo se dibuja si entra ENTERA sobre una superficie
## real (nunca flotando en el aire, asomando en el vano de una puerta, sobre un mueble o a través de una pared). Si no entra, se achica; si
## tampoco, no se dibuja. Las superficies salen de la descripción del mapa (pisos, muros), no de las cajas de colisión de los muebles.
## Cantidad fija: la más vieja deja su lugar.
const MAX := 140
const MAX_W := 60
const CELDA := 2.0
const MUROS := ["pared", "dintel", "marco_mina"]        ## únicos objetos que reciben sangre de pared
static var _ring: Array = []           ## dónde está cada mancha del piso
static var _i := 0
static var _wring: Array = []
static var _wi := 0
static var _mat: StandardMaterial3D
static var _pisos: Array = []          ## [x0, z0, x1, z1, y]
static var _rampas: Array = []         ## [x0, z0, x1, z1]
static var torre = null                ## edificio por módulos: las superficies las da cada piso (torre_map.gd)
static var _cajas := {}                ## celda → [ [cx, cz, hx, hz, y0, y1, cos, sin, es_muro] ]

## Lo llama c90_game después de armar el mapa.
static func set_mapa(d: Dictionary) -> void:
	_pisos = []
	_rampas = []
	_cajas = {}
	torre = null
	for p in d.get("pisos", []):
		_pisos.append([float(p.x), float(p.z), float(p.x) + float(p.w), float(p.z) + float(p.d), float(p.y)])
	for r in d.get("rampas", []):
		var a: Array = r.rect
		_rampas.append([float(a[0]), float(a[1]), float(a[2]), float(a[3])])
	for p in d.get("partes", []):
		var tag := str(p.get("tag", ""))
		if not bool(p.get("solid", false)) or tag in ["losa", "descanso", "techo_losa"]:
			continue
		var t: Array = p.t
		var c: Array = p.c
		var rot := deg_to_rad(float(p.get("rot", 0.0)))
		var hx := maxf(float(t[0]), 0.1) * 0.5
		var hz := hx if str(p.s) == "cyl" else maxf(float(t[2]), 0.1) * 0.5
		var caja := [float(c[0]), float(c[1]), hx, hz, float(p.y0), float(p.y0) + float(t[1]), cos(rot), sin(rot), tag in MUROS]
		var rad := Vector2(hx, hz).length()
		for gx in range(floori((caja[0] - rad) / CELDA), floori((caja[0] + rad) / CELDA) + 1):
			for gz in range(floori((caja[1] - rad) / CELDA), floori((caja[1] + rad) / CELDA) + 1):
				var k := Vector2i(gx, gz)
				if not _cajas.has(k):
					_cajas[k] = []
				_cajas[k].append(caja)

## ¿El punto está dentro de un sólido? solo_muros: sólo cuenta paredes.
static func _dentro(p: Vector3, solo_muros := false) -> bool:
	var l: Array
	if torre != null:
		var q: Array = torre.local(p)
		p = q[1]
		l = q[0].mod.cajas(p) if q[0] != null else []
	else:
		l = _cajas.get(Vector2i(floori(p.x / CELDA), floori(p.z / CELDA)), [])
	for b in l:
		if (solo_muros and not b[8]) or p.y < b[4] or p.y > b[5]:
			continue
		var dx: float = p.x - b[0]
		var dz: float = p.z - b[1]
		# (rotación del mapa: −rot alrededor de Y, igual que laboratorio_map._build_collisions)
		var lx: float = dx * b[6] + dz * b[7]
		var lz: float = -dx * b[7] + dz * b[6]
		if absf(lx) <= b[2] and absf(lz) <= b[3]:
			return true
	return false

## Saca un punto de radio `r` de adentro de paredes y muebles (lo usa el cuerpo muerto, c90_trapo): por arriba si apenas entró
## (queda apoyado sobre la mesada), si no por el costado más cercano.
static func empujar(p: Vector3, r: float) -> Vector3:
	if torre != null:
		var q: Array = torre.local(p)
		return torre.mundo(q[0], _empujar(q[1], r, q[0].mod.cajas(q[1]))) if q[0] != null else p
	return _empujar(p, r, _cajas.get(Vector2i(floori(p.x / CELDA), floori(p.z / CELDA)), []))

## Todo lo que puede tocar algo que ocupa de `a` a `b`, de una vez: [al sector, del sector, cajas en el sector]. [] = queda entre dos sectores: hay que preguntar punto por punto.
static func alrededor(a: Vector3, b: Vector3) -> Array:
	var x := Transform3D()
	var inv := x
	var mod = null
	if torre != null:
		var s = torre.inst_en(a)
		if s == null or torre.inst_en(b) != s or torre.inst_en(Vector3(a.x, b.y, b.z)) != s or torre.inst_en(Vector3(b.x, a.y, a.z)) != s:
			return []
		mod = s.mod
		x = s.xf
		inv = s.inv
	var p := inv * a
	var q := inv * b
	var lo := p.min(q) - Vector3(0.15, 0.15, 0.15)
	var hi := p.max(q) + Vector3(0.15, 0.15, 0.15)
	var res := []
	for gx in range(floori(lo.x / CELDA), floori(hi.x / CELDA) + 1):
		for gz in range(floori(lo.z / CELDA), floori(hi.z / CELDA) + 1):
			for c in (mod.cajas(Vector3((gx + 0.5) * CELDA, 0.0, (gz + 0.5) * CELDA)) if mod != null else _cajas.get(Vector2i(gx, gz), [])):
				var ax: float = c[2] * absf(c[6]) + c[3] * absf(c[7])
				var az: float = c[2] * absf(c[7]) + c[3] * absf(c[6])
				if c[5] < lo.y or c[4] > hi.y or c[0] + ax < lo.x or c[0] - ax > hi.x or c[1] + az < lo.z or c[1] - az > hi.z or c in res:
					continue
				res.append(c)
	return [x, inv, res]

static func _empujar(p: Vector3, r: float, lista: Array) -> Vector3:
	for b in lista:
		if p.y < b[4] - r or p.y > b[5] + r:
			continue
		var dx: float = p.x - b[0]
		var dz: float = p.z - b[1]
		var lx: float = dx * b[6] + dz * b[7]
		var lz: float = -dx * b[7] + dz * b[6]
		var ex: float = b[2] + r - absf(lx)
		var ez: float = b[3] + r - absf(lz)
		if ex <= 0.0 or ez <= 0.0:
			continue
		var arriba: float = b[5] + r - p.y
		if arriba < 0.22 and arriba < maxf(ex, ez):
			p.y = b[5] + r
			continue
		if ex < ez:
			lx += ex * (1.0 if lx >= 0.0 else -1.0)
		else:
			lz += ez * (1.0 if lz >= 0.0 else -1.0)
		p.x = b[0] + lx * b[6] - lz * b[7]
		p.z = b[1] + lx * b[7] + lz * b[6]
	return p

## Altura del piso que está debajo de `p` (el más alto que no quede por encima); NAN si no hay piso o es una escalera.
static func piso_bajo(p: Vector3) -> float:
	if torre != null:
		return torre.piso_bajo(p)
	for r in _rampas:
		if p.x >= r[0] and p.x <= r[2] and p.z >= r[1] and p.z <= r[3]:
			return NAN
	var best := NAN
	for f in _pisos:
		if p.x >= f[0] and p.x <= f[2] and p.z >= f[1] and p.z <= f[3] and f[4] <= p.y + 0.1 and (is_nan(best) or f[4] > best):
			best = f[4]
	return NAN if not is_nan(best) and p.y - best > 2.6 else best

## Mancha de piso de medio-lado `h` en (p.x, y, p.z): hay piso en las cuatro esquinas, a la misma altura, sin nada apoyado encima.
static func _cabe_piso(p: Vector3, y: float, h: float) -> bool:
	for off in [Vector2.ZERO, Vector2(h, h), Vector2(h, -h), Vector2(-h, h), Vector2(-h, -h)]:
		var q := Vector3(p.x + off.x, y + 0.05, p.z + off.y)
		var y2 := piso_bajo(q)
		if is_nan(y2) or absf(y2 - y) > 0.05 or _dentro(q):
			return false
	return true

## Mancha de pared de medio ancho `w` y medio alto `h`: detrás de cada esquina hay MURO y adelante está libre.
static func _cabe_pared(p: Vector3, n: Vector3, w: float, h: float) -> bool:
	var t := n.cross(Vector3.UP).normalized()
	for off in [Vector2.ZERO, Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var q: Vector3 = p + t * (off.x * w) + Vector3.UP * (off.y * h)
		if not _dentro(q - n * 0.03, true) or _dentro(q + n * 0.05):
			return false
	return true

## La mancha: una gota grande y catorce chicas alrededor, con el borde más oscuro.
static func _textura() -> Texture2D:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1807
	var blobs: Array = [[0.5, 0.5, 0.24]]
	for i in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.12, 0.44)
		blobs.append([0.5 + cos(a) * r, 0.5 + sin(a) * r, rng.randf_range(0.02, 0.09)])
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var a := 0.0
			for b in blobs:
				a = maxf(a, clampf(1.0 - Vector2(u - float(b[0]), v - float(b[1])).length() / float(b[2]), 0.0, 1.0))
			var edge := clampf(1.0 - absf(a - 0.25) * 6.0, 0.0, 1.0)
			a = clampf(a * 3.0, 0.0, 1.0)
			var c := Color(0.48, 0.02, 0.02).lerp(Color(0.22, 0.0, 0.0), edge * 0.7)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a * 0.92))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = _textura()
		_mat.albedo_color = Color(0.5, 0.03, 0.03, 0.8)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.no_depth_test = false
		_mat.render_priority = -100
	return _mat

## Todas las manchas del piso son UN dibujo, y las de las paredes otro (28/12/2026). Eran doscientas mallas sueltas transparentes: después de un rato a los tiros, cada una que
## quedaba en la pantalla era un dibujo más para el teléfono. El que las tiene cuelga de la partida y se va con ella.
class Capa extends MultiMeshInstance3D:
	func _process(dt: float) -> void:
		preload("res://systems/map/c90_blood.gd").tic(dt)
static func _capa(parent: Node, piso: bool) -> MultiMesh:
	var c = _piso if piso else _pared
	if c != null and is_instance_valid(c) and c.is_inside_tree():
		return c.multimesh
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	if piso:
		q.orientation = PlaneMesh.FACE_Y
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = MAX if piso else MAX_W
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1500, 4000))
	c = Capa.new()
	c.multimesh = mm
	c.material_override = _material()
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	c.top_level = true
	parent.add_child(c)
	c.global_transform = Transform3D.IDENTITY
	c.set_process(piso)
	if piso:
		_piso = c
		_crecen = []
		_ring = []
		_i = 0
	else:
		_pared = c
		_wring = []
		_wi = 0
	return mm
static var _piso
static var _pared

## Lo que salpicó un balazo cae en los cuadros que siguen, de a dos manchas: buscarles lugar a todas juntas costaba un milisegundo por tiro.
static var _cola := []
static var _crecen := []               ## charcos: [cuál es, su tamaño final, segundos que lleva]
static func tic(dt: float) -> void:
	for k in range(_crecen.size() - 1, -1, -1):
		var c: Array = _crecen[k]
		c[2] += dt
		var f := 1.0 - pow(1.0 - minf(c[2] / 4.0, 1.0), 2.0)
		_piso.multimesh.set_instance_transform(c[0], (c[1] as Transform3D).scaled_local(Vector3.ONE * lerpf(0.15, 1.0, f)))
		if c[2] >= 4.0:
			_crecen.remove_at(k)
	for _k in 2:
		if _cola.is_empty():
			return
		var q: Array = _cola.pop_front()
		if is_instance_valid(q[0]):
			if q.size() == 3:
				stain(q[0], q[1], q[2])
			else:
				wall(q[0], q[1], q[2], q[3])
static func _encolar(q: Array) -> void:
	_capa(q[0], true)                                  # (la del piso es la que despacha)
	if _cola.size() < 60:
		_cola.append(q)

## Mancha en el piso que está bajo `pos` (la altura de `pos` elige el nivel). Devuelve false si no entra en ningún tamaño.
static func stain(parent: Node, pos: Vector3, size: float) -> bool:
	var y := piso_bajo(pos)
	if is_nan(y):
		return false
	for k in [1.0, 0.65, 0.4]:
		var s: float = size * k
		if not _cabe_piso(pos, y, s * 0.5):
			continue
		var mm := _capa(parent, true)
		if _ring.size() < MAX:
			_ring.append(Transform3D())
			mm.visible_instance_count = _ring.size()
		for x in _crecen:                                  # (dio la vuelta: ése ya es otra mancha)
			if x[0] == _i:
				_crecen.erase(x)
				break
		_ring[_i] = Transform3D(Basis(Vector3.UP, randf() * TAU).scaled_local(Vector3(s, 1.0, s)), Vector3(pos.x, y + 0.012 + randf() * 0.004, pos.z))
		mm.set_instance_transform(_i, _ring[_i])
		_i = (_i + 1) % MAX
		return true
	return false

## Una gota que llegó a esa superficie.
static func mancha(parent: Node, pos: Vector3, normal: Vector3, size: float) -> void:
	if normal.y > 0.7:
		_encolar([parent, pos + Vector3.UP * 0.05, size])
	elif absf(normal.y) < 0.3:
		_encolar([parent, pos, normal, size])

## El charco debajo de un cuerpo: una mancha más de las del piso, que crece en cuatro segundos.
static func charco(parent: Node, pos: Vector3) -> void:
	var antes := _i
	if stain(parent, pos, 1.1):
		_crecen.append([antes, _ring[antes], 0.0])

## Salpicadura de un impacto en carne: en el piso, hacia donde seguía la bala; `damage` = cuánta.
static func splat(parent: Node, point: Vector3, dir: Vector3, damage: float) -> void:
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var n := 2 + int(clampf(damage / 18.0, 0.0, 3.0))
	for _k in n:
		var off := d.rotated(Vector3.UP, randf_range(-0.4, 0.4)) * randf_range(0.3, 1.3)
		_encolar([parent, point + off, randf_range(0.08, 0.22)])
	_encolar([parent, point + d * 0.2, randf_range(0.16, 0.28)])

static func wall(parent: Node, point: Vector3, normal: Vector3, size: float) -> bool:
	var n := Vector3(normal.x, 0.0, normal.z).normalized()
	var alto := size * randf_range(1.0, 1.7)
	for k in [1.0, 0.65, 0.4]:
		var w: float = size * k
		var h: float = alto * k
		if not _cabe_pared(point, n, w * 0.5, h * 0.5):
			continue
		var mm := _capa(parent, false)
		if _wring.size() < MAX_W:
			_wring.append(Transform3D())
			mm.visible_instance_count = _wring.size()
		var b := Basis.looking_at(-n, Vector3.UP).rotated(n, randf_range(-0.3, 0.3))
		_wring[_wi] = Transform3D(b.scaled_local(Vector3(w, h, 1.0)), point + n * 0.012)
		mm.set_instance_transform(_wi, _wring[_wi])
		_wi = (_wi + 1) % MAX_W
		return true
	return false

## Busca la PARED detrás de la herida (por donde sale la sangre) y la salpica.
static func wall_spray(parent: Node, space: PhysicsDirectSpaceState3D, point: Vector3, dir: Vector3, damage: float) -> void:
	var n := 1 + int(clampf(damage / 25.0, 0.0, 2.0))
	for _k in n:
		var d := (dir + Vector3(randf_range(-0.18, 0.18), randf_range(-0.12, 0.1), randf_range(-0.18, 0.18))).normalized()
		var q := PhysicsRayQueryParameters3D.create(point, point + d * 2.5, 1)
		var h := space.intersect_ray(q)
		if h.is_empty() or absf((h.normal as Vector3).y) > 0.3:
			continue
		_encolar([parent, h.position, h.normal, randf_range(0.14, 0.34)])

## (pantalla de carga) Una mancha de piso y una de pared a la vista, para que el teléfono las tenga listas.
static func calentar(parent: Node, p: Vector3) -> void:
	for piso in [true, false]:
		var mm := _capa(parent, piso)
		mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * 0.2), p))
		mm.visible_instance_count = 1

static func clear() -> void:
	_cola.clear()
	_crecen.clear()
	_ring.clear()
	_i = 0
	_wring.clear()
	_wi = 0
	for c in [_piso, _pared]:
		if c != null and is_instance_valid(c):
			c.multimesh.visible_instance_count = 0
