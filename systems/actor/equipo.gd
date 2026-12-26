extends RefCounted
## EQUIPO PUESTO: un solo personaje, Oliver, vestido por piezas (dueño 26/12/2026). Qué pieza es cada una y su modelo: data/gear.json; cómo se juntan en un solo dibujo:
## systems/actor/ropa.gd; de dónde salen los modelos: tools/oliver. Cada pieza lleva su color ({id, dur, col}); la que no tiene, el que elegiste para tu equipo. El uniforme va aparte.
## Chaleco, cinturón y bolsa de entrada están siempre: sin nada comprado se ve con eso y nunca pelado. Lo elegido y las telas compradas se guardan en Profile.selected. Sin class_name.

const DET := preload("res://systems/render/detalle.gd")
const ROPA := preload("res://systems/actor/ropa.gd")
const P := "mixamorig_"
const FIJAS := {"vest": "vest_1", "belt": "belt_1", "bolsa": "bolsa_1"}
## Todos los lugares, en el orden en que se los muestra, y de qué parte toma el color cada uno (los de la cabeza que no están son negros y no cambian).
const LUGARES := ["helmet", "cara", "ojos", "oidos", "noche", "vest", "belt", "bolsa", "ingle", "pack"]
const COLOR_DE := {"vest": "chaleco", "belt": "cinturon", "helmet": "cabeza", "bolsa": "bolsa", "ingle": "ingle", "cara": "cara", "pack": "mochila"}
static var _icono := {}
static var _telas := {}
static var oye := false                 ## el jugador lleva auriculares: los pasos de los demás se oyen más fuerte (c90_actor.sonar_paso)

static func hay() -> bool:
	return ROPA.hay()

# ------------------------------------------------------------------------------------------------ telas

static func telas() -> Dictionary:
	if _telas.is_empty():
		_telas = JSON.parse_string(FileAccess.get_file_as_string("res://data/camuflajes.json"))
	return _telas

static func tela() -> String:
	var t := str(Profile.selected.get("tela", "coyote"))
	return t if telas().telas.has(t) else "coyote"

## El color de lo que aparece en la torre: casi siempre liso o de los comunes; las telas caras, de vez en cuando.
static func color_al_azar(rng: RandomNumberGenerator) -> String:
	var t := 0.0
	for k in telas().orden:
		t += 1.0 / (1.0 + int(telas().telas[k].precio) / 500.0)
	var x := rng.randf() * t
	for k in telas().orden:
		x -= 1.0 / (1.0 + int(telas().telas[k].precio) / 500.0)
		if x <= 0.0:
			return str(k)
	return "negro"

static func tiene_tela(t: String) -> bool:
	return int(telas().telas[t].precio) == 0 or Profile.selected.has("tela_" + t)

## Tela del uniforme ("" = el original del operador). Las telas compradas sirven para todo: traje, chaleco, casco, mochila y cinturón.
static func traje() -> String:
	var t := str(Profile.selected.get("traje", ""))
	return t if telas().telas.has(t) else ""

## Elige una tela para `que` («tela» = equipo · «traje» = uniforme); si no es tuya, la compra. Devuelve false si no alcanza.
## `que` también puede ser una pieza puesta («vest», «pack»…): cada una lleva su color. Elegir la de todo el equipo se lo cambia a todas.
static func elegir_tela(t: String, que := "tela") -> bool:
	if t == "":
		Profile.selected[que] = ""
		Profile.save()
		Profile.changed.emit()
		return true
	if not tiene_tela(t):
		var pr := int(telas().telas[t].precio)
		if Profile.credits < pr:
			return false
		Profile.credits -= pr
		Profile.selected["tela_" + t] = "1"
	if COLOR_DE.has(que):
		if Profile.worn.get(que) is Dictionary:
			Profile.worn[que]["col"] = t
	else:
		Profile.selected[que] = t
		if que == "tela":
			for k in Profile.worn:
				if Profile.worn[k] is Dictionary:
					Profile.worn[k].erase("col")
	Profile.save()
	Profile.changed.emit()
	return true
static func color_de(que: String) -> String:
	if que == "traje":
		return traje()
	if COLOR_DE.has(que) and Profile.worn.get(que) is Dictionary and str(Profile.worn[que].get("col", "")) != "":
		return str(Profile.worn[que].col)
	return tela()

