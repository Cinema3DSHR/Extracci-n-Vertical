class_name ExploreMap
extends Node3D
## Piso S2 «Conexión / Mina» de Torre Alfa (primer nivel de prueba del modo explorable), según el plano del dueño.
## Todo son superficies planas lisas de color sólido tenue con sus aristas dibujadas (sin texturas, sin luces reales).
## Unidades: metros · x = oeste→este · z = norte→sur · y = arriba.
##
##   z=0  ┌ Taller ┬ Bombas ┬ Eléctrico ┬ Almacén ┐
##   z=6  ├─ puertas al corredor ───────────────────┤
##        │ Túnel (→S3) · NÚCLEO · Sala este (→S1)   │   (z 6..10; el núcleo baja hasta z=14)
##   z=10 │ Depósito │        │ Vestuarios            │
##   z=14 │ Manten.  │ Esc.O · Ascensor · Esc.E │ Control │ Seguridad
##   z=20 └──────────────────────────────────────────┘

const H := 3.4                       ## alto de los pisos
const T := 0.14                      ## grosor de las paredes (colisión; se ven como una superficie)
const W := 34.0
const D := 20.0
const DOOR_W := 1.5
const DOOR_H := 2.4

const C_FLOOR := Color(0.62, 0.64, 0.68)
const C_WALL := Color(0.90, 0.90, 0.88)
const C_CEIL := Color(0.96, 0.96, 0.95)
const C_STRIPE := Color(0.95, 0.80, 0.30)
const C_WOOD := Color(0.76, 0.62, 0.45)
const C_STEEL := Color(0.58, 0.63, 0.72)
const C_DARK := Color(0.36, 0.40, 0.48)
const C_GREEN := Color(0.52, 0.62, 0.52)
const C_BLUE := Color(0.50, 0.62, 0.78)

static var _shader: Shader
var rooms := {}                      ## nombre → Rect2 (x, z, ancho, largo) para la carga por celdas

