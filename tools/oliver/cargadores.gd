extends Node
## CARGADORES DE REPUESTO QUE SE VEN EN EL CHALECO: saca de cada arma larga los triángulos de su propio cargador (la caja «mag» de data/agarres.json) y los deja como van
## en el bolsillo: boca abajo, de plano contra el pecho, con el centro de la parte que asoma en el medio de la boca y sólo lo que se ve (lo de adentro no se dibuja).
##   xvfb-run -a godot --path . --rendering-driver opengl3 tools/oliver/cargadores.tscn [-- <foto.png>]   → assets/equipo/oliver/cargadores.res
## Ejes del bolsillo (data/oliver.json → bolsillo): el origen en el centro de la boca, x para afuera, y para abajo, z de costado. HONDO: de la boca al fondo (m). ANCHO: lo que entra de costado.
const HONDO := 0.098
const ANCHO := 0.076
const GRUESO := 0.034
const ASOMA := 0.045                 ## lo mínimo que tiene que salir para poder agarrarlo

func _ready() -> void:
	var ag: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/agarres.json"))
	var o := {}
	for id in ag:
		if not (ag[id] is Dictionary and ag[id].has("mag") and Firearm.models().has(id)):
			continue
		var f := Firearm.create(id)
		if not f.is_pistol:
			var r := _saca(f, ag[id].mag)
			if not r.is_empty():
				o[id] = r
		f.free()
	var res := Resource.new()
	res.set_meta("cargadores", o)
	print("CARGADORES ", o.size(), " guardado ", ResourceSaver.save(res, "res://assets/equipo/oliver/cargadores.res", ResourceSaver.FLAG_COMPRESS))
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		await _foto(o, a[0])
	get_tree().quit()

## Los puntos de un triángulo por debajo de y (en el arma), recortado: [[punto, [peso de cada vértice]]…]
func _corta(q: Array, y: float) -> Array:
	var de := [[q[0], Vector3(1, 0, 0)], [q[1], Vector3(0, 1, 0)], [q[2], Vector3(0, 0, 1)]]
	var o := []
	for j in 3:
		var a: Array = de[j]
		var b: Array = de[(j + 1) % 3]
		if a[0].y <= y:
			o.append(a)
		if (a[0].y - y) * (b[0].y - y) < 0.0:
			var t: float = (y - a[0].y) / (b[0].y - a[0].y)
			o.append([(a[0] as Vector3).lerp(b[0], t), (a[1] as Vector3).lerp(b[1], t)])
	return o

## Medidas del corte a la altura y: [z menor, z mayor, x menor, x mayor]
func _seccion(tr: Array, y: float) -> Array:
	var r := [9.0, -9.0, 9.0, -9.0]
	for t in tr:
		for j in 3:
			var p: Vector3 = t[4][j]
			var q: Vector3 = t[4][(j + 1) % 3]
			if (p.y - y) * (q.y - y) <= 0.0 and absf(p.y - q.y) > 1e-6:
				var w := p.lerp(q, (y - p.y) / (q.y - p.y))
				r = [minf(r[0], w.z), maxf(r[1], w.z), minf(r[2], w.x), maxf(r[3], w.x)]
	return r

