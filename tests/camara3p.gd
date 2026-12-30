extends Node
## CÁMARA DE 3.ª PERSONA (dueño 30/12/2026: «evitemos que la cámara entre en paredes y objetos; nunca puede entrar»). Pone al operador en muchos lugares del
## edificio, sobre todo pegado a paredes y muebles, lo gira, lo agacha, le hace tirar y mira arriba y abajo. En cada cuadro revisa contra los choques Y contra la
## malla que se dibuja: que nada corte el plano cercano y que no haya una pared entre la cabeza y la cámara.
##   godot --headless --path . --fixed-fps 60 tests/camara3p.tscn -- <sector,sector…> [lugares por sector] [semilla]
## Termina con «CÁMARA n fallas».
const GameS := preload("res://systems/core/c90_game.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const LADO := 1.0
var g
var tri := {}                               ## celda de 1 m → [a, b, c, a, b, c…]
var fallas := 0
var vistos := {"choque": 0, "malla": 0, "detras": 0}
var cuadros := 0
var dentro := 0
var cual := []                              ## el último triángulo que cortó

func _celda(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / LADO), floori(p.y / LADO), floori(p.z / LADO))

func _juntar(s) -> void:
	tri = {}
	for z in s.mod.zonas.values():
		if z.malla == null:
			continue
		for i in z.malla.get_surface_count():
			var ar: Array = z.malla.surface_get_arrays(i)
			var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var ix = ar[Mesh.ARRAY_INDEX]
			var n: int = ix.size() if ix != null and ix.size() > 0 else v.size()
			for k in range(0, n, 3):
				var a: Vector3 = s.xf * v[ix[k] if ix != null and ix.size() > 0 else k]
				var b: Vector3 = s.xf * v[ix[k + 1] if ix != null and ix.size() > 0 else k + 1]
				var c: Vector3 = s.xf * v[ix[k + 2] if ix != null and ix.size() > 0 else k + 2]
				var lo := _celda(a.min(b).min(c))
				var hi := _celda(a.max(b).max(c))
				var pl := Plane(a, b, c)
				for x in range(lo.x, hi.x + 1):
					for y in range(lo.y, hi.y + 1):
						for w in range(lo.z, hi.z + 1):
							var q := Vector3(x + 0.5, y + 0.5, w + 0.5) * LADO
							if pl.normal != Vector3.ZERO and absf(pl.distance_to(q)) > 0.87 * LADO:
								continue
							var ce := Vector3i(x, y, w)
							if not tri.has(ce):
								tri[ce] = PackedVector3Array()
							tri[ce].append(a)
							tri[ce].append(b)
							tri[ce].append(c)