static func box_mesh(size: Vector3, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	if _shader == null:
		_shader = load("res://systems/render/tech_color.gdshader")
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("base", color)
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if LinedBake.native_lines():
		var ln := LinedBake.lines_for(bm)
		if ln:
			var lm := MeshInstance3D.new()
			lm.mesh = ln
			lm.material_override = LinedBake.lines_material()
			lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(lm)
	return mi

func _solid(size: Vector3, pos: Vector3, color: Color, surface := "concrete") -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", surface)
	body.set_meta("thickness_cm", maxf(minf(size.x, minf(size.y, size.z)) * 100.0, 10.0))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	body.position = pos
	body.add_child(box_mesh(size, color))
	add_child(body)

func _deco(size: Vector3, pos: Vector3, color: Color) -> void:
	add_child(box_mesh(size, color, pos))

## Pared a lo largo de X en z fijo (con huecos de puerta: [centro_x, tipo]; tipo "" corrediza · "L" bloqueada · "-" abierta sin puerta).
func _wall_x(z: float, x0: float, x1: float, gaps := [], h := H) -> void:
	_wall(true, z, x0, x1, gaps, h)

func _wall_z(x: float, z0: float, z1: float, gaps := [], h := H) -> void:
	_wall(false, x, z0, z1, gaps, h)

func _wall(along_x: bool, fixed: float, a: float, b: float, gaps: Array, h: float) -> void:
	var cuts := []
	for g in gaps:
		cuts.append([float(g[0]) - DOOR_W * 0.5, float(g[0]) + DOOR_W * 0.5, str(g[1]) if g.size() > 1 else ""])
	cuts.sort_custom(func(p, q): return p[0] < q[0])
	var cur := a
	for c in cuts:
		_seg(along_x, fixed, cur, c[0], h, 0.0, h)
		cur = c[1]
		if c[2] != "-":
			var d := ExploreDoor.new()
			d.axis_x = along_x
			d.width = DOOR_W
			d.height = DOOR_H
			d.locked = c[2] == "L"
			d.position = Vector3((c[0] + c[1]) * 0.5, 0, fixed) if along_x else Vector3(fixed, 0, (c[0] + c[1]) * 0.5)
			add_child(d)
		_seg(along_x, fixed, c[0], c[1], h - DOOR_H, DOOR_H, h)        # dintel sobre la puerta
	_seg(along_x, fixed, cur, b, h, 0.0, h)

func _seg(along_x: bool, fixed: float, a: float, b: float, hgt: float, y0: float, _full: float) -> void:
	if b - a < 0.02 or hgt < 0.02:
		return
	var len := b - a
	var size := Vector3(len, hgt, T) if along_x else Vector3(T, hgt, len)
	var mid := (a + b) * 0.5
	var pos := Vector3(mid, y0 + hgt * 0.5, fixed) if along_x else Vector3(fixed, y0 + hgt * 0.5, mid)
	_solid(size, pos, C_WALL)

func _ready() -> void:
	_build_shell()
	_build_walls()
	_build_stairs()
	_build_props()
	_build_rooms_table()

func _build_shell() -> void:
	# piso de todo el nivel y techos (menos las cajas de escalera, que suben)
	_solid(Vector3(W, 0.2, D), Vector3(W * 0.5, -0.1, D * 0.5), C_FLOOR)
	for r in [Rect2(0, 0, 10, 20), Rect2(10, 0, 4, 14), Rect2(14, 0, 6, 20), Rect2(20, 0, 4, 14), Rect2(24, 0, 10, 20)]:
		_solid(Vector3(r.size.x, 0.2, r.size.y), Vector3(r.position.x + r.size.x * 0.5, H + 0.1, r.position.y + r.size.y * 0.5), C_CEIL)
	# línea amarilla de seguridad por el corredor central (como en el plano)
	_deco(Vector3(W - 2.0, 0.02, 0.18), Vector3(W * 0.5, 0.011, 8.0), C_STRIPE)
	_deco(Vector3(0.18, 0.02, 7.0), Vector3(17.0, 0.011, 10.5), C_STRIPE)
	# alfombra de pasillo en las salas de control
	_deco(Vector3(4.6, 0.02, 5.4), Vector3(26.5, 0.011, 17.0), Color(0.58, 0.64, 0.74))
	_deco(Vector3(4.6, 0.02, 5.4), Vector3(31.5, 0.011, 17.0), Color(0.58, 0.64, 0.74))

func _build_walls() -> void:
	# perímetro
	_wall_x(0.0, 0.0, W)
	_wall_x(D, 0.0, W)
	_wall_z(0.0, 0.0, D, [[8.0, "L"]])        # salida oeste → S3 (mina), bloqueada
	_wall_z(W, 0.0, D, [[8.0, "L"]])          # salida este → S1 (servicios), bloqueada
	# sala norte: cuatro cuartos con una puerta al corredor
	_wall_x(6.0, 0.0, W, [[5.0], [14.0], [21.0], [29.0]])
	for x in [10.0, 18.0, 24.0]:
		_wall_z(x, 0.0, 6.0)
	# túnel / núcleo / sala este: z 6..10 abierto de punta a punta; el núcleo baja hasta z=14
	_wall_x(10.0, 0.0, 10.0, [[5.0]])                  # túnel → depósito
	_wall_x(10.0, 24.0, W, [[29.0]])                   # sala este → vestuarios
	_wall_z(10.0, 10.0, 14.0)                          # depósito | núcleo
	_wall_z(24.0, 10.0, 14.0)                          # núcleo | vestuarios
	# fila sur: depósito / mantenimiento
	_wall_x(14.0, 0.0, 10.0)
	_wall_z(10.0, 14.0, D, [[17.0]], 7.0)              # mantenimiento ↔ escalera oeste
	# fila sur: núcleo → escalera O · ascensor · escalera E
	_wall_x(14.0, 10.0, 24.0, [[12.0], [17.0], [22.0]], 7.0)
	_wall_z(14.0, 14.0, D, [], 7.0)
	_wall_z(20.0, 14.0, D, [], 7.0)
	# fila sur: control / seguridad
	_wall_x(14.0, 24.0, W)
	_wall_z(24.0, 14.0, D, [[17.0]], 7.0)              # escalera este ↔ control
	_wall_z(29.0, 14.0, D, [[17.0]])                   # control ↔ seguridad

func _build_stairs() -> void:
	# dos escaleras hacia P1: rampa invisible para el cuerpo (suave) + peldaños dibujados. Arriba, una puerta bloqueada.
	for sx in [12.0, 22.0]:
		var run := 4.2
		var rise := 3.3
		var z0 := 14.6
		var len := sqrt(run * run + rise * rise)
		var ang := atan2(rise, run)
		var ramp := StaticBody3D.new()
		ramp.collision_layer = 1
		ramp.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.9, 0.2, len)
		cs.shape = bs
		ramp.add_child(cs)
		ramp.position = Vector3(sx, rise * 0.5 - 0.1, z0 + run * 0.5)
		ramp.rotation.x = ang
		add_child(ramp)
		var steps := 18
		for i in steps:
			var y := rise * (i + 1) / steps
			var z := z0 + run * (i + 0.5) / steps
			_deco(Vector3(1.9, 0.12, run / steps + 0.02), Vector3(sx, y - 0.06, z), C_BLUE if i % 2 == 0 else C_STEEL)
		# descanso arriba y barandas
		_solid(Vector3(3.6, 0.2, 1.2), Vector3(sx, rise - 0.1, z0 + run + 0.6), C_BLUE)
		_deco(Vector3(0.05, 0.9, run), Vector3(sx - 0.97, rise * 0.5 + 0.45, z0 + run * 0.5), C_STRIPE)
		_deco(Vector3(0.05, 0.9, run), Vector3(sx + 0.97, rise * 0.5 + 0.45, z0 + run * 0.5), C_STRIPE)
		# puerta bloqueada al nivel de arriba (no se abre hasta que exista P1)
		var door := ExploreDoor.new()
		door.axis_x = true
		door.width = DOOR_W
		door.height = DOOR_H
		door.locked = true
		door.position = Vector3(sx, rise, D - 0.08)
		add_child(door)
		_deco(Vector3(0.9, 0.18, 0.04), Vector3(sx, rise + 2.8, D - 0.1), C_STRIPE)     # cartel «P1»
	# ascensor (sin energía): cabina con puerta en el nicho al sur del vestíbulo
	_solid(Vector3(3.0, 3.2, 0.14), Vector3(17.0, 1.6, 19.2), C_DARK)
	_deco(Vector3(2.4, 2.3, 0.05), Vector3(17.0, 1.2, 19.1), C_STEEL)
	_deco(Vector3(0.1, 0.3, 0.06), Vector3(17.0, 2.7, 19.05), C_STRIPE)

