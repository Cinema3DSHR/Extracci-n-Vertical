extends Node
## RETROCESO medido cuadro por cuadro: cuánto se mueve el arma en la vista, cuánto salta la cámara y cuánto sube la mira. Imprime una línea CSV por cuadro.
##   godot --headless --fixed-fps 60 tests/retroceso.tscn -- <arma> [mira]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(3)
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	for i in 40: await get_tree().physics_frame
	preload("res://systems/map/c90_options.gd").vista = 1
	g.controller.set_physics_process(false)
	for n in g.npcs: n.queue_free()
	g.npcs.clear()
	var p = g.player
	p.equip_now("fists")
	p.give_weapon("primary", a[0])
	p.equip_now("primary")
	g._ads = a.size() > 1
	for i in 90: await get_tree().process_frame
	var b = g.brazos
	var z0: float = b.wx.origin.z
	var ang0: Vector3 = b.wx.basis.get_euler()
	var f0: float = g.camera.fov
	var p0: float = p.pitch
	for i in 78:
		p.inp.fire = i < 42
		await get_tree().process_frame
		var e: Vector3 = b.wx.basis.get_euler() - ang0
		var cam: float = asin(clampf((-g.camera.global_basis.z).y, -1.0, 1.0))
		print("R,%d,%.4f,%.3f,%.3f,%.3f,%.3f,%.3f" % [i, (b.wx.origin.z - z0) * 100.0, rad_to_deg(e.x), rad_to_deg(e.z), rad_to_deg(p.pitch - p0), rad_to_deg(cam - p.pitch), g.camera.fov - f0])
	get_tree().quit()
