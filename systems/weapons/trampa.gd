extends Node3D
## TRAMPA CON CABLE (especialidad TRAMPERO, jugador y rivales): una carga chica en el piso con un cable que cruza el paso. Salta con el que lo cruza caminando o
## corriendo; agachado se lo pasa por arriba sin tocarlo. En una puerta se acomoda sola, cruzada en el paso. Los del mismo grupo saben dónde está. Una lucecita la delata: verde la tuya, roja la ajena.
## No usa cuerpos ni áreas: mira diez veces por segundo quién anda cerca. Sin class_name (paquete de código).

const EQUIPO := preload("res://systems/actor/equipo.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const ANCHO := 1.05                 ## m de cable para cada lado
const FONDO := 0.42                 ## m para adelante y para atrás
const ARMA_S := 1.6                 ## s hasta que queda lista
const DURA := 300.0
const RADIO := 3.1
const DANO := 125.0

static var puestas: Array = []

var de                              ## quién la puso
var equipo := 0
var lista := 0.0
var vida := DURA
var _t := 0.0
var _luz: MeshInstance3D
var _izq := ANCHO
var _der := ANCHO
var _pasan := {}                    ## los que la vieron y la esquivan
static var _m_luz := {}

## Delante de `a`, en el piso. Devuelve "" o por qué no se pudo.
static func poner(a) -> String:
	var fw: Vector3 = a.aim_world()
	var pecho: Vector3 = a.global_position + Vector3(0, 0.8, 0)
	var sp: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	var p := pecho + fw * 0.75
	var u := _puerta(a, fw)
	if not u.is_empty():
		p = Vector3(u[0].x, pecho.y, u[0].z)
		fw = u[1]
	elif not sp.intersect_ray(PhysicsRayQueryParameters3D.create(pecho, p + fw * 0.15, 1 | 16)).is_empty():
		return "No hay lugar para la trampa"
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -1.5, 0), 1 | 16))
	if h.is_empty() or (h.normal as Vector3).y < 0.8:
		return "Ahí no se puede apoyar"
	var t = load("res://systems/weapons/trampa.gd").new()
	t.de = a
	t.equipo = a.team
	a.get_parent().add_child(t)
	t.global_position = h.position
	t.global_basis = Basis.looking_at(fw, Vector3.UP)
	t._armar(sp)
	a.mej.trampas = a.mej.trampas.filter(func(q): return is_instance_valid(q) and not q.is_queued_for_deletion())
	while a.mej.trampas.size() >= ESP.trampas(a.mej.n):
		var v = a.mej.trampas.pop_front()
		v.queue_free()
	a.mej.trampas.append(t)
	return ""

## La puerta que tiene adelante (a menos de 2 m): [dónde va la trampa, para dónde mira]. Queda 40 cm de este lado del marco y centrada; [] = ninguna.
static func _puerta(a, fw: Vector3) -> Array:
	var m = a.get_tree().get_first_node_in_group("mapa")
	if m == null or not m.has_method("inst_en"):
		return []
	var mejor := []
	var cerca := 2.0
	for s in m.planta(m.piso_en(a.global_position)):
		for v in s.vivas:
			var d: Vector3 = v.p - a.global_position
			if absf(d.y) > 1.2:
				continue
			d.y = 0.0
			if d.length() < cerca and (d.length() < 0.6 or d.normalized().dot(fw) > 0.6):
				cerca = d.length()
				var n := Vector3.BACK if str(v.ori) == "h" else Vector3.RIGHT      # la que cruza la hoja
				if n.dot(d) < 0.0:
					n = -n
				mejor = [v.p - n * 0.4, n]
	return mejor

func _enter_tree() -> void:
	puestas.append(self)
func _exit_tree() -> void:
	puestas.erase(self)

func _armar(sp: PhysicsDirectSpaceState3D) -> void:
	var o := EQUIPO.objeto("mine")
	if o != null:
		add_child(o)
		var b := o.mesh.get_aabb()
		o.position = Vector3(-b.get_center().x, -b.position.y, -b.get_center().z)
		var l = _luz_de(de)
		if l != null:
			o.set_instance_shader_parameter("luz_sala", l)
	# el cable llega hasta la pared si está cerca
	var c := global_position + Vector3(0, 0.14, 0)
	for s in [-1.0, 1.0]:
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + global_basis.x * s * ANCHO, 1 | 16))
		if not h.is_empty():
			if s < 0.0: _izq = c.distance_to(h.position)
			else: _der = c.distance_to(h.position)
	var ca := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(_izq + _der, 0.004, 0.004)
	ca.mesh = m
	ca.position = Vector3((_der - _izq) * 0.5, 0.14, 0)
	ca.material_override = _mat(Color(0.34, 0.35, 0.33))
	ca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ca)
	_luz = MeshInstance3D.new()
	var q := SphereMesh.new()
	q.radius = 0.012
	q.height = 0.024
	q.radial_segments = 6
	q.rings = 3
	_luz.mesh = q
	_luz.position = Vector3(0, 0.12, 0.0)
	_luz.material_override = _mat(Color(0.35, 1.0, 0.45) if _mia() else Color(1.0, 0.18, 0.12))
	_luz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_luz)

static func _mat(c: Color) -> StandardMaterial3D:
	if not _m_luz.has(c):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		_m_luz[c] = m
	return _m_luz[c]

static func _luz_de(a) -> Variant:
	if a.skel != null:
		for n in a.skel.get_children():
			if n is GeometryInstance3D and (n as GeometryInstance3D).get_instance_shader_parameter("luz_sala") != null:
				return (n as GeometryInstance3D).get_instance_shader_parameter("luz_sala")
	return null

func _mia() -> bool:
	return is_instance_valid(de) and de.is_player or (SHOTS.oyente != null and is_instance_valid(SHOTS.oyente) and equipo != 0 and SHOTS.oyente.team == equipo)

func _process(dt: float) -> void:
	vida -= dt
	if vida <= 0.0 or not is_instance_valid(de):
		queue_free()
		return
	lista += dt
	if _luz:
		_luz.visible = lista >= ARMA_S and fmod(lista, 1.1) < 0.16 or lista < ARMA_S and fmod(lista, 0.2) < 0.1
	_t -= dt
	if _t > 0.0 or lista < ARMA_S:
		return
	_t = 0.1
	for a in get_tree().get_nodes_in_group("actors"):
		if a == de or not is_instance_valid(a) or a.is_dead() or (equipo != 0 and a.team == equipo):
			continue
		var d: Vector3 = a.global_position - global_position
		if absf(d.y) > 0.9 or d.length_squared() > 9.0:
			continue
		if not a.is_player and not _pasan.has(a):                 # un rival a veces la ve a tiempo: más, cuanto más sabe
			_pasan[a] = randf() < 0.05 + 0.03 * (a.mej.n if a.mej.esp in ["trampero", "radar", "escucha"] else a.mej.n * 0.4)
		if _pasan.get(a, false):
			continue
		var x := d.dot(global_basis.x)
		if x < -_izq - 0.15 or x > _der + 0.15 or absf(d.dot(global_basis.z)) > FONDO:
			continue
		if a.crouching or not ESP.se_mueve(a, 0.3):
			continue
		explota()
		return

func explota() -> void:
	if is_queued_for_deletion():
		return
	var p := global_position + Vector3(0, 0.25, 0)
	NoiseBus.emit_noise(p, 48.0, de)
	SHOTS._explota(get_tree(), p, Vector3.UP, RADIO, DANO, de, "trampa")
	queue_free()
