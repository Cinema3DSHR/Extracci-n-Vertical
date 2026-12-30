extends RefCounted
## Un MÓDULO de la torre Nightfall (assets/mapas/nightfall/<id>/, lo escriben tools/mapas/torre_juego.py y preparar.py): datos, piezas horneadas, choques y caminos. Se carga UNA vez y lo comparten todos los pisos
## que lo usan: un edificio de 30 pisos pesa en memoria lo mismo que los módulos que tiene cerca. Coordenadas propias (piso en y = 0, centro del
## edificio en 0,0); cada piso lo coloca con su altura y su giro (torre_map.gd). Sin class_name (paquete de código).

const RAIZ := "res://assets/mapas/nightfall/"
const PASOS := preload("res://systems/audio/c90_pasos.gd")
const IMP := preload("res://systems/audio/impactos.gd")
const MAX_AMB := 32

static var _todos := {}                 ## id → módulo ya leído

var id := ""
var d := {}
var fosas: Array = []                   ## [Rect2, y del fondo] (la pileta vacía)
var ambientes: Array = []               ## [x0, z0, x1, z1, y, alto, nombre, exterior]
var pisos: Array = []                   ## [x0, z0, x1, z1, y, superficie]
var rampas: Array = []
var zonas := {}                         ## zona → {n, malla, on, off, on_b, pedido}
var orden_z: Array = []
var choques: Array = []                 ## [capa, superficie, forma, transformación, letra del material]
var nav: Dictionary = {}                ## {a: AStar3D, p, c, l, celdas, q}
var frentes := {}                       ## mueble → desde dónde se lo revisa (botin.frente)
var _dir := ""
var _h := ""                            ## de dónde salen las piezas horneadas

static func de(mid: String):
	if not _todos.has(mid):
		var m = load("res://systems/torre/modulo.gd").new()
		m._leer(mid)
		_todos[mid] = m
	return _todos[mid]

static func soltar_todos() -> void:
	_todos.clear()

static func hay(mid: String) -> bool:
	return FileAccess.file_exists(RAIZ + mid + "/modulo.json")

func _leer(mid: String) -> void:
	id = mid
	_dir = RAIZ + mid + "/"
	_h = _dir + "h/"
	d = JSON.parse_string(FileAccess.get_file_as_string(_dir + "modulo.json"))
	for a in d.ambientes:
		var r: Array = a.rect
		ambientes.append([float(r[0]), float(r[1]), float(r[2]), float(r[3]), float(a.y), float(a.get("alto", 3.0)), str(a.n), bool(a.get("ext", false))])
	for f in d.pisos:
		pisos.append([float(f.x), float(f.z), float(f.x) + float(f.w), float(f.z) + float(f.d), float(f.y), PASOS.superficie_de(str(f.m))])
	for f in pisos:                                               # el fondo de una pileta: más abajo que lo que se le perdona a un escalón
		if f[4] < -0.6 and f[4] > -1.6:
			fosas.append([Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1]).grow(2.0), f[4]])
	for r in d.rampas:
		var q: Array = r.rect
		rampas.append([float(q[0]), float(q[1]), float(q[2]), float(q[3]), float(r.desde[0]), float(r.desde[1]), float(r.hasta[0]), float(r.hasta[1]), str(r.get("eje", "z")) == "x"])
	_leer_choques()
	_leer_nav()
	_leer_zonas()
	cajas(Vector3.ZERO)                                           # ahora, y no en el primer balazo

# ------------------------------------------------------------------------------------------------ choques

func _leer_choques() -> void:
	var letras: String = IMP.tabla(id)
	for p in d.choques:                                 # [x, z, y0, ancho, alto, fondo, giro, cilindro, sólo personas, superficie, muro]
		var h := float(p[4])
		var xf := Transform3D(Basis(Vector3.UP, -deg_to_rad(float(p[6]))), Vector3(float(p[0]), float(p[2]) + h * 0.5, float(p[1])))
		var forma: Shape3D
		if int(p[7]) == 1:
			forma = CylinderShape3D.new()
			forma.radius = float(p[3]) * 0.5
			forma.height = h
		else:
			forma = BoxShape3D.new()
			forma.size = Vector3(maxf(float(p[3]), 0.04), h, maxf(float(p[5]), 0.04))
		choques.append([2 if int(p[8]) == 1 else 1, str(p[9]), forma, xf, letras[choques.size()] if choques.size() < letras.length() else "-"])
	for f in d.pisos:
		var b := BoxShape3D.new()
		b.size = Vector3(float(f.w), 0.12, float(f.d))
		var s: String = {"metal": "metal", "wood": "wood", "dirt": "dirt", "grass": "dirt"}.get(PASOS.superficie_de(str(f.m)), "concrete")
		choques.append([16, s, b, Transform3D(Basis.IDENTITY, Vector3(float(f.x) + float(f.w) * 0.5, float(f.y) - 0.06, float(f.z) + float(f.d) * 0.5))])
	for r in rampas:
		var a := Vector2(r[4], r[5])
		var b2 := Vector2(r[6], r[7])
		var m := (a + b2) * 0.5
		var ang := atan2(b2.y - a.y, b2.x - a.x)
		var en_x: bool = r[8]
		var ancho: float = (r[3] - r[1]) if en_x else (r[2] - r[0])
		var medio: float = (r[1] + r[3]) * 0.5 if en_x else (r[0] + r[2]) * 0.5
		var b3 := BoxShape3D.new()
		b3.size = Vector3((b2 - a).length(), 0.1, ancho) if en_x else Vector3(ancho, 0.1, (b2 - a).length())
		var pos := (Vector3(m.x, m.y, medio) if en_x else Vector3(medio, m.y, m.x)) + Vector3.DOWN * 0.08
		choques.append([16, "concrete", b3, Transform3D(Basis(Vector3.BACK, ang) if en_x else Basis(Vector3.RIGHT, -ang), pos)])

