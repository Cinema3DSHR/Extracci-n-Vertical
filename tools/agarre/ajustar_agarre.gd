extends Node
## AGARRE POR ARMA: para cada una de las 71 armas cierra los dedos del operador hasta que TOCAN la superficie real del modelo (empuñadura,
## guardamanos o empuñadura vertical, gatillo) y mide a qué distancia queda la palma. Escribe data/agarres.json:
##   {<arma>: {"r": {dedo: [g1, g2, g3]}, "l": {...}, "r_gatillo": [g1, g2, g3], "r_palma": m, "l_palma": m}}
## Los ángulos (grados) son los de ArmIK._apply_curl (mismo eje de flexión por falange). La mano se ubica EXACTAMENTE como en el juego
## (WeaponGrip.hand_frame sobre los marcadores Grip / Support), así que lo que toca acá toca en el juego.
## Uso: godot --headless --path . tools/agarre/ajustar_agarre.tscn -- [arma ...]
const P := "mixamorig_"
const R_DEDO := 0.0085           ## radio del dedo con guante (m), medido sobre la malla de la mano del operador
const R_PALMA := 0.014           ## media palma (hueso → piel)
## proporción de flexión entre falanges (el dedo se cierra como uno real: la segunda falange más, la punta menos)
const PATRON := {"Thumb": [0.45, 0.5, 0.4], "Index": [0.85, 1.0, 0.7], "Middle": [0.85, 1.0, 0.7], "Ring": [0.85, 1.0, 0.7], "Pinky": [0.85, 1.0, 0.7]}
const MAX_DEG := 100.0
## Cajas de cargador revisadas a ojo (tests/cargadores_shots) que agarran otra pieza o sólo la punta: esas armas usan el cargador genérico.
const MAG_MAL := ["ar2_4", "ar_2", "ar_3", "bullpup_3", "flat_rifle_a", "flat_rifle_b", "scar", "cqbm4"]
const MIN_C := {"Thumb": 0.3, "Index": 0.35, "Middle": 0.48, "Ring": 0.5, "Pinky": 0.5}   ## cierre mínimo (fracción de MAX_DEG)
var sk: Skeleton3D
var fingers := {}                ## lado → dedo → [{bone, rest, axis}]
var tips := {}                   ## lado → dedo → hueso punta (4)
var palm_local := {}
var finger_local := {}
var hand_b := {}
var tris := PackedVector3Array()
var norms := PackedVector3Array()   ## normal (hacia afuera) de cada triángulo, de las normales de vértice
var near := PackedInt32Array()
var W := Transform3D()               ## arma delante del pecho (sólo para que el brazo no se estire en las fotos; el ajuste no depende de esto)       ## triángulos cerca de la mano actual

