extends SceneTree
## CAMUFLAJES GUILLI de Operación Nexus (blackveil/tienda/bv_camuflaje.gd) para Oliver: tiras de tela, arpillera, paja y hojas sembradas sobre la ropa, el chaleco y la cabeza.
## Allá se siembran al vestirse; acá se hacen una sola vez, para que en la partida ponerse uno no cueste nada. Cada tira es una tarjeta pegada a los huesos de su lugar que el
## sombreador (systems/render/guilli.gdshader) cuelga con la gravedad.
##   godot --headless --path . -s tools/oliver/guilli.gd        →  assets/equipo/oliver/gu_<tipo>.res   (metas «lejos»: las dos versiones para lejos)
## Niveles: [tiras, tramos por tira, ancho ×]
const NIVELES := [[1900, 2, 0.95], [900, 2, 1.35], [260, 1, 2.3]]
const D := "res://assets/equipo/oliver/"

const TIPOS := {
	"monte": {"cols": [0, 0, 1, 7], "pal": ["76764f", "847457", "9c926e", "626b49", "6e614c"], "largo": 1.0, "ancho": 1.0, "dens": [1.5, 1.0, 1.1, 0.8, 0.9, 0.7], "tela": "8d9468"},
	"hojarasca": {"cols": [4, 4, 5, 2], "pal": ["6f7a50", "868b5c", "8c7650", "5c6946", "9c8c60"], "largo": 0.85, "ancho": 1.35, "dens": [1.5, 1.0, 1.1, 0.9, 0.9, 0.7], "tela": "8c9a6c"},
	"medano": {"cols": [1, 7, 3, 1], "pal": ["a0947e", "8b806b", "b0a68e", "776d5a", "948872"], "largo": 0.75, "ancho": 1.05, "dens": [1.4, 1.0, 1.1, 0.9, 0.9, 0.8], "tela": "a8a69e"},
	"escombro": {"cols": [2, 3, 2, 7], "pal": ["7a7c7c", "626568", "96938c", "50545a", "857c6e"], "largo": 0.95, "ancho": 0.95, "dens": [1.4, 1.1, 1.1, 0.8, 0.9, 0.6], "tela": "9a9c9c"},
	"ventisca": {"cols": [3, 2, 6, 7], "pal": ["c4c9cc", "b2bac0", "d0d1cf", "9aa5ad", "bdbab0"], "largo": 0.95, "ancho": 1.0, "dens": [1.4, 1.1, 1.1, 0.9, 1.0, 0.8], "tela": "ffffff"},
	"capa": {"cols": [2, 0, 6, 3], "pal": ["6a6d50", "7d745a", "575c45", "8f8868", "6a5f4b"], "largo": 1.35, "ancho": 1.1, "dens": [2.4, 1.5, 1.4, 0.0, 0.0, 0.0], "tela": "a5a58c"},
}
const LARGO_ZONA := [0.19, 0.24, 0.18, 0.13, 0.17, 0.14]
## Hueso → [zona de densidad, zona de corte]
const HUESOS := {"Head": [0, 0], "HeadTop_End": [0, 0], "Neck": [1, 1], "Hips": [1, 1], "Spine": [1, 1], "Spine1": [1, 1], "Spine2": [1, 1],
	"LeftShoulder": [1, 1], "RightShoulder": [1, 1], "LeftArm": [2, 2], "LeftForeArm": [3, 3], "RightArm": [2, 4], "RightForeArm": [3, 5],
	"LeftUpLeg": [4, 6], "LeftLeg": [5, 7], "RightUpLeg": [4, 8], "RightLeg": [5, 9]}

func _initialize() -> void:
	var o: Node = load("res://assets/lined/characters/oliver.scn").instantiate()
	var sk: Skeleton3D = o.find_children("*", "Skeleton3D", true, false)[0]
	var cu: MeshInstance3D = sk.get_node("oliver_cuerpo")
	var base := [_arr(load(D + "puesto.res")), _arr(load(D + "ca_casco.res"))]
	for t in TIPOS:
		var l: Array = _sembrar(base, cu.skin, sk, t)
		var m: ArrayMesh = l[0]
		m.set_meta("lejos", [l[1], l[2]])
		m.set_meta("rollo", _rollo(t))
		print("GUILLI ", t, " ", m.surface_get_array_index_len(0) / 3, " triángulos ", ResourceSaver.save(m, D + "gu_%s.res" % t, ResourceSaver.FLAG_COMPRESS))
	o.free()
	quit()

