extends Node
const GameS := preload("res://systems/core/c90_game.gd")
const HMap := preload("res://systems/map/hacienda_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
func _draws() -> int:
	return int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Opt.load_opts()
	Opt.altura = 11.0
	var g = GameS.new()
	g.map_script = HMap
	g.map_estilo = "nocturno"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	var px := float(a[0]); var pz := float(a[1])
	g.player.global_position = Vector3(px, 0.0, pz)
	for k in 200:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var con := _draws()
	var n_act := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.process_mode != Node.PROCESS_MODE_DISABLED and e.global_position.distance_to(g.player.global_position) < 20.0:
			n_act += 1
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	for k in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("DRAWS en ", a[0], ",", a[1], " con NPC=", con, " sin NPC visibles=", _draws(), " NPC despiertos a <20 m=", n_act)
	get_tree().quit()
