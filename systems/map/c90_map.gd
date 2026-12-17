extends Node3D
## MAPA C90 (casa CQB de práctica, cámara cenital 90°). Una sola descripción (data/maps/c90.json, la misma que usa Blender para el render):
## de ella salen las COLISIONES, los NPC de entrenamiento y el arranque del jugador. Lo que se VE es la imagen prerenderizada por Blender,
## partida en mosaicos de 4 m que se cargan en un CÍRCULO alrededor del operador (se liberan al alejarse).
## Regla del dueño: nada de luces, sombras, sombreado ni niebla del motor en un mapa prerenderizado. Aquí sólo hay imagen + colisiones + lo vivo.
## Sin class_name (se carga con preload): así un paquete de código puede traerlo sin tocar la APK.

const DATA := "res://data/maps/c90.json"
const DIR := "res://assets/c90/bake/"
const DIR_H := "res://assets/c90/horneado/"           ## versión HORNEADA: cajas con la luz de Cycles (la cámara se puede inclinar)
const DIR_R := "res://assets/c90/horneado_roja/"      ## la misma, en EMERGENCIA ROJA: sin hojas de puerta pintadas + luz.webp (red de luz)
const Opt := preload("res://systems/map/c90_options.gd")
const Luz := preload("res://systems/map/hacienda_luz.gd")
const Door := preload("res://systems/interaction/hacienda_door.gd")
const KEEP_EXTRA := 5.0          ## histéresis: se liberan los mosaicos a `radio + KEEP_EXTRA` del operador
const WORLD_LAYER := 1
## color plano por material (sólo para la VISTA DE PRUEBA cuando todavía no existen los mosaicos; nunca con el mapa prerenderizado)
const FLAT := {"patio": Color(0.62, 0.6, 0.56), "pared": Color(0.93, 0.92, 0.88), "pared_ext": Color(0.9, 0.86, 0.78), "madera_calida": Color(0.55, 0.4, 0.28),
	"madera_laminada": Color(0.72, 0.58, 0.42), "parquet": Color(0.68, 0.5, 0.32), "terrazo": Color(0.82, 0.78, 0.72), "baldosa": Color(0.78, 0.72, 0.64),
	"baldosa_gris": Color(0.7, 0.8, 0.88), "vidrio": Color(0.75, 0.88, 0.98), "puerta": Color(0.6, 0.45, 0.3)}

var d: Dictionary
var rect := Rect2(-4, -3, 28, 20)
var start := Vector3(10, 0, 16.2)
var npcs: Array = []
var _m: Dictionary
var _tiles := {}                 ## "c_f" → MeshInstance3D
var _pending := {}               ## "c_f" → ruta pedida al hilo de carga
var _mat_proto: StandardMaterial3D
var _t := 0.0
var _focus := Vector3.ZERO
var _first := true
var has_bake := false
var baked := false               ## true = mapa horneado en cajas (piso + caras de objetos), con cámara inclinable
var radius := 15.0
var solids := 0
var dir_h := DIR_H                ## carpeta del horneado en uso (de día o en emergencia roja)
var luz_ok := false              ## true = hay red de luz: los personajes y las puertas toman la luz del render (hacienda_luz.gd)
var doors: Array = []            ## puertas vivas (sólo en emergencia roja)
var data_path := DATA            ## descripción del mapa (la Hacienda usa otra: ver hacienda_map.gd)
var pref := "c90b_"              ## prefijo de los archivos horneados de cada región
var fixed_dir := ""              ## si no está vacío: ese horneado se usa siempre, con red de luz, puertas vivas y borde negro (Hacienda)
var estilo := ""

static func data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA))

func build() -> void:
	d = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	var r: Array = d.rect
	rect = Rect2(r[0], r[1], r[2], r[3])
	start = Vector3(float(d.inicio[0]), 0.0, float(d.inicio[1]))
	npcs = d.npc
	Opt.load_opts()
	if fixed_dir != "":
		dir_h = fixed_dir
		luz_ok = Luz.load_style(fixed_dir + "luz.webp", rect)
	elif Opt.ambiente == 1 and (FileAccess.file_exists(DIR_R + "manifiesto.json") or ResourceLoader.exists(DIR_R + "manifiesto.json")):
		dir_h = DIR_R
		luz_ok = Luz.load_style(DIR_R + "luz.webp", rect)
	_build_collisions()
	baked = FileAccess.file_exists(dir_h + "manifiesto.json") or ResourceLoader.exists(dir_h + "manifiesto.json")
	has_bake = baked or FileAccess.file_exists(DIR + "manifiesto.json") or ResourceLoader.exists(DIR + "manifiesto.json")
	if dir_h == DIR_R or fixed_dir != "":
		_build_doors()
		_build_border()
	if has_bake:
		_m = JSON.parse_string(FileAccess.get_file_as_string((dir_h if baked else DIR) + "manifiesto.json"))
		_mat_proto = _material()
		if baked:
			_mat_proto.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
			_mat_proto.render_priority = 0
	else:
		_build_debug_view()
	process_priority = 1000

