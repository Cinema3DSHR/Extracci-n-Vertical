extends "res://systems/map/laboratorio_map.gd"
## MAPAS DE COMBATE POR EQUIPOS (Represa, Petrolera, Tren, Barco, Hospital, Patio 9): los arma tools/mapas/*.py, los hornea Blender en
## Cinema3DSHR (prerender/mapas) y tools/mapas/preparar.py los deja en assets/mapas/<id>/ (mapa.json, nav.json y h/ con los atlas).
## Misma técnica que LAB-02 (hereda de laboratorio_map.gd): cada zona es un mallado con su atlas ya iluminado, sin luces ni sombras del motor.
## Lo que agrega:
##  · exteriores livianos: el paisaje lejano se horneó a 1–5 px/m y encima va una textura de detalle repetida (una sola, gris, 512²);
##  · cielo = una imagen en una esfera; agua, cascadas y llama = shaders planos (los de Black Veil), sin reflejos ni transparencias grandes;
##  · mallas repetidas: los vagones del tren se hornearon UNA vez por tipo y se dibujan tantas veces como haga falta (5, 7, 9 u 11 vagones);
##  · paisaje en marcha (el tren está quieto y el mundo pasa) y nieve de cuadraditos opacos;
##  · tamaños: `tam` = "chico" cierra pasos con persianas para partidas de pocos jugadores.
##  · se dibuja sólo lo que se puede ver desde donde está la cámara (ver_celdas.gd, calculado por tools/mapas/ver_rapidas.py).
## Sin class_name (paquete de código).

const RAIZ := "res://assets/mapas/"
const SUELO_LAYER := 16              ## pisos y escaleras: los tocan las balas, la cámara y la vista (no los personajes, que siguen la altura del piso)
const BARANDA_LAYER := 2             ## barandas y vanos: frenan a los personajes, no a las balas
const LEJOS := {"mar": 1500.0}       ## alcance de la cámara con mar (el horizonte); el resto, 420 m

var alcance := 420.0
var piezas := {}                     ## malla → {mats: [Material], baja, alta: bool, pedido: bool, inst: [Rect2], y}
var _movil: Node3D
var _tunel: Node3D                          ## la pared que pasa (tunel.gd)
var _cielo: MeshInstance3D
var _nieve: MultiMeshInstance3D

func _init() -> void:
	pref = ""

static func dir_de(id: String) -> String:
	return RAIZ + id + "/"

func dir_nav() -> String:
	return dir_de(id_mapa)

static func instalado(id: String) -> bool:
	return FileAccess.file_exists(dir_de(id) + "h/indice.json")

## Un mismo largo con varias formaciones (el tren de carga: «_8a», «_8b»…): si se pide «_8», se sortea una y no se repite la última.
static var _ultima := ""
func _sortear() -> void:
	var l := []
	for q in "abcdefgh":
		if FileAccess.file_exists(dir_de(id_mapa) + "juego%s%s.json" % [variante, q]):
			l.append(variante + q)
	if l.size() > 1:
		l.erase(_ultima)
	if not l.is_empty():
		variante = l.pick_random()
		_ultima = variante

func build() -> void:
	_sortear()
	data_path = dir_de(id_mapa) + "juego%s.json" % variante             # sólo lo que se usa jugando (tools/mapas/juego_rapidas.py)
	if not FileAccess.file_exists(data_path):                          # un paquete de antes de la 0.99.9: trae la descripción entera
		data_path = dir_de(id_mapa) + "mapa%s.json" % variante
	d = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	var r: Array = d.rect
	rect = Rect2(r[0], r[1], r[2], r[3])
	var ini: Array = d.inicio
	start = Vector3(float(ini[0]), float(d.get("inicio_y", 0.0)), float(ini[1]))
	npcs = []                                       # los pone el modo de juego
	_niveles = d.niveles
	for a in d.get("agua", []):
		if str(a.tipo) == "mar":
			alcance = LEJOS.mar
	Opt.load_opts()
	await respiro()
	_build_collisions()
	await respiro()
	_build_floors()
	_cerrar_pasos()
	_build_glass()
	await respiro()
	_mat_proto = _material()
	_mat_proto.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	_mat_proto.render_priority = 0
	todo_alta = Opt.mapa_todo_alta
	max_alta = Opt.zonas_alta
	await _cargar_piezas()
	_build_sky()
	await respiro()
	_build_water()
	_build_flare()
	if d.has("vuelo"):
		var vu: Node3D = load("res://systems/map/vuelo.gd").new()
		add_child(vu)
		vu.armar(self, d.vuelo)
	if d.has("tunel"):
		var tu: Node3D = load("res://systems/map/tunel.gd").new()
		add_child(tu)
		tu.armar(self, d.tunel)
		_tunel = tu
	if d.has("nieve"):
		_build_snow()
	_cargar_vista(dir_de(id_mapa) + "h/ve%s%s.bin" % [variante, "_" + tam if tam != "" else ""])
	baked = not piezas.is_empty()
	has_bake = baked
	process_priority = 1000

