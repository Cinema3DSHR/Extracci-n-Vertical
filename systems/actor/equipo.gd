extends RefCounted
## EQUIPO PUESTO: un solo personaje, Oliver, vestido por piezas (dueño 26/12/2026). Qué pieza es cada una y su modelo: data/gear.json; cómo se juntan en un solo dibujo:
## systems/actor/ropa.gd; de dónde salen los modelos: tools/oliver. Cada pieza lleva su color ({id, dur, col}); la que no tiene, el que elegiste para tu equipo. El uniforme va aparte.
## Chaleco, cinturón y bolsa de entrada están siempre: sin nada comprado se ve con eso y nunca pelado. Lo elegido y las telas compradas se guardan en Profile.selected. Sin class_name.

const DET := preload("res://systems/render/detalle.gd")
const ROPA := preload("res://systems/actor/ropa.gd")
const P := "mixamorig_"
const RIEL := ["helmet_3", "helmet_5", "helmet_6", "helmet_8"]      ## cascos con montura para la visión nocturna
const CON_CARETA := ["helmet_3", "helmet_5", "helmet_8"]      ## y para una careta (los de mandíbula y visera ya traen la suya)
const TAPA_OREJAS := ["helmet_1", "helmet_7"]
const FIJAS := {"vest": "vest_1", "belt": "belt_1", "bolsa": "bolsa_1"}
## Todos los lugares, en el orden en que se los muestra, y de qué parte toma el color cada uno (los de la cabeza que no están son negros y no cambian).
const LUGARES := ["helmet", "cara", "ojos", "oidos", "noche", "vest", "cuello", "belt", "bolsa", "ingle", "pack", "guilli"]
const COLOR_DE := {"vest": "chaleco", "belt": "cinturon", "helmet": "cabeza", "bolsa": "bolsa", "ingle": "ingle", "cuello": "cuello", "cara": "cara", "pack": "mochila"}
static var _icono := {}
static var _telas := {}
static var oye := 0                 ## el jugador lleva auriculares: los pasos de los demás se oyen más fuerte (c90_actor.sonar_paso)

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

## El dibujo de una tela para los menús. Se guarda: el que sólo se pedía al dibujar se soltaba enseguida y quedaba un cuadro blanco.
static var _dib := {}
static func dibujo(t: String) -> Texture2D:
	if not _dib.has(t):
		_dib[t] = load("res://assets/equipo/camo_%s.webp" % t)
	return _dib[t]

## Tela del uniforme ("" = el original del operador). Las telas compradas sirven para todo: traje, chaleco, casco, mochila y cinturón.
static func traje() -> String:
	var t := str(Profile.selected.get("traje", ""))
	return t if telas().telas.has(t) else ""

## Las telas se compran una vez y sirven para todo (systems/ui/colores_ui.gd pregunta antes).
static func comprar_tela(t: String) -> bool:
	if tiene_tela(t):
		return true
	var pr := int(telas().telas[t].precio)
	if Profile.credits < pr:
		return false
	Profile.credits -= pr
	Profile.selected["tela_" + t] = "1"
	Profile.save()
	Profile.changed.emit()
	return true
## Una prenda sola: `que` = «traje» o el lugar del cuerpo; `p` = la prenda que va ahí ({id, dur, col}).
static func pintar(que: String, p, t: String) -> void:
	if t != "" and not tiene_tela(t):
		return
	if que == "traje":
		Profile.selected["traje"] = t
	elif p is Dictionary:
		p["col"] = t
	Profile.save()
	Profile.changed.emit()
## Traje y equipo, lo puesto y lo guardado, del mismo color.
static func pintar_todo(t: String) -> void:
	if not tiene_tela(t):
		return
	Profile.selected["traje"] = t
	Profile.selected["tela"] = t
	for p in Profile.worn.values() + Profile.gear + (Profile.selected.get("rap_fijas", {}) as Dictionary).values():
		if p is Dictionary:
			p.erase("col")
	Profile.save()
	Profile.changed.emit()

