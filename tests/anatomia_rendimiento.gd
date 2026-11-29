extends Node
## Corre el analizador de rendimiento de la anatomía (AnatomyPerf) sobre el modo práctica y escribe el informe.
## Uso: xvfb-run -a godot --path . --rendering-driver opengl3 tests/anatomia_rendimiento.tscn -- <carpeta> [rapido]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0] if a.size() > 0 else "user://rendimiento"
	DirAccess.make_dir_recursive_absolute(out)
	var g := PracticeGame.new()
	add_child(g)
	for i in 40:
		await get_tree().process_frame
	var ap := AnatomyPerf.new()
	ap.host = g
	ap.quick = a.size() > 1 and a[1] == "rapido"
	add_child(ap)
	ap.progress.connect(func(t, k): print("  [%3.0f %%] %s" % [k * 100.0, t]))
	var t0 := Time.get_ticks_msec()
	ap.run()
	var rep: String = await ap.finished
	print("duración del análisis: %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var f := FileAccess.open(out.path_join("informe_anatomia.txt"), FileAccess.WRITE)
	f.store_string(rep)
	f.close()
	print(rep)
	get_tree().quit()