## Cuánto se nota alguien por la tela del traje (1 = lo normal; 0,8 = tardan un 20 % más en distinguirlo): las oscuras a oscuras, las de edificio con luz. Moviéndose ayuda menos.
static func disimula(a, claridad: float) -> float:
	var t := str(a.get_meta("camo", ""))
	var d: Dictionary = telas().telas.get(t, {})
	var go := 1.0                                                 # los sombreros de ala rompen la forma de la cabeza: quieto cuesta más distinguirlo
	if lleva(a, "helmet") and a.velocity.length_squared() < 1.0:
		go = {"gorro_2": 0.94, "gorro_3": 0.91}.get(str(a.get_meta("puesto").helmet.id), 1.0)
	if not d.has("donde") or (str(d.donde) == "oscuro") != (claridad < 0.5):
		return go
	return go * (1.0 - float(d.ayuda) * (1.0 if a.velocity.length_squared() < 1.0 else 0.4))

static var _mat := {}
static func material(t: String) -> ShaderMaterial:
	if not _mat.has(t):
		var m := ROPA.material()
		var c := {}
		for k in ROPA.LAMINAS:
			c[k] = t
		ROPA.pintar(m, c, "")
		_mat[t] = m
	return _mat[t]

## La pieza suelta (data/gear.json: «vest_3»…), en el color `t`: para el piso, las manos o la foto. Mira a +Z, con el centro en el origen.
static func pieza(id: String, t: String) -> MeshInstance3D:
	var n := str(Gear.def(id).get("malla", id))
	var m := ROPA.suelta(con_modelo("au_vincha" if n == "au" else n))
	if m == null:
		return null
	var o := MeshInstance3D.new()
	o.mesh = m
	o.name = id
	o.material_override = material(t)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.set_meta("no_tech", true)
	return o
static func con_modelo(n: String) -> String:
	return n if ResourceLoader.exists(ROPA.D + n + ".res") else ("mo_sanitaria" if n.begins_with("mo_") else n)

# ------------------------------------------------------------------------------------------------ objetos que se llevan en la mano o quedan en el piso

const SH_OBJ := preload("res://systems/render/objeto.gdshader")
const SH_OBJ_1P := preload("res://systems/render/objeto_1p.gdshader")
static var _obj := {}

## Granadas, botiquines, jeringas…: modelos de tools/objetos/objetos.py (o_<id>). `primera` = para las manos de la 1.ª persona. null = no tiene modelo.
static func objeto(id: String, primera := false) -> MeshInstance3D:
	if not _obj.has(id):
		var dir := "res://assets/equipo/" if ResourceLoader.exists("res://assets/equipo/o_%s.glb" % id) else "res://assets/piezas/"      # la segunda tanda de miras viaja aparte
		var r := dir + "o_%s.glb" % id
		if not ResourceLoader.exists(r):
			return null
		var e := (load(r) as PackedScene).instantiate()
		var mi: MeshInstance3D = e if e is MeshInstance3D else e.find_children("*", "MeshInstance3D", true, false)[0]
		var ms := []
		for sh in [SH_OBJ, SH_OBJ_1P]:
			var m := ShaderMaterial.new()
			m.shader = sh
			for q in ["c", "n"]:
				m.set_shader_parameter("tex_" + q, load(dir + "o_%s_%s.webp" % [id, q]))
			ms.append(m)
		_obj[id] = [DET.con(mi.mesh, "o_%s/%s" % [id, mi.name]), ms]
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

## Lo que se vende de un lugar.
static func en_venta(k: String) -> Array:
	return Gear.data().keys().filter(func(i): return not str(i).begins_with("_") and str(Gear.def(str(i)).kind) == k and int(Gear.def(str(i)).get("price", 0)) > 0)

static func es_fija(id: String) -> bool:
	return bool(Gear.def(id).get("fijo", false))

## De una lista de piezas {id, dur, col} a lo que hay que ponerle encima: {piezas: {lugar: pieza}, traje: tela del uniforme}.
static func de_piezas(l: Array, u := "") -> Dictionary:
	var o := {}
	for p in l:
		if p is Dictionary and not Gear.def(str(p.id)).is_empty():
			o[str(Gear.def(str(p.id)).kind)] = p
	return {"piezas": o, "traje": u}
static func de_perfil() -> Dictionary:
	return de_piezas(Profile.worn.values(), traje())

