extends Interactable
## PUERTA VIVA (vista cenital): hoja con bisagra, colisión y material simple (sin luces del motor). Se abre de tres formas
## (docs/CQB_REGLAS.md · entradas manual, mecánica/patada, balística y explosiva):
##   USAR  → c90_actor.door_open: la mano izquierda empuja el picaporte, el fusil sigue apuntando a la abertura.
##   GOLPE → c90_actor.door_kick: patada con el fusil en las manos; la hoja se abre de golpe y aturde a quien esté detrás.
##   VOLAR → c90_actor.door_breach: C4 en la cerradura (o escopeta a quemarropa); la hoja vuela.
## Trabada (locked) = a mano no abre: hay que patearla o volarla.
## En el mapa C90 prerenderizado las hojas están PINTADAS en el render (abiertas): para usar puertas vivas ahí hay que volver a renderizar
## los mosaicos sin las hojas (ver docs/ANIMACIONES_OPERADOR.md → «Puertas en C90»). Sin class_name (paquete de código).

var width := 0.95
var height := 2.05
var locked := false
var angle := 0.0                       ## grados (0 = cerrada)
var destroyed := false
var hinge: Node3D
var leaf: StaticBody3D
var _tw: Tween
var _charge: Node3D

func _init() -> void:
	prompt = "Abrir"
	radius = 1.1

func _ready() -> void:
	super._ready()
	add_to_group("c90_doors")

## Arma la puerta: centro del vano (piso), ancho, rumbo del vano en grados (0 = la hoja a lo largo de +X).
func setup(center: Vector3, w := 0.95, rot_deg := 0.0, h := 2.05) -> void:
	width = w
	height = h
	global_position = center + Vector3(0, 1.0, 0)
	hinge = Node3D.new()
	hinge.name = "Bisagra"
	hinge.top_level = true
	add_child(hinge)
	var basis := Basis(Vector3.UP, deg_to_rad(rot_deg))
	hinge.global_transform = Transform3D(basis, center - basis.x * (w * 0.5))
	leaf = StaticBody3D.new()
	leaf.name = "Hoja"
	leaf.collision_layer = 1
	leaf.collision_mask = 0
	leaf.set_meta("surface", "wood")
	hinge.add_child(leaf)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, 0.045)
	cs.shape = bs
	cs.position = Vector3(w * 0.5, h * 0.5, 0)
	leaf.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	mi.position = cs.position
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.55, 0.4, 0.27)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.add_child(mi)
	var knob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.06
	knob.mesh = sm
	knob.position = Vector3(w - 0.08, 1.0, 0.04)
	var km := m.duplicate() as StandardMaterial3D
	km.albedo_color = Color(0.75, 0.7, 0.55)
	knob.material_override = km
	leaf.add_child(knob)

func is_open() -> bool:
	return absf(angle) > 20.0 or destroyed

func can_use(_actor: Actor) -> bool:
	return not destroyed and (_tw == null or not _tw.is_running())

func can_kick() -> bool:
	return not destroyed and not is_open()

func prompt_for(_actor: Actor) -> String:
	return "Cerrar" if is_open() else ("Abrir (trabada)" if locked else "Abrir")

func use(actor: Actor) -> void:
	if is_open():
		_rotate_to(0.0, 0.5)
		return
	if actor.has_method("door_open"):
		actor.door_open(self)
	else:
		swing(actor, false)

func handle_world() -> Vector3:
	return hinge.global_transform * Vector3(width - 0.08, 1.0, 0.0)

## Hacia dónde se empuja la hoja visto desde pos (normal del vano, del lado contrario a quien empuja).
func push_dir_from(pos: Vector3) -> Vector3:
	var n := hinge.global_basis.z.normalized()
	return -n if n.dot(pos - hinge.global_position) > 0.0 else n

## Abre alejándose de quien la empuja. violent = patada / cerradura volada: rápido, golpea y aturde a quien esté detrás.
func swing(actor: Node3D, violent: bool) -> void:
	if destroyed:
		return
	if locked and not violent:
		Sfx.play("impact_wood", handle_world(), -6.0, 1.3, 6.0, actor)
		if actor and actor.get("is_player"):
			actor.get_tree().call_group("hud", "toast", "Trabada: patealá (GOLPE) o volala")
		return
	locked = false
	var side := 1.0 if hinge.global_basis.z.dot(actor.global_position - hinge.global_position) > 0.0 else -1.0
	_rotate_to(-side * 100.0 if violent else -side * 95.0, 0.16 if violent else 0.7)
	if violent:
		Sfx.play("impact_wood", handle_world(), 4.0, 0.7, 25.0, actor)
		var behind := hinge.global_position - hinge.global_basis.z * side * 0.9 + hinge.global_basis.x * width * 0.5
		for a in actor.get_tree().get_nodes_in_group("actors"):
			if a != actor and (a as Node3D).global_position.distance_to(behind) < 1.2 and a.has_method("stun"):
				a.stun(1.5)
				if a.has_method("take_damage"):
					a.take_damage({"damage": 12.0, "type": "punch", "zone": "torso", "dir": -hinge.global_basis.z * side, "shooter": actor, "force": 3.0})

func _rotate_to(deg: float, secs: float) -> void:
	if _tw and _tw.is_running():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(func(x: float):
		angle = x
		leaf.rotation.y = deg_to_rad(angle), angle, deg, secs).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

## Carga explosiva pegada a la cerradura (se ve) que detona sola a los 3 s.
func plant_charge(actor: Node3D) -> void:
	if destroyed or _charge:
		return
	_charge = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.08, 0.05)
	(_charge as MeshInstance3D).mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.75, 0.72, 0.55)
	(_charge as MeshInstance3D).material_override = m
	leaf.add_child(_charge)
	_charge.position = Vector3(width - 0.16, 1.0, 0.05 * (1.0 if hinge.global_basis.z.dot(actor.global_position - hinge.global_position) > 0.0 else -1.0))
	Sfx.play("grenade_pin", handle_world(), -4.0, 1.0, 4.0, actor)
	get_tree().create_timer(3.0).timeout.connect(func(): blow(actor, true))

## Volar: con explosivo la hoja sale despedida y queda tirada; sin explosivo (escopeta) sólo se rompe la cerradura y se abre de golpe.
func blow(actor: Node3D, explosive: bool) -> void:
	if destroyed:
		return
	if not explosive:
		locked = false
		swing(actor, true)
		return
	destroyed = true
	var side := 1.0 if hinge.global_basis.z.dot(actor.global_position - hinge.global_position) > 0.0 else -1.0
	Explosion.spawn(get_parent(), "c4", handle_world(), actor)
	for c in leaf.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = true
	var fly := -hinge.global_basis.z * side
	var to := hinge.global_position + fly * 2.2 + hinge.global_basis.x * width * 0.5
	var tw := create_tween()
	tw.tween_property(hinge, "global_position", Vector3(to.x, 0.03, to.z), 0.35).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(leaf, "rotation", Vector3(-PI * 0.5 * side, randf_range(-0.6, 0.6), 0.0), 0.35)
