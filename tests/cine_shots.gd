extends Node
## Fotos de la apertura de la campaña (el avión): una cada tantos segundos.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/cine_shots.tscn -- <carpeta>
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var c = load("res://systems/campania/cine_avion.gd").new()
	var t := {"fin": false}
	c.fin.connect(func(): t.fin = true)
	add_child(c)
	await c.lista
	c.voces.subtitulo.connect(func(q, x, _s): print("%5.1f %s: %s" % [c._t, q, x]))
	print("escena ", c.g != null)
	c.empezar()
	var n := 0
	var sig := 1.6
	while not t.fin and n < 40:
		await RenderingServer.frame_post_draw
		if c._t > sig:
			sig += 3.0
			n += 1
			print("%5.1f a %s b %s toma %d" % [c._t, c.a.global_position, c.b.global_position, c._toma])
			get_viewport().get_texture().get_image().save_jpg("%s/cine_%02d.jpg" % [out, n], 0.9)
	print("CINE listo en %.1f s" % c._t)
	get_tree().quit()
