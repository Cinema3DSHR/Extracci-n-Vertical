extends Node3D
## Vista PRERENDERIZADA de Alfa Full (técnica «opción A» de Operación Nexus): Blender/Cycles dibujó todo lo estático en mosaicos
## (assets/alfa_full/bake) y aquí sólo se pegan, como carteles opacos, en el plano z = 0 donde caminan los actores. Lo vivo (actores,
## cajas, puertas, ascensor, balas, efectos) lo dibuja Godot por encima con la cámara normal. Las colisiones no cambian.
## El render usó cámara ortográfica con cabeceo θ: pantalla v = y·cosθ − z·sinθ. Sobre z = 0, v = y·cosθ → cada mosaico se estira 1/cosθ.
## Sin class_name (se carga con preload): así un paquete de código puede traerlo sin tocar la APK.

const DIR := "res://assets/alfa_full/bake/"

static func available() -> bool:
	return ResourceLoader.exists(DIR + "manifiesto.json") and ResourceLoader.exists(DIR + "alfa_0_0.webp")

func build() -> bool:
	if not available():
		return false
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "manifiesto.json"))
	var rect: Array = m.rect
	var tile_m: float = m.tile_m
	var k := 1.0 / cos(deg_to_rad(float(m.pitch)))
	var mat_cache := {}
	for f in int(m.filas):
		for c in int(m.cols):
			var tex := load(DIR + "%s_%d_%d.webp" % [m.prefijo, c, f]) as Texture2D
			if tex == null:
				return false
			var x0: float = rect[0] + c * tile_m
			var v0: float = rect[1] + f * tile_m
			var mi := MeshInstance3D.new()
			mi.name = "Mosaico_%d_%d" % [c, f]
			mi.mesh = _quad(x0, x0 + tile_m, v0 * k, (v0 + tile_m) * k)
			mi.material_override = _mat(tex)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_meta("no_tech", true)
			add_child(mi)
	return true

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

## Opaco, sin luz ni escritura de profundidad, y se dibuja PRIMERO: todo lo vivo queda siempre por delante del fondo.
func _mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = -128
	m.disable_fog = true
	return m