func _ready() -> void:
	var ids := Array(OS.get_cmdline_user_args())
	var all := Firearm.all_stats()
	if ids.is_empty():
		for k in all:
			ids.append(k)
	var root := CharacterModel.instantiate("alfa")
	add_child(root)
	sk = CharacterModel.find_skeleton(root)
	for c in sk.get_children():
		if c is SkeletonModifier3D:
			(c as SkeletonModifier3D).active = false
	var ap := root.find_child("AnimationPlayer", true, false)
	if ap:
		ap.queue_free()
	_setup()
	var out := {}
	var path := "res://data/agarres.json"
	if FileAccess.file_exists(path):
		out = JSON.parse_string(FileAccess.get_file_as_string(path))
	for id in ids:
		var st: Dictionary = all[id]
		var model := str(st.model)
		var mk: Dictionary = Firearm.models().get(model, {})
		var mp := "res://assets/lined/weapons_skin/%s.scn" % model
		if not ResourceLoader.exists(mp):
			continue
		var w := (load(mp) as PackedScene).instantiate() as Node3D
		var sh := sk.get_bone_global_rest(sk.find_bone(P + "RightShoulder")).origin
		var fwd := 1.0 if sk.get_bone_global_rest(sk.find_bone(P + "LeftToeBase")).origin.z > sk.get_bone_global_rest(sk.find_bone(P + "LeftFoot")).origin.z else -1.0
		W = Transform3D(Basis(Vector3.UP, PI if fwd > 0 else 0.0), Vector3.ZERO)
		W.origin = sh + Vector3(0, -0.25, 0.35 * fwd) - W.basis * _mk(w, "Grip", Firearm.models().get(model, {}).get("markers", {}))
		_load_tris(w)
		var markers: Dictionary = mk.get("markers", {})
		var grip := _mk(w, "Grip", markers)
		var sup := _mk(w, "Support", markers)
		var pistol := str(st.hold) == "pistol"
		var kind := str(mk.get("support_kind", "rail"))
		var res := {"model": model}
		var g0 := grip
		var corte := _empunadura(grip)
		if bool(mk.get("has_mag", false)) and not pistol and str(st.get("class", "")) != "shotgun" and not id in MAG_MAL:      # escopetas: carga de a cartucho
			var cg := _cargador(g0, sup, corte)
			if not cg.is_empty():
				res["mag"] = cg
		if not corte.is_empty():
			grip = _marcador_ajustado(grip, corte, pistol)
			res["empunadura"] = [snappedf(_tope, 0.001), snappedf(corte[corte.size() - 1].y, 0.001)]
			res["grip"] = [snappedf(grip.x, 0.0001), snappedf(grip.y, 0.0001), snappedf(grip.z, 0.0001)]
			var prev: Dictionary = out.get(id, {})
			res["grip_antes"] = prev.get("grip_antes", [g0.x, g0.y, g0.z])          # el marcador ORIGINAL (antes del primer ajuste)
		var fr := WeaponGrip.hand_frame(W, grip, true, pistol)
		res["r_palma"] = snappedf(_palm_dist(fr), 0.001)
		res["r"] = _solve_hand("Right", fr, ["Thumb", "Middle", "Ring", "Pinky"])
		res["r_gatillo"] = _solve_finger("Right", "Index", fr)   # mismo _gather que la mano derecha
		var idx := (res.r_gatillo as Array)
		res["r"]["Index"] = [snappedf(float(idx[0]) * 0.25, 0.1), snappedf(float(idx[1]) * 0.2, 0.1), snappedf(float(idx[2]) * 0.2, 0.1)]   # fuera del gatillo: estirado sobre el cajón
		if not pistol or kind == "pistol":
			var fl := WeaponGrip.hand_frame(W, sup, false, pistol, kind)
			res["l_palma"] = snappedf(_palm_dist(fl), 0.001)
			if pistol:
				res["l"] = {}            # pistola: la izquierda envuelve la derecha (perfil fijo de ArmIK)
			else:
				res["l"] = _solve_hand("Left", fl, ["Thumb", "Index", "Middle", "Ring", "Pinky"])
		out[id] = res
		if OS.get_environment("AGARRE_FOTOS") != "":
			await _fotos(id, w, res, fr, sup, pistol, kind)
		w.free()
		print("AGARRE ", id, " palma d=", res.r_palma, " l=", res.get("l_palma", "-"), " r=", res.r, " gatillo=", res.r_gatillo)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t", true))
	f.close()
	root.free()
	get_tree().quit()

func _mk(w: Node3D, n: String, markers: Dictionary) -> Vector3:
	var node := w.get_node_or_null(n) as Node3D
	if node:
		return node.position
	var a: Array = markers.get(n, [0, 0, 0])
	return Vector3(a[0], a[1], a[2])

func _load_tris(w: Node3D) -> void:
	tris = PackedVector3Array()
	norms = PackedVector3Array()
	for mi in w.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		var xf := (mi as Node3D).transform
		var p := mi.get_parent()
		while p != null and p != w:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		xf = W * xf
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if v.is_empty():
				continue
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var idx = a[Mesh.ARRAY_INDEX]
			var ii := PackedInt32Array()
			if idx == null or (idx as PackedInt32Array).is_empty():
				ii.resize(v.size())
				for i in v.size():
					ii[i] = i
			else:
				ii = idx
			for t in range(0, ii.size() - 2, 3):
				for k in 3:
					tris.append(xf * v[ii[t + k]])
				var n := Vector3.ZERO
				if nn.size() == v.size():
					n = nn[ii[t]] + nn[ii[t + 1]] + nn[ii[t + 2]]
				if n.length_squared() < 1e-8:
					n = (v[ii[t + 1]] - v[ii[t]]).cross(v[ii[t + 2]] - v[ii[t]])
				norms.append((xf.basis * n).normalized())

