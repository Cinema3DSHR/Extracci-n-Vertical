class_name Blood
extends Node3D
## LA SANGRE: la salpicadura del balazo (humo.gd), el agujero en la ropa (heridas_ropa.gd), lo que gotea de una herida abierta y el charco debajo del cuerpo.
## Las manchas del piso y las paredes —una sola malla para todas— son de systems/map/c90_blood.gd.

const Manchas := preload("res://systems/map/c90_blood.gd")
const HUMO := preload("res://systems/fx/humo.gd")
const HERIDAS := preload("res://systems/actor/heridas_ropa.gd")
const CHORROS := 8

static var instance: Blood
var muda := false                      ## la protección frenó la bala: ese tiro no salpica ni agujerea la ropa (c90_actor._armor_absorb)
var _em: Array[CPUParticles3D] = []
var _em_i := 0

func _ready() -> void:
	instance = self
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.0, 0.03)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gota := SphereMesh.new()
	gota.radius = 0.016
	gota.height = 0.032
	gota.radial_segments = 6
	gota.rings = 3
	gota.material = m
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 1.0))
	curva.add_point(Vector2(0.8, 0.85))
	curva.add_point(Vector2(1.0, 0.0))
	for i in CHORROS:
		var p := CPUParticles3D.new()
		p.mesh = gota
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.85
		p.lifetime = 1.3
		p.local_coords = false
		p.gravity = Vector3(0, -9.8, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.8
		p.scale_amount_curve = curva
		p.particle_flag_align_y = true        # la gota se estira hacia donde vuela
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_em.append(p)
	Manchas._material()                       # la textura se dibuja acá, detrás de la pantalla de carga

func _exit_tree() -> void:
	if instance == self:
		instance = null

## El balazo: niebla roja. Pegado a la cámara (te dieron a vos) no se dibuja: taparía la pantalla.
func spray(point: Vector3, dir: Vector3, through: bool, power := 1.0) -> void:
	if muda:
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(point) < 1.0:
		return
	HUMO.sangre(point, dir, through, power)

func wound(a: Actor, bone: String, point: Vector3, dir: Vector3, power: float, through := false, wound_k := 1.0) -> void:
	if not muda:
		HERIDAS.poner(a, bone, point, dir, clampf((0.055 + 0.022 * power) * minf(wound_k, 1.6), 0.06, 0.15), through)

## Gotas que saltan de una herida y manchan donde caen: `amount` 0..1, `speed` m/s.
## Si no lo estás viendo (`se_ve` = false), sólo queda la mancha: es el rastro.
func drops(point: Vector3, dir: Vector3, amount: float, speed: float, spread := 22.0, se_ve := true) -> void:
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.DOWN
	if se_ve:
		var p := _em[_em_i]
		_em_i = (_em_i + 1) % CHORROS
		var n := maxi(3, int(60.0 * amount * Settings.level_mult(maxi(Settings.particles, 1))))
		if p.amount != n:
			p.amount = n
		p.direction = d
		p.spread = spread
		p.initial_velocity_min = speed * 0.5
		p.initial_velocity_max = speed
		p.global_position = point
		p.restart()
		p.emitting = true
	var space := get_world_3d().direct_space_state
	for i in (2 if amount > 0.3 else 1):
		var v := (d * randf_range(speed * 0.4, speed)).rotated(Vector3.UP, deg_to_rad(randf_range(-spread, spread)))
		var pos := point
		for s in 8:
			var nxt := pos + v * 0.1
			v.y -= 0.98
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos, nxt, 1 | 16))
			if not h.is_empty():
				Manchas.mancha(self, h.position, h.normal, randf_range(0.10, 0.25) * (0.7 + amount))
				break
			pos = nxt

## (pantalla de carga) Una gota y una mancha de cada clase, a la vista de la cámara; después se borran.
func calentar(p: Vector3) -> void:
	HERIDAS.dibujos()
	_em[0].global_position = p
	_em[0].restart()
	_em[0].emitting = true
	Manchas.calentar(self, p)

func enfriar() -> Array:
	Manchas.clear()
	return _em

## Charco que crece debajo del cuerpo ya caído.
func charco(pos: Vector3) -> void:
	Manchas.charco(self, pos)

## Una herida abierta que sigue al hueso. arterial = un chorro por latido, más débil cuanto menos vida queda; si no, gotea.
class BleedSource extends BoneAttachment3D:
	var actor: Actor
	var arterial := false
	var rate := 1.0                    ## vida por segundo (da la intensidad)
	var _dir := Vector3.RIGHT
	var _falta := 0.0
	var marker: Node3D
	func setup(a: Actor, bone: String, world_point: Vector3, dir: Vector3) -> void:
		actor = a
		bone_name = bone
		a.skel.add_child(self)
		marker = Node3D.new()
		add_child(marker)
		marker.global_position = world_point
		_dir = global_basis.inverse() * dir.normalized()
	func _process(delta: float) -> void:
		_falta -= delta
		if _falta > 0.0 or Blood.instance == null or not is_instance_valid(actor):
			return
		var p := marker.global_position
		var d := (global_basis * _dir).normalized()
		if arterial and not actor.is_dead():
			var hp_k := clampf(actor.health / maxf(actor.max_health, 1.0), 0.05, 1.0)
			_falta = 60.0 / lerpf(140.0, 75.0, hp_k)
			var pressure := clampf(rate / 5.0, 0.4, 1.6) * lerpf(0.35, 1.0, hp_k)
			Blood.instance.drops(p, (d + Vector3.UP * 0.25).normalized(), 0.35 * pressure, 2.2 + 3.2 * pressure, 10.0, actor.visible)
		else:
			_falta = clampf(1.2 / maxf(rate, 0.2), 0.12, 1.5)
			Blood.instance.drops(p, Vector3.DOWN + d * 0.15, 0.08 + minf(rate, 3.0) * 0.04, 0.4, 25.0, actor.visible)
