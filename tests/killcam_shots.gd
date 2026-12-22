extends Node
## Cámara de muerte en el laboratorio: un disparo mortal al pecho de un NPC (rayos X de la anatomía en la toma lenta) y un brazo cortado
## (el miembro suelto debe tener los colores del personaje, no blanco).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tests/killcam_shots.tscn -- <carpeta>
const GameS := preload("res://systems/core/c90_game.gd")
const HMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
func _shot(out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	var g = GameS.new()
	g.map_script = HMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g._aplicar_vista(0)
	var npc = null
	for a in g.npcs:
		if is_instance_valid(a):
			npc = a
			break
	g.player.global_position = npc.global_position + Vector3(0, 0, 5.0)
	g.player.aim_dir = Vector2(0, 1)
	for k in 60:
		await get_tree().process_frame
	for mi in npc.model.find_children("*", "MeshInstance3D", true, false):
		var l := []
		for i in mi.mesh.get_surface_count():
			var a = mi.get_active_material(i)
			l.append(str(a) + " " + ((a as ShaderMaterial).shader.resource_path.get_file() if a is ShaderMaterial else "-"))
		print("MALLA ", mi.name, " ovr=", mi.material_override, " ", l)
	# 1) brazo cortado (con vida): el miembro suelto
	Dismember.sever(npc, "mixamorig_LeftForeArm", {"dir": Vector3.LEFT, "damage": 60.0})
	for k in 20:
		await get_tree().process_frame
	for l in g.get_children():
		if l is Limb:
			(l as Limb).global_position = npc.global_position + Vector3(0.6, 0.3, 0.4)
			(l as Limb).freeze = true
	g.camera.start_kill(npc.global_position)
	for k in 30:
		await get_tree().process_frame
	await _shot(out, "miembro")
	for l in g.get_children():
		if l is Limb:
			var mi: MeshInstance3D = (l as Limb).suit
			var am: Mesh = mi.mesh
			for s in am.get_surface_count():
				var m: Material = am.surface_get_material(s)
				print("MIEMBRO sup ", s, " mat=", m, " shader=", (m as ShaderMaterial).shader.resource_path if m is ShaderMaterial else "-", " override=", mi.material_override)
	g.camera.end_kill()
	# 2) disparo mortal al pecho: la toma lenta con rayos X
	var hb: Area3D = null
	for h in npc.hitboxes:
		if str(h.get_meta("zone", "")) == "torso":
			hb = h
	var p: Vector3 = hb.global_position
	var d: Vector3 = (p - (g.player.global_position + Vector3.UP * 1.4)).normalized()
	npc.take_damage({"point": p - d * 0.15, "normal": -d, "dir": d, "damage": 400.0, "shooter": g.player, "kind": "bullet", "type": "bullet",
		"zone": "torso", "bone": hb.get_meta("bone", ""), "speed": 900.0, "distance": 5.0, "pellets": 1, "penetration": 1.0, "ammo": "", "ammo_fx": {}, "index": 0})
	var an0 = npc.get_node_or_null("Anatomia")
	var t0 := Time.get_ticks_msec()
	for k in 4:
		await get_tree().process_frame
	print("4 cuadros en ", Time.get_ticks_msec() - t0, " ms")
	print("KILLCAM anatomia=", an0 != null, " mostrando=", an0._showing if an0 else false, " heridas=", an0.wounds.keys().size() if an0 else 0)
	await _shot(out, "killcam_1")
	for k in 3:
		await get_tree().process_frame
	await _shot(out, "killcam_2")
	get_tree().quit()
