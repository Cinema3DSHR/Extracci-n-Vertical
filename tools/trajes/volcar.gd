extends SceneTree
## Saca la malla de cada operador en pose de descanso (metros, frente +Z) para tools/trajes/trajes.py:  godot --headless --path . -s tools/trajes/volcar.gd -- <carpeta>
const P := "mixamorig_"
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at("res://assets/lined/characters"):
		if not f.ends_with(".scn"):
			continue
		var id := f.get_basename()
		var e := (load("res://assets/lined/characters/" + f) as PackedScene).instantiate()
		var sk: Skeleton3D = e.find_children("*", "Skeleton3D", true, false)[0]
		for i in sk.get_bone_count():
			sk.set_bone_name(i, sk.get_bone_name(i).replace(":", "_"))
		var mi: MeshInstance3D = null
		for m in sk.find_children("*", "MeshInstance3D", true, false):
			if m.skin != null:
				mi = m
		var x0 := sk.transform
		var pa := sk.get_parent()
		while pa != null and pa is Node3D:
			x0 = (pa as Node3D).transform * x0
			pa = pa.get_parent()
		var de := func(n: String) -> Vector3: return x0 * sk.get_bone_global_rest(sk.find_bone(P + n)).origin
		var lat: Vector3 = de.call("LeftArm") - de.call("RightArm")
		lat.y = 0
		lat = lat.normalized()
		var marco := Basis(lat, Vector3.UP, lat.cross(Vector3.UP)).inverse()          # +X = su izquierda, +Z = adelante
		var nombres := []
		var binds := []
		for i in mi.skin.get_bind_count():
			var b := mi.skin.get_bind_bone(i)
			if b < 0:
				b = sk.find_bone(str(mi.skin.get_bind_name(i)).replace(":", "_"))
			nombres.append(sk.get_bone_name(b).trim_prefix(P))
			binds.append(Transform3D(marco) * x0 * sk.get_bone_global_rest(b) * mi.skin.get_bind_pose(i))
		var huesos := {}
		for i in sk.get_bone_count():
			var q: Vector3 = marco * (x0 * sk.get_bone_global_rest(i).origin)
			huesos[sk.get_bone_name(i).trim_prefix(P)] = [q.x, q.y, q.z]
		var ar := mi.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]
		var bo: PackedInt32Array = ar[Mesh.ARRAY_BONES]
		var pe: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
		var n := bo.size() / vs.size()
		var d := PackedFloat32Array()
		var mz := PackedFloat32Array()                     # de la malla a la pose de descanso, por vértice (mezcla de huesos)
		for i in vs.size():
			var mejor := 0
			var p := Vector3.ZERO
			var mb := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			for k in n:
				if pe[i * n + k] > pe[i * n + mejor]:
					mejor = k
				p += (binds[bo[i * n + k]] * vs[i]) * pe[i * n + k]
				var bt: Transform3D = binds[bo[i * n + k]]
				for ej in 4:
					mb[ej] += (bt.basis[ej] if ej < 3 else bt.origin) * pe[i * n + k]
			var no: Vector3 = ((binds[bo[i * n + mejor]] as Transform3D).basis * ns[i]).normalized()
			for ej in 4:
				mz.append_array([mb[ej].x, mb[ej].y, mb[ej].z])
			d.append_array([p.x, p.y, p.z, no.x, no.y, no.z, uv[i].x, uv[i].y, float(bo[i * n + mejor])])
		var h := FileAccess.open("%s/%s.bin" % [out, id], FileAccess.WRITE)
		h.store_buffer(d.to_byte_array())
		h = FileAccess.open("%s/%s_m.bin" % [out, id], FileAccess.WRITE)
		h.store_buffer(mz.to_byte_array())
		h = FileAccess.open("%s/%s_i.bin" % [out, id], FileAccess.WRITE)
		h.store_buffer((ar[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
		h = FileAccess.open("%s/%s.json" % [out, id], FileAccess.WRITE)
		h.store_string(JSON.stringify({"nombres": nombres, "huesos": huesos}))
		print(id, " ", vs.size(), " vértices · ", mi.mesh.get_surface_count(), " superficies · alto ", mi.get_aabb().size)
		e.free()
	quit()