## [[malla (nº), superficie, vértices, normales, tangentes, uv, uv2 o null]…]
func _saca(f: Firearm, b: Dictionary) -> Array:
	var c := Vector3(b.c[0], b.c[1], b.c[2])
	var h := Vector3(b.h[0], b.h[1], b.h[2])
	var top: float = b.get("top", c.y + h.y)
	var todo := []                                  # [malla, superficie, arrays, [3 índices], [3 puntos]]
	var ms := f.model.find_children("*", "MeshInstance3D", true, false)
	for k in ms.size():
		var rel := Transform3D()
		var p: Node = ms[k]
		while p != f.model:
			rel = (p as Node3D).transform * rel
			p = p.get_parent()
		var me: Mesh = ms[k].mesh
		for si in me.get_surface_count():
			var a := me.surface_get_arrays(si)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for i in range(0, ix.size(), 3):
				todo.append([k, si, a, [ix[i], ix[i + 1], ix[i + 2]], [rel * v[ix[i]], rel * v[ix[i + 1]], rel * v[ix[i + 2]]]])
	var fondo := 9.0
	for t in todo:
		var m: Vector3 = (t[4][0] + t[4][1] + t[4][2]) / 3.0
		if absf(m.y - c.y) < h.y and absf(m.z - c.z) < h.z and not t[4].any(func(w): return absf(w.x) > 0.022):
			for q in t[4]: fondo = minf(fondo, q.y)
	if fondo > 8.0:
		return []
	var largo := top - fondo
	var adentro := minf(HONDO, largo - ASOMA)          # cuánto entra
	if adentro < 0.03:
		return []
	var boca := top - adentro
	var tr := []                                    # lo que asoma (y dos dedos más, adentro del bolsillo): [..., polígono]
	for t in todo:
		var po := _corta(t[4], boca + 0.036)
		if po.size() < 3:
			continue
		var m := Vector3.ZERO
		for q in po: m += q[0] / po.size()
		if m.y < fondo - 0.004 or absf(m.z - c.z) > h.z or po.any(func(q): return absf(q[0].x) > 0.022 or absf(q[0].z - c.z) > h.z + 0.012):
			continue
		tr.append(t + [po])
	var a0 := _seccion(tr, boca)
	var corto := boca - fondo < 0.065                        # en los cortos la base en diagonal engaña: se mide más arriba
	var ya := boca + 0.034 if corto else boca
	var yb := lerpf(boca, fondo, 0.32 if corto else 0.72)
	var b0 := _seccion(tr, ya)
	var a1 := _seccion(tr, yb)
	if a0[1] < a0[0] or a1[1] < a1[0] or b0[1] < b0[0]:
		return []
	var o := Vector3((a0[2] + a0[3]) * 0.5, boca, (a0[0] + a0[1]) * 0.5)
	var giro := Basis(Vector3.RIGHT, atan2((a1[0] + a1[1] - b0[0] - b0[1]) * 0.5, ya - yb))          # lo que asoma, derecho para arriba
	var ang := absf(giro.get_euler().x)
	if a0[3] - a0[2] < 0.006 or ang > 0.8:                 # no es un cargador entero
		return []
	var ancho: float = (a0[1] - a0[0]) * cos(ang)
	var ez := minf(1.0, ANCHO / ancho)
	var ex := minf(1.0, GRUESO / maxf(a0[3] - a0[2], 0.001))
	print("%-15s largo %3d mm · en la boca %2d × %3d mm · asoma %3d · enderezado %2d°%s" % [f.id, largo * 1000, (a0[3] - a0[2]) * 1000, ancho * 1000, (largo - adentro) * 1000, rad_to_deg(ang), "" if ez > 0.999 and ex > 0.999 else " · ajustado ×%.2f ×%.2f" % [ex, ez]])
	var sal := {}
	for t in tr:
		var k := Vector2i(t[0], t[1])
		if not sal.has(k):
			sal[k] = [t[0], t[1], PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedVector2Array(), PackedVector2Array() if t[2][Mesh.ARRAY_TEX_UV2] != null else null]
		var s: Array = sal[k]
		var de: Array = t[3]
		var me := func(arr, w: Vector3): return arr[de[0]] * w.x + arr[de[1]] * w.y + arr[de[2]] * w.z
		var po: Array = t[5]
		for n in range(1, po.size() - 1):
			for q in [po[0], po[n], po[n + 1]]:
				var p: Vector3 = giro * ((q[0] as Vector3) - o)
				s[2].append(Vector3(p.x * ex, p.y, p.z * ez))
				s[3].append((giro * (me.call(t[2][Mesh.ARRAY_NORMAL], q[1]) as Vector3)).normalized())
				if t[2][Mesh.ARRAY_TANGENT] != null:
					var ta: PackedFloat32Array = t[2][Mesh.ARRAY_TANGENT]
					var g: Vector3 = giro * Vector3(ta[de[0] * 4], ta[de[0] * 4 + 1], ta[de[0] * 4 + 2])
					s[4].append_array([g.x, g.y, g.z, ta[de[0] * 4 + 3]])
				s[5].append(me.call(t[2][Mesh.ARRAY_TEX_UV], q[1]) if t[2][Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO)
				if s[6] != null: s[6].append(me.call(t[2][Mesh.ARRAY_TEX_UV2], q[1]))
	return sal.values()

func _foto(o: Dictionary, r: String) -> void:
	var ROPA = load("res://systems/actor/ropa.gd")
	var w := WorldEnvironment.new()
	w.environment = Environment.new()
	w.environment.background_mode = Environment.BG_COLOR
	w.environment.background_color = Color(0.5, 0.52, 0.55)
	add_child(w)
	var ch: Dictionary = ROPA.datos().ch_asalto
	var piel: Skin = load("res://assets/equipo/oliver/piel.res")
	var k := 0
	for id in o:
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3((k % 9 - 4) * 0.34, (2 - k / 9) * 0.34, 0)
		k += 1
		var m := MeshInstance3D.new()
		m.mesh = ROPA.suelta("ch_asalto")
		m.position = m.mesh.get_meta("centro")
		m.material_override = ROPA.material()
		ROPA.pintar(m.material_override, {"chaleco": "coyote"}, "")
		n.add_child(m)
		var f := Firearm.create(id)
		var c = load("res://systems/actor/equipo.gd").malla_cargadores(f, 3, "ch_asalto")
		var mi := MeshInstance3D.new()
		mi.mesh = c
		n.add_child(mi)
		var l := Label3D.new()
		l.text = id
		l.pixel_size = 0.0012
		l.position = Vector3(0, 1.36, 0.3)
		n.add_child(l)
		for i in piel.get_bind_count():
			if str(piel.get_bind_name(i)) == "mixamorig_Spine2":
				mi.transform = piel.get_bind_pose(i).affine_inverse()
		f.free()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.75
	add_child(cam)
	cam.position = Vector3(0.0, 1.15, 3.0)
	for i in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(r)