## Cuánto se nota alguien por la tela del traje (1 = lo normal; 0,8 = tardan un 20 % más en distinguirlo): las oscuras a oscuras, las de edificio con luz. Moviéndose ayuda menos.
static func disimula(a, claridad: float) -> float:
	var t := str(a.get_meta("camo", ""))
	var d: Dictionary = telas().telas.get(t, {})
	var go := 1.0                                                 # los sombreros de ala rompen la forma de la cabeza: quieto cuesta más distinguirlo
	if lleva(a, "helmet") and a.velocity.length_squared() < 1.0:
		go = {"gorro_2": 0.94, "gorro_3": 0.91}.get(str(a.get_meta("puesto").helmet.id), 1.0)
	if lleva(a, "guilli") and a.velocity.length_squared() < 6.8:      # el guilli rompe la silueta; corriendo no sirve de nada
		var gu := Gear.def(str(a.get_meta("puesto").guilli.id))
		if str(gu.donde) == "" or (str(gu.donde) == "oscuro") == (claridad < 0.5):
			go *= 1.0 - float(gu.ayuda) * (1.0 if a.velocity.length_squared() < 0.3 else 0.4)
	if not d.has("donde") or (str(d.donde) == "oscuro") != (claridad < 0.5):
		return go
	return go * (1.0 - float(d.ayuda) * (1.0 if a.velocity.length_squared() < 1.0 else 0.4))

## El dibujo de la ropa viene también dentro del APK (ropa.gd lo tiene agarrado desde que arranca): el del paquete, si cambió, se le pone encima antes del primer operador.
static var _al_dia := false
static func _material_ropa() -> ShaderMaterial:
	if not _al_dia:
		_al_dia = true
		var c := FileAccess.get_file_as_string("res://systems/render/oliver.gdshader")
		var sh: Shader = ROPA.SH
		if c != "" and sh.code != c:
			sh.code = c
	return ROPA.material()
## Los colores de siempre más las dos láminas que ropa.gd no conoce: 34 el faldón y 35 las caretas.
static func _colores(m: ShaderMaterial, c: Dictionary, u: String) -> void:
	ROPA.pintar(m, c, u)
	var p: PackedInt32Array = m.get_shader_parameter("pal")
	p.resize(34)
	p.append(ROPA.n_color(str(c.get("ingle", "grafito"))))
	p.append(ROPA.n_color(str(c.get("cara", "grafito"))))
	m.set_shader_parameter("pal", p)

static var _mat := {}
static func material(t: String) -> ShaderMaterial:
	if not _mat.has(t):
		var m := _material_ropa()
		var c := {}
		for k in ROPA.LAMINAS:
			c[k] = t
		_colores(m, c, "")
		_mat[t] = m
	return _mat[t]

## La pieza suelta (data/gear.json: «vest_3»…), en el color `t`: para el piso, las manos o la foto. Mira a +Z, con el centro en el origen.
static func pieza(id: String, t: String) -> MeshInstance3D:
	var n := str(Gear.def(id).get("malla", id))
	if n.begins_with("gu_"):                                     # enrollado
		var r := MeshInstance3D.new()
		r.mesh = (load(ROPA.D + n + ".res") as Resource).get_meta("rollo")
		r.name = id
		r.material_override = _tiras()
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return r
	var m := ROPA.suelta(con_modelo("au_vincha" if n == "au" else n))
	if m == null:
		return null
	var o := MeshInstance3D.new()
	o.mesh = m
	o.name = id
	o.material_override = material(t)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
				m.set_shader_parameter("tex_" + q, load(dir + "o_%s_%s.webp" % ["mont45" if id == "tramo" else id, q]))      # el tramo de riel y la placa a 45° comparten la lámina
			ms.append(m)
		_obj[id] = [DET.con(mi.mesh, "o_%s/%s" % [id, mi.name]), ms, mi.mesh, "o_%s/%s" % [id, mi.name], {}]
		e.free()
	var o := MeshInstance3D.new()
	o.mesh = _obj[id][0]
	if primera:                                                       # pegado a la cámara: siempre la misma versión, según el detalle elegido
		var nv := DET.nivel_1p()
		if not _obj[id][4].has(nv):
			_obj[id][4][nv] = DET.fija(_obj[id][2], _obj[id][3], nv)
		o.mesh = _obj[id][4][nv]
	o.name = id
	o.material_override = _obj[id][1][1 if primera else 0]
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	var l: Array = Gear.data().keys().filter(func(i): return not str(i).begins_with("_") and str(Gear.def(str(i)).kind) == k and int(Gear.def(str(i)).get("price", 0)) > 0 and int(Gear.def(str(i)).get("lvl", 1)) < 6)
	l.sort_custom(func(x, y): return int(Gear.def(str(x)).price) < int(Gear.def(str(y)).price))      # de la más barata a la más cara
	return l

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

