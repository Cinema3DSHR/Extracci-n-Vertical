extends TowerBuilder
## Arma «Alfa Full»: el MISMO mapa que la Torre Alfa (hereda todo TowerBuilder: losas, paredes, huecos, escaleras,
## ascensor, cráter, cajas, enemigos, extracciones y TODAS las colisiones, sin cambiar un número) pero con imagen
## realista en lugar del estilo en línea:
##  * materiales PBR (texturas CC0 de Poly Haven: hormigón, chapa, acero pintado, óxido) con el shader alfa_surface
##    (oclusión de rincones, suciedad por altura, manchas que rompen el mosaico);
##  * luces reales: focos industriales con sombra, luz de alarma, sol sobre la azotea, cielo, niebla y brillo;
##  * decorado con sus texturas originales (galería Sweet Home 3D de Nexus, copiada en assets/alfa_full/props);
##  * capa de detalle SÓLO visual (AlfaFullDetail): columnas, vigas, tornillos, caños, bandejas, barandas, carteles…
##    nada de eso tiene colisión, así que el mapa se juega igual que la Torre Alfa.

const TEX := "res://assets/alfa_full/tex/%s/%s"
const PROPS := "res://assets/alfa_full/props/%s.glb"

var pbr := {}                    ## clave → ShaderMaterial (alfa_surface)
var lights: Array[Light3D] = []
var detail
const DetailS := preload("res://systems/map/alfa_full_detail.gd")
const BakeS := preload("res://systems/map/alfa_full_bake.gd")
var bake_view: Node3D

## Modos: `baked` = el mapa se dibuja con los mosaicos prerenderizados (AlfaFullBake): no se arma NINGUNA malla estática (sí
## todas las colisiones y los objetos vivos). `export_mode` = se arma el detalle completo para exportarlo a Blender.
var baked := false
var export_mode := false
var surf_defs := {}              ## clave de material → parámetros (para el exportador a Blender)

func build(d: Dictionary) -> void:
	BoxBatcher.plain = true
	BoxBatcher.skip_visuals = baked
	data = d
	graph = MapGraph.from_data(d)
	_make_materials()
	var fh := float(d.floor_h)
	_collect_lamps(d)
	for f in d.floors:
		var node := Node3D.new()
		node.name = "Piso%d" % f.id
		node.add_to_group("floor_%d" % f.id)
		add_child(node)
		floors_nodes.append(node)
		_build_floor(node, f, fh)
	_build_roof(d, d.floors.size() * fh)
	_build_ground(d)
	_build_ladders(d)
	_build_stairs(d)
	_build_crater(d)
	_build_elevator(d)
	_build_covers()
	if baked:
		_upgrade_loose(self)                 # cajas y objetos vivos conservan su imagen realista
		_strip_static_visuals()
		_cheapen_live_materials()
	else:
		_set_exterior(floors_nodes[floors_nodes.size() - 1])
		detail = DetailS.new()
		detail.builder = self
		detail.build_all()
		_set_exterior(floors_nodes[floors_nodes.size() - 1])
		_upgrade_loose(self)
	_build_environment()
	if baked:
		bake_view = BakeS.new()
		bake_view.name = "MosaicosPrerender"
		bake_view.set_meta("live", true)             # no es malla del mapa 3D: no se descarta
		add_child(bake_view)
		bake_view.build()
	BoxBatcher.plain = false
	BoxBatcher.skip_visuals = false

## Los velos de sectores (niebla de guerra) son VIVOS: se animan según dónde esté el jugador.
func _build_covers() -> void:
	super._build_covers()
	for id in covers:
		(covers[id] as Node).set_meta("live", true)

## ¿Es una malla ESTÁTICA (va en los mosaicos) o parte de algo vivo (se dibuja en Godot)? Vivos: cajas y puertas rompibles,
## actores, ascensor, plataformas móviles, zonas y recogibles (Area3D que no sea escalera de mano).
func is_static_visual(n: Node) -> bool:
	var p: Node = n
	while p != null and p != self:
		if p is Destructible or p is Actor or p is Elevator or p is AnimatableBody3D or p.has_meta("live"):
			return false
		if p is Area3D and not (p is Ladder):
			return false
		p = p.get_parent()
	return true

