class_name ExploreMap
extends Node3D
## Torre Alfa, dos niveles explorables: S2 «Conexión / Mina» (subsuelo) y P1 «Depósitos / Suministros» (arriba), según los planos
## del dueño. Todo son superficies planas lisas de color sólido tenue con aristas dibujadas (sin texturas, sin luces reales).
## Unidades: metros · x = oeste→este · z = norte→sur · y = arriba. El plano se dibuja en «unidades de plano» (34 × 20) y se escala.
##
## Planta (igual en ambos pisos; cambia lo que hay en cada cuarto):
##   z= 0 ┌ Norte 1 ┬ Norte 2 ┬ Norte 3 ┬ Norte 4 ┐
##   z= 6 ├─ puertas al corredor ───────────────┤
##        │ Corredor oeste · NÚCLEO · Corredor este   (z 6..10; el núcleo baja hasta z=14)
##   z=10 │ Oeste 1 │          │ Este 1
##   z=14 │ Oeste 2 │ Esc.O · Ascensor · Esc.E │ Este 2 │ Este 3
##   z=20 └──────────────────────────────────────┘
## Cada cuarto es una «celda»: sólo se dibujan la celda actual y las que se ven a través de sus puertas (carga por celdas).

const S := 1.7                       ## escala del plano a metros
const H := 4.2                       ## alto de cada piso (libre)
const FH := 4.4                      ## nivel del piso de arriba (P1)
const T := 0.16                      ## grosor de las paredes (colisión; se ven como una superficie)
const W := 34.0 * S
const D := 20.0 * S
const DOOR_W := 1.7
const DOOR_H := 2.7
const STAIR_RUN := 7.0
const STAIR_Z0 := 14.6 * S           ## comienzo de las escaleras (sur del núcleo)

const C_FLOOR_S := Color(0.60, 0.63, 0.68)
const C_FLOOR_P := Color(0.70, 0.67, 0.62)
const C_WALL_S := Color(0.88, 0.89, 0.89)
const C_WALL_P := Color(0.93, 0.91, 0.86)
const C_CEIL := Color(0.95, 0.95, 0.94)
const C_STRIPE := Color(0.95, 0.80, 0.30)
const C_WOOD := Color(0.76, 0.60, 0.42)
const C_WOOD2 := Color(0.62, 0.47, 0.33)
const C_STEEL := Color(0.58, 0.63, 0.72)
const C_DARK := Color(0.36, 0.40, 0.48)
const C_GREEN := Color(0.50, 0.62, 0.52)
const C_BLUE := Color(0.50, 0.62, 0.78)
const C_RED := Color(0.80, 0.42, 0.40)
const C_PLANT := Color(0.46, 0.64, 0.46)
const C_PAPER := Color(0.96, 0.95, 0.92)

const ROOMS := {
	# nombre: [x, z, ancho, largo] en unidades de plano
	"Taller técnico": [0, 0, 10, 6], "Sala de bombas": [10, 0, 8, 6], "Cuarto eléctrico": [18, 0, 6, 6], "Almacén industrial": [24, 0, 10, 6],
	"Túnel de conexión": [0, 6, 10, 4], "Núcleo": [10, 6, 14, 8], "Sala este": [24, 6, 10, 4],
	"Depósito": [0, 10, 10, 4], "Vestuarios": [24, 10, 10, 4], "Mantenimiento": [0, 14, 10, 6],
	"Escalera O": [10, 14, 4, 6], "Ascensor": [14, 14, 6, 6], "Escalera E": [20, 14, 4, 6], "Control": [24, 14, 5, 6], "Seguridad": [29, 14, 5, 6],
}
## Nombres de los cuartos en el piso de arriba (P1), mismas celdas.
const ROOMS_P1 := {
	"Taller técnico": "Depósito general A", "Sala de bombas": "Depósito general B", "Cuarto eléctrico": "Archivo", "Almacén industrial": "Oficina de logística",
	"Túnel de conexión": "Pasillo oeste", "Núcleo": "Recepción", "Sala este": "Pasillo este", "Depósito": "Suministros", "Vestuarios": "Comedor",
	"Mantenimiento": "Taller de empaque", "Escalera O": "Escalera O", "Ascensor": "Ascensor", "Escalera E": "Escalera E", "Control": "Sala de reuniones", "Seguridad": "Baños",
}

static var _shader: Shader
var cells := {}                      ## "nombre|piso" → {rect: Rect2, node: Node3D, floor: int, links: Array}
var door_rids: Array = []
var spawn_points := {}               ## piso → Array[Vector3] (puntos libres sugeridos)
var floor_y := [0.0, FH]
var _cur_floor := 0
var _cur_room := ""

static func box_mesh(size: Vector3, color: Color, pos := Vector3.ZERO, lines := true) -> MeshInstance3D:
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
	if lines and LinedBake.native_lines():
		var ln := LinedBake.lines_for(bm)
		if ln:
			var lm := MeshInstance3D.new()
			lm.mesh = ln
			lm.material_override = LinedBake.lines_material()
			lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(lm)
	return mi

