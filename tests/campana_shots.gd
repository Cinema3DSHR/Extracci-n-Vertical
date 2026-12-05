extends Node
## Capturas de la HISTORIA cap. 1: apertura de película, mira sobre Lobo, ruta marcada, pareja en la mira, bala en vuelo,
## toma por dentro del cuerpo, trampa y final.
## Uso: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/campana_shots.tscn -- <carpeta>
var out := ""

func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name_ + ".png")
	print("captura ", name_)

func _zone(a: Actor, zone: String) -> Vector3:
	for c in a.find_children("*", "Area3D", true, false):
		if str(c.get_meta("zone", "")) == zone:
			return (c as Area3D).global_position
	return a.global_position + Vector3.UP * 1.6

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var cg := CampaignGame.new()
	add_child(cg)
	cg.radio.muted = true
	await _w(150)
	await _snap("01_apertura_torre")
	await _w(200)
	await _snap("02_apertura_patio")
	cg.intro_t = 20.5
	await _w(120)
	await _snap("03_apertura_lobo")
	cg.skip_intro()
	await _w(60)
	await _snap("04_mira_lobo")
	cg.mark(Vector3(-30.0, 0, 0))
	cg.mark(Vector3(-24.5, 0, 0))
	cg.mark(Vector3(-14.0, 0, 0))
	cg.hud.marking = true
	cg.camera.aim = Vector3(-30.0, 1.5, 0)
	await _w(40)
	await _snap("05_ruta_marcada")
	cg.camera.set_mag(3.0)
	cg.camera.aim = Vector3(-24.0, 4.0, 0)
	await _w(40)
	await _snap("05b_patio_x3")
	cg.camera.set_mag(12.0)
	cg.camera.aim = Vector3(-11.5, 1.2, 0)
	await _w(40)
	await _snap("05c_tambores_x12")
	cg.camera.steady = true
	var a: Actor = cg.guards["puerta_a"]
	cg.camera.set_zoom(1)
	cg.camera.aim = cg.sniper.aim_for(_zone(a, "head"))
	await _w(60)
	await _snap("06_pareja_en_la_mira")
	cg.sniper.fire()
	var shots := [0.25, 0.6, 0.9]
	var t0 := TimeFx.now()
	for k in shots.size():
		while TimeFx.now() - t0 < float(shots[k]) * Sniper.FLIGHT:
			await get_tree().process_frame
		await _snap("07_bala_en_vuelo_%d" % k)
	while cg.bullet_time.phase != "kill":
		await get_tree().process_frame
	t0 = TimeFx.now()
	for k in 3:
		while TimeFx.now() - t0 < 0.9 + k * 1.3:
			await get_tree().process_frame
		await _snap("08_toma_cuerpo_%d" % k)
	while cg.bullet_time.phase != "":
		cg.bullet_time.skip()
		await get_tree().process_frame
	await _w(30)
	# trampa: el reflector sobre la patrulla del patio
	var pat: Actor = cg.guards["patio"]
	var tr: CampaignTrap = cg.traps[0]
	cg.camera.set_zoom(0)
	cg.camera.aim = tr.global_position + Vector3(0, 3.5, 0)
	pat.global_position = Vector3(tr.global_position.x + 0.3, 0.05, 0)
	await _w(40)
	await _snap("09_reflector")
	while not cg.sniper.can_fire():
		await get_tree().process_frame
	cg.camera.aim = cg.sniper.aim_for(tr.target.global_position)
	await _w(3)
	cg.sniper.fire()
	await _w(14)
	await _snap("10_reflector_cae")
	await _w(150)
	await _snap("11_trampa_toma")
	while cg.bullet_time.phase != "":
		cg.bullet_time.skip()
		await get_tree().process_frame
	# final
	cg._spawn_heli()
	cg.lobo.global_position = Vector3(Chapter1.HELI_X, Chapter1.FH * 4.0 + 0.05, 0)
	cg._win()
	var tw := TimeFx.now()
	while TimeFx.now() - tw < 4.0:
		await get_tree().process_frame
	await _snap("12_final_helicoptero")
	while TimeFx.now() - tw < 11.0:
		await get_tree().process_frame
	await _snap("13_resumen")
	get_tree().quit()
