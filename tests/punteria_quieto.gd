extends Node
## Tirador quieto apuntando a la cabeza / al ojo / a la pierna con varias armas: ¿dónde pega? Cuenta las zonas golpeadas.
## Uso: godot --headless --path . tests/punteria_quieto.tscn
var g: Game
var zones := {}
const TIROS := 6
var e: Actor

func _nuevo_enemigo() -> Actor:
	if e and is_instance_valid(e):
		e.queue_free()
	var n := Actor.new()
	n.character_id = "zapador"
	n.team = 1
	add_child(n)
	n.global_position = Vector3(50.0, 0.05, 0)
	n.facing = -1.0
	n.aim_dir = Vector2(-1, 0)
	n.add_to_group("enemies")
	return n

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _on_hit(_i: int, info: Dictionary) -> void:
	if OS.get_environment("DBG") != "":
		print("    impacto en ", info.get("point"), " zona ", info.get("zone", "(superficie)"))
	if info.has("zone"):
		zones[str(info.zone)] = int(zones.get(str(info.zone), 0)) + 1

func _ready() -> void:
	Settings.bullet_time = 0
	g = Game.new()
	add_child(g)
	await _wait(30)
	var p := g.player
	p.max_health = 100000.0
	p.health = 100000.0
	g.controller.set_physics_process(false)
	for en in g.tower.enemies:
		if is_instance_valid(en):
			for c in en.get_children():
				if c is BotBrain:
					c.set_physics_process(false)
			en.inp = ActorInput.new()
	e = g.tower.enemies[0]
	p.global_position = Vector3(45.5, 0.05, 0)
	p.facing = 1.0
	await _wait(5)
	Ballistics.instance.projectile_hit.connect(_on_hit)
	var failures := 0
	for wid in ["sniper_1", "sniper_2"]:
		p.give_weapon("primary", wid)
		p.equip("primary")
		await _wait(10)
		var w := p.weapon()
		w.mag = 1000
		for objetivo in ["cabeza", "pierna"]:
			zones.clear()
			for k in TIROS:
				e = _nuevo_enemigo()                 # un blanco vivo y asentado en cada tiro (los tiros a la cabeza matan)
				await _wait(40)
				await _wait(3)
				var bone := func(n: String) -> Vector3: return e.skel.global_transform * e.skel.get_bone_global_pose(e.skel.find_bone("mixamorig_" + n)).origin
				var tgt: Vector3 = bone.call("Head") + Vector3(0, 0.08, 0) if objetivo == "cabeza" else bone.call("LeftLeg")
				if OS.get_environment("DBG") != "":
					print("  z cabeza ", snapped(bone.call("Head").z, 0.001), " z cuello ", snapped(bone.call("Neck").z, 0.001), " cadera ", snapped(bone.call("Hips").z, 0.001), " ", e.character_id)
				tgt.z = 0.0
				for i in 20:                         # la boca del cañón se mueve al girar el arma: se re-apunta hasta asentarla
					var mz := w.muzzle_world()
					p.aim_dir = Vector2(tgt.x - mz.x, tgt.y - mz.y).normalized()
					p.velocity = Vector3.ZERO
					p._aim_still = 1.0
					p.recoil_angle = 0.0
					await get_tree().physics_frame
				p._shoot(w)
				await _wait(12)
			print("%s apuntando a %s → %s" % [wid, objetivo, zones])
			var esperado := "head" if objetivo == "cabeza" else "leg"
			var buenos := int(zones.get(esperado, 0)) + (int(zones.get("neck", 0)) if objetivo == "cabeza" else 0)
			if buenos < int(TIROS * 0.8):
				failures += 1
				print("FALLA: con el tirador quieto sólo %d/%d tiros fueron a %s" % [buenos, TIROS, esperado])
	print("==== puntería quieto: %d fallas ====" % failures)
	get_tree().quit(failures)
