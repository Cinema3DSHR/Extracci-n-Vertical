class_name LinedBake
extends RefCounted
## Versión «en línea» de los modelos, calculada UNA vez (tools/bake_lined.gd) y guardada en assets/lined/: sin texturas ni colores
## originales (un tono plano por pieza, con el mismo shader del estilo «Plano dibujado»), con las aristas ya dibujadas dentro
## del archivo. En el juego se cargan tal cual: no hay conversión al vuelo ni destello de color. Lo que lleva la marca
## `no_tech` no pasa por TechView.

const OUT := "res://assets/lined/"

static var _lines: ShaderMaterial

## Estilos de color del mapa (sólidos y tenues, sin luces: no cambian el costo de dibujo). «kinds»: tipo de pieza de la arquitectura;
## «props»: color de los objetos por familia (prefijo del nombre).
const STYLES := {
	"A": {"name": "Industrial sobrio",
		"default": Color(0.80, 0.81, 0.83),
		"kinds": {"floor": Color(0.62, 0.66, 0.72), "concrete_dark": Color(0.50, 0.53, 0.58), "concrete": Color(0.82, 0.82, 0.80), "wall_concrete": Color(0.85, 0.85, 0.83),
			"wall_metal_panel": Color(0.70, 0.74, 0.80), "steel": Color(0.58, 0.63, 0.72), "hazard": Color(0.95, 0.80, 0.30), "yellow": Color(0.93, 0.76, 0.25),
			"rubble": Color(0.72, 0.70, 0.66), "metal_panel": Color(0.68, 0.72, 0.78)},
		"props": {"sf_": Color(0.66, 0.72, 0.80), "crate_": Color(0.72, 0.58, 0.40), "shelf_": Color(0.58, 0.63, 0.72), "table_": Color(0.76, 0.62, 0.45), "cabinet": Color(0.62, 0.68, 0.64),
			"prop_": Color(0.62, 0.68, 0.64), "truck": Color(0.93, 0.76, 0.25), "sc_": Color(0.78, 0.68, 0.52), "fence": Color(0.55, 0.58, 0.62), "trash": Color(0.50, 0.58, 0.52)}},
	"E": {"name": "Industrial pintado (colores más fuertes)",
		"default": Color(0.62, 0.64, 0.68),
		"kinds": {"floor": Color(0.40, 0.42, 0.47), "concrete_dark": Color(0.30, 0.32, 0.37), "concrete": Color(0.70, 0.66, 0.60), "wall_concrete": Color(0.74, 0.70, 0.64),
			"wall_metal_panel": Color(0.62, 0.66, 0.74), "steel": Color(0.36, 0.42, 0.55), "hazard": Color(0.97, 0.72, 0.10), "yellow": Color(0.96, 0.70, 0.10),
			"rubble": Color(0.58, 0.55, 0.50), "metal_panel": Color(0.55, 0.60, 0.70)},
		"props": {"sf_": Color(0.52, 0.62, 0.78), "crate_": Color(0.78, 0.52, 0.28), "shelf_": Color(0.36, 0.42, 0.55), "table_": Color(0.80, 0.56, 0.32), "cabinet": Color(0.50, 0.60, 0.56),
			"prop_": Color(0.50, 0.60, 0.56), "truck": Color(0.97, 0.72, 0.10), "sc_": Color(0.82, 0.62, 0.36), "fence": Color(0.42, 0.46, 0.52), "trash": Color(0.36, 0.52, 0.44)}},
	"B": {"name": "Cálido arena y terracota",
		"default": Color(0.86, 0.82, 0.74),
		"kinds": {"floor": Color(0.74, 0.65, 0.56), "concrete_dark": Color(0.58, 0.50, 0.44), "concrete": Color(0.90, 0.85, 0.74), "wall_concrete": Color(0.92, 0.86, 0.74),
			"wall_metal_panel": Color(0.80, 0.72, 0.62), "steel": Color(0.62, 0.60, 0.58), "hazard": Color(0.92, 0.70, 0.22), "yellow": Color(0.90, 0.68, 0.20),
			"rubble": Color(0.78, 0.70, 0.60), "metal_panel": Color(0.76, 0.68, 0.58)},
		"props": {"sf_": Color(0.70, 0.66, 0.60), "crate_": Color(0.70, 0.50, 0.34), "shelf_": Color(0.60, 0.58, 0.56), "table_": Color(0.72, 0.54, 0.38), "cabinet": Color(0.66, 0.62, 0.52),
			"prop_": Color(0.66, 0.62, 0.52), "truck": Color(0.88, 0.60, 0.22), "sc_": Color(0.80, 0.68, 0.50), "fence": Color(0.58, 0.56, 0.54), "trash": Color(0.55, 0.52, 0.44)}},
	"C": {"name": "Laboratorio claro menta",
		"default": Color(0.86, 0.91, 0.89),
		"kinds": {"floor": Color(0.66, 0.76, 0.72), "concrete_dark": Color(0.52, 0.62, 0.60), "concrete": Color(0.88, 0.92, 0.90), "wall_concrete": Color(0.89, 0.94, 0.91),
			"wall_metal_panel": Color(0.74, 0.84, 0.82), "steel": Color(0.52, 0.66, 0.68), "hazard": Color(0.94, 0.78, 0.34), "yellow": Color(0.92, 0.76, 0.30),
			"rubble": Color(0.74, 0.78, 0.76), "metal_panel": Color(0.70, 0.80, 0.80)},
		"props": {"sf_": Color(0.58, 0.74, 0.76), "crate_": Color(0.78, 0.70, 0.54), "shelf_": Color(0.52, 0.66, 0.68), "table_": Color(0.82, 0.76, 0.62), "cabinet": Color(0.72, 0.84, 0.80),
			"prop_": Color(0.72, 0.84, 0.80), "truck": Color(0.92, 0.72, 0.30), "sc_": Color(0.80, 0.74, 0.60), "fence": Color(0.60, 0.70, 0.70), "trash": Color(0.56, 0.68, 0.64)}},
	"D": {"name": "Militar oliva",
		"default": Color(0.76, 0.78, 0.68),
		"kinds": {"floor": Color(0.54, 0.58, 0.49), "concrete_dark": Color(0.42, 0.46, 0.38), "concrete": Color(0.76, 0.78, 0.68), "wall_concrete": Color(0.77, 0.79, 0.69),
			"wall_metal_panel": Color(0.62, 0.66, 0.56), "steel": Color(0.48, 0.53, 0.45), "hazard": Color(0.92, 0.76, 0.28), "yellow": Color(0.90, 0.74, 0.26),
			"rubble": Color(0.66, 0.66, 0.58), "metal_panel": Color(0.58, 0.63, 0.53)},
		"props": {"sf_": Color(0.56, 0.62, 0.54), "crate_": Color(0.66, 0.52, 0.36), "shelf_": Color(0.50, 0.55, 0.47), "table_": Color(0.68, 0.54, 0.38), "cabinet": Color(0.56, 0.62, 0.50),
			"prop_": Color(0.56, 0.62, 0.50), "truck": Color(0.88, 0.72, 0.26), "sc_": Color(0.72, 0.64, 0.46), "fence": Color(0.50, 0.54, 0.48), "trash": Color(0.46, 0.52, 0.42)}},
}
static var style := "E"
static var floor_h := 4.5                ## alto de piso del mapa actual (lo fija TowerBuilder): las bandas del pintado se repiten por piso
static var painted := true              ## true: material con luz y sombra dibujadas (tech_paint); false: liso (tech_flat)
const PAINT_KIND := {"wall_concrete": 1, "wall_metal_panel": 1, "floor": 2}
const PAINT := {
	"wain": Color(0.27, 0.31, 0.40), "stripe": Color(0.96, 0.70, 0.10), "lamp": Color(1.0, 0.80, 0.52)}
