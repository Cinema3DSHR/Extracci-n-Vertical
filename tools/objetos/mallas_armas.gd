extends SceneTree
## Las mallas de las armas (assets/lined/weapons_skin) en números sueltos, para retoque_armas.py:   godot --headless --path . -s tools/objetos/mallas_armas.gd -- <carpeta>
func _initialize() -> void:
	var d := "res://assets/lined/weapons_skin/"
	for f in DirAccess.get_files_at(d):
		if not f.ends_with(".scn"):
			continue
		var n: Node = (load(d + f) as PackedScene).instantiate()
		var o := FileAccess.open(OS.get_cmdline_user_args()[0] + "/" + f.get_basename() + ".bin", FileAccess.WRITE)
		var l := []
		for m in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
			for s in m.mesh.get_surface_count():
				var a: Array = m.mesh.surface_get_arrays(s)
				if a[Mesh.ARRAY_TEX_UV] != null:
					l.append([m, a, m.name])
		o.store_32(l.size())
		for q in l:
			var a: Array = q[1]
			o.store_32(a[0].size())
			o.store_32(a[Mesh.ARRAY_INDEX].size())
			o.store_buffer((a[0] as PackedVector3Array).to_byte_array())
			o.store_buffer((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
			o.store_buffer((a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
		print("A ", f.get_basename(), " ", l.map(func(q): return "%s %d" % [q[2], q[1][0].size()]))
		o.close()
		n.free()
	quit()