## Horneado: lo vivo (cajas, puertas, ascensor, plataformas) no necesita el shader PBR (ruido, suciedad, normales: caro en el
## teléfono). Se reemplaza por un material común con la misma textura y tinte, que se comparte entre todas las piezas.
func _cheapen_live_materials() -> void:
	var cache := {}
	for n in find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		var sm := gi.material_override as ShaderMaterial
		if sm == null or not sm.has_meta("pbr_key"):
			continue
		var key := str(sm.get_meta("pbr_key"))
		if not cache.has(key):
			var d: Dictionary = surf_defs.get(key, {})
			var m := StandardMaterial3D.new()
			var t: Array = d.get("tint", [1, 1, 1])
			m.albedo_color = Color(t[0], t[1], t[2])
			var path := TEX % [str(d.get("tex", "")), "diff.jpg"]
			if not ResourceLoader.exists(path):
				path = TEX % [str(d.get("tex", "")), "diff.png"]
			if ResourceLoader.exists(path):
				m.albedo_texture = load(path)
			m.uv1_scale = Vector3.ONE * float(d.get("uv", 1.0))
			m.roughness = 0.85
			m.metallic = 0.0
			cache[key] = m
		gi.material_override = cache[key]

## Modo horneado: lo que el armado dejó como imagen estática (escaleras de mano, lámparas, helicóptero…) ya está en los
## mosaicos; se liberan las mallas y las luces estáticas. Las colisiones y los objetos vivos no se tocan.
func _strip_static_visuals() -> void:
	var kill: Array[Node] = []
	for n in find_children("*", "", true, false):
		if n is GeometryInstance3D and is_static_visual(n):
			kill.append(n)
		elif n is Light3D and not (n is DirectionalLight3D) and is_static_visual(n):
			kill.append(n)
	for n in kill:
		if is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.queue_free()

# ---------------------------------------------------------------- materiales