## Un nodo con todos los choques del módulo (formas compartidas: colocarlo en otro piso casi no cuesta).
var _cajas_cam := []                      ## las formas ya hechas, compartidas entre los pisos que usan el mismo módulo
static var _cam = null                    ## módulo → cajas de lo que se ve y no tiene choque (sillas, plantas, montantes): sólo para la cámara (tests/camara_cajas.gd)
func cuerpos() -> Node3D:
	var n := Node3D.new()
	if _cam == null:
		_cam = JSON.parse_string(FileAccess.get_file_as_string("res://data/camara_cajas.json")) if FileAccess.file_exists("res://data/camara_cajas.json") else {}
	if _cam.has(id):
		var sc := StaticBody3D.new()
		sc.name = "SoloCamara"
		sc.collision_layer = 128
		sc.collision_mask = 0
		n.add_child(sc)
		if _cajas_cam.is_empty():
			for c in _cam[id]:
				var b := BoxShape3D.new()
				var a0 := Vector3(c[0], c[1], c[2]) * 0.01
				var a1 := Vector3(c[3], c[4], c[5]) * 0.01
				b.size = (a1 - a0).max(Vector3.ONE * 0.04)
				_cajas_cam.append([b, Transform3D(Basis.IDENTITY, (a0 + a1) * 0.5)])
		for c in _cajas_cam:
			var o := sc.create_shape_owner(sc)
			sc.shape_owner_set_transform(o, c[1])
			sc.shape_owner_add_shape(o, c[0])
	var por := {}
	for q in choques:
		var k := "%d_%s" % [q[0], q[1]]
		if not por.has(k):
			var sb := StaticBody3D.new()
			sb.name = "Col_" + k
			sb.collision_layer = q[0] | (128 if q[0] == 2 else 0)      # rejas, barandas y vidrios: frenan a la gente y (128) a la cámara
			sb.collision_mask = 0
			sb.set_meta("surface", q[1])
			if q[0] == 16:
				sb.set_meta("piso", true)
			n.add_child(sb)
			por[k] = sb
		var s: StaticBody3D = por[k]
		var o := s.create_shape_owner(s)
		s.shape_owner_set_transform(o, q[3])
		s.shape_owner_add_shape(o, q[2])
		if q.size() > 4:
			IMP.anota(s, q[4], 0)
	return n

## Cajas para la sangre y los cuerpos (mismo formato que c90_blood): celda de 2 m → [[cx, cz, hx, hz, y0, y1, cos, sin, es_muro]].
var _cajas := {}
func cajas(q: Vector3) -> Array:
	if _cajas.is_empty():
		for p in d.choques:
			var hx := maxf(float(p[3]), 0.1) * 0.5
			var hz := hx if int(p[7]) == 1 else maxf(float(p[5]), 0.1) * 0.5
			var r := deg_to_rad(float(p[6]))
			var c := [float(p[0]), float(p[1]), hx, hz, float(p[2]), float(p[2]) + float(p[4]), cos(r), sin(r), int(p[10]) == 1]
			var rad := Vector2(hx, hz).length()
			for gx in range(floori((c[0] - rad) / 2.0), floori((c[0] + rad) / 2.0) + 1):
				for gz in range(floori((c[1] - rad) / 2.0), floori((c[1] + rad) / 2.0) + 1):
					var k := Vector2i(gx, gz)
					if not _cajas.has(k):
						_cajas[k] = []
					_cajas[k].append(c)
	return _cajas.get(Vector2i(floori(q.x / 2.0), floori(q.z / 2.0)), [])