## Las caretas frenan balas; las balaclavas, no.
static func careta(id: String) -> bool:
	return id != "" and float(Gear.def(id).get("dur", 0.0)) > 0.0

## Lo que no va junto: los auriculares no entran con el casco reglamentario y la visión nocturna se prende sólo al táctico. "" = va.
static func choca(k: String, id: String, puestas: Dictionary) -> String:
	var c := ""
	if puestas.get("helmet") is Dictionary:
		c = str(puestas.helmet.id)
	if k == "helmet":
		c = id
	if (k == "noche" or (k == "helmet" and puestas.get("noche") is Dictionary)) and not c in RIEL:
		return "La visión nocturna va prendida a un casco con riel: táctico, de asalto o el NEGRO"
	if (k == "oidos" or (k == "helmet" and puestas.get("oidos") is Dictionary)) and c in TAPA_OREJAS:
		return "Ese casco tapa las orejas: los auriculares no entran"
	var ca := id if k == "cara" else (str(puestas.cara.id) if puestas.get("cara") is Dictionary else "")
	if k in ["cara", "helmet"] and careta(ca) and not c in CON_CARETA:
		if k == "helmet":
			return "Primero sacate la careta: " + ("ese casco ya trae la suya" if c in ["helmet_6", "helmet_7"] else "en ese casco no se prende")
		return "Tu casco ya cubre la cara: no lleva careta" if c in ["helmet_6", "helmet_7"] else "La careta va prendida a un casco con riel: Vigía, táctico o el NEGRO"
	if ca == "cara_6" and (k == "cara" and (puestas.get("ojos") is Dictionary or puestas.get("noche") is Dictionary) or k in ["ojos", "noche"]):
		return "La Cúpula cubre los ojos: no entran lentes ni visión nocturna"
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
			var suelta: bool = k == "cara" and careta(str(q[k].id)) and not (q.get("helmet") is Dictionary and str(q.helmet.id) in CON_CARETA)      # le sacaron el casco: la careta no queda en el aire
			if k != "guilli" and not suelta:                    # las tiras van aparte (abajo)
				l.append(con_modelo(str(d.get("malla", ""))))
			if COLOR_DE.has(k):
				col[COLOR_DE[k]] = str(q[k].get("col", "")) if str(q[k].get("col", "")) != "" else t
	l = ROPA.de_verdad(l.filter(func(x): return x != ""))
	ROPA.poner(mi, l)
	a.set_meta("mallas", l)
	a.set_meta("equipo_visto", w)                                # lo que se le ve: al sacarle algo a un caído se vuelve a vestir sin eso (incursion._desnudar)
	a.set_meta("en_manos", false)
	if not mi.has_meta("propio"):                                # cada uno con su material: los colores y lo que ya usó
		mi.material_override = _material_ropa()
		mi.set_meta("propio", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ROPA.manga(a.skel)
	var u := str(w.get("traje", ""))
	_colores(mi.material_override, col, u)
	a.set_meta("camo", u)
	if a.is_player:
		oye = int(Gear.def(str(q.oidos.id)).get("oye", 1)) if q.get("oidos") is Dictionary else 0
	a.set_meta("puesto", q)
	_guilli(a, mi, str(Gear.def(str(q.guilli.id)).get("malla", "")) if q.get("guilli") is Dictionary else "")
	a.set_meta("kg", kg)
	a.set_meta("paso", paso(kg))
	var mo := con_modelo(str(Gear.def(str(q.pack.id)).get("malla", ""))) if q.get("pack") is Dictionary else ""
	if mo != "":
		var c := ROPA.suelta(mo)
		a.set_meta("mochila", [c.get_meta("centro"), c.get_aabb().size, mo])
	elif a.has_meta("mochila"):
		a.remove_meta("mochila")

## El camuflaje de tiras (tools/oliver/guilli.gd), encima de todo: tres versiones según la distancia. "" = se lo saca.
static func _guilli(a, cu: MeshInstance3D, malla: String) -> void:
	if str(a.get_meta("guilli", "")) == malla:
		return
	a.set_meta("guilli", malla)
	for i in 3:
		var v: Node = a.skel.get_node_or_null("Guilli%d" % i)
		if v != null:
			a.skel.remove_child(v)
			v.queue_free()
	if malla == "" or not ResourceLoader.exists(ROPA.D + malla + ".res"):
		return
	var m: ArrayMesh = load(ROPA.D + malla + ".res")
	var ma := _tiras()
	for i in 3:
		var v := MeshInstance3D.new()
		v.name = "Guilli%d" % i
		v.mesh = m if i == 0 else m.get_meta("lejos")[i - 1]
		v.skin = cu.skin
		v.material_override = ma
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.layers = cu.layers
		v.extra_cull_margin = 1.0
		v.visibility_range_begin = GUILLI_M[i]
		v.visibility_range_end = GUILLI_M[i + 1]
		a.skel.add_child(v)
		a.skel.move_child(v, cu.get_index() + 1)
		v.skeleton = NodePath("..")
static func _tiras() -> ShaderMaterial:
	var ma := ShaderMaterial.new()
	ma.shader = SH_GUILLI
	ma.set_shader_parameter("tiras", load(ROPA.D + "tiras.webp"))
	return ma
const SH_GUILLI := preload("res://systems/render/guilli.gdshader")
const GUILLI_M := [0.0, 5.0, 12.0, 0.0]                        ## metros donde cambia de versión (el último 0 = sin tope)

## Las tiras quedan atrás al moverse y las del miembro perdido se van con él.
static func mover_guilli(a, dt: float) -> void:
	var v: MeshInstance3D = a.skel.get_node_or_null("Guilli0") if a.skel != null else null
	if v == null:
		return
	var ar: Vector3 = (v.get_meta("arr", Vector3.ZERO) as Vector3).lerp(a.velocity * -0.16, clampf(dt * 7.0, 0.0, 1.0))
	v.set_meta("arr", ar)
	(v.material_override as ShaderMaterial).set_shader_parameter("arrastre", ar)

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

## ------------------------------------------------------------------------ lo que se va gastando
## CARGADORES EN EL CHALECO: los del fusil que lleva, los suyos de verdad (tools/oliver/cargadores.gd), tantos como le queden y como bolsillos tenga el chaleco.
## CARGADORES DE PISTOLA, TORNIQUETES, JERINGAS Y VENDAS: vienen en su hueco y cada uno desaparece cuando se usó. Todo sale de lo que de verdad lleva encima.
static var _carg := {}
const DE_HUECO := {"torniquete": ["torniquete"], "jeringa": ["inj_life", "inj_adrenaline", "inj_stamina"], "venda": ["bandage"]}

## Un consumible nuevo usa el dibujo, el modelo, el gesto y el sonido del que se le parece (data/items.json › como).
static func como(id: String) -> String:
	return str(Inventory.def(id).get("como", id))
static var _huecos := {}
static func _hueco(q: String) -> Array:                            # se mira en cada cambio de lo que llevás: se arma una vez
	if not _huecos.has(q):
		_huecos[q] = DE_HUECO[q] + Inventory.defs().keys().filter(func(i): return Inventory.def(str(i)).has("como") and como(str(i)) in DE_HUECO[q])
	return _huecos[q]

## Los cargadores del arma `w` en los primeros `n` bolsillos de ese chaleco, en el marco de la columna. Cada juego se arma una vez y queda mientras dura la partida
## (antes se armaba y se subía a la placa de nuevo en cada recarga de cada uno, en pleno tiroteo); la pantalla de carga los deja hechos.
static var _puestos := {}
static func malla_cargadores(w: Firearm, n: int, chaleco: String) -> ArrayMesh:
	if n <= 0:
		return null
	var k := "%s|%d|%s|%s" % [w.id, n, chaleco, load("res://systems/actor/piezas.gd").clave(w)]
	if not _puestos.has(k):
		var m := _malla_cargadores(w, n, chaleco)
		if ROPA.partidas <= 0:
			return m
		_puestos[k] = m
	return _puestos[k]
static func soltar_cargadores() -> void:
	_puestos = {}
## Los que le van a hacer falta a `a` durante la partida: [mallas].
static func cargadores_de(a) -> Array:
	var w := _larga(a)
	return [1, 2, 3].map(func(n): return malla_cargadores(w, n, _chaleco(a))).filter(func(m): return m != null) if w != null and _chaleco(a) != "" else []
static func _malla_cargadores(w: Firearm, n: int, chaleco: String) -> ArrayMesh:
	if _carg.is_empty():
		var r := "res://assets/equipo/oliver/cargadores.res"
		_carg = (load(r) as Resource).get_meta("cargadores") if ResourceLoader.exists(r) else {"-": []}
	var po := _bolsillos(chaleco)
	if not _carg.has(w.id) or po.is_empty() or n <= 0:
		return null
	var m := ArrayMesh.new()
	var ms := w.model.find_children("*", "MeshInstance3D", true, false)
	for s in _carg[w.id]:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var v := PackedVector3Array()
		var no := PackedVector3Array()
		var ta := PackedFloat32Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		for k in mini(n, po.size()):
			var x: Transform3D = po[k]
			v.append_array(x * (s[2] as PackedVector3Array))
			no.append_array(Transform3D(x.basis, Vector3.ZERO) * (s[3] as PackedVector3Array))
			for i in range(0, s[4].size(), 4):
				var t: Vector3 = x.basis * Vector3(s[4][i], s[4][i + 1], s[4][i + 2])
				ta.append_array([t.x, t.y, t.z, s[4][i + 3]])
			uv.append_array(s[5])
			if s[6] != null:
				uv2.append_array(s[6])
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = no
		a[Mesh.ARRAY_TEX_UV] = uv
		if not ta.is_empty():
			a[Mesh.ARRAY_TANGENT] = ta
		if not uv2.is_empty():
			a[Mesh.ARRAY_TEX_UV2] = uv2
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, (ms[s[0]] as MeshInstance3D).get_active_material(s[1]))
	return m

