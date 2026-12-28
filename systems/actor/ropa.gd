extends RefCounted
## LA ROPA DE OLIVER: junta el cuerpo y las piezas que lleva puestas en una sola malla con un solo material (un dibujo por operador).
## Los modelos salen de Operación Nexus (tools/oliver); qué pieza del catálogo es cada una lo dice data/gear.json («malla») y quién lleva qué, systems/actor/equipo.gd.
## El color no está en las fotos: cada pieza toma el suyo de una tabla, así que cambiarlo no carga nada. Sin class_name.
const D := "res://assets/equipo/oliver/"
const LEJOS_RES := "res://assets/piezas/lejos.res"       ## las versiones para lejos (tools/oliver/lejos.py): reemplazan a las que trae cada pieza
const PUESTO := "res://assets/piezas/puesto.res"
const PUESTO_JUEGO := "res://assets/piezas/puesto_juego.res"      ## lo mismo, en la versión que se usa adentro de la partida
## Adentro de una partida (c90_game) el cuerpo de cerca es el de la mitad de puntos: a 1,6 m no se distingue del entero y al teléfono le cuesta la mitad moverlo, subirlo
## a la placa y cambiarlo cuando alguien se acerca. El entero queda para el menú y la Armería, donde el operador se mira solo y quieto.
static var partidas := 0
const SH := preload("res://systems/render/oliver.gdshader")
## Láminas de cada lugar (el orden es el de tools/oliver/laminas.py)
const LAMINAS := {"chaleco": [0, 1, 2, 3], "cinturon": [4, 5, 6], "cabeza": [7, 8, 9, 10, 11, 12, 29, 30, 31, 32], "bolsa": [14, 15], "ingle": [16], "cara": [17], "mochila": [18, 22, 23, 26, 27, 28], "cuello": [33]}
const COLORES := ["grafito", "negro", "coyote", "oliva", "bosque", "desierto", "urbano", "digital", "multi", "tigre", "nightfall", "berlin", "vertice", "astilla", "asfalto", "nogal", "sombra", "arena_digital", "artico", "niebla", "penumbra", "escama"]
const LISOS := 4                      ## los primeros son lisos; los demás, telas camufladas (en el orden de telas.webp)
## Trajes lisos: color de la tela y de lo que no es tela (rodilleras, guantes, botas); null = como viene.
const TRAJES := {"negro": [Vector3(.020, .021, .024), Vector3(.018, .018, .020)], "gris": [Vector3(.105, .110, .122), null], "oliva": [Vector3(.085, .094, .050), Vector3(.050, .052, .034)], "coyote": [Vector3(.36, .27, .165), Vector3(.17, .118, .068)]}
const ACCES := {"bosque": Vector3(.060, .058, .038), "digital": Vector3(.060, .058, .038), "multi": Vector3(.060, .058, .038), "tigre": Vector3(.052, .054, .032), "desierto": Vector3(.20, .145, .085), "arena_digital": Vector3(.20, .145, .085),
	"artico": Vector3(.30, .315, .33), "nogal": Vector3(.085, .062, .045), "penumbra": Vector3(.020, .024, .032), "nightfall": Vector3(.020, .022, .030), "sombra": Vector3(.018, .018, .020)}
## Desde qué tamaño en la pantalla se usa cada versión con menos triángulos (más chico = de más cerca)
const LEJOS := [0.016, 0.045, 0.13]

static var _d := {}
static func datos() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string("res://data/oliver.json")).piezas
	return _d

static func hay() -> bool:
	return ResourceLoader.exists(D + "cuerpo.res")

static func xf(l: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(l[0], l[1], l[2]), Vector3(l[3], l[4], l[5]), Vector3(l[6], l[7], l[8])), Vector3(l[9], l[10], l[11]))

