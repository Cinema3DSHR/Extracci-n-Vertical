extends Node
const GameS := preload("res://systems/core/c90_game.gd")
const HMap := preload("res://systems/map/hacienda_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var hac: bool = a.size() > 0 and a[0] == "h"
	var skip: String = a[1] if a.size() > 1 else ""
	Opt.load_opts()
	var g = GameS.new()
	if hac:
		g.map_script = HMap
		g.map_estilo = "nocturno"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	if skip.contains("n"):
		for n in g.get_children():
			if n.get_script() != null and str(n.get_script().resource_path).contains("c90_actor") and n != g.player:
				n.queue_free()
	if skip.contains("d"):
		for dr in g.map.doors:
			dr.queue_free()
		g.map.doors.clear()
	await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var proc := 0.0; var phys := 0.0
	for i in 120:
		await get_tree().process_frame
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	print("PERF ", "hacienda" if hac else "c90", " proceso ms/frame=", snappedf(proc / 120.0 * 1000.0, 0.01), " fisica ms/frame=", snappedf(phys / 120.0 * 1000.0, 0.01),
		" nodos=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " regiones=", g.map.loaded_count(), " npcs=", g.map.npcs.size())
	get_tree().quit()