func _setup() -> void:
	for side in ["Left", "Right"]:
		var hb := sk.find_bone(P + side + "Hand")
		hand_b[side] = hb
		var rg := sk.get_bone_global_rest(hb)
		palm_local[side] = (rg.basis.inverse() * Vector3.DOWN).normalized()
		finger_local[side] = (rg.basis.inverse() * (sk.get_bone_global_rest(sk.find_bone(P + side + "HandMiddle1")).origin - rg.origin)).normalized()
		fingers[side] = {}
		tips[side] = {}
		for f in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			var list := []
			for k in [1, 2, 3]:
				var b := sk.find_bone(P + side + "Hand" + f + str(k))
				var child := sk.find_bone(P + side + "Hand" + f + str(k + 1))
				var rest_g := sk.get_bone_global_rest(b)
				var fl := (rest_g.basis.inverse() * (sk.get_bone_global_rest(child).origin - rest_g.origin)).normalized()
				var pl := (rest_g.basis.inverse() * Vector3.DOWN).normalized()
				if f == "Thumb":
					var mid := sk.get_bone_global_rest(sk.find_bone(P + side + "HandMiddle1")).origin + Vector3.DOWN * 0.03
					pl = (rest_g.basis.inverse() * (mid - rest_g.origin)).normalized()
				list.append({"bone": b, "rest": sk.get_bone_rest(b).basis.get_rotation_quaternion(), "axis": fl.cross(pl).normalized()})
			fingers[side][f] = list
			tips[side][f] = sk.find_bone(P + side + "Hand" + f + "4")

## Pone la mano (hueso) en el marco del juego, con todos los dedos estirados.
func _place(side: String, frame: Dictionary) -> void:
	for f in fingers[side]:
		for e in fingers[side][f]:
			sk.set_bone_pose_rotation(e.bone, e.rest)
	var hb: int = hand_b[side]
	var scl := sk.get_bone_global_pose(hb).basis.get_scale()
	var b := WeaponGrip.frame_basis(finger_local[side], palm_local[side], frame.finger, frame.palm)
	sk.set_bone_global_pose(hb, Transform3D(b.orthonormalized().scaled(scl), frame.wrist))
	sk.force_update_all_bone_transforms()

func _set_curl(side: String, f: String, c: float) -> void:
	var pat: Array = PATRON[f]
	var list: Array = fingers[side][f]
	for k in 3:
		var e: Dictionary = list[k]
		sk.set_bone_pose_rotation(e.bone, e.rest * Quaternion(e.axis, deg_to_rad(MAX_DEG * c * float(pat[k]))))
	sk.force_update_all_bone_transforms()

func _pts(side: String, f: String) -> PackedVector3Array:
	var list: Array = fingers[side][f]
	var out := PackedVector3Array()
	for k in 3:
		out.append(sk.get_bone_global_pose(list[k].bone).origin)
	var tb: int = tips[side][f]
	if tb >= 0:
		out.append(sk.get_bone_global_pose(tb).origin)
	else:
		out.append(out[2] + (out[2] - out[1]) * 0.8)
	return out

## Muestras sobre el dedo: [proximal..., media..., distal...]
func _samples(side: String, f: String) -> PackedVector3Array:
	var p := _pts(side, f)
	return PackedVector3Array([p[0].lerp(p[1], 0.4), p[0].lerp(p[1], 0.8), p[1].lerp(p[2], 0.4), p[1].lerp(p[2], 0.8), p[2].lerp(p[3], 0.4), p[3]])