## Los auriculares cambian según lo que va en la cabeza: en el riel del casco táctico, con vincha o por la nuca; el casco reglamentario tapa las orejas. La visión nocturna va sólo en el táctico.
const CON_RIEL := ["ca_casco", "ca_vigia", "ca_mandibula", "ca_obsidiana"]      ## llevan auriculares en el riel y visión nocturna
static func de_verdad(mallas: Array) -> Array:
	var cab := ""
	for m in mallas:
		if str(m).begins_with("ca_"):
			cab = m
	var o := ["cuerpo"]
	for m in mallas:
		var n := str(m)
		if n == "au":
			n = "au_casco" if cab in CON_RIEL else {"": "au_vincha", "ca_basico": "", "ca_fortaleza": ""}.get(cab, "au_nuca")
		elif n == "no_casco" and not cab in CON_RIEL:
			n = ""
		if n != "" and not n in o:
			o.append(n)
	return o

## El antebrazo gira con la muñeca: sin esto el guante se retuerce. Va después de todo lo que mueve los brazos (último hijo del esqueleto).
class Manga extends SkeletonModifier3D:
	var _b := []
	func _process_modification() -> void:
		var k := get_skeleton()
		if _b.is_empty():
			for l in ["Right", "Left"]:
				_b.append([k.find_bone("antebrazo_" + l), k.find_bone("mixamorig_%sHand" % l)])
		for x in _b:
			var q := k.get_bone_pose_rotation(x[1])
			var t := Vector2(q.y, q.w)
			if t.length_squared() > 1e-6:
				t = t.normalized()
				k.set_bone_pose_rotation(x[0], Quaternion(0, t.x, 0, t.y))

static func manga(sk: Skeleton3D) -> void:
	var m := sk.get_node_or_null("Manga")
	if m == null:
		if sk.find_bone("antebrazo_Left") < 0:
			return
		m = Manga.new()
		m.name = "Manga"
		sk.add_child(m)
	sk.move_child(m, -1)

# ------------------------------------------------------------------------------------------------ la malla

const EN := {"cargador_pistola": ["ac_pistola", 4, Vector3(.25, 0, 0)], "torniquete": ["me_botica", 1, Vector3.ZERO], "jeringa": ["me_botica", 2, Vector3(-.2, 0, 0)], "venda": ["me_botica", 3, Vector3(-.4, 0, 0)]}
const CAPAS := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]
const DE_ENTRADA := ["ch_basico", "ci_basico", "bo_gota"]        ## lo que ya trae puesto assets/equipo/oliver/puesto.res
static var _juntas := {}
static var _leidas := {}
static var _llave := Mutex.new()

static var _lejos := {}
static func releer() -> void:           ## (herramienta)
	_leidas.clear()
	_lejos = {}
static func _lee(n: String) -> Dictionary:
	if not _leidas.has(n):
		var m: Resource = load(D + n + ".res")
		if _lejos.is_empty() and ResourceLoader.exists(LEJOS_RES):
			_lejos = (load(LEJOS_RES) as Resource).get_meta("lejos")
		var l: Array = m.get_meta("lejos")
		if _lejos.has(n):
			l = _lejos[n].map(func(x): return [0.0, x])
		_leidas[n] = {"a": m.get_meta("a"), "tapa": m.get_meta("tapa"), "lejos": l}
	return _leidas[n]

static func _clave(mallas: Array) -> String:
	return ("j:" if partidas > 0 else "") + "+".join(mallas)
## La malla de esa combinación si ya está hecha (o null). Vive mientras alguien la lleve puesta; las últimas quedan a mano para no rehacerlas al cambiar y volver.
static func _hecha(k: String) -> ArrayMesh:
	var m: ArrayMesh = _juntas[k].get_ref() if _juntas.has(k) else null
	var f := PUESTO_JUEGO if partidas > 0 else PUESTO
	if m == null and k == _clave(de_verdad(DE_ENTRADA)) and ResourceLoader.exists(f):
		m = load(f)
		_guarda(k, m)
	return m
