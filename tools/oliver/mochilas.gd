extends "res://tools/oliver/traer.gd"
## Las dos mochilas grandes, hechas para este juego (mochilas.py → horneado en Cinema3DSHR → mochilas_a_juego.py), como piezas de Oliver.
##   godot --headless --path . -s tools/oliver/mochilas.gd -- <carpeta con los .bin>
const PECHO := 12                     ## mixamorig_Spine2, el mismo hueso que lleva a la Mini y a la Sanitaria

func _initialize() -> void:
	for q in ["mo_asalto", "mo_travesia"]:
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
			b.append_array([PECHO, 0, 0, 0])
			w.append_array([1.0, 0.0, 0.0, 0.0])
		a[Mesh.ARRAY_BONES] = b
		a[Mesh.ARRAY_WEIGHTS] = w
		_guardar(q, [[a, {}]])
	quit()
