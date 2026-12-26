extends SceneTree
## Trae a OLIVER (el operador de NIGHTFALL LAB, Operación Nexus) y todo su equipo a este juego. Lee los recursos de Nexus de una carpeta aparte y no los toca.
##   python3 tools/oliver/laminas.py <recursos> <telas>   (primero)
##   godot --headless --path . -s tools/oliver/traer.gd -- <recursos de nightfall_lab>
## Deja:
##   assets/lined/characters/oliver.scn     esqueleto Mixamo en metros (escala 1), a la altura de nuestros operadores (1,74 m: cápsula, coberturas y puertas quedan iguales)
##   assets/equipo/oliver/<pieza>.res       el cuerpo y cada pieza: atados al mismo esqueleto, con menos triángulos, versiones para lejos y qué tapa cada una (metas)
##   assets/equipo/oliver/puesto.res       el cuerpo con el equipo de entrada, ya junto (ropa.tres: su material)
##   assets/equipo/oliver/colores.res       tabla de colores (textura)
##   data/oliver.json                       medidas: bolsillos de cargadores, pistolera, boca de cada bolsa, huecos a medida
## COLOR de cada vértice: r sombra propia · g lámina · b material (fila de la tabla; en el cuerpo, 0 tela … 1 accesorio) · a número de parte que se puede esconder (en el cuerpo, 1 = toma el color del traje)
const SAL := "res://assets/equipo/oliver/"
const ALTO := 0.95245                 ## 1,82 m → 1,74 m (el hueso de la cabeza queda donde lo tienen nuestros operadores)
const VIEJA := 1.86                   ## la escala que traía el esqueleto
var R := ""
var lam: Array
var fuera := {}

func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAL + "puesto.res"))          # si no, junta el viejo
	R = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	var col: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/oliver/colores.json"))
	lam = col.laminas
	_colores(col)
	var liv: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(R + "equipo/liviano_2.json"))
	var eq: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(R + "equipo/equipo.json"))
	var o: Node3D = load(R + "operador/operador.scn").instantiate()
	var sk: Skeleton3D = o.get_node("Skeleton3D")
	var cu: MeshInstance3D = sk.get_node("Cuerpo")
	var tri := {}
	# el cuerpo: tres mallas (Oliver, manos y antebrazos, camisa) en una sola
	var partes := []
	var uno: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(R + "equipo/liviano_1.json"))
	for s in [0, 2]:
		_cintura(cu.mesh.surface_get_arrays(s), uno["cuerpo%d" % s], liv["cuerpo%d" % s])
	for s in 3:
		partes.append(_pieza(cu.mesh.surface_get_arrays(s), ["CUERPO", "MANOS", "CAMISA"][s], liv["cuerpo%d" % s], true))
	tri["cuerpo"] = _guardar("cuerpo", partes)
	for f in eq.piezas:
		if f.begins_with("pi_") or f == "ac_pistola":            # las pistolas son las del juego; de acá sale sólo el cargador para el hueco
			if f != "ac_pistola": continue
		var m: ArrayMesh = load(R + "equipo/%s.res" % f)
		tri[f] = _guardar(f, [_pieza(m.surface_get_arrays(0), _lamina(f), liv[f], false)])
	for f in fuera: print("OJO ", f, " ", fuera[f])
	_datos(eq, tri)
	_personaje(sk, cu)
	print("LISTO ", tri)
	quit()

## Las versiones livianas de Nexus sacan triángulos de la cintura que daban por tapados: con algunos cinturones se veía el hueco. Se los devuelve.
func _cintura(a: Array, uno: Dictionary, liv: Dictionary) -> void:
	var hay := {}
	var l := _nums(uno.i)
	for t in range(0, l.size(), 3):
		hay[[l[t], l[t + 1], l[t + 2]]] = true
	var b := Marshalls.base64_to_raw(liv.i)
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n := 0
	for t in range(0, ix.size(), 3):
		var i := [ix[t], ix[t + 1], ix[t + 2]]
		if hay.has(i) or hay.has([i[1], i[2], i[0]]) or hay.has([i[2], i[0], i[1]]):
			continue
		var y := (v[i[0]].y + v[i[1]].y + v[i[2]].y) / 3.0
		if y > 0.98 and y < 1.10:
			n += 1
			for j in i:
				b.append(j & 255)
				b.append(j >> 8)
	liv.i = Marshalls.raw_to_base64(b)
	print("cintura: ", n, " triángulos de vuelta")

func _colores(c: Dictionary) -> void:
	var im := Image.create(c.tabla[0].size(), c.tabla.size(), false, Image.FORMAT_RGBAH)
	for y in c.tabla.size():
		for x in c.tabla[y].size():
			var v: Array = c.tabla[y][x]
			im.set_pixel(x, y, Color(v[0], v[1], v[2], v[3]))
	ResourceSaver.save(ImageTexture.create_from_image(im), SAL + "colores.res", ResourceSaver.FLAG_COMPRESS)

