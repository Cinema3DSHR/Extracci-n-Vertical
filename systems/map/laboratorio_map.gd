extends "res://systems/map/c90_map.gd"
## MAPA LAB-02 (laboratorio de 2 torres, 3 niveles: S −4,6 · PB 0 · P1 +4,6). Blender (Cinema3DSHR/prerender/laboratorio)
## hornea CADA AMBIENTE (o un tercio de uno grande) en una ZONA con su atlas (assets/laboratorio/horneado/lab_zNN[_k].webp + .json.gz con el
## mallado en coordenadas de Godot; indice.json trae los encabezados). Godot sólo dibuja esas zonas, el vidrio grande, las colisiones y lo vivo:
## nada de luces ni sombras del motor.
##
## DIBUJADO (dueño 18/12: «que se dibuje lo que veo; lo que no veo, precargado; lejos nunca negro»):
##  · TODAS las zonas están siempre en memoria con su atlas en BAJA (1/8, ~9 px/m) y su mallado binario: nada aparece tarde ni se ve negro.
##    Se dibujan las que están a ≤ SALTOS_DIBUJO puertas/escaleras de la zona del operador (y Godot descarta solo lo que queda fuera de cámara).
##  · ALTA calidad (70 px/m) donde importa: zonas del mismo nivel a `radius` m (de otro nivel, sólo lo pegado) y las que caen en el cono de la
##    cámara (fov/2 + margen, hasta VER_MAX m) a ≤ SALTOS puertas. El atlas en alta se pide al hilo de carga y se cambia en el material
##    (uno por cuadro, para no trabar); al alejarse vuelve el de baja. Histéresis + vida mínima: sin parpadeo al girar. Tope MAX_ALTA.
##  · MODO TODO EN ALTA (por defecto desde 18/12, `todo_alta`): los atlas en alta están importados comprimidos para la placa (ETC2 en Android,
##    ~190 MB las 89 zonas en vez de ~1500 MB descomprimidas). Al armar el mapa se cargan las ARRANQUE_ALTA más urgentes y el resto llega de a
##    una por cuadro por el hilo de carga; nunca se suelta ninguna: no hay más cambios de calidad mientras se juega (sin tirones).
##  · Al armar el mapa los mallados se leen en paralelo (WorkerThreadPool) con bytes_to_var: no se recorre JSON en el teléfono.
## Sin class_name (paquete de código).

const IMP := preload("res://systems/audio/impactos.gd")
const DIR_Z := "res://assets/laboratorio/horneado/"
const ALTO_N := 4.6
const VER_MAX := 40.0
const SALTOS := 3               ## puertas/escaleras para pedir ALTA por el cono de la cámara
const SALTOS_DIBUJO := 7        ## puertas/escaleras hasta donde se dibuja (en baja o alta)
const CONO_EXTRA := 16.0        ## grados que se suman al medio campo visual (pedir antes de que entre en pantalla)
const CONO_SUELTA := 32.0       ## grados extra para SOLTAR (histéresis)
const VIDA_MIN := 2.0
const MAX_PEND := 2             ## pedidos al hilo de carga a la vez
const OTRO_NIVEL := 7.0         ## de otro nivel sólo se pide alta a esta distancia horizontal o menos
static var max_alta := 14       ## zonas en alta a la vez cuando NO está todo en alta (modo «por cercanía», opción del panel)
static var todo_alta := true    ## dueño 18/12: TODO el mapa en alta, comprimido para la placa (ETC2, ~190 MB): se carga de a poco y nunca se suelta
const ARRANQUE_ALTA := 14       ## con todo_alta, cuántas zonas (las de más prioridad) se cargan ya al armar el mapa; el resto llega por el hilo

var id_mapa := "laboratorio"         ## carpeta de assets/mapas (mapa_horneado.gd); los modos de juego lo usan para la red de caminos
var variante := ""                   ## tren: "_5", "_7", "_9", "_11"
var tam := ""                        ## "" completo · clave de d.tamanos ("chico")

func dir_nav() -> String:
	return "res://data/maps/lab_"

var zonas: Dictionary = {}      ## id → {rect, y, nivel, centro, vecinos, mi, mat, baja, alta, pedido, t, amb}
var zona_actual := ""
var cargadas := 0               ## zonas en ALTA
var dibujadas := 0
var vidrio_nodo: MeshInstance3D
var _niveles: Dictionary = {}
var _cam_fwd := Vector3.ZERO
var _cam_fov := 70.0
var _pend_n := 0
var _mallas := {}               ## id → [PackedVector3Array, PackedVector2Array] (lo arman los hilos al empezar)
var _mutex := Mutex.new()

