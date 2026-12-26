extends Node
## Cuántas balas de fusil aguanta un operador según la zona (con el daño real del juego). godot --headless --path . tests/dano.tscn
const ActorS := preload("res://systems/actor/c90_actor.gd")
func _ready() -> void:
	await get_tree().process_frame
	for zona in [["torso", "mixamorig_Spine2"], ["head", "mixamorig_Head"], ["arm", "mixamorig_LeftArm"], ["leg", "mixamorig_LeftUpLeg"]]:
		var r := []
		for rep in 5:
			var a = ActorS.new()
			a.character_id = "oliver"
			a.team = 2
			a.max_health = 100.0
			add_child(a)
			await get_tree().physics_frame
			var n := 0
			while a.state != Actor.State.DEAD and n < 40:
				n += 1
				a.take_damage({"type": "bullet", "kind": "bullet", "zone": zona[0], "bone": zona[1], "damage": 30.0, "dir": Vector3(0, 0, -1), "point": a.global_position + Vector3(0, 1.3, 0.15), "penetration": 2.0, "normal": Vector3(0, 0, 1)})
			r.append(n)
			a.queue_free()
			await get_tree().physics_frame
		print("DAÑO ", zona[0], " balas de 30 para abatir: ", r)
	get_tree().quit()
