extends Node3D
## Haces de luz «en el aire» del mapa C90 (cámara inclinada o cenital). Sin class_name (viaja en el paquete de código).
## No usa luces, sombras ni niebla del motor: cada haz es un abanico plano con degradé, dibujado sin iluminación y en suma de luz. Sus vértices salen de RAYOS de colisión
## contra paredes, hojas de puerta y personajes, así que el haz se corta donde algo se mete en el medio (sombra en el aire: queda la silueta) y sale por una puerta que se abre.
## Los datos viven en `haces[]` de data/maps/c90.json: {"t":"radial","c":[x,z],"radio":r,"color":[r,g,b],"a":0.2}  ó  {"t":"paralelo","c":[x,z],"dir":[x,z],"ancho":w,"largo":L,"abre":1.5,"color":[..],"a":0.25}
const MASK := 1 | 2                     ## paredes y hojas (capa 1) + personajes (capa 2)
const ALTURA := 0.9                      ## altura del plano del haz (en el aire, a la cintura)
const RAYOS_RADIAL := 96
const RAYOS_PARALELO := 18
const HZ := 20.0
var haces: Array = []
var focus_node: Node3D
var activo := true
var _mi: Array = []
var _mat: StandardMaterial3D
var _t := 0.0
var actores: Array = []                  ## personajes para afinar la silueta (rayos extra en sus bordes)

func setup(data: Array, focus: Node3D) -> void:
	haces = data
	focus_node = focus
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.vertex_color_use_as_albedo = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.render_priority = 5
	for h in haces:
		var mi := MeshInstance3D.new()
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("no_tech", true)
		mi.visible = false
		add_child(mi)
		_mi.append(mi)

func _process(dt: float) -> void:
	_t += dt
	if _t < 1.0 / HZ:
		return
	_t = 0.0
	if not activo or focus_node == null or not is_instance_valid(focus_node):
		for mi in _mi:
			mi.visible = false
		return
	var space := get_world_3d().direct_space_state
	var fp := focus_node.global_position
	for i in haces.size():
		var h: Dictionary = haces[i]
		var c := Vector3(float(h.c[0]), ALTURA, float(h.c[1]))
		var reach := float(h.get("radio", h.get("largo", 6.0)))
		var near := Vector2(c.x - fp.x, c.z - fp.z).length() < reach + 14.0       # sólo los cercanos a la cámara
		_mi[i].visible = near
		if not near:
			continue
		if str(h.t) == "radial":
			_mi[i].mesh = _radial(space, h, c)
		else:
			_mi[i].mesh = _paralelo(space, h, c)

func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(a, b, MASK)
	var r := space.intersect_ray(q)
	return r.position if not r.is_empty() else b

func _col(h: Dictionary, a: float) -> Color:
	var k: Array = h.get("color", [1, 0.1, 0.05])
	return Color(float(k[0]), float(k[1]), float(k[2]), a)

func _radial(space: PhysicsDirectSpaceState3D, h: Dictionary, c: Vector3) -> ArrayMesh:
	var R := float(h.radio)
	var a0 := float(h.get("a", 0.2))
	var angs: Array = []
	for k in RAYOS_RADIAL:
		angs.append(TAU * float(k) / RAYOS_RADIAL)
	for ac in actores:                                       # silueta limpia de cada personaje cercano: un rayo al centro y a cada borde
		if not is_instance_valid(ac):
			continue
		var d: Vector3 = (ac as Node3D).global_position - Vector3(c.x, 0, c.z)
		d.y = 0
		var L := d.length()
		if L > 0.2 and L < R:
			var base := atan2(d.z, d.x)
			var half := atan2(0.3, L)
			angs.append_array([base, base - half * 1.02, base + half * 1.02, base - half * 0.98, base + half * 0.98])
	angs.sort()
	var pts: Array = []
	for an in angs:
		var e := c + Vector3(cos(an), 0, sin(an)) * R
		pts.append(_ray(space, c, e))
	var vs := PackedVector3Array()
	var cs := PackedColorArray()
	vs.append(c)
	cs.append(_col(h, a0))
	for p in pts:
		vs.append(p)
		var f := clampf(1.0 - c.distance_to(p) / R, 0.0, 1.0)
		cs.append(_col(h, a0 * pow(f, 1.1) * 0.85))
	var idx := PackedInt32Array()
	var n := pts.size()
	for k in n:
		idx.append(0)
		idx.append(1 + k)
		idx.append(1 + (k + 1) % n)
	return _mesh(vs, cs, idx)

func _paralelo(space: PhysicsDirectSpaceState3D, h: Dictionary, c: Vector3) -> ArrayMesh:
	var dir := Vector3(float(h.dir[0]), 0, float(h.dir[1])).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var w := float(h.ancho)
	var L := float(h.largo)
	var abre := float(h.get("abre", 1.0))
	var a0 := float(h.get("a", 0.25))
	var vs := PackedVector3Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var N := RAYOS_PARALELO
	for i in N + 1:
		var t := float(i) / N * 2.0 - 1.0                     # −1..1 a lo ancho
		var o := c + side * (w * 0.5 * t)
		var e := o + dir * L + side * (w * 0.5 * t * (abre - 1.0))
		var p := _ray(space, o, e)
		var edge := 1.0 - t * t
		var f := clampf(1.0 - o.distance_to(p) / L, 0.0, 1.0)
		vs.append(o)
		cs.append(_col(h, a0 * edge))
		vs.append(p)
		cs.append(_col(h, a0 * edge * f * 0.5))
	for i in N:
		var b := i * 2
		idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	return _mesh(vs, cs, idx)

func _mesh(vs: PackedVector3Array, cs: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
