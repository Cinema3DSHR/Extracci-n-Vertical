extends Node
## Capturas de los peores cuadros del auditor: tests/anim_audit_shot.tscn -- <carpeta> clip@segundos[@arma],...  (arma: m4a1 / m1911)
## Dos vistas por caso: de frente a 3/4 y desde arriba (para ver el brazo contra el pecho).
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var g = load("res://systems/core/anim_lab.gd").new()
	add_child(g)
	for i in 30:
		await get_tree().process_frame
	g._layer.visible = false
	for spec in args[1].split(","):
		var p: PackedStringArray = spec.split("@")
		var id := p[0]
		var t := float(p[1]) if p.size() > 1 else 0.5
		var wid := p[2] if p.size() > 2 else "m4a1"
		if id.begins_with("proc:"):
			g._select(id)
		else:
			g._fresh(wid)
			if wid == "m1911":
				g.actor.give_weapon("secondary", "m1911")
				g.actor.equip_now("secondary")
			g._select(id)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < int(t * 1000.0):
			g.target = g.actor.global_position + Vector3(0, 0.45 if g.actor.posture != "stand" or id.contains("prone") or id.contains("cwalk") else 0.95, 0)
			await get_tree().process_frame
		Engine.time_scale = 0.0                 # todo quieto (clip, procedimiento, transición al guardar) mientras se toman las vistas
		for v in [[200.0, 15.0, "a"], [180.0, 80.0, "b"], [270.0, 10.0, "c"]]:
			g.yaw = v[0]; g.pitch = v[1]; g.dist = 2.0
			for k in 3:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out.path_join("%s_%.2f_%s.png" % [id.replace(":", "_"), t, v[2]]))
		Engine.time_scale = 1.0
	get_tree().quit()