## Los bolsillos de cargadores de un chaleco, en el marco de la columna: el origen en el centro de la boca, x para afuera, y para abajo.
static func _bolsillos(chaleco: String) -> Array:
	var v := func(l): return Vector3(l[0], l[1], l[2])
	return ROPA.datos().get(chaleco, {}).get("bolsillo", []).map(func(b): return Transform3D(Basis(v.call(b.n), -v.call(b.u), v.call(b.x)), v.call(b.o)))
static func _chaleco(a) -> String:
	for m in a.get_meta("mallas", []):
		if str(m).begins_with("ch_"):
			return m
	return ""
## Cuántos cargadores le quedan a mano para esa arma.
static func _quedan(w, a = null) -> int:
	if w == null or w.mag_cap() <= 0:
		return 0
	if a != null and a.has_meta("cargadores"):
		return load("res://systems/inventory/cargadores.gd").a_mano(a, w).size()
	var b: int = w.reserve
	for t in w.reserves:
		if t != w.ammo_type:
			b += int(w.reserves[t])
	return ceili(float(b) / w.mag_cap())
static func _larga(a) -> Firearm:
	var w = a.weapon()
	if w is Firearm and not w.is_pistol:
		return w
	return a.weapons.get("primary")

## Pone al día lo que se ve en los bolsillos. `en_la_mano`: el cargador que acaba de sacar.
static func al_dia(a, en_la_mano := 0) -> void:
	if a.skel == null or not a.has_meta("mallas"):
		return
	var w := _larga(a)
	var ch := _chaleco(a)
	var n := clampi(_quedan(w, a) - (en_la_mano if w == a.weapon() else 0), 0, 3)
	var k := "%s|%d|%s" % [w.id if w != null else "", n, ch]
	var at: BoneAttachment3D = a.skel.get_node_or_null("Cargadores")
	if str(a.get_meta("ve_carg", "")) != k:
		a.set_meta("ve_carg", k)
		if at == null:
			at = BoneAttachment3D.new()
			at.name = "Cargadores"
			a.skel.add_child(at)
			at.bone_name = P + "Spine2"
			var mi := MeshInstance3D.new()
			mi.name = "Malla"
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 22.0                        # más lejos no se distinguen
			at.add_child(mi)
		(at.get_node("Malla") as MeshInstance3D).mesh = malla_cargadores(w, n, ch) if w != null else null
	var cu: MeshInstance3D = a.skel.get_node_or_null("oliver_cuerpo")
	if cu == null or cu.mesh == null or not cu.has_meta("propio"):
		return
	var hay_ := {"cargador_pistola": 0}
	for q in DE_HUECO:
		hay_[q] = 0
		for id in _hueco(q):
			hay_[q] += a.inventory.count(id)
	var pi = a.weapons.get("secondary")
	if pi != null and pi.is_pistol:
		hay_.cargador_pistola = _quedan(pi, a) - (en_la_mano if pi == a.weapon() else 0)
	var bits := 0
	var i := 0
	for q in cu.mesh.get_meta("vistas", []):
		hay_[q[1]] = int(hay_.get(q[1], 0)) - 1
		if hay_[q[1]] < 0:
			bits |= 1 << i
		i += 1
	if int(cu.get_meta("oculto", -1)) != bits:
		cu.set_meta("oculto", bits)
		(cu.material_override as ShaderMaterial).set_shader_parameter("oculto", bits)