## Distancia CON SIGNO a la superficie (negativa = adentro del arma), por la normal del triángulo más cercano.
func _sd(s: Vector3) -> float:
	var best := 9.0
	var sign_ := 1.0
	for t in near:
		var i := t * 3
		var q := _closest_tri(s, tris[i], tris[i + 1], tris[i + 2])
		var d := s.distance_to(q)
		if d < best:
			best = d
			sign_ = 1.0 if (s - q).dot(norms[t]) >= 0.0 else -1.0
	return best * sign_

## Triángulos a menos de 14 cm del centro de la mano (acelera todo lo demás).
func _gather(frame: Dictionary) -> void:
	near = PackedInt32Array()
	var c: Vector3 = (frame.wrist as Vector3) + (frame.finger as Vector3) * 0.08
	var bb := AABB(c - Vector3.ONE * 0.14, Vector3.ONE * 0.28)
	for t in norms.size():
		var i := t * 3
		if bb.intersects(AABB(tris[i], Vector3.ZERO).expand(tris[i + 1]).expand(tris[i + 2])):
			near.append(t)

func _palm_dist(frame: Dictionary) -> float:
	_gather(frame)
	var best := 9.0
	for t in [0.05, 0.075, 0.095]:
		var s: Vector3 = (frame.wrist as Vector3) + (frame.finger as Vector3) * t
		best = minf(best, _sd(s))
	return best

## Costo de una flexión: penetración (fuerte) + que la punta y la falange media no queden en el aire (contacto).
func _cost(side: String, f: String) -> float:
	var sm := _samples(side, f)
	var cost := 0.0
	var tip := 9.0
	for k in sm.size():
		var d := _sd(sm[k]) - R_DEDO
		if d < 0.0:
			cost += d * d * 400.0
		if k >= 2:
			tip = minf(tip, d)
	if tip > 0.0:
		cost += tip * tip * (4.0 if f != "Thumb" else 1.0)
	return cost

## Cierra el dedo como uno real (proporción fija entre falanges) y se detiene en el PRIMER contacto desde afuera: sigue la trayectoria
## de la articulación media, la distal y la punta; cada cruce con la malla cambia adentro/afuera (paridad), así un dedo que arranca
## atravesando el arma no cuenta como contacto. Devuelve los 3 ángulos (grados).
func _solve_finger(side: String, f: String, frame: Dictionary) -> Array:
	_place(side, frame)
	var steps := 50
	_set_curl(side, f, 0.0)
	var prev := _track(side, f)
	var inside := []
	var lejos := []          # sólo cuenta el contacto por cercanía de una articulación que arrancó lejos del arma
	for q in prev:
		inside.append(_inside(q))
		lejos.append(_dist(q) > R_DEDO * 2.0)
	var c_hit := 0.9
	for i in range(1, steps + 1):
		var c := float(i) / steps
		_set_curl(side, f, c)
		var cur := _track(side, f)
		var hit := false
		for k in cur.size():
			var n := _crossings(prev[k], cur[k])
			if n % 2 == 1:
				if not inside[k]:
					hit = true          # entró: el contacto fue en el paso anterior
				inside[k] = not inside[k]
			elif not inside[k] and lejos[k] and _dist(cur[k]) < R_DEDO:
				hit = true
		if hit:
			c_hit = float(i - 1) / steps if i > 1 else 0.0
			break
		prev = cur
	# mínimo de cierre: una mano que agarra nunca deja dedos rectos (si el contacto salió antes, es que el dedo ya rozaba la pieza:
	# se acepta un poco de penetración antes que un dedo tieso) y máximo de puño
	c_hit = clampf(c_hit, MIN_C.get(f, 0.0), 0.9)
	var pat: Array = PATRON[f]
	return [snappedf(MAX_DEG * c_hit * float(pat[0]), 0.1), snappedf(MAX_DEG * c_hit * float(pat[1]), 0.1), snappedf(MAX_DEG * c_hit * float(pat[2]), 0.1)]

func _track(side: String, f: String) -> PackedVector3Array:
	var p := _pts(side, f)
	return PackedVector3Array([p[1].lerp(p[2], 0.5), p[2], p[2].lerp(p[3], 0.5), p[3]])