# ------------------------------------------------------------------------------------------------ colisiones

const METAL_IDS := ["tren", "barco", "petrolera", "contenedores"]

func _cuerpo(cuerpos: Dictionary, capa: int, sup: String) -> StaticBody3D:
	var k := "%d_%s" % [capa, sup]
	if not cuerpos.has(k):
		var sb := StaticBody3D.new()
		sb.name = "Col_" + k
		sb.collision_layer = capa | (128 if capa == 2 else 0)      # 128: también frena a la cámara (rejas, barandas, vidrios)
		sb.collision_mask = 0
		sb.set_meta("surface", sup)
		add_child(sb)
		cuerpos[k] = sb
	return cuerpos[k]

func _superficie(p: Dictionary) -> String:
	var m := str(p.get("m", ""))
	var tag := str(p.get("tag", ""))
	if tag == "vidrio" or m.begins_with("vidrio"):
		return "glass"
	if bool(p.get("metal", false)) or m.begins_with("chapa") or m.begins_with("acero") or m.begins_with("metal") or tag in ["contenedor", "baranda", "maquina", "cano", "tablero", "tambor", "loco"]:
		return "metal"
	if m.begins_with("madera") or tag in ["cajon", "palet", "cucheta"]:
		return "wood"
	if tag in ["mueble", "cama", "biombo"]:
		return "wood"
	return "metal" if id_mapa in METAL_IDS else "concrete"

func _build_collisions() -> void:
	var cuerpos := {}
	var letras: String = str(d.materiales) if d.has("materiales") else IMP.tabla(id_mapa + variante)
	var k := -1
	for p in d.partes:
		if not bool(p.get("solid", false)) or str(p.s) == "seg":
			continue
		k += 1
		var t: Array = p.t
		var h := float(t[1])
		var c: Array = p.c
		var sb := _cuerpo(cuerpos, BARANDA_LAYER if bool(p.get("solo_jugador", false)) else WORLD_LAYER, _superficie(p))
		IMP.anota(sb, letras, k)
		var xf := Transform3D(Basis(Vector3.UP, -deg_to_rad(float(p.get("rot", 0.0)))), Vector3(float(c[0]), float(p.y0) + h * 0.5, float(c[1])))
		if str(p.s) == "cyl" or str(p.get("col", "")) == "cyl":
			var cs := CylinderShape3D.new()
			cs.radius = float(t[0]) * 0.5
			cs.height = h
			var n := CollisionShape3D.new()
			n.shape = cs
			n.transform = xf
			sb.add_child(n)
			solids += 1
		else:
			_shape(sb, BoxShape3D.new(), xf, Vector3(maxf(float(t[0]), 0.04), h, maxf(float(t[2]), 0.04)))

## Pasos cerrados del tamaño chico: persiana metálica con franjas (se ve y se entiende que por ahí no se pasa).
func _cerrar_pasos() -> void:
	var tm = d.get("tamanos", {}).get(tam)
	if tm == null:
		return
	var sh := Shader.new()
	sh.code = PERSIANA
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var sb := StaticBody3D.new()
	sb.name = "Cierres"
	sb.collision_layer = WORLD_LAYER
	sb.collision_mask = 0
	sb.set_meta("surface", "metal")
	add_child(sb)
	for q in tm.cierres:
		var ancho := float(q.w)
		var alto := float(q.h)
		var c := Vector3(float(q.c[0]), float(q.y) + alto * 0.5, float(q.c[1]))
		var tz := Vector3(0.12, alto, ancho) if str(q.ori) == "v" else Vector3(ancho, alto, 0.12)
		_shape(sb, BoxShape3D.new(), Transform3D(Basis.IDENTITY, c), tz)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = tz
		mi.mesh = bm
		mi.material_override = mat
		mi.position = c
		add_child(mi)

const PERSIANA := """shader_type spatial;
render_mode unshaded;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment() {
	float u = abs(wn.x) > 0.5 ? wp.z : wp.x;
	float lama = fract(wp.y * 7.0);
	vec3 c = mix(vec3(0.115, 0.125, 0.14), vec3(0.24, 0.255, 0.275), smoothstep(0.0, 0.25, lama) * (1.0 - smoothstep(0.7, 1.0, lama)));
	float fr = step(0.5, fract((u + wp.y) * 2.2));
	float banda = step(1.0, mod(wp.y, 4.0)) * step(mod(wp.y, 4.0), 1.28);
	c = mix(c, mix(vec3(0.05), vec3(0.72, 0.42, 0.04), fr), banda);
	ALBEDO = c;
}"""

## Cuerpos que frenan balas pero dejan ver (las ventanillas del tren): no tapan a nadie en c90_game._update_vision.
func transparentes() -> Array[RID]:
	var l: Array[RID] = []
	if d.has("marcha"):
		for c in get_children():
			if c is StaticBody3D and str(c.name).ends_with("_glass"):
				l.append(c.get_rid())
	return l

