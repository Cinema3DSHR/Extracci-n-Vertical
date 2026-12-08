class_name AlfaFullDetail
extends RefCounted
## Capa de detalle de Alfa Full. SÓLO IMAGEN: nada de lo que se arma acá tiene colisión ni cambia una medida del mapa
## (la Torre Alfa se juega igual). Todo sale de los mismos datos del mapa (huecos, tabiques, escaleras, ascensor, cráter):
##  * estructura: columnas (hormigón con esquineros, o perfiles H con placa base y anclajes en los pisos de chapa),
##    vigas de borde con rigidizadores y empalmes abulonados, dinteles de acero en las puertas, cantoneras en los huecos;
##  * instalaciones: caños con bridas y colgadores, red de incendio roja, bandeja portacables con cables, cañerías
##    eléctricas que bajan a los tableros;
##  * terminaciones: zócalo pintado, chapa de patada, líneas de tránsito y juntas de dilatación en el piso;
##  * equipamiento: extintores con su cartel, tableros eléctricos, carteles de piso, de peligro y de casco;
##  * escalera: largueros, peldaños de chapa antideslizante, parantes de baranda; cráter: hierros retorcidos.
## Los tornillos y tuercas van en un MultiMesh por piso (una sola llamada de dibujo para cientos de piezas).

var builder: AlfaFullBuilder
var d: Dictionary
var fh := 4.5
var slab := 0.3
var w := 60.0
const ZB := -1.15                 ## cara de la pared del fondo
const ZF := 0.7                   ## borde delantero de las losas

var _bolts := {}                  ## índice de piso → Array[Transform3D]
var _mesh: Dictionary = {}        ## índice de piso → Batch
var rng := RandomNumberGenerator.new()

func build_all() -> void:
	d = builder.data
	fh = float(d.floor_h)
	slab = float(TorreAlfa.SLAB)
	w = float(d.width)
	rng.seed = 4242
	var nf: int = d.floors.size()
	for f in d.floors:
		var i := int(f.id)
		_columns(f)
		_edge_girder(i, (i + 1) * fh, f)
		_services(f)
		_finishes(f)
		_doors(f)
		_hole_trim(f)
		_equipment(f)
		_platforms(f)
	_stairs()
	_crater()
	_roof(nf * fh)
	_ladders()
	_restyle_labels()
	for i in _mesh:
		var parent: Node3D = builder.floors_nodes[mini(i, builder.floors_nodes.size() - 1)]
		var made: Array = (_mesh[i] as Batch).commit(parent)
		for m in made:
			m.add_to_group("perf_decorado")
		builder.stats.tris_static += (_mesh[i] as Batch).tris
	for i in _bolts:
		_commit_bolts(i)

# ======================================================================== utilidades

func B(i: int) -> Batch:
	if not _mesh.has(i):
		_mesh[i] = Batch.new()
	return _mesh[i]

func M(key: String) -> Material:
	return builder.pbr[key]