func _dist(s: Vector3) -> float:
	var best := 9.0
	for t in near:
		var i := t * 3
		best = minf(best, s.distance_to(_closest_tri(s, tris[i], tris[i + 1], tris[i + 2])))
	return best

func _crossings(a: Vector3, b: Vector3) -> int:
	var n := 0
	var d := b - a
	var L := d.length()
	if L < 1e-6:
		return 0
	d /= L
	for t in near:
		var i := t * 3
		var r = Geometry3D.ray_intersects_triangle(a, d, tris[i], tris[i + 1], tris[i + 2])
		if r != null and a.distance_to(r) <= L:
			n += 1
	return n

## Adentro del arma: paridad de cruces de un rayo largo (dos direcciones; si no coinciden, se toma «afuera»).
func _inside(p: Vector3) -> bool:
	var r1 := _crossings(p, p + Vector3(0.0137, 0.4, 0.0091))
	var r2 := _crossings(p, p + Vector3(0.4, -0.0113, 0.0071))
	return r1 % 2 == 1 and r2 % 2 == 1

func _set_curl2(side: String, f: String, c1: float, c2: float) -> void:
	var pat: Array = PATRON[f]
	var list: Array = fingers[side][f]
	for k in 3:
		var e: Dictionary = list[k]
		var c := c1 if k == 0 else c2
		sk.set_bone_pose_rotation(e.bone, e.rest * Quaternion(e.axis, deg_to_rad(MAX_DEG * c * float(pat[k]))))
	sk.force_update_all_bone_transforms()

func _solve_hand(side: String, frame: Dictionary, list: Array) -> Dictionary:
	_gather(frame)
	var out := {}
	for f in list:
		out[f] = _solve_finger(side, f, frame)
	return out

## Fotos de control: arma en el espacio del esqueleto, manos con los ángulos resueltos, 4 vistas cercanas.
func _fotos(id: String, w: Node3D, res: Dictionary, fr: Dictionary, sup: Vector3, pistol: bool, kind: String) -> void:
	var dir := OS.get_environment("AGARRE_FOTOS")
	DirAccess.make_dir_recursive_absolute(dir)
	sk.add_child(w)
	w.transform = W
	_pose_hand("Right", fr, res.r)
	var fl := {}
	if res.has("l") and not (res.l as Dictionary).is_empty():
		fl = WeaponGrip.hand_frame(W, sup, false, pistol, kind)
		_pose_hand("Left", fl, res.l)
	var oculto := StandardMaterial3D.new()
	oculto.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	oculto.albedo_color = Color(0, 0, 0, 0)
	for mi in sk.get_parent().find_children("*", "MeshInstance3D", true, false):
		if w.is_ancestor_of(mi):
			continue
		var m := mi as MeshInstance3D
		if m.skeleton == NodePath() or m.mesh.get_surface_count() < 2:
			m.visible = false
		else:
			m.set_surface_override_material(0, oculto)
			var sm := ShaderMaterial.new()
			sm.shader = Shader.new()
			sm.shader.code = "shader_type spatial; render_mode cull_disabled, unshaded; uniform vec3 c0; uniform vec3 c1; varying vec3 wp; void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; } void fragment(){ if (min(distance(wp,c0),distance(wp,c1)) > 0.1) { discard; } float f = 0.35 + 0.65 * max(dot(NORMAL, normalize(vec3(0.3,0.8,0.5))), 0.0); ALBEDO = vec3(0.75,0.6,0.45) * f; }"
			var hc := func(side: String) -> Vector3:
				var hb: int = hand_b[side]
				var gx := sk.global_transform * sk.get_bone_global_pose(hb)
				return gx.origin + (gx.basis * finger_local[side]).normalized() * 0.07
			sm.set_shader_parameter("c0", hc.call("Right"))
			sm.set_shader_parameter("c1", hc.call("Left") if (res.has("l") and not (res.l as Dictionary).is_empty()) else Vector3(99, 99, 99))
			m.set_surface_override_material(1, sm)
	var cam := Camera3D.new()
	cam.fov = 40
	cam.near = 0.02
	add_child(cam)
	cam.current = true
	var g: Vector3 = (fr.wrist as Vector3) + (fr.finger as Vector3) * 0.06
	var dirs := {"der": W.basis * Vector3(1, 0.15, 0.1), "izq": W.basis * Vector3(-1, 0.15, 0.1), "abajo": W.basis * Vector3(0.3, -1, 0.2), "atras": W.basis * Vector3(0.2, 0.3, 1)}
	for k in dirs:
		var at := sk.global_transform * g
		cam.global_position = at + (dirs[k] as Vector3).normalized() * 0.24
		cam.look_at(at, Vector3.UP if k != "abajo" else W.basis * Vector3.FORWARD)
		for i in 4:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(dir.path_join("%s_%s.png" % [id, k]))
	if not fl.is_empty():
		var gl: Vector3 = (fl.wrist as Vector3) + (fl.finger as Vector3) * 0.06
		for k in ["izq", "abajo"]:
			var at := sk.global_transform * gl
			cam.global_position = at + (dirs[k] as Vector3).normalized() * 0.26
			cam.look_at(at, Vector3.UP if k != "abajo" else W.basis * Vector3.FORWARD)
			for i in 4:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(dir.path_join("%s_zl_%s.png" % [id, k]))
	cam.queue_free()
	sk.remove_child(w)