# ------------------------------------------------------------------ utilidades de construcción

func _p(v: float) -> float:
	return v * S

func _cell_at(x: float, z: float, fl: int) -> Node3D:
	for k in cells:
		var c: Dictionary = cells[k]
		if int(c.floor) == fl and (c.rect as Rect2).has_point(Vector2(x, z)):
			return c.node
	return self

func _room_name_at(x: float, z: float, fl: int) -> String:
	for k in cells:
		var c: Dictionary = cells[k]
		if int(c.floor) == fl and (c.rect as Rect2).has_point(Vector2(x, z)):
			return str(c.name)
	return ""

func _solid(size: Vector3, pos: Vector3, color: Color, surface := "concrete", parent: Node = null, lines := true) -> void:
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
	body.add_child(box_mesh(size, color, Vector3.ZERO, lines))
	(parent if parent != null else self).add_child(body)

func _deco(size: Vector3, pos: Vector3, color: Color, parent: Node = null, lines := false) -> void:
	(parent if parent != null else self).add_child(box_mesh(size, color, pos, lines))

## Objeto de ambientación en (x, z) del piso `fl` (metros): entra en la celda que lo contiene (para la carga por celdas).
func _prop_node(x: float, z: float, fl: int) -> Node3D:
	return _cell_at(x, z, fl)

func _wall(fl: int, along_x: bool, fixed: float, a: float, b: float, gaps: Array, h := H) -> void:
	var cuts := []
	for g in gaps:
		cuts.append([_p(float(g[0])) - DOOR_W * 0.5, _p(float(g[0])) + DOOR_W * 0.5, str(g[1]) if g.size() > 1 else ""])
	cuts.sort_custom(func(p, q): return p[0] < q[0])
	var f := _p(fixed)
	var cur := _p(a)
	for c in cuts:
		_seg(fl, along_x, f, cur, c[0], h, 0.0)
		cur = c[1]
		if c[2] != "-":
			var d := ExploreDoor.new()
			d.axis_x = along_x
			d.width = DOOR_W
			d.height = DOOR_H
			d.locked = c[2] == "L"
			d.position = Vector3((c[0] + c[1]) * 0.5, floor_y[fl], f) if along_x else Vector3(f, floor_y[fl], (c[0] + c[1]) * 0.5)
			add_child(d)
			_doors.append({"node": d, "fl": fl, "x": d.position.x, "z": d.position.z, "ax": along_x})
		_seg(fl, along_x, f, c[0], c[1], H - DOOR_H, DOOR_H)
	_seg(fl, along_x, f, cur, _p(b), h, 0.0)

var _doors: Array = []

func _seg(fl: int, along_x: bool, f: float, a: float, b: float, hgt: float, y0: float) -> void:
	if b - a < 0.02 or hgt < 0.02:
		return
	var size := Vector3(b - a, hgt, T) if along_x else Vector3(T, hgt, b - a)
	var mid := (a + b) * 0.5
	var y: float = float(floor_y[fl]) + y0 + hgt * 0.5
	var pos := Vector3(mid, y, f) if along_x else Vector3(f, y, mid)
	_solid(size, pos, C_WALL_S if fl == 0 else C_WALL_P, "concrete", _walls_node[fl])

var _walls_node: Array = []

func _slab(y: float, color: Color, holes: Array, parent: Node, th := 0.2) -> void:
	var xs := [0.0, W]
	var zs := [0.0, D]
	for h in holes:
		var r: Rect2 = h
		xs.append_array([r.position.x, r.end.x])
		zs.append_array([r.position.y, r.end.y])
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var cx0: float = xs[i]
			var cx1: float = xs[i + 1]
			var cz0: float = zs[j]
			var cz1: float = zs[j + 1]
			if cx1 - cx0 < 0.01 or cz1 - cz0 < 0.01:
				continue
			var c := Vector2((cx0 + cx1) * 0.5, (cz0 + cz1) * 0.5)
			var inside := false
			for h in holes:
				if (h as Rect2).has_point(c):
					inside = true
			if not inside:
				_solid(Vector3(cx1 - cx0, th, cz1 - cz0), Vector3(c.x, y, c.y), color, "concrete", parent, false)

# ------------------------------------------------------------------ armado

func _ready() -> void:
	_build_cells()
	for fl in 2:
		var wn := Node3D.new()
		wn.name = "Muros_%d" % fl
		add_child(wn)
		_walls_node.append(wn)
	var holes := []
	for sx in [12.0, 22.0]:
		holes.append(Rect2(_p(sx) - 1.1, STAIR_Z0, 2.2, STAIR_RUN))
	# pisos y techos: el piso de P1 es el techo de S2 (con el hueco de las escaleras)
	_slab(-0.1, C_FLOOR_S, [], _walls_node[0])
	_slab(FH - 0.1, C_CEIL, holes, _walls_node[1])
	_slab(FH + H + 0.1, C_CEIL, [], _walls_node[1])
	for fl in 2:
		_build_walls(fl)
	_build_stairs()
	_build_floor_marks()
	for fl in 2:
		_build_props(fl)
	_build_links()