func _build_props() -> void:
	# taller técnico: banco corrido y estantes
	_solid(Vector3(6.0, 0.9, 0.8), Vector3(5.0, 0.45, 0.6), C_WOOD, "wood")
	_solid(Vector3(0.9, 0.9, 2.2), Vector3(0.8, 0.45, 3.4), C_STEEL, "metal")
	# sala de bombas: tres tanques
	for i in 3:
		var tank := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.7
		cm.bottom_radius = 0.7
		cm.height = 2.4
		tank.mesh = cm
		_solid(Vector3(1.4, 2.4, 1.4), Vector3(11.5 + i * 2.4, 1.2, 1.6), C_GREEN, "metal")
	# cuarto eléctrico: tableros en la pared norte
	for i in 3:
		_solid(Vector3(1.0, 2.0, 0.4), Vector3(19.0 + i * 1.7, 1.0, 0.4), C_DARK, "metal")
	# almacén industrial: dos filas de estantes y cajas
	for i in 3:
		_solid(Vector3(0.7, 2.2, 3.6), Vector3(26.0 + i * 3.0, 1.1, 2.6), C_STEEL, "metal")
		_solid(Vector3(0.9, 0.9, 0.9), Vector3(26.6 + i * 3.0, 0.45, 5.0), C_WOOD, "wood")
	# núcleo: cuatro columnas y cajas de cobertura
	for p in [Vector3(13.0, 0, 7.0), Vector3(21.0, 0, 7.0), Vector3(13.0, 0, 13.0), Vector3(21.0, 0, 13.0)]:
		_solid(Vector3(0.6, H, 0.6), p + Vector3(0, H * 0.5, 0), C_DARK)
	_solid(Vector3(1.6, 1.0, 1.0), Vector3(17.0, 0.5, 12.0), C_WOOD, "wood")
	_solid(Vector3(1.0, 1.0, 1.0), Vector3(15.0, 0.5, 11.0), C_WOOD, "wood")
	# depósito de suministros: estantes
	for i in 2:
		_solid(Vector3(0.6, 2.0, 3.2), Vector3(2.0 + i * 3.4, 1.0, 12.0), C_STEEL, "metal")
	# mantenimiento mecánico: bancos
	_solid(Vector3(5.0, 0.9, 0.9), Vector3(4.0, 0.45, 15.0), C_WOOD, "wood")
	_solid(Vector3(0.9, 0.9, 3.0), Vector3(0.7, 0.45, 17.5), C_STEEL, "metal")
	# vestuarios: casilleros
	for i in 5:
		_solid(Vector3(0.9, 2.0, 0.5), Vector3(26.0 + i * 1.5, 1.0, 13.7), C_GREEN, "metal")
	# control / seguridad: escritorios y monitores
	_solid(Vector3(3.0, 0.8, 1.0), Vector3(26.5, 0.4, 19.2), C_WOOD, "wood")
	_deco(Vector3(0.9, 0.55, 0.06), Vector3(26.0, 1.15, 19.0), C_BLUE)
	_deco(Vector3(0.9, 0.55, 0.06), Vector3(27.2, 1.15, 19.0), C_BLUE)
	_solid(Vector3(3.6, 0.8, 1.0), Vector3(31.5, 0.4, 19.2), C_WOOD, "wood")
	for i in 3:
		_deco(Vector3(0.9, 0.55, 0.06), Vector3(30.2 + i * 1.2, 1.15, 19.0), C_BLUE)
	# luminarias (modeladas, sin iluminar)
	for p in [Vector3(5, H - 0.06, 8), Vector3(17, H - 0.06, 8), Vector3(29, H - 0.06, 8), Vector3(17, H - 0.06, 12), Vector3(5, H - 0.06, 3), Vector3(14, H - 0.06, 3), Vector3(21, H - 0.06, 3), Vector3(29, H - 0.06, 3), Vector3(5, H - 0.06, 12), Vector3(5, H - 0.06, 17), Vector3(29, H - 0.06, 12), Vector3(26.5, H - 0.06, 17), Vector3(31.5, H - 0.06, 17), Vector3(17, H - 0.06, 17)]:
		_deco(Vector3(1.6, 0.06, 0.4), p, Color(1, 1, 1))

func _build_rooms_table() -> void:
	rooms = {
		"Taller técnico": Rect2(0, 0, 10, 6), "Sala de bombas": Rect2(10, 0, 8, 6), "Cuarto eléctrico": Rect2(18, 0, 6, 6),
		"Almacén industrial": Rect2(24, 0, 10, 6), "Túnel de conexión": Rect2(0, 6, 10, 4), "Núcleo S2": Rect2(10, 6, 14, 8),
		"Sala este": Rect2(24, 6, 10, 4), "Depósito": Rect2(0, 10, 10, 4), "Vestuarios": Rect2(24, 10, 10, 4),
		"Mantenimiento": Rect2(0, 14, 10, 6), "Escalera O": Rect2(10, 14, 4, 6), "Ascensor": Rect2(14, 14, 6, 6),
		"Escalera E": Rect2(20, 14, 4, 6), "Control": Rect2(24, 14, 5, 6), "Seguridad": Rect2(29, 14, 5, 6),
	}