const VER := preload("res://systems/map/ver_celdas.gd")
var por_vista := true           ## se dibuja sólo lo que se puede ver desde donde está la cámara (false: como antes de la 0.99.9; para medir)
var ver = null                  ## systems/map/ver_celdas.gd, o null si el mapa no trae el archivo (entonces, como antes)

func _cargar_vista(ruta: String) -> void:
	var v = VER.new()
	if v.cargar(ruta, self):
		ver = v
		_sitios = _armar_sitios()

## Los ambientes por donde se camina y las piezas que los forman: [rectángulo, piso, techo, [mallas]].
var _sitios := []
func _armar_sitios() -> Array:
	return zonas.values().map(func(z): return [(z.rect as Rect2).grow(0.6), float(z.y) - 0.6, float(z.y) + 3.4, [z.mi]])

## ¿Puede verse desde la cámara a alguien parado en p? Falso sólo si está en un ambiente del que no se alcanza a ver NADA (ni piso, ni paredes, ni techo).
func puede_verse(p: Vector3) -> bool:
	if ver == null or not por_vista or ver.lista <= 0:
		return true
	var adentro := false
	for s in _sitios:
		if p.y > s[1] and p.y < s[2] and (s[0] as Rect2).has_point(Vector2(p.x, p.z)):
			adentro = true
			for m in s[3]:
				if m != null and m.visible:
					return true
	return not adentro

## Cada cuadro, después de la cámara (process_priority 1000). Si no cambió de celda, no hace nada.
func _ver_celda() -> void:
	if ver == null:
		return
	var cam := get_viewport().get_camera_3d()
	if por_vista and cam:
		if ver.mirar(cam.global_position):
			for a in get_tree().get_nodes_in_group("enemies"):          # el que estaba tapado de cerca (c90_game._update_vision) aparece en este mismo cuadro
				if a.get_meta("tapado", false) and puede_verse(a.global_position):
					a.visible = true
					a.set_meta("tapado", false)
	else:
		ver.todo()

func _init() -> void:
	data_path = "res://data/maps/laboratorio_juego.json"               # sólo lo que se usa jugando (tools/mapas/juego_rapidas.py)
	pref = "lab_"

func build() -> void:
	d = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	var r: Array = d.rect
	rect = Rect2(r[0], r[1], r[2], r[3])
	var ini: Array = d.inicio
	start = Vector3(float(ini[0]), float(d.get("inicio_y", 0.0)), float(ini[1]))
	npcs = d.npc
	_niveles = d.niveles
	Opt.load_opts()
	_build_collisions()
	await respiro()
	_build_floors()
	_build_border()
	_build_glass()
	await respiro()
	_mat_proto = _material()
	_mat_proto.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	_mat_proto.render_priority = 0
	max_alta = Opt.zonas_alta
	todo_alta = Opt.mapa_todo_alta
	await _load_zones()
	_cargar_vista(DIR_Z + "ve.bin")
	baked = not zonas.is_empty()
	has_bake = baked
	process_priority = 1000

# ------------------------------------------------------------------------------------------------ colisiones y vidrio

## Muros y muebles sólidos en su altura real. Pisos, losas y descansos no hacen falta: la altura del operador sale de pisos/rampas (c90_pasos.altura).
func _build_collisions() -> void:
	var sb := StaticBody3D.new()
	sb.name = "Colisiones"
	sb.collision_layer = WORLD_LAYER
	sb.collision_mask = 0
	sb.set_meta("surface", "concrete")
	add_child(sb)
	var letras: String = IMP.tabla("laboratorio")
	var k := -1
	for p in d.partes:
		if not bool(p.solid):
			continue
		var tag := str(p.get("tag", ""))
		if tag == "losa" or tag == "descanso" or tag == "techo_losa":
			continue
		k += 1
		var t: Array = p.t
		var h := float(t[1])
		var c: Array = p.c
		var basis := Basis(Vector3.UP, -deg_to_rad(float(p.rot)))
		var origin := Vector3(float(c[0]), float(p.y0) + h * 0.5, float(c[1]))
		if str(p.s) in ["box", "cyl"]:
			IMP.anota(sb, letras, k)
		match str(p.s):
			"box":
				_shape(sb, BoxShape3D.new(), Transform3D(basis, origin), Vector3(maxf(float(t[0]), 0.1), h, maxf(float(t[2]), 0.1)))
			"cyl":
				var cs := CylinderShape3D.new()
				cs.radius = float(t[0]) * 0.5
				cs.height = h
				var n := CollisionShape3D.new()
				n.shape = cs
				n.transform = Transform3D(basis, origin)
				sb.add_child(n)
				solids += 1