## Material PBR del escenario. `tex` = carpeta de assets/alfa_full/tex (diff/nor/arm).
func surf(key: String, tex: String, tint := Color.WHITE, uv := 1.0, opts := {}) -> ShaderMaterial:
	if pbr.has(key):
		return pbr[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://systems/map/alfa_surface.gdshader")
	var diff := TEX % [tex, "diff.jpg"]
	if not ResourceLoader.exists(diff):
		diff = TEX % [tex, "diff.png"]
	m.set_shader_parameter("albedo_tex", load(diff))
	var ntex: String = opts.get("normal_from", tex)
	var atex: String = opts.get("arm_from", tex)
	m.set_shader_parameter("normal_tex", load(TEX % [ntex, "nor.jpg"]))
	m.set_shader_parameter("arm_tex", load(TEX % [atex, "arm.jpg"]))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("uv_scale", uv)
	m.set_shader_parameter("floor_h", float(data.get("floor_h", 4.5)))
	m.set_shader_parameter("slab", float(TorreAlfa.SLAB))
	for k in opts:
		if k not in ["normal_from", "arm_from"]:
			m.set_shader_parameter(k, opts[k])
	m.set_meta("pbr_key", key)
	surf_defs[key] = {"tex": tex, "tint": [tint.r, tint.g, tint.b], "uv": uv, "opts": opts.duplicate()}
	pbr[key] = m
	return m

func _make_materials() -> void:
	super._make_materials()
	var steel := {"normal_from": "painted_steel", "arm_from": "painted_steel", "metal_mul": 0.0, "metal_add": 0.0,
		"contact_ao": 0.15, "grime": 0.25, "mottle": 0.12}
	pbr.concrete = surf("concrete", "concrete_wall", Color(0.95, 0.93, 0.9), 0.75)
	pbr.concrete_struct = surf("concrete_struct", "concrete_struct", Color(0.92, 0.9, 0.87), 0.6)
	pbr.concrete_dark = surf("concrete_dark", "concrete_struct", Color(0.62, 0.62, 0.64), 0.6, {"grime": 0.1})
	pbr.floor = surf("floor", "concrete_floor", Color(0.92, 0.92, 0.92), 0.6)
	pbr.floor_garage = surf("floor_garage", "garage_floor", Color.WHITE, 0.5)
	pbr.metal_panel = surf("metal_panel", "metal_wall", Color(0.62, 0.68, 0.7), 0.9, {"metal_mul": 0.6, "rough_mul": 0.9})
	pbr.metal_plate = surf("metal_plate", "metal_plate", Color(0.85, 0.85, 0.85), 1.4, {"contact_ao": 0.2})
	pbr.hazard = surf("hazard", "hazard", Color.WHITE, 2.0, steel.merged({"grime": 0.35}))
	pbr.rubble = surf("rubble", "debris", Color(0.85, 0.82, 0.78), 1.2, {"contact_ao": 0.0, "grime": 0.0})
	pbr.steel = surf("steel", "painted_steel", Color(0.34, 0.36, 0.38), 1.5, steel)
	pbr.steel_blue = surf("steel_blue", "painted_steel", Color(0.22, 0.32, 0.46), 1.5, steel)
	pbr.yellow = surf("yellow", "painted_steel", Color(1.0, 0.74, 0.12), 1.5, steel)
	pbr.red = surf("red", "painted_steel", Color(0.75, 0.08, 0.05), 2.0, steel)
	pbr.green = surf("green", "painted_steel", Color(0.2, 0.36, 0.26), 1.5, steel)
	pbr.rust = surf("rust", "rust", Color.WHITE, 1.5, {"contact_ao": 0.1, "grime": 0.2})
	pbr.galv = surf("galv", "metal_wall", Color(0.75, 0.77, 0.78), 3.0, {"metal_mul": 0.0, "metal_add": 0.85, "rough_mul": 0.55, "contact_ao": 0.1, "grime": 0.15})
	pbr.wainscot = surf("wainscot", "painted_concrete", Color(0.46, 0.5, 0.48), 1.0, {"contact_ao": 0.3, "mottle": 0.1})
	pbr.plywood = surf("plywood", "plywood", Color.WHITE, 1.0, {"contact_ao": 0.1, "grime": 0.2})
	pbr.roof = surf("roof", "concrete_floor", Color(0.55, 0.55, 0.56), 0.5, {"contact_ao": 0.0, "grime": 0.3})
	pbr.dark = surf("dark", "painted_steel", Color(0.08, 0.08, 0.09), 2.0, steel)
	# materiales que el armado heredado usa directamente (rieles, plataforma móvil, helicóptero, rejillas)
	mats.steel = pbr.steel
	mats.hazard = pbr.hazard
	# helicóptero: pintura militar satinada y tren de aterrizaje en acero
	var heli := StandardMaterial3D.new()
	heli.albedo_color = Color(0.22, 0.25, 0.18)
	heli.albedo_texture = load(TEX % ["painted_steel", "diff.jpg"])
	heli.normal_enabled = true
	heli.normal_texture = load(TEX % ["painted_steel", "nor.jpg"])
	heli.normal_scale = 0.4
	heli.roughness = 0.45
	heli.metallic = 0.25
	heli.uv1_triplanar = true
	heli.uv1_scale = Vector3(0.6, 0.6, 0.6)
	mats.concrete = heli
	mats.lamp = _emissive(Color(1.0, 0.95, 0.86), 5.0)
	mats.red_light = _emissive(Color(1.0, 0.12, 0.05), 6.0)
	var gr := StandardMaterial3D.new()
	gr.albedo_texture = load(TEX % ["grate", "diff.jpg"])
	gr.normal_enabled = true
	gr.normal_texture = load(TEX % ["grate", "nor.jpg"])
	gr.roughness = 0.6
	gr.metallic = 0.5
	gr.uv1_scale = Vector3(1.5, 1.5, 1)
	mats.grating = gr

func _emissive(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	m.roughness = 0.3
	return m

## Mismas claves que usa TowerBuilder al armar un piso, con materiales PBR (iguales para todos los pisos: la luz es real).
func _use_floor(fi: int) -> void:
	cm = {
		"concrete": pbr.roof if fi >= data.floors.size() else pbr.concrete,
		"concrete_dark": pbr.concrete_dark,
		"floor": pbr.floor_garage if fi == 0 else pbr.floor,
		"metal_panel": pbr.metal_panel,
		"hazard": pbr.hazard,
		"rubble": pbr.rubble,
		"steel": pbr.steel,
		"yellow": pbr.yellow,
	}

# ---------------------------------------------------------------- luces

## Artefacto industrial colgante (carcasa de chapa, dos tubos, varillas) + foco real hacia abajo con sombra.
func _lamp(parent: Node3D, pos: Vector3, floor_i: int) -> void:
	var fix := Node3D.new()
	fix.name = "Lampara"
	fix.position = pos + Vector3(0, -0.1, 0)
	parent.add_child(fix)
	var housing := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(1.3, 0.09, 0.34)
	housing.mesh = hb
	housing.material_override = pbr.galv
	fix.add_child(housing)
	for dz in [-0.08, 0.08]:
		var tube := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.022
		cyl.bottom_radius = 0.022
		cyl.height = 1.2
		cyl.radial_segments = 8
		tube.mesh = cyl
		tube.rotation.z = PI * 0.5
		tube.position = Vector3(0, -0.065, dz)
		tube.material_override = mats.lamp
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fix.add_child(tube)
	for dx in [-0.5, 0.5]:
		var rod := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.012, 0.36, 0.012)
		rod.mesh = rb
		rod.position = Vector3(dx, 0.22, 0)
		rod.material_override = pbr.dark
		fix.add_child(rod)
	var sp := SpotLight3D.new()
	sp.name = "Foco"
	sp.position = Vector3(0, -0.12, 0.15)
	sp.rotation_degrees = Vector3(-90, 0, 0)
	sp.light_color = Color(1.0, 0.92, 0.8)
	sp.light_energy = 6.0
	sp.spot_range = 5.5
	sp.spot_angle = 68.0
	sp.spot_angle_attenuation = 0.75
	sp.spot_attenuation = 0.9
	sp.shadow_enabled = true
	sp.shadow_bias = 0.04
	sp.shadow_normal_bias = 1.2
	sp.light_specular = 0.6
	fix.add_child(sp)
	lights.append(sp)
	stats.lamps += 1

func _red_light(parent: Node3D, pos: Vector3) -> void:
	super._red_light(parent, pos)
	var om := OmniLight3D.new()
	om.position = pos + Vector3(0, 0, 0.25)
	om.light_color = Color(1.0, 0.15, 0.06)
	om.light_energy = 1.4
	om.omni_range = 3.0
	om.light_specular = 0.2
	parent.add_child(om)
	lights.append(om)

# ---------------------------------------------------------------- decorado y cajas con sus texturas originales

func _prop(parent: Node3D, id: String, pos: Vector3, scale: float, role: String) -> void:
	var path := PROPS % id
	if not ResourceLoader.exists(path):
		super._prop(parent, id, pos, scale, role)
		return
	if baked:
		_prop_collision_only(parent, path, pos, scale, role)
		return
	var n := (load(path) as PackedScene).instantiate() as Node3D
	n.set_meta("prop_id", id)
	if scale > 0.0:
		n.scale = Vector3.ONE * scale
	n.rotation.y = PI * 0.5 if id in ["truck_fork_lift", "crate_shipping_container"] else 0.0
	n.position = pos
	parent.add_child(n)
	n.set_meta("no_tech", true)
	stats.props += 1
	if role == "cover":
		var aabb := Destructible._aabb(n, Transform3D.IDENTITY)
		var sb := _static_body(parent, "metal")
		_shape(sb, pos + Vector3(0, aabb.size.y * 0.5 * n.scale.y, 0), Vector3(aabb.size.x * n.scale.x, aabb.size.y * n.scale.y, 1.0))
		n.add_to_group("perf_decorado")
	else:
		n.add_to_group("decor_%d" % (1 if id.begins_with("sf_") or id.begins_with("shelf") else 2))
		n.add_to_group("perf_decorado")

## Horneado: el decorado ya está en los mosaicos; sólo se arma la colisión de las coberturas (igual que sin hornear).
func _prop_collision_only(parent: Node3D, path: String, pos: Vector3, scale: float, role: String) -> void:
	stats.props += 1
	if role != "cover":
		return
	var n := (load(path) as PackedScene).instantiate() as Node3D
	var id := path.get_file().get_basename()
	if scale > 0.0:
		n.scale = Vector3.ONE * scale
	n.rotation.y = PI * 0.5 if id in ["truck_fork_lift", "crate_shipping_container"] else 0.0
	n.position = pos
	var aabb := Destructible._aabb(n, Transform3D.IDENTITY)       # mismas cuentas que sin hornear: colisión idéntica
	var sc := n.scale
	n.free()
	var sb := _static_body(parent, "metal")
	_shape(sb, pos + Vector3(0, aabb.size.y * 0.5 * sc.y, 0), Vector3(aabb.size.x * sc.x, aabb.size.y * sc.y, 1.0))

func _crate(parent: Node3D, x: float, y: float, kind: String, table: String, floor_i: int) -> void:
	super._crate(parent, x, y, kind, table, floor_i)
	var d := parent.get_child(parent.get_child_count() - 1) as Destructible
	if d == null or d.visual == null:
		return
	var model := str(CRATE_MODEL.get(kind, ""))
	var orig := PROPS % model.get_file().get_basename() if model != "" else ""
	if orig != "" and ResourceLoader.exists(orig) and kind != "crate_metal":
		var old := d.visual
		var n := (load(orig) as PackedScene).instantiate() as Node3D
		Destructible._fit(n, CRATE_SIZE.get(kind, Vector3(0.7, 0.6, 0.7)))
		d.add_child(n)
		d.visual = n
		old.queue_free()
	elif d.visual is MeshInstance3D:
		var mat: Material = pbr.green
		match kind:
			"suitcase": mat = pbr.dark
			"lab_case": mat = pbr.galv
			"barrel": mat = pbr.red
			"glass": return
		(d.visual as MeshInstance3D).material_override = mat
		for c in d.visual.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).material_override = mat