func _build_cells() -> void:
	for fl in 2:
		for name in ROOMS:
			var r: Array = ROOMS[name]
			var nm: String = name if fl == 0 else str(ROOMS_P1[name])
			var node := Node3D.new()
			node.name = "Celda_%s_%d" % [nm, fl]
			add_child(node)
			cells["%s|%d" % [nm, fl]] = {"name": nm, "floor": fl, "rect": Rect2(_p(float(r[0])), _p(float(r[1])), _p(float(r[2])), _p(float(r[3]))), "node": node, "links": []}

func _build_walls(fl: int) -> void:
	var lock := "L"
	_wall(fl, true, 0.0, 0.0, 34.0, [])
	_wall(fl, true, 20.0, 0.0, 34.0, [])
	_wall(fl, false, 0.0, 0.0, 20.0, [[8.0, lock]])         # salida oeste (S3 en el subsuelo)
	_wall(fl, false, 34.0, 0.0, 20.0, [[8.0, lock]])        # salida este (S1 en el subsuelo)
	_wall(fl, true, 6.0, 0.0, 34.0, [[5.0], [14.0], [21.0], [29.0]])
	for x in [10.0, 18.0, 24.0]:
		_wall(fl, false, x, 0.0, 6.0, [])
	_wall(fl, true, 10.0, 0.0, 10.0, [[5.0]])
	_wall(fl, true, 10.0, 24.0, 34.0, [[29.0]])
	_wall(fl, false, 10.0, 10.0, 14.0, [])
	_wall(fl, false, 24.0, 10.0, 14.0, [])
	_wall(fl, true, 14.0, 0.0, 10.0, [])
	var lobby_h := (FH + H) if fl == 0 else H
	_wall(fl, false, 10.0, 14.0, 20.0, [[17.0]], lobby_h)
	_wall(fl, true, 14.0, 10.0, 24.0, [[12.0], [17.0], [22.0]], lobby_h)
	_wall(fl, false, 14.0, 14.0, 20.0, [], lobby_h)
	_wall(fl, false, 20.0, 14.0, 20.0, [], lobby_h)
	_wall(fl, true, 14.0, 24.0, 34.0, [])
	_wall(fl, false, 24.0, 14.0, 20.0, [[17.0]], lobby_h)
	_wall(fl, false, 29.0, 14.0, 20.0, [[17.0]])

func _build_stairs() -> void:
	## Dos escaleras de S2 a P1: rampa para el cuerpo (suave) + peldaños dibujados + barandas. En P1 hay baranda alrededor del hueco.
	for sx in [12.0, 22.0]:
		var x := _p(sx)
		var run := STAIR_RUN
		var rise := FH
		var ang := atan2(rise, run)
		var len := sqrt(run * run + rise * rise)
		var ramp := StaticBody3D.new()
		ramp.collision_layer = 1
		ramp.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.0, 0.2, len)
		cs.shape = bs
		ramp.add_child(cs)
		ramp.position = Vector3(x, rise * 0.5 - 0.1, STAIR_Z0 + run * 0.5)
		ramp.rotation.x = -ang                       # sube hacia el sur (+z)
		_cell_at(x, STAIR_Z0 + 1.0, 0).add_child(ramp)
		var steps := 22
		for i in steps:
			var y := rise * (i + 1) / steps
			var z := STAIR_Z0 + run * (i + 0.5) / steps
			_deco(Vector3(2.0, 0.12, run / steps + 0.02), Vector3(x, y - 0.06, z), C_BLUE if i % 2 == 0 else C_STEEL, _cell_at(x, z, 0))
		for sd in [-1.0, 1.0]:
			_deco(Vector3(0.05, 1.0, run), Vector3(x + sd * 1.05, rise * 0.5 + 0.5, STAIR_Z0 + run * 0.5), C_STRIPE, _cell_at(x, STAIR_Z0 + 1.0, 0))
		# P1: barandas alrededor del hueco
		var pz := STAIR_Z0 + run * 0.5
		for sd in [-1.0, 1.0]:
			_deco(Vector3(0.06, 1.05, run + 0.2), Vector3(x + sd * 1.13, FH + 0.52, pz), C_STRIPE, _cell_at(x, pz, 1))
		_deco(Vector3(2.4, 1.05, 0.06), Vector3(x, FH + 0.52, STAIR_Z0 - 0.1), C_STRIPE, _cell_at(x, STAIR_Z0 - 0.1, 1))
	# ascensor (sin energía): cabina con puerta en el nicho al sur del vestíbulo, en los dos pisos
	for fl in 2:
		var y0: float = floor_y[fl]
		var ex := _p(17.0)
		var ez := D - 0.5
		_solid(Vector3(4.4, H - 0.2, 0.14), Vector3(ex, y0 + H * 0.5 - 0.1, ez), C_DARK, "metal", _cell_at(ex, ez - 1, fl))
		_deco(Vector3(3.2, 2.9, 0.05), Vector3(ex, y0 + 1.5, ez - 0.1), C_STEEL, _cell_at(ex, ez - 1, fl))
		_deco(Vector3(0.14, 0.4, 0.06), Vector3(ex, y0 + 3.2, ez - 0.12), C_STRIPE, _cell_at(ex, ez - 1, fl))

