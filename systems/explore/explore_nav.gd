class_name ExploreNav
extends RefCounted
## Navegación de los bots del modo explorable: una grilla A* de 0,5 m por piso (se arma probando con la física qué celdas están
## libres) y enlaces de escalera entre pisos. Las puertas se tratan como pasables (se abren solas); las bloqueadas, no.

const CELL := 0.5
var w := 0.0
var d := 0.0
var floors: Array = []              ## [{y, grid: AStarGrid2D}]
var stairs: Array = []              ## [{bottom: Vector3, top: Vector3, pts: PackedVector3Array}]

func build(world: World3D, width: float, depth: float, floor_ys: Array, door_rids: Array) -> void:    # corrutina: reparte el trabajo en varios cuadros
	w = width
	d = depth
	var space := world.direct_space_state
	var nx := int(ceil(w / CELL))
	var nz := int(ceil(d / CELL))
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.56, 1.4, 0.56)
	var tree := Engine.get_main_loop() as SceneTree
	var n := 0
	for fy in floor_ys:
		var g := AStarGrid2D.new()
		g.region = Rect2i(0, 0, nx, nz)
		g.cell_size = Vector2(CELL, CELL)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		for ix in nx:
			for iz in nz:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = shape
				q.collision_mask = 1
				q.exclude = door_rids
				q.transform = Transform3D(Basis.IDENTITY, Vector3((ix + 0.5) * CELL, float(fy) + 0.95, (iz + 0.5) * CELL))
				if not space.intersect_shape(q, 1).is_empty():
					g.set_point_solid(Vector2i(ix, iz), true)
				n += 1
				if n % 900 == 0:
					await tree.process_frame
		floors.append({"y": float(fy), "grid": g})

func floor_of(y: float) -> int:
	return 1 if (floors.size() > 1 and y > (float(floors[1].y) + float(floors[0].y)) * 0.5 - 0.5) else 0

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(p.x / CELL), 0, int(w / CELL) - 1), clampi(int(p.z / CELL), 0, int(d / CELL) - 1))

func _free_near(g: AStarGrid2D, c: Vector2i) -> Vector2i:
	if not g.is_point_solid(c):
		return c
	for r in range(1, 8):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var n := Vector2i(c.x + dx, c.y + dz)
				if g.is_in_boundsv(n) and not g.is_point_solid(n):
					return n
	return c

func _grid_path(fl: int, a: Vector3, b: Vector3) -> PackedVector3Array:
	var g: AStarGrid2D = floors[fl].grid
	var ca := _free_near(g, _cell(a))
	var cb := _free_near(g, _cell(b))
	var out := PackedVector3Array()
	for p in g.get_id_path(ca, cb):
		out.append(Vector3((p.x + 0.5) * CELL, float(floors[fl].y), (p.y + 0.5) * CELL))
	return out

## Camino (lista de puntos del mundo) de `from` a `to`; si están en pisos distintos pasa por la escalera más cercana.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var fa := floor_of(from.y)
	var fb := floor_of(to.y)
	if fa == fb or stairs.is_empty():
		return _grid_path(fa, from, to)
	var best: Dictionary = stairs[0]
	var bd := INF
	for s in stairs:
		var dd := from.distance_to(s.bottom if fa == 0 else s.top) + to.distance_to(s.top if fa == 0 else s.bottom)
		if dd < bd:
			bd = dd
			best = s
	var out := _grid_path(fa, from, best.bottom if fa == 0 else best.top)
	var ramp: PackedVector3Array = best.pts
	if fa == 0:
		out.append_array(ramp)
	else:
		var rev := ramp.duplicate()
		rev.reverse()
		out.append_array(rev)
	out.append_array(_grid_path(fb, best.top if fb == 1 else best.bottom, to))
	return out

func is_free(p: Vector3) -> bool:
	var g: AStarGrid2D = floors[floor_of(p.y)].grid
	return not g.is_point_solid(_cell(p))

## Punto libre al azar del piso `fl` (para patrullas y apariciones).
func random_free(fl: int, rng: RandomNumberGenerator) -> Vector3:
	for i in 60:
		var p := Vector3(rng.randf_range(2.0, w - 2.0), float(floors[fl].y), rng.randf_range(2.0, d - 2.0))
		if is_free(p):
			return p
	return Vector3(w * 0.5, float(floors[fl].y), d * 0.5)

## Punto libre más cercano a `p` (centro de celda) del mismo piso.
func snap(p: Vector3) -> Vector3:
	var fl := floor_of(p.y)
	var g: AStarGrid2D = floors[fl].grid
	var c := _free_near(g, _cell(p))
	return Vector3((c.x + 0.5) * CELL, float(floors[fl].y), (c.y + 0.5) * CELL)