func _pose_hand(side: String, frame: Dictionary, curls: Dictionary) -> void:
	_place(side, frame)
	for f in curls:
		var a: Array = curls[f]
		var list: Array = fingers[side][f]
		for k in 3:
			sk.set_bone_pose_rotation(list[k].bone, list[k].rest * Quaternion(list[k].axis, deg_to_rad(float(a[k]))))
	sk.force_update_all_bone_transforms()

## Silueta lateral (proyección de todos los triángulos sobre el plano z‑y, celdas de 2 mm, con el x máximo de cada celda) alrededor del
## marcador; sigue la empuñadura de pistola (el tramo detrás del guardamonte) hacia abajo.
## Devuelve [{y, zf (frente), zb (atrás), xr (lado derecho)}] o [] si el arma no tiene empuñadura de pistola reconocible.
const CEL := 0.002
var _tope := 0.0
## Silueta lateral (proyección de todos los triángulos sobre el plano z‑y, celdas de 2 mm, con el x máximo de cada celda) en una ventana
## alrededor del punto (zc, yc); la recorre de abajo hacia arriba armando TRAMOS verticales (cada fila continúa el tramo cuyo centro está a
## menos de 1,2 cm; piezas de 1,4 a 8 cm de ancho). Devuelve [[{y, zf, zb, xr}, ...] de arriba hacia abajo, ...].
func _tramos(zc: float, yc: float, y_max: float) -> Array:
	var z0 := zc - 0.12
	var y0 := yc - 0.2
	var nz := int(0.30 / CEL)
	var ny := int(0.24 / CEL)
	var grid := PackedFloat32Array()
	grid.resize(nz * ny)
	grid.fill(-1.0)
	var wi := W.affine_inverse()
	for i in range(0, tris.size(), 3):
		var a := wi * tris[i]
		var b := wi * tris[i + 1]
		var c := wi * tris[i + 2]
		var lo := Vector2(minf(a.z, minf(b.z, c.z)), minf(a.y, minf(b.y, c.y)))
		var hi := Vector2(maxf(a.z, maxf(b.z, c.z)), maxf(a.y, maxf(b.y, c.y)))
		var iz0 := maxi(int((lo.x - z0) / CEL), 0)
		var iz1 := mini(int((hi.x - z0) / CEL), nz - 1)
		var iy0 := maxi(int((lo.y - y0) / CEL), 0)
		var iy1 := mini(int((hi.y - y0) / CEL), ny - 1)
		if iz0 > iz1 or iy0 > iy1:
			continue
		var xm := maxf(a.x, maxf(b.x, c.x))
		var A := Vector2(a.z, a.y)
		var B := Vector2(b.z, b.y)
		var C := Vector2(c.z, c.y)
		var area := (B - A).cross(C - A)
		for iy in range(iy0, iy1 + 1):
			for iz in range(iz0, iz1 + 1):
				var P2 := Vector2(z0 + (iz + 0.5) * CEL, y0 + (iy + 0.5) * CEL)
				var inside := false
				if absf(area) < 1e-10:
					inside = Geometry2D.get_closest_point_to_segment(P2, A, B).distance_to(P2) < CEL * 0.6 or Geometry2D.get_closest_point_to_segment(P2, B, C).distance_to(P2) < CEL * 0.6
				else:
					var w1 := (B - P2).cross(C - P2) / area
					var w2 := (C - P2).cross(A - P2) / area
					inside = w1 >= -0.02 and w2 >= -0.02 and (1.0 - w1 - w2) >= -0.02
				if inside:
					var k := iy * nz + iz
					grid[k] = maxf(grid[k], xm)
	var tracks := []
	for iy in ny:
		var y := y0 + (iy + 0.5) * CEL
		if y > y_max:
			break
		var spans := []
		var cur = null
		for iz in nz:
			var v := grid[iy * nz + iz]
			if v > -0.5:
				if cur == null:
					cur = [iz, iz, v]
				else:
					cur[1] = iz
					cur[2] = maxf(cur[2], v)
			elif cur != null:
				spans.append(cur)
				cur = null
		if cur != null:
			spans.append(cur)
		var used := {}
		for sp in spans:
			var zf: float = z0 + sp[0] * CEL
			var zb: float = z0 + (sp[1] + 1) * CEL
			if zb - zf < 0.014 or zb - zf > 0.08:
				continue
			var cz := (zf + zb) * 0.5
			var bi := -1
			for ti in tracks.size():
				var t: Dictionary = tracks[ti]
				if t.open and not used.has(ti) and absf(t.c - cz) < 0.012:
					if bi < 0 or absf(t.c - cz) < absf(tracks[bi].c - cz):
						bi = ti
			if bi < 0:
				tracks.append({"rows": [], "c": cz, "open": true})
				bi = tracks.size() - 1
			used[bi] = true
			var best: Dictionary = tracks[bi]
			best.c = cz
			best.rows.push_front({"y": y, "zf": zf, "zb": zb, "xr": sp[2]})
		for ti in tracks.size():
			if tracks[ti].open and not used.has(ti):
				tracks[ti].open = false
	return tracks.map(func(t): return t.rows)