## Las piezas sueltas guardan sus números en la meta «a» (tools/oliver/traer.gd); la ya junta, en la malla.
static func _arr(r: Resource) -> Array:
	return r.get_meta("a") if r.has_meta("a") else (r as ArrayMesh).surface_get_arrays(0)

## Enrollado, para el piso y las manos: las mismas tiras alrededor de un rollo acostado de 44 cm.
static func _rollo(tipo: String) -> ArrayMesh:
	var T: Dictionary = TIPOS[tipo]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tipo)
	var l := []
	for i in 240:
		var g := rng.randf() * TAU
		var n := Vector3(0, sin(g), cos(g))
		l.append({"p": n * 0.075 + Vector3(rng.randf_range(-0.21, 0.21), 0, 0), "n": n, "h": [0, 0, 0, 0], "w": [1.0, 0.0, 0.0, 0.0], "pein": Vector3(rng.randf_range(-0.5, 0.5), -n.z, n.y).normalized(),
			"zona": 1, "col": Color(str(T.pal[rng.randi() % T.pal.size()])).srgb_to_linear() * rng.randf_range(0.78, 1.2), "c": int(T.cols[rng.randi() % T.cols.size()]), "l": rng.randf_range(0.05, 0.11),
			"a": 0.034 * float(T.ancho), "g": rng.randf(), "z": rng.randf(), "inv": rng.randf() < 0.5})
	return _malla(l, 2, 1.0, false)