func _build_collisions() -> void:
	var sb := StaticBody3D.new()
	sb.name = "Colisiones"
	sb.collision_layer = WORLD_LAYER
	sb.collision_mask = 0
	sb.set_meta("surface", "concrete")
	add_child(sb)
	# piso: una losa grande bajo el plano y = 0
	_shape(sb, BoxShape3D.new(), Transform3D(Basis.IDENTITY, Vector3(rect.get_center().x, -0.5, rect.get_center().y)), Vector3(rect.size.x + 8, 1.0, rect.size.y + 8))
	for p in d.partes:
		var is_door := str(p.get("tag", "")) == "puerta" and dir_h == DIR_H and fixed_dir == ""        # con puertas vivas la hoja es otra cosa (hacienda_door)
		if not bool(p.solid) and not is_door:             # las hojas de las puertas (abiertas) también frenan: no se atraviesan
			continue
		var t: Array = p.t
		var y0 := float(p.y0)
		var h := float(t[1])
		var c: Array = p.c
		var basis := Basis(Vector3.UP, -deg_to_rad(float(p.rot)))
		var origin := Vector3(float(c[0]), y0 + h * 0.5, float(c[1]))
		match str(p.s):
			"box":
				_shape(sb, BoxShape3D.new(), Transform3D(basis, origin), Vector3(maxf(float(t[0]), 0.1), h, maxf(float(t[2]), 0.1)))
			"cyl":
				var cs := CylinderShape3D.new()
				cs.radius = float(t[0]) * 0.5
				cs.height = h
				var n := CollisionShape3D.new()
				n.shape = cs
				n.transform = Transform3D(basis, origin)
				sb.add_child(n)
				solids += 1
			_:
				pass

## Fuera del mapa, negro (si no, al acercarse a un borde asoma el gris de fondo de c90_game).
func _build_border() -> void:
	var edge := MeshInstance3D.new()
	edge.name = "Borde"
	edge.mesh = _quad(rect.position.x - 40.0, rect.end.x + 40.0, rect.position.y - 40.0, rect.end.y + 40.0)
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.cull_mode = BaseMaterial3D.CULL_DISABLED
	em.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	em.render_priority = -128
	em.albedo_color = Color(0.01, 0.01, 0.012)
	edge.material_override = em
	edge.position.y = -0.02
	edge.set_meta("no_tech", true)
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(edge)
	move_child(edge, 0)

## Puertas vivas (emergencia roja): de puertas[] del JSON; hojas con inercia que leen la red de luz.
func _build_doors() -> void:
	for p in d.get("puertas", []):
		var c: Array = p.c
		var dr = Door.new()
		dr.name = "Puerta_%d" % doors.size()
		add_child(dr)
		dr.setup_from(p, Vector3(float(c[0]), 0.0, float(c[1])), float(p.ancho) - 0.04, float(p.rumbo))
		doors.append(dr)

func _shape(parent: Node, box: BoxShape3D, xf: Transform3D, size: Vector3) -> void:
	box.size = size
	var n := CollisionShape3D.new()
	n.shape = box
	n.transform = xf
	parent.add_child(n)
	solids += 1

## Vista de prueba SIN mosaicos: cajas de colores planos sin luz (sólo para depurar el trazado; con el mapa prerenderizado no se crea).
func _build_debug_view() -> void:
	var root := Node3D.new()
	root.name = "VistaPrueba"
	add_child(root)
	for f in d.pisos:
		_flat_box(root, Vector3(float(f.x) + float(f.w) * 0.5, -0.05, float(f.z) + float(f.d) * 0.5), Vector3(float(f.w), 0.1, float(f.d)), 0.0, str(f.m))
	for p in d.partes:
		if str(p.s) != "box":
			continue
		var t: Array = p.t
		var c: Array = p.c
		_flat_box(root, Vector3(float(c[0]), float(p.y0) + float(t[1]) * 0.5, float(c[1])), Vector3(float(t[0]), float(t[1]), float(t[2])), float(p.rot), str(p.m))

func _flat_box(parent: Node, pos: Vector3, size: Vector3, rot: float, mat_name: String) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = FLAT.get(mat_name, Color(0.55 + 0.05 * float(mat_name.hash() % 5), 0.5, 0.45))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_tech", true)
	mi.transform = Transform3D(Basis(Vector3.UP, -deg_to_rad(rot)), pos)
	parent.add_child(mi)

# ---------------------------------------------------------------------------------------------- mosaicos en círculo

func set_focus(p: Vector3) -> void:
	_focus = p

func loaded_count() -> int:
	return _tiles.size()

func _process(dt: float) -> void:
	if not has_bake:
		return
	_t += dt
	_poll()
	if _t < 0.1 and not _first:
		return
	_t = 0.0
	var jump := _first
	_update(Vector2(_focus.x, _focus.z), jump)
	_first = false