func _build_floor_marks() -> void:
	# línea amarilla de seguridad por el corredor central y color de piso distinto por cuarto
	for fl in 2:
		var y := float(floor_y[fl]) + 0.011
		_deco(Vector3(W - 3.0, 0.02, 0.22), Vector3(W * 0.5, y, _p(8.0)), C_STRIPE, _walls_node[fl])
		_deco(Vector3(0.22, 0.02, _p(7.0)), Vector3(_p(17.0), y, _p(10.5)), C_STRIPE, _walls_node[fl])
		for k in cells:
			var c: Dictionary = cells[k]
			if int(c.floor) != fl:
				continue
			var r: Rect2 = c.rect
			var tint := Color.from_hsv(fposmod(hash(str(c.name)) * 0.0137, 1.0), 0.07, 0.62 if fl == 0 else 0.7)
			_deco(Vector3(r.size.x - 0.5, 0.02, r.size.y - 0.5), Vector3(r.get_center().x, y + 0.002, r.get_center().y), tint, c.node)

func _build_links() -> void:
	# celdas vecinas: las que comparten una puerta (para dibujar la de atrás de la puerta antes de entrar)
	for dd in _doors:
		var d: Dictionary = dd
		var a := Vector2(d.x, d.z)
		var off := Vector2(0, 1.2) if bool(d.ax) else Vector2(1.2, 0)
		var n1 := _room_key(a + off, int(d.fl))
		var n2 := _room_key(a - off, int(d.fl))
		if n1 != "" and n2 != "" and n1 != n2:
			(cells[n1].links as Array).append(n2)
			(cells[n2].links as Array).append(n1)
	for sx in [12.0, 22.0, 17.0]:
		var a := _room_key(Vector2(_p(sx), _p(16.0)), 0)
		var b := _room_key(Vector2(_p(sx), _p(16.0)), 1)
		if a != "" and b != "":
			(cells[a].links as Array).append(b)
			(cells[b].links as Array).append(a)

func _room_key(p: Vector2, fl: int) -> String:
	for k in cells:
		var c: Dictionary = cells[k]
		if int(c.floor) == fl and (c.rect as Rect2).has_point(p):
			return k
	return ""

## Carga por celdas: dibuja la celda del jugador y las vecinas (por puertas y escaleras); las demás se ocultan.
func update_cells(player_pos: Vector3) -> void:
	var fl := 1 if player_pos.y > FH * 0.6 else 0
	var key := _room_key(Vector2(player_pos.x, player_pos.z), fl)
	if key == "" or key == _cur_room and fl == _cur_floor:
		return
	_cur_room = key
	_cur_floor = fl
	var show := {key: true}
	for n in cells[key].links:
		show[n] = true
		for m in cells[n].links:       # vecinas de las vecinas: sólo si la puerta está cerca (se ve a través de una puerta abierta)
			if player_pos.distance_to((cells[n].rect as Rect2).get_center().x * Vector3.RIGHT + (cells[n].rect as Rect2).get_center().y * Vector3.BACK) < 16.0:
				show[m] = true
	for k in cells:
		(cells[k].node as Node3D).visible = show.has(k)

func room_label(player_pos: Vector3) -> String:
	var fl := 1 if player_pos.y > FH * 0.6 else 0
	var n := _room_name_at(player_pos.x, player_pos.z, fl)
	return ("P1 · " if fl == 1 else "S2 · ") + n

func cells_visible() -> int:
	var n := 0
	for k in cells:
		if (cells[k].node as Node3D).visible:
			n += 1
	return n

# ------------------------------------------------------------------ ambientación