static func _sembrar(mallas: Array, skin: Skin, sk: Skeleton3D, tipo: String) -> Array:
	var T: Dictionary = TIPOS[tipo]
	var bajo := {}                                          # enlace → [densidad, corte]
	var lugar := {}                                         # hueso → posición en la pose de enlace
	for i in skin.get_bind_count():
		var nb := str(skin.get_bind_name(i)).replace(":", "_")
		if nb == "" and skin.get_bind_bone(i) >= 0:
			nb = sk.get_bone_name(skin.get_bind_bone(i))
		nb = nb.trim_prefix("mixamorig_")
		lugar[nb] = skin.get_bind_pose(i).affine_inverse().origin
		if HUESOS.has(nb):
			bajo[i] = [HUESOS[nb][0], HUESOS[nb][1], nb]
	if not lugar.has("Head") or not lugar.has("Hips"):
		return []
	var arr: Vector3 = (lugar.Head - lugar.Hips).normalized()
	var izq: Vector3 = (lugar.LeftArm - lugar.RightArm).normalized()
	var ade := izq.cross(arr).normalized()                  # hacia dónde mira
	var esc: float = (lugar.Head - lugar.Hips).length() / 0.60          # el tamaño de la malla, por si no está en metros
	var cab: Vector3 = lugar.Head + arr * 0.09 * esc
	# triángulos donde se siembra, con su peso
	var tri: Array = []
	var acum := PackedFloat32Array()
	var total := 0.0
	var S: Array = []
	for s in mallas.size():
		var a: Array = mallas[s]
		S.append(a)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bn: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var st := bn.size() / v.size()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
		for t in range(0, ix.size(), 3):
			var i0 := ix[t]
			var mejor := 0
			for k in st:
				if w[i0 * st + k] > w[i0 * st + mejor]:
					mejor = k
			var z = bajo.get(bn[i0 * st + mejor])
			if z == null:
				continue
			if (z[0] == 0) != (s == 1):                      # la cabeza, sobre el casco: con cualquier cosa puesta las tiras quedan por afuera
				continue
			var dens: float = T.dens[z[0]]
			if dens <= 0.0:
				continue
			var p0 := v[i0]
			var c := (p0 + v[ix[t + 1]] + v[ix[t + 2]]) / 3.0
			var nn := n[i0]
			if z[0] == 0:                                    # la cara queda libre
				var r := (c - cab) / esc
				if r.dot(ade) > 0.015 and r.dot(arr) < 0.075 or r.dot(arr) < -0.12:
					continue
			elif nn.dot(ade) > 0.5 and z[0] == 1:
				dens *= 0.75                                 # el pecho, menos: ahí va el fusil
			if tipo == "capa" and (z[2] == "Hips" or nn.dot(ade) > 0.35 and z[2] != "Neck"):
				continue                                     # la capa: capucha, hombros y espalda
			total += (v[ix[t + 1]] - p0).cross(v[ix[t + 2]] - p0).length() * dens
			acum.append(total)
			tri.append([s, i0, ix[t + 1], ix[t + 2], z])
	if tri.is_empty():
		return []
	# siembra (la misma siempre: cada nivel de detalle usa las primeras tiras de la lista)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tipo)
	var pal: Array = T.pal.map(func(h): return Color(str(h)).srgb_to_linear())
	var tiras: Array = []
	for q in int(NIVELES[0][0]):
		var e: Array = tri[mini(acum.bsearch(rng.randf() * total), tri.size() - 1)]
		var a: Array = S[e[0]]
		var u := rng.randf()
		var u2 := rng.randf()
		if u + u2 > 1.0:
			u = 1.0 - u
			u2 = 1.0 - u2
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bn: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var st := bn.size() / v.size()
		var p := v[e[1]] + (v[e[2]] - v[e[1]]) * u + (v[e[3]] - v[e[1]]) * u2
		var nn := (n[e[1]] * (1.0 - u - u2) + n[e[2]] * u + n[e[3]] * u2).normalized()
		var vi: int = e[2] if u > maxf(u2, 1.0 - u - u2) else (e[3] if u2 > 1.0 - u - u2 else e[1])
		var hu := PackedInt32Array()
		var pe := PackedFloat32Array()
		for k in 4:
			hu.append(bn[vi * st + k])
			pe.append(w[vi * st + k])
		var z: int = e[4][0]
		# para dónde va peinada (pose de enlace)
		var fuera := p - cab
		fuera -= arr * fuera.dot(arr)
		var pein := -arr
		if z == 0:
			# de la coronilla para atrás y a los costados (saliendo todas del centro se paraba una cresta); nada para adelante, que tapa la cara
			var c2 := clampf(fuera.length() / (0.09 * esc), 0.0, 1.0)
			pein = (fuera.normalized() * c2 - ade * (1.1 if fuera.dot(ade) > -0.03 * esc else 0.5)).normalized()
		elif z == 2 or z == 3:
			pein = (p - (lugar.LeftShoulder if (p - cab).dot(izq) > 0.0 else lugar.RightShoulder)).normalized()
		elif e[4][2] in ["LeftShoulder", "RightShoulder", "Neck", "Spine2"]:
			pein = (fuera.normalized() - arr * 0.5).normalized()
		pein = (pein + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))).normalized()
		var col: Color = pal[rng.randi() % pal.size()] * rng.randf_range(0.78, 1.2)
		tiras.append({"p": p, "n": nn, "h": hu, "w": pe, "pein": pein, "zona": int(e[4][1]), "col": col, "c": int(T.cols[rng.randi() % T.cols.size()]),
			"l": (0.6 if z == 0 and nn.dot(arr) > 0.75 else 1.0) * float(LARGO_ZONA[z]) * float(T.largo) * rng.randf_range(0.7, 1.35), "a": 0.030 * float(T.ancho) * rng.randf_range(0.75, 1.3), "g": rng.randf(), "z": rng.randf(), "inv": rng.randf() < 0.5})
	var o: Array = []
	for nv in NIVELES:
		o.append(_malla(tiras.slice(0, int(nv[0])), int(nv[1]), float(nv[2])))
	return o

static func _malla(tiras: Array, tramos: int, ancho: float, huesos := true) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tg := PackedFloat32Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var cu := PackedByteArray()
	var hu := PackedInt32Array()
	var pe := PackedFloat32Array()
	var ix := PackedInt32Array()
	for t in tiras:
		var b := v.size()
		var x0: float = (t.c + (0.99 if t.inv else 0.01)) / 8.0
		var x1: float = (t.c + (0.01 if t.inv else 0.99)) / 8.0
		for f in tramos + 1:
			var k := float(f) / tramos
			for lado in 2:
				v.append(t.p)
				n.append(t.n)
				tg.append_array([t.pein.x, t.pein.y, t.pein.z, 1.0])
				col.append(t.col)
				uv.append(Vector2(x0 if lado == 0 else x1, clampf(k, 0.004, 0.996)))
				uv2.append(Vector2((-1.0 if lado == 0 else 1.0) * t.a * ancho, t.l))
				cu.append_array([int(k * 255.0), int(t.zona * 17), int(t.g * 255.0), int(t.z * 255.0)])
				hu.append_array(t.h)
				pe.append_array(t.w)
			if f > 0:
				var q := b + f * 2
				ix.append_array([q - 2, q - 1, q, q - 1, q + 1, q])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = cu
	if huesos:
		a[Mesh.ARRAY_BONES] = hu
		a[Mesh.ARRAY_WEIGHTS] = pe
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m
