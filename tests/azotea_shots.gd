extends Node
## Fotos de la azotea al salir de cada ascensor con el helicóptero llegando, posado y yéndose. xvfb-run … --fixed-fps 30 tests/azotea_shots.tscn -- <hoja.png>
const GameS := preload("res://systems/core/c90_game.gd")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(5)
	var opt = preload("res://systems/map/c90_options.gd")
	opt.load_opts(); opt.vista = 1; opt.detalle = 50
	var g = GameS.new()
	g.map_script = load("res://systems/torre/mundo_map.gd")
	g.map_estilo = "mapa"; g.map_id = "nightfall"; g.map_variante = "29:5"; g.modo = "incursion"; g.modo_n = 0
	add_child(g)
	g.partida.sin_premio = true
	g.controller.set_physics_process(false)
	g.hud_layer.visible = false
	g.player.visible = false
	for b in g.partida.gente: if b != g.partida.yo: b.a.global_position = Vector3(0, -400, 0)
	g.partida.set_process(false)
	var m = g.map
	var y: float = (m.plantas + 1) * m.ALTO
	m.set_focus(Vector3(0, y, 3)); m.enfocar(m.plantas + 1, true)
	var he = g.partida.heli
	var hoja := Image.create(1600, 5 * 180, false, Image.FORMAT_RGB8)
	# llegada, posado y salida, desde la puerta de cada ascensor
	var ts := [["viene", 18.0], ["viene", 24.5], ["viene", 29.0], ["viene", 31.5], ["viene", 33.0], ["posado", 5.0], ["se_va", 3.0], ["se_va", 5.0], ["se_va", 7.0], ["se_va", 9.0]]
	for i in ts.size():
		he.estado = ts[i][0]
		for v in 2:
			var z := 2.8 if v == 0 else -2.8
			g.player.global_position = Vector3(0, y + 0.03, z)
			for k in 5:
				he.t = ts[i][1]
				var d: Vector3 = he.global_position + Vector3.UP * 1.0 - Vector3(0, y + 1.6, z)
				g.player.aim_dir = Vector2(d.x, d.z).normalized()
				g.player.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()) * 0.7, -0.3, 0.7)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8); im.resize(400, 180)
			hoja.blit_rect(im, Rect2i(0, 0, 400, 180), Vector2i((i % 2) * 800 + v * 400, i / 2 * 180))
	hoja.save_png(a[0])
	get_tree().quit()