## Lo que no va junto: los auriculares no entran con el casco reglamentario y la visión nocturna se prende sólo al táctico. "" = va.
static func choca(k: String, id: String, puestas: Dictionary) -> String:
	var c := ""
	if puestas.get("helmet") is Dictionary:
		c = str(puestas.helmet.id)
	if k == "helmet":
		c = id
	if (k == "noche" or (k == "helmet" and puestas.get("noche") is Dictionary)) and c != "helmet_3":
		return "La visión nocturna va prendida al casco táctico"
	if (k == "oidos" or (k == "helmet" and puestas.get("oidos") is Dictionary)) and c == "helmet_1":
		return "El casco reglamentario tapa las orejas: los auriculares no entran"
	var b := str(puestas.bolsa.id) if puestas.get("bolsa") is Dictionary else FIJAS.bolsa
	var ci := str(puestas.belt.id) if puestas.get("belt") is Dictionary else FIJAS.belt
	if k == "bolsa":
		b = id
	if k == "belt":
		ci = id
	if k in ["bolsa", "belt"] and int(Gear.def(b).get("slots", 0)) > int(Gear.def(ci).get("bolsa", 6)):
		return "Una bolsa de %d espacios pide el cinturón Asalto" % int(Gear.def(b).slots)
	return ""

## Viste a `a` con `w` (de_piezas). `t`: el color de las piezas que no traen el suyo ("" = el que elegiste).
static func vestir(a, w: Dictionary, t := "") -> void:
	if a.skel == null or not hay():
		return
	var mi: MeshInstance3D = a.skel.get_node_or_null("oliver_cuerpo")
	if mi == null:
		return
	if t == "":
		t = tela()
	var q: Dictionary = (w.get("piezas", {}) as Dictionary).duplicate()
	for k in FIJAS:
		if not q.get(k) is Dictionary:
			q[k] = {"id": FIJAS[k]}
	var l := []
	var col := {}
	var kg := peso(w)
	for k in LUGARES:
		if q.get(k) is Dictionary:
			var d := Gear.def(str(q[k].id))
			l.append(con_modelo(str(d.get("malla", ""))))
			if COLOR_DE.has(k):
				col[COLOR_DE[k]] = str(q[k].get("col", "")) if str(q[k].get("col", "")) != "" else t
	l = ROPA.de_verdad(l.filter(func(x): return x != ""))
	ROPA.poner(mi, l)
	a.set_meta("mallas", l)
	a.set_meta("en_manos", false)
	if not mi.has_meta("propio"):                                # cada uno con su material: los colores y lo que ya usó
		mi.material_override = ROPA.material()
		mi.set_meta("propio", true)
		mi.set_meta("no_tech", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ROPA.manga(a.skel)
	var u := str(w.get("traje", ""))
	ROPA.pintar(mi.material_override, col, u)
	a.set_meta("camo", u)
	if a.is_player:
		oye = q.get("oidos") is Dictionary
	a.set_meta("puesto", q)
	a.set_meta("kg", kg)
	a.set_meta("paso", paso(kg))
	var mo := con_modelo(str(Gear.def(str(q.pack.id)).get("malla", ""))) if q.get("pack") is Dictionary else ""
	if mo != "":
		var c := ROPA.suelta(mo)
		a.set_meta("mochila", [c.get_meta("centro"), c.get_aabb().size, mo])
	elif a.has_meta("mochila"):
		a.remove_meta("mochila")

## Mientras tiene la mochila en las manos no se la ve en la espalda.
static func sin_mochila(a, si: bool) -> void:
	if a.has_meta("mochila") and bool(a.get_meta("en_manos", false)) != si:
		a.set_meta("en_manos", si)
		var l: Array = (a.get_meta("mallas") as Array).filter(func(m): return not si or not str(m).begins_with("mo_"))
		ROPA.poner(a.skel.get_node("oliver_cuerpo"), l)

## Los kilos de lo puesto (de_piezas), con lo de entrada si falta.
static func peso(w: Dictionary) -> float:
	var kg := 0.0
	var q: Dictionary = w.get("piezas", {})
	for k in LUGARES:
		var id := str(q[k].id) if q.get(k) is Dictionary else str(FIJAS.get(k, ""))
		if id != "":
			kg += float(Gear.def(id).get("kg", 0.0))
	return kg

## Lo que pesa encima frena; ir liviano ayuda. Con el equipo de entrada y casco, el paso de siempre.
static func paso(kg: float) -> float:
	return clampf(1.0 - maxf(kg - 11.0, 0.0) * 0.015 + maxf(9.0 - kg, 0.0) * 0.012, 0.85, 1.05)

## Lo de entrada, para cualquiera que todavía no se vistió.
static func basico(a) -> void:
	if a.skel != null and not a.has_meta("puesto"):
		vestir(a, {}, "grafito")

static func lleva(a, k: String) -> bool:
	return (a.get_meta("puesto", {}) as Dictionary).get(k) is Dictionary

## Al perder un brazo o una pierna, lo que llevaba ahí se va con ella (está atado a los mismos huesos); la pistola de la funda del muslo, también.
static func sin_miembro(a, hueso: String) -> void:
	var f := _funda(a)
	if not f.is_empty() and hueso.ends_with(str(f[0]).trim_prefix(P)):
		a.set_meta("sin_funda", true)

## El hueso que lleva la funda: la cadera, o el muslo con el cinturón Asalto.
static func hueso_funda(a) -> String:
	var f := _funda(a)
	return str(f[0]) if not f.is_empty() else P + "RightUpLeg"
static func _funda(a) -> Array:
	var q: Dictionary = a.get_meta("puesto", {})
	var m := str(Gear.def(str(q.belt.id)).get("malla", "")) if q.get("belt") is Dictionary else "ci_basico"
	return ROPA.datos().get(m, {}).get("funda", [])

## La pistola en su funda (mundo): caño para abajo, lomo adelante. La funda está hecha para una pistola de 18 cm: el resto se alinea por la cola de la corredera.
static func en_funda(a, w: Firearm) -> Transform3D:
	var f := _funda(a)
	if f.is_empty():
		return Transform3D.IDENTITY
	var sk: Skeleton3D = a.skel
	var h := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(str(f[0]))) * ROPA.xf(f[1])
	var b := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))              # la nuestra mira a −Z; el molde, a +X
	return h * Transform3D(b, -(b * Vector3(0, w.muzzle.y, w.muzzle.z)) + Vector3(minf(w.muzzle.distance_to(w.grip) + 0.045, 0.200) , 0, 0))

