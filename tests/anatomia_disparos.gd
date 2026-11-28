extends Node
## Disparos de prueba sobre la anatomía (SIN cámara lenta): qué se rompe, cuántas esquirlas de hueso salen, si la hemorragia
## es pulsátil (arteria / corazón) y una foto de rayos X de cada herida. Sirve para las tres anatomías.
## Uso: xvfb-run -a godot --path . --rendering-driver opengl3 tests/anatomia_disparos.tscn -- <carpeta> <1|2|3> <0|5>
## (dos tandas: 0 = tiros 1-5, 5 = tiros 6-9 + desmembramiento)

var out := "user://disparos"
var g: Game

const ARMAS := {
	"pistola": {"damage": 30.0, "penetration": 4.0},
	"fusil": {"damage": 45.0, "penetration": 8.0},
	"francotirador": {"damage": 110.0, "penetration": 14.0},
}
## nombre, grupo al que se apunta (comienzo de la etiqueta), zona, hueso Mixamo, arma
const TIROS := [
	["boca", "dientes", "head", "Head", "fusil"],
	["boca_franco", "dientes", "head", "Head", "francotirador"],
	["ojo", "ojo izq", "head", "Head", "pistola"],
	["craneo", "cráneo", "head", "Head", "fusil"],
	["corazon", "corazón", "torso", "Spine2", "fusil"],
	["costillas", "costillas izq", "torso", "Spine2", "pistola"],
	["brazo_arteria", "húmero izq", "arm", "LeftArm", "fusil"],
	["muslo", "fémur izq", "leg", "LeftUpLeg", "francotirador"],
	["pelvis", "pelvis", "pelvis", "Hips", "fusil"],
]

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var ver := int(a[1]) if a.size() > 1 else 1
	DirAccess.make_dir_recursive_absolute(out)
	Settings.anatomy = ver
	AnatomyBody.use_version(ver)
	Settings.bullet_time = 0
	Settings.xray = 2
	seed(5)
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
	p.global_position = Vector3(40.0, 0.05, 0)
	var report := []
	var idx := 0
	# tanda: con 5 enemigos, cada tanda usa enemigos sin estrenar (uno muerto no sirve para el tiro siguiente)
	var start := int(a[2]) if a.size() > 2 else 0
	var count := g.tower.enemies.size()
	var jobs := TIROS.slice(start, start + count)
	var do_dismember := start + count > TIROS.size()
	for t in jobs:
		# un enemigo por tiro (si alcanzan), siempre en el mismo lugar
		var e: Actor = g.tower.enemies[idx % g.tower.enemies.size()]
		idx += 1
		for en in g.tower.enemies:
			if is_instance_valid(en) and en != e:
				en.global_position = Vector3(5.0, 0.05, 0)
		e.global_position = Vector3(50.0, 0.05, 0)
		e.velocity = Vector3.ZERO
		e.facing = -1
		e.aim_dir = Vector2(-1, 0)
		e.max_health = 100000.0
		e.health = 100000.0
		e.injuries = Injuries.new()
		await _wait(20)
		var anat := AnatomyBody.for_actor(e)
		anat.hide_all()
		anat.wounds.clear()
		anat.broken.clear()
		anat.break_hits.clear()
		var n := anat.find_group(str(t[1]))
		if n == "":
			report.append("%s: SIN GRUPO «%s»" % [t[0], t[1]])
			continue
		var tgt := anat.bind_to_world(n, anat.groups[n].center)
		if str(t[1]) == "dientes":
			# boca: a la altura donde se juntan los dientes (las coronas), no al centro de la arcada (que incluye las raíces)
			var nl := anat.find_group("dientes inferiores")
			if nl != "":
				tgt = (tgt + anat.bind_to_world(nl, anat.groups[nl].center)) * 0.5
		var dir := Vector3.RIGHT
		var w: Dictionary = ARMAS[str(t[4])]
		var gibs0 := _gibs_visibles()
		var info := {"type": "bullet", "zone": t[2], "bone": "mixamorig_" + str(t[3]), "point": tgt - dir * 0.12, "dir": dir,
			"damage": w.damage, "penetration": w.penetration, "shooter": p, "distance": 10.0, "pellets": 1, "ammo_fx": {}}
		e.take_damage(info)
		await _wait(6)
		var li: Dictionary = e.last_hit_info
		var art := false
		for b in e.injuries.bleeds:
			if b.src and is_instance_valid(b.src) and b.src.arterial:
				art = true
		var rotos := []
		for k in anat.broken:
			rotos.append(str(anat.groups[k].label))
		report.append("%s (%s): %s | huesos rotos: %s | esquirlas que saltaron: %d | hemorragia %.1f/s%s" % [t[0], t[4], ", ".join(li.get("injuries", [])),
			", ".join(rotos), _gibs_visibles() - gibs0, e.injuries.bleeding, " PULSÁTIL" if art else ""])
		# foto de rayos X de la herida (sin cámara lenta): ventana en la herida principal
		var main := str(li.get("anatomy_main", n))
		if main == "" or not anat.wounds.has(main):
			main = n
		var wp: Vector3 = anat.wounds[main][-1].pos if anat.wounds.has(main) else anat.groups[main].center
		anat.show_xray([{"node": main, "pos": wp}], 600.0, true, 0.2)
		for fr in 30:                   # la cámara sigue la herida (el cuerpo reacciona al impacto y se mueve)
			var look := anat.bind_to_world(main, wp)
			g.camera.override_target(look + Vector3(0.25, 0.05, 0.75), look, 36.0)
			g.camera.global_position = look + Vector3(0.25, 0.05, 0.75)
			g.camera.look_at(look)
			await get_tree().process_frame
		print("  [%s] enemigo %s en %s · herida en %s · cámara %s · muerto %s" % [t[0], e.character_id, e.global_position, anat.bind_to_world(main, wp), g.camera.global_position, e.is_dead()])
		get_viewport().get_texture().get_image().save_png(out.path_join("v%d_%s.png" % [ver, t[0]]))
		anat.hide_all()
	if not do_dismember:
		_save(report, ver, start)
		return
	# desmembramiento: muere de un tiro a la cabeza y tres tiros de fusil arrancan el antebrazo (sin cámara lenta)
	var ed: Actor = g.tower.enemies[(idx) % g.tower.enemies.size()]
	for en in g.tower.enemies:
		if is_instance_valid(en) and en != ed:
			en.global_position = Vector3(5.0, 0.05, 0)
	ed.global_position = Vector3(50.0, 0.05, 0)
	ed.facing = -1
	ed.aim_dir = Vector2(-1, 0)
	ed.max_health = 100.0
	ed.health = 1.0
	await _wait(20)
	var hd := ed.skel.global_transform * ed.skel.get_bone_global_pose(ed.skel.find_bone("mixamorig_Head")).origin
	ed.take_damage({"damage": 90.0, "type": "bullet", "zone": "head", "bone": "mixamorig_Head", "point": hd + Vector3(-0.1, 0.05, 0), "dir": Vector3.RIGHT, "shooter": p})
	await _wait(60)
	for k in 3:
		var fa := ed.skel.global_transform * ed.skel.get_bone_global_pose(ed.skel.find_bone("mixamorig_LeftForeArm")).origin
		ed.take_damage({"damage": 45.0, "type": "bullet", "zone": "arm", "bone": "mixamorig_LeftForeArm", "point": fa - Vector3(0.1, 0, 0), "dir": Vector3.RIGHT, "shooter": p, "penetration": 8.0})
		await _wait(4)
	await _wait(50)
	var limbs := []
	for nn in ed.get_parent().get_children():
		if nn is Limb:
			limbs.append(nn)
	report.append("desmembramiento: muerto %s · miembros cortados %s · miembros sueltos %d" % [ed.is_dead(), ed.severed.keys(), limbs.size()])
	for fr in 20:
		var hips := ed.skel.global_transform * ed.skel.get_bone_global_pose(ed.skel.find_bone("mixamorig_Hips")).origin
		var cam_at: Vector3 = hips
		if not limbs.is_empty():
			cam_at = ((limbs[0] as Node3D).global_position + hips) * 0.5
		g.camera.override_target(cam_at + Vector3(0, 0.7, 1.8), cam_at, 40.0)
		g.camera.global_position = cam_at + Vector3(0, 0.7, 1.8)
		g.camera.look_at(cam_at)
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join("v%d_desmembrar.png" % ver))
	var anat_d := AnatomyBody.for_actor(ed)
	var fa2 := ed.skel.global_transform * ed.skel.get_bone_global_pose(ed.skel.find_bone("mixamorig_LeftArm")).origin
	var nd := anat_d.find_group("húmero izq")
	if nd != "":
		anat_d.show_xray([{"node": nd, "pos": anat_d.world_to_bind(nd, fa2)}], 600.0, true, 0.25)
		for fr in 20:
			var sh := ed.skel.global_transform * ed.skel.get_bone_global_pose(ed.skel.find_bone("mixamorig_LeftArm")).origin
			g.camera.override_target(sh + Vector3(0, 0.3, 1.0), sh, 40.0)
			g.camera.global_position = sh + Vector3(0, 0.3, 1.0)
			g.camera.look_at(sh)
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.path_join("v%d_desmembrar_rx.png" % ver))
	_save(report, ver, start)

func _save(report: Array, ver: int, start: int) -> void:
	var f := FileAccess.open(out.path_join("v%d_informe_%d.txt" % [ver, start]), FileAccess.WRITE)
	for r in report:
		print("> ", r)
		f.store_line(r)
	get_tree().quit()

func _gibs_visibles() -> int:
	var c := 0
	if Gibs.instance:
		for mi in Gibs.instance._mi:
			if mi.visible:
				c += 1
	return c