## Pisos y escaleras para las balas, la cámara, la vista y las granadas (capa 16). Los personajes no los tocan: su altura sale de c90_pasos.altura.
func _build_floors() -> void:
	var cuerpos := {}
	var pasos := preload("res://systems/audio/c90_pasos.gd")
	for f in d.get("pisos", []):
		if str(f.get("nivel", "")) == "exterior":
			continue
		var s: String = {"metal": "metal", "wood": "wood", "dirt": "dirt", "grass": "dirt"}.get(pasos.superficie_de(str(f.get("m", ""))), "concrete")
		if not cuerpos.has(s):
			var sb := StaticBody3D.new()
			sb.name = "Piso_" + s
			sb.collision_layer = 16
			sb.collision_mask = 0
			sb.set_meta("surface", s)
			sb.set_meta("piso", true)
			add_child(sb)
			cuerpos[s] = sb
		_shape(cuerpos[s], BoxShape3D.new(), Transform3D(Basis.IDENTITY, Vector3(float(f.x) + float(f.w) * 0.5, float(f.get("y", 0.0)) - 0.06, float(f.z) + float(f.d) * 0.5)), Vector3(float(f.w), 0.12, float(f.d)))
	for r in d.get("rampas", []):
		var q: Array = r.rect
		var en_x := str(r.get("eje", "z")) == "x"
		var a := Vector2(float(r.desde[0]), float(r.desde[1]))
		var b := Vector2(float(r.hasta[0]), float(r.hasta[1]))
		var ancho := (float(q[3]) - float(q[1])) if en_x else (float(q[2]) - float(q[0]))
		var medio := (float(q[1]) + float(q[3])) * 0.5 if en_x else (float(q[0]) + float(q[2])) * 0.5
		var m := (a + b) * 0.5
		var ang := atan2(b.y - a.y, b.x - a.x)
		if not cuerpos.has("concrete"):
			var sb2 := StaticBody3D.new()
			sb2.name = "Piso_concrete"
			sb2.collision_layer = 16
			sb2.collision_mask = 0
			sb2.set_meta("surface", "concrete")
			sb2.set_meta("piso", true)
			add_child(sb2)
			cuerpos["concrete"] = sb2
		var bas := Basis(Vector3.BACK, ang) if en_x else Basis(Vector3.RIGHT, -ang)
		var pos := (Vector3(m.x, m.y, medio) if en_x else Vector3(medio, m.y, m.x)) + Vector3.DOWN * 0.08
		var tam_ := Vector3((b - a).length(), 0.1, ancho) if en_x else Vector3(ancho, 0.1, (b - a).length())
		_shape(cuerpos["concrete"], BoxShape3D.new(), Transform3D(bas, pos), tam_)

## El vidrio grande (vidrio_lab, vidrio_ext) no se hornea: una sola malla translúcida y sin luces.
func _build_glass() -> void:
	var pv := PackedVector3Array()
	var pc := PackedColorArray()
	var idx := PackedInt32Array()
	for p in d.partes:
		var m := str(p.m)
		if m != "vidrio_lab" and m != "vidrio_ext":
			continue
		var t: Array = p.t
		var c: Array = p.c
		var basis := Basis(Vector3.UP, -deg_to_rad(float(p.rot)))
		var o := Vector3(float(c[0]), float(p.y0) + float(t[1]) * 0.5, float(c[1]))
		var hs := Vector3(float(t[0]), float(t[1]), float(t[2])) * 0.5
		# dueño 18/12: por el vidrio no se ve el fondo (se veían NPC y el mapa «en rayos X»): vidrio espejado OPACO, más claro arriba
		var arriba := Color(0.46, 0.56, 0.62) if m == "vidrio_lab" else Color(0.40, 0.50, 0.58)
		var abajo := Color(0.17, 0.22, 0.27) if m == "vidrio_lab" else Color(0.14, 0.19, 0.24)
		var b := pv.size()
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					pv.append(o + basis * Vector3(hs.x * sx, hs.y * sy, hs.z * sz))
					pc.append(arriba if sy > 0.0 else abajo)
		for q in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			idx.append_array(PackedInt32Array([b + q[0], b + q[1], b + q[2], b + q[0], b + q[2], b + q[3]]))
	if pv.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_COLOR] = pc
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED            # opaco y con profundidad: tapa lo de atrás (y no es una capa transparente)
	mat.disable_fog = true
	vidrio_nodo = MeshInstance3D.new()
	vidrio_nodo.name = "Vidrio"
	vidrio_nodo.mesh = mesh
	vidrio_nodo.material_override = mat
	vidrio_nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vidrio_nodo.set_meta("no_tech", true)
	add_child(vidrio_nodo)

