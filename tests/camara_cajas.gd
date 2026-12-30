extends Node
## LO QUE SE VE Y NO TIENE CHOQUE (sillas, plantas, montantes, tachos): cajas SÓLO para la cámara de 3.ª persona (capa 128). Recorre la malla de cada módulo, busca lo que
## asoma fuera de los choques y lo guarda por celdas de medio metro. Volver a correrlo si cambia un módulo.
##   bash tools/mapas/camara_cajas.sh      → data/camara_cajas.json
const GameS := preload("res://systems/core/c90_game.gd")
func _ready() -> void:
	var g = GameS.new()
	g.map_script = load("res://systems/torre/mundo_map.gd")
	g.map_estilo = "mapa"; g.map_id = "nightfall"; g.map_variante = "29:5"; g.modo = "incursion"; g.modo_n = 0
	add_child(g)
	while g.camera == null or g.player == null: await get_tree().process_frame
	var e: PhysicsDirectSpaceState3D = g.player.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var b := SphereShape3D.new(); b.radius = 0.07
	q.shape = b; q.collision_mask = 1 | 2 | 16
	var a0 := OS.get_cmdline_user_args()
	var parte := int(a0[1])
	var de := int(a0[2])
	var hechos := {}
	var res := {}
	var n := 0
	for id in g.map._por:
		var s = g.map._por[id]
		if hechos.has(s.mod.id):
			continue
		hechos[s.mod.id] = true
		n += 1
		if n % de != parte:
			continue
		g.player.global_position = s.xf * s.mod.nav.p[0]
		g.map.set_focus(g.player.global_position)
		g.map.enfocar(g.map.piso_de(g.player.global_position.y), true)
		for _i in 8:
			await get_tree().physics_frame
		seed(hash(s.mod.id))
		var h := {}
		var ya := {}                                                  # cubitos de 5 cm ya mirados
		for zz in s.mod.zonas.values():
			var z = zz.malla
			if z == null:
				print("CAJAS sin malla ", s.mod.id)
				continue
			for i in z.get_surface_count():
				var ar0: Array = z.surface_get_arrays(i)
				var v0: PackedVector3Array = ar0[Mesh.ARRAY_VERTEX]
				var ix = ar0[Mesh.ARRAY_INDEX]
				if ix != null and ix.is_empty():
					ix = null
				for t in range(0, ix.size() if ix != null else v0.size(), 3):
					var a := v0[ix[t] if ix != null else t]
					var b1 := v0[ix[t + 1] if ix != null else t + 1]
					var c := v0[ix[t + 2] if ix != null else t + 2]
					if maxf(a.y, maxf(b1.y, c.y)) < 0.15:
						continue
					var ar := (b1 - a).cross(c - a).length() * 0.5
					for k in clampi(int(ar / 0.008), 1, 600):
						var u := sqrt(randf())
						var v := randf()
						var p := a * (1 - u) + b1 * (u * (1 - v)) + c * (u * v)
						var cu := Vector3i((p / 0.05).floor())
						if ya.has(cu):
							continue
						ya[cu] = true
						var am: int = s.mod.ambiente(p)
						var y0: float = s.mod.ambientes[am][4] if am >= 0 else 0.0
						if p.y - y0 < 0.15 or p.y - y0 > (minf(s.mod.ambientes[am][5] - 0.12, 3.4) if am >= 0 else 2.6):
							continue
						q.transform = Transform3D(Basis(), s.xf * p)
						if e.intersect_shape(q, 1).is_empty():
							var ce := Vector3i((p / 0.5).floor())
							if not h.has(ce):
								h[ce] = [0, p, p]
							h[ce][0] += 1
							h[ce][1] = h[ce][1].min(p)
							h[ce][2] = h[ce][2].max(p)
		var l := []
		for z in h.values():
			var d: Vector3 = z[2] - z[1]
			if z[0] >= 6 and d[d.max_axis_index()] > 0.12:
				l.append([z[1].x, z[1].y, z[1].z, z[2].x, z[2].y, z[2].z].map(func(x): return roundi(x * 100.0)))
		res[s.mod.id] = l
		print("CAJAS %s %d" % [s.mod.id, l.size()])
	var f := FileAccess.open(a0[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(res))
	f.close()
	get_tree().quit()
