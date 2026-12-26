extends Node
## Saca la mano (guante) de cada operador para resolver_operador.py.   godot --headless --path . tools/agarre/exportar_manos.tscn -- <carpeta>
## <cuerpo>.json = huesos (nombre, padre, descanso en el espacio del esqueleto: 9 de la base por filas + origen) y la piel de las dos manos (puntos, pesos, caras).
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	for id in ["alfa", "doc", "fantasma", "mortero", "vigia"]:
		var root := CharacterModel.instantiate(id)
		add_child(root)
		var sk := CharacterModel.find_skeleton(root)
		var hue := []
		for b in sk.get_bone_count():
			var r := sk.get_bone_global_rest(b)
			hue.append([sk.get_bone_name(b), sk.get_bone_parent(b), [r.basis.x.x, r.basis.y.x, r.basis.z.x, r.basis.x.y, r.basis.y.y, r.basis.z.y, r.basis.x.z, r.basis.y.z, r.basis.z.z, r.origin.x, r.origin.y, r.origin.z]])
		var d := {"huesos": hue, "escala": sk.global_transform.basis.get_scale().x}
		for lado in ["Right", "Left"]:
			var P := []; var W := []; var F := []
			for mi in root.find_children("*", "MeshInstance3D", true, false):
				var m: MeshInstance3D = mi
				if m.skin == null or m.mesh == null or not m.visible:
					continue
				var map := {}                                     # número en el skin → hueso y su matriz
				for i in m.skin.get_bind_count():
					var b := m.skin.get_bind_bone(i)
					if b < 0: b = sk.find_bone(m.skin.get_bind_name(i))
					map[i] = [b, sk.get_bone_global_rest(b) * m.skin.get_bind_pose(i)]
				for s in m.mesh.get_surface_count():
					var a := m.mesh.surface_get_arrays(s)
					var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
					var bo = a[Mesh.ARRAY_BONES]; var we = a[Mesh.ARRAY_WEIGHTS]
					var ix = a[Mesh.ARRAY_INDEX]
					if ix == null or ix.is_empty(): ix = PackedInt32Array(range(v.size()))
					var n: int = bo.size() / v.size()
					var nuevo := {}
					for k in v.size():
						var w := {}; var q := Vector3.ZERO; var mano := 0.0
						for j in n:
							var ww: float = we[k * n + j]
							if ww <= 0.0: continue
							var e: Array = map[bo[k * n + j]]
							w[e[0]] = float(w.get(e[0], 0.0)) + ww
							q += (e[1] as Transform3D) * v[k] * ww
							if str(sk.get_bone_name(e[0])).begins_with("mixamorig_%sHand" % lado): mano += ww
						if mano < 0.25: continue
						nuevo[k] = P.size()
						P.append([q.x, q.y, q.z]); W.append(w)
					for t in range(0, ix.size(), 3):
						if nuevo.has(ix[t]) and nuevo.has(ix[t + 1]) and nuevo.has(ix[t + 2]):
							F.append([nuevo[ix[t]], nuevo[ix[t + 2]], nuevo[ix[t + 1]]])     # Godot: horarias → antihorarias
			d[lado] = {"P": P, "W": W, "F": F}
			print(id, " ", lado, " puntos ", P.size(), " caras ", F.size())
		var f := FileAccess.open(out + "/" + id + ".json", FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
		root.queue_free()
	get_tree().quit()