const EN := {"au": "chicas", "le": "chicas", "no": "chicas", "ac": "pistolas", "in": "ingles", "ba": "balaclavas", "mo": "espalda"}
func _lamina(f: String) -> String:
	if f in ["me_botica", "cu_puesto"]:
		return f
	if f.begins_with("bo_"):
		return "bolsas_b" if f == "bo_rastro" else "bolsas_a"
	return EN.get(f.left(2), f)
func _n(q: String) -> int:                                       # las dos últimas usan la foto de otra lámina con su propio color
	return {"me_botica": 24, "cu_puesto": 25}.get(q, lam.find(q))

static func _nums(q: String) -> PackedInt32Array:
	var b := Marshalls.base64_to_raw(q)
	var o := PackedInt32Array()
	o.resize(b.size() / 2)
	for i in o.size():
		o[i] = b.decode_u16(i * 2)
	return o

## [arrays, qué tapa cada pieza (triángulos), versiones para lejos]
func _pieza(a: Array, l: String, d: Dictionary, cuerpo: bool) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if int(d.n) != v.size():
		fuera[l] = "cambió: %d puntos y esperaba %d" % [v.size(), int(d.n)]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var n := _n(l) / 255.0
	for i in v.size():
		v[i] *= ALTO
		c[i] = Color(c[i].r, n, c[i].b, 1.0 if c[i].g > 0.5 else 0.0) if cuerpo else Color(c[i].r, n, c[i].b, c[i].a)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	if a[Mesh.ARRAY_TEX_UV2] == null:
		var u := PackedVector2Array()
		u.resize(v.size())
		a[Mesh.ARRAY_TEX_UV2] = u
	for k in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1):
		a[k] = null
	a[Mesh.ARRAY_INDEX] = _nums(d.i)
	var t := {}
	for q in d.t:
		t[q] = _nums(d.t[q])
	return [a, t]

func _guardar(nom: String, partes: Array) -> int:
	var a: Array = partes[0][0].duplicate()
	var tapa: Dictionary = partes[0][1]
	for p in partes.slice(1):
		var b: int = a[Mesh.ARRAY_VERTEX].size()
		var t: int = a[Mesh.ARRAY_INDEX].size() / 3
		for k in Mesh.ARRAY_INDEX:
			if a[k] != null:
				var x = a[k]
				x.append_array(p[0][k])
				a[k] = x
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in p[0][Mesh.ARRAY_INDEX]:
			ix.append(i + b)
		a[Mesh.ARRAY_INDEX] = ix
		for q in p[1]:
			var l: PackedInt32Array = tapa.get(q, PackedInt32Array())
			for i in p[1][q]:
				l.append(i + t)
			tapa[q] = l
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	var lejos := []
	for q in [0.5, 0.25, 0.1]:                                     # siempre tres: así se pueden juntar las de todas las piezas
		var mejor := -1
		for i in im.get_surface_lod_count(0):
			var r: float = float(im.get_surface_lod_indices(0, i).size()) / a[Mesh.ARRAY_INDEX].size()
			if mejor < 0 or absf(r - q) < absf(float(im.get_surface_lod_indices(0, mejor).size()) / a[Mesh.ARRAY_INDEX].size() - q):
				mejor = i
		lejos.append([im.get_surface_lod_size(0, mejor), im.get_surface_lod_indices(0, mejor)] if mejor >= 0 else [0.0, a[Mesh.ARRAY_INDEX]])
	var m := Resource.new()                                         # los números sueltos y no una malla: leerlos de una malla se los pide a la placa de video
	m.set_meta("a", a)
	m.set_meta("tapa", tapa)
	m.set_meta("lejos", lejos)
	ResourceSaver.save(m, SAL + nom + ".res", ResourceSaver.FLAG_COMPRESS)
	print(nom, " ", a[Mesh.ARRAY_INDEX].size() / 3, " → ", lejos.map(func(l): return "%d (%.1f mm)" % [l[1].size() / 3, l[0] * 1000.0]))
	return a[Mesh.ARRAY_INDEX].size() / 3

