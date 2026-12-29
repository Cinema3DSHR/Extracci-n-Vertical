extends Node3D
## HELICÓPTERO de extracción. Se lo llama por radio desde la azotea (se oye en todo el edificio alto: avisa a todos), tarda en llegar, se posa un rato y se va.
## Sube el que se queda al lado mientras está posado. Cerca del final viene solo por última vez. Lo maneja systems/modes/incursion.gd.
## Modelo horneado del módulo «heli»; el rotor gira aparte. Sin class_name (paquete de código).

signal cambio(estado: String)

const MOD := preload("res://systems/torre/modulo.gd")
const PUERTA := preload("res://systems/torre/puerta.gd")
const PISTA := Vector3(18.5, 0, 0)
const VIENE_S := 34.0
const POSADO_S := 30.0
const SEVA_S := 11.0
const RADIO := 3.6                     ## a esta distancia del centro se puede subir
const ROTOR_Y := 3.05

var torre
var estado := "lejos"                  ## lejos · viene · posado · se_va
var t := 0.0
var veces := 0
var ultimo := false
var _rotor: Node3D
var _cola: Node3D
var _choque: StaticBody3D
var _son: AudioStreamPlayer3D
var _mats: Array = []
var _giro := 0.0

func base() -> Vector3:
	return PISTA + Vector3(0, (torre.plantas + 1) * torre.ALTO, 0)

## Se horneó apoyado sobre un pedazo de pista de 18 × 18 m, que hace falta para la luz pero no viaja con él: se sacan las caras grandes a ras del suelo (0.99.28).
static func _sin_losa(m: Mesh) -> ArrayMesh:
	var r := ArrayMesh.new()
	for s in m.get_surface_count():
		var ar := m.surface_get_arrays(s)
		var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array()
		if ar[Mesh.ARRAY_INDEX] != null:
			ix = ar[Mesh.ARRAY_INDEX]
		if ix.is_empty():
			ix = PackedInt32Array(range(v.size()))
		var queda := PackedInt32Array()
		for t in range(0, ix.size(), 3):
			var a := v[ix[t]]
			var b := v[ix[t + 1]]
			var c := v[ix[t + 2]]
			if maxf(absf(a.y), maxf(absf(b.y), absf(c.y))) < 0.02 and (b - a).cross(c - a).length() > 1.0:
				continue
			queda.append_array([ix[t], ix[t + 1], ix[t + 2]])
		ar[Mesh.ARRAY_INDEX] = queda
		r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return r