# ------------------------------------------------------------------------------------------------ zonas y grafo

func _load_zones() -> void:
	var path := DIR_Z + "indice.json"
	if not (FileAccess.file_exists(path) or ResourceLoader.exists(path)):
		return
	var idx = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (idx is Dictionary):
		return
	for id in idx:
		var z: Dictionary = idx[id]
		var rc: Array = z.rect
		var rr := Rect2(float(rc[0]), float(rc[1]), float(rc[2]) - float(rc[0]), float(rc[3]) - float(rc[1]))
		zonas[id] = {"rect": rr, "y": float(z.y), "nivel": str(z.nivel), "centro": rr.get_center(), "vecinos": [], "mi": null, "mat": null,
			"baja": null, "alta": false, "pedido": false, "t": 0.0, "amb": str(z.ambiente), "bytes": int(z.get("bytes", 0))}
	_armar_grafo()
	# mallados en paralelo (cada hilo lee y descomprime uno) y atlas en baja; las mallas se crean acá, en el hilo principal
	var ids: Array = zonas.keys()
	var tarea := WorkerThreadPool.add_group_task(func(i: int): _leer_malla(ids[i]), ids.size())
	for id in ids:
		zonas[id].baja = load(DIR_Z + pref + id + "_b.webp") as Texture2D
		await respiro()
	WorkerThreadPool.wait_for_group_task_completion(tarea)
	for id in ids:
		_crear_zona(id)
		await respiro()

## (hilo) mallado binario: gzip con dos Variant seguidos (vértices y UV), ver tools/laboratorio/preparar_horneado.py
func _leer_malla(id: String) -> void:
	var fa := FileAccess.open(DIR_Z + pref + id + ".bin", FileAccess.READ)
	if fa == null:
		return
	var raw := fa.get_buffer(fa.get_length()).decompress(int(zonas[id].bytes), FileAccess.COMPRESSION_GZIP)
	if raw.size() < 8:
		return
	var n := raw.decode_u32(4)
	var v = bytes_to_var(raw.slice(0, 8 + n * 12))
	var uv = bytes_to_var(raw.slice(8 + n * 12))
	_mutex.lock()
	_mallas[id] = [v, uv]
	_mutex.unlock()

func _crear_zona(id: String) -> void:
	var mm = _mallas.get(id)
	if mm == null or not (mm[0] is PackedVector3Array) or (mm[0] as PackedVector3Array).is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = mm[0]
	arr[Mesh.ARRAY_TEX_UV] = mm[1]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Zona_" + id
	mi.mesh = mesh
	var mat := _mat_proto.duplicate() as StandardMaterial3D
	mat.albedo_texture = zonas[id].baja
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_tech", true)
	mi.visible = false
	add_child(mi)
	zonas[id].mi = mi
	zonas[id].mat = mat
	_mallas.erase(id)