## Empuñadura de pistola: el tramo de al menos 3,6 cm que llega cerca del cajón, con centro cerca (y un poco detrás) del marcador.
func _empunadura(g: Vector3) -> Array:
	var out := []
	var score := INF
	for rows in _tramos(g.z, g.y, g.y + 0.08):
		if rows.size() < 18 or rows[0].y < g.y - 0.09:
			continue
		var mc := 0.0
		for r in rows:
			mc += (r.zf + r.zb) * 0.5
		mc /= rows.size()
		if mc < g.z - 0.04 or mc > g.z + 0.10:
			continue
		var sc := absf(mc - (g.z + 0.02))
		if sc < score:
			score = sc
			out = rows
	return out

## Caja del CARGADOR (espacio del arma): el tramo de al menos 5 cm debajo del cajón más cercano al brocal estimado (delante de la empuñadura).
## Arriba se corta 4 mm debajo del borde del cajón (lo de adentro no se ve). {} si no se encuentra.
func _cargador(g_old: Vector3, sup: Vector3, grip_rows: Array) -> Dictionary:
	var zt := lerpf(g_old.z, sup.z, 0.28)
	var best := _cargador_en(zt, g_old, grip_rows, false)
	if best.is_empty():
		best = _cargador_en(g_old.z + 0.12, g_old, grip_rows, true)       # bullpup: el cargador va DETRÁS de la empuñadura
	if best.is_empty():
		return {}
	best = _recortar_arriba(best, 0.015)
	if best.size() < 30:
		return {}
	var zf := INF
	var zb := -INF
	for r in best:
		zf = minf(zf, r.zf)
		zb = maxf(zb, r.zb)
	var top: float = best[0].y - 0.004
	var bot: float = best[best.size() - 1].y - 0.018          # abajo sobra margen: debajo del cargador no hay nada
	return {"c": [0.0, snappedf((top + bot) * 0.5, 0.0001), snappedf((zf + zb) * 0.5, 0.0001)], "h": [0.06, snappedf((top - bot) * 0.5, 0.0001), snappedf((zb - zf) * 0.5 + 0.008, 0.0001)], "top": snappedf(best[0].y, 0.0001)}