## Lo que le quedó puesto al curarse: 0-3 venda en brazo izquierdo, derecho, muslo izquierdo, derecho · 4 en el tronco · 5-8 torniquetes en el mismo orden. -1 = se saca todo.
static func poner_venda(a, n: int) -> void:
	var cu: MeshInstance3D = a.skel.get_node_or_null("oliver_cuerpo") if a.skel != null else null
	if cu == null:
		return
	var v: MeshInstance3D = a.skel.get_node_or_null("Vendas")
	if n < 0:
		if v != null:
			v.queue_free()
			v.name = "Vendas_fuera"
		return
	if v == null:
		if not ResourceLoader.exists(ROPA.D + "cu_puesto.res"):
			return
		v = MeshInstance3D.new()
		v.name = "Vendas"
		v.mesh = ROPA.con_huesos("cu_puesto")
		v.skin = cu.skin
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.extra_cull_margin = 1.0
		v.layers = cu.layers
		v.visibility_range_end = 30.0
		v.material_override = material("coyote").duplicate()
		v.set_meta("puestas", 0)
		a.skel.add_child(v)
		a.skel.move_child(v, cu.get_index() + 1)
		v.skeleton = NodePath("..")
	var p := int(v.get_meta("puestas")) | (1 << n)
	v.set_meta("puestas", p)
	(v.material_override as ShaderMaterial).set_shader_parameter("oculto", ~p & 0x1ff)

