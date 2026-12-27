extends "res://tools/oliver/traer.gd"
## Las mochilas, los cascos y el protector de cuello hechos para este juego (mochilas.py → horneado en Cinema3DSHR → mochilas_a_juego.py), como piezas de Oliver.
##   godot --headless --path . -s tools/oliver/mochilas.gd -- <carpeta con los .bin>
const CABEZA := 33                    ## mixamorig_Head: los cascos
const PECHO := 12                     ## mixamorig_Spine2, el mismo hueso que lleva a la Mini y a la Sanitaria

func _initialize() -> void:
	for q in Array(DirAccess.get_files_at(OS.get_cmdline_user_args()[0])).filter(func(i): return i.ends_with(".bin")).map(func(i): return i.trim_suffix(".bin")):
		var f := FileAccess.open(OS.get_cmdline_user_args()[0] + "/%s.bin" % q, FileAccess.READ)
		var nv := f.get_32()
		var nt := f.get_32()
		var l := func(k: int) -> PackedFloat32Array: return f.get_buffer(nv * k * 4).to_float32_array()
		var p: PackedFloat32Array = l.call(3)
		var n: PackedFloat32Array = l.call(3)
		var u: PackedFloat32Array = l.call(2)
		var m: PackedFloat32Array = l.call(2)
		var c: PackedFloat32Array = l.call(4)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in nv:
			st.set_normal(Vector3(n[i * 3], n[i * 3 + 1], n[i * 3 + 2]))
			st.set_uv(Vector2(u[i * 2], u[i * 2 + 1]))
			st.set_uv2(Vector2(m[i * 2], m[i * 2 + 1]))
			st.set_color(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]))
			st.add_vertex(Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2]) * ALTO)
		for i in f.get_buffer(nt * 12).to_int32_array():
			st.add_index(i)
		st.generate_tangents()
		var a := st.commit_to_arrays()
		assert(a[Mesh.ARRAY_VERTEX].size() == nv)
		var b := PackedInt32Array()
		var w := PackedFloat32Array()
		for i in nv:
			b.append_array([CABEZA if q.begins_with("ca_") else PECHO, 0, 0, 0])
			w.append_array([1.0, 0.0, 0.0, 0.0])
		a[Mesh.ARRAY_BONES] = b
		a[Mesh.ARRAY_WEIGHTS] = w
		_guardar(q, [[a, {}]])
	# los lentes de color: los mismos, con otra fila de la tabla en el vidrio
	var le: Array = load(SAL + "le_lentes.res").get_meta("a")
	for k in 4:
		var a2 := le.duplicate()
		var c2: PackedColorArray = le[Mesh.ARRAY_COLOR].duplicate()
		for i in c2.size():
			if roundi(c2[i].b * 255.0) == 28:
				c2[i].b = (44.0 + k) / 255.0
		a2[Mesh.ARRAY_COLOR] = c2
		_guardar(["le_amarillos", "le_ambar", "le_azules", "le_ahumados"][k], [[a2, load(SAL + "le_lentes.res").get_meta("tapa")]])
	quit()