## De la malla (Oliver parado, mirando a +Z) al hueso.
static var _ata := {}
static func _atadura(sk: Skeleton3D, hueso: String) -> Transform3D:
	if not _ata.has(hueso):
		var piel: Skin = (sk.get_node("oliver_cuerpo") as MeshInstance3D).skin
		for i in piel.get_bind_count():
			if str(piel.get_bind_name(i)) == hueso:
				_ata[hueso] = piel.get_bind_pose(i)
				break
	return _ata[hueso]

## Dónde va un arma larga sujeta a la mochila (mundo): parada al costado, cañón arriba y cargador hacia atrás. lado 1 = derecha.
static func al_costado(a, w: Firearm, lado: float) -> Transform3D:
	var mo: Array = a.get_meta("mochila")
	var sk: Skeleton3D = a.skel
	var t := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(P + "Spine2")) * _atadura(sk, P + "Spine2")
	var b := Basis.looking_at(Vector3(-0.06 * lado, 1.0, -0.06).normalized(), Vector3.BACK)          # local: +X = su izquierda, +Z = adelante
	var c: Vector3 = mo[0]
	return t * Transform3D(b, Vector3(c.x - (mo[1].x * 0.5 + 0.03) * lado, c.y + 0.03, c.z) - b * ((w.muzzle + w.butt) * 0.5))

# ------------------------------------------------------------------------------------------------ íconos

## Foto de un objeto (assets/equipo o assets/piezas/ic_<id>.webp). Las piezas del equipo se fotografían solas, una vez, con su modelo y su color ("" = el que elegiste).
static func icono(id: String, col := "") -> Texture2D:
	if Gear.is_gear(id) and hay():
		return _foto(id, col if col != "" else tela())
	if not _icono.has(id):
		var r := "res://assets/equipo/ic_%s.webp" % id
		if not ResourceLoader.exists(r):
			r = "res://assets/piezas/ic_%s.webp" % id
		_icono[id] = load(r) if ResourceLoader.exists(r) else Gear.icon(id)
	return _icono[id]

const DE_ATRAS := ["pack", "bolsa"]
static func _foto(id: String, col: String) -> Texture2D:
	var k := id + "|" + col
	if _icono.has(k):
		return _icono[k]
	var m := pieza(id, col)
	if m == null:
		return null
	var v := SubViewport.new()
	v.name = "Foto_" + k.validate_node_name()
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var ki := str(Gear.def(id).kind)
	m.basis = Basis(Vector3.RIGHT, deg_to_rad(28.0 if ki == "belt" else 12.0)) * Basis(Vector3.UP, deg_to_rad((180.0 if ki in DE_ATRAS else 0.0) + (0.0 if ki == "belt" else 24.0)))
	v.add_child(m)
	var a := Transform3D(m.basis, Vector3.ZERO) * m.mesh.get_aabb()
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.near = 0.01
	c.far = 4.0
	c.position = Vector3(a.get_center().x, a.get_center().y, 2.0)
	var r: float = a.size.x / a.size.y                                  # el cuadro, justo a la forma de la pieza
	v.size = Vector2i(208, maxi(int(208.0 / r), 16)) if r > 1.0 else Vector2i(maxi(int(208.0 * r), 16), 208)
	c.size = a.size.y * 1.04
	v.add_child(c)
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(v)
	_icono[k] = v.get_texture()
	return _icono[k]
