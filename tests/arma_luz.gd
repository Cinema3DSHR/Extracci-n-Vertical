extends Node
## Armas en la Hacienda: compara el estilo de antes (arma = 0: color aplanado × luz del render) con el nuevo (arma = 1: color completo,
## tono por cara y la luz sólo tiñe). Saca capturas en primera y tercera persona y mide, con cada modo, llamadas de dibujo, materiales y
## tiempo de render (CPU y GPU del contenedor, promedio de muchos cuadros alternando los modos para restar el ruido).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tests/arma_luz.tscn -- <carpeta>
const GameS := preload("res://systems/core/c90_game.gd")
const HMap := preload("res://systems/map/hacienda_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var g
var POSES := [Vector3(31.0, 0.0, 46.0), Vector3(40.0, 0.0, 24.0)]
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	g = GameS.new()
	g.map_script = HMap
	g.map_estilo = "nocturno"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var mats := _mats_arma()
	print("ARMA materiales convertidos=", mats.size())
	for pos in POSES:
		g.player.global_position = pos
		g.player.aim_dir = Vector2(0, 1)
		for v in [2, 1]:
			g._aplicar_vista(v)
			for k in 120:
				await get_tree().process_frame
			var res := {0: [[], [], []], 1: [[], [], []]}
			for ronda in 6:
				for modo in [0, 1]:
					_modo(mats, modo)
					for k in 10:
						await get_tree().process_frame
					for k in 20:
						await RenderingServer.frame_post_draw
						res[modo][0].append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
						res[modo][1].append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
						res[modo][2].append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			for modo in [0, 1]:
				_modo(mats, modo)
				for k in 10:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/arma_p%d_v%d_%s.png" % [out, int(pos.x), v, "antes" if modo == 0 else "nuevo"])
				print("ARMA pos=", pos, " vista=", v, " modo=", "antes" if modo == 0 else "nuevo", " draws=", _med(res[modo][2]), " cpu_ms=", snappedf(_med(res[modo][0]), 0.001), " gpu_ms=", snappedf(_med(res[modo][1]), 0.001))
	g._aplicar_vista(0)                                    # deja guardada la vista cenital (las demás pruebas la esperan)
	get_tree().quit()
func _mats_arma() -> Array:
	var a := []
	for mi in g.player.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var lst := [m.material_override]
		if m.mesh:
			for i in m.mesh.get_surface_count():
				lst.append(m.get_surface_override_material(i))
		for x in lst:
			var sm := x as ShaderMaterial
			if sm and sm.get_shader_parameter("arma") != null and float(sm.get_shader_parameter("arma")) > 0.5 and not a.has(sm):
				a.append(sm)
	return a
func _modo(mats: Array, modo: int) -> void:
	for sm in mats:
		sm.set_shader_parameter("arma", float(modo))
	for mi in g.player.find_children("Lineas", "MeshInstance3D", true, false):
		mi.visible = modo == 0
func _med(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2]) if b.size() > 0 else 0.0