func _table(x: float, z: float, w: float, d: float, fl: int, color := C_WOOD, h := 0.78) -> void:
	var y := float(floor_y[fl])
	var par := _prop_node(x, z, fl)
	_solid(Vector3(w, 0.07, d), Vector3(x, y + h, z), color, "wood", par, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_deco(Vector3(0.07, h, 0.07), Vector3(x + sx * (w * 0.5 - 0.1), y + h * 0.5, z + sz * (d * 0.5 - 0.1)), C_DARK, par)

func _chair(x: float, z: float, fl: int, yaw := 0.0, color := C_BLUE) -> void:
	var y := float(floor_y[fl])
	var holder := Node3D.new()
	holder.position = Vector3(x, y, z)
	holder.rotation.y = yaw
	_prop_node(x, z, fl).add_child(holder)
	_deco(Vector3(0.44, 0.06, 0.44), Vector3(0, 0.46, 0), color, holder)
	_deco(Vector3(0.44, 0.5, 0.06), Vector3(0, 0.74, -0.2), color, holder)          # respaldo hacia atrás (−Z local)
	_deco(Vector3(0.06, 0.44, 0.06), Vector3(0, 0.22, 0), C_DARK, holder)
	_deco(Vector3(0.4, 0.04, 0.04), Vector3(0, 0.02, 0), C_DARK, holder)

func _desk_pc(x: float, z: float, fl: int, yaw := 0.0) -> void:
	var y := float(floor_y[fl])
	var holder := Node3D.new()
	holder.position = Vector3(x, y, z)
	holder.rotation.y = yaw
	var par := _prop_node(x, z, fl)
	par.add_child(holder)
	_solid(Vector3(1.6, 0.06, 0.8), Vector3(x, y + 0.76, z), C_WOOD, "wood", par, false)
	_deco(Vector3(0.06, 0.76, 0.7), Vector3(0, 0.38, 0), C_DARK, holder)
	# pantalla orientada hacia la silla (+Z local es el frente del escritorio donde se sienta la persona)
	_deco(Vector3(0.52, 0.34, 0.03), Vector3(0, 0.99, -0.12), C_DARK, holder)
	_deco(Vector3(0.46, 0.28, 0.02), Vector3(0, 0.99, -0.105), C_BLUE, holder)
	_deco(Vector3(0.05, 0.14, 0.05), Vector3(0, 0.86, -0.12), C_DARK, holder)
	_deco(Vector3(0.4, 0.02, 0.14), Vector3(0, 0.80, 0.18), C_PAPER, holder)          # teclado
	_chair(x + sin(yaw) * 0.95, z + cos(yaw) * 0.95, fl, yaw + PI)

func _shelf(x: float, z: float, len: float, fl: int, along_x := true, color := C_STEEL, boxes := true) -> void:
	var y := float(floor_y[fl])
	var par := _prop_node(x, z, fl)
	var size := Vector3(len, 2.3, 0.6) if along_x else Vector3(0.6, 2.3, len)
	_solid(size, Vector3(x, y + 1.15, z), color, "metal", par)
	if boxes:
		var n := int(len / 0.8)
		for i in n:
			for lv in 3:
				var o := (i - (n - 1) * 0.5) * 0.8
				var bp := Vector3(x + (o if along_x else 0.0), y + 0.4 + lv * 0.72, z + (0.0 if along_x else o))
				_deco(Vector3(0.55 if along_x else 0.5, 0.4, 0.5 if along_x else 0.55), bp + (Vector3(0, 0, 0.0)), C_WOOD if (i + lv) % 2 == 0 else C_WOOD2, par)

func _crates(x: float, z: float, fl: int, n := 3) -> void:
	var y := float(floor_y[fl])
	var par := _prop_node(x, z, fl)
	for i in n:
		var o := Vector3((i % 2) * 1.05, 0, (i / 2) * 0.0)
		_solid(Vector3(1.0, 0.9, 1.0), Vector3(x + o.x, y + 0.45, z), C_WOOD if i % 2 == 0 else C_WOOD2, "wood", par)
	if n >= 3:
		_solid(Vector3(0.9, 0.8, 0.9), Vector3(x + 0.5, y + 1.3, z), C_WOOD2, "wood", par)

func _pallet(x: float, z: float, fl: int) -> void:
	var y := float(floor_y[fl])
	var par := _prop_node(x, z, fl)
	_solid(Vector3(1.2, 0.14, 1.0), Vector3(x, y + 0.07, z), C_WOOD2, "wood", par, false)
	_solid(Vector3(1.0, 1.0, 0.8), Vector3(x, y + 0.64, z), C_WOOD, "wood", par)

func _lockers(x: float, z: float, n: int, fl: int, along_x := true) -> void:
	var y := float(floor_y[fl])
	var par := _prop_node(x, z, fl)
	for i in n:
		var o := (i - (n - 1) * 0.5) * 0.7
		var p := Vector3(x + (o if along_x else 0.0), y + 1.0, z + (0.0 if along_x else o))
		_solid(Vector3(0.62 if along_x else 0.5, 2.0, 0.5 if along_x else 0.62), p, C_GREEN if i % 2 == 0 else C_BLUE, "metal", par, false)
		var fx := Vector3(0.0, 0.0, 0.26) if along_x else Vector3(0.26, 0.0, 0.0)
		_deco(Vector3(0.5, 0.012, 0.012) if along_x else Vector3(0.012, 0.012, 0.5), p + Vector3(0, 0.2, 0) + fx, C_DARK, par)

func _tank(x: float, z: float, fl: int, r := 0.8, h := 3.0, color := C_GREEN) -> void:
	var y := float(floor_y[fl])
	var par := _prop_node(x, z, fl)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = Vector3(x, y + h * 0.5, z)
	body.set_meta("surface", "metal")
	body.set_meta("thickness_cm", 30.0)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = r
	cy.height = h
	cs.shape = cy
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	var m := ShaderMaterial.new()
	m.shader = load("res://systems/render/tech_color.gdshader")
	m.set_shader_parameter("base", color)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)
	par.add_child(body)
	for k in 2:
		_deco(Vector3(r * 2.1, 0.08, r * 2.1), Vector3(x, y + h * (0.25 + 0.5 * k), z), C_DARK, par)

