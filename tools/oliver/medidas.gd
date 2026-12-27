extends SceneTree
## El cuerpo del juego en números sueltos, para medidas.py.   godot --headless --path . -s tools/oliver/medidas.gd -- <carpeta>
func _initialize() -> void:
	var a: Array = load("res://assets/equipo/oliver/cuerpo.res").get_meta("a")
	var f := FileAccess.open(OS.get_cmdline_user_args()[0] + "/cuerpo.bin", FileAccess.WRITE)
	f.store_32(a[Mesh.ARRAY_VERTEX].size())
	f.store_32(a[Mesh.ARRAY_INDEX].size())
	f.store_buffer(a[Mesh.ARRAY_VERTEX].to_byte_array())
	f.store_buffer(a[Mesh.ARRAY_INDEX].to_byte_array())
	quit()