static var _ultimas := []
static func _guarda(k: String, m: ArrayMesh) -> void:
	_juntas[k] = weakref(m)
	_ultimas.append(m)
	if _ultimas.size() > 6:
		_ultimas.pop_front()

## `mallas`: las piezas puestas (de_verdad). Se arma una vez por combinación. meta «vistas»: [pieza, qué cosa] de cada hueco a medida, en el orden de los bits de `oculto`.
static func malla(mallas: Array) -> ArrayMesh:
	var k := _clave(mallas)
	var m := _hecha(k)
	return m if m != null else _terminar(k, _numeros(mallas, k.begins_with("j:")))

static func _terminar(k: String, q: Array) -> ArrayMesh:
	var m := _fabrica(q, k.begins_with("j:"))
	_guarda(k, m)
	return m

## De los números a la malla. Se puede hacer en el otro hilo: el juego sólo la recibe hecha. En la partida no se fabrica la entera: la de cerca es la primera compacta.
static func _fabrica(q: Array, juego: bool) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.set_meta("vistas", q[2])
	if juego:
		var l: Array = _compactas(q, [2, 3]) if q.size() < 4 else q[3]
		_con_niveles(m, l, [m])
		m.set_meta("forma", _forma(l[0][0]))
	elif q.size() > 3:
		_con_niveles(m, q[3])
	_con_quieto(m, q[0], q[1])
	return m
## La forma de la ropa con el cuerpo quieto, para saber qué toca una bala (heridas_ropa.gd). De la versión del medio; se arma en el otro hilo o detrás de la pantalla de carga.
static func _forma(a: Array) -> TriangleMesh:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var f := PackedVector3Array()
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	f.resize(ix.size())
	for i in ix.size():
		f[i] = v[ix[i]]
	var t := TriangleMesh.new()
	t.create_from_faces(f)
	return t
static func forma(mi: MeshInstance3D) -> TriangleMesh:
	var m: Mesh = mi.get_meta("entera") if mi.has_meta("entera") else mi.mesh
	if m == null:
		return null
	if not m.has_meta("forma"):
		var l: Array = m.get_meta("niveles", [])
		m.set_meta("forma", _forma((l[1] if l.size() > 1 and l[1] != null else m).surface_get_arrays(0)))
	return m.get_meta("forma")
## CUSTOM0 = dónde está cada punto con el cuerpo quieto: por ahí se pintan las heridas (heridas_ropa.gd).
static func _con_quieto(m: ArrayMesh, a: Array, lod: Dictionary) -> void:
	a[Mesh.ARRAY_CUSTOM0] = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array().to_float32_array()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lod, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)

## Le pone a `mi` esa combinación. Si todavía no se armó y está en plena partida, se arma aparte (≈ 60 ms) y se cambia sola al terminar: no frena el juego.
static func poner(mi: MeshInstance3D, mallas: Array) -> void:
	var k := _clave(mallas)
	mi.set_meta("quiere", k)
	var m := _hecha(k)
	if m != null:
		_pone(mi, m)
	elif not mi.is_inside_tree():
		_pone(mi, malla(mallas))
	elif _pedidas.has(k):
		_mientras(mi)
		_pedidas[k].append(weakref(mi))
	else:
		_mientras(mi)
		var r := mi.get_tree().root
		if not r.tree_exiting.is_connected(_cerrar):
			r.tree_exiting.connect(_cerrar)
		_pedidas[k] = [weakref(mi)]
		datos()                                    # leído acá: que el hilo nunca lo cargue al mismo tiempo que el juego
		_fila.append([k, mallas])
		_sigue()
## Hasta que llegue la suya, el que recién aparece lleva la ropa de entrada (ya está en la placa).
static func _mientras(mi: MeshInstance3D) -> void:
	if not mi.has_meta("entera"):
		var m := _hecha(_clave(de_verdad(DE_ENTRADA)))
		if m != null:
			_pone(mi, m)
