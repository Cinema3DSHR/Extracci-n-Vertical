extends "res://systems/map/mapa_horneado.gd"
## MAPA ARMADO: sin horneado, hecho sólo con archivos (docs/MAPAS_SUELTOS.md). juego.json trae los choques, pisos y apariciones, igual que en los demás, y
## armado.json dice con qué se ve: material → imagen repetida, el cielo y el pastizal. Sin luces ni sombras del motor. Sin class_name (paquete de código).

const CARA := """shader_type spatial;
render_mode unshaded, world_vertex_coords;
uniform sampler2D img : source_color, filter_linear_mipmap, repeat_enable;
uniform float metros = 2.0;
uniform vec3 tono = vec3(1.0);
varying vec2 u;
varying float s;
void vertex() {
	vec3 a = abs(NORMAL);
	u = (a.y > 0.5 ? VERTEX.xz : (a.x > 0.5 ? vec2(VERTEX.z, -VERTEX.y) : vec2(VERTEX.x, -VERTEX.y))) / metros;
	s = a.y > 0.5 ? 1.0 : (a.x > 0.5 ? 0.88 : 0.72) * mix(0.60, 1.0, clamp(VERTEX.y / 1.2, 0.0, 1.0));      // más oscuro contra el suelo
}
void fragment() { ALBEDO = texture(img, u).rgb * s * tono; }"""

const FOTO := """shader_type spatial;
render_mode unshaded;
uniform sampler2D img : source_color, filter_linear_mipmap;
uniform vec3 tono = vec3(1.0);
void fragment() { ALBEDO = texture(img, UV).rgb * tono; }"""

var pasto
var _caras: Array = []

func build() -> void:
	var dir := dir_de(id_mapa)
	data_path = dir + "juego.json"
	d = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	var ar: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "armado.json"))
	var r: Array = d.rect
	rect = Rect2(r[0], r[1], r[2], r[3])
	start = Vector3(float(d.inicio[0]), float(d.get("inicio_y", 0.0)), float(d.inicio[1]))
	npcs = []
	_niveles = d.niveles
	alcance = 160.0
	Opt.load_opts()
	await respiro()
	_build_collisions()
	_build_floors()
	await respiro()
	if ar.has("caras"):
		_fotos(ar, dir + "h/")
	else:
		_vestir(ar, dir + "h/")
	_build_sky()
	await respiro()
	if ar.has("pasto"):
		var tapados := []
		for p in d.partes:
			if bool(p.get("solid", false)) and is_zero_approx(float(p.get("rot", 0.0))):
				tapados.append(Rect2(float(p.c[0]) - float(p.t[0]) * 0.5, float(p.c[1]) - float(p.t[2]) * 0.5, float(p.t[0]), float(p.t[2])).grow(0.12))
		pasto = load("res://systems/map/pastizal.gd").new()
		pasto.name = "Pasto"
		pasto.juego = get_parent()
		add_child(pasto)
		var q: Dictionary = d.pisos[0]
		pasto.armar(ar.pasto, Rect2(float(q.x), float(q.z), float(q.w), float(q.d)), tapados, dir + "h/")
	baked = true
	process_priority = 1000

## Cada cara con su pedazo de la foto del render (ya trae la luz, las sombras y el relieve): una malla, un material y una imagen para todo el mapa.
func _fotos(ar: Dictionary, dirh: String) -> void:
	var img: Texture2D = load("%s%s.webp" % [dirh, ar.foto])
	var lado := img.get_size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := func(a: Array) -> Vector3: return Vector3(float(a[0]), float(a[1]), float(a[2]))
	for c in ar.caras:
		var o: Vector3 = v.call(c[1])
		var r: Vector3 = v.call(c[2]) * float(c[4])
		var b: Vector3 = v.call(c[3]) * float(c[5])
		for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			st.set_uv(Vector2(float(c[6]) + q[0] * float(c[8]), float(c[7]) + q[1] * float(c[9])) / lado)
			st.add_vertex(o + r * q[0] + b * q[1])
	st.index()
	var mat := ShaderMaterial.new()
	mat.shader = _shader(FOTO)
	mat.set_shader_parameter("img", img)
	_poner(st, mat, "Foto")

func _poner(st: SurfaceTool, mat: ShaderMaterial, nombre: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nombre
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	_caras.append(mat)

## Una malla por material. Las pilas son tablones de verdad: camadas de 12,5 cm un poco corridas.
func _vestir(ar: Dictionary, dirh: String) -> void:
	var cajas := {}
	for f in d.pisos:
		_caja(cajas, str(f.m), Vector3(float(f.x) + float(f.w) * 0.5, float(f.y) - 0.05, float(f.z) + float(f.d) * 0.5), Vector3(float(f.w), 0.1, float(f.d)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for p in d.partes:
		var t := Vector3(float(p.t[0]), float(p.t[1]), float(p.t[2]))
		var c := Vector3(float(p.c[0]), float(p.y0), float(p.c[1]))
		if str(p.m) != str(ar.get("pilas", "")):
			_caja(cajas, str(p.m), c + Vector3.UP * t.y * 0.5, t)
			continue
		var n := maxi(roundi(t.y / 0.25), 1)
		var h := t.y / n
		for k in n:
			var corre := Vector3(rng.randf_range(-0.03, 0.03), 0.0, rng.randf_range(-0.07, 0.07))
			_caja(cajas, str(p.m), c + corre + Vector3.UP * h * (k + 0.5), Vector3(t.x, h, t.z))
	for m in cajas:
		var tx: Array = ar.texturas.get(m, [])
		if tx.is_empty():
			push_error("mapa armado %s: el material %s no tiene imagen" % [id_mapa, m])
			continue
		var mat := ShaderMaterial.new()
		mat.shader = _shader(CARA)
		mat.set_shader_parameter("img", load("%s%s.webp" % [dirh, tx[0]]))
		mat.set_shader_parameter("metros", float(tx[1]))
		_poner(cajas[m], mat, "M_" + str(m))

func _caja(cajas: Dictionary, m: String, c: Vector3, t: Vector3) -> void:
	if not cajas.has(m):
		cajas[m] = SurfaceTool.new()
		cajas[m].begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := BoxMesh.new()
	b.size = t
	(cajas[m] as SurfaceTool).append_from(b, 0, Transform3D(Basis.IDENTITY, c))

func mirar_con(v: int, lente := false) -> void:
	var c: Color = Color.WHITE if lente else [Color.WHITE, Color(0.24, 1.35, 0.40), Color(0.20, 0.23, 0.31)][v]
	for m in _caras:
		m.set_shader_parameter("tono", Vector3(c.r, c.g, c.b))
	if pasto:
		pasto.tono(c)