## El esqueleto en metros: mismas orientaciones de descanso, distancias × 1,86 × ALTO.
func _personaje(sk: Skeleton3D, cu: MeshInstance3D) -> void:
	var raiz := Node3D.new()
	raiz.name = "oliver"
	var s := Skeleton3D.new()
	s.name = "Skeleton3D"
	raiz.add_child(s)
	s.owner = raiz
	# sin giro propio: CharacterModel ya lo pone de frente mirando los hombros (si además viniera girado, quedaría un cuarto de vuelta de más y con los brazos para atrás)
	for i in sk.get_bone_count():
		s.add_bone(sk.get_bone_name(i))
	for i in sk.get_bone_count():
		s.set_bone_parent(i, sk.get_bone_parent(i))
		var r := sk.get_bone_rest(i)
		if sk.get_bone_name(i).begins_with("antebrazo_"):          # el que gira con la muñeca (la manga y el puño del guante): a 6,3 y 6,6 cm del codo, como en sus animaciones
			r.origin = Vector3(0, 0.06283 if sk.get_bone_name(i).ends_with("Right") else 0.065873, 0)
		s.set_bone_rest(i, Transform3D(r.basis, r.origin * VIEJA * ALTO))
		s.reset_bone_pose(i)
	var piel := Skin.new()
	for i in cu.skin.get_bind_count():
		var b := cu.skin.get_bind_pose(i)
		piel.add_named_bind(cu.skin.get_bind_name(i), Transform3D(b.basis.scaled(Vector3.ONE * VIEJA), b.origin * VIEJA * ALTO))
	ResourceSaver.save(piel, SAL + "piel.res")
	var m := MeshInstance3D.new()
	m.name = "oliver_cuerpo"
	var ropa = load("res://systems/actor/ropa.gd")                   # con el equipo de entrada ya puesto: nunca se lo ve sin nada
	var b0: Array = ropa.de_verdad(ropa.DE_ENTRADA)
	ResourceSaver.save(ropa.malla(b0), SAL + "puesto.res", ResourceSaver.FLAG_COMPRESS)
	m.mesh = load(SAL + "puesto.res")
	var mt: ShaderMaterial = ropa.material()
	ropa.pintar(mt, {}, "")
	ResourceSaver.save(mt, SAL + "ropa.tres")
	m.material_override = load(SAL + "ropa.tres")
	m.skin = load(SAL + "piel.res")
	s.add_child(m)
	m.owner = raiz
	m.skeleton = NodePath("..")
	var p := PackedScene.new()
	p.pack(raiz)
	ResourceSaver.save(p, "res://assets/lined/characters/oliver.scn", ResourceSaver.FLAG_COMPRESS)

## Las medidas que venían en el hueso (escala 1/1,86) o en la malla, pasadas a nuestros metros.
func _datos(eq: Dictionary, tri: Dictionary) -> void:
	var o := {"_doc": "Medidas del equipo de Oliver en metros (tools/oliver/traer.gd). porta: bolsillos de cargadores del chaleco (respecto del hueso) · funda: la pistolera · boca: la de cada bolsa · cosas: huecos a medida (respecto de la malla)", "piezas": {}}
	var lug: Dictionary = load(R + "equipo/bolsillos.res").get_meta("lugares")
	for f in tri:
		var d: Dictionary = {"tri": tri[f]}
		var v: Dictionary = eq.piezas.get(f, {}).get("datos", {})
		if lug.has(f):
			d["porta"] = lug[f].map(func(x): return [x[0], _t(Transform3D(x[1].basis, x[1].origin * VIEJA * ALTO))])
		if v.has("porta"):
			d["bolsillo"] = v.porta.map(func(x): return {"o": x.o.map(func(q): return q * VIEJA * ALTO), "n": x.n, "u": x.u, "x": x.x})
		if v.has("boca"):
			var b: Dictionary = v.boca.duplicate()
			b.o = b.o.map(func(q): return q * VIEJA * ALTO)
			b.d *= ALTO
			b.w *= ALTO
			d["boca"] = b
		if v.has("hueso"):
			d["funda"] = [v.hueso, _t(Transform3D(Basis(Vector3(v.xf[0][0], v.xf[1][0], v.xf[2][0]), Vector3(v.xf[0][1], v.xf[1][1], v.xf[2][1]), Vector3(v.xf[0][2], v.xf[1][2], v.xf[2][2])).orthonormalized(), Vector3(v.xf[0][3], v.xf[1][3], v.xf[2][3]) * VIEJA * ALTO))]
		if not v.get("cosas", []).is_empty():
			d["cosas"] = v.cosas.map(func(x): return {"que": x.que, "b": x.b, "w": x.w, "xf": _t(Transform3D(Basis(Vector3(x.xf[0][0], x.xf[1][0], x.xf[2][0]), Vector3(x.xf[0][1], x.xf[1][1], x.xf[2][1]), Vector3(x.xf[0][2], x.xf[1][2], x.xf[2][2])), Vector3(x.xf[0][3], x.xf[1][3], x.xf[2][3]) * ALTO))})
		if v.has("puntos"):
			d["puntos"] = v.puntos.map(func(x): return {"c": x.c.map(func(q): return q * ALTO), "n": x.n})
		o.piezas[f] = d
	var fo := FileAccess.open("res://data/oliver.json", FileAccess.WRITE)
	fo.store_string(JSON.stringify(o))

static func _t(x: Transform3D) -> Array:                          # tres ejes y el lugar
	var l := []
	for v in [x.basis.x, x.basis.y, x.basis.z, x.origin]:
		l.append_array([snappedf(v.x, 0.00001), snappedf(v.y, 0.00001), snappedf(v.z, 0.00001)])
	return l