static var _pedidas := {}
static var _tareas := {}
static var _cierra := false
## De a una: diez rivales que aparecen juntos ocupaban todos los núcleos del teléfono y sus mallas llegaban a la placa en el mismo cuadro.
static var _fila := []
static var _ahora := ""
static func _sigue() -> void:
	if _ahora != "" or _fila.is_empty() or _cierra:
		return
	var x: Array = _fila.pop_front()
	_ahora = x[0]
	_tareas[x[0]] = WorkerThreadPool.add_task(_aparte.bind(x[0], x[1]))
static func _aparte(k: String, mallas: Array) -> void:
	if not _cierra:
		var j := k.begins_with("j:")
		var q := _numeros(mallas, j)
		q.append(_compactas(q, [2, 3] if j else [1, 2, 3]))
		_llego.call_deferred(k, _fabrica(q, j))
static func _llego(k: String, m: ArrayMesh) -> void:
	if _cierra:
		return
	WorkerThreadPool.wait_for_task_completion(_tareas[k])
	_tareas.erase(k)
	_guarda(k, m)
	_ahora = ""
	_sigue.call_deferred()
	for r in _pedidas[k]:
		var mi = r.get_ref()
		if mi != null and str(mi.get_meta("quiere")) == k:
			_pone(mi, m)
	_pedidas.erase(k)
## VERSIONES PARA LEJOS (segun_distancia.gd): la misma ropa con menos puntos. El teléfono mueve con los huesos todos los puntos de la malla aunque dibuje pocos
## triángulos, así que son mallas aparte, armadas junto con la entera (en el otro hilo) y guardadas en ella (meta «niveles»).
static func _pone(mi: MeshInstance3D, m: ArrayMesh) -> void:
	mi.set_meta("entera", m)
	nivel(mi, int(mi.get_meta("nivel", 0)))
## 0 = entera … 3 = la más liviana. Si todavía no están armadas, queda la entera hasta que estén.
static func nivel(mi: MeshInstance3D, n: int) -> void:
	mi.set_meta("nivel", n)
	if not mi.has_meta("entera"):                 # todavía sin vestir
		return
	var m: ArrayMesh = mi.get_meta("entera")
	if n > 0:
		if m.has_meta("niveles"):
			var x = m.get_meta("niveles")[n - 1]
			m = x if x != null else m
		elif mi.is_inside_tree() and mi.has_meta("quiere"):
			_pedir_niveles(mi, m)
	if mi.mesh != m:
		mi.mesh = m
static func _compactas(q: Array, cuales := [1, 2, 3]) -> Array:
	var o := []
	var nada := PackedInt32Array()
	for n in cuales:
		var de := []
		for l in 4:
			de.append(nada if n + l > 3 else q[1][LEJOS[n + l - 1]])
		var sal := []
		sal.resize(Mesh.ARRAY_MAX)
		var ix := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		_suma(sal, ix, q[0], de)
		sal[Mesh.ARRAY_INDEX] = ix[0]
		var lod := {}
		for l in range(1, 4 - n):
			lod[LEJOS[n + l - 1]] = ix[l]
		o.append([sal, lod])
	return o
static func _con_niveles(m: ArrayMesh, l: Array, o := []) -> void:
	for x in l:
		var q := ArrayMesh.new()
		_con_quieto(q, x[0], x[1])
		q.set_meta("vistas", m.get_meta("vistas", []))
		o.append(q)
	if m in o:                                        # (la de cerca es la primera de la lista: guardarse a sí misma sería un círculo que nunca se suelta)
		o[0] = null
	m.set_meta("niveles", o)
## Las que se armaron de una (la de entrada, viene en un archivo): sus versiones se piden la primera vez que hacen falta.
static func _pedir_niveles(mi: MeshInstance3D, m: ArrayMesh) -> void:
	if str(mi.get_meta("quiere")).begins_with("j:"):
		return
	var k := "n:" + str(mi.get_meta("quiere"))
	if _tareas.has(k):
		return
	var r := mi.get_tree().root
	if not r.tree_exiting.is_connected(_cerrar):
		r.tree_exiting.connect(_cerrar)
	datos()
	var mallas: Array = Array(str(mi.get_meta("quiere")).split("+"))
	_tareas[k] = WorkerThreadPool.add_task(func():
		if not _cierra:
			var q := _compactas(_numeros(mallas))
			_niveles_listos.call_deferred(k, m, q))
