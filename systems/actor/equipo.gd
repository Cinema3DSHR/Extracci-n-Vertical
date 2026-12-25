extends RefCounted
## MOCHILA Y CASCO PUESTOS (0.99): modelos propios de assets/equipo (tools/equipo/equipo.py) con la tela de camuflaje elegida (data/camuflajes.json).
## Se cuelgan del hueso del pecho y de la cabeza, midiendo la pose de descanso de cada operador: no importa hacia dónde mire su esqueleto. El fusil guardado va al
## costado de la mochila (c90_moves.stowed_xf lee la meta «mochila_w»). La tela elegida y las compradas se guardan en Profile.selected. Sin class_name.

const SH := preload("res://systems/render/tela.gdshader")
const P := "mixamorig_"
const ANCHO := {"pack_1": 0.15, "pack_2": 0.17, "pack_3": 0.225, "pack_4": 0.24}      ## medio ancho, con los bolsillos de los costados
const FONDO := {"pack_1": 0.12, "pack_2": 0.14, "pack_3": 0.12, "pack_4": 0.12}       ## a qué distancia de la espalda va el fusil colgado
const ESPALDA := 0.205                                                                ## de la columna al plano donde apoya la mochila (medido en los seis)
const ALTO := 1.22                                                                    ## altura del centro de la mochila, parado
static var _telas := {}
static var _mat := {}
static var _icono := {}

static func hay() -> bool:
	return ResourceLoader.exists("res://assets/equipo/pack_1.glb")

# ------------------------------------------------------------------------------------------------ telas

static func telas() -> Dictionary:
	if _telas.is_empty():
		_telas = JSON.parse_string(FileAccess.get_file_as_string("res://data/camuflajes.json"))
	return _telas

static func tela() -> String:
	var t := str(Profile.selected.get("tela", "coyote"))
	return t if telas().telas.has(t) else "coyote"

static func tiene_tela(t: String) -> bool:
	return int(telas().telas[t].precio) == 0 or Profile.selected.has("tela_" + t)

## Elige una tela; si no es tuya, la compra. Devuelve false si no alcanza.
static func elegir_tela(t: String) -> bool:
	if not tiene_tela(t):
		var pr := int(telas().telas[t].precio)
		if Profile.credits < pr:
			return false
		Profile.credits -= pr
		Profile.selected["tela_" + t] = "1"
	Profile.selected["tela"] = t
	Profile.save()
	Profile.changed.emit()
	return true

static func material(id: String, t: String) -> ShaderMaterial:
	var k := id + ":" + t
	if not _mat.has(k):
		var m := ShaderMaterial.new()
		m.shader = SH
		m.set_shader_parameter("tex_d", load("res://assets/equipo/%s_d.webp" % id))
		m.set_shader_parameter("tex_n", load("res://assets/equipo/%s_n.webp" % id))
		m.set_shader_parameter("camo", load("res://assets/equipo/camo_%s.webp" % t))
		_mat[k] = m
	return _mat[k]

## La pieza suelta (para la espalda, el piso o la pantalla de equipo).
static func pieza(id: String, t: String) -> MeshInstance3D:
	var r := "res://assets/equipo/%s.glb" % id
	if not ResourceLoader.exists(r):
		return null
	var e := (load(r) as PackedScene).instantiate()
	var mi: MeshInstance3D = e if e is MeshInstance3D else e.find_children("*", "MeshInstance3D", true, false)[0]
	var o := MeshInstance3D.new()
	o.mesh = mi.mesh
	e.free()
	o.name = id
	o.material_override = material(id, t)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.set_meta("no_tech", true)
	return o

# ------------------------------------------------------------------------------------------------ objetos que se llevan en la mano o quedan en el piso

const SH_OBJ := preload("res://systems/render/objeto.gdshader")
const SH_OBJ_1P := preload("res://systems/render/objeto_1p.gdshader")
static var _obj := {}