# ------------------------------------------------------------------------------------------------ caminos (en coordenadas del módulo)

const CELDA := 1.5

func _leer_nav() -> void:
	var f := _dir + "nav.json"
	if not FileAccess.file_exists(f):
		return
	var n: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f))
	var fl: Array = n.p
	var k := fl.size() / 3
	var a := AStar3D.new()
	a.reserve_space(maxi(k, 1))
	var pts := PackedVector3Array()
	pts.resize(k)
	var cel := {}
	for i in k:
		var q := Vector3(float(fl[i * 3]), float(fl[i * 3 + 1]), float(fl[i * 3 + 2]))
		pts[i] = q
		a.add_point(i, q)
		var c := celda(q)
		if not cel.has(c):
			cel[c] = PackedInt32Array()
		cel[c].append(i)
	var e: Array = n.e
	for i in range(0, e.size(), 2):
		a.connect_points(int(e[i]), int(e[i + 1]))
	nav = {"a": a, "p": pts, "c": PackedInt32Array(n.get("c", [])), "celdas": cel, "q": PackedInt32Array(n.get("q", []))}

static func celda(q: Vector3) -> Vector3i:
	return Vector3i(floori(q.x / CELDA), roundi(q.y), floori(q.z / CELDA))

## Punto pisable más cercano a q (coordenadas del módulo); −1 si no hay ninguno a menos de 3 m.
func cerca(q: Vector3) -> int:
	var c := celda(q)
	var pts: PackedVector3Array = nav.p
	var mejor := -1
	var md := 1e9
	for r in [1, 2]:
		for dy in [0, -1, 1]:
			for dx in range(-r, r + 1):
				for dz in range(-r, r + 1):
					for i in nav.celdas.get(c + Vector3i(dx, dy, dz), PackedInt32Array()):
						var dd := pts[i].distance_squared_to(q) + absf(pts[i].y - q.y) * 2.0
						if dd < md and not nav.a.is_point_disabled(i):      # tapado: hay un auto encima
							md = dd
							mejor = i
		if mejor >= 0:
			return mejor
	return mejor

# ------------------------------------------------------------------------------------------------ piezas horneadas

## Píxeles de la imagen de una zona: cuadrada, o con sus dos lados si se reacomodó (tools/mapas/reempaquetar.py).
static func _area(z: Dictionary) -> float:
	var l: Array = z.get("lados", [z.get("atlas", 1024), z.get("atlas", 1024)])
	return float(l[0]) * float(l[1])

func _leer_zonas() -> void:
	var f := _h + "indice.json"
	if not FileAccess.file_exists(f):
		return
	var idx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f))
	_tonos = idx.get("tonos", {})
	una_cara = idx.values().any(func(q): return q.has("una_cara"))
	for z in d.zonas:
		var zid := str(z.id)
		if not idx.has(zid):
			continue
		zonas[zid] = {"n": str(z.n), "cab": idx[zid], "rect": z.rect, "malla": null, "on": null, "off": null, "on_b": null, "off_b": null, "pedido": false, "ambs": PackedInt32Array(),
			"y": float(z.get("y", 0.0)), "mb": _area(idx[zid]) * 1.25 * 0.667 / 1.0e6}
		orden_z.append(zid)
	if zonas.is_empty():
		return
	var crudo := {}
	var mx := Mutex.new()
	var t := WorkerThreadPool.add_group_task(func(i: int):
		var r = _leer_bin(orden_z[i])
		var am_ = zonas[orden_z[i]].cab.get("amb")                  # calculado al preparar el módulo (tools/mapas/alcance.py)
		zonas[orden_z[i]].ambs = PackedInt32Array(am_) if am_ != null else (load("res://systems/torre/torre_visibles.gd").ambientes_de(r[2]) if r.size() > 2 else PackedInt32Array())
		mx.lock()
		crudo[orden_z[i]] = r
		mx.unlock(), orden_z.size())
	WorkerThreadPool.wait_for_group_task_completion(t)
	for zid in orden_z:
		var m = crudo[zid]
		var hj := int(zonas[zid].cab.get("hoja", 0)) * 3             # las últimas caras son la chapa que se levanta: van aparte (salida.gd)
		if hj > 0:
			var ah := []
			ah.resize(Mesh.ARRAY_MAX)
			for c in [[0, Mesh.ARRAY_VERTEX], [1, Mesh.ARRAY_TEX_UV], [2, Mesh.ARRAY_COLOR]]:
				if c[0] < m.size():
					var n: int = m[c[0]].size()
					ah[c[1]] = m[c[0]].slice(n - hj)
					m[c[0]] = m[c[0]].slice(0, n - hj)
			zonas[zid].hoja = ArrayMesh.new()
			zonas[zid].hoja.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ah)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m[0]
		arr[Mesh.ARRAY_TEX_UV] = m[1]
		if m.size() > 2:
			arr[Mesh.ARRAY_COLOR] = m[2]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		zonas[zid].malla = am
		zonas[zid].on_b = load(_h + zid + "_b.webp") as Texture2D
		var xb: String = _h + zid + "_xb.webp"
		zonas[zid].off_b = load(xb) as Texture2D if ResourceLoader.exists(xb) else zonas[zid].on_b

