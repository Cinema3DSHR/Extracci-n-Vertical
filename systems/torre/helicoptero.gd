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

func _ready() -> void:
	name = "Helicoptero"
	var m = MOD.de("heli") if MOD.hay("heli") else null
	if m != null and not m.orden_z.is_empty():
		for zid in m.orden_z:
			var z: Dictionary = m.zonas[zid]
			var mi := MeshInstance3D.new()
			mi.mesh = z.malla
			mi.material_override = PUERTA.material(z.on if z.on != null else z.on_b)
			mi.set_meta("no_tech", true)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_mats.append([mi.material_override, z])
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
	mi.set_meta("no_tech", true)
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