## Lo que arman otras clases con materiales simples (escaleras de mano, ascensor, puertas con tarjeta, tapas de cajas):
## se pasa a PBR según el color que traía. No toca personajes, armas, efectos ni lo marcado `no_tech`.
func _upgrade_loose(root: Node) -> void:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Actor or n.has_meta("no_tech") or n is WorldInteractables.Pickup:
			continue
		for c in n.get_children():
			stack.append(c)
		if n is GeometryInstance3D:
			var gi := n as GeometryInstance3D
			if gi.material_override is StandardMaterial3D:
				var sm := gi.material_override as StandardMaterial3D
				if sm.emission_enabled or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.albedo_texture != null:
					continue
				var c: Color = sm.albedo_color
				if c.r > 0.6 and c.g > 0.4 and c.b < 0.3:
					gi.material_override = pbr.yellow
				elif c.r > 0.5 and c.g < 0.25:
					gi.material_override = pbr.red
				else:
					gi.material_override = pbr.steel

# ---------------------------------------------------------------- ambiente

const EXTERIOR_LAYER := 2           ## capa de render del exterior (azotea, vereda): la única que recibe el sol

## Marca un subárbol como exterior: lo ilumina el sol además de las luces de siempre.
func _set_exterior(root: Node) -> void:
	for n in [root] + root.find_children("*", "VisualInstance3D", true, false):
		if n is VisualInstance3D and not (n is Light3D):
			(n as VisualInstance3D).layers |= EXTERIOR_LAYER

func _build_ground(d: Dictionary) -> void:
	var before := floors_nodes[0].get_child_count()
	super._build_ground(d)
	for k in range(before, floors_nodes[0].get_child_count()):
		_set_exterior(floors_nodes[0].get_child(k))

func _build_environment() -> void:
	if baked:
		_build_environment_baked()
		return
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.28, 0.4, 0.58)
	psm.sky_horizon_color = Color(0.66, 0.68, 0.7)
	psm.ground_horizon_color = Color(0.5, 0.5, 0.5)
	psm.ground_bottom_color = Color(0.2, 0.2, 0.2)
	psm.sun_angle_max = 20.0
	sky.sky_material = psm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.68)
	env.ambient_light_energy = 0.34
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color(0.42, 0.45, 0.5)
	env.fog_density = 0.006
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	world_env.environment = env
	add_child(world_env)
	# sol de la tarde desde atrás y arriba: ilumina la azotea y el helicóptero; el edificio tapa el interior
	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.light_energy = 1.6
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.light_cull_mask = EXTERIOR_LAYER
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	lights.append(sun)
	# relleno de rebote desde el frente (sin sombra): las caras que miran a la cámara no quedan negras
	var fill := DirectionalLight3D.new()
	fill.name = "Relleno"
	fill.light_color = Color(0.78, 0.84, 0.95)
	fill.light_energy = 0.32
	fill.light_specular = 0.08
	fill.rotation_degrees = Vector3(-18, 12, 0)
	fill.shadow_enabled = false
	add_child(fill)
	lights.append(fill)

## Mapa prerenderizado: la imagen ya trae su luz y su tono (Filmic/AgX de Blender), así que el motor NO vuelve a aplicar tono, brillo ni
## niebla (se vería lavado). Los actores se alumbran sólo con luz ambiente (sin luces ni sombras reales).
func _build_environment_baked() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color8(163, 173, 183)          # cielo del mosaico (muestreado)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.92, 0.95)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = false
	env.glow_enabled = false
	world_env.environment = env
	add_child(world_env)                                  # sin luces direccionales ni sombras: todo eso ya está en la imagen

## La configuración gráfica del juego (decorado, fondo) sigue valiendo; las luces de Alfa Full son siempre reales.
func apply_settings(player_floor: int) -> void:
	super.apply_settings(player_floor)
