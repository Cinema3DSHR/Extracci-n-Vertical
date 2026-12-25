extends Node
## Fotos de NIGHTFALL dentro del juego: cada ambiente desde una esquina (cámara a la altura de los ojos), sin HUD.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 960x540 tests/torre_shots.tscn -- <carpeta> <módulo[,módulo…]> [plantas] [semilla]
## Con módulo «juego»: la vista del jugador con HUD en unos cuantos lugares. Sale <carpeta>/<módulo>.png (grilla de 3 columnas).
const GameS := preload("res://systems/core/c90_game.gd")
var g
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var car: String = a[0]
	var mods: PackedStringArray = a[1].split(",")
	var sem := int(a[3]) if a.size() > 3 else 5
	seed(sem)
	g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "%d:%d" % [int(a[2]) if a.size() > 2 else 24, sem]
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	g.partida.sin_premio = true
	g.controller.set_physics_process(false)
	g.partida.set_process(false)
	for n in g.npcs:
		n.visible = false
	var cam := Camera3D.new()
	cam.fov = 78
	cam.near = 0.05
	add_child(cam)
	for m in mods:
		var s = null
		for i in g.map.insts:
			if i.mod.id == m:
				s = i
				break
		if s == null:
			print("no está ", m)
			continue
		var fotos := []
		var am: Array = s.mod.d.ambientes
		for k in am.size():
			var r: Array = am[k].rect
			if (float(r[2]) - float(r[0])) * (float(r[3]) - float(r[1])) < 9.0 or fotos.size() >= 12:
				continue
			var y := float(am[k].y)
			var c := Vector3((r[0] + r[2]) * 0.5, y, (r[1] + r[3]) * 0.5)
			var ojo := Vector3(r[0] + 0.45, y + 1.75, r[3] - 0.45)
			g.player.global_position = s.xf * c + Vector3.UP * 0.05
			g.player.velocity = Vector3.ZERO
			g.map.set_focus(g.player.global_position)
			g.map.enfocar(g.map.piso_de(g.player.global_position.y), true)
			g.player.visible = false
			g.hud_layer.visible = false
			g.camera.current = false
			cam.global_position = s.xf * ojo
			cam.look_at(s.xf * (c + Vector3(0, 0.9, 0)))
			cam.make_current()
			for _i in 10:
				for w in g.player.weapons.values():
					w.visible = false
				g.camera.current = false
				cam.make_current()
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(640, 360)
			fotos.append(im)
			print(m, " ", fotos.size(), " ", am[k].get("n", am[k].get("nombre", "")), " piso ", s.piso, " dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		var filas := int(ceil(fotos.size() / 3.0))
		var o := Image.create(1920, 360 * filas, false, Image.FORMAT_RGB8)
		for k in fotos.size():
			o.blit_rect(fotos[k], Rect2i(0, 0, 640, 360), Vector2i(640 * (k % 3), 360 * (k / 3)))
		o.save_png("%s/%s.png" % [car, m])
	get_tree().quit()
