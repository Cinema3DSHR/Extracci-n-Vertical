extends Node
## Comprobaciones de la ronda 2 de C90 (marcha táctica, de costado, inclinación, visión, cámara de muerte). Uso:
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 tests/c90_ronda2.tscn -- <carpeta>
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0] if a.size() > 0 else "/tmp/c90r2"
	DirAccess.make_dir_recursive_absolute(out)
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	await _w(40)
	g.controller.set_physics_process(false)
	var p = g.player
	p.global_position = Vector3(10.0, 0, 11.0)
	p.aim_dir = Vector2(0, 1)
	g.camera._p = Vector3(10, 9, 11)
	# 1) de costado a la derecha, apuntando al norte
	p.inp.aim = Vector2(0, 1)
	p.inp.move = Vector2(1, 0)
	var x0: float = p.global_position.x
	for i in 90:
		await get_tree().physics_frame
		p.inp.move = Vector2(1, 0)
	print("R2 costado: sector=", p._sector(), " anim=", p._anim, " vel=", snappedf(p.velocity.length(), 0.01), " avance_x_en_1.5s=", snappedf(p.global_position.x - x0, 0.01))
	await _w(5)
	get_viewport().get_texture().get_image().save_png(out.path_join("1_costado.png"))
	for t in [0.3, 0.6, 1.0]:
		p.inp.move = Vector2(0, t)
		for i in 60:
			await get_tree().physics_frame
			p.inp.move = Vector2(0, t)
		print("R2 marcha tilt=", t, " gait=", p.gait, " vel=", snappedf(p.velocity.length(), 0.01), " anim=", p._anim)
		await _w(4)
		get_viewport().get_texture().get_image().save_png(out.path_join("g_" + str(t) + ".png"))
	# 2) de espaldas
	p.inp.move = Vector2(0, -1)
	for i in 60:
		await get_tree().physics_frame
		p.inp.move = Vector2(0, -1)
	print("R2 espaldas: sector=", p._sector(), " anim=", p._anim, " mira=", p.aim_dir)
	p.inp.move = Vector2.ZERO
	await _w(20)
	# 3) inclinado a la derecha
	g._lean_val = 1.0
	for i in 60:
		await get_tree().physics_frame
	await _w(5)
	get_viewport().get_texture().get_image().save_png(out.path_join("2_inclinado.png"))
	print("R2 lean=", snappedf(p._lean, 0.01), " modelo=", p.model.position)
	g._lean_val = 0.0
	# 4) contra una pared (el fusil no la atraviesa): pared norte del recibidor
	p.global_position = Vector3(6.0, 0, 0.75)
	p.velocity = Vector3.ZERO
	g.camera._p = Vector3(6, 7, 0.75)
	for i in 40:
		await get_tree().physics_frame
	await _w(5)
	var dq := PhysicsRayQueryParameters3D.create(Vector3(9.42, 1.0, 13.8), Vector3(9.42, 1.0, 15.4), 1)
	print("R2 puerta (9.42,14.6) bloquea=", not p.get_world_3d().direct_space_state.intersect_ray(dq).is_empty())
	print("R2 empuje fusil=", snappedf(p._push, 0.01))
	get_viewport().get_texture().get_image().save_png(out.path_join("3_pared.png"))
	# 5) visión: NPC detrás de mí y en otra habitación
	var npc = g.npcs[0]
	p.global_position = npc.global_position + Vector3(0, 0, 4.0)
	p.aim_dir = Vector2(0, -1)
	p.inp.aim = Vector2(0, -1)
	await _w(30)
	print("R2 NPC visible mirando al sur (de espaldas a él): ", npc.visible)
	p.aim_dir = Vector2(0, 1)
	p.inp.aim = Vector2(0, 1)
	await _w(30)
	print("R2 NPC visible mirándolo: ", npc.visible)
	# 6) muerte: cámara sólo acerca
	p.global_position = npc.global_position + Vector3(0, 0, 4.0)
	g.camera._p = p.global_position + Vector3(0, 13, 0)
	p.velocity = Vector3.ZERO
	for i in 50:
		await get_tree().physics_frame
	for i in 160:
		await get_tree().physics_frame
		p.inp.aim = Vector2(0, 1)
		p.inp.fire = true
		if npc.is_dead():
			break
	p.inp.fire = false
	var w = p.weapon()
	var qq := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0,1.3,0), npc.global_position + Vector3(0,1.3,0), 1)
	var hh = p.get_world_3d().direct_space_state.intersect_ray(qq)
	print('R2 dbg kills=', g.kills, ' state=', npc.state, ' killcam=', g.camera.kill_on, ' ammo=', w.mag if w else -1, ' recargando=', w.reloading if w else '', ' hit=', hh.get('collider'), ' pos=', hh.get('position'), ' npcpos=', npc.global_position, ' p=', p.global_position, ' hp=', npc.health, ' push=', p._push)
	await _w(50)
	var q: Quaternion = g.camera.global_transform.basis.get_rotation_quaternion()
	print("R2 muerto=", npc.is_dead(), " cam=", g.camera.global_position, " mira_abajo=", snappedf(-g.camera.global_transform.basis.z.y, 0.001))
	get_viewport().get_texture().get_image().save_png(out.path_join("4_muerte.png"))
	get_tree().quit()
func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
