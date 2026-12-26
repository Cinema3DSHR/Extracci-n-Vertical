extends "res://systems/interaction/c90_door.gd"
## PUERTA VIVA de la torre: la hoja viene horneada (módulo nf_puertas), se escala al vano y se tiñe con la luz del ambiente. Una o dos hojas; con llave =
## sólo abre quien lleva la tarjeta. El estado (abierta, rota) vive en el registro del piso (`reg`): al irse y volver queda como estaba.
## Los sonidos de abrir y cerrar se oyen de lejos y avisan a los bots (NoiseBus). Sin class_name.

const ESPACIO := preload("res://systems/audio/espacio.gd")
const MOD := preload("res://systems/torre/modulo.gd")
const HOJA := {"metal": 0, "madera": 1, "vidriada": 2, "vidrio": 2, "blindada": 3, "ascensor": 4, "reja": 0}
const MEDIDA := {0: Vector2(1.1, 2.3), 1: Vector2(1.1, 2.3), 2: Vector2(1.1, 2.3), 3: Vector2(1.6, 2.4), 4: Vector2(0.66, 2.2)}

var reg := {}                           ## {c, ori, w, alto, hoja, n, abre, llave?, abierta, rota}
var torre                               ## torre_map
var llave := ""
var _mats: Array = []
var _hoja2: Node3D                      ## la otra hoja si es doble
var _tipo := "madera"

static func malla(tipo: String) -> Array:
	var m = MOD.de("puertas") if MOD.hay("puertas") else null
	if m == null or m.orden_z.is_empty():
		return []
	var i: int = HOJA.get(tipo, 1)
	return [_sola(m, i), m.zonas[m.orden_z[i]].on_b, m.orden_z[i], Vector3(-8.0 + 4.0 * i, 0, 0)]

## La hoja sin el piso de la sala de horneado que quedó pegado abajo (tapado, pero de hasta 4,6 × 6 m: la puerta contaba como «en cuadro» estando al costado).
static var _solas := {}
static func _sola(m, i: int) -> ArrayMesh:
	if not _solas.has(i):
		var a: Array = m.zonas[m.orden_z[i]].malla.surface_get_arrays(0)
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		for c in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
			if a[c] != null:
				b[c] = a[c].slice(0, 0)
		for t in range(0, a[0].size(), 3):
			if maxf(a[0][t].y, maxf(a[0][t + 1].y, a[0][t + 2].y)) > 0.0:
				for c in b.size():
					if b[c] != null:
						b[c].append_array(a[c].slice(t, t + 3))
		_solas[i] = ArrayMesh.new()
		_solas[i].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	return _solas[i]

const TINTE := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D img : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 luz : source_color = vec3(1.0);
void fragment() { ALBEDO = texture(img, UV).rgb * luz; }"""
static var _sh: Shader
## La hoja puesta en un vano: cada cara toma la luz del ambiente de su lado (por posición: la malla no trae normales); abierta, la del ambiente en el que quedó.
const DOS := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D img : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 luz : source_color = vec3(1.0);
uniform vec3 luz_b : source_color = vec3(1.0);
uniform vec3 vano;
uniform vec3 mira;
varying float lado;
void vertex() { lado = dot((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - vano, mira); }
void fragment() { ALBEDO = texture(img, UV).rgb * (lado > 0.0 ? luz : luz_b); }"""
static var _sh2: Shader
static func material(tex: Texture2D) -> ShaderMaterial:
	if _sh == null:
		_sh = Shader.new()
		_sh.code = TINTE
	var s := ShaderMaterial.new()
	s.shader = _sh
	s.set_shader_parameter("img", tex)
	return s

## Hoja lista para colgar: pivote en la bisagra (x = 0), hacia +x.
static func hoja(tipo: String, w: float, h: float) -> MeshInstance3D:
	var q := malla(tipo)
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.set_meta("no_tech", true)
	if q.is_empty():
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, 0.05)
		mi.mesh = bm
		mi.position = Vector3(w * 0.5, h * 0.5, 0)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.35, 0.3, 0.26)
		mi.material_override = m
		return mi
	var md: Vector2 = MEDIDA[HOJA.get(tipo, 1)]
	mi.mesh = q[0]
	var esc := Vector3(w / md.x, h / md.y, 1.0)
	mi.transform = Transform3D(Basis.from_scale(esc), Vector3(w * 0.5, 0, 0) - Vector3(q[3].x * esc.x, 0, 0))
	var mod = MOD.de("puertas")
	mi.material_override = material(mod.zonas[q[2]].on if mod.zonas[q[2]].on != null else q[1])
	return mi

