class_name Explosion
extends RefCounted
## UNA EXPLOSIÓN (granada de fragmentación, carga de una puerta): hiere y empuja a todos los que estén cerca, cada vez menos con la distancia y la cuarta parte
## si hay una pared en el medio; bajo techo pega un cuarto más. Rompe los vidrios. La llamarada, el humo y los cascotes salen de los grupos fijos de
## systems/fx/humo.gd: ni luces ni mallas nuevas. Humo, aturdidora e incendiaria: systems/fx/granadas.gd. Cifras: data/explosives.json.
const HUMO := preload("res://systems/fx/humo.gd")
const VIDRIOS := preload("res://systems/torre/vidrios.gd")

static var _defs := {}
static func defs() -> Dictionary:
	if _defs.is_empty():
		_defs = JSON.parse_string(FileAccess.get_file_as_string("res://data/explosives.json"))
	return _defs

static func spawn(parent: Node, kind: String, pos: Vector3, by: Node = null) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var d: Dictionary = defs()[kind]
	var radius := float(d.radius)
	var tree := parent.get_tree()
	var space: PhysicsDirectSpaceState3D = parent.get_viewport().world_3d.direct_space_state
	Sfx.play("explosion", pos, 6.0, randf_range(0.9, 1.05), float(d.noise), by)
	efecto(pos, 1.0)
	var yo := tree.get_first_node_in_group("player") as Node3D
	if yo:
		TimeFx.shake(float(d.shake) * clampf(1.0 - yo.global_position.distance_to(pos) / 25.0, 0.0, 1.0))
	for a: Actor in tree.get_nodes_in_group("actors"):
		var pecho := a.global_position + Vector3.UP * 1.1
		var dist := pecho.distance_to(pos)
		if a.is_dead() or dist > radius:
			continue
		var k := pow(1.0 - dist / radius, 1.5)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.2, pecho, 1 | 16)).is_empty():
			k *= 0.25
		var dir := (pecho - pos).normalized()
		a.take_damage({"damage": float(d.damage) * k * 1.25, "type": "blast", "zone": "torso", "bone": "mixamorig_Spine1",
			"point": pecho - dir * 0.2, "dir": dir, "shooter": by, "explosion": kind, "distance": dist, "radius": radius, "closed": true})
		if not a.is_dead():
			a.velocity += Vector3(dir.x, 0.0, dir.z).normalized() * float(d.impulse) * k * 0.6
	if VIDRIOS.yo != null:
		VIDRIOS.yo.onda(pos, radius + 2.0, by)

## Cómo se ve (tam 1 = granada).
static func efecto(p: Vector3, tam: float) -> void:
	HUMO.destello(p + Vector3.UP * 0.3, 3.0 * tam)
	for i in 5:
		var a := i * 1.2566 + randf() * 0.6
		HUMO.llama(p + Vector3(cos(a), 0.35, sin(a)) * 0.35 * tam, Vector3(cos(a), 1.1, sin(a)).normalized(), randf_range(3.0, 4.2) * tam, randf_range(0.24, 0.40))
	HUMO.pega("hormigon", p, Vector3.UP, 3.2 * tam)
	HUMO.pega("yeso", p + Vector3.UP * 0.2, Vector3.UP, 2.8 * tam)
	HUMO.pega("ropa", p + Vector3.UP * 0.5, Vector3.UP, 3.6 * tam)
