extends RefCounted
## Sangre del mapa C90 (vista cenital): sólo manchas PLANAS sobre el piso (nunca en paredes: desde arriba una pared es una línea y la mancha se veía lejos de ella).
## Anillo de manchas reutilizables (barato en el teléfono). Usa la misma textura de mancha que el resto del juego (Blood), sin tocar sus scripts.
const MAX := 140
static var _ring: Array = []
static var _i := 0
static var _mat: StandardMaterial3D

static func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = Blood._stain_tex()
		_mat.albedo_color = Color(0.5, 0.03, 0.03, 0.8)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.no_depth_test = false
		_mat.render_priority = -100
	return _mat

static func stain(parent: Node, pos: Vector3, size: float) -> void:
	var mi: MeshInstance3D
	if _ring.size() < MAX:
		mi = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.orientation = PlaneMesh.FACE_Y
		mi.mesh = q
		mi.material_override = _material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("no_tech", true)
		parent.add_child(mi)
		_ring.append(mi)
	else:
		mi = _ring[_i]
		if not is_instance_valid(mi):
			_ring.remove_at(_i)
			return
		_i = (_i + 1) % MAX
	mi.global_position = Vector3(pos.x, 0.02 + randf() * 0.004, pos.z)
	mi.rotation = Vector3(0, randf() * TAU, 0)
	mi.scale = Vector3(size, 1.0, size * randf_range(0.7, 1.3))
	mi.visible = true

## Salpicadura de un impacto en carne: hacia donde seguía la bala (salida) y un poco alrededor; `heavy` = herida grave.
static func splat(parent: Node, point: Vector3, dir: Vector3, damage: float) -> void:
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var n := 2 + int(clampf(damage / 18.0, 0.0, 4.0))
	for _k in n:
		var off := d.rotated(Vector3.UP, randf_range(-0.5, 0.5)) * randf_range(0.2, 1.4) + Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12))
		stain(parent, point + off, randf_range(0.12, 0.34))
	stain(parent, point, randf_range(0.22, 0.4))

static func clear() -> void:
	_ring.clear()
	_i = 0
