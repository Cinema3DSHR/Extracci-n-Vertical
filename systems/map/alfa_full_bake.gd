extends Node3D
## Vista PRERENDERIZADA de Alfa Full (técnica «opción A» de Operación Nexus): Blender/Cycles dibujó TODO lo estático (luces, sombras,
## materiales) en una imagen del mapa partida en cuadrantes (assets/alfa_full/bake). Aquí sólo se pega esa imagen, como cartel plano opaco
## en z = 0 donde caminan los actores. No hay luces, sombras ni mallas del edificio: sólo colisiones y lo vivo (actores, cajas, puertas).
## CARGA POR CUADRANTES: sólo existen los mosaicos que tocan un rectángulo alrededor de la cámara; los demás se cargan en un hilo cuando
## el personaje se acerca y se liberan cuando se alejan. La memoria de imagen no crece con el tamaño del mapa.
## El render usó cámara ortográfica con cabeceo θ: pantalla v = y·cosθ − z·sinθ. Sobre z = 0, v = y·cosθ → cada mosaico se estira 1/cosθ.
## Sin class_name (se carga con preload): así un paquete de código puede traerlo sin tocar la APK.

const Opt := preload("res://systems/map/bake_options.gd")
const DIR := "res://assets/alfa_full/bake/"
const LOAD_X := 15.0          ## m a cada lado de la cámara en que se piden los mosaicos
const LOAD_V := 9.0
const KEEP_X := 23.0          ## más allá de esto (histéresis) se liberan
const KEEP_V := 14.0

var _m: Dictionary
var _k := 1.0
var _tiles := {}              ## "c_f" → MeshInstance3D (cargado y visible)
var _pending := {}            ## "c_f" → ruta pedida al hilo de carga
var _mat_proto: StandardMaterial3D
var _t := 0.0
var _first := true
var _last_c := Vector2.ZERO
var _applied := -1                ## estado de «sin luces del motor» ya aplicado (-1 = ninguno)
var _shade0 := 1.0
var _flash_zero := false

static func available() -> bool:
	return ResourceLoader.exists(DIR + "manifiesto.json") and ResourceLoader.exists(DIR + "alfa_0_0.webp")

func build() -> bool:
	if not available():
		return false
	_m = JSON.parse_string(FileAccess.get_file_as_string(DIR + "manifiesto.json"))
	_k = 1.0 / cos(deg_to_rad(float(_m.pitch)))
	_mat_proto = _material()
	Opt.load_opts()
	_shade0 = TechView.shade
	process_priority = 1000                          # después del resto: puede apagar el destello global de Fx cada cuadro
	get_tree().node_added.connect(_on_node_added)
	_apply_clean()
	return true

func _exit_tree() -> void:
	if _applied == 1:
		TechView.set_param("shade", _shade0)         # los otros mapas conservan su sombreado

## «Sin luces del motor»: personajes y objetos sin sombreado de 4 tonos (el mapa ya tiene su luz), ninguna luz real activa,
## sin sombra circular bajo los pies y sin destello global de disparos/explosiones. Se puede apagar en Configuración.
func _apply_clean() -> void:
	var on := 1 if Opt.clean else 0
	if on == _applied:
		return
	_applied = on
	_flash_zero = on == 1
	TechView.set_param("shade", 0.0 if on == 1 else _shade0)
	if on == 1:
		Settings.shadows = 0
		Settings.lights = 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		_mute_light(l as Light3D, on == 1)

func _mute_light(l: Light3D, mute: bool) -> void:
	if mute:
		if not l.has_meta("cull0"):
			l.set_meta("cull0", l.light_cull_mask)
		l.light_cull_mask = 0
		l.shadow_enabled = false
	elif l.has_meta("cull0"):
		l.light_cull_mask = int(l.get_meta("cull0"))

func _on_node_added(n: Node) -> void:
	if _applied == 1 and n is Light3D:
		_mute_light(n as Light3D, true)

