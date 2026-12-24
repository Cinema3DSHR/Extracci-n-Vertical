extends Node
## Graba lo que se oye en un tiroteo (ráfaga del jugador + todos los bots tirando) para medir cortes, volumen y saturación: <salida.wav> [arma] [solo]
##   godot --headless --fixed-fps 60 --audio-driver Dummy --path . tests/mezcla_sonido.tscn -- /ruta/salida.wav m4a1
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	for i in 40:
		await get_tree().physics_frame
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	g.controller.set_physics_process(false)
	var p = g.player
	p.equip_now("fists")
	p.give_weapon("primary", a[1] if a.size() > 1 else "m4a1")
	p.equip_now("primary")
	p.pitch = 0.3
	for i in 60:
		await get_tree().physics_frame
	rec.set_recording_active(true)
	var t0 := Time.get_ticks_msec()
	var tiros := []
	p.shot_fired.connect(func(_i, _w): tiros.append(Time.get_ticks_msec() - t0))
	var solo := a.size() > 2
	while Time.get_ticks_msec() - t0 < 6000:
		var t := Time.get_ticks_msec() - t0
		p.inp.fire = t > 500 and t < 3500
		if not solo and Engine.get_physics_frames() % 7 == 0:
			for n in g.npcs:
				if is_instance_valid(n) and n.weapon():
					preload("res://systems/audio/c90_sonidos.gd").disparo(n, n.weapon(), n.global_position)
		await get_tree().physics_frame
	rec.set_recording_active(false)
	rec.get_recording().save_to_wav(a[0])
	print("TIROS ", tiros.size(), " ", tiros)
	get_tree().quit()