## ¿Algún triángulo dibujado corta el segmento? (segmentos cortos: se mira la celda de cada punta y las del medio)
func _corta(a: Vector3, b: Vector3) -> bool:
	var ya := {}
	var n := ceili(a.distance_to(b) / 0.25)
	for i in n + 1:
		var ce := _celda(a.lerp(b, float(i) / maxf(n, 1)))
		if ya.has(ce):
			continue
		ya[ce] = true
		var l: PackedVector3Array = tri.get(ce, PackedVector3Array())
		for k in range(0, l.size(), 3):
			if Geometry3D.segment_intersects_triangle(a, b, l[k], l[k + 1], l[k + 2]) != null:
				cual = [l[k], l[k + 1], l[k + 2]]
				return true
	return false

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[1]) if a.size() > 1 else 60
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a[2]) if a.size() > 2 else 5
	seed(rng.seed)
	Opt.load_opts()
	g = GameS.new()
	g.map_script = load("res://systems/torre/mundo_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "29:5"
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	g.partida.sin_premio = true
	while g.camera == null or g.player == null or g.controller == null:
		await get_tree().process_frame
	g.controller.set_physics_process(false)
	g.partida.set_process(false)
	g.partida.set_physics_process(false)
	Opt.vista = 3
	var p = g.player
	var cam = g.camera
	var esf := PhysicsShapeQueryParameters3D.new()
	esf.shape = SphereShape3D.new()
	esf.shape.radius = 0.05
	esf.collision_mask = 1 | 16 | 128
	for id in (a[0] if a.size() > 0 else "t04_e").split(","):
		var s = g.map._por.get(id)
		if s == null:
			print("no está ", id)
			continue
		var pts: PackedVector3Array = s.mod.nav.p
		p.global_position = s.xf * pts[0] + Vector3.UP * 0.05
		g.map.set_focus(s.xf * pts[0])
		g.map.enfocar(g.map.piso_de((s.xf * pts[0]).y), true)
		for _i in 20:
			await get_tree().physics_frame
		_juntar(s)
		var antes := vistos.duplicate()
		var peor := []
		for _k in n:
			var pie: Vector3 = s.xf * pts[rng.randi() % pts.size()]
			# contra la pared o el mueble más cercano, que es donde falla
			var dd := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
			for w in g.partida.gente:
				if w != g.partida.yo and w.a.global_position.distance_to(pie) < 6.0:
					w.a.global_position += Vector3(0, -400, 0)
			p.global_position = pie + Vector3.UP * 0.05
			p.velocity = Vector3.ZERO
			p.move_and_collide(dd * 3.0)
			p.inp.crouch = rng.randf() < 0.45
			g.hud.crouch_toggle = p.inp.crouch
			p.shoulder_left = rng.randf() < 0.5
			var az := rng.randf() * TAU
			p.aim_dir = Vector2.from_angle(az)
			var gira := rng.randf_range(-5.0, 5.0)
			var pi := rng.randf_range(-1.0, 1.0)
			g._lean_val = [0.0, 0.0, 0.0, -1.0, 1.0][rng.randi() % 5]
			g._ads = rng.randf() < 0.25
			for f in 42:
				p.inp.move = Vector2(0, 0.7) if f > 14 else Vector2.ZERO
				if f > 14:
					p.aim_dir = p.aim_dir.rotated(gira / 60.0)
				p.pitch = clampf(p.pitch + pi / 30.0, -1.0, 1.2)
				if f % 6 == 3:
					cam.patada(6.0)
				if f == 20:
					cam._shake = 1.0
				await get_tree().physics_frame
				await get_tree().process_frame
				if f < 16 or cam.en_ojos:
					continue
				cuadros += 1
				var o: Vector3 = cam.global_position
				esf.transform.origin = p.global_position + Vector3.UP * cam._eye * 0.95      # atravesando algo sin choque (un nailon colgado): no hay lugar limpio posible
				esf.shape.radius = 0.051
				var metida: bool = not p.get_world_3d().direct_space_state.intersect_shape(esf, 1).is_empty()
				esf.shape.radius = 0.05
				if metida:
					dentro += 1
					continue
				esf.transform.origin = o
				var mal := ""
				if not p.get_world_3d().direct_space_state.intersect_shape(esf, 1).is_empty():
					mal = "choque"
				var alto: float = tan(deg_to_rad(cam.fov) * 0.5) * cam.near
				var an := alto * 2.2                                   # pantalla de teléfono, apaisada
				if mal == "":
					for e in [Vector3(an, alto, -cam.near), Vector3(-an, alto, -cam.near), Vector3(an, -alto, -cam.near), Vector3(-an, -alto, -cam.near)]:
						if _corta(o, cam.global_transform * e):
							mal = "malla"
							break
				if mal == "":
					var cab: Vector3 = p.get_global_transform_interpolated().origin + Vector3.UP * (cam._eye * 0.95)
					var pv: Vector3 = cam.get("pivote") if cam.get("pivote") != null else cab
					if _corta(cab, pv) or _corta(pv, o):
						mal = "detras"
				if mal != "":
					vistos[mal] += 1
					if peor.size() < 6 and (peor.is_empty() or peor[-1][1] != _k):
						peor.append([mal, _k, s.xf.affine_inverse() * p.global_position, s.xf.affine_inverse() * o, "cerca %.2f" % cam.near, cual.map(func(q): return (s.xf.affine_inverse() * q).snapped(Vector3.ONE * 0.01)) if mal != "choque" else ""])
		print("%s: choque %d · malla %d · detrás %d" % [id, vistos.choque - antes.choque, vistos.malla - antes.malla, vistos.detras - antes.detras])
		for q in peor:
			print("     ", q)
	fallas = vistos.choque + vistos.malla + vistos.detras
	print("cuadros %d (%d con la cabeza metida en algo sin choque) · %s" % [cuadros, dentro, vistos])
	print("== CÁMARA: %d fallas ==" % fallas)
	get_tree().quit()