## Objetos con varias partes de color (por nombre de superficie del modelo): carrocería, mástil metálico, ruedas…
const PROP_PARTS := {"truck_fork_lift": {
	"yellow": Color(0.98, 0.76, 0.10), "body": Color(0.52, 0.56, 0.60), "frame": Color(0.46, 0.50, 0.55),
	"frame2": Color(0.60, 0.63, 0.67), "tire": Color(0.13, 0.13, 0.15), "seat": Color(0.20, 0.20, 0.23)}}
static var lamp_floors: Array = []      ## x de las lámparas reales por piso (de los datos del mapa)
static var _mats := {}               ## clave → ShaderMaterial (una por tipo de pieza y estilo)

static func set_style(s: String) -> void:
	style = s
	for k in _mats:
		(_mats[k] as ShaderMaterial).set_shader_parameter("base_color", _color_for(str(k)))

## Fija los focos reales (una lista de x por piso): la luz pintada sale sólo de ahí.
static func set_lamps(per_floor: Array) -> void:
	lamp_floors = per_floor
	for k in _mats:
		_apply_lamps(_mats[k])

## Enciende/apaga la luz pintada de los focos (las bandas de color quedan; sólo se quita el brillo).
static func set_lights(on: bool) -> void:
	for k in _mats:
		(_mats[k] as ShaderMaterial).set_shader_parameter("strength", 1.0 if on else 0.0)

