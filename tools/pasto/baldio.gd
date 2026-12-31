extends Node3D
## TERRENO BALDÍO de prueba (idea del dueño 31/12/2026): 24 × 36 m, cerco de bloques, pastizal alto y pilas de tablones finas atravesadas a las bases.
const ANCHO := 24.0
const LARGO := 36.0
const LOTE := 6.0                      ## m: el pasto va en cuadrados; lo que no entra en la vista no se dibuja
const CERCA := 6.5                     ## m: hasta acá la mata fina; más lejos, menos hojas y más anchas
## [centro, ancho, alto, grosor] del dibujo, afinadas y atravesadas a la línea entre bases
const PILAS := [[Vector2(-5.7, -7.9), 4.0, 1.9, 0.6], [Vector2(5.7, -7.9), 4.0, 1.9, 0.6], [Vector2(-2.3, 0), 2.8, 1.5, 0.6], [Vector2(2.3, 0), 2.8, 1.5, 0.6],
	[Vector2(-10.2, 0), 3.6, 1.9, 0.6], [Vector2(10.2, 0), 3.6, 1.9, 0.6], [Vector2(-5.7, 7.9), 4.0, 1.9, 0.6], [Vector2(5.7, 7.9), 4.0, 1.9, 0.6], [Vector2(0, -14.3), 1.8, 1.3, 0.6], [Vector2(0, 14.3), 1.8, 1.3, 0.6]]
var mat: ShaderMaterial
var densidad := 5.0                    ## matas por m²
var tarjetas := false
var pastos: Array = []

func _ready() -> void:
	mat = ShaderMaterial.new()
	mat.shader = load("res://tools/pasto/pasto_tarjeta.gdshader" if tarjetas else "res://tools/pasto/pasto.gdshader")
	if tarjetas:
		mat.set_shader_parameter("dibujo", _dibujo_tarjeta())
	_caja(Vector3(0, -0.05, 0), Vector3(ANCHO, 0.1, LARGO), _tierra(), 3.0)
	var b := _bloques()
	for s in [-1, 1]:
		_caja(Vector3(s * (ANCHO * 0.5 + 0.1), 1.3, 0), Vector3(0.2, 2.6, LARGO + 0.4), b, 1.6)
		_caja(Vector3(0, 1.3, s * (LARGO * 0.5 + 0.1)), Vector3(ANCHO, 2.6, 0.2), b, 1.6)
	var ta := _tablones()
	for q in PILAS:
		_caja(Vector3(q[0].x, q[2] * 0.5, q[0].y), Vector3(q[1], q[2], q[3]), ta, 2.0)
	var fina := _tarjeta(3) if tarjetas else _mata(15, 2, 0.9)
	var lejos := _tarjeta(2) if tarjetas else _mata(5, 1, 2.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var nx := int(ANCHO / LOTE)
	var nz := int(LARGO / LOTE)
	for i in nx:
		for j in nz:
			var o := Vector3(-ANCHO * 0.5 + (i + 0.5) * LOTE, 0, -LARGO * 0.5 + (j + 0.5) * LOTE)
			var tr: Array = []
			var n := int(LOTE * LOTE * densidad)
			for k in n:
				var p := Vector3(rng.randf_range(-0.5, 0.5) * LOTE, 0, rng.randf_range(-0.5, 0.5) * LOTE)
				var w := Vector2(o.x + p.x, o.z + p.z)
				if PILAS.any(func(q): return absf(w.x - q[0].x) < q[1] * 0.5 + 0.12 and absf(w.y - q[0].y) < q[3] * 0.5 + 0.12):
					continue
				tr.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.82, 1.14), 1)), p))
			for v in 2:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = fina if v == 0 else lejos
				mm.instance_count = tr.size()
				for k in tr.size():
					mm.set_instance_transform(k, tr[k])
				var m := MultiMeshInstance3D.new()
				m.multimesh = mm
				m.material_override = mat
				m.position = o
				m.custom_aabb = AABB(Vector3(-LOTE * 0.5 - 0.5, 0, -LOTE * 0.5 - 0.5), Vector3(LOTE + 1, 2.2, LOTE + 1))
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if v == 0: m.visibility_range_end = CERCA
				else: m.visibility_range_begin = CERCA
				add_child(m)
				pastos.append(m)

## Quién pasa y por dónde pasó hace un ratito: [lugar, fuerza].
func pisar(l: Array, hora: float) -> void:
	var a := PackedVector4Array()
	for q in l.slice(0, 24):
		a.append(Vector4(q[0].x, q[0].y, q[0].z, q[1]))
	mat.set_shader_parameter("cuantos", a.size())
	a.resize(24)
	mat.set_shader_parameter("cuerpos", a)
	mat.set_shader_parameter("hora", hora)

