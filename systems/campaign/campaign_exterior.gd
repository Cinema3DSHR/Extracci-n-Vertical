class_name CampaignExterior
extends Node3D
## Exterior del capítulo 1: el predio industrial frente a la torre (x < 0), la calle y el edificio de SOMBRA a ~300 m (z +).
##
## * ÁRBOLES Y ARBUSTOS «papercraft»: dos láminas recortadas cruzadas en X (dibujadas hoja por hoja con contorno de tinta,
##   tools/art/papercraft_trees.py), que se mecen con el viento, con su sombra en el piso.
## * DECORADO DE PATIO DE CARGA en colores sólidos con aristas entintadas (LinedBake.lines_for): contenedores apilados,
##   palés, tambores, cajas, bolsas de arena, barreras New Jersey, carretes de cable, generador, garita, autoelevador,
##   postes de luz, reja. Lo que tiene volumen detiene la bala (capa SOLID_LAYER: la bala sí, los personajes no).
## * Los troncos y arbustos del plano de juego son COBERTURAS DE VISTA (capa 128): sólo tapan los rayos de vista de los
##   guardias (BotBrain.VISION_MASK). El tronco tapa al que está parado detrás; el arbusto, sólo al que está agachado.
## * TAMBORES VACÍOS sobre un palé (blanco de ruido, capa 256): un tiro los tira con estrépito y atrae a los guardias.

const COVER_LAYER := 128
const SOLID_LAYER := 512                 ## sólo para la bala del francotirador (Sniper.BODY_MASK)
const TEX := "res://assets/textures/campaign/"
var noise_target: Area3D
var drums: Array[Node3D] = []
var _card_shader: Shader
var _mats := {}

