extends RefCounted
## Un MÓDULO de la torre Nightfall (assets/mapas/nf_<id>/): datos, piezas horneadas, choques y caminos. Se carga UNA vez y lo comparten todos los pisos
## que lo usan: un edificio de 30 pisos pesa en memoria lo mismo que los módulos que tiene cerca. Coordenadas propias (piso en y = 0, centro del
## edificio en 0,0); cada piso lo coloca con su altura y su giro (torre_map.gd). Sin class_name (paquete de código).

const RAIZ := "res://assets/mapas/nf_"
const PASOS := preload("res://systems/audio/c90_pasos.gd")
const MAX_AMB := 32

static var _todos := {}                 ## id → módulo ya leído

var id := ""
var d := {}
var ambientes: Array = []               ## [x0, z0, x1, z1, y, alto, nombre, exterior]
var pisos: Array = []                   ## [x0, z0, x1, z1, y, superficie]
var rampas: Array = []
var zonas := {}                         ## zona → {n, malla, on, off, on_b, pedido}
var orden_z: Array = []
var choques: Array = []                 ## [capa, superficie, forma, transformación]
var nav: Dictionary = {}                ## {a: AStar3D, p, c, l, celdas, q}
var _dir := ""

static func de(mid: String):
	if not _todos.has(mid):
		var m = load("res://systems/torre/modulo.gd").new()
		m._leer(mid)
		_todos[mid] = m
	return _todos[mid]

static func soltar_todos() -> void:
	_todos.clear()

static func hay(mid: String) -> bool:
	return FileAccess.file_exists(RAIZ + mid + "/mapa.json")

func _leer(mid: String) -> void:
	id = mid
	_dir = RAIZ + mid + "/"
	d = JSON.parse_string(FileAccess.get_file_as_string(_dir + "mapa.json"))
	for a in d.ambientes:
		var r: Array = a.rect
		ambientes.append([float(r[0]), float(r[1]), float(r[2]), float(r[3]), float(a.y), float(a.get("alto", 3.0)), str(a.n), bool(a.get("ext", false))])
	for f in d.pisos:
		pisos.append([float(f.x), float(f.z), float(f.x) + float(f.w), float(f.z) + float(f.d), float(f.y), PASOS.superficie_de(str(f.m))])
	for r in d.rampas:
		var q: Array = r.rect
		rampas.append([float(q[0]), float(q[1]), float(q[2]), float(q[3]), float(r.desde[0]), float(r.desde[1]), float(r.hasta[0]), float(r.hasta[1]), str(r.get("eje", "z")) == "x"])
	_leer_choques()
	_leer_nav()
	_leer_zonas()

# ------------------------------------------------------------------------------------------------ choques

static func _sup(p: Dictionary) -> String:
	var m := str(p.get("m", ""))
	var tag := str(p.get("tag", ""))
	if m.begins_with("vidrio") or m == "espejo":
		return "glass"
	if m.begins_with("chapa") or m.begins_with("acero") or m.begins_with("metal") or tag in ["auto", "rack", "caja_fuerte", "casillero", "heladera", "archivador", "baranda", "tambor", "cano"]:
		return "metal"
	if m.begins_with("madera") or m.begins_with("carton") or tag in ["mueble", "cama", "biombo", "cajon", "palet", "escritorio", "planta"]:
		return "wood"
	return "concrete"

func _leer_choques() -> void:
	for p in d.partes:
		if not bool(p.get("solid", false)) or str(p.s) == "seg":
			continue
		var t: Array = p.t
		var h := float(t[1])
		var c: Array = p.c
		var xf := Transform3D(Basis(Vector3.UP, -deg_to_rad(float(p.get("rot", 0.0)))), Vector3(float(c[0]), float(p.y0) + h * 0.5, float(c[1])))
		var forma: Shape3D
		if str(p.s) == "cyl" or str(p.get("col", "")) == "cyl":
			forma = CylinderShape3D.new()
			forma.radius = float(t[0]) * 0.5
			forma.height = h
		else:
			forma = BoxShape3D.new()
			forma.size = Vector3(maxf(float(t[0]), 0.04), h, maxf(float(t[2]), 0.04))
		choques.append([2 if bool(p.get("solo_jugador", false)) else 1, _sup(p), forma, xf])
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
func cuerpos() -> Node3D:
	var n := Node3D.new()
	var por := {}
	for q in choques:
		var k := "%d_%s" % [q[0], q[1]]
		if not por.has(k):
			var sb := StaticBody3D.new()
			sb.name = "Col_" + k
			sb.collision_layer = q[0]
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
	return n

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
						if dd < md:
							md = dd
							mejor = i
		if mejor >= 0:
			return mejor
	return mejor

# ------------------------------------------------------------------------------------------------ piezas horneadas

func _leer_zonas() -> void:
	var f := _dir + "h/indice.json"
	if not FileAccess.file_exists(f):
		return
	var idx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f))
	for z in d.zonas:
		var zid := str(z.id)
		if not idx.has(zid):
			continue
		zonas[zid] = {"n": str(z.n), "cab": idx[zid], "rect": z.rect, "malla": null, "on": null, "off": null, "on_b": null, "pedido": false}
		orden_z.append(zid)
	if zonas.is_empty():
		return
	var crudo := {}
	var mx := Mutex.new()
	var t := WorkerThreadPool.add_group_task(func(i: int):
		var r = _leer_bin(orden_z[i])
		mx.lock()
		crudo[orden_z[i]] = r
		mx.unlock(), orden_z.size())
	WorkerThreadPool.wait_for_group_task_completion(t)
	for zid in orden_z:
		var m = crudo[zid]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m[0]
		arr[Mesh.ARRAY_TEX_UV] = m[1]
		if m.size() > 2:
			arr[Mesh.ARRAY_COLOR] = m[2]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		zonas[zid].malla = am
		zonas[zid].on_b = load(_dir + "h/" + zid + "_b.webp") as Texture2D

func _leer_bin(zid: String) -> Array:
	var cab: Dictionary = zonas[zid].cab
	var fa := FileAccess.open(_dir + "h/" + zid + ".bin", FileAccess.READ)
	var raw := fa.get_buffer(fa.get_length()).decompress(int(cab.bytes), FileAccess.COMPRESSION_GZIP)
	var out := []
	var o := 0
	for n in cab.cortes:
		out.append(bytes_to_var(raw.slice(o, o + int(n))))
		o += int(n)
	return out

func _rutas(zid: String) -> Array:
	var r := [_dir + "h/" + zid + ".webp"]
	if ResourceLoader.exists(_dir + "h/" + zid + "_x.webp"):
		r.append(_dir + "h/" + zid + "_x.webp")
	return r

## Pide en alta las zonas que falten (hasta `cupo`). Devuelve cuántas pidió.
func pedir(cupo: int) -> int:
	var n := 0
	for zid in orden_z:
		if n >= cupo:
			break
		var z: Dictionary = zonas[zid]
		if z.on == null and not z.pedido:
			for r in _rutas(zid):
				ResourceLoader.load_threaded_request(r)
			z.pedido = true
			n += 1
	return n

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
	for i in ambientes.size():
		var a: Array = ambientes[i]
		if q.x >= a[0] and q.x <= a[2] and q.z >= a[1] and q.z <= a[3] and a[4] <= q.y + 0.6 and a[4] > my:
			my = a[4]
			mejor = i
	return mejor