const PAL := ["6f7a45", "85854f", "5d6a3b", "97905f", "4f5c36", "a39a6c"]
static func _mata(hojas: int, tramos: int, ancho: float) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 3 + hojas
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in hojas:
		var g := TAU * (i + r.randf()) / hojas
		var p := Vector3(cos(g), 0, sin(g)) * r.randf_range(0.03, 0.24)
		var cae := Vector3(cos(g + r.randf_range(-0.8, 0.8)), 0, sin(g + r.randf_range(-0.8, 0.8))) * r.randf_range(0.10, 0.42)
		var al := r.randf_range(1.45, 2.05)
		var w := r.randf_range(0.022, 0.036) * ancho
		var s := Vector3(-sin(g + 0.6), 0, cos(g + 0.6)) * w
		var col := Color(PAL[r.randi() % PAL.size()]).srgb_to_linear() * r.randf_range(0.7, 1.1)
		var pt := func(t: float) -> Vector3: return p + Vector3.UP * al * (t - 0.10 * t * t) + cae * t * t
		for k in tramos:
			var t0 := float(k) / tramos
			var t1 := float(k + 1) / tramos
			var a: Vector3 = pt.call(t0)
			var b: Vector3 = pt.call(t1)
			var s0 := s * (1.0 - t0 * t0 * 0.8)
			var s1 := s * (1.0 - t1 * t1 * 0.8)
			for v in ([a - s0, a + s0, b] if k == tramos - 1 else [a - s0, a + s0, b + s1, a - s0, b + s1, b - s1]):
				var al1: float = v.y / al
				st.set_color(col.lerp(Color("cdbb86").srgb_to_linear(), al1 * al1 * 0.55))      # la punta, seca
				st.add_vertex(v)
	st.index()
	return st.commit()

## Como el guilli: tarjetas con el pasto dibujado y recortado.
static func _tarjeta(n: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color("a7a565").srgb_to_linear())
	for i in n:
		var g := PI * i / n
		var s := Vector3(cos(g), 0, sin(g)) * 0.42
		for q in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			st.set_uv(Vector2(q[0] * 0.5 + 0.5, 1.0 - q[1]))
			st.add_vertex(s * q[0] + Vector3.UP * 1.7 * q[1])
	st.index()
	return st.commit()

static func _dibujo_tarjeta() -> Texture2D:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var im := Image.create(256, 512, false, Image.FORMAT_RGBA8)
	for h in 26:
		var x := r.randf_range(20, 236)
		var d := r.randf_range(-60, 60)
		var al := r.randf_range(330, 505)
		var c := Color(PAL[r.randi() % PAL.size()]).lightened(0.25)
		for y in int(al):
			var t := y / al
			var w := 5.0 * (1.0 - t * t)
			for q in range(int(x + d * t * t - w), int(x + d * t * t + w) + 1):
				if q >= 0 and q < 256: im.set_pixel(q, 511 - y, c)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _caja(p: Vector3, m: Vector3, tx: Texture2D, metros: float) -> void:
	var sh := Shader.new()
	sh.code = """shader_type spatial; render_mode unshaded, world_vertex_coords;
uniform sampler2D img : source_color, filter_linear_mipmap, repeat_enable; uniform float m; varying vec3 w; varying vec3 n;
void vertex() { w = VERTEX; n = NORMAL; }
void fragment() { vec3 a = abs(n); vec2 u = a.y > 0.5 ? w.xz : (a.x > 0.5 ? w.zy : w.xy); float s = a.y > 0.5 ? 1.0 : (a.x > 0.5 ? 0.72 : 0.88); ALBEDO = texture(img, vec2(u.x, -u.y) / m).rgb * s * mix(0.55, 1.0, a.y > 0.5 ? 1.0 : clamp(w.y / 0.8, 0.0, 1.0)); }"""
	var s := ShaderMaterial.new()
	s.shader = sh
	s.set_shader_parameter("img", tx)
	s.set_shader_parameter("m", metros)
	var b := BoxMesh.new()
	b.size = m
	var i := MeshInstance3D.new()
	i.mesh = b
	i.material_override = s
	i.position = p
	add_child(i)
	var cu := StaticBody3D.new()
	var fo := CollisionShape3D.new()
	fo.shape = BoxShape3D.new()
	fo.shape.size = m
	cu.add_child(fo)
	i.add_child(cu)

static func _hacer(f: Callable) -> Texture2D:
	var n := FastNoiseLite.new()
	n.frequency = 0.03
	n.fractal_octaves = 5
	var im := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			im.set_pixel(x, y, f.call(x, y, n))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)
static func _bloques() -> Texture2D:               # 1,6 m = 4 bloques de 40 × 20 cm
	return _hacer(func(x, y, n):
		var f: int = y / 32
		var u: int = (x + (32 if f % 2 else 0)) % 64
		var v: float = 0.50 + n.get_noise_2d(x * 2.0, y * 2.0) * 0.14 + 0.05 * sin(f * 7.0 + ((x + (32 if f % 2 else 0)) / 64) * 3.0)
		if u < 3 or y % 32 < 3: v *= 0.66
		return Color(v, v * 0.99, v * 0.96))
static func _tierra() -> Texture2D:
	return _hacer(func(x, y, n):
		var v: float = 0.30 + n.get_noise_2d(x, y) * 0.16
		return Color(v * 1.05, v * 0.92, v * 0.62))
static func _tablones() -> Texture2D:              # 2 m = 16 tablones de 12 cm, separados
	return _hacer(func(x, y, n):
		var f: int = y / 16
		var v: float = 0.62 + n.get_noise_2d(x * 0.6 + f * 90.0, y * 5.0) * 0.30 + 0.06 * sin(f * 5.0)
		if y % 16 < 3: v *= 0.35
		return Color(v, v * 0.76, v * 0.50))