func bolt(i: int, pos: Vector3, normal := Vector3.BACK, size := 1.0) -> void:
	if not _bolts.has(i):
		_bolts[i] = []
	var up := normal.normalized()
	var ref := Vector3.UP if absf(up.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var xa := ref.cross(up).normalized()
	var za := xa.cross(up).normalized()
	var bs := Basis(xa, up, za).scaled(Vector3.ONE * size)
	_bolts[i].append(Transform3D(bs, pos))

func _commit_bolts(i: int) -> void:
	var list: Array = _bolts[i]
	var hex := CylinderMesh.new()
	hex.top_radius = 0.024
	hex.bottom_radius = 0.026
	hex.height = 0.022
	hex.radial_segments = 6
	hex.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = hex
	mm.instance_count = list.size()
	for k in list.size():
		var t: Transform3D = list[k]
		mm.set_instance_transform(k, t.translated_local(Vector3(0, 0.011, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Tornillos"
	mmi.multimesh = mm
	mmi.material_override = M("galv")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.add_to_group("perf_decorado")
	var parent: Node3D = builder.floors_nodes[mini(i, builder.floors_nodes.size() - 1)]
	parent.add_child(mmi)

func _in_any(x: float, spans: Array, pad := 0.0) -> bool:
	for s in spans:
		if x > float(s[0]) - pad and x < float(s[1]) + pad:
			return true
	return false

func _elev_span() -> Array:
	var ex := float(d.elevator.x)
	var ew := float(d.elevator.width)
	return [ex - ew * 0.5 - 0.15, ex + ew * 0.5 + 0.15]

## Tramos libres de [x0, x1] quitando los intervalos `cut`.
func _free(x0: float, x1: float, cut: Array) -> Array:
	var segs := [[x0, x1]]
	for h in cut:
		var out := []
		for s in segs:
			var a := float(s[0])
			var b := float(s[1])
			var h0 := float(h[0])
			var h1 := float(h[1])
			if h1 <= a or h0 >= b:
				out.append(s)
				continue
			if h0 > a:
				out.append([a, h0])
			if h1 < b:
				out.append([h1, b])
		segs = out
	return segs.filter(func(s): return float(s[1]) - float(s[0]) > 0.3)

func _walls_x(f: Dictionary) -> Array:
	var xs := []
	for wl in f.walls:
		xs.append(float(wl[0]))
	return xs

func _ladder_x(i: int) -> Array:
	## x de las escaleras de mano que pasan por el piso i (su tramo o el de abajo que sube por la trampilla)
	var xs := []
	for l in d.ladders:
		var y0 := float(l[1])
		var y1 := float(l[2])
		var fy := i * fh
		if y1 > fy - 0.1 and y0 < fy + fh - 0.1:
			xs.append(float(l[0]))
	return xs

## Tramos «ocupados» de la pared del fondo de un piso (tabiques, escaleras de mano, ascensor) con un margen.
func _busy(f: Dictionary, pad := 0.6) -> Array:
	var cut := [_elev_span()]
	for x in _walls_x(f):
		cut.append([x - pad, x + pad])
	for x in _ladder_x(int(f.id)):
		cut.append([x - pad, x + pad])
	return cut

# ======================================================================== estructura

func _columns(f: Dictionary) -> void:
	var i := int(f.id)
	var y := i * fh
	var h := fh - slab
	var metal: bool = f.wall_tex == "metal_panel"
	var busy := _busy(f, 0.75)
	var x := 3.75
	while x < w:
		if not _in_any(x, busy):
			if metal:
				_h_column(i, x, y, h)
			else:
				_concrete_column(i, x, y, h)
		x += 7.5

func _concrete_column(i: int, x: float, y: float, h: float) -> void:
	var b := B(i)
	b.box(M("concrete_struct"), Vector3(x, y + h * 0.5, ZB + 0.17), Vector3(0.5, h, 0.34))
	# esquineros de acero pintados (franja de peligro) en el primer metro, contra golpes de montacargas
	for sx in [-1.0, 1.0]:
		b.box(M("hazard"), Vector3(x + sx * 0.245, y + 0.6, ZB + 0.33), Vector3(0.04, 1.2, 0.04))
		for k in 3:
			bolt(i, Vector3(x + sx * 0.245, y + 0.15 + k * 0.45, ZB + 0.352), Vector3.BACK, 0.7)
	# cartel de número de columna
	b.box(M("dark"), Vector3(x, y + 2.75, ZB + 0.345), Vector3(0.26, 0.16, 0.01))

func _h_column(i: int, x: float, y: float, h: float) -> void:
	var b := B(i)
	var m := M("steel_blue")
	var z := ZB + 0.16
	b.box(m, Vector3(x, y + h * 0.5, z), Vector3(0.02, h, 0.26))                 # alma
	for sx in [-1.0, 1.0]:
		b.box(m, Vector3(x + sx * 0.13, y + h * 0.5, z), Vector3(0.022, h, 0.3))    # alas
	b.box(m, Vector3(x, y + 0.015, z), Vector3(0.46, 0.03, 0.42))                   # placa base
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			bolt(i, Vector3(x + sx * 0.19, y + 0.03, z + sz * 0.15), Vector3.UP, 1.1)
	# rigidizadores y cartela arriba (unión con la viga)
	b.box(m, Vector3(x, h + y - 0.25, z), Vector3(0.3, 0.02, 0.28))
	for k in 4:
		bolt(i, Vector3(x + 0.13 + 0.012, y + h - 0.55 + k * 0.09, z + 0.0), Vector3.RIGHT, 0.8)
		bolt(i, Vector3(x - 0.13 - 0.012, y + h - 0.55 + k * 0.09, z + 0.0), Vector3.LEFT, 0.8)

## Viga de borde (perfil doble T) bajo la losa del piso de arriba, vista de frente: alma, alas, rigidizadores cada 1,5 m y
## empalmes abulonados cada 7,5 m. No pasa por el hueco del ascensor ni por el cráter.
func _edge_girder(i: int, y_top: float, f: Dictionary) -> void:
	var cut := [_elev_span()]
	if i + 1 < d.floors.size():
		var up: Dictionary = d.floors[i + 1]
		for hh in up.holes:
			if float(hh[1]) - float(hh[0]) > 4.0:
				cut.append([float(hh[0]), float(hh[1])])       # cráter / plataforma móvil: losa rota
	var yb := y_top - slab
	var gh := 0.34
	var zc := ZF - 0.13
	var m := M("steel_blue")
	var b := B(i)
	for s in _free(0.0, w, cut):
		var x0 := float(s[0])
		var x1 := float(s[1])
		var cx := (x0 + x1) * 0.5
		var L := x1 - x0
		b.box(m, Vector3(cx, yb - gh * 0.5, zc), Vector3(L, gh, 0.014))                    # alma
		b.box(m, Vector3(cx, yb - 0.012, zc), Vector3(L, 0.024, 0.24))                     # ala superior
		b.box(m, Vector3(cx, yb - gh + 0.012, zc), Vector3(L, 0.024, 0.24))                # ala inferior
		var x := x0 + 0.75
		while x < x1 - 0.3:
			b.box(m, Vector3(x, yb - gh * 0.5, zc + 0.06), Vector3(0.012, gh - 0.05, 0.11))  # rigidizador
			x += 1.5
		var sx := ceilf(x0 / 7.5) * 7.5
		while sx < x1 - 0.4:
			if sx > x0 + 0.4:
				b.box(m, Vector3(sx, yb - gh * 0.5, zc + 0.012), Vector3(0.32, gh - 0.07, 0.012))  # cubrejunta
				for r in 4:
					for c in [-1.0, 1.0]:
						bolt(i, Vector3(sx + c * 0.1, yb - 0.08 - r * 0.06, zc + 0.02), Vector3.BACK, 0.75)
			sx += 7.5
		# muñones de los extremos cortados (cráter): placa de cierre
		for ex in [x0, x1]:
			if ex > 0.5 and ex < w - 0.5:
				b.box(m, Vector3(ex, yb - gh * 0.5, zc), Vector3(0.02, gh, 0.26))
	# canto de la losa: tapa de chapa (perfil de borde) con tornillos
	for s in _free(0.0, w, cut):
		var x0 := float(s[0])
		var x1 := float(s[1])
		b.box(M("steel"), Vector3((x0 + x1) * 0.5, y_top - slab * 0.5, ZF + 0.008), Vector3(x1 - x0, slab, 0.012))
		var x := x0 + 0.4
		while x < x1 - 0.2:
			bolt(i, Vector3(x, y_top - slab * 0.5, ZF + 0.015), Vector3.BACK, 0.8)
			x += 1.2

# ======================================================================== instalaciones

func _services(f: Dictionary) -> void:
	var i := int(f.id)
	var y := i * fh
	var ceil_y := y + fh - slab
	var b := B(i)
	var cut := [_elev_span()]
	for x in _ladder_x(i):
		cut.append([x - 0.55, x + 0.55])
	for s in _free(0.0, w, cut):
		var x0 := maxf(float(s[0]), 0.05)
		var x1 := minf(float(s[1]), w - 0.05)
		# caño grueso galvanizado, red de incendio roja y caño eléctrico
		_pipe(i, x0, x1, ceil_y - 0.22, ZB + 0.16, 0.085, "galv", 4.0)
		_pipe(i, x0, x1, ceil_y - 0.48, ZB + 0.12, 0.05, "red", 3.0)
		b.cyl(M("galv"), Vector3(x0, ceil_y - 0.62, ZB + 0.05), Vector3(x1, ceil_y - 0.62, ZB + 0.05), 0.018, 6)
		# bandeja portacables con cables
		var ty := ceil_y - 0.9
		var cx := (x0 + x1) * 0.5
		var L := x1 - x0
		b.box(M("galv"), Vector3(cx, ty, ZB + 0.16), Vector3(L, 0.008, 0.3))
		b.box(M("galv"), Vector3(cx, ty + 0.04, ZB + 0.31), Vector3(L, 0.08, 0.006))
		for k in 4:
			b.cyl(M("dark"), Vector3(x0, ty + 0.02 + (k % 2) * 0.02, ZB + 0.05 + k * 0.06), Vector3(x1, ty + 0.02 + (k % 2) * 0.02, ZB + 0.05 + k * 0.06), 0.014 + 0.004 * (k % 3), 5)
		var bx := x0 + 0.6
		while bx < x1 - 0.3:
			b.box(M("steel"), Vector3(bx, ty - 0.03, ZB + 0.16), Vector3(0.04, 0.05, 0.34))      # ménsula
			b.box(M("steel"), Vector3(bx, ty + 0.12, ZB + 0.01), Vector3(0.04, 0.3, 0.02))
			bolt(i, Vector3(bx, ty + 0.2, ZB + 0.025), Vector3.BACK, 0.7)
			bx += 2.0
		# los caños terminan en codo hacia la losa (al lado de las trampillas y del ascensor)
		for ex in [x0, x1]:
			if ex > 0.3 and ex < w - 0.3:
				b.cyl(M("galv"), Vector3(ex, ceil_y - 0.22, ZB + 0.16), Vector3(ex, ceil_y + 0.02, ZB + 0.16), 0.085, 10)
				b.cyl(M("red"), Vector3(ex, ceil_y - 0.48, ZB + 0.12), Vector3(ex, ceil_y + 0.02, ZB + 0.12), 0.05, 8)

## Caño horizontal con bridas abulonadas cada `flange` m y colgadores (varilla roscada + abrazadera).
func _pipe(i: int, x0: float, x1: float, py: float, pz: float, r: float, mat: String, flange: float) -> void:
	var b := B(i)
	var ceil_y := floorf(py / fh) * fh + fh - slab
	b.cyl(M(mat), Vector3(x0, py, pz), Vector3(x1, py, pz), r, 12)
	var x := ceilf(x0 / flange) * flange + 0.5
	while x < x1 - 0.2:
		b.cyl(M(mat), Vector3(x - 0.025, py, pz), Vector3(x + 0.025, py, pz), r * 1.55, 12)
		for k in 6:
			var a := TAU * k / 6.0
			bolt(i, Vector3(x + 0.03, py + cos(a) * r * 1.3, pz + sin(a) * r * 1.3), Vector3.RIGHT, 0.55)
		x += flange
	x = x0 + 1.2
	while x < x1 - 0.2:
		b.box(M("dark"), Vector3(x, (py + r + ceil_y) * 0.5, pz), Vector3(0.012, ceil_y - py - r, 0.012))
		b.cyl(M("dark"), Vector3(x - 0.02, py, pz), Vector3(x + 0.02, py, pz), r + 0.012, 10)
		x += 2.5

# ======================================================================== terminaciones

func _finishes(f: Dictionary) -> void:
	var i := int(f.id)
	var y := i * fh
	var b := B(i)
	var metal: bool = f.wall_tex == "metal_panel"
	var cut := [_elev_span()]
	for x in _walls_x(f):
		cut.append([x - 0.16, x + 0.16])
	for s in _free(0.0, w, cut):
		var x0 := float(s[0])
		var x1 := float(s[1])
		var cx := (x0 + x1) * 0.5
		var L := x1 - x0
		if metal:
			b.box(M("metal_plate"), Vector3(cx, y + 0.15, ZB + 0.006), Vector3(L, 0.3, 0.012))   # chapa de patada
			var x := ceilf(x0 / 1.5) * 1.5
			while x < x1:
				# tapajuntas de las chapas con remaches
				b.box(M("galv"), Vector3(x, y + (fh - slab) * 0.5, ZB + 0.008), Vector3(0.06, fh - slab, 0.012))
				var ry := y + 0.45
				while ry < y + fh - slab - 0.2:
					bolt(i, Vector3(x, ry, ZB + 0.014), Vector3.BACK, 0.45)
					ry += 0.5
				x += 1.5
		else:
			b.box(M("wainscot"), Vector3(cx, y + 0.55, ZB + 0.004), Vector3(L, 1.1, 0.008))       # zócalo pintado
			b.box(M("dark"), Vector3(cx, y + 1.11, ZB + 0.006), Vector3(L, 0.035, 0.01))
			# agujeros de los separadores del encofrado (grilla de 0,6 × 0,6 m)
			var x := ceilf(x0 / 1.2) * 1.2 + 0.3
			while x < x1 - 0.1:
				for ry in [1.6, 2.2, 2.8, 3.4]:
					b.cyl(M("dark"), Vector3(x, y + ry, ZB - 0.005), Vector3(x, y + ry, ZB + 0.006), 0.018, 6)
				x += 1.2
	# piso: línea de tránsito amarilla y juntas de dilatación (no pasan por los huecos)
	for s in _free(0.0, w, f.holes + [_elev_span()]):
		var x0 := float(s[0]) + 0.1
		var x1 := float(s[1]) - 0.1
		if x1 - x0 < 0.4:
			continue
		b.box(M("yellow"), Vector3((x0 + x1) * 0.5, y + 0.002, -0.72), Vector3(x1 - x0, 0.004, 0.07))
		var x := ceilf(x0 / 6.0) * 6.0
		while x < x1:
			b.box(M("dark"), Vector3(x, y + 0.002, (ZB + ZF) * 0.5), Vector3(0.012, 0.004, ZF - ZB))
			x += 6.0

## Dinteles de acero en las puertas (ángulo con tornillos) y parantes de chapa a los costados del vano.
func _doors(f: Dictionary) -> void:
	var i := int(f.id)
	var y := i * fh
	var b := B(i)
	for wl in f.walls:
		var x := float(wl[0])
		var t := str(wl[1])
		if t not in ["door", "duct"]:
			continue
		var top := 2.5 if t == "door" else 1.3
		b.box(M("steel"), Vector3(x, y + top - 0.025, -0.2), Vector3(0.38, 0.05, 1.86))
		for z in [-0.9, -0.3, 0.3]:
			bolt(i, Vector3(x, y + top - 0.05, z), Vector3.DOWN, 0.7)
		for sx in [-1.0, 1.0]:
			b.box(M("steel"), Vector3(x + sx * 0.17, y + top + 0.3, ZF + 0.02), Vector3(0.03, 0.6, 0.02))
		if t == "door":
			_sign(i, "piso_" + str(f.tag), Vector3(x, y + 3.1, ZB + 0.02), Vector2(0.32, 0.32))

## Cantoneras de acero en los bordes de las trampillas y huecos + cartel de «hueco en losa».
func _hole_trim(f: Dictionary) -> void:
	var i := int(f.id)
	var y := i * fh
	var b := B(i)
	for h in f.holes:
		var x0 := float(h[0])
		var x1 := float(h[1])
		for ex in [x0, x1]:
			b.box(M("steel"), Vector3(ex, y - slab * 0.5, (ZB + ZF) * 0.5 - 0.05), Vector3(0.012, slab, ZF - ZB))
			b.box(M("yellow"), Vector3(ex + (0.06 if ex == x1 else -0.06), y + 0.06, ZB + 0.1), Vector3(0.05, 0.12, 0.1))  # tope
		if x1 - x0 < 3.0 and not _in_any((x0 + x1) * 0.5, [_elev_span()]):
			_sign(i, "hueco", Vector3((x0 + x1) * 0.5 + 0.9, y + 1.7, ZB + 0.02), Vector2(0.5, 0.25))

# ======================================================================== equipamiento

func _equipment(f: Dictionary) -> void:
	var i := int(f.id)
	var y := i * fh
	var b := B(i)
	var edges := [0.0] + _walls_x(f) + [w]
	var busy := _busy(f, 0.9)
	for p in f.props:
		busy.append([float(p[0]) - 1.2, float(p[0]) + 1.2])
	for k in edges.size() - 1:
		var a := float(edges[k]) + 0.8
		var c := float(edges[k + 1]) - 0.8
		if c - a < 2.0:
			continue
		# extintor cerca del borde izquierdo del sector
		var ex := _spot(a, c, busy, 0.2)
		if ex >= 0.0:
			_extinguisher(i, Vector3(ex, y, ZB))
			busy.append([ex - 0.6, ex + 0.6])
		# tablero eléctrico en sectores pares
		if (k + i) % 2 == 0:
			var px := _spot(a, c, busy, 0.65)
			if px >= 0.0:
				_panel(i, Vector3(px, y, ZB), ceil_y_of(i))
				busy.append([px - 0.8, px + 0.8])
		elif (k + i) % 3 == 1:
			var sx := _spot(a, c, busy, 0.5)
			if sx >= 0.0:
				_sign(i, "casco", Vector3(sx, y + 1.9, ZB + 0.02), Vector2(0.5, 0.25))
				busy.append([sx - 0.5, sx + 0.5])

func ceil_y_of(i: int) -> float:
	return i * fh + fh - slab

## Primer x libre de [a, c] (busca desde la izquierda con un paso fijo), o -1.
func _spot(a: float, c: float, busy: Array, frac: float) -> float:
	var x := a + (c - a) * frac
	var tries := 0
	while tries < 12:
		if x > a and x < c and not _in_any(x, busy):
			return x
		x += 0.7
		if x > c:
			x = a + 0.3
		tries += 1
	return -1.0

func _extinguisher(i: int, p: Vector3) -> void:
	var b := B(i)
	var base := p + Vector3(0, 0.95, 0.15)
	b.cyl(M("red"), base, base + Vector3(0, 0.5, 0), 0.085, 12)
	b.cyl(M("red"), base + Vector3(0, 0.5, 0), base + Vector3(0, 0.56, 0), 0.06, 10)
	b.box(M("dark"), base + Vector3(0, 0.6, 0), Vector3(0.12, 0.05, 0.04))                  # cabezal
	b.cyl(M("dark"), base + Vector3(0.06, 0.58, 0.02), base + Vector3(0.1, 0.2, 0.09), 0.012, 5)   # manguera
	b.box(M("dark"), p + Vector3(0, 1.2, 0.02), Vector3(0.14, 0.32, 0.03))                   # soporte
	bolt(i, p + Vector3(0, 1.33, 0.04), Vector3.BACK, 0.6)
	_sign(i, "extintor", p + Vector3(0, 1.8, 0.02), Vector2(0.36, 0.18))

func _panel(i: int, p: Vector3, ceil_y: float) -> void:
	var b := B(i)
	var c := p + Vector3(0, 1.45, 0.11)
	b.box(M("galv"), c, Vector3(0.6, 0.8, 0.2))
	b.box(M("dark"), c + Vector3(0, 0, 0.101), Vector3(0.005, 0.78, 0.002))                  # junta de las puertas
	b.box(M("dark"), c + Vector3(0.05, -0.05, 0.105), Vector3(0.02, 0.08, 0.01))             # manija
	for sx in [-0.26, 0.26]:
		for sy in [-0.36, 0.36]:
			bolt(i, c + Vector3(sx, sy, 0.1), Vector3.BACK, 0.5)
	for k in 3:
		var cx := p.x - 0.18 + k * 0.18
		b.cyl(M("galv"), Vector3(cx, c.y + 0.4, p.z + 0.06), Vector3(cx, ceil_y - 0.62, p.z + 0.06), 0.016, 6)
	_sign(i, "peligro", c + Vector3(0, 0.1, 0.102), Vector2(0.3, 0.15))

## Cartel: quad con la textura de assets/alfa_full/tex/signs (con luz real, sin transparencia).
func _sign(i: int, name: String, pos: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = _sign_mat(name)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_tech", true)
	mi.add_to_group("perf_carteles")
	builder.floors_nodes[mini(i, builder.floors_nodes.size() - 1)].add_child(mi)

static var _signs := {}
func _sign_mat(name: String) -> StandardMaterial3D:
	if not _signs.has(name):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/alfa_full/tex/signs/%s.png" % name)
		m.roughness = 0.55
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_signs[name] = m
	return _signs[name]

# ======================================================================== tarimas, escaleras, cráter, azotea

func _platforms(f: Dictionary) -> void:
	var i := int(f.id)
	var y := i * fh
	var b := B(i)
	for p in f.platforms:
		var x0 := float(p[0])
		var x1 := float(p[1])
		var hg := float(p[2])
		# tapa de chapa antideslizante y perfil de borde con tornillos
		b.box(M("metal_plate"), Vector3((x0 + x1) * 0.5, y + hg + 0.004, -0.3), Vector3(x1 - x0 - 0.02, 0.008, 1.88))
		var x := x0 + 0.2
		while x < x1 - 0.1:
			bolt(i, Vector3(x, y + hg - 0.06, 0.66), Vector3.BACK, 0.6)
			x += 0.5
		if hg > 1.35:
			# entrepiso: riostras en cruz entre las patas y baranda con parantes
			for z in [0.45, -1.05]:
				var a := Vector3(x0 + 0.15, y + 0.2, z)
				var c := Vector3(x1 - 0.15, y + hg - 0.3, z)
				b.cyl(M("steel"), a, c, 0.02, 6)
				b.cyl(M("steel"), Vector3(x0 + 0.15, y + hg - 0.3, z), Vector3(x1 - 0.15, y + 0.2, z), 0.02, 6)
			var px := x0 + 0.1
			while px <= x1 - 0.05:
				b.box(M("yellow"), Vector3(px, y + hg + 0.48, 0.6), Vector3(0.04, 0.95, 0.04))
				px += 1.1
			b.box(M("yellow"), Vector3((x0 + x1) * 0.5, y + hg + 0.5, 0.6), Vector3(x1 - x0, 0.035, 0.035))
			b.box(M("yellow"), Vector3((x0 + x1) * 0.5, y + hg + 0.06, 0.6), Vector3(x1 - x0, 0.12, 0.01))   # zócalo de baranda

func _stairs() -> void:
	for s in d.stairs:
		var i := int(s[2])
		var b := B(i)
		var x0 := float(s[0])
		var x1 := float(s[1])
		var y0 := i * fh + TowerBuilder.STAIR_LIFT
		var y1 := i * fh + fh
		var dx := x1 - x0
		var dy := y1 - y0
		var ang := atan2(dy, dx)
		var L := sqrt(dx * dx + dy * dy)
		var bas := Basis(Vector3.BACK, ang)
		var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 - 0.2, 0)
		for z in [0.17, -1.07]:
			b.box(M("steel_blue"), mid + Vector3(0, 0, z), Vector3(L + 0.2, 0.26, 0.02), bas)                   # larguero (alma)
			b.box(M("steel_blue"), mid + bas * Vector3(0, 0.12, 0) + Vector3(0, 0, z - signf(z + 0.45) * 0.035), Vector3(L + 0.2, 0.02, 0.08), bas)
			b.box(M("steel_blue"), mid + bas * Vector3(0, -0.12, 0) + Vector3(0, 0, z - signf(z + 0.45) * 0.035), Vector3(L + 0.2, 0.02, 0.08), bas)
		var steps := int(dy / 0.22)
		for k in steps:
			var t := (k + 0.5) / steps
			var p := Vector3(x0 + dx * t, y0 + dy * t - 0.08, -0.45)
			b.box(M("metal_plate"), p + Vector3(0, 0.035, 0), Vector3(dx / steps + 0.02, 0.008, 1.2))       # pisada antideslizante
			b.box(M("yellow"), p + Vector3(dx / steps * 0.5, 0.03, 0), Vector3(0.03, 0.012, 1.2))          # nariz pintada
			for z in [0.14, -1.04]:
				bolt(B_idx(i), p + Vector3(0, 0.0, z), Vector3.BACK if z > 0 else Vector3.FORWARD, 0.6)
		# parantes de la baranda del frente
		var n := int(L / 1.1)
		for k in n + 1:
			var t := float(k) / maxf(n, 1)
			var p := Vector3(x0 + dx * t, y0 + dy * t, 0.1)
			b.box(M("yellow"), p + Vector3(0, 0.45, 0), Vector3(0.04, 0.95, 0.04))

func B_idx(i: int) -> int:
	return i

func _crater() -> void:
	if d.crater.is_empty():
		return
	# hierros retorcidos que salen de los bordes rotos de las losas (P2 y P3) y escombros chicos
	var edges := []
	for f in d.floors:
		for h in f.holes:
			if float(h[1]) - float(h[0]) > 4.0 and int(f.id) >= 2:
				edges.append([int(f.id), float(h[0]), 1.0])
				edges.append([int(f.id), float(h[1]), -1.0])
	for e in edges:
		var i := int(e[0])
		var b := B(i)
		var y := i * fh - slab * 0.5
		for k in 9:
			var z := lerpf(ZB + 0.15, ZF - 0.1, k / 8.0)
			var a := Vector3(float(e[1]) - float(e[2]) * 0.05, y + rng.randf_range(-0.08, 0.08), z)
			var mid := a + Vector3(float(e[2]) * rng.randf_range(0.2, 0.45), rng.randf_range(-0.25, 0.05), rng.randf_range(-0.08, 0.08))
			var tip := mid + Vector3(float(e[2]) * rng.randf_range(0.1, 0.35), rng.randf_range(-0.45, -0.1), rng.randf_range(-0.1, 0.1))
			b.cyl(M("rust"), a, mid, 0.008, 4)
			b.cyl(M("rust"), mid, tip, 0.008, 4)
	var b1 := B(1)
	for k in 40:
		var x := rng.randf_range(37.6, 47.6)
		var s := rng.randf_range(0.06, 0.22)
		b1.box(M("rubble"), Vector3(x, fh + s * 0.3, rng.randf_range(-1.0, 0.6)), Vector3(s, s * 0.6, s * 1.2),
			Basis.from_euler(Vector3(rng.randf() * 0.8, rng.randf() * 3.0, rng.randf() * 0.8)))

func _roof(y: float) -> void:
	var i: int = d.floors.size()
	var b := B(i)
	# equipos de aire acondicionado con rejillas, chimeneas de ventilación y bandeja de caños sobre durmientes
	for ux in [6.0, 24.0, 36.0]:
		var c := Vector3(ux, y + 0.75, ZB + 0.5)
		b.box(M("galv"), c, Vector3(2.2, 1.5, 1.2))
		b.box(M("steel"), c + Vector3(0, -0.72, 0), Vector3(2.3, 0.06, 1.3))
		for k in 2:
			b.cyl(M("dark"), c + Vector3(-0.5 + k, 0.75, 0), c + Vector3(-0.5 + k, 0.79, 0), 0.38, 16)
		for k in 9:
			b.box(M("dark"), c + Vector3(-0.9 + k * 0.225, 0.0, 0.605), Vector3(0.02, 1.1, 0.01))
	for vx in [15.0, 31.5, 44.0]:
		b.cyl(M("galv"), Vector3(vx, y, ZB + 0.3), Vector3(vx, y + 1.4, ZB + 0.3), 0.16, 12)
		b.cyl(M("galv"), Vector3(vx, y + 1.4, ZB + 0.3), Vector3(vx, y + 1.5, ZB + 0.3), 0.26, 12)
	for sx in range(2, 56, 3):
		b.box(M("plywood"), Vector3(sx, y + 0.05, ZB + 0.1), Vector3(0.12, 0.1, 0.5))
	b.cyl(M("galv"), Vector3(1.0, y + 0.18, ZB + 0.1), Vector3(56.0, y + 0.18, ZB + 0.1), 0.07, 10)
	# helipuerto: círculo y «H» pintados alrededor de la extracción
	if d.roof.has("extraction"):
		var hx := float(d.roof.extraction[0])
		b.box(M("yellow"), Vector3(hx, y + 0.004, -0.27), Vector3(4.0, 0.006, 0.08))
		b.box(M("yellow"), Vector3(hx - 1.4, y + 0.004, -0.27), Vector3(0.12, 0.006, 1.8))
		b.box(M("yellow"), Vector3(hx + 1.4, y + 0.004, -0.27), Vector3(0.12, 0.006, 1.8))
	# coronamiento de los parapetos
	for ex in [0.2, w - 0.2]:
		b.box(M("galv"), Vector3(ex, y + 1.02, -0.27), Vector3(0.46, 0.04, ZF - ZB + 0.1))

## Escaleras de mano: grampas de anclaje a la pared con tornillos.
func _ladders() -> void:
	for l in d.ladders:
		var x := float(l[0])
		var y0 := float(l[1])
		var y1 := float(l[2])
		var i := clampi(int(floor(y0 / fh + 0.01)), 0, d.floors.size())
		var b := B(i)
		var yy := y0 + 0.6
		while yy < y1 - 0.3:
			for sx in [-0.26, 0.26]:
				b.box(M("steel"), Vector3(x + sx, yy, ZB + 0.06), Vector3(0.05, 0.05, 0.12))
				bolt(i, Vector3(x + sx, yy, ZB + 0.005), Vector3.BACK, 0.6)
			yy += 1.4

## Los rótulos grandes de piso (B0…B4) del armado original pasan a ser pintura de esténcil sobre la pared.
func _restyle_labels() -> void:
	for n in builder.find_children("*", "Label3D", true, false):
		var lab := n as Label3D
		if lab.text.begins_with("B") and lab.text.length() == 2:
			lab.modulate = Color(0.12, 0.12, 0.13, 0.55)
			lab.shaded = true
			lab.font_size = 180

# ======================================================================== lote de mallas

## Junta cajas y cilindros en una malla por material y por tramo de 15 m (Godot descarta los tramos fuera de cámara).
## UV en metros (espacio mundo), con tangentes para los mapas de normales.
class Batch extends RefCounted:
	const CHUNK := 15.0
	var st := {}
	var mats := {}
	var tris := 0

	func _surf(mat: Material, x: float) -> SurfaceTool:
		var key := "%d#%d" % [mat.get_instance_id(), int(floorf(x / CHUNK))]
		if not st.has(key):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[key] = s
			mats[key] = mat
		return st[key]

	func box(mat: Material, center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
		if basis == Basis.IDENTITY and size.x > CHUNK * 1.01:
			var x0 := center.x - size.x * 0.5
			var x1 := center.x + size.x * 0.5
			var c := floorf(x0 / CHUNK) * CHUNK
			while c < x1:
				var a := maxf(x0, c)
				var b := minf(x1, c + CHUNK)
				if b - a > 0.001:
					_box(mat, Vector3((a + b) * 0.5, center.y, center.z), Vector3(b - a, size.y, size.z), basis)
				c += CHUNK
			return
		_box(mat, center, size, basis)

	func _box(mat: Material, center: Vector3, size: Vector3, basis: Basis) -> void:
		var s := _surf(mat, center.x)
		var h := size * 0.5
		var faces := [[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
			[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
			[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP]]
		for f in faces:
			var n: Vector3 = f[0]
			var u: Vector3 = f[1]
			var v: Vector3 = f[2]
			var c := n * h
			var hu := absf(u.dot(h))
			var hv := absf(v.dot(h))
			var corners := [c - u * hu - v * hv, c + u * hu - v * hv, c + u * hu + v * hv, c - u * hu + v * hv]
			var wn := (basis * n).normalized()
			var pts := []
			var uvs := []
			var an := wn.abs()
			for p in corners:
				var wp: Vector3 = center + basis * (p as Vector3)
				pts.append(wp)
				var uv: Vector2
				if an.x >= an.y and an.x >= an.z:
					uv = Vector2(wp.z, -wp.y)
				elif an.y >= an.z:
					uv = Vector2(wp.x, wp.z)
				else:
					uv = Vector2(wp.x, -wp.y)
				uvs.append(uv * 0.5)
			var order := [0, 2, 1, 0, 3, 2] if u.cross(v).dot(n) > 0.0 else [0, 1, 2, 0, 2, 3]
			for idx in order:
				s.set_normal(wn)
				s.set_uv(uvs[idx])
				s.add_vertex(pts[idx])
			tris += 2

	## Cilindro de `a` a `b` (radio r, `seg` lados, con tapas). Si es muy largo se corta en tramos.
	func cyl(mat: Material, a: Vector3, b: Vector3, r: float, seg := 8) -> void:
		var L := a.distance_to(b)
		if L < 0.0001:
			return
		if absf(b.x - a.x) > CHUNK * 1.01:
			var n := int(ceilf(absf(b.x - a.x) / CHUNK))
			for k in n:
				cyl(mat, a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), r, seg)
			return
		var s := _surf(mat, (a.x + b.x) * 0.5)
		var ax := (b - a) / L
		var ref := Vector3.UP if absf(ax.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var e1 := ax.cross(ref).normalized()
		var e2 := ax.cross(e1).normalized()
		var u0 := a.dot(ax)
		for k in seg:
			var a0 := TAU * k / seg
			var a1 := TAU * (k + 1) / seg
			var n0 := e1 * cos(a0) + e2 * sin(a0)
			var n1 := e1 * cos(a1) + e2 * sin(a1)
			var p := [a + n0 * r, a + n1 * r, b + n1 * r, b + n0 * r]
			var nn := [n0, n1, n1, n0]
			var uv := [Vector2(u0, a0 * r), Vector2(u0, a1 * r), Vector2(u0 + L, a1 * r), Vector2(u0 + L, a0 * r)]
			for idx in [0, 2, 1, 0, 3, 2]:
				s.set_normal(nn[idx])
				s.set_uv(uv[idx] * 0.5)
				s.add_vertex(p[idx])
			# tapas
			for cap in [[a, -ax, n0, n1], [b, ax, n1, n0]]:
				var cc: Vector3 = cap[0]
				var cn: Vector3 = cap[1]
				var q0: Vector3 = cc + (cap[2] as Vector3) * r
				var q1: Vector3 = cc + (cap[3] as Vector3) * r
				var tri := [cc, q0, q1]
				var ok := (q0 - cc).cross(q1 - cc).dot(cn) < 0.0
				for idx in ([0, 1, 2] if ok else [0, 2, 1]):
					s.set_normal(cn)
					s.set_uv(Vector2((tri[idx] as Vector3).x, (tri[idx] as Vector3).y) * 0.5)
					s.add_vertex(tri[idx])
			tris += 4

	func commit(parent: Node3D) -> Array:
		var out := []
		for k in st:
			var s: SurfaceTool = st[k]
			s.generate_tangents()
			var mi := MeshInstance3D.new()
			mi.name = "Detalle"
			mi.mesh = s.commit()
			mi.material_override = mats[k]
			mi.set_meta("no_tech", true)
			parent.add_child(mi)
			out.append(mi)
		st.clear()
		return out