## Zonas vecinas: del mismo nivel que se tocan, las que comparte una puerta y las que une una escalera.
func _armar_grafo() -> void:
	var ids := zonas.keys()
	for a in ids:
		var za: Dictionary = zonas[a]
		for b in ids:
			if a >= b:
				continue
			var zb: Dictionary = zonas[b]
			if za.nivel == zb.nivel and (za.rect as Rect2).grow(0.4).intersects(zb.rect):
				_unir(a, b)
	for ac in d.accesos:
		var c: Array = ac.c
		var p := Vector2(float(c[0]), float(c[1]))
		var cerca: Array = []
		for id in ids:
			var z: Dictionary = zonas[id]
			if z.nivel == str(ac.nivel) and (z.rect as Rect2).grow(0.7).has_point(p):
				cerca.append(id)
		for i in cerca.size():
			for j in range(i + 1, cerca.size()):
				_unir(cerca[i], cerca[j])
	# cajas de escalera: los tramos que se tocan forman un hueco; las zonas que lo ocupan (de todos los niveles) quedan unidas
	var huecos: Array = []                               # [Rect2 unión, ...]
	for r in d.rampas:
		var q: Array = r.rect
		var rr := Rect2(float(q[0]), float(q[1]), float(q[2]) - float(q[0]), float(q[3]) - float(q[1]))
		var h := -1
		for i in huecos.size():
			if (huecos[i] as Rect2).grow(0.6).intersects(rr):
				huecos[i] = (huecos[i] as Rect2).merge(rr)
				h = i
				break
		if h < 0:
			huecos.append(rr)
	for hz in huecos:
		var en: Array = []
		for id in ids:
			if (zonas[id].rect as Rect2).intersects((hz as Rect2).grow(-0.1)):
				en.append(id)
		for i in en.size():
			for j in range(i + 1, en.size()):
				_unir(en[i], en[j])

func _unir(a: String, b: String) -> void:
	if not (zonas[a].vecinos as Array).has(b):
		zonas[a].vecinos.append(b)
	if not (zonas[b].vecinos as Array).has(a):
		zonas[b].vecinos.append(a)

## Zona en la que está el operador (su nivel por la altura de los pies).
func zona_de_punto(p: Vector3) -> String:
	var best := ""
	var bd := 1e9
	for id in zonas:
		var z: Dictionary = zonas[id]
		var dy := p.y - float(z.y)
		if dy < -0.9 or dy > ALTO_N - 0.3:
			continue
		var score := _dist_to_rect(Vector2(p.x, p.z), z.rect) + absf(dy) * 0.05
		if score < bd:
			bd = score
			best = id
	return best

## Saltos de grafo desde `desde` hasta cada zona (BFS con tope SALTOS).
func saltos_desde(desde: String, tope := SALTOS) -> Dictionary:
	var dist := {}
	if desde == "":
		return dist
	dist[desde] = 0
	var cola := [desde]
	var i := 0
	while i < cola.size():
		var a: String = cola[i]
		i += 1
		if int(dist[a]) >= tope:
			continue
		for b in zonas[a].vecinos:
			if not dist.has(b):
				dist[b] = int(dist[a]) + 1
				cola.append(b)
	return dist

## Prioridad de una zona (menor = más urgente) o −1 si no corresponde cargarla / mantenerla.
## `fwd` y `fov` son los de la cámara (fwd = ZERO → sólo cercanía); `soltando` aplica la histéresis.
func prioridad(id: String, foco: Vector3, saltos: Dictionary, soltando: bool, fwd: Vector3, fov: float) -> float:
	var z: Dictionary = zonas[id]
	var dh := _dist_to_rect(Vector2(foco.x, foco.z), z.rect)
	var mismo := foco.y >= float(z.y) - 0.9 and foco.y < float(z.y) + ALTO_N - 0.3
	var extra := KEEP_EXTRA if soltando else 0.0
	if mismo and dh <= radius + extra:
		return dh
	if not mismo and dh <= OTRO_NIVEL + extra * 0.5 and saltos.has(id):
		return dh + 4.0
	if fwd == Vector3.ZERO or not saltos.has(id) or dh > VER_MAX + extra:
		return -1.0
	var f2 := Vector2(fwd.x, fwd.z)
	if f2.length() < 0.3:
		return -1.0                                  # cámara cenital: sólo cercanía
	var medio := fov * 0.5 + (CONO_SUELTA if soltando else CONO_EXTRA)
	var r: Rect2 = z.rect
	var rad := maxf(r.size.x, r.size.y) * 0.5
	var a := Vector2(r.get_center().x - foco.x, r.get_center().y - foco.z)
	var l := a.length()
	if l <= rad + 1.0:
		return dh
	var ang := rad_to_deg(acos(clampf(a.normalized().dot(f2.normalized()), -1.0, 1.0)))
	var ancho := rad_to_deg(asin(clampf(rad / l, 0.0, 1.0)))       # una zona grande ocupa más ángulo
	if ang - ancho <= medio:
		return dh + 2.0 * float(saltos[id])
	return -1.0

# ------------------------------------------------------------------------------------------------ carga

func set_focus(p: Vector3) -> void:
	_focus = p

func loaded_count() -> int:
	return cargadas

