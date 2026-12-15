extends "res://systems/interaction/c90_door.gd"
## PUERTA VIVA de la Hacienda: la misma puerta de C90 (abrir con la mano, patada, volar) pero la hoja se mueve con INERCIA en vez
## de una animación fija, así responde a CÓMO se la abre:
##   · empujarla caminando: el cuerpo del operador la va abriendo (más rápido, más se abre); al frenar, la hoja sigue un poco y se detiene;
##   · con la mano: un empujón medido, se abre ~90° y se queda;
##   · patada: sale a ~650°/s, golpea contra el tope (105°), rebota y queda entornada; aturde a quien esté detrás (como en C90);
##   · cerrar: se lleva hacia el marco y se traba sola al llegar.
## Se ve con la RED DE LUZ del render (hacienda_luz.gd): la hoja oscura en un pasillo negro, roja junto a una baliza, y debajo una
## sombra suave que gira con la hoja y sólo se nota donde hay luz. Sin luces ni sombras del motor. Una malla + una mancha por hoja.
## Sin class_name (paquete de código).

const Luz := preload("res://systems/map/hacienda_luz.gd")
const STOP := 105.0           ## tope (grados): el marco / la pared
const FRICTION := 260.0       ## frenado de la bisagra (grados/s²)
const BOUNCE := 0.3           ## rebote contra el tope
const HAND := 225.0           ## empujón con la mano (grados/s): v²/2f ≈ 97°
const KICK := 650.0
const PUSH_GAIN := 95.0       ## grados/s por m/s del cuerpo que empuja

var vel := 0.0
var closing := false
var color := Color(0.42, 0.31, 0.22)
var shadow: MeshInstance3D

## estado inicial del JSON del mapa (puertas[i]): cerrada / entreabierta / abierta, ángulo y lado.
func setup_from(p: Dictionary, center: Vector3, w: float, rot_deg: float) -> void:
	setup(center, w, rot_deg, 2.05)
	match str(p.get("material", "madera")):
		"acero":
			color = Color(0.36, 0.38, 0.4)
			leaf.set_meta("surface", "metal")
		_:
			color = Color(0.42, 0.31, 0.22)
	for c in leaf.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			mi.material_override = Luz.material(color if mi.mesh is BoxMesh else Color(0.6, 0.56, 0.45))
			mi.set_meta("no_tech", true)
	shadow = MeshInstance3D.new()
	shadow.name = "Sombra"
	var q := PlaneMesh.new()
	q.size = Vector2(w, 0.9)
	shadow.mesh = q
	shadow.position = Vector3(w * 0.5, 0.012, 0.0)
	shadow.material_override = Luz.shadow_material()
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.set_meta("no_tech", true)
	leaf.add_child(shadow)
	_set_angle(float(p.get("angulo", 0.0)) * float(p.get("lado", 1)))

func _set_angle(a: float) -> void:
	angle = clampf(a, -STOP, STOP)
	leaf.rotation.y = deg_to_rad(angle)

## +1 si pos está del lado +z de la hoja (marco de la bisagra, sin girar).
func _side(pos: Vector3) -> float:
	return 1.0 if hinge.global_basis.z.dot(pos - hinge.global_position) > 0.0 else -1.0

## Girar +θ lleva la punta de la hoja hacia −z de la bisagra: para alejarla de quien está en +z hay que girar en +.
func swing(actor: Node3D, violent: bool) -> void:
	if destroyed:
		return
	if locked and not violent:
		super.swing(actor, false)
		return
	locked = false
	closing = false
	var s := _side(actor.global_position)
	vel = s * (KICK if violent else HAND)
	if violent:
		Sfx.play("impact_wood", handle_world(), 4.0, 0.7, 25.0, actor)
		var behind := hinge.global_position - hinge.global_basis.z * s * 0.9 + hinge.global_basis.x * width * 0.5
		for a in actor.get_tree().get_nodes_in_group("actors"):
			if a != actor and (a as Node3D).global_position.distance_to(behind) < 1.2 and a.has_method("stun"):
				a.stun(1.5)
				if a.has_method("take_damage"):
					a.take_damage({"damage": 12.0, "type": "punch", "zone": "torso", "dir": -hinge.global_basis.z * s, "shooter": actor, "force": 3.0})
	else:
		Sfx.play("impact_wood", handle_world(), -14.0, 1.4, 4.0, actor)

func can_use(_actor: Actor) -> bool:
	return not destroyed

func use(actor: Actor) -> void:
	if is_open():
		_rotate_to(0.0, 0.5)
		return
	super.use(actor)

## Compatibilidad con c90_door (cerrar desde use): en vez de animar, empuja la hoja hacia el ángulo pedido.
func _rotate_to(deg: float, _secs: float) -> void:
	closing = absf(deg) < 1.0
	var need := sqrt(2.0 * FRICTION * absf(deg - angle)) + 25.0
	vel = signf(deg - angle) * need

func _physics_process(dt: float) -> void:
	if destroyed or leaf == null:
		return
	_body_push(dt)
	if vel == 0.0:
		return
	var a := angle + vel * dt
	if closing and signf(a) != signf(angle) and angle != 0.0:
		vel = 0.0
		closing = false
		_set_angle(0.0)
		Sfx.play("impact_wood", handle_world(), -10.0, 1.6, 6.0, self)
		return
	if absf(a) >= STOP:
		a = signf(a) * STOP
		if absf(vel) > 200.0:
			Sfx.play("impact_wood", handle_world(), -2.0, 0.9, 12.0, self)
		vel = -vel * BOUNCE
	_set_angle(a)
	var dv := FRICTION * dt
	vel = 0.0 if absf(vel) <= dv else vel - signf(vel) * dv

## Un cuerpo que camina contra la hoja la empuja: torque según la velocidad hacia la hoja y la palanca (lejos de la bisagra abre más fácil).
func _body_push(_dt: float) -> void:
	for n in get_tree().get_nodes_in_group("actors"):
		var b := n as CharacterBody3D
		if b == null:
			continue
		var lp := leaf.global_transform.affine_inverse() * b.global_position
		if lp.x < -0.1 or lp.x > width + 0.25 or absf(lp.z) > 0.42:
			continue
		var nrm := leaf.global_basis.z.normalized() * signf(lp.z)        # de la hoja hacia el cuerpo
		var toward := -_intent(b).dot(nrm)                                 # m/s yendo contra la hoja
		if toward < 0.15:
			continue
		var lever := clampf(lp.x / width, 0.25, 1.0)
		var want := signf(lp.z) * toward * PUSH_GAIN * (0.6 + lever)
		closing = false
		if absf(want) > absf(vel) or signf(want) != signf(vel):
			vel = want

## Velocidad que el cuerpo QUIERE llevar (el choque con la hoja le anula la real): dirección del joystick × velocidad de marcha.
static func _intent(b: CharacterBody3D) -> Vector3:
	var i = b.get("inp")
	var st = b.get("speed_target")
	if i != null and st != null and i.move.length() > 0.01:
		return Vector3(i.move.x, 0.0, -i.move.y).normalized() * float(st)
	return b.velocity
