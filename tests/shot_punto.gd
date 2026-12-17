extends Node
const GameS := preload("res://systems/core/c90_game.gd")
const HMap := preload("res://systems/map/hacienda_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Opt.load_opts()
	Opt.altura = 11.0
	var g = GameS.new()
	g.map_script = HMap
	g.map_estilo = "nocturno"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	DirAccess.make_dir_recursive_absolute(a[0])
	for i in range(1, a.size(), 2):
		g.player.global_position = Vector3(float(a[i]), 0.0, float(a[i + 1]))
		for k in 240:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/p_%s_%s.png" % [a[0], a[i], a[i + 1]])
	get_tree().quit()