static func _niveles_listos(k: String, m: ArrayMesh, q: Array) -> void:
	if _cierra:
		return
	WorkerThreadPool.wait_for_task_completion(_tareas[k])
	_tareas.erase(k)
	_con_niveles(m, q)
## Al salir del juego no puede quedar nada a medio armar.
static func _cerrar() -> void:
	_cierra = true
	for k in _tareas:
		WorkerThreadPool.wait_for_task_completion(_tareas[k])
	_tareas.clear()
	OS.delay_msec(60)                              # el motor avisa que leyó el archivo un instante antes de soltarlo: sin esto, salir justo ahí pisaba memoria ya liberada
static func trabajando() -> bool:
	return not _pedidas.is_empty()

## La cuenta, sin tocar nada del motor: [arrays, versiones para lejos, vistas]. `juego`: sin la entera, la de cerca es la primera de las compactas.
static func _numeros(mallas: Array, juego := false) -> Array:
	var d := int(juego)
	_llave.lock()
	var sal := []
	sal.resize(Mesh.ARRAY_MAX)
	var ix := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var vistas := []
	for n in mallas:
		if not ResourceLoader.exists(D + n + ".res"):
			continue
		var p := _lee(n)
		var v := _visibles(p, mallas)
		_suma(sal, ix, p.a, v if not juego else [v[1], v[2], v[3], PackedInt32Array()])
		for q in datos().get(n, {}).get("cosas", []):
			var e: Array = EN[q.que]
			vistas.append([n, q.que])
			_hueco(sal, ix, _lee(e[0]), e, q, vistas.size(), 3 - d)
	_llave.unlock()
	sal[Mesh.ARRAY_INDEX] = ix[0]
	var lod := {}
	for i in 3 - d:
		lod[LEJOS[i + d]] = ix[i + 1]
	return [sal, lod, vistas]

## Una pieza suelta, sin cuerpo: para el piso, las manos o la foto. Su centro queda en el origen; meta «centro»: dónde estaba, con Oliver parado.
static var _solas := {}
static func suelta(n: String) -> ArrayMesh:
	if not _solas.has(n):
		if not ResourceLoader.exists(D + n + ".res"):
			return null
		_llave.lock()
		var p := _lee(n)
		_llave.unlock()
		var a: Array = p.a.duplicate()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX].duplicate()
		var c := AABB(v[0], Vector3.ZERO)
		for q in v:
			c = c.expand(q)
		for i in v.size():
			v[i] -= c.get_center()
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_BONES] = null
		a[Mesh.ARRAY_WEIGHTS] = null
		var lod := {}
		for i in 3:
			lod[LEJOS[i]] = p.lejos[i][1]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lod)
		m.set_meta("centro", c.get_center())
		_solas[n] = m
	return _solas[n]

## Una pieza entera atada a los huesos (lo que queda puesto al curarse).
static func con_huesos(n: String) -> ArrayMesh:
	if not _solas.has("h:" + n):
		_llave.lock()
		var p := _lee(n)
		_llave.unlock()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p.a)
		_solas["h:" + n] = m
	return _solas["h:" + n]

## Una sola parte de una pieza (la jeringa de me_botica…), con el origen en su centro `cr`.
static func parte(n: String, q: int, cr: Vector3) -> ArrayMesh:
	_llave.lock()
	var p := _lee(n)
	_llave.unlock()
	var sal := []
	sal.resize(Mesh.ARRAY_MAX)
	var ix := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for c in CAPAS:
		sal[c] = p.a[c].duplicate()
		sal[c].clear()
	_hueco(sal, ix, p, ["", q, cr], {"xf": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0], "b": [0, 0, 0, 0], "w": [1, 0, 0, 0]}, 0)
	sal[Mesh.ARRAY_INDEX] = ix[0]
	sal[Mesh.ARRAY_BONES] = null
	sal[Mesh.ARRAY_WEIGHTS] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sal)
	return m