const CARD := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float tint = 1.0;
uniform float sway = 0.05;
void vertex() {
	float h = 1.0 - UV.y;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = sin(TIME * 1.1 + o.x * 0.37) * 0.7 + sin(TIME * 2.3 + o.x) * 0.3;
	VERTEX.x += s * sway * h * h;
}
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb * tint;
}"""

# ---------------------------------------------------------------- materiales y piezas

func _flat(c: Color) -> ShaderMaterial:
	var key := c.to_html()
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://systems/render/tech_flat.gdshader")
		m.set_shader_parameter("base_color", c)
		_mats[key] = m
	return _mats[key]

## Malla con relleno de color sólido y sus aristas entintadas.
func _piece(mesh: Mesh, xf: Transform3D, c: Color, parent: Node3D = self, lines := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _flat(c)
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_tech", true)
	parent.add_child(mi)
	if lines and LinedBake.native_lines():
		var ln := _lines_cached(mesh)
		if ln:
			var lm := MeshInstance3D.new()
			lm.name = "Lineas"
			lm.mesh = ln
			lm.material_override = LinedBake.lines_material()
			lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lm.set_meta("no_tech", true)
			mi.add_child(lm)
	return mi

## Las aristas se calculan una vez por malla (las piezas repetidas comparten malla y líneas).
var _line_cache := {}
var _mesh_cache := {}
func _lines_cached(mesh: Mesh) -> ArrayMesh:
	var k := mesh.get_instance_id()
	if not _line_cache.has(k):
		_line_cache[k] = LinedBake.lines_for(mesh)
	return _line_cache[k]

func _box(size: Vector3, pos: Vector3, c: Color, parent: Node3D = self, lines := true) -> MeshInstance3D:
	var key := "b" + str(size.snappedf(0.001))
	if not _mesh_cache.has(key):
		var b := BoxMesh.new()
		b.size = size
		_mesh_cache[key] = b
	return _piece(_mesh_cache[key], Transform3D(Basis.IDENTITY, pos), c, parent, lines)

func _cyl(r: float, h: float, xf: Transform3D, c: Color, seg := 12, parent: Node3D = self) -> MeshInstance3D:
	var key := "c%.3f_%.3f_%d" % [r, h, seg]
	if not _mesh_cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r
		m.height = h
		m.radial_segments = seg
		m.rings = 1
		_mesh_cache[key] = m
	return _piece(_mesh_cache[key], xf, c, parent)

## Caja de colisión que sólo detiene la bala del francotirador (o, con vision = true, también la vista de los guardias).
func _solid(pos: Vector3, size: Vector3, surface := "metal", vision := false) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = SOLID_LAYER | (COVER_LAYER if vision else 0)
	sb.collision_mask = 0
	sb.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	sb.add_child(cs)
	sb.position = pos
	add_child(sb)

func _cover(pos: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = COVER_LAYER
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	sb.add_child(cs)
	sb.position = pos
	sb.add_to_group("vision_cover")
	add_child(sb)

## Modelo de la galería (versión en línea si existe), con un color sólido propio si se pide.
func _prop(id: String, pos: Vector3, yaw := 0.0, col := Color(0, 0, 0, 0), sc := 1.0) -> Node3D:
	var path := "res://assets/props/%s.glb" % id
	var lp := LinedBake.lined_path("props", id)
	if lp != "":
		path = lp
	if not ResourceLoader.exists(path):
		return null
	var n := (load(path) as PackedScene).instantiate() as Node3D
	if lp != "":
		LinedBake.paint_prop(n, id)
	if col.a > 0.0:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			if mi.name != "Lineas":
				(mi as MeshInstance3D).material_override = _flat(col)
	n.rotation.y = yaw
	n.scale = Vector3.ONE * sc
	n.position = pos
	n.set_meta("no_tech", true)
	add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

## Perfil (z, y) extruido a lo largo de x: barreras New Jersey, techo de la garita.
func _extrude(profile: PackedVector2Array, length: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := length * 0.5
	var n := profile.size()
	for i in n:
		var a := profile[i]
		var b := profile[(i + 1) % n]
		var p0 := Vector3(-hx, a.y, a.x)
		var p1 := Vector3(hx, a.y, a.x)
		var p2 := Vector3(hx, b.y, b.x)
		var p3 := Vector3(-hx, b.y, b.x)
		for p in [p0, p2, p1, p0, p3, p2]:
			st.add_vertex(p)
	for sx in [-1.0, 1.0]:
		for i in range(1, n - 1):
			var tri := [profile[0], profile[i], profile[i + 1]] if sx > 0.0 else [profile[0], profile[i + 1], profile[i]]
			for q in tri:
				st.add_vertex(Vector3(sx * hx, (q as Vector2).y, (q as Vector2).x))
	st.generate_normals()
	return st.commit()

## Lámina «papercraft» cruzada: dos quads en X con la misma imagen, que se mecen; sombra ovalada en el piso.
func _papercraft(tex_name: String, pos: Vector3, w: float, h: float, sway := 0.05) -> void:
	if _card_shader == null:
		_card_shader = Shader.new()
		_card_shader.code = CARD
	var t := load(TEX + tex_name + ".png") as Texture2D
	if t == null:
		return
	var root := Node3D.new()
	root.position = pos
	root.set_meta("no_tech", true)
	add_child(root)
	for k in 2:
		var q := QuadMesh.new()
		q.size = Vector2(w, h)
		q.center_offset = Vector3(0, h * 0.5, 0)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		var m := ShaderMaterial.new()
		m.shader = _card_shader
		m.set_shader_parameter("tex", t)
		m.set_shader_parameter("tint", 1.0 if k == 0 else 0.86)
		m.set_shader_parameter("sway", sway)
		mi.material_override = m
		mi.rotation.y = deg_to_rad(28.0 if k == 0 else -62.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("no_tech", true)
		root.add_child(mi)
	var sh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w * 0.8, w * 0.5)
	sh.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _shadow_tex()
	sm.albedo_color = Color(0.05, 0.12, 0.04, 0.45)
	sh.material_override = sm
	sh.position = Vector3(w * 0.06, 0.03, -w * 0.05)
	sh.set_meta("no_tech", true)
	root.add_child(sh)

var _shadow: Texture2D
func _shadow_tex() -> Texture2D:
	if _shadow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		_shadow = gt
	return _shadow

# ---------------------------------------------------------------- armado

const C_GRASS := Color(0.44, 0.68, 0.30)
const C_GRAVEL := Color(0.78, 0.72, 0.60)
const C_ASPHALT := Color(0.30, 0.31, 0.34)
const C_CONC := Color(0.80, 0.78, 0.74)
const CONTAINER := [Color(0.82, 0.22, 0.16), Color(0.16, 0.42, 0.74), Color(0.18, 0.56, 0.36), Color(0.94, 0.56, 0.12), Color(0.86, 0.80, 0.70)]
const DRUM := [Color(0.16, 0.38, 0.72), Color(0.86, 0.20, 0.14), Color(0.96, 0.74, 0.12), Color(0.20, 0.52, 0.30)]

func build(d: Dictionary) -> void:
	var x0 := float(d.x0)
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	ground.set_meta("surface", "dirt")
	var cs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(-x0 + 0.2, 1.0, 6.0)
	cs.shape = gb
	ground.add_child(cs)
	ground.position = Vector3(x0 * 0.5, -0.5, -1.0)
	add_child(ground)
	# suelo: pasto hasta el edificio de Sombra, calle, playa de grava del predio y vereda
	_box(Vector3(460.0, 1.0, 400.0), Vector3(-10.0, -0.52, 140.0), C_GRASS, self, false)
	for k in 14:                                  # franjas de pasto cortado (de lejos dan profundidad)
		_box(Vector3(460.0, 0.02, 9.0), Vector3(-10.0, -0.015, 30.0 + k * 19.0), C_GRASS.lightened(0.08), self, false)
	_box(Vector3(460.0, 0.06, 9.0), Vector3(-10.0, 0.0, 18.0), C_ASPHALT, self, false)
	var dash := -230.0
	while dash < 220.0:
		_box(Vector3(3.0, 0.07, 0.18), Vector3(dash, 0.01, 18.0), Color(0.98, 0.84, 0.2), self, false)
		dash += 7.0
	_box(Vector3(-x0 + 6.0, 0.05, 13.0), Vector3(x0 * 0.5 - 1.0, 0.0, 1.5), C_GRAVEL, self, false)
	_box(Vector3(460.0, 0.12, 2.2), Vector3(-10.0, 0.02, 11.0), C_CONC, self, false)
	# muro del predio al fondo y reja
	_box(Vector3(-x0 + 4.0, 3.2, 0.35), Vector3(x0 * 0.5 - 1.0, 1.6, -7.5), Color(0.86, 0.80, 0.70))
	_box(Vector3(-x0 + 4.0, 0.3, 0.5), Vector3(x0 * 0.5 - 1.0, 3.3, -7.5), Color(0.62, 0.30, 0.22))
	var fx := float(d.fence[0])
	while fx < float(d.fence[1]) - 1.0:
		_prop("fence_fence_grid", Vector3(fx + 1.25, 0.0, -3.6), 0.0, Color(0.36, 0.50, 0.44))
		fx += 2.5
	for p in d.get("decor", []):
		_decor(p as Array)
	# árboles: los del plano de juego tapan la vista de los guardias (tronco)
	for t in d.trees:
		var ta := t as Array
		var tz := float(ta[1])
		_papercraft(str(ta[2]), Vector3(float(ta[0]), 0.0, tz), float(ta[3]) * 0.68, float(ta[3]))
		if tz > -1.0:
			_cover(Vector3(float(ta[0]), 1.4, 0.0), Vector3(0.9, 2.8, 0.9))
			_solid(Vector3(float(ta[0]), 1.6, tz), Vector3(0.4, 3.2, 0.4), "wood")
	for b in d.bushes:
		var ba := b as Array
		_papercraft(str(ba[2]), Vector3(float(ba[0]), 0.0, float(ba[1])), float(ba[3]), float(ba[3]) * 0.59, 0.025)
		if float(ba[1]) > -1.0 and float(ba[1]) < 1.0:
			_cover(Vector3(float(ba[0]), 0.62, 0.0), Vector3(float(ba[3]) * 0.8, 1.24, 0.9))
	if d.has("noise"):
		_drums(float(d.noise))
	_city()
	# cartel del edificio
	var lab := Label3D.new()
	lab.text = "MERIDIANO"
	lab.font_size = 160
	lab.modulate = Color(0.98, 0.98, 1.0)
	lab.outline_modulate = Color(0.1, 0.12, 0.16)
	lab.outline_size = 24
	lab.position = Vector3(18.0, 19.8, -1.0)
	add_child(lab)

## Una pieza del decorado: [tipo, x, z, …]
func _decor(p: Array) -> void:
	var kind := str(p[0])
	var x := float(p[1])
	var z := float(p[2])
	match kind:
		"container":                                  # [.., pisos, color0, giro]
			var floors := int(p[3]) if p.size() > 3 else 1
			for k in floors:
				var col: Color = CONTAINER[(int(p[4]) + k) % CONTAINER.size()] if p.size() > 4 else CONTAINER[k]
				_container(Vector3(x + (0.3 if k % 2 else 0.0), 2.6 * k, z), col, float(p[5]) if p.size() > 5 else 0.0)
			_solid(Vector3(x, 1.3 * floors, z), Vector3(6.1, 2.6 * floors, 2.45))
		"pallets":                                    # [.., alto]
			var n := int(p[3]) if p.size() > 3 else 4
			for k in n:
				_pallet(Vector3(x + randf_range(-0.05, 0.05), 0.15 * k, z), randf_range(-0.06, 0.06))
			_solid(Vector3(x, 0.075 * n, z), Vector3(1.2, 0.15 * n, 1.0), "wood")
		"drums":                                      # [.., cantidad]
			var n := int(p[3]) if p.size() > 3 else 3
			for k in n:
				var dp := Vector3(x + (k % 3) * 0.62 - 0.62, 0.0, z + (k / 3) * 0.62)
				_drum(dp, DRUM[(k + int(x)) % DRUM.size()])
			_solid(Vector3(x, 0.45, z + 0.3 * float((n - 1) / 3)), Vector3(1.9, 0.9, 0.62 * (1 + (n - 1) / 3)))
		"crates":
			for k in int(p[3]) if p.size() > 3 else 3:
				var s: float = [1.0, 0.8, 0.7][k % 3]
				var cp := Vector3(x + [0.0, 1.05, 0.45][k % 3], [0.0, 0.0, 1.0][k % 3] * 1.0, z + [0.0, 0.1, -0.05][k % 3])
				_crate(cp, s)
			_solid(Vector3(x + 0.5, 0.8, z), Vector3(2.0, 1.6, 1.0), "wood")
		"sandbags":                                   # [.., largo]
			_sandbags(Vector3(x, 0.0, z), float(p[3]) if p.size() > 3 else 3.0)
		"jersey":                                     # [.., cantidad]
			for k in int(p[3]) if p.size() > 3 else 2:
				_jersey(Vector3(x + k * 3.15, 0.0, z), Color(0.92, 0.92, 0.9) if k % 2 == 0 else Color(0.90, 0.30, 0.22))
			_solid(Vector3(x + 1.5 * ((int(p[3]) if p.size() > 3 else 2) - 1), 0.42, z), Vector3(3.1 * (int(p[3]) if p.size() > 3 else 2), 0.84, 0.6), "concrete")
		"spool":
			_spool(Vector3(x, 0.0, z), float(p[3]) if p.size() > 3 else 0.7)
		"generator":
			_generator(Vector3(x, 0.0, z))
		"booth":
			_booth(Vector3(x, 0.0, z))
		"lamp":
			_lamp(Vector3(x, 0.0, z))
		"forklift":
			_prop("truck_fork_lift", Vector3(x, 0.0, z), PI * 0.5)
			_solid(Vector3(x, 1.1, z), Vector3(2.4, 2.2, 1.2))
		"bin":
			_prop("trash_wheelie_bin", Vector3(x, 0.0, z), 0.0, Color(0.2, 0.55, 0.32))
		"cart":
			_prop("crate_cart", Vector3(x, 0.0, z), 0.3)
		"boxes":
			_prop("crate_plastic_storage_box", Vector3(x, 0.0, z), 0.2, Color(0.20, 0.46, 0.80))
			_prop("crate_plastic_storage_box", Vector3(x + 0.1, 0.42, z), -0.15, Color(0.96, 0.70, 0.14))
		"cones":
			for k in 3:
				var cm := CylinderMesh.new()
				cm.top_radius = 0.03
				cm.bottom_radius = 0.17
				cm.height = 0.55
				cm.radial_segments = 8
				cm.rings = 1
				_piece(cm, Transform3D(Basis.IDENTITY, Vector3(x + k * 0.9, 0.3, z)), Color(0.98, 0.42, 0.10))
				_box(Vector3(0.4, 0.04, 0.4), Vector3(x + k * 0.9, 0.02, z), Color(0.98, 0.42, 0.10))

## Malla única hecha de varias cajas (se arma una vez por clave): menos objetos que dibujar en el teléfono.
func _combo(key: String, boxes: Array) -> Mesh:
	if not _mesh_cache.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for bx in boxes:                                   # [tamaño, posición, giro z]
			var bm := BoxMesh.new()
			bm.size = bx[0]
			var rz: float = bx[2] if (bx as Array).size() > 2 else 0.0
			st.append_from(bm, 0, Transform3D(Basis(Vector3.BACK, rz), bx[1]))
		st.generate_normals()
		_mesh_cache[key] = st.commit()
	return _mesh_cache[key]

func _container(pos: Vector3, col: Color, yaw: float) -> void:
	var L := 6.06
	var H := 2.59
	var W := 2.44
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	_piece(_combo("cont_body", [[Vector3(L, H, W), Vector3(0, H * 0.5, 0)]]), xf, col)
	# acanalado de las paredes (costillas verticales), marcos y barras de cierre de las puertas
	var det := []
	var rx := -L * 0.5 + 0.35
	while rx < L * 0.5 - 0.3:
		det.append([Vector3(0.12, H - 0.3, 0.04), Vector3(rx, H * 0.5, W * 0.5 + 0.02)])
		det.append([Vector3(0.12, H - 0.3, 0.04), Vector3(rx, H * 0.5, -W * 0.5 - 0.02)])
		rx += 0.42
	for sx in [-1.0, 1.0]:
		det.append([Vector3(0.14, H, W + 0.06), Vector3(sx * (L * 0.5 - 0.07), H * 0.5, 0)])
	det.append([Vector3(L + 0.04, 0.12, W + 0.06), Vector3(0, H - 0.06, 0)])
	det.append([Vector3(L + 0.04, 0.12, W + 0.06), Vector3(0, 0.06, 0)])
	_piece(_combo("cont_det", det), xf, col.darkened(0.28), self, false)      # sin aristas: de lejos serían ruido
	var bars := []
	for bz in [-0.75, -0.3, 0.3, 0.75]:
		bars.append([Vector3(0.05, H - 0.4, 0.06), Vector3(L * 0.5 + 0.03, H * 0.5, bz)])
	_piece(_combo("cont_bars", bars), xf, Color(0.2, 0.2, 0.22), self, false)
	var lab := Label3D.new()
	lab.text = ["MERIDIAN LOG", "TRANSCO", "ARGOS LINE", "NORDKAPP", "SEA-TRAX"][int(absf(pos.x * 7.0 + pos.y)) % 5]
	lab.font_size = 64
	lab.modulate = Color(0.98, 0.97, 0.94)
	lab.outline_size = 0
	lab.transform = xf * Transform3D(Basis.IDENTITY, Vector3(-0.6, H * 0.62, W * 0.5 + 0.05))
	lab.set_meta("no_tech", true)
	add_child(lab)

func _pallet(pos: Vector3, yaw: float) -> void:
	var parts := []
	for k in 5:
		parts.append([Vector3(1.2, 0.025, 0.14), Vector3(0, 0.137, -0.44 + k * 0.22)])
	for k in 3:
		parts.append([Vector3(0.12, 0.1, 1.0), Vector3(-0.54 + k * 0.54, 0.075, 0)])
	for k in 3:
		parts.append([Vector3(1.2, 0.025, 0.12), Vector3(0, 0.012, -0.44 + k * 0.44)])
	_piece(_combo("pallet", parts), Transform3D(Basis(Vector3.UP, yaw), pos), Color(0.86, 0.66, 0.40))

func _drum(pos: Vector3, col: Color, parent: Node3D = self) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.set_meta("no_tech", true)
	parent.add_child(root)
	_cyl(0.29, 0.88, Transform3D(Basis.IDENTITY, Vector3(0, 0.44, 0)), col, 14, root)
	if not _mesh_cache.has("drum_rings"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ry in [0.3, 0.58]:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.3
			cm.bottom_radius = 0.3
			cm.height = 0.035
			cm.radial_segments = 14
			cm.rings = 1
			st.append_from(cm, 0, Transform3D(Basis.IDENTITY, Vector3(0, ry, 0)))
		st.generate_normals()
		_mesh_cache["drum_rings"] = st.commit()
	_piece(_mesh_cache["drum_rings"], Transform3D.IDENTITY, col.darkened(0.3), root)
	return root

func _crate(pos: Vector3, s: float) -> void:
	var xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), pos)
	_piece(_combo("crate_body", [[Vector3.ONE, Vector3(0, 0.5, 0)]]), xf, Color(0.90, 0.68, 0.38))
	var fr := []
	for sz in [-1.0, 1.0]:
		var z: float = sz * 0.515
		fr.append_array([[Vector3(1.0, 0.08, 0.03), Vector3(0, 0.04, z)], [Vector3(1.0, 0.08, 0.03), Vector3(0, 0.96, z)],
			[Vector3(0.08, 1.0, 0.03), Vector3(-0.46, 0.5, z)], [Vector3(0.08, 1.0, 0.03), Vector3(0.46, 0.5, z)],
			[Vector3(1.3, 0.07, 0.03), Vector3(0, 0.5, z), PI * 0.25 * sz]])
	_piece(_combo("crate_frame", fr), xf, Color(0.70, 0.46, 0.22))

func _sandbags(pos: Vector3, length: float) -> void:
	var bag := Color(0.80, 0.72, 0.50)
	var rows := 3
	for r in rows:
		var n := int(length / 0.56)
		for k in n:
			if not _mesh_cache.has("bag"):
				var sm := SphereMesh.new()
				sm.radius = 0.5
				sm.height = 1.0
				sm.radial_segments = 8
				sm.rings = 4
				_mesh_cache["bag"] = sm
			var s: Mesh = _mesh_cache["bag"]
			var off := 0.28 if r % 2 else 0.0
			var bx := pos.x - length * 0.5 + 0.28 + k * 0.56 + off
			if bx > pos.x + length * 0.5 - 0.2:
				continue
			var xf := Transform3D(Basis.IDENTITY.scaled(Vector3(0.6, 0.22, 0.36)), Vector3(bx, 0.11 + r * 0.2, pos.z))
			_piece(s, xf, bag.darkened(0.08 * ((k + r) % 2)), self)
	_solid(Vector3(pos.x, 0.32, pos.z), Vector3(length, 0.64, 0.4), "dirt")

func _jersey(pos: Vector3, col: Color) -> void:
	var prof := PackedVector2Array([Vector2(-0.3, 0.0), Vector2(0.3, 0.0), Vector2(0.3, 0.08), Vector2(0.17, 0.26), Vector2(0.08, 0.84),
		Vector2(-0.08, 0.84), Vector2(-0.17, 0.26), Vector2(-0.3, 0.08)])
	_piece(_extrude(prof, 3.0), Transform3D(Basis.IDENTITY, pos), col)

func _spool(pos: Vector3, r: float) -> void:
	var wood := Color(0.84, 0.60, 0.32)
	var rot := Basis(Vector3.RIGHT, PI * 0.5)
	for sz in [-0.42, 0.42]:
		_cyl(r, 0.08, Transform3D(rot, pos + Vector3(0, r, sz)), wood, 16)
	_cyl(r * 0.45, 0.8, Transform3D(rot, pos + Vector3(0, r, 0)), Color(0.12, 0.14, 0.16), 14)
	_solid(pos + Vector3(0, r, 0), Vector3(r * 2.0, r * 2.0, 0.9), "wood")

func _generator(pos: Vector3) -> void:
	_box(Vector3(2.4, 0.2, 1.1), pos + Vector3(0, 0.1, 0), Color(0.2, 0.22, 0.24))
	_box(Vector3(2.2, 1.2, 1.0), pos + Vector3(0, 0.8, 0), Color(0.96, 0.72, 0.12))
	_box(Vector3(0.7, 0.8, 1.02), pos + Vector3(-0.6, 0.75, 0), Color(0.86, 0.62, 0.08))
	for k in 6:
		_box(Vector3(0.04, 0.6, 0.02), pos + Vector3(0.2 + k * 0.12, 0.8, 0.51), Color(0.25, 0.25, 0.25))
	_cyl(0.07, 0.6, Transform3D(Basis.IDENTITY, pos + Vector3(0.8, 1.7, -0.2)), Color(0.3, 0.3, 0.32), 8)
	_solid(pos + Vector3(0, 0.7, 0), Vector3(2.4, 1.4, 1.1))

func _booth(pos: Vector3) -> void:
	_box(Vector3(2.0, 0.15, 2.0), pos + Vector3(0, 0.075, 0), C_CONC)
	_box(Vector3(1.8, 1.1, 1.8), pos + Vector3(0, 0.7, 0), Color(0.92, 0.92, 0.88))
	_box(Vector3(1.8, 0.9, 1.8), pos + Vector3(0, 1.7, 0), Color(0.55, 0.78, 0.92))          # vidrios
	for cx in [-0.88, 0.88]:
		for cz in [-0.88, 0.88]:
			_box(Vector3(0.08, 0.9, 0.08), pos + Vector3(cx, 1.7, cz), Color(0.2, 0.3, 0.45))
	_box(Vector3(2.3, 0.18, 2.3), pos + Vector3(0, 2.24, 0), Color(0.84, 0.24, 0.18))
	_box(Vector3(1.0, 0.25, 0.04), pos + Vector3(0, 1.0, 0.92), Color(0.96, 0.74, 0.12))
	_solid(pos + Vector3(0, 1.1, 0), Vector3(1.9, 2.2, 1.9))

func _lamp(pos: Vector3) -> void:
	var gray := Color(0.36, 0.40, 0.46)
	_cyl(0.08, 7.0, Transform3D(Basis.IDENTITY, pos + Vector3(0, 3.5, 0)), gray, 8)
	_box(Vector3(1.4, 0.08, 0.08), pos + Vector3(0.6, 6.9, 0), gray)
	_box(Vector3(0.7, 0.16, 0.36), pos + Vector3(1.2, 6.82, 0), Color(0.22, 0.24, 0.28))
	_box(Vector3(0.6, 0.04, 0.3), pos + Vector3(1.2, 6.72, 0), Color(1.0, 0.94, 0.66), self, false)

## Tambores vacíos apilados sobre un palé: blanco de ruido (un tiro los tira).
func _drums(x: float) -> void:
	var z := -1.3
	_pallet(Vector3(x, 0.0, z), 0.0)
	var cols := [Color(0.16, 0.38, 0.72), Color(0.86, 0.20, 0.14), Color(0.96, 0.74, 0.12)]
	for k in 3:
		drums.append(_drum(Vector3(x - 0.31 + k * 0.62 - (0.31 if k == 2 else 0.0), 0.15, z) if k < 2 else Vector3(x, 1.03, z), cols[k]))
	noise_target = Area3D.new()
	noise_target.collision_layer = CampaignTrap.TARGET_LAYER
	noise_target.collision_mask = 0
	noise_target.monitoring = false
	noise_target.set_meta("noise", "drums")
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.3, 1.95, 0.7)
	cs.shape = b
	noise_target.add_child(cs)
	noise_target.position = Vector3(x, 1.12, z)
	add_child(noise_target)

## El tiro los tira: el de arriba vuela, los de abajo ruedan. Devuelve la posición del ruido.
func knock_drums(from_dir: Vector3) -> Vector3:
	var p := noise_target.global_position if noise_target else Vector3.ZERO
	if noise_target:
		noise_target.collision_layer = 0
	var push := Vector3(signf(from_dir.x) if absf(from_dir.x) > 0.05 else -1.0, 0, 0)
	for k in drums.size():
		var dn := drums[k]
		var tw := create_tween().set_parallel(true)
		var to := dn.position + push * (1.6 + k * 0.9) + Vector3(0, -dn.position.y + 0.29, 0.3 * k)
		tw.tween_property(dn, "position", to, 0.7 + k * 0.15).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(dn, "rotation", Vector3(PI * 0.5, randf_range(-0.6, 0.6), 0), 0.5 + k * 0.1).set_trans(Tween.TRANS_QUAD)
	return p

## Ciudad de fondo (detrás del predio) y el edificio de Sombra con su azotea (z ≈ 300).
func _city() -> void:
	var cols := [Color(0.62, 0.70, 0.82), Color(0.86, 0.78, 0.64), Color(0.72, 0.80, 0.74), Color(0.90, 0.72, 0.62), Color(0.70, 0.66, 0.78)]
	var xs := [-120.0, -88.0, -64.0, -44.0, 50.0, 74.0, 100.0, 130.0]
	for k in xs.size():
		var h := 18.0 + float((k * 37) % 26)
		var w := 16.0 + float((k * 13) % 10)
		_tower_block(Vector3(xs[k], 0, -34.0 - float((k * 11) % 18)), Vector3(w, h, 14.0), cols[k % cols.size()])
	# edificio de Sombra: la mira está en el borde de su azotea
	_tower_block(Vector3(13.0, 0, 309.0), Vector3(26.0, 26.0, 18.0), Color(0.84, 0.80, 0.74))
	_box(Vector3(26.0, 0.9, 0.35), Vector3(13.0, 26.45, 300.1), Color(0.70, 0.66, 0.60))
	# árboles de la calle y del parque, a los costados de la línea de tiro (no tapan la mira)
	for k in 8:
		var sx := -1.0 if k % 2 == 0 else 1.0
		var tx := (-58.0 - (k / 2) * 17.0) if sx < 0.0 else (50.0 + (k / 2) * 15.0)
		_papercraft(["tree_poplar", "tree_round_lima", "tree_pine", "tree_round", "tree_autumn"][k % 5], Vector3(tx, 0, 24.0 + (k % 3) * 4.0), 6.0, 8.8)
	for k in 10:
		var tx := (-70.0 - k * 9.0) if k % 2 == 0 else (60.0 + k * 9.0)
		_papercraft(["tree_round", "tree_autumn", "tree_poplar", "tree_pine"][k % 4], Vector3(tx, 0, 90.0 + k * 18.0), 7.0, 10.3)

func _tower_block(base: Vector3, size: Vector3, col: Color) -> void:
	_box(size, base + Vector3(0, size.y * 0.5, 0), col)
	# bandas de ventanas por piso
	var y := 2.2
	while y < size.y - 1.5:
		_box(Vector3(size.x + 0.04, 1.1, size.z + 0.04), base + Vector3(0, y, 0), Color(0.30, 0.46, 0.62), self, false)
		y += 3.4
	_box(Vector3(size.x + 0.3, 0.5, size.z + 0.3), base + Vector3(0, size.y + 0.25, 0), col.darkened(0.25))
