class_name ExploreCrate
extends Node3D
## Caja de suministros: se abre con USAR (se levanta la tapa) y deja munición, botiquín, granadas o un arma alrededor.

var contents: Array = ["ammo", "medkit"]      ## tipos de ExplorePickup; "weapon:id" para un arma
var _open := false
var _lid: Node3D

func _ready() -> void:
	add_to_group("explore_use")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "wood")
	body.set_meta("thickness_cm", 5.0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.0, 0.6, 0.6)
	cs.shape = bs
	cs.position.y = 0.3
	body.add_child(cs)
	add_child(body)
	add_child(ExploreMap.box_mesh(Vector3(1.0, 0.5, 0.6), Color(0.43, 0.50, 0.36), Vector3(0, 0.25, 0)))
	add_child(ExploreMap.box_mesh(Vector3(1.04, 0.05, 0.64), Color(0.95, 0.80, 0.30), Vector3(0, 0.3, 0)))
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.5, -0.3)
	add_child(_lid)
	_lid.add_child(ExploreMap.box_mesh(Vector3(1.0, 0.1, 0.6), Color(0.38, 0.45, 0.32), Vector3(0, 0.05, 0.3)))

func can_use() -> bool:
	return not _open

func label() -> String:
	return "Caja de suministros"

func use(who: Node) -> void:
	if _open:
		return
	_open = true
	remove_from_group("explore_use")
	Sfx.play("lid_open", global_position, -2.0, 1.0, 5.0, who)
	var tw := create_tween()
	tw.tween_property(_lid, "rotation_degrees:x", -110.0, 0.35)
	var i := 0
	for c in contents:
		var s := str(c)
		var pos := global_position + Vector3(-0.4 + 0.4 * i, 0.55, 0.0) + Vector3(0, 0, 0.55)
		if s.begins_with("weapon:"):
			ExplorePickup.make(get_parent(), "weapon", pos, s.get_slice(":", 1))
		else:
			ExplorePickup.make(get_parent(), s, pos)
		i += 1