func armar(r: Dictionary, donde: Vector3, rot: float, t) -> void:
	reg = r
	torre = t
	if bool(r.get("fija", false)):                        # en las partidas rápidas no se abren ni se cierran
		remove_from_group("interactables")
		remove_from_group("c90_doors")
	_tipo = str(r.hoja)
	llave = str(r.get("llave", ""))
	var n := int(r.get("n", 1))
	var w := float(r.w) - 0.06
	setup(donde, w, rot, float(r.alto) - 0.03)
	leaf.set_meta("surface", "wood" if _tipo == "madera" else "metal")
	if _tipo in ["blindada", "ascensor"]:                 # ni la perforante la pasa
		leaf.set_meta("blindado", true)
	for c in leaf.get_children():
		if c is MeshInstance3D:
			leaf.remove_child(c)
			c.free()
	var wh := w / n
	var mi := hoja(_tipo, wh, height)
	_cierre(mi, wh, n)
	leaf.add_child(mi)
	_mats.append(mi.material_override)
	if n == 2:                                          # doble: la otra hoja, en espejo, gira al revés
		(leaf.get_child(0) as CollisionShape3D).shape.size.x = wh
		(leaf.get_child(0) as CollisionShape3D).position.x = wh * 0.5
		_hoja2 = Node3D.new()
		_hoja2.position = Vector3(w, 0, 0)
		hinge.add_child(_hoja2)
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.set_meta("surface", leaf.get_meta("surface"))
		if leaf.has_meta("blindado"):
			sb.set_meta("blindado", true)
		sb.rotation.y = PI
		_hoja2.add_child(sb)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(wh, height, 0.045)
		cs.shape = bs
		cs.position = Vector3(wh * 0.5, height * 0.5, 0)
		sb.add_child(cs)
		var m2 := hoja(_tipo, wh, height)
		_cierre(m2, wh, n)
		sb.add_child(m2)
		_mats.append(m2.material_override)
		width = wh
	locked = llave != "" and not bool(r.get("abierta", false))
	if bool(r.get("abierta", false)):
		var x := float(r.get("ang", 95.0))
		_poner(x if absf(x) > 60.0 else 95.0)               # la abrieron con el piso sin armar después de haberla cerrado: el ángulo anotado era 0
	if bool(r.get("rota", false)):
		destroyed = true
		hinge.visible = false
		for c in leaf.get_children():
			if c is CollisionShape3D:
				c.disabled = true

## Cerrada, el dibujo se mete 5 cm en el marco de cada lado (el choque no cambia): la hoja es 6 cm más angosta que el vano y por la rendija se veía el otro cuarto.
var _dibujos: Array = []                ## [hoja, transformación abierta, transformación cerrada]
func _cierre(mi: MeshInstance3D, w: float, n: int) -> void:
	var der := 0.08 if n == 1 else 0.0
	var k := Vector3((w + 0.08 + der) / w, (height + 0.06) / height, 1.0)
	_dibujos.append([mi, mi.transform, Transform3D(Basis.from_scale(k), Vector3(-0.08, 0, 0)) * mi.transform])
	if absf(angle) < 1.0:
		mi.transform = _dibujos[-1][2]

func tenir(a: Color, b: Color, mira: Vector3) -> void:
	if _sh2 == null:
		_sh2 = Shader.new()
		_sh2.code = DOS
	for m in _mats:
		if m is ShaderMaterial:
			m.shader = _sh2
			m.set_shader_parameter("luz", a)
			m.set_shader_parameter("luz_b", b)
			m.set_shader_parameter("vano", reg.p)
			m.set_shader_parameter("mira", mira)

func prompt_for(a: Actor) -> String:
	if llave != "" and locked:
		return "Usar tarjeta" if torre.tiene_llave(a, llave) else "Cerrada: falta la tarjeta"
	return "Cerrar" if is_open() else "Abrir"

func can_kick() -> bool:
	return super.can_kick() and llave == ""

func use(a: Actor) -> void:
	if llave != "" and locked:
		if not torre.tiene_llave(a, llave):
			ESPACIO.sonar("nf_tarjeta_no", handle_world(), -6.0, 1.0, 5.0, a)
			if a.get("is_player"):
				a.get_tree().call_group("hud", "toast", "Está cerrada: hace falta la tarjeta")
			return
		locked = false
		ESPACIO.sonar("nf_tarjeta", handle_world(), -2.0, 1.0, 12.0, a)
		if torre.has_signal("abrio_llave"):
			torre.abrio_llave.emit(llave, a)
	if is_open():
		cerrar(a)
	elif a.has_method("door_open"):
		a.door_open(self)
	else:
		swing(a, false)

func cerrar(quien) -> void:
	_sonar(false, quien)
	_rotate_to(0.0, 0.55)

func swing(actor: Node3D, violent: bool) -> void:
	if destroyed or bool(reg.get("abierta", false)):               # (por el registro: si justo se estaba cerrando, se vuelve a abrir)
		return
	if not locked or violent:
		_sonar(true, actor, violent)
	super.swing(actor, violent)

func _sonar(abre: bool, quien, violento := false) -> void:
	var n := {"madera": "nf_puerta_madera", "blindada": "nf_puerta_boveda"}.get(_tipo, "nf_puerta_metal") as String
	if not abre:
		n = "nf_puerta_cierra"
	ESPACIO.sonar(n, handle_world(), 3.0 if violento else 0.0, randf_range(0.94, 1.06), 22.0 if violento else 11.0, quien)

func blow(actor: Node3D, explosive: bool) -> void:
	if explosive and llave != "":
		return                                         # la puerta blindada no se vuela: hace falta la tarjeta
	super.blow(actor, explosive)
	if explosive:
		reg.rota = true
		reg.abierta = true

func _poner(x: float) -> void:
	angle = x
	leaf.rotation.y = deg_to_rad(x)
	for q in _dibujos:
		q[0].transform = q[2] if absf(x) < 1.0 else q[1]
	var capa := 16 if absf(x) > 60.0 else 1             # abierta: frena balas, vista y cámara, pero nadie queda trabado atrás de la hoja (16: como los pisos)
	leaf.collision_layer = capa
	if _hoja2:
		_hoja2.rotation.y = -deg_to_rad(x)
		(_hoja2.get_child(0) as StaticBody3D).collision_layer = capa

func _rotate_to(deg: float, secs: float) -> void:
	if _tw and _tw.is_running():
		_tw.kill()
	reg.abierta = absf(deg) > 20.0
	reg.ang = deg
	reg.giro = true                                      # mientras se mueve se ve por el vano (torre_visibles.gd), aunque se esté cerrando
	_tw = create_tween()
	_tw.finished.connect(func(): reg.giro = false)
	_tw.tween_method(_poner, angle, deg, secs).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