static func _apply_lamps(m: ShaderMaterial) -> void:
	if not painted:
		return
	m.set_shader_parameter("strength", 1.0 if bool(Settings.paint_lights) else 0.0)
	var a: Array = []
	var b: Array = []
	for i in 8:
		var xs: Array = lamp_floors[i] if i < lamp_floors.size() else []
		var v: Array = []
		for j in 6:
			v.append(float(xs[j]) if j < xs.size() else -999.0)
		a.append(Color(v[0], v[1], v[2], v[3]))
		b.append(Color(v[4], v[5], 0.0, 0.0))
	m.set_shader_parameter("lamp_a", PackedColorArray(a))
	m.set_shader_parameter("lamp_b", PackedColorArray(b))

static func _color_for(key: String) -> Color:
	var st: Dictionary = STYLES[style]
	if key.begins_with("p:"):
		var id := key.substr(2)
		if id.contains("#"):
			return PROP_PARTS[id.split("#")[0]].get(id.split("#")[1], st.default)
		for pre in (st.props as Dictionary):
			if id.begins_with(pre) or id.contains(pre):
				return st.props[pre]
		return st.default
	return (st.kinds as Dictionary).get(key, st.default)

## ¿La arquitectura se arma ya «en línea»? (no en pruebas sin pantalla: ahí no hay datos de malla para las aristas)
static func native_lines() -> bool:
	return DisplayServer.get_name() != "headless"

## Material liso de un tipo de pieza (floor, steel, concrete…) o de un objeto («p:<id>»). Vacío = genérico.
static func flat_material(kind := "") -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		if painted:
			m.shader = load("res://systems/render/tech_paint.gdshader")
			m.set_shader_parameter("paint", int(PAINT_KIND.get(kind, 0)))
			m.set_shader_parameter("wain_color", PAINT.wain)
			m.set_shader_parameter("stripe_color", PAINT.stripe)
			m.set_shader_parameter("lamp_color", PAINT.lamp)
			m.set_shader_parameter("floor_h", floor_h)
			_apply_lamps(m)
		else:
			m.shader = load("res://systems/render/tech_flat.gdshader")
		m.set_shader_parameter("base_color", _color_for(kind))
		_mats[kind] = m
	return _mats[kind]

## Pinta un objeto horneado (assets/lined/props) con el color de su familia.
static func paint_prop(root: Node, id: String) -> void:
	var m := flat_material("p:" + id)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Lineas" or (mi as MeshInstance3D).material_override == null:
			continue
		if PROP_PARTS.has(id) and (mi as MeshInstance3D).mesh != null:
			var me: Mesh = (mi as MeshInstance3D).mesh
			(mi as MeshInstance3D).material_override = null
			for sf in me.get_surface_count():
				(mi as MeshInstance3D).set_surface_override_material(sf, flat_material("p:%s#%s" % [id, me.surface_get_name(sf)]))
			continue
		if (mi as MeshInstance3D).material_override is ShaderMaterial:
			(mi as MeshInstance3D).material_override = m

static func lines_material() -> ShaderMaterial:
	if _lines == null:
		_lines = ShaderMaterial.new()
		_lines.shader = load("res://systems/render/tech_lines.gdshader")
	return _lines

## Estilo en línea para lo que arma el código (cajas, rieles, escaleras, lámparas…): relleno plano + aristas, una sola vez al
## crear el objeto. No toca lo que lleva la marca `no_tech` (efectos, sangre, anatomía, láser, detalles que conservan su color)
## ni lo que cuelga de un personaje, de la anatomía o de los efectos. Devuelve cuántas mallas pintó.
static func style_tree(root: Node) -> int:
	var n := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if _skip_node(node):
			continue
		for c in node.get_children():
			stack.append(c)
		if node is MultiMeshInstance3D:
			(node as MultiMeshInstance3D).material_override = flat_material()
			node.set_meta("no_tech", true)
			n += 1
		elif node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh == null or mi.skin != null:
				continue
			mi.material_override = flat_material()
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, null)
			mi.set_meta("no_tech", true)
			var ln := lines_for(mi.mesh) if native_lines() else null
			if ln:
				var lm := MeshInstance3D.new()
				lm.name = "Lineas"
				lm.mesh = ln
				lm.material_override = lines_material()
				lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				lm.extra_cull_margin = 0.5
				lm.set_meta("no_tech", true)
				mi.add_child(lm)
			n += 1
	return n