## Granadas, botiquines, jeringas…: modelos de tools/objetos/objetos.py (o_<id>). `primera` = para las manos de la 1.ª persona. null = no tiene modelo.
static func objeto(id: String, primera := false) -> MeshInstance3D:
	if not _obj.has(id):
		var r := "res://assets/equipo/o_%s.glb" % id
		if not ResourceLoader.exists(r):
			return null
		var e := (load(r) as PackedScene).instantiate()
		var mi: MeshInstance3D = e if e is MeshInstance3D else e.find_children("*", "MeshInstance3D", true, false)[0]
		var ms := []
		for sh in [SH_OBJ, SH_OBJ_1P]:
			var m := ShaderMaterial.new()
			m.shader = sh
			for q in ["c", "n"]:
				m.set_shader_parameter("tex_" + q, load("res://assets/equipo/o_%s_%s.webp" % [id, q]))
			ms.append(m)
		_obj[id] = [mi.mesh, ms]
		e.free()
	var o := MeshInstance3D.new()
	o.mesh = _obj[id][0]
	o.name = id
	o.material_override = _obj[id][1][1 if primera else 0]
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.set_meta("no_tech", true)
	return o

## En el puño derecho de `a`: el objeto parado (su alto a lo largo del pulgar), apoyado contra la palma.
static func en_mano(a, id: String) -> BoneAttachment3D:
	var sk: Skeleton3D = a.skel
	var n := objeto(id)
	var h := sk.find_bone(P + "RightHand")
	if n == null or h < 0:
		return null
	var at := BoneAttachment3D.new()
	at.name = "En_mano"
	at.bone_name = sk.get_bone_name(h)
	at.set_meta("que", id)
	sk.add_child(at)
	at.add_child(n)
	var inv := sk.get_bone_global_rest(h).affine_inverse()
	var de := func(b: String) -> Vector3: return inv * sk.get_bone_global_rest(sk.find_bone(P + b)).origin
	var esc := sk.transform.basis.get_scale().x
	var medio: Vector3 = de.call("RightHandMiddle1")
	var dedos := medio.normalized()
	var lado: Vector3 = de.call("RightHandIndex1") - de.call("RightHandPinky1")
	lado = (lado - dedos * lado.dot(dedos)).normalized()          # hacia el índice
	var palma := lado.cross(dedos).normalized()
	var c := n.mesh.get_aabb()
	var grueso := clampf(minf(c.size.x, c.size.z) * 0.5, 0.012, 0.05)
	var b := Basis(lado.cross(palma), lado, palma)
	n.transform = Transform3D(b.scaled(Vector3.ONE / esc), medio * 0.95 + (palma * (grueso + 0.012) + dedos * 0.012) / esc - b * c.get_center() / esc)
	return at

# ------------------------------------------------------------------------------------------------ puesto

## Viste a `a` con lo que diga `w` {pack: id o "", helmet: id o ""}. Se puede llamar las veces que haga falta: sólo cambia lo que cambió.
static func vestir(a, w: Dictionary, t := "") -> void:
	if a.skel == null or not hay():
		return
	if t == "":
		t = tela()
	for k in ["pack", "helmet"]:
		if not w.has(k):
			continue
		var id := str(w[k])
		var nodo: BoneAttachment3D = a.skel.get_node_or_null("Equipo_" + k)
		if nodo and (id == "" or str(nodo.get_meta("que")) != id + t):
			nodo.free()
			nodo = null
		if id != "" and nodo == null:
			_colgar(a, k, id, t)
	if w.has("helmet") and str(w.helmet) != "" and a.skel.has_node("Equipo_helmet"):
		_bajo_casco(a, str(w.helmet))
	if w.has("pack"):
		if str(w.pack) == "" or not a.skel.has_node("Equipo_pack"):
			a.remove_meta("mochila_w") if a.has_meta("mochila_w") else null
		else:
			a.set_meta("mochila_w", Vector2(ANCHO.get(str(w.pack), 0.17), FONDO.get(str(w.pack), 0.12)))

static func de_perfil() -> Dictionary:
	var o := {"pack": "", "helmet": ""}
	for k in o:
		var p = Profile.worn.get(k)
		if p is Dictionary:
			o[k] = str(p.id)
	return o

