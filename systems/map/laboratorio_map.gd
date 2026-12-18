extends "res://systems/map/c90_map.gd"
## MAPA LAB-02 (laboratorio de 2 torres, 3 niveles: S −4,6 · PB 0 · P1 +4,6). Misma técnica que C90/Hacienda: Blender (Cinema3DSHR/prerender/laboratorio)
## hornea CADA AMBIENTE (o un tercio de uno grande) en una ZONA con su atlas (assets/laboratorio/horneado/lab_zNN[_k].webp + .json.gz con el
## mallado en coordenadas de Godot; indice.json trae los encabezados). Godot sólo dibuja esas zonas, el vidrio grande, las colisiones y lo vivo:
## nada de luces ni sombras del motor.
##
## CARGA DE ZONAS (se juega en 1.ª y 3.ª persona, así que no alcanza con un círculo):
##  1. CERCANÍA: zonas del MISMO nivel a `radius` m (en horizontal); de otro nivel sólo las pegadas (cajas de escalera, vidrio del puente).
##  2. CAMPO VISUAL: zonas dentro del cono de la cámara (fov + margen) hasta VER_MAX m, pero sólo si se llega a ellas pasando por a lo sumo
##     SALTOS puertas/escaleras desde la zona del operador (grafo de zonas unidas por `accesos` y escaleras): lo que queda detrás de una pared
##     gruesa no se carga aunque caiga en el cono.
##  3. Histéresis: se sueltan a radius + KEEP_EXTRA / con el cono ensanchado, y no antes de VIDA_MIN s de cargadas (sin parpadeo al girar).
##  4. Tope de memoria: MAX_ZONAS cargadas a la vez (se sueltan primero las menos urgentes).
## Sin class_name (paquete de código).

const DIR_Z := "res://assets/laboratorio/horneado/"
const ALTO_N := 4.6
const VER_MAX := 34.0
const SALTOS := 3
const CONO_EXTRA := 14.0        ## grados que se suman al medio campo visual (cargar antes de que entre en pantalla)
const CONO_SUELTA := 30.0       ## grados extra para SOLTAR (histéresis)
const VIDA_MIN := 2.0
const MAX_ZONAS := 18
const MAX_PEND := 2             ## pedidos al hilo de carga a la vez
const OTRO_NIVEL := 7.0         ## de otro nivel sólo se cargan zonas a esta distancia horizontal o menos

var zonas: Dictionary = {}      ## id → {rect, y, nivel, centro, vecinos, nodo, pedido, t, amb}
var zona_actual := ""
var cargadas := 0
var vidrio_nodo: MeshInstance3D
var _niveles: Dictionary = {}
var _cam_fwd := Vector3.ZERO
var _cam_fov := 70.0
var _pend_n := 0

func _init() -> void:
	data_path = "res://data/maps/laboratorio.json"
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
	_build_border()
	_build_glass()
	_load_zones()
	baked = not zonas.is_empty()
	has_bake = baked
	_mat_proto = _material()
	_mat_proto.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	_mat_proto.render_priority = 0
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
	for p in d.partes:
		if not bool(p.solid):
			continue
		var tag := str(p.get("tag", ""))
		if tag == "losa" or tag == "descanso" or tag == "techo_losa":
			continue
		var t: Array = p.t
		var h := float(t[1])
		var c: Array = p.c
		var basis := Basis(Vector3.UP, -deg_to_rad(float(p.rot)))
		var origin := Vector3(float(c[0]), float(p.y0) + h * 0.5, float(c[1]))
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
		var col := Color(0.55, 0.72, 0.8, 0.16) if m == "vidrio_lab" else Color(0.35, 0.5, 0.6, 0.22)
		var b := pv.size()
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					pv.append(o + basis * Vector3(hs.x * sx, hs.y * sy, hs.z * sz))
					pc.append(col)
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
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 10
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
		zonas[id] = {"rect": rr, "y": float(z.y), "nivel": str(z.nivel), "centro": rr.get_center(), "vecinos": [], "nodo": null, "pedido": false, "t": 0.0, "amb": str(z.ambiente)}
	_armar_grafo()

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
func saltos_desde(desde: String) -> Dictionary:
	var dist := {}
	if desde == "":
		return dist
	dist[desde] = 0
	var cola := [desde]
	var i := 0
	while i < cola.size():
		var a: String = cola[i]
		i += 1
		if int(dist[a]) >= SALTOS:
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
	_t += dt
	for id in zonas:
		if zonas[id].pedido:
			_terminar(id, false)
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
	var saltos := saltos_desde(zona_actual)
	var ahora := Time.get_ticks_msec() * 0.001
	var quiere: Array = []
	for id in zonas:
		var z: Dictionary = zonas[id]
		var pr := prioridad(id, _focus, saltos, z.nodo != null or z.pedido, _cam_fwd, _cam_fov)
		if pr >= 0.0:
			quiere.append([pr, id])
		elif z.nodo != null and ahora - float(z.t) > VIDA_MIN:
			_soltar(id)
	quiere.sort()
	var n := 0
	for q in quiere:
		var id: String = q[1]
		var z: Dictionary = zonas[id]
		n += 1
		if n > MAX_ZONAS:
			if z.nodo != null and ahora - float(z.t) > VIDA_MIN:
				_soltar(id)
			continue
		if z.nodo == null and not z.pedido and (sync or _pend_n < MAX_PEND):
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

func _terminar(id: String, wait: bool) -> void:
	var path := DIR_Z + pref + id + ".webp"
	if not wait:
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_FAILED:
			zonas[id].pedido = false
			_pend_n = maxi(_pend_n - 1, 0)
			return
		if st != ResourceLoader.THREAD_LOAD_LOADED:
			return
	var tex := ResourceLoader.load_threaded_get(path) as Texture2D
	zonas[id].pedido = false
	_pend_n = maxi(_pend_n - 1, 0)
	if tex == null:
		return
	zonas[id].nodo = _build_zone(id, tex)
	zonas[id].t = Time.get_ticks_msec() * 0.001
	cargadas += 1

func _soltar(id: String) -> void:
	var z: Dictionary = zonas[id]
	if z.nodo != null:
		(z.nodo as Node).queue_free()
		z.nodo = null
		cargadas -= 1

## Zona horneada: una malla con su UV de atlas y su textura, sin luz (toda la luz ya está pintada).
func _build_zone(id: String, tex: Texture2D) -> Node3D:
	var root := Node3D.new()
	root.name = "Zona_" + id
	var j = null
	var fa := FileAccess.open(DIR_Z + pref + id + ".json.gz", FileAccess.READ)       # gzip estándar (no el formato comprimido propio de Godot)
	if fa:
		j = JSON.parse_string(fa.get_buffer(fa.get_length()).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	var m: Dictionary = j.get("malla", {}) if j is Dictionary else {}
	var vf: Array = m.get("v", [])
	if vf.is_empty():
		add_child(root)
		return root
	var n: int = vf.size() / 3
	var pv := PackedVector3Array()
	var pu := PackedVector2Array()
	pv.resize(n)
	pu.resize(n)
	var uf: Array = m.uv
	for i in n:
		pv[i] = Vector3(vf[i * 3], vf[i * 3 + 1], vf[i * 3 + 2])
		pu[i] = Vector2(uf[i * 2], uf[i * 2 + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_TEX_UV] = pu
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := _mat_proto.duplicate() as StandardMaterial3D
	mat.albedo_texture = tex
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_tech", true)
	root.add_child(mi)
	add_child(root)
	return root