## Lo que no se pinta: marcado `no_tech`, personajes (CharacterBody3D), anatomía, balas, sangre, restos y el pool de efectos.
## (Se reconoce por nombre de clase para no depender de esos scripts: el horneador corre sin los autoloads.)
static func _skip_node(n: Node) -> bool:
	if n.has_meta("no_tech") or n is CharacterBody3D or n.name == "FxPool":
		return true
	var sc = n.get_script()
	return sc != null and str(sc.get_global_name()) in ["AnatomyBody", "Ballistics", "Blood", "Gibs"]

## Ruta de la versión en línea de un modelo (o "" si todavía no existe).
static func lined_path(kind: String, id: String) -> String:
	var p := OUT + kind + "/" + id + ".scn"
	return p if ResourceLoader.exists(p) else ""

## Color medio de un material (albedo × textura media): el tono que tendría el dibujo.
static func material_color(src: Material) -> Color:
	var col := Color(0.8, 0.8, 0.8)
	if src is StandardMaterial3D:
		var sm := src as StandardMaterial3D
		col = sm.albedo_color
		if sm.albedo_texture:
			var img := sm.albedo_texture.get_image()
			if img:
				if img.is_compressed():
					img.decompress()
				img.resize(8, 8)
				var acc := Color(0, 0, 0, 0)
				for y in 8:
					for x in 8:
						acc += img.get_pixel(x, y)
				acc /= 64.0
				col = Color(col.r * acc.r, col.g * acc.g, col.b * acc.b, col.a)
	return col

static func lines_for(mesh: Mesh) -> ArrayMesh:
	var edges := {}          # clave → [a, b, normal, usos]
	var q := func(v: Vector3) -> Vector3i: return Vector3i((v * 500.0).round())
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ii = arr[Mesh.ARRAY_INDEX]
		var idx: PackedInt32Array = ii if ii != null and (ii as PackedInt32Array).size() > 0 else PackedInt32Array(range(vv.size()))
		if idx.size() > 120000:
			continue                      # malla enorme: no vale la pena (no hay en el mapa)
		for t in range(0, idx.size() - 2, 3):
			var p := [vv[idx[t]], vv[idx[t + 1]], vv[idx[t + 2]]]
			var n: Vector3 = ((p[1] - p[0]) as Vector3).cross(p[2] - p[0])
			if n.length_squared() < 1e-12:
				continue
			n = n.normalized()
			for e in 3:
				var a: Vector3 = p[e]
				var b: Vector3 = p[(e + 1) % 3]
				var ka: Vector3i = q.call(a)
				var kb: Vector3i = q.call(b)
				var key := [ka, kb] if str(ka) < str(kb) else [kb, ka]
				var ks := str(key)
				if edges.has(ks):
					var ed: Array = edges[ks]
					ed[3] = int(ed[3]) + 1
					if absf((ed[2] as Vector3).dot(n)) < 0.9:
						ed[4] = true      # pliegue
				else:
					edges[ks] = [a, b, n, 1, false]
	var verts := PackedVector3Array()
	var custom := PackedFloat32Array()
	var ind := PackedInt32Array()
	for ks in edges:
		var ed: Array = edges[ks]
		if int(ed[3]) >= 2 and not ed[4]:
			continue                      # arista interna de una cara plana (diagonal de un rectángulo): no se dibuja
		var a: Vector3 = ed[0]
		var b: Vector3 = ed[1]
		var base := verts.size()
		for c in [[a, b, -1.0], [a, b, 1.0], [b, a, 1.0], [b, a, -1.0]]:
			verts.append(c[0])
			var o: Vector3 = c[1]
			custom.append_array([o.x, o.y, o.z, float(c[2])])
		ind.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	if verts.is_empty():
		return null
	var la := []
	la.resize(Mesh.ARRAY_MAX)
	la[Mesh.ARRAY_VERTEX] = verts
	la[Mesh.ARRAY_CUSTOM0] = custom
	la[Mesh.ARRAY_INDEX] = ind
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, la, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return am