static func _colgar(a, k: String, id: String, t: String) -> void:
	var sk: Skeleton3D = a.skel
	var hueso := sk.find_bone(P + ("Spine2" if k == "pack" else "Head"))
	var n := pieza(id, t)
	if hueso < 0 or n == null:
		return
	var at := BoneAttachment3D.new()
	at.name = "Equipo_" + k
	at.bone_name = sk.get_bone_name(hueso)
	at.set_meta("que", id + t)
	sk.add_child(at)
	at.add_child(n)
	# ejes del cuerpo en la pose de descanso, medidos en metros
	var x := sk.transform
	var de := func(h: String) -> Vector3: return x * sk.get_bone_global_rest(sk.find_bone(P + h)).origin
	var up := Vector3.UP
	var lat: Vector3 = de.call("LeftArm") - de.call("RightArm")
	lat = (lat - up * lat.dot(up)).normalized()                    # hacia su izquierda
	var fr := lat.cross(up).normalized()                           # hacia adelante
	var b := Basis(lat, up, fr)                                    # el modelo mira a +Z y tiene su izquierda en +X
	var o: Vector3
	if k == "pack":
		var hips: Vector3 = de.call("Hips")
		o = Vector3(hips.x, 0, hips.z) - fr * _espalda(sk, hips, fr, lat) + up * ALTO
	else:
		o = de.call("Head")
	var rest := x * sk.get_bone_global_rest(hueso)
	n.transform = rest.affine_inverse() * Transform3D(b, o)

