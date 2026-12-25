extends Node3D
## BASE de los mapas PRERENDERIZADOS (hoy sólo el laboratorio LAB-02: systems/map/laboratorio_map.gd la hereda). Lo que se VE lo hornea Blender;
## aquí sólo hay colisiones, borde negro y lo vivo. Regla del dueño: nada de luces, sombras, sombreado ni niebla del motor en un mapa prerenderizado.
## (El nombre c90_map es histórico: el mapa C90 y la Hacienda se borraron el 22/12/2026; esta base quedó porque el laboratorio la usa.)
## Sin class_name (se carga con preload): así un paquete de código puede traerlo sin tocar la APK.

const Opt := preload("res://systems/map/c90_options.gd")
const KEEP_EXTRA := 5.0          ## histéresis al soltar lo cargado (las subclases la usan con su radio)
const WORLD_LAYER := 1

var d: Dictionary                ## descripción del mapa (data_path): colisiones, NPC, inicio
var rect := Rect2(-4, -3, 28, 20)
var start := Vector3.ZERO
var npcs: Array = []
var _mat_proto: StandardMaterial3D
var _t := 0.0
var _focus := Vector3.ZERO
var _first := true
var has_bake := false
var baked := false               ## true = mapa horneado (cámara inclinable)
var radius := 15.0
var solids := 0
var luz_ok := false              ## (sin red de luz en el laboratorio)
var doors: Array = []            ## puertas vivas (ninguna en el laboratorio)
var data_path := ""              ## lo fija cada mapa en _init
var pref := ""                   ## prefijo de los archivos horneados
var estilo := ""

## Con `por_partes` el mapa se arma repartido en varios cuadros (la barra de carga se sigue moviendo y el teléfono no parece colgado); sin eso, de una (pruebas).
var por_partes := false
var _corte_t := 0

func respiro() -> void:
	if por_partes and Time.get_ticks_msec() - _corte_t > 12:
		await get_tree().process_frame
		_corte_t = Time.get_ticks_msec()

## Cada mapa arma colisiones, horneado y lo vivo.
func build() -> void:
	push_error("c90_map: build() lo implementa cada mapa (laboratorio_map.gd)")

func set_focus(p: Vector3) -> void:
	_focus = p

func loaded_count() -> int:
	return 0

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

func _shape(parent: Node, box: BoxShape3D, xf: Transform3D, size: Vector3) -> void:
	box.size = size
	var n := CollisionShape3D.new()
	n.shape = box
	n.transform = xf
	parent.add_child(n)
	solids += 1

static func _dist_to_rect(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dy := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return sqrt(dx * dx + dy * dy)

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