## De dónde sale el próximo cargador, en el mundo: [punto por donde se lo agarra, para dónde van los dedos, para dónde mira la palma]; vacío = no lleva ninguno a la vista.
static func de_donde(a, w: Firearm) -> Array:
	if a.skel == null or not a.has_meta("mallas"):
		return []
	var sk: Skeleton3D = a.skel
	if not w.is_pistol:
		var po := _bolsillos(_chaleco(a))
		if po.is_empty():
			return []
		var x := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(P + "Spine2")) * (po[clampi(_quedan(w), 1, po.size()) - 1] as Transform3D)
		x = x.orthonormalized()
		return [x * Vector3(0, -0.05, 0), -x.basis.z, x.basis.y]
	for m in a.get_meta("mallas", []):
		var l: Array = ROPA.datos().get(m, {}).get("cosas", []).filter(func(q): return q.que == "cargador_pistola")
		if not l.is_empty():
			var q: Dictionary = l[clampi(_quedan(w), 1, l.size()) - 1]
			var piel: Skin = (sk.get_node("oliver_cuerpo") as MeshInstance3D).skin
			var h := str(piel.get_bind_name(int(q.b[0])))
			var x := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(h)) * _atadura(sk, h) * ROPA.xf(q.xf)
			var af := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(h)) * _atadura(sk, h)
			return [x.origin + af.basis.y.normalized() * 0.05, -af.basis.x.normalized(), -af.basis.y.normalized()]
	return []

## Foto de un objeto (assets/equipo o assets/piezas/ic_<id>.webp). Las piezas del equipo se fotografían solas, una vez, con su modelo y su color ("" = el que elegiste).
static func icono(id: String, col := "") -> Texture2D:
	if id.begins_with("enc_"):                                  # los objetos de los encargos usan el dibujo de uno parecido
		id = str(Inventory.def(id).get("de", id))
	elif not Gear.is_gear(id) and not ResourceLoader.exists("res://assets/equipo/ic_%s.webp" % id) and not ResourceLoader.exists("res://assets/piezas/ic_%s.webp" % id):
		id = como(id)
	if Gear.is_gear(id) and (col if col != "" else tela()) == "coyote" and ResourceLoader.exists("res://assets/piezas/ic_%s.webp" % id):      # la de siempre, ya hecha (tools/oliver/fotos_equipo.gd): no depende de que el teléfono la dibuje
		if not _icono.has(id):
			_icono[id] = load("res://assets/piezas/ic_%s.webp" % id)
		return _icono[id]
	if Gear.is_gear(id) and hay() and not id.begins_with("guilli"):      # el guilli se muestra puesto (tools/oliver/guilli_foto.gd)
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