## De la cadera a la espalda (chaleco incluido), medido en la malla de cada operador en reposo.
static var _espaldas := {}
static func _espalda(sk: Skeleton3D, hips: Vector3, fr: Vector3, lat: Vector3) -> float:
	var h := sk.find_bone(P + "Spine2")
	for m: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null or not m.mesh is ArrayMesh or m.mesh.surface_get_array_len(0) < 1500:
			continue
		var k := m.mesh.get_rid().get_id()
		if not _espaldas.has(k):
			var bi := -1
			for i in m.skin.get_bind_count():
				if m.skin.get_bind_bone(i) == h or str(m.skin.get_bind_name(i)) == P + "Spine2":
					bi = i
			if bi < 0:
				continue
			var x := sk.transform * sk.get_bone_global_rest(h) * m.skin.get_bind_pose(bi)
			var fondo := PackedFloat32Array()
			for s in m.mesh.get_surface_count():
				for v in (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var q: Vector3 = x * v
					if q.y > 1.02 and q.y < 1.42 and absf((q - hips).dot(lat)) < 0.12:
						var d := -(q - hips).dot(fr)
						if d > 0.05:
							fondo.append(d)
			fondo.sort()
			_espaldas[k] = clampf(fondo[int(fondo.size() * 0.93)] - 0.004, 0.12, 0.24) if fondo.size() > 30 else ESPALDA - 0.02
		return _espaldas[k]
	return ESPALDA - 0.02

## Dónde va un arma larga sujeta a la mochila (mundo): parada al costado, cañón arriba y cargador hacia atrás. lado 1 = derecha.
static func al_costado(a, w: Firearm, lado: float) -> Transform3D:
	var at: BoneAttachment3D = a.skel.get_node("Equipo_pack")
	var t: Transform3D = a.skel.global_transform * a.skel.get_bone_global_pose(a.skel.find_bone(at.bone_name)) * (at.get_child(0) as Node3D).transform
	t.basis = t.basis.orthonormalized()
	var mo: Vector2 = a.get_meta("mochila_w")
	var b := Basis.looking_at(Vector3(-0.06 * lado, 1.0, -0.06).normalized(), Vector3.BACK)          # local: +X = su izquierda, +Z = adelante
	return t * Transform3D(b, Vector3(-(mo.x + 0.03) * lado, 0.0, -mo.y) - b * ((w.muzzle + w.butt) * 0.5))

# ------------------------------------------------------------------------------------------------ lo que queda debajo del casco

const CX := 0.134                       ## la cúpula de tools/equipo/equipo.py (medio ancho, medio largo, alto y centro respecto del hueso de la cabeza)
const CZ := 0.158
const CY := 0.158
static var _cabezas := {}

static func _rampa(a: float, b: float, x: float) -> float:
	x = clampf((x - a) / (b - a), 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

## Los operadores traen su casco (o sombrero) esculpido: lo que sobresale de la cúpula nueva se mete hacia adentro. Una copia de la malla por operador y tipo de casco.
static func _bajo_casco(a, id: String) -> void:
	var sk: Skeleton3D = a.skel
	var alto := id == "helmet_3"                                   # corte alto: no tapa las orejas
	for m: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null or m.mesh == null or m.has_meta("con_casco"):
			continue
		var k := "%d:%s" % [m.mesh.get_rid().get_id(), alto]
		if not _cabezas.has(k):
			_cabezas[k] = _achicar(sk, m, alto)
		var mats := []
		for i in m.mesh.get_surface_count():
			mats.append(m.get_surface_override_material(i))
		m.mesh = _cabezas[k]
		for i in mats.size():
			m.set_surface_override_material(i, mats[i])
		m.set_meta("con_casco", true)

static func _achicar(sk: Skeleton3D, m: MeshInstance3D, alto: bool) -> Mesh:
	var h := sk.find_bone(P + "Head")
	var bi := -1
	for i in m.skin.get_bind_count():
		if m.skin.get_bind_bone(i) == h or str(m.skin.get_bind_name(i)) == P + "Head":
			bi = i
	if bi < 0 or not m.mesh is ArrayMesh:
		return m.mesh
	var de := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(P + n)).origin
	var up := Vector3.UP
	var lat: Vector3 = de.call("LeftArm") - de.call("RightArm")
	lat = (lat - up * lat.dot(up)).normalized()
	var marco := Transform3D(Basis(lat, up, lat.cross(up).normalized()), de.call("Head"))
	var a_casco: Transform3D = marco.affine_inverse() * sk.get_bone_global_rest(h) * m.skin.get_bind_pose(bi)     # de la malla al marco del casco
	var vuelve := a_casco.affine_inverse()
	var c := Vector3(0, 0.066, 0.026)
	var o := ArrayMesh.new()
	for s in m.mesh.get_surface_count():
		var ar := m.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		for i in vs.size():
			var p := a_casco * vs[i] - c
			if p.y < -0.085 or absf(p.x) > 0.25 or absf(p.z) > 0.3:
				continue
			var l := p.length()
			var az := rad_to_deg(acos(clampf(p.z / maxf(Vector2(p.x, p.z).length(), 1e-5), -1.0, 1.0)))         # 0 = frente, 180 = nuca
			var el := rad_to_deg(asin(clampf(p.y / l, -1.0, 1.0)))
			var borde := (-7.0 + 13.0 * _rampa(45, 72, az) - 27.0 * _rampa(112, 146, az)) if alto else (-9.0 - 13.0 * _rampa(48, 78, az) - 4.0 * _rampa(110, 160, az))
			if el < borde - 1.0:
				continue
			var kk := pow(absf(p.x / CX), 2.25) + pow(absf(p.z / CY), 2.25) + pow(maxf(p.y, 0.0) / CZ, 2.35) + pow(maxf(-p.y, 0.0) / (CZ * 1.1), 2.25)
			var f := pow(kk, 1.0 / 2.25)                            # 1 = justo en la cúpula
			if f > 0.93:
				vs[i] = vuelve * (p / f * 0.93 + c)
		ar[Mesh.ARRAY_VERTEX] = vs
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, m.mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		o.surface_set_material(s, m.mesh.surface_get_material(s))
	o.custom_aabb = m.mesh.get_aabb()
	return o

# ------------------------------------------------------------------------------------------------ íconos

## Foto de la pieza (assets/equipo/ic_<id>.webp, tools/equipo/iconos.gd); si no hay, el ícono de siempre.
static func icono(id: String) -> Texture2D:
	if not _icono.has(id):
		var r := "res://assets/equipo/ic_%s.webp" % id
		_icono[id] = load(r) if ResourceLoader.exists(r) else Gear.icon(id)
	return _icono[id]
