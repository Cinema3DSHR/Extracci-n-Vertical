class_name Grenade
extends RigidBody3D
## UNA GRANADA EN EL AIRE: vuela, rebota con su sonido y, cuando se le acaba la mecha, revienta. La de fragmentación, con Explosion; humo, aturdidora e
## incendiaria, con systems/fx/granadas.gd (que le saca esta mecha y le pone la suya). El modelo es el mismo que se ve en la mano.
const EQUIPO := preload("res://systems/actor/equipo.gd")
const GRANADAS := preload("res://systems/fx/granadas.gd")

var kind := "frag"
var fuse := 2.5
var thrower: Node
var _t := 0.0
var _rebote := 0.0

## giro y luz: cómo estaba en la mano y la luz de la sala que tenía.
static func spawn(parent: Node, tipo: String, pos: Vector3, vel: Vector3, by: Node, giro := Basis(), luz = null) -> Grenade:
	var g := Grenade.new()
	g.kind = tipo
	g.thrower = by
	g.fuse = float(Explosion.defs()[tipo].fuse)
	parent.add_child(g)
	g.global_position = pos
	g.linear_velocity = vel
	g.angular_velocity = Vector3(vel.x, 0.0, vel.z).normalized().cross(Vector3.UP) * -10.0
	var o := EQUIPO.objeto("g_" + tipo) as MeshInstance3D
	if o:
		g.add_child(o)
		o.transform = Transform3D(giro, -(giro * o.mesh.get_aabb().get_center()))
		if luz != null:
			o.set_instance_shader_parameter("luz_sala", luz)
	GRANADAS.armar(g, tipo, by)
	return g

func _ready() -> void:
	add_to_group("granadas")
	mass = 0.4
	collision_layer = 64
	collision_mask = 1 | 8 | 16
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	var pm := PhysicsMaterial.new()
	pm.bounce = float(Explosion.defs()[kind].bounce)
	pm.friction = 0.8
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.05
	cs.shape = s
	add_child(cs)
	body_entered.connect(func(_b):
		if _t - _rebote > 0.12 and linear_velocity.length() > 1.0:
			_rebote = _t
			Sfx.play("grenade_bounce", global_position, -4.0, randf_range(0.9, 1.1), 6.0, thrower))

func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= fuse:
		set_physics_process(false)
		Explosion.spawn(get_parent(), kind, global_position, thrower if is_instance_valid(thrower) else null)
		queue_free()

## Puntos del arco previsto (para la pantalla mientras se mantiene el botón de granada).
static func arc_points(from: Vector3, vel: Vector3, steps := 24, dt := 0.06) -> PackedVector3Array:
	var out := PackedVector3Array()
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	for i in steps:
		out.append(from)
		vel.y -= g * dt
		from += vel * dt
	return out