## La panza: el horneado sacó casi toda (la losa la tapaba) y sin la losa se veía el cielo a través. Es la misma curva de tools/mapas/heli.py, de la mitad para abajo:
## [z, alto del centro, semiancho, semialto, exponente].
const SEC := [[3.55, 1.02, 0.1, 0.12, 2.0], [3.35, 1.05, 0.42, 0.34, 2.2], [2.95, 1.12, 0.74, 0.54, 2.4], [2.35, 1.28, 0.98, 0.74, 2.7], [1.7, 1.46, 1.1, 0.92, 3.0], [0.9, 1.52, 1.14, 0.98, 3.4], [-0.4, 1.52, 1.14, 0.98, 3.4], [-1.3, 1.56, 1.06, 0.92, 3.0], [-2.1, 1.7, 0.76, 0.7, 2.6], [-2.9, 1.84, 0.44, 0.44, 2.3], [-4.2, 1.95, 0.27, 0.28, 2.0], [-6.2, 2.06, 0.19, 0.2, 2.0], [-7.4, 2.12, 0.14, 0.16, 2.0]]
static func _panza() -> MeshInstance3D:
	var v := PackedVector3Array()
	var co := PackedColorArray()
	var ix := PackedInt32Array()
	const N := 12
	for i in SEC.size():
		var q: Array = SEC[i]
		var g := 0.985 if i < 2 else 1.008                     # la punta conserva sus faros: ahí va por adentro
		for k in N + 1:
			var a := PI + PI * lerpf(0.09, 0.91, float(k) / N)
			var c := cos(a)
			var n := sin(a)
			v.append(Vector3(signf(c) * pow(absf(c), 2.0 / q[4]) * q[2] * g, q[1] - pow(absf(n), 2.0 / q[4]) * q[3] * g, q[0]))
			co.append(Color(0.030, 0.035, 0.038).lerp(Color(0.095, 0.108, 0.112), n * n))
			if i > 0 and k > 0:
				var e := i * (N + 1) + k
				ix.append_array([e - N - 2, e - N - 1, e, e - N - 2, e, e - 1])
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v
	ar[Mesh.ARRAY_COLOR] = co
	ar[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Panza"
	mi.mesh = am
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _ready() -> void:
	name = "Helicoptero"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF     # se mueve en _process
	var m = MOD.de("heli") if MOD.hay("heli") else null
	if m != null and not m.orden_z.is_empty():
		for zid in m.orden_z:
			var z: Dictionary = m.zonas[zid]
			var mi := MeshInstance3D.new()
			mi.mesh = _sin_losa(z.malla)
			mi.material_override = PUERTA.material(z.on if z.on != null else z.on_b)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_mats.append([mi.material_override, z])
		add_child(_panza())
	else:
		_caja(Vector3(2.0, 1.7, 5.4), Vector3(0, 1.25, 0.4), Color(0.16, 0.19, 0.2), self)
		_caja(Vector3(0.4, 0.4, 5.0), Vector3(0, 1.7, -4.6), Color(0.14, 0.17, 0.18), self)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, ROTOR_Y, 0.4)
	add_child(_rotor)
	for i in 4:
		var b := _caja(Vector3(0.26, 0.03, 5.6), Vector3(0, 0, 2.9), Color(0.09, 0.1, 0.11), null)
		var e := Node3D.new()
		e.rotation.y = i * PI * 0.5
		e.add_child(b)
		_rotor.add_child(e)
	_cola = Node3D.new()
	_cola.position = Vector3(0.32, 2.2, -7.0)
	add_child(_cola)
	for i in 2:
		var b := _caja(Vector3(0.03, 1.7, 0.16), Vector3.ZERO, Color(0.09, 0.1, 0.11), _cola)
		b.rotation.x = i * PI * 0.5
	_choque = StaticBody3D.new()
	_choque.collision_layer = 0
	_choque.collision_mask = 0
	add_child(_choque)
	for q in [[Vector3(2.2, 2.4, 5.4), Vector3(0, 1.3, 0.4)], [Vector3(0.5, 1.0, 5.0), Vector3(0, 1.9, -4.8)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = q[0]
		cs.shape = bs
		cs.position = q[1]
		_choque.add_child(cs)
	_son = AudioStreamPlayer3D.new()
	_son.unit_size = 22.0
	_son.max_distance = 400.0
	_son.bus = "SFX"
	for r in ["res://assets/sonidos/nf_heli.ogg", "res://assets/sonidos/nf_heli.mp3"]:
		if ResourceLoader.exists(r):
			_son.stream = load(r)
			if _son.stream != null:
				_son.stream.set("loop", true)
			break
	add_child(_son)
	rotation.y = PI * 0.5
	visible = false

static func _caja(s: Vector3, p: Vector3, c: Color, padre) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.position = p
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if padre != null:
		padre.add_child(mi)
	return mi

func llamar() -> bool:
	if estado != "lejos":
		return false
	veces += 1
	_ir("viene")
	return true

func _ir(e: String) -> void:
	estado = e
	t = 0.0
	_choque.collision_layer = 1 if e == "posado" else 0
	if e == "viene" and _son.stream != null:
		_son.play()
	elif e == "lejos":
		_son.stop()
		visible = false
	cambio.emit(e)

## s que faltan para que se pose (o para que se vaya, si ya está).
func falta() -> float:
	return maxf({"viene": VIENE_S, "posado": POSADO_S}.get(estado, 0.0) - t, 0.0)

func _process(dt: float) -> void:
	if estado == "lejos":
		return
	t += dt
	var b := base()
	var lejos := b + Vector3(150, 46, -110)
	var arriba := b + Vector3(0, 17, 0)
	match estado:
		"viene":
			var k := t / VIENE_S
			if k < 0.72:
				var u := k / 0.72
				global_position = lejos.lerp(arriba, 1.0 - pow(1.0 - u, 1.7))
				rotation = Vector3(0.10 * (1.0 - u), PI * 0.5 + (1.0 - u) * 0.7, 0)
			else:
				var u := smoothstep(0.0, 1.0, (k - 0.72) / 0.28)
				global_position = arriba.lerp(b, u) + Vector3(sin(t * 1.3), 0, cos(t * 1.1)) * 0.18 * (1.0 - u)
				rotation = Vector3(0, PI * 0.5, sin(t * 1.7) * 0.02 * (1.0 - u))
			if t >= VIENE_S:
				global_position = b
				rotation = Vector3(0, PI * 0.5, 0)
				_ir("posado")
		"posado":
			if t >= POSADO_S:
				_ir("se_va")
		"se_va":
			var u := t / SEVA_S
			global_position = b + Vector3(-60.0 * u * u * u, 26.0 * u * u, 70.0 * u * u * u)
			rotation = Vector3(-0.22 * u, PI * 0.5 - u * 0.8, 0)
			if t >= SEVA_S:
				_ir("lejos")
				return
	visible = torre.piso >= torre.plantas                      # sólo se dibuja desde la azotea (o llegando a ella)
	_giro += dt * 34.0
	_rotor.rotation.y = _giro
	_cola.rotation.x = _giro * 1.7
	if visible:
		for q in _mats:
			if q[1].on == null:
				MOD.de("heli").pedir(4)
				MOD.de("heli").recibir()
			elif q[0].get_shader_parameter("img") != q[1].on:
				q[0].set_shader_parameter("img", q[1].on)
	# de adentro del edificio se oye apagado: cada piso de por medio le saca volumen
	_son.volume_db = clampf(-3.5 * maxf(torre.plantas + 1 - torre.piso, 0.0), -30.0, 0.0) + (0.0 if torre.piso > torre.plantas else -5.0)
