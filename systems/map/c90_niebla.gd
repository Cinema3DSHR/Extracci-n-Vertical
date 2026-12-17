extends Node3D
## Oclusión de visión del mapa C90: oscurece (o tapa) todo lo que el operador no ve. Sin class_name (paquete de código); sin luces ni niebla del motor.
## Cada vuelta lanza un abanico de rayos desde los ojos contra paredes/puertas/personajes; la zona oculta es la franja entre el punto donde choca cada rayo y la lejanía,
## dibujada como una malla plana oscura (alfa fija o degradada en el borde). Variantes en MODOS: cono + círculo cercano, solo cono, 360° con línea de visión, etc.
const MASK := 1 | 2
const MODOS := {
	"negro": {"cono": 130.0, "cerca": 2.0, "lejos": 16.0, "suave": 0.0, "color": Color(0, 0, 0), "a": 1.0},
	"penumbra": {"cono": 130.0, "cerca": 2.2, "lejos": 16.0, "suave": 1.6, "color": Color(0, 0, 0), "a": 0.9},
	"frio": {"cono": 130.0, "cerca": 2.2, "lejos": 16.0, "suave": 1.0, "color": Color(0.02, 0.04, 0.12), "a": 0.62},
	"linterna": {"cono": 70.0, "cerca": 1.3, "lejos": 18.0, "suave": 0.8, "color": Color(0, 0, 0), "a": 1.0},
	"periferica": {"cono": 360.0, "cerca": 2.0, "lejos": 14.0, "suave": 1.4, "color": Color(0, 0, 0), "a": 0.88},
}
const RAYOS := 180
const ALTURA := 1.25
const TRANS := deg_to_rad(14.0)
var modo := "negro"
var activo := true
var jugador: Node3D
var _mi: MeshInstance3D
var _mat: StandardMaterial3D
var _t := 0.0

func setup(p: Node3D) -> void:
	jugador = p
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.vertex_color_use_as_albedo = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.no_depth_test = true
	_mat.render_priority = 20
	_mi = MeshInstance3D.new()
	_mi.material_override = _mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.set_meta("no_tech", true)
	_mi.extra_cull_margin = 200.0
	add_child(_mi)

func _process(dt: float) -> void:
	_t += dt
	if _t < 1.0 / 30.0:
		return
	_t = 0.0
	_mi.visible = activo and jugador != null and is_instance_valid(jugador) and MODOS.has(modo)
	if _mi.visible:
		_mi.mesh = _build(MODOS[modo])

func _build(m: Dictionary) -> ArrayMesh:
	var space := get_world_3d().direct_space_state
	var eye: Vector3 = jugador.global_position
	eye.y = ALTURA
	var aim: Vector3 = jugador.aim_world() if jugador.has_method("aim_world") else Vector3(0, 0, -1)
	var a0 := atan2(aim.z, aim.x)
	var half := deg_to_rad(float(m.cono)) * 0.5
	var full: bool = float(m.cono) >= 359.0
	var far := float(m.lejos)
	var near := float(m.cerca)
	var soft := float(m.suave)
	var col: Color = m.color
	var vs := PackedVector3Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	for k in RAYOS + 1:
		var an := TAU * float(k) / RAYOS
		var d := absf(wrapf(an - a0, -PI, PI))
		var lim := far
		if not full:
			var t := clampf((d - half) / TRANS, 0.0, 1.0)        # 0 dentro del cono, 1 fuera: borde del cono con transición corta
			lim = lerpf(far, near, t * t * (3.0 - 2.0 * t))
		var dirv := Vector3(cos(an), 0, sin(an))
		var q := PhysicsRayQueryParameters3D.create(eye, eye + dirv * lim, MASK)
		q.exclude = [jugador.get_rid()] if jugador is CollisionObject3D else []
		var r := space.intersect_ray(q)
		var hit: float = eye.distance_to(r.position) if not r.is_empty() else lim
		# inner (borde de lo visible) y outer (lejos); con «suave» el borde se difumina hacia adentro
		var din := maxf(hit - soft, 0.05)
		vs.append(eye + dirv * din)
		cs.append(Color(col.r, col.g, col.b, 0.0 if soft > 0.0 else float(m.a)))
		vs.append(eye + dirv * hit)
		cs.append(Color(col.r, col.g, col.b, float(m.a)))
		vs.append(eye + dirv * 90.0)
		cs.append(Color(col.r, col.g, col.b, float(m.a)))
	for k in RAYOS:
		var b := k * 3
		var c := b + 3
		idx.append_array([b, b + 1, c, b + 1, c + 1, c])          # franja suave (inner → hit)
		idx.append_array([b + 1, b + 2, c + 1, b + 2, c + 2, c + 1])  # zona oculta (hit → lejos)
	for i in vs.size():
		vs[i].y = ALTURA
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh
