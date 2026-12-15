extends Node3D
## MAPA HACIENDA (casa abandonada + mina en la roca, cámara cenital). Una sola descripción, data/maps/hacienda.json (la misma que usa
## Blender en Cinema3DSHR/prerender/hacienda): de ella salen las COLISIONES, las PUERTAS VIVAS, los NPC y las bases A/B.
## Lo que se VE es el render de Blender visto desde arriba (vista ortográfica, 4 franjas de 21 × 48 m) del ESTILO elegido
## (luna / roja / fuego / amanecer), sin hojas de puerta: las hojas son vivas (hacienda_door.gd).
## La «red de luz» del mismo render (luz.webp) tiñe a los personajes y a las hojas según dónde estén (hacienda_luz.gd).
## Regla del dueño: nada de luces, sombras, niebla ni sombreado del motor en un mapa prerenderizado.
## Expone lo mismo que c90_map (build, rect, start, npcs, radius, baked, solids, set_focus) para que c90_game lo use tal cual.
## Sin class_name (paquete de código).

const DATA := "res://data/maps/hacienda.json"
const DIR := "res://assets/hacienda/"
const Door := preload("res://systems/interaction/hacienda_door.gd")
const Luz := preload("res://systems/map/hacienda_luz.gd")
const WORLD_LAYER := 1

var estilo := "luna"
var d: Dictionary
var rect := Rect2(0, 0, 84, 48)
var start := Vector3(31.25, 0, 45.25)
var npcs: Array = []
var doors: Array = []
var radius := 15.0
var baked := false
var has_bake := false
var solids := 0
var strips := 0

static func data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA))

func build() -> void:
	d = data()
	var r: Array = d.rect
	rect = Rect2(r[0], r[1], r[2], r[3])
	start = Vector3(float(d.inicio[0]), 0.0, float(d.inicio[1]))
	npcs = d.npc
	Luz.load_style(DIR + estilo + "/luz.webp", rect)
	_build_collisions()
	_build_floor()
	_build_doors()

func set_focus(_p: Vector3) -> void:
	pass                                   # el fondo son 4 franjas fijas: no hace falta cargar por círculo

func loaded_count() -> int:
	return strips

func _build_collisions() -> void:
	var sb := StaticBody3D.new()
	sb.name = "Colisiones"
	sb.collision_layer = WORLD_LAYER
	sb.collision_mask = 0
	sb.set_meta("surface", "concrete")
	add_child(sb)
	_box(sb, Transform3D(Basis.IDENTITY, Vector3(rect.get_center().x, -0.5, rect.get_center().y)), Vector3(rect.size.x + 8, 1.0, rect.size.y + 8))
	# bordes del mapa: nadie sale del rectángulo
	for e in [[rect.get_center().x, rect.position.y - 0.5, rect.size.x + 2, 1.0], [rect.get_center().x, rect.end.y + 0.5, rect.size.x + 2, 1.0],
			[rect.position.x - 0.5, rect.get_center().y, 1.0, rect.size.y + 2], [rect.end.x + 0.5, rect.get_center().y, 1.0, rect.size.y + 2]]:
		_box(sb, Transform3D(Basis.IDENTITY, Vector3(e[0], 1.5, e[1])), Vector3(e[2], 3.0, e[3]))
	for p in d.partes:
		if not bool(p.solid) or str(p.get("tag", "")) == "puerta":       # las hojas son vivas (hacienda_door)
			continue
		var t: Array = p.t
		var y0 := float(p.y0)
		var h := float(t[1])
		if y0 > 1.9:                                                     # dinteles, vigas: no frenan a nadie
			continue
		var c: Array = p.c
		var basis := Basis(Vector3.UP, -deg_to_rad(float(p.rot)))
		var origin := Vector3(float(c[0]), y0 + h * 0.5, float(c[1]))
		match str(p.s):
			"box":
				_box(sb, Transform3D(basis, origin), Vector3(maxf(float(t[0]), 0.1), h, maxf(float(t[2]), 0.1)))
			"cyl", "sph":
				var cs := CylinderShape3D.new()
				cs.radius = maxf(float(t[0]), float(t[2])) * 0.5
				cs.height = h
				var n := CollisionShape3D.new()
				n.shape = cs
				n.transform = Transform3D(basis, origin)
				sb.add_child(n)
				solids += 1

func _box(parent: Node, xf: Transform3D, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var n := CollisionShape3D.new()
	n.shape = box
	n.transform = xf
	parent.add_child(n)
	solids += 1

## Fondo: franjas ortográficas del render (arriba de la imagen = norte = −z). Opaco, sin luz, sin profundidad, se dibuja primero.
func _build_floor() -> void:
	var m = JSON.parse_string(FileAccess.get_file_as_string(DIR + estilo + "/manifiesto.json")) if FileAccess.file_exists(DIR + estilo + "/manifiesto.json") else null
	var n := int(m.orto_n) if m else 4
	for k in n:
		var pth := DIR + estilo + "/orto_%d.webp" % k
		if not ResourceLoader.exists(pth):
			continue
		var x0 := rect.position.x + rect.size.x * k / n
		var x1 := rect.position.x + rect.size.x * (k + 1) / n
		var mi := MeshInstance3D.new()
		mi.name = "Franja_%d" % k
		mi.mesh = _quad(x0, x1, rect.position.y, rect.end.y)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.render_priority = -128
		mat.disable_fog = true
		mat.disable_receive_shadows = true
		mat.albedo_texture = load(pth)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("no_tech", true)
		add_child(mi)
		strips += 1
	# alrededor del mapa: negro (si no, se ve el gris de fondo de c90_game al acercarse a un borde)
	var edge := MeshInstance3D.new()
	edge.name = "Borde"
	edge.mesh = _quad(rect.position.x - 40.0, rect.end.x + 40.0, rect.position.y - 40.0, rect.end.y + 40.0)
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.cull_mode = BaseMaterial3D.CULL_DISABLED
	em.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	em.render_priority = -128
	em.albedo_color = Color(0.01, 0.01, 0.012)
	edge.material_override = em
	edge.position.y = -0.02
	edge.set_meta("no_tech", true)
	add_child(edge)
	move_child(edge, 0)

func _quad(x0: float, x1: float, z0: float, z1: float) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

## Puertas vivas desde puertas[] del JSON. Doble hoja = dos puertas de medio ancho con la bisagra en cada extremo. Arrancada = sin hoja.
func _build_doors() -> void:
	for p in d.get("puertas", []):
		if str(p.get("estado", "")) == "arrancada":
			continue
		var c: Array = p.c
		var center := Vector3(float(c[0]), 0.0, float(c[1]))
		var rot := float(p.rumbo)
		var w := float(p.ancho)
		var hojas := int(p.get("hojas", 1))
		var axis := Basis(Vector3.UP, deg_to_rad(rot)).x
		var leaves := [[center, w, rot]] if hojas < 2 else [[center - axis * w * 0.25, w * 0.5, rot], [center + axis * w * 0.25, w * 0.5, rot + 180.0]]
		for lv in leaves:
			var dr = Door.new()
			dr.name = "Puerta_%d" % doors.size()
			add_child(dr)
			dr.setup_from(p, lv[0], float(lv[1]) - 0.04, float(lv[2]))
			doors.append(dr)
