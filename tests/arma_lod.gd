extends Node3D
## Comprueba que el arma use la geometría completa cerca y la simplificada (LOD) lejos: cuenta los triángulos dibujados con el arma a
## distintas distancias de una cámara de 70° (con y sin el arma, la diferencia es lo que cuesta el arma, contorno incluido).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tests/arma_lod.tscn -- [id]
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0] if args.size() > 0 else "m4a1"
	var cam := Camera3D.new()
	cam.fov = 70
	add_child(cam)
	cam.make_current()
	var n := (load("res://assets/lined/weapons_skin/%s.scn" % id) as PackedScene).instantiate() as Node3D
	add_child(n)
	for d in [0.4, 1.0, 2.0, 4.0, 8.0, 15.0, 30.0]:
		n.visible = true
		n.position = Vector3(0, 0, -d)
		var con := await _prims()
		n.visible = false
		var sin := await _prims()
		print("LOD ", id, " distancia=", d, " m  triangulos del arma=", int((con - sin) / 2.0), " (x2 con el contorno: ", con - sin, ")")
	get_tree().quit()
func _prims() -> float:
	for k in 3:
		await RenderingServer.frame_post_draw
	return float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