func _pipe(x0: float, z0: float, x1: float, z1: float, y: float, fl: int, color := C_STRIPE, th := 0.14) -> void:
	var par := _prop_node((x0 + x1) * 0.5, (z0 + z1) * 0.5, fl)
	var size := Vector3(absf(x1 - x0) + th, th, th) if absf(x1 - x0) > absf(z1 - z0) else Vector3(th, th, absf(z1 - z0) + th)
	_deco(size, Vector3((x0 + x1) * 0.5, float(floor_y[fl]) + y, (z0 + z1) * 0.5), color, par)

func _column(x: float, z: float, fl: int) -> void:
	_solid(Vector3(0.7, H, 0.7), Vector3(x, float(floor_y[fl]) + H * 0.5, z), C_DARK, "concrete", _prop_node(x, z, fl))
	_deco(Vector3(0.74, 0.5, 0.74), Vector3(x, float(floor_y[fl]) + 0.25, z), C_STRIPE, _prop_node(x, z, fl))

func _plant(x: float, z: float, fl: int) -> void:
	var y := float(floor_y[fl])
	var par := _prop_node(x, z, fl)
	_solid(Vector3(0.6, 0.5, 0.6), Vector3(x, y + 0.25, z), C_WOOD2, "wood", par, false)
	_deco(Vector3(0.5, 0.9, 0.5), Vector3(x, y + 0.95, z), C_PLANT, par)
	_deco(Vector3(0.3, 0.6, 0.3), Vector3(x, y + 1.6, z), C_PLANT, par)

func _panel(x: float, z: float, fl: int, yaw := 0.0, color := C_DARK) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(x, float(floor_y[fl]), z)
	holder.rotation.y = yaw
	_prop_node(x, z, fl).add_child(holder)
	_deco(Vector3(1.0, 2.0, 0.35), Vector3(0, 1.0, 0), color, holder)
	_deco(Vector3(0.8, 0.5, 0.03), Vector3(0, 1.45, 0.19), C_BLUE, holder)
	for i in 3:
		_deco(Vector3(0.12, 0.12, 0.03), Vector3(-0.25 + i * 0.25, 1.0, 0.19), C_RED if i == 1 else C_GREEN, holder)

func _light(x: float, z: float, fl: int, len := 1.8) -> void:
	_deco(Vector3(len, 0.06, 0.4), Vector3(x, float(floor_y[fl]) + H - 0.06, z), Color(1, 1, 1), _prop_node(x, z, fl))
	_deco(Vector3(len + 0.1, 0.02, 0.5), Vector3(x, float(floor_y[fl]) + H - 0.02, z), C_DARK, _prop_node(x, z, fl))

func _sign(x: float, z: float, y: float, fl: int, w := 1.6, yaw := 0.0, color := C_STRIPE) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(x, float(floor_y[fl]) + y, z)
	holder.rotation.y = yaw
	_prop_node(x, z, fl).add_child(holder)
	_deco(Vector3(w, 0.35, 0.04), Vector3.ZERO, color, holder)
	_deco(Vector3(w - 0.2, 0.05, 0.045), Vector3(0, 0.05, 0), C_DARK, holder)
	_deco(Vector3(w - 0.5, 0.05, 0.045), Vector3(0, -0.07, 0), C_DARK, holder)

func _build_props(fl: int) -> void:
	var P := func(v: float) -> float: return v * S
	# luminarias (modeladas, sin iluminar) por todo el piso
	for p in [[5, 3], [14, 3], [21, 3], [29, 3], [3, 8], [10, 8], [17, 8], [24, 8], [31, 8], [17, 12], [14, 11], [20, 11], [5, 12], [29, 12], [5, 17], [26.5, 17], [31.5, 17], [17, 17], [12, 17], [22, 17]]:
		_light(P.call(float(p[0])), P.call(float(p[1])), fl)
	# columnas del núcleo
	for c in [[13, 7.2], [21, 7.2], [13, 12.8], [21, 12.8]]:
		_column(P.call(float(c[0])), P.call(float(c[1])), fl)
	if fl == 0:
		_props_s2(P)
	else:
		_props_p1(P)