## Vidrios: opacos y espejados (como en LAB-02), salvo los que dan al paisaje del tren, que dejan ver.
func _build_glass() -> void:
	super._build_glass()
	if vidrio_nodo and d.has("marcha"):
		var m := vidrio_nodo.material_override as StandardMaterial3D
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1, 1, 1, 0.22)

# ------------------------------------------------------------------------------------------------ piezas horneadas

const DETALLE := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D det : filter_linear_mipmap, repeat_enable;
uniform vec3 tono = vec3(1.0);
void fragment() {
	float g = texture(det, UV2).r;
	ALBEDO = texture(atlas, UV).rgb * g * g * 4.0 * tono;
}"""

## Lo horneado tiene las balizas rojas prendidas; `sin_rojo` dice cuánto queda de cada punto cuando se apagan. El juego mezcla las dos: la luz roja barre el casco de punta
## a punta, un lado y después el otro, como una baliza que gira. No es una luz del motor: son dos lecturas de textura.
const BALIZAS := """shader_type spatial;
render_mode unshaded;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D sin_rojo : filter_linear_mipmap, repeat_disable;
uniform vec3 tono = vec3(1.0);
varying float fase;
void vertex() { fase = VERTEX.x * 0.10 + (VERTEX.z > 0.0 ? 1.57 : 0.0); }
void fragment() {
	float k = 0.5 + 0.5 * sin(TIME * 3.4 - fase);
	ALBEDO = texture(atlas, UV).rgb * mix(texture(sin_rojo, UV).rgb, vec3(1.0), 0.12 + 0.88 * k * k) * tono;
}"""

## Como BALIZAS, y además la luz de las lámparas del túnel que entra por los portones y las ventanas: una franja que corre de la locomotora a la cola, al paso de la pared
## (systems/map/tunel.gd: 24 m entre lámparas). Se nota más en lo que mira a los costados.
const TREN := """shader_type spatial;
render_mode unshaded;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D sin_rojo : filter_linear_mipmap, repeat_disable;
uniform vec3 tono = vec3(1.0);
uniform float vel = 22.0;
varying float fase;
varying float x;
varying float lado;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	x = p.x;
	fase = p.x * 0.10 + (p.z > 0.0 ? 1.57 : 0.0);
	lado = clamp(abs(p.z) / 5.0, 0.0, 1.0);
}
void fragment() {
	float k = 0.5 + 0.5 * sin(TIME * 3.4 - fase);
	float l = 0.5 + 0.5 * cos((x + TIME * vel) * 0.2617994);
	l *= l;
	ALBEDO = texture(atlas, UV).rgb * mix(texture(sin_rojo, UV).rgb, vec3(1.0), 0.12 + 0.88 * k * k) * (1.0 + l * l * lado * vec3(0.30, 0.24, 0.15)) * tono;
}"""

func _cargar_piezas() -> void:
	var dirh := dir_de(id_mapa) + "h/"
	if not FileAccess.file_exists(dirh + "indice.json"):
		return
	var idx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dirh + "indice.json"))
	for z in d.zonas:
		var malla := str(z.get("malla", z.id))
		if not idx.has(malla):
			continue
		if not piezas.has(malla):
			piezas[malla] = {"mats": [], "baja": null, "alta": false, "pedido": false, "t": 0.0, "inst": [], "y": float(z.get("y", z.get("y0", 0.0))), "cab": idx[malla], "dx": [], "movil": bool(z.get("movil", false)), "esc": bool(z.get("esc", false))}
		var rc: Array = z.rect
		piezas[malla].inst.append(Rect2(float(rc[0]), float(rc[1]), float(rc[2]) - float(rc[0]), float(rc[3]) - float(rc[1])))
		piezas[malla].dx.append(float(z.get("dx", 0.0)))
	var ids: Array = piezas.keys()
	var tarea := WorkerThreadPool.add_group_task(func(i: int): _leer_pieza(dirh, ids[i]), ids.size())
	for id in ids:
		piezas[id].baja = load(dirh + _img(id) + "_b.webp") as Texture2D
		await respiro()
	WorkerThreadPool.wait_for_group_task_completion(tarea)
	for id in ids:
		_crear_pieza(dirh, id)
		await respiro()

func _leer_pieza(dirh: String, id: String) -> void:
	var fa := FileAccess.open(dirh + id + ".bin", FileAccess.READ)
	if fa == null:
		return
	var cab: Dictionary = piezas[id].cab
	var raw := fa.get_buffer(fa.get_length()).decompress(int(cab.bytes), FileAccess.COMPRESSION_GZIP)
	var out := []
	var o := 0
	for n in cab.cortes:
		out.append(bytes_to_var(raw.slice(o, o + int(n))))
		o += int(n)
	_mutex.lock()
	_mallas[id] = out
	_mutex.unlock()

func _crear_pieza(dirh: String, id: String) -> void:
	var m = _mallas.get(id)
	_mallas.erase(id)
	if m == null:
		return
	var q: Dictionary = piezas[id]
	var mesh := ArrayMesh.new()
	if (m[0] as PackedVector3Array).size() > 0:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m[0]
		arr[Mesh.ARRAY_TEX_UV] = m[1]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat: Material
		if ResourceLoader.exists(dirh + _img(id) + "_r.webp"):        # con balizas rojas que giran
			mat = ShaderMaterial.new()
			mat.shader = _shader(TREN if d.has("tunel") else BALIZAS)
			mat.set_shader_parameter("atlas", q.baja)
			mat.set_shader_parameter("sin_rojo", load(dirh + _img(id) + "_r.webp"))
		else:
			mat = _mat_proto.duplicate() as StandardMaterial3D
			mat.albedo_texture = q.baja
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		q.mats.append(mat)
	var k := 2
	for tex in q.cab.get("det", []):
		if (m[k] as PackedVector3Array).size() > 0:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = m[k]
			arr[Mesh.ARRAY_TEX_UV] = m[k + 1]
			arr[Mesh.ARRAY_TEX_UV2] = m[k + 2]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var sm := ShaderMaterial.new()
			sm.shader = _shader(DETALLE)
			sm.set_shader_parameter("atlas", q.baja)
			sm.set_shader_parameter("det", load(dirh + "det_%s.webp" % str(tex)))
			mesh.surface_set_material(mesh.get_surface_count() - 1, sm)
			q.mats.append(sm)
		k += 3
	if q.movil:
		_movil = Node3D.new()
		_movil.name = "Paisaje"
		add_child(_movil)
		var largo := float(d.marcha.largo)
		var n := int(d.marcha.get("copias", 2))
		var tr := _trozos(mesh, false) if trozos else [mesh]
		for j in range(-n, n + 1):
			for c in tr.size():
				_poner_pieza(_movil, tr[c], float(j) * largo, "P_%s_%d" % [id, (j + n) * tr.size() + c])
	elif q.esc and trozos:
		var tr := _trozos(mesh, true)
		for c in tr.size():
			_poner_pieza(self, tr[c], q.dx[0], "P_%s_%d" % [id, c])
	else:
		for j in q.dx.size():
			_poner_pieza(self, mesh, q.dx[j], "P_%s_%d" % [id, j])

## Lo de afuera es una malla enorme que rodea al mapa (el paisaje del tren: 30 mil triángulos por cada 120 m, cinco copias). Entera, se dibujaba toda con sólo
## asomar una punta en cámara. En cuatro trozos la placa descarta lo que queda a los costados y ver_celdas.gd, lo que no se ve por puertas y ventanas.
## `det` = partir también las caras con textura de detalle (la roca de la represa); el piso nevado del tren son pocos triángulos y queda entero.
var trozos := true
func _trozos(mesh: ArrayMesh, det: bool) -> Array:
	var r := []
	var resto := ArrayMesh.new()
	for k in 4:
		r.append(ArrayMesh.new())
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		if s > 0 and not det:
			resto.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			resto.surface_set_material(resto.get_surface_count() - 1, mesh.surface_get_material(s))
			continue
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var u2 := PackedVector2Array()
		if arr[Mesh.ARRAY_TEX_UV2] != null:
			u2 = arr[Mesh.ARRAY_TEX_UV2]
		var vs := []
		var us := []
		var us2 := []
		for k in 4:
			vs.append(PackedVector3Array())
			us.append(PackedVector2Array())
			us2.append(PackedVector2Array())
		for i in range(0, v.size(), 3):
			var c := v[i] + v[i + 1] + v[i + 2]
			var k := (1 if c.x > 0.0 else 0) + (2 if c.z > 0.0 else 0)
			for j in 3:
				vs[k].append(v[i + j])
				us[k].append(uv[i + j])
				if not u2.is_empty():
					us2[k].append(u2[i + j])
		for k in 4:
			if vs[k].is_empty():
				continue
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = vs[k]
			a[Mesh.ARRAY_TEX_UV] = us[k]
			if not u2.is_empty():
				a[Mesh.ARRAY_TEX_UV2] = us2[k]
			(r[k] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			r[k].surface_set_material(r[k].get_surface_count() - 1, mesh.surface_get_material(s))
	r.append(resto)
	return r.filter(func(m): return m.get_surface_count() > 0)

func _poner_pieza(padre: Node3D, mesh: Mesh, dx: float, nombre: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nombre
	mi.mesh = mesh
	mi.position.x = dx
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	padre.add_child(mi)
	dibujadas += 1

static var _shaders := {}
static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]

func _armar_sitios() -> Array:
	var r := []
	var n := {}
	for z in d.zonas:
		var malla := str(z.get("malla", z.id))
		var k: int = n.get(malla, 0)
		n[malla] = k + 1
		if not bool(z.get("esc", false)) and not bool(z.get("movil", false)):
			var c: Array = z.rect
			r.append([Rect2(float(c[0]), float(c[1]), float(c[2]) - float(c[0]), float(c[3]) - float(c[1])).grow(0.6), float(z.get("y0", -0.4)) - 0.2, float(z.get("y1", 3.5)) - 0.5, [find_child("P_%s_%d" % [malla, k], true, false)]])
	return r

## Mira nocturna (1) o térmica (2): el mapa entero cambia de color (los cuerpos, en luz_viva.gd).
func mirar_con(v: int, lente := false) -> void:
	if lente:                                                        # adentro de la lente el color lo pone lente_1p.gdshader
		v = 0
	var c: Color = [Color.WHITE, Color(0.24, 1.35, 0.40), Color(0.20, 0.23, 0.31)][v]
	for id in piezas:
		for m in piezas[id].mats:
			if m is StandardMaterial3D:
				(m as StandardMaterial3D).albedo_color = c
			else:
				(m as ShaderMaterial).set_shader_parameter("tono", Vector3(c.r, c.g, c.b))
	if _tunel:
		_tunel.tono(c)

func _tex(id: String, t: Texture2D) -> void:
	for m in piezas[id].mats:
		if m is StandardMaterial3D:
			(m as StandardMaterial3D).albedo_texture = t
		else:
			(m as ShaderMaterial).set_shader_parameter("atlas", t)

# ------------------------------------------------------------------------------------------------ carga en alta

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		if _cielo:
			_cielo.global_position = cam.global_position
		if _nieve:
			_nieve.global_position = cam.global_position
	if _movil:
		_movil.position.x = -fmod(Time.get_ticks_msec() * 0.001 * float(d.marcha.vel), float(d.marcha.largo))
	if not has_bake:
		return
	_ver_celda()
	_t += dt
	for id in piezas:
		if piezas[id].pedido and _recibir(id, false):
			break
	if _t < 0.15 and not _first:
		return
	_t = 0.0
	_pedir_alta(_first)
	_first = false

func _pedir_alta(sync: bool) -> void:
	if todo_alta and cargadas == piezas.size():                       # ya está todo en alta: nada que ordenar
		return
	var p := Vector2(_focus.x, _focus.z)
	var orden: Array = []
	var vistas := {}
	for id in piezas:
		var q: Dictionary = piezas[id]
		if vistas.has(_img(id)):
			continue
		vistas[_img(id)] = true
		var dm := 1e9
		for r in q.inst:
			dm = minf(dm, _dist_to_rect(p, r))
		if q.esc or q.movil:
			dm = 0.0                                                  # el exterior se ve de todos lados
		elif absf(_focus.y - float(q.y)) > 2.5:
			dm += 6.0
		orden.append([dm, id])
	orden.sort()
	for i in orden.size():
		var id: String = orden[i][1]
		var q: Dictionary = piezas[id]
		if todo_alta or i < max_alta:
			if not q.alta and not q.pedido and ((sync and i < ARRANQUE_ALTA) or (not sync and _pend_n < MAX_PEND)):
				if ResourceLoader.exists(_ruta(id)):
					ResourceLoader.load_threaded_request(_ruta(id))
					q.pedido = true
					_pend_n += 1
		elif q.alta and Time.get_ticks_msec() * 0.001 - float(q.t) > VIDA_MIN and i > max_alta + 2:
			_tex(id, q.baja)
			q.alta = false
			cargadas -= 1
	if sync:
		for id in piezas:
			if piezas[id].pedido:
				_recibir(id, true)

func _ruta(id: String) -> String:
	return dir_de(id_mapa) + "h/" + _img(id) + ".webp"

## La imagen de una malla: la suya o, si varias comparten una sola (los vagones del tren de carga), la que diga su ficha («tex»).
func _img(id: String) -> String:
	return str(piezas[id].cab.get("tex", id))

func _recibir(id: String, esperar: bool) -> bool:
	if not esperar:
		var st := ResourceLoader.load_threaded_get_status(_ruta(id))
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		if st != ResourceLoader.THREAD_LOAD_LOADED:
			piezas[id].pedido = false
			_pend_n = maxi(_pend_n - 1, 0)
			return false
	var tex := ResourceLoader.load_threaded_get(_ruta(id)) as Texture2D
	piezas[id].pedido = false
	_pend_n = maxi(_pend_n - 1, 0)
	if tex == null:
		return false
	for q in piezas:                                                  # las que comparten la imagen quedan listas de una vez
		if q == id or _img(q) == _img(id):
			_tex(q, tex)
			piezas[q].alta = true
			piezas[q].t = Time.get_ticks_msec() * 0.001
			cargadas += 1
	return true

# ------------------------------------------------------------------------------------------------ cielo

const CIELO := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D img : source_color, filter_linear, repeat_disable;
void fragment() { ALBEDO = texture(img, UV).rgb; }"""

