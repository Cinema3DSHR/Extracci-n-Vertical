extends Node
## Una foto por cada mira, mirando por ella (la pantalla POR LA MIRA): se tiene que ver el rival del otro lado.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 960x540 tests/miras_shots.tscn -- <carpeta> [arma] [metros] [mira ...]
## Una mira se puede escribir «mira_punto+lupa» para sacarla con su segunda mira puesta.
const PZ := preload("res://systems/actor/piezas.gd")
const M := preload("res://systems/ui/por_la_mira.gd")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	var arma := a[1] if a.size() > 1 else "m4a1"
	M.metros = int(a[2]) if a.size() > 2 else 10
	var l: Array = Array(a.slice(3)) if a.size() > 3 else PZ.para(arma, "mira")
	for i in l:
		var m = M.abrir(get_tree(), arma, _con(str(i)))
		for k in 45:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], arma, i])
		m.queue_free()
		await get_tree().process_frame
	get_tree().quit()

static func _con(i: String) -> Dictionary:
	if i == "nada":
		return {}
	var q := i.split("+")
	return {"mira": q[0]} if q.size() < 2 else {"mira": q[0], "mira2": q[1]}