func _props_s2(P: Callable) -> void:
	var f := 0
	# Taller técnico: banco corrido, mesa central con taburetes, tablero de herramientas y estantes
	_table(P.call(5.0), P.call(1.0), 8.5, 1.0, f, C_WOOD2, 0.95)
	_table(P.call(5.0), P.call(3.0), 3.2, 1.6, f)
	for i in 4:
		_chair(P.call(5.0) - 1.2 + i * 0.8, P.call(3.0) + 1.2, f, PI, C_RED)
	_shelf(P.call(0.5), P.call(3.5), 5.0, f, false)
	_panel(P.call(9.2), P.call(3.0), f, -PI * 0.5)
	_sign(P.call(5.0), 0.16, 3.0, f, 3.0)
	# Sala de bombas: tanques, tuberías por el techo y paneles
	for i in 3:
		_tank(P.call(11.5) + i * 3.4, P.call(2.2), f, 1.0, 3.6, C_GREEN if i != 1 else C_BLUE)
	_pipe(P.call(10.5), P.call(0.6), P.call(17.5), P.call(0.6), 3.4, f)
	_pipe(P.call(11.5), P.call(0.6), P.call(11.5), P.call(5.5), 3.7, f, C_STEEL)
	_pipe(P.call(10.2), P.call(5.0), P.call(17.8), P.call(5.0), 0.3, f, C_STRIPE, 0.2)
	_panel(P.call(16.8), P.call(5.6) - 0.3, f, PI)
	_sign(P.call(14.0), 0.16, 3.0, f, 2.6)
	# Cuarto eléctrico: tableros en dos paredes, escalerilla de cables y franja de peligro
	for i in 4:
		_panel(P.call(18.7) + i * 1.5, 0.4, f)
	_pipe(P.call(18.5), P.call(0.9), P.call(23.5), P.call(0.9), 3.5, f, C_DARK, 0.4)
	_deco(Vector3(5.2, 0.02, 0.5), Vector3(P.call(21.0), 0.012, 2.2), C_STRIPE, _prop_node(P.call(21.0), 2.2, f))
	_panel(P.call(23.6), P.call(3.0), f, -PI * 0.5)
	# Almacén industrial: estantes en hileras, pallets y cajas (con pasillos)
	for i in 3:
		_shelf(P.call(25.2) + i * 3.4, P.call(2.2), 5.4, f, false)
	_pallet(P.call(32.2), P.call(1.2), f)
	_pallet(P.call(32.2), P.call(3.2), f)
	_crates(P.call(25.0), P.call(5.5), f, 3)
	_crates(P.call(30.0), P.call(5.5), f, 2)
	# Túnel de conexión: tuberías a lo largo, escalerilla de cables y avisos
	_pipe(1.0, P.call(6.5), P.call(9.8), P.call(6.5), 3.2, f)
	_pipe(1.0, P.call(9.4), P.call(9.8), P.call(9.4), 3.4, f, C_STEEL)
	_pipe(1.0, P.call(6.4), P.call(9.8), P.call(6.4), 0.5, f, C_DARK, 0.3)
	_sign(P.call(1.5), P.call(8.0), 3.0, f, 2.0, PI * 0.5)
	# Núcleo: mostrador de información, bancos, plantas y cajas de cobertura
	_table(P.call(17.0), P.call(9.4), 3.4, 1.0, f, C_WOOD2, 1.05)
	_desk_pc(P.call(17.0), P.call(9.0), f, PI)
	for sx in [-1.0, 1.0]:
		_table(P.call(17.0) + sx * 4.4, P.call(11.8), 2.0, 0.6, f, C_WOOD, 0.45)
	_plant(P.call(11.0), P.call(12.2), f)
	_plant(P.call(23.0), P.call(12.2), f)
	_crates(P.call(14.0), P.call(10.3), f, 2)
	_sign(P.call(17.0), P.call(6.0) + 0.16, 3.0, f, 3.2, 0.0)
	# Depósito de suministros: estantes
	for i in 2:
		_shelf(P.call(2.0) + i * 4.4, P.call(12.0), 5.0, f, false)
	_crates(P.call(8.8), P.call(13.2), f, 2)
	# Mantenimiento mecánico: tornos y banco
	_table(P.call(4.0), P.call(15.0), 8.0, 1.0, f, C_WOOD2, 0.95)
	for i in 2:
		_solid(Vector3(1.6, 1.3, 1.1), Vector3(P.call(2.5) + i * 4.0, 0.65, P.call(18.5)), C_STEEL, "metal", _prop_node(P.call(2.5) + i * 4.0, P.call(18.5), f))
		_deco(Vector3(0.5, 0.5, 0.5), Vector3(P.call(2.5) + i * 4.0, 1.5, P.call(18.5)), C_RED, _prop_node(P.call(2.5) + i * 4.0, P.call(18.5), f))
	_shelf(P.call(0.5), P.call(16.5), 5.0, f, false)
	# Vestuarios: casilleros y bancos con sillas
	_lockers(P.call(29.0), P.call(13.7), 9, f)
	_table(P.call(29.0), P.call(11.6), 6.0, 0.55, f, C_WOOD, 0.45)
	_lockers(P.call(24.4), P.call(12.0), 4, f, false)
	# Control y Seguridad: escritorios con pantallas y silla enfrentadas
	_desk_pc(P.call(26.5), P.call(19.0), f, 0.0)
	_desk_pc(P.call(26.5), P.call(16.0), f, PI)
	for i in 3:
		_desk_pc(P.call(30.0) + i * 1.8, P.call(19.0), f, 0.0)
	_table(P.call(31.5), P.call(15.4), 3.4, 0.9, f, C_WOOD2, 0.78)
	_plant(P.call(33.4), P.call(14.6), f)

