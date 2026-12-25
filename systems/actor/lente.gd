extends Node
## MIRAS CON AUMENTO VISTAS DESDE EL ARMA (dueño 25/12/2026: «debería seguir viéndose como las primeras, de lejos, y viendo por su agujero con su zoom»).
## Una segunda cámara, puesta en el mismo ojo y con un campo angosto, dibuja sólo lo que entra en la lente (un cuadrado chico: como mucho 512 px) y esa imagen va
## pegada en el vidrio de atrás de la mira. Dibuja nada más que mientras se apunta. No ve los brazos ni el arma propia (CAPA) ni su láser.
## El centro de la lente es siempre el centro de la vista, que es adonde va la bala: el retículo dice la verdad aunque el arma se mueva.
## Pantalla completa sólo la mira de fábrica de los francotiradores y la larga (brazos_1p.gd → _telescopio). Sin class_name.

const SH := preload("res://systems/render/lente_1p.gdshader")
const CAPA := 1 << 19                         ## lo que es de la 1.ª persona: lo ve la cámara del jugador, no la lente
const TOPE := 512
const FINA := 0.0105                          ## radios de lente: lo más fina que puede ser una raya del retículo
var vp: SubViewport
var cam: Camera3D
var on := false

func _ready() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(64, 64)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.gui_disable_input = true
	vp.handle_input_locally = false
	vp.audio_listener_enable_3d = false
	vp.positional_shadow_atlas_size = 0
	vp.mesh_lod_threshold = 3.0                 # la imagen es chica: la versión liviana de cada malla alcanza
	add_child(vp)
	cam = Camera3D.new()
	cam.cull_mask = 0xFFFFF & ~CAPA
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.add_child(cam)
	cam.make_current()

func apagar() -> void:
	if on:
		on = false
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

## `h` = radio de la lente en la pantalla (en medias alturas), `au` = aumento respecto de la vista sin apuntar (campo `fov0`, grados).
func mirar(c: Camera3D, h: float, au: float, fov0: float) -> void:
	var raiz := get_viewport()
	var px := clampi(int(ceilf(h * raiz.get_visible_rect().size.y * raiz.get_final_transform().get_scale().y * raiz.scaling_3d_scale / 16.0)) * 16, 192, TOPE)
	if vp.size.x != px:
		vp.size = Vector2i(px, px)
	cam.fov = clampf(rad_to_deg(atan(h * tan(deg_to_rad(fov0) * 0.5) / au) * 2.0), 1.0, 100.0)
	cam.near = c.near
	cam.far = c.far
	cam.global_transform = c.global_transform
	if not on:
		on = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS

## El vidrio (radio 1, mirando a +z), su aro de goma redondo (hasta el radio `borde`: tapa el facetado del modelo, que de tan cerca se nota) y el retículo encima,
## todo en una sola malla. `tr` = [[x0, y0, x1, y1] o [Vector2 × 3] o ["aro", r0, r1], color] en radios de lente.
static func vidrio(tr: Array, borde: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	v.append(Vector3.ZERO); u.append(Vector2(0.5, 0.5)); c.append(Color(0, 0, 0, 0))
	for i in 41:
		var a := TAU * i / 40.0
		v.append(Vector3(cos(a), sin(a), 0)); u.append(Vector2(cos(a), -sin(a)) * 0.5 + Vector2(0.5, 0.5)); c.append(Color(0, 0, 0, 0))
		if i < 40:
			ix.append_array([0, i + 1, i + 2])
	var per := [[0.985, 0.03, 0.012], [1.015, 0.16, 0.100], [1.035, 0.18, 0.140], [lerpf(1.035, borde, 0.45), 0.16, 0.062], [borde * 0.95, 0.12, 0.050], [borde * 0.985, 0.07, 0.115], [borde * 1.01, -0.08, 0.055], [borde * 1.01, -0.60, 0.030]]
	var b0 := v.size()
	for i in 57:
		var a := TAU * i / 56.0
		var arriba := 0.62 + 0.55 * maxf(sin(a), 0.0) + 0.22 * maxf(cos(a - 0.6), 0.0)            # la goma recibe la luz de arriba
		for q in per:
			var g: float = q[2] * arriba
			v.append(Vector3(cos(a) * q[0], sin(a) * q[0], q[1])); u.append(Vector2(2, 0)); c.append(Color(g, g * 1.02, g * 1.06, 1.0))
		if i < 56:
			for j in per.size() - 1:
				var e := b0 + i * per.size() + j
				ix.append_array([e, e + 1, e + per.size() + 1, e, e + per.size() + 1, e + per.size()])
	for q in tr:
		var f: Array = q[0]
		var col: Color = q[1]
		var b := v.size()
		var ps := []
		if f[0] is String:
			var n := 28 if f.size() < 4 else int(f[3])
			var a0: float = 0.0 if f.size() < 6 else f[4]
			var a1: float = TAU if f.size() < 6 else f[5]
			for j in n + 1:
				var a := lerpf(a0, a1, float(j) / n)
				ps.append_array([Vector2(cos(a), sin(a)) * f[1], Vector2(cos(a), sin(a)) * f[2]])
				if j < n:
					ix.append_array([b + j * 2, b + j * 2 + 1, b + j * 2 + 3, b + j * 2, b + j * 2 + 3, b + j * 2 + 2])
		elif f[0] is Vector2:
			ps = f
			for j in range(0, f.size(), 3):
				ix.append_array([b + j, b + j + 1, b + j + 2])
		else:
			f = f.duplicate()
			for e in 2:                                              # ninguna raya más fina que un punto de la pantalla (con la resolución baja desaparecía)
				var fa: float = FINA - absf(f[e + 2] - f[e])
				if fa > 0.0:
					f[e] -= fa * 0.5
					f[e + 2] += fa * 0.5
			ps = [Vector2(f[0], f[1]), Vector2(f[2], f[1]), Vector2(f[2], f[3]), Vector2(f[0], f[3])]
			ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
		for p in ps:
			v.append(Vector3(p.x, p.y, 0.015)); u.append(Vector2.ZERO); c.append(Color(col.r, col.g, col.b, 1.0))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Números de siete segmentos (para el telémetro), centrados en `c`, de `alto` radios de lente.
static func cifras(t: String, c: Vector2, alto: float, col: Color) -> ArrayMesh:
	const SEG := {"0": 0x3F, "1": 0x06, "2": 0x5B, "3": 0x4F, "4": 0x66, "5": 0x6D, "6": 0x7D, "7": 0x07, "8": 0x7F, "9": 0x6F, "-": 0x40}
	var an := alto * 0.52
	var g := alto * 0.13
	var paso := an * 1.45
	var v := PackedVector3Array()
	var cs := PackedColorArray()
	var u := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in t.length():
		var x := c.x + (i - (t.length() - 1) * 0.5) * paso - an * 0.5
		var y := c.y - alto * 0.5
		var m := alto * 0.5
		var l := [[0, alto - g, an, alto], [an - g, m, an, alto], [an - g, 0, an, m], [0, 0, an, g], [0, 0, g, m], [0, m, g, alto], [0, m - g * 0.5, an, m + g * 0.5]]
		for k in 7:
			if int(SEG.get(t[i], 0)) & (1 << k):
				var b := v.size()
				for p in [Vector2(l[k][0], l[k][1]), Vector2(l[k][2], l[k][1]), Vector2(l[k][2], l[k][3]), Vector2(l[k][0], l[k][3])]:
					v.append(Vector3(x + p.x, y + p.y, 0.02)); cs.append(Color(col.r, col.g, col.b, 1.0)); u.append(Vector2.ZERO)
				ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_COLOR] = cs
	a[Mesh.ARRAY_INDEX] = ix
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return r