func _build_sky() -> void:
	var ruta := dir_de(id_mapa) + "h/cielo.webp"
	if not ResourceLoader.exists(ruta):
		return
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var nu := 48
	var nv := 20
	var rad := alcance * 0.93
	for j in nv + 1:
		var b := float(j) / nv
		var el := (0.5 - b) * PI
		for i in nu + 1:
			var a := float(i) / nu
			var az := (a - 0.5) * TAU
			v.append(Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el)) * rad)
			uv.append(Vector2(clampf(a, 0.0005, 0.9995), b))
	for j in nv:
		for i in nu:
			var k := j * (nu + 1) + i
			ix.append_array(PackedInt32Array([k, k + 1, k + nu + 2, k, k + nu + 2, k + nu + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := ShaderMaterial.new()
	m.shader = _shader(CIELO)
	m.set_shader_parameter("img", load(ruta))
	m.render_priority = 100                                          # último de lo opaco: sólo pinta lo que quedó sin tapar
	_cielo = MeshInstance3D.new()
	_cielo.name = "Cielo"
	_cielo.mesh = mesh
	_cielo.material_override = m
	_cielo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cielo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cielo)

# ------------------------------------------------------------------------------------------------ agua (shaders livianos de Black Veil: opacos, sin luces)

const AGUA := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 agua : source_color = vec3(0.05, 0.22, 0.24);
uniform vec3 cielo : source_color = vec3(0.7, 0.8, 0.88);
uniform vec3 alto : source_color = vec3(0.35, 0.5, 0.7);
uniform vec3 sol = vec3(0.4, 0.7, 0.5);
uniform vec3 sol_c = vec3(1.0, 0.93, 0.78);
uniform float corre = 0.0;            // m/s hacia el sur (+z)
uniform float pie_z = -999.0;         // z donde cae el agua: espuma al pie
uniform float pie_l = 9.0;
uniform float ola = 0.0;              // oleaje (m)
uniform float lejos = 0.0;            // 1 = mar abierto: se funde con el horizonte
varying vec3 wp;
varying vec3 no;
vec3 onda(vec2 p, vec2 dir, float largo, float amp, float vel, float t) {
	float k = 6.2831 / largo;
	float f = dot(p, normalize(dir)) * k - t * vel * k;
	return vec3(sin(f) * amp, cos(f) * amp * k * normalize(dir));
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	no = vec3(0.0, 1.0, 0.0);
	if (ola > 0.0) {
		vec3 o = onda(w.xz, vec2(1.0, 0.35), 34.0, 0.32, 4.5, TIME) + onda(w.xz, vec2(-0.4, 1.0), 19.0, 0.16, 3.2, TIME) + onda(w.xz, vec2(0.7, -0.6), 9.0, 0.06, 2.4, TIME);
		float k = ola * (1.0 - smoothstep(140.0, 500.0, length(w.xz)));
		VERTEX.y += o.x * k;
		no = normalize(vec3(-o.y * k, 1.0, -o.z * k));
	}
	wp = w;
}
void fragment() {
	float t = TIME;
	float a = 1.0 - smoothstep(30.0, 260.0, length(wp.xz - CAMERA_POSITION_WORLD.xz));
	vec2 p = wp.xz - vec2(0.0, t * corre);
	vec2 q = p + vec2(sin(p.y * 0.23 + t * 0.4) * 2.3 + sin(p.x * 0.071 - t * 0.2) * 4.0, sin(p.x * 0.19 - t * 0.3) * 2.1);
	vec2 r = vec2(sin(dot(q, vec2(0.83, 0.31)) * 1.37 + t * 1.6) + sin(dot(q, vec2(-0.29, 0.96)) * 2.11 - t * 1.9) * 0.6 + sin(dot(q, vec2(0.62, 0.78)) * 3.73 + t * 2.7) * 0.3,
			sin(dot(q, vec2(0.41, -0.91)) * 1.61 + t * 1.2) + sin(dot(q, vec2(0.98, 0.17)) * 2.87 + t * 2.3) * 0.5);
	vec3 n = normalize(no + vec3(r.x, 0.0, r.y) * (0.015 + 0.055 * a));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float fres = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec3 rf = reflect(-v, n);
	vec3 ci = mix(cielo, alto, smoothstep(0.0, 0.55, max(rf.y, 0.0)));
	vec3 c = mix(agua, ci, clamp(fres * 0.9 + 0.06, 0.0, 1.0));
	float sp = max(dot(rf, sol), 0.0);
	c += sol_c * (pow(sp, 240.0) * 1.6 + pow(sp, 28.0) * 0.18);
	float pie = wp.z - pie_z;
	float esp = (1.0 - smoothstep(0.0, pie_l, pie)) + (1.0 - smoothstep(0.0, pie_l * 3.0, pie)) * 0.4;
	float ve = 0.5 + 0.5 * sin(q.x * 1.7 + sin(q.y * 0.6) * 2.0 + r.x) * sin(q.y * 0.9 + r.y);
	c = mix(c, mix(vec3(0.86, 0.91, 0.92), cielo, 0.25), clamp(esp * (0.3 + ve), 0.0, 0.92) * step(-900.0, pie_z));
	ALBEDO = mix(c, cielo, lejos * smoothstep(250.0, 1300.0, length(wp.xz)));
}"""

const CAIDA := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 tinte : source_color = vec3(1.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float baja = UV.y;
	float y = sqrt(baja + 0.02) * 16.0 - TIME * 3.4;
	float hilos = vn(vec2(UV.x * 1.6, y * 0.8)) * 0.6 + vn(vec2(UV.x * 4.2, y * 1.9)) * 0.4;
	vec3 c = mix(vec3(0.30, 0.47, 0.50), vec3(0.93, 0.96, 0.97), smoothstep(0.25 - baja * 0.2, 0.72 - baja * 0.25, hilos));
	ALBEDO = c * (0.86 + 0.14 * baja) * tinte;
}"""

func _color_cielo(ry: float) -> Color:
	var img: Image = null
	var t = load(dir_de(id_mapa) + "h/cielo.webp") if ResourceLoader.exists(dir_de(id_mapa) + "h/cielo.webp") else null
	if t:
		img = (t as Texture2D).get_image()
	if img == null:
		return Color(0.7, 0.8, 0.88)
	if img.is_compressed():
		img.decompress()
	var y := clampi(int((0.5 - ry * 0.5) * img.get_height()), 0, img.get_height() - 1)
	var s := Color(0, 0, 0)
	for i in 32:
		s += img.get_pixel(int((i + 0.5) / 32.0 * img.get_width()), y)
	return Color(s.r / 32.0, s.g / 32.0, s.b / 32.0)

func _build_water() -> void:
	var aguas: Array = d.get("agua", [])
	if aguas.is_empty():
		return
	var ac: Array = d.get("agua_color", [0.05, 0.22, 0.24])
	var hor := _color_cielo(0.03)
	var alto := _color_cielo(0.45)
	var sol = d.get("sol")
	var sd := Vector3(0, 1, 0)
	var sc := Color(0, 0, 0)
	if sol is Dictionary:
		var a := deg_to_rad(float(sol.az))
		var b := deg_to_rad(float(sol.alt))
		sd = Vector3(sin(a) * cos(b), sin(b), -cos(a) * cos(b))
		var k: float = clampf(float(sol.e) / 4.6, 0.12, 1.0)
		sc = Color(float(sol.color[0]) * k, float(sol.color[1]) * k, float(sol.color[2]) * k)
	var pie := -999.0
	for c in d.get("caidas_agua", []):
		pie = float(c.z) + float(c.sale)
	for a in aguas:
		var tipo := str(a.tipo)
		var m := ShaderMaterial.new()
		m.shader = _shader(AGUA)
		m.set_shader_parameter("agua", Color(float(ac[0]), float(ac[1]), float(ac[2])).linear_to_srgb())
		m.set_shader_parameter("cielo", hor)
		m.set_shader_parameter("alto", alto)
		m.set_shader_parameter("sol", sd)
		m.set_shader_parameter("sol_c", Vector3(sc.r, sc.g, sc.b))
		m.set_shader_parameter("corre", 2.4 if tipo == "canal" else (1.4 if tipo == "rio" else 0.0))
		if tipo == "canal" and pie > -900.0:
			m.set_shader_parameter("pie_z", pie)
		var r: Array = a.rect
		var mallas := []
		if tipo == "mar":
			m.set_shader_parameter("ola", 1.0)
			m.set_shader_parameter("lejos", 1.0)
			mallas = _mallas_mar(float(d.rect[0]) - 24.0, float(d.rect[0]) + float(d.rect[2]) + 24.0, float(d.rect[1]) - 24.0, float(d.rect[1]) + float(d.rect[3]) + 24.0)
		else:
			mallas = [_quad(float(r[0]), float(r[2]), float(r[1]), float(r[3]))]
		for k in mallas.size():
			var mi := MeshInstance3D.new()
			mi.name = "Agua_%s_%d" % [tipo, aguas.find(a) * 10 + k]
			mi.mesh = mallas[k]
			mi.material_override = m
			mi.position.y = float(a.y)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 4.0
			add_child(mi)
	for c in d.get("caidas_agua", []):
		_cascada(c, hor)

## Grilla del mar: cada 3 m cerca del mapa y creciendo hacia el horizonte. En cuatro cuartos, para no dibujar el que queda atrás.
func _mallas_mar(x0: float, x1: float, z0: float, z1: float) -> Array:
	var ejes := []
	for q in [[x0, x1], [z0, z1]]:
		var der := PackedFloat32Array()
		var x: float = q[0]
		while x < q[1]:
			der.append(x)
			x += 3.0
		der.append(q[1])
		var paso := 4.0
		var lo: float = q[0]
		var hi: float = q[1]
		while hi < 1400.0:
			paso *= 1.3
			lo -= paso
			hi += paso
			der.insert(0, lo)
			der.append(hi)
		ejes.append(der)
	var r := []
	var mx: int = ejes[0].size() / 2
	var mz: int = ejes[1].size() / 2
	for q in [[0, mx, 0, mz], [mx, ejes[0].size() - 1, 0, mz], [0, mx, mz, ejes[1].size() - 1], [mx, ejes[0].size() - 1, mz, ejes[1].size() - 1]]:
		var v := PackedVector3Array()
		var ix := PackedInt32Array()
		var nx: int = q[1] - q[0] + 1
		for j in range(q[2], q[3] + 1):
			for i in range(q[0], q[1] + 1):
				v.append(Vector3(ejes[0][i], 0.0, ejes[1][j]))
		for j in int(q[3] - q[2]):
			for i in nx - 1:
				var k: int = j * nx + i
				ix.append_array(PackedInt32Array([k, k + 1, k + nx + 1, k, k + nx + 1, k + nx]))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_INDEX] = ix
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		r.append(mesh)
	return r

## Cortina de agua: parábola desde el labio hasta el canal.
func _cascada(c: Dictionary, hor: Color) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var n := 10
	var y := float(c.y)
	var ab := float(c.abajo) - 0.1
	for j in n + 1:
		var t := float(j) / n
		var p := Vector3(0, y - (y - ab) * t * t, float(c.z) + float(c.sale) * t)
		v.append(Vector3(float(c.x0), p.y, p.z))
		v.append(Vector3(float(c.x1), p.y, p.z))
		uv.append(Vector2(float(c.x0), t * t))
		uv.append(Vector2(float(c.x1), t * t))
	for j in n:
		var k := j * 2
		ix.append_array(PackedInt32Array([k, k + 1, k + 3, k, k + 3, k + 2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := ShaderMaterial.new()
	m.shader = _shader(CAIDA)
	m.set_shader_parameter("tinte", hor.lerp(Color.WHITE, 0.75))
	var mi := MeshInstance3D.new()
	mi.name = "Cascada"
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ------------------------------------------------------------------------------------------------ llama de la antorcha y nieve

const LLAMA := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 z = normalize(vec3(CAMERA_POSITION_WORLD.x - c.x, 0.0, CAMERA_POSITION_WORLD.z - c.z));
	vec3 x = cross(vec3(0.0, 1.0, 0.0), z);
	vec3 w = c + x * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float h = 1.0 - UV.y;
	float t = TIME;
	float x = (UV.x - 0.5) * 2.0;
	x += (sin(h * 7.0 - t * 9.0) * 0.16 + sin(h * 13.0 - t * 14.0) * 0.07) * h + h * h * 0.35;
	float an = 0.42 * sqrt(clamp(h * 6.0, 0.0, 1.0)) * (1.0 - h) + 0.02;
	float f = smoothstep(an, an * 0.25, abs(x)) * (1.0 - smoothstep(0.75, 1.0, h));
	ALBEDO = mix(vec3(1.0, 0.80, 0.42), vec3(0.95, 0.28, 0.06), clamp(h * 1.2 + abs(x), 0.0, 1.0)) * f * (0.9 + 0.1 * sin(t * 23.0));
}"""

func _build_flare() -> void:
	var l = d.get("llama")
	if not (l is Array):
		return
	var q := QuadMesh.new()
	q.size = Vector2(6.0, 9.0)
	q.center_offset = Vector3(0, 4.5, 0)
	var m := ShaderMaterial.new()
	m.shader = _shader(LLAMA)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Llama"
	mi.mesh = q
	mi.position = Vector3(float(l[0]), float(l[1]), float(l[2]))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	add_child(mi)

## Copos: 220 cuadraditos OPACOS que cruzan alrededor de la cámara a la velocidad del tren (nada transparente); dentro de los vagones no hay.
const COPOS := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 caja = vec3(26.0, 12.0, 22.0);
uniform vec3 vel = vec3(-19.0, -1.6, 0.7);
uniform vec3 color : source_color = vec3(0.8, 0.84, 0.92);
void vertex() {
	vec3 semilla = INSTANCE_CUSTOM.xyz;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = semilla * caja + vel * TIME * (0.8 + 0.4 * INSTANCE_CUSTOM.w) + vec3(0.0, sin(TIME * 2.0 + semilla.x * 40.0) * 0.25, cos(TIME * 1.7 + semilla.z * 40.0) * 0.3);
	p = mod(p - cam, caja) - caja * 0.5 + cam;
	float dentro = step(abs(p.z), 2.35) * step(p.y, 3.15);
	float cerca = smoothstep(0.7, 1.6, length(p - cam));
	vec3 d = normalize(p - cam);
	vec3 s = normalize(vec3(-1.0, -0.08, 0.03));
	vec3 u = normalize(cross(d, s));
	vec3 w = p + (s * VERTEX.x * 3.2 + u * VERTEX.y) * (1.0 - dentro) * cerca;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() { ALBEDO = color; }"""

func _build_snow() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.02)
	var m := ShaderMaterial.new()
	m.shader = _shader(COPOS)
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = 220
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	mm.custom_aabb = AABB(Vector3(-14, -8, -12), Vector3(28, 16, 24))
	_nieve = MultiMeshInstance3D.new()
	_nieve.name = "Nieve"
	_nieve.multimesh = mm
	_nieve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nieve.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_nieve)