func loaded_count() -> int:
	return _tiles.size()

func _process(d: float) -> void:
	_t += d
	_poll()
	if _flash_zero:
		RenderingServer.global_shader_parameter_set("flash_c", Vector4(0, 0, 0, 1))
	if _t >= 0.2:
		_apply_clean()
	if _t < 0.1 and not _first:
		return
	_t = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam:
		var c := Vector2(cam.global_position.x, cam.global_position.y * cos(deg_to_rad(float(_m.pitch))))
		# salto grande de cámara (ascensor, reaparición): se espera a los mosaicos para no mostrar el fondo vacío
		_update(c, _first or c.distance_to(_last_c) > 8.0)
		_last_c = c
		_first = false

## Pide los mosaicos del rectángulo de carga, libera los lejanos. `sync` = esperar a los del centro (primer cuadro).
func _update(c: Vector2, sync: bool) -> void:
	var rect: Array = _m.rect
	var tm: float = _m.tile_m
	var c0 := clampi(int(floor((c.x - LOAD_X - rect[0]) / tm)), 0, int(_m.cols) - 1)
	var c1 := clampi(int(floor((c.x + LOAD_X - rect[0]) / tm)), 0, int(_m.cols) - 1)
	var f0 := clampi(int(floor((c.y - LOAD_V - rect[1]) / tm)), 0, int(_m.filas) - 1)
	var f1 := clampi(int(floor((c.y + LOAD_V - rect[1]) / tm)), 0, int(_m.filas) - 1)
	for f in range(f0, f1 + 1):
		for col in range(c0, c1 + 1):
			var key := "%d_%d" % [col, f]
			if _tiles.has(key) or _pending.has(key):
				continue
			var path := DIR + "%s_%d_%d.webp" % [_m.prefijo, col, f]
			if ResourceLoader.load_threaded_request(path) == OK:
				_pending[key] = path
	# liberar lo lejano
	for key in _tiles.keys():
		var p := str(key).split("_")
		var tx: float = rect[0] + (int(p[0]) + 0.5) * tm
		var tv: float = rect[1] + (int(p[1]) + 0.5) * tm
		if absf(tx - c.x) > KEEP_X + tm * 0.5 or absf(tv - c.y) > KEEP_V + tm * 0.5:
			(_tiles[key] as Node).queue_free()
			_tiles.erase(key)
	if sync:
		for key in _pending.keys():
			_finish(key, true)

func _poll() -> void:
	for key in _pending.keys():
		_finish(key, false)

func _finish(key: String, wait: bool) -> void:
	var path: String = _pending[key]
	if not wait and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_FAILED:
			_pending.erase(key)
		return
	var tex := ResourceLoader.load_threaded_get(path) as Texture2D
	_pending.erase(key)
	if tex == null:
		return
	var p := key.split("_")
	var col := int(p[0])
	var f := int(p[1])
	var tm: float = _m.tile_m
	var x0: float = _m.rect[0] + col * tm
	var v0: float = _m.rect[1] + f * tm
	var mi := MeshInstance3D.new()
	mi.name = "Mosaico_" + key
	mi.mesh = _quad(x0, x0 + tm, v0 * _k, (v0 + tm) * _k)
	var mat := _mat_proto.duplicate() as StandardMaterial3D
	mat.albedo_texture = tex
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_tech", true)
	add_child(mi)
	_tiles[key] = mi

func _quad(x0: float, x1: float, y0: float, y1: float) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(x0, y0, 0), Vector3(x1, y0, 0), Vector3(x1, y1, 0), Vector3(x0, y1, 0)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.custom_aabb = AABB(Vector3(x0, y0, -0.5), Vector3(x1 - x0, y1 - y0, 1.0))
	return mesh

## Opaco, sin luz ni escritura de profundidad, una sola lectura de textura por píxel (sin anisotrópico) y se dibuja PRIMERO.
func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = -128
	m.disable_fog = true
	m.disable_receive_shadows = true
	return m