func _props_p1(P: Callable) -> void:
	var f := 1
	# Depósito general A y B: estanterías en filas, pallets y montacargas
	for i in 3:
		_shelf(P.call(2.0) + i * 2.9, P.call(2.8), 6.0, f, false)
	_pallet(P.call(8.0), P.call(1.3), f)
	_pallet(P.call(8.0), P.call(4.6), f)
	for i in 3:
		_shelf(P.call(11.5) + i * 2.8, P.call(2.8), 6.0, f, false)
	_crates(P.call(17.0), P.call(1.2), f, 3)
	_crates(P.call(16.4), P.call(4.8), f, 2)
	# Archivo: estantes pegados a la pared
	for i in 2:
		_shelf(P.call(19.0) + i * 2.8, P.call(0.9), 3.0, f, true, C_WOOD2, false)
	_table(P.call(21.0), P.call(3.4), 3.0, 1.0, f)
	_chair(P.call(21.0), P.call(3.4) + 0.9, f, PI)
	# Oficina de logística: escritorios en dos filas con sillas
	for i in 3:
		_desk_pc(P.call(25.4) + i * 2.8, P.call(1.8), f, 0.0)
		_desk_pc(P.call(25.4) + i * 2.8, P.call(4.6), f, PI)
	_plant(P.call(33.4), P.call(0.8), f)
	# Pasillos: bancos y avisos
	_table(P.call(5.0), P.call(9.4), 4.0, 0.6, f, C_WOOD, 0.45)
	_sign(P.call(1.5), P.call(8.0), 3.0, f, 2.0, PI * 0.5)
	_sign(P.call(32.5), P.call(8.0), 3.0, f, 2.0, -PI * 0.5)
	# Recepción (núcleo): mostrador curvo de cajas, sillones, plantas y cartel
	_table(P.call(17.0), P.call(9.2), 5.0, 1.0, f, C_WOOD2, 1.05)
	_desk_pc(P.call(17.0), P.call(8.7), f, PI)
	for sx in [-1.0, 1.0]:
		_table(P.call(17.0) + sx * 5.0, P.call(11.8), 2.0, 0.7, f, C_WOOD, 0.45)
		_chair(P.call(17.0) + sx * 5.0 - 1.0, P.call(11.8), f, PI * 0.5 * sx, C_RED)
		_chair(P.call(17.0) + sx * 5.0 + 1.0, P.call(11.8), f, -PI * 0.5 * sx, C_RED)
		_plant(P.call(17.0) + sx * 6.4, P.call(7.4), f)
	_sign(P.call(17.0), P.call(6.0) + 0.16, 3.2, f, 3.6, 0.0)
	# Suministros: estantes
	for i in 2:
		_shelf(P.call(2.0) + i * 4.4, P.call(12.0), 5.0, f, false)
	# Comedor (vestuarios): mesas con sillas y máquina expendedora
	for i in 3:
		_table(P.call(26.5) + i * 3.0, P.call(12.0), 2.2, 1.0, f)
		_chair(P.call(26.5) + i * 3.0, P.call(12.0) - 1.0, f, 0.0)
		_chair(P.call(26.5) + i * 3.0, P.call(12.0) + 1.0, f, PI)
	_solid(Vector3(1.0, 2.0, 0.8), Vector3(P.call(33.2), float(floor_y[f]) + 1.0, P.call(13.5)), C_RED, "metal", _prop_node(P.call(33.2), P.call(13.5), f))
	# Taller de empaque (mantenimiento): mesas de trabajo y pallets
	_table(P.call(4.0), P.call(15.2), 6.0, 1.6, f, C_WOOD2, 0.95)
	_table(P.call(4.0), P.call(18.0), 6.0, 1.6, f, C_WOOD2, 0.95)
	_pallet(P.call(8.6), P.call(18.4), f)
	# Sala de reuniones (control): mesa larga con sillas
	_table(P.call(26.5), P.call(17.0), 5.6, 1.6, f, C_WOOD2, 0.78)
	for i in 4:
		_chair(P.call(26.5) - 1.9 + i * 1.25, P.call(17.0) - 1.3, f, 0.0)
		_chair(P.call(26.5) - 1.9 + i * 1.25, P.call(17.0) + 1.3, f, PI)
	# Baños (seguridad): cabinas contra la pared sur y lavabos
	for i in 3:
		_solid(Vector3(1.2, 2.0, 0.1), Vector3(P.call(30.0) + i * 1.5, float(floor_y[f]) + 1.0, P.call(18.6)), C_BLUE, "wood", _prop_node(P.call(30.0) + i * 1.5, P.call(18.6), f), false)
	_table(P.call(33.2), P.call(16.6), 0.7, 3.0, f, C_PAPER, 0.9)