func _leer_bin(zid: String) -> Array:
	var cab: Dictionary = zonas[zid].cab
	var fa := FileAccess.open(_h + zid + ".bin", FileAccess.READ)
	var raw := fa.get_buffer(fa.get_length()).decompress(int(cab.bytes), FileAccess.COMPRESSION_GZIP)
	var out := []
	var o := 0
	for n in cab.cortes:
		out.append(bytes_to_var(raw.slice(o, o + int(n))))
		o += int(n)
	return out

func _rutas(zid: String) -> Array:
	var r := [_h + zid + ".webp"]
	if ResourceLoader.exists(_h + zid + "_x.webp"):
		r.append(_h + zid + "_x.webp")
	return r

## Pide en alta las zonas que falten (hasta `cupo`). Devuelve cuántas pidió.
func pedir(cupo: int) -> int:
	var n := 0
	for zid in orden_z:
		if n >= cupo:
			break
		n += int(pedir_zona(zid))
	return n

func pedir_zona(zid: String) -> bool:
	var z: Dictionary = zonas[zid]
	if z.on != null or z.pedido:
		return false
	for r in _rutas(zid):
		ResourceLoader.load_threaded_request(r)
	z.pedido = true
	return true

## m en planta desde q (coordenadas del módulo) hasta la zona; lo que está en otro piso cuenta más lejos.
func lejos_zona(zid: String, q: Vector3) -> float:
	var r: Array = zonas[zid].rect
	return Vector2(maxf(maxf(float(r[0]) - q.x, q.x - float(r[2])), 0.0), maxf(maxf(float(r[1]) - q.z, q.z - float(r[3])), 0.0)).length() + (8.0 if absf(float(zonas[zid].y) - q.y) > 2.6 else 0.0)

func leyendo() -> bool:
	return orden_z.any(func(zid): return zonas[zid].pedido)

## Recibe lo que ya se leyó. `esperar` = hasta que esté todo. Devuelve las zonas que quedaron listas.
func recibir(esperar := false) -> Array:
	var listas := []
	for zid in orden_z:
		var z: Dictionary = zonas[zid]
		if not z.pedido:
			continue
		var rs := _rutas(zid)
		var ok := true
		if not esperar:
			for r in rs:
				if ResourceLoader.load_threaded_get_status(r) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					ok = false
		if not ok:
			continue
		z.on = ResourceLoader.load_threaded_get(rs[0]) as Texture2D
		z.off = ResourceLoader.load_threaded_get(rs[1]) as Texture2D if rs.size() > 1 else null
		z.pedido = false
		listas.append(zid)
		if not esperar:
			break                                    # una por cuadro: subir a la placa también cuesta
	return listas

## Color de la luz de un ambiente [prendida, apagada], medido en lo horneado (preparar.py): tiñe personas, armas y puertas.
var _tonos := {}
var una_cara := false                    ## las caras miran todas para afuera (tools/mapas/liviano.py): se dibuja un solo lado
var _t_ya := {}
func tonos(a: int) -> Array:
	if not _t_ya.has(a):
		var q = _tonos.get(str(a))
		_t_ya[a] = [Color(q[0][0], q[0][1], q[0][2]), Color(q[1][0], q[1][1], q[1][2])] if q is Array else [Color.WHITE, Color(0.22, 0.25, 0.34)]
	return _t_ya[a]

func completo() -> bool:
	for zid in orden_z:
		if zonas[zid].on == null:
			return false
	return true

func soltar() -> void:
	for zid in orden_z:
		var z: Dictionary = zonas[zid]
		if not z.pedido:
			z.on = null
			z.off = null

## Ambiente donde está el punto q (coordenadas del módulo); −1 si ninguno.
func ambiente(q: Vector3) -> int:
	var mejor := -1
	var my := -1e9
	var baja := 0.6
	for f in fosas:
		if q.y < -0.6 and q.y > f[1] - 0.3 and (f[0] as Rect2).has_point(Vector2(q.x, q.z)):
			baja = 0.4 - f[1]
	for i in ambientes.size():
		var a: Array = ambientes[i]
		if q.x >= a[0] and q.x <= a[2] and q.z >= a[1] and q.z <= a[3] and a[4] <= q.y + baja and a[4] > my:
			my = a[4]
			mejor = i
	return mejor