## Corta el tramo donde se ensancha o el frente salta (ahí empieza el cajón o el guardamonte), recorriendo desde la mitad hacia arriba.
func _recortar_arriba(rows: Array, salto := 0.006) -> Array:
	var n := rows.size()
	var anchos := []
	for i in range(n / 3, 2 * n / 3 + 1):
		anchos.append(float(rows[i].zb) - float(rows[i].zf))
	anchos.sort()
	var w_med: float = anchos[anchos.size() / 2]
	for i in range(n / 2, -1, -1):
		var w := float(rows[i].zb) - float(rows[i].zf)
		if w > w_med * 1.35 or absf(float(rows[i + 1].zf) - float(rows[i].zf)) > salto or absf(float(rows[i + 1].zb) - float(rows[i].zb)) > salto:
			return rows.slice(i + 1)
	return rows

func _cargador_en(zt: float, g_old: Vector3, grip_rows: Array, detras: bool) -> Array:
	var best := []
	var score := INF
	for rows in _tramos(zt, g_old.y, g_old.y + 0.03):
		if rows.size() < 25 or rows[0].y < g_old.y - 0.08:
			continue
		if not grip_rows.is_empty() and absf(rows[0].zf - grip_rows[0].zf) < 0.004 and absf(rows[rows.size() - 1].y - grip_rows[grip_rows.size() - 1].y) < 0.004:
			continue          # es la empuñadura
		var mc := 0.0
		for r in rows:
			mc += (r.zf + r.zb) * 0.5
		mc /= rows.size()
		if detras:
			if mc < g_old.z + 0.05 or mc > g_old.z + 0.22:
				continue
		elif mc > g_old.z - 0.02 or mc < zt - 0.12:
			continue          # el cargador va delante de la empuñadura
		var sc := absf(mc - zt)
		if sc < score:
			score = sc
			best = rows
	return best

## Mueve el marcador para que el nudillo del dedo medio quede en la esquina delantera‑derecha de la empuñadura, 3 cm debajo de su
## borde de arriba (el índice queda a la altura del gatillo y el meñique cerca de la base). Sólo traslada: la orientación de la mano es la del juego.
func _marcador_ajustado(g: Vector3, corte: Array, pistol: bool) -> Vector3:
	var n := corte.size()
	var anchos := []
	for i in range(n / 3, 2 * n / 3 + 1):
		anchos.append(float(corte[i].zb) - float(corte[i].zf))
	anchos.sort()
	var w_med: float = anchos[anchos.size() / 2]
	var top: float = corte[0].y
	for i in range(n / 2, -1, -1):
		var w := float(corte[i].zb) - float(corte[i].zf)
		if w > w_med * 1.35 or float(corte[i + 1].zf) - float(corte[i].zf) > 0.006:
			top = corte[i + 1].y
			break
	corte = corte.filter(func(c): return c.y <= top + 0.0001)
	_tope = top
	var yt := top - (0.026 if pistol else 0.03)
	var best: Dictionary = corte[0]
	for c in corte:
		if absf(c.y - yt) < absf(best.y - yt):
			best = c
	var target := Vector3(float(best.xr) + 0.004, yt, float(best.zf) + 0.002)
	var fr := WeaponGrip.hand_frame(W, g, true, pistol)
	_place("Right", fr)
	var m := W.affine_inverse() * sk.get_bone_global_pose(sk.find_bone(P + "RightHandMiddle1")).origin
	var ng := g + (target - m)
	ng.x = g.x
	return ng

static func _closest_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	return a + ab * (vb * den) + ac * (vc * den)