## Lo hecho para este juego tapa por lo menos lo mismo que la pieza de Oliver que va en ese lugar.
const DEBAJO := {"mo_asalto": "mo_sanitaria", "mo_travesia": "mo_sanitaria", "mo_recta": "mo_sanitaria", "mo_portafusil": "mo_sanitaria", "mo_carguera": "mo_sanitaria", "ca_vigia": "ca_casco", "ca_mandibula": "ca_casco",
	"ca_obsidiana": "ca_casco", "ca_fortaleza": "ca_basico", "le_amarillos": "le_lentes", "le_ambar": "le_lentes", "le_azules": "le_lentes", "le_ahumados": "le_lentes"}
## Los triángulos que hay que dibujar: sin los que tapa lo que lleva encima. [cerca, y las tres versiones para lejos]
static func _visibles(p: Dictionary, puestas: Array) -> Array:
	var todo: PackedInt32Array = p.a[Mesh.ARRAY_INDEX]
	var fuera := PackedByteArray()
	fuera.resize(todo.size() / 3)
	var hay_ := false
	for q in puestas:
		q = DEBAJO.get(q, q)
		if p.tapa.has(q):
			hay_ = true
			for t in p.tapa[q]:
				fuera[t] = 1
	var o := [todo]
	for l in p.lejos:
		o.append(l[1])
	if not hay_:
		return o
	var se_ve := PackedByteArray()                              # puntos que usa algún triángulo a la vista: con eso se limpian las versiones para lejos
	se_ve.resize((p.a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	var cerca := PackedInt32Array()
	for t in fuera.size():
		if fuera[t] == 0:
			for j in 3:
				var i := todo[t * 3 + j]
				cerca.append(i)
				se_ve[i] = 1
	o[0] = cerca
	for l in range(1, 4):
		var de: PackedInt32Array = o[l]
		var q := PackedInt32Array()
		for t in range(0, de.size(), 3):                 # más de la mitad a la vista: con un punto solo, el pelo asomaba por el pasamontañas
			if se_ve[de[t]] + se_ve[de[t + 1]] + se_ve[de[t + 2]] > 1:
				q.append_array([de[t], de[t + 1], de[t + 2]])
		o[l] = q
	return o

## Agrega una pieza dejando sólo los puntos que se usan (el teléfono mueve con los huesos cada punto, se dibuje o no).
static func _suma(sal: Array, ix: Array, a: Array, caras: Array) -> void:
	var nv: int = (a[0] as PackedVector3Array).size()
	var de := PackedInt32Array()
	de.resize(nv)
	de.fill(-1)
	var usa := PackedInt32Array()
	var base: int = 0 if sal[0] == null else (sal[0] as PackedVector3Array).size()
	for l in 4:
		var o: PackedInt32Array = ix[l]
		for i in (caras[l] as PackedInt32Array):
			if de[i] < 0:
				de[i] = usa.size()
				usa.append(i)
			o.append(de[i] + base)
		ix[l] = o
	for c in CAPAS:
		var w: int = a[c].size() / nv
		var x = a[c].duplicate()
		x.resize(usa.size() * w)
		if w == 1:
			for i in usa.size():
				x[i] = a[c][usa[i]]
		else:
			for i in usa.size():
				for j in w:
					x[i * w + j] = a[c][usa[i] * w + j]
		if sal[c] == null:
			sal[c] = x
		else:
			sal[c].append_array(x)

## Una jeringa, un torniquete, una venda o un cargador de pistola en su hueco, atado a la tela que lo lleva; `bit`: con cuál se esconde.
static func _hueco(sal: Array, ix: Array, p: Dictionary, e: Array, q: Dictionary, bit: int, hasta := 3) -> void:
	var a: Array = p.a
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var cr: Vector3 = e[2]
	var x := xf(q.xf)
	var su := PackedInt32Array()
	var de: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, de.size(), 3):
		if roundi(c[de[t]].a * 255.0) == int(e[1]):
			su.append_array([de[t], de[t + 1], de[t + 2]])
	var b := {}
	var usa := PackedInt32Array()
	for i in su:
		if not b.has(i):
			b[i] = usa.size()
			usa.append(i)
	var base: int = (sal[0] as PackedVector3Array).size()
	for l in hasta:                                              # de lejos del todo no se ven
		var o: PackedInt32Array = ix[l]
		for i in su:
			o.append(b[i] + base)
		ix[l] = o
	for i in usa:
		sal[Mesh.ARRAY_VERTEX].append(x * ((a[Mesh.ARRAY_VERTEX][i] as Vector3) + cr * ESC))
		sal[Mesh.ARRAY_NORMAL].append((x.basis * (a[Mesh.ARRAY_NORMAL][i] as Vector3)).normalized())
		var tg := x.basis * Vector3(a[Mesh.ARRAY_TANGENT][i * 4], a[Mesh.ARRAY_TANGENT][i * 4 + 1], a[Mesh.ARRAY_TANGENT][i * 4 + 2])
		sal[Mesh.ARRAY_TANGENT].append_array([tg.x, tg.y, tg.z, a[Mesh.ARRAY_TANGENT][i * 4 + 3]])
		sal[Mesh.ARRAY_COLOR].append(Color(c[i].r, c[i].g, c[i].b, bit / 255.0))
		sal[Mesh.ARRAY_TEX_UV].append(a[Mesh.ARRAY_TEX_UV][i])
		sal[Mesh.ARRAY_TEX_UV2].append(a[Mesh.ARRAY_TEX_UV2][i])
		sal[Mesh.ARRAY_BONES].append_array(PackedInt32Array(q.b))
		sal[Mesh.ARRAY_WEIGHTS].append_array(PackedFloat32Array(q.w))
const ESC := 0.95245                   ## tools/oliver/traer.gd → ALTO

# ------------------------------------------------------------------------------------------------ el color

static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SH
	for t in ["dibujo", "relieve", "telas"]:
		m.set_shader_parameter(t, load(D + t + ".webp"))
	m.set_shader_parameter("tabla", load(D + "colores.res"))
	var z := PackedInt32Array()
	z.resize(34)
	m.set_shader_parameter("pal", z)
	return m

static func n_color(c: String) -> int:
	return maxi(COLORES.find("grafito" if c == "gris" else c), 0)

## `col`: lugar → color («chaleco», «cinturon», «cabeza», «bolsa», «ingle», «cara», «mochila»); `u`: la tela del uniforme ("" = como viene).
static func pintar(m: ShaderMaterial, col: Dictionary, u: String) -> void:
	var p := PackedInt32Array()
	p.resize(34)
	for z in LAMINAS:
		for l in LAMINAS[z]:
			p[l] = n_color(str(col.get(z, "grafito")))
	m.set_shader_parameter("pal", p)
	var t := Vector4.ZERO
	var ac := Vector4.ZERO
	if TRAJES.has(u):
		var q: Vector3 = TRAJES[u][0]
		t = Vector4(q.x, q.y, q.z, 1.0)
		if TRAJES[u][1] != null:
			ac = Vector4(TRAJES[u][1].x, TRAJES[u][1].y, TRAJES[u][1].z, 1.0)
	elif COLORES.find(u) >= LISOS:
		t.w = 2.0 + COLORES.find(u) - LISOS
		if ACCES.has(u):
			ac = Vector4(ACCES[u].x, ACCES[u].y, ACCES[u].z, 1.0)
	m.set_shader_parameter("traje", t)
	m.set_shader_parameter("accesorio", ac)