## Pide los mosaicos que tocan el círculo de radio `radius` alrededor del operador; libera los que quedaron fuera de `radius + KEEP_EXTRA`.
func _update(c: Vector2, sync: bool) -> void:
	var tm: float = _m.tile_m
	var cols: int = int(_m.cols)
	var filas: int = int(_m.filas)
	for f in filas:
		for col in cols:
			var key := "%d_%d" % [col, f]
			var tr := Rect2(float(_m.rect[0]) + col * tm, float(_m.rect[1]) + f * tm, tm, tm)
			var dist := _dist_to_rect(c, tr)
			if dist <= radius:
				if _tiles.has(key) or _pending.has(key):
					continue
				var paths: Array = []
				if baked:
					paths = [dir_h + pref + "%d_%d_piso.webp" % [col, f]]
					if ResourceLoader.exists(dir_h + pref + "%d_%d_obj.webp" % [col, f]):          # hay regiones sin objetos (patio vacío)
						paths.append(dir_h + pref + "%d_%d_obj.webp" % [col, f])
				else:
					paths = [DIR + "%s_%d_%d.webp" % [_m.prefijo, col, f]]
				var okp := true
				for pth in paths:
					if ResourceLoader.exists(pth):
						ResourceLoader.load_threaded_request(pth)
					else:
						okp = false
				if okp:
					_pending[key] = paths
			elif dist > radius + KEEP_EXTRA and _tiles.has(key):
				(_tiles[key] as Node).queue_free()
				_tiles.erase(key)
	if sync:
		for key in _pending.keys():
			_finish(key, true)

static func _dist_to_rect(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dy := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return sqrt(dx * dx + dy * dy)

func _poll() -> void:
	for key in _pending.keys():
		_finish(key, false)

func _finish(key: String, wait: bool) -> void:
	var paths: Array = _pending[key]
	if not wait:
		for pth in paths:
			var st := ResourceLoader.load_threaded_get_status(pth)
			if st == ResourceLoader.THREAD_LOAD_FAILED:
				_pending.erase(key)
				return
			if st != ResourceLoader.THREAD_LOAD_LOADED:
				return
	var texs: Array = []
	for pth in paths:
		texs.append(ResourceLoader.load_threaded_get(pth) as Texture2D)
	_pending.erase(key)
	for t in texs:
		if t == null:
			return
	var p := key.split("_")
	var tm: float = _m.tile_m
	var x0: float = float(_m.rect[0]) + int(p[0]) * tm
	var z0: float = float(_m.rect[1]) + int(p[1]) * tm
	if baked:
		_tiles[key] = _build_region(key, texs[0], texs[1] if texs.size() > 1 else null)
		return
	var mi := MeshInstance3D.new()
	mi.name = "Mosaico_" + key
	mi.mesh = _quad(x0, x0 + tm, z0, z0 + tm)
	var mat := _mat_proto.duplicate() as StandardMaterial3D
	mat.albedo_texture = texs[0]
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_tech", true)
	add_child(mi)
	_tiles[key] = mi

## Región horneada: dos mallas (piso y caras de objetos) con su UV de atlas, sin luces: toda la luz ya está pintada en la textura.
func _build_region(key: String, tex_floor: Texture2D, tex_obj: Texture2D) -> Node3D:
	var root := Node3D.new()
	root.name = "Region_" + key
	var d = JSON.parse_string(FileAccess.get_file_as_string(dir_h + pref + "%s.json" % key))
	for part in [["piso", tex_floor], ["obj", tex_obj]]:
		var m: Dictionary = d.get(part[0], {})
		var vf: Array = m.get("v", [])
		if vf.is_empty() or part[1] == null:
			continue
		var n: int = vf.size() / 3
		var pv := PackedVector3Array()
		var pu := PackedVector2Array()
		pv.resize(n)
		pu.resize(n)
		var uf: Array = m.uv
		for i in n:
			pv[i] = Vector3(vf[i * 3], vf[i * 3 + 1], vf[i * 3 + 2])
			pu[i] = Vector2(uf[i * 2], uf[i * 2 + 1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pv
		arr[Mesh.ARRAY_TEX_UV] = pu
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var mat := _mat_proto.duplicate() as StandardMaterial3D
		mat.albedo_texture = part[1]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("no_tech", true)
		root.add_child(mi)
	add_child(root)
	return root

## Cartel horizontal en y = 0 (la imagen de Blender vista desde arriba: arriba de la imagen = norte = −z).
func _quad(x0: float, x1: float, z0: float, z1: float) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.custom_aabb = AABB(Vector3(x0, -0.5, z0), Vector3(x1 - x0, 1.0, z1 - z0))
	return mesh

## Opaco, sin luz ni escritura de profundidad, una lectura de textura por píxel; se dibuja PRIMERO.
func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_repeat = false                  # sin «vuelta» de la textura: en el borde de cada mosaico no se mezcla con el lado opuesto (rayitas blancas entre mosaicos)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = -128
	m.disable_fog = true
	m.disable_receive_shadows = true
	return m