func _process(dt: float) -> void:
	if not has_bake:
		return
	_ver_celda()
	_t += dt
	_un_pedido_listo()
	if _t < 0.1 and not _first:
		return
	_t = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam:
		_cam_fwd = -cam.global_transform.basis.z
		_cam_fov = cam.fov
	_actualizar(_first)
	_first = false

func _actualizar(sync: bool) -> void:
	zona_actual = zona_de_punto(_focus)
	var dib := saltos_desde(zona_actual, SALTOS_DIBUJO)
	var saltos := {}
	for id in dib:
		if int(dib[id]) <= SALTOS:
			saltos[id] = dib[id]
	var ahora := Time.get_ticks_msec() * 0.001
	var quiere: Array = []
	dibujadas = 0
	for id in zonas:
		var z: Dictionary = zonas[id]
		var cerca := _dist_to_rect(Vector2(_focus.x, _focus.z), z.rect) <= 6.0 and absf(_focus.y - float(z.y)) < ALTO_N + 0.5
		var a_mano: bool = dib.has(id) or cerca or zona_actual == ""          # sin lista de lo que se ve: por cantidad de puertas
		if z.mi != null:
			if ver == null or not por_vista:
				(z.mi as MeshInstance3D).visible = a_mano
			if z.mi.visible:
				dibujadas += 1
		var pr := prioridad(id, _focus, saltos, z.alta or z.pedido, _cam_fwd, _cam_fov)
		if todo_alta:
			if not z.alta:                       # todo se carga; primero lo que se ve, después por distancia
				quiere.append([pr if pr >= 0.0 else 1000.0 + _dist_to_rect(Vector2(_focus.x, _focus.z), z.rect), id])
			continue
		if pr >= 0.0:
			quiere.append([pr, id])
		elif z.alta and ahora - float(z.t) > VIDA_MIN:
			_soltar(id)
	quiere.sort()
	var n := 0
	for q in quiere:
		var id: String = q[1]
		var z: Dictionary = zonas[id]
		n += 1
		if todo_alta:
			if not z.pedido and ((sync and n <= ARRANQUE_ALTA) or (not sync and _pend_n < MAX_PEND)):
				_pedir(id)
			continue
		if n > max_alta:
			if z.alta and ahora - float(z.t) > VIDA_MIN:
				_soltar(id)
			continue
		if not z.alta and not z.pedido and (sync or _pend_n < MAX_PEND):
			_pedir(id)
	if sync:
		for id in zonas:
			if zonas[id].pedido:
				_terminar(id, true)

func _pedir(id: String) -> void:
	var path := DIR_Z + pref + id + ".webp"
	if not ResourceLoader.exists(path):
		return
	ResourceLoader.load_threaded_request(path)
	zonas[id].pedido = true
	_pend_n += 1

## Un solo atlas en alta por cuadro: el cambio de textura no traba (antes se armaban mallas desde JSON en el hilo principal).
func _un_pedido_listo() -> void:
	for id in zonas:
		if zonas[id].pedido and _terminar(id, false):
			return

func _terminar(id: String, wait: bool) -> bool:
	var path := DIR_Z + pref + id + ".webp"
	if not wait:
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			zonas[id].pedido = false
			_pend_n = maxi(_pend_n - 1, 0)
			return false
		if st != ResourceLoader.THREAD_LOAD_LOADED:
			return false
	var tex := ResourceLoader.load_threaded_get(path) as Texture2D
	zonas[id].pedido = false
	_pend_n = maxi(_pend_n - 1, 0)
	if tex == null or zonas[id].mat == null:
		return false
	(zonas[id].mat as StandardMaterial3D).albedo_texture = tex
	zonas[id].alta = true
	zonas[id].t = Time.get_ticks_msec() * 0.001
	cargadas += 1
	return true

func _soltar(id: String) -> void:
	var z: Dictionary = zonas[id]
	if z.alta:
		(z.mat as StandardMaterial3D).albedo_texture = z.baja
		z.alta = false
		cargadas -= 1

## Mira nocturna (1) o térmica (2): el mapa entero cambia de color (los cuerpos, en luz_viva.gd).
func mirar_con(v: int, lente := false) -> void:
	if lente:                                                        # adentro de la lente el color lo pone lente_1p.gdshader
		v = 0
	for id in zonas:
		if zonas[id].get("mat") is StandardMaterial3D:
			(zonas[id].mat as StandardMaterial3D).albedo_color = [Color.WHITE, Color(0.24, 1.35, 0.40), Color(0.20, 0.23, 0.31)][v]
