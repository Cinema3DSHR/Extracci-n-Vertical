extends Node
## Saca la malla y los marcadores de cada arma para resolver_agarre.py.   godot --headless --path . tools/brazos_1p/exportar_armas.tscn -- <carpeta>
## <modelo>.bin = triángulos (3 vértices × 3 float32, espacio del arma: −Z adelante) ; armas.json = marcadores y clase por modelo
const ActorS := preload("res://systems/actor/c90_actor.gd")

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var res := {}
	var all: Dictionary = Firearm.all_stats()
	for id in all:
		var w = Firearm.create(id)
		ActorS.ajustar_arma(w)
		var model := str(w.stats.model)
		var buf := PackedFloat32Array()
		var uvs := PackedFloat32Array()                              # <arma>.uv: los mismos vértices, para leer el color de su textura (tools/piezas/montajes.py)
		for mi in w.model.find_children("*", "MeshInstance3D", true, false):
			if not mi.visible: continue
			var xf := Transform3D(); var p: Node = mi
			while p != null and p != w:
				xf = (p as Node3D).transform * xf; p = p.get_parent()
			for s in mi.mesh.get_surface_count():
				var a = mi.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ix = a[Mesh.ARRAY_INDEX]
				if ix == null or ix.is_empty(): ix = PackedInt32Array(range(v.size()))
				for k in range(0, ix.size(), 3):
					for j in [0, 2, 1]:                                  # Godot: caras horarias → antihorarias
						var q: Vector3 = xf * v[ix[k + j]]
						buf.append_array(PackedFloat32Array([q.x, q.y, q.z]))
						var t: Vector2 = a[Mesh.ARRAY_TEX_UV][ix[k + j]] if a[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO
						uvs.append_array(PackedFloat32Array([t.x, t.y]))
		var f := FileAccess.open(out + "/" + str(id) + ".bin", FileAccess.WRITE); f.store_buffer(buf.to_byte_array()); f.close()
		f = FileAccess.open(out + "/" + str(id) + ".uv", FileAccess.WRITE); f.store_buffer(uvs.to_byte_array()); f.close()
		var mk: Dictionary = Firearm.models().get(model, {})
		var s0: Array = mk.get("markers", {}).get("Sight", [0, w.muzzle.y + 0.04, 0])
		res[id] = {"model": model, "clase": str(w.stats.get("class", "")), "pistola": w.is_pistol, "extendida": w.extended, "apoyo": w.support_kind, "grip": [w.grip.x, w.grip.y, w.grip.z],
			"support": [w.support.x, w.support.y, w.support.z], "muzzle": [w.muzzle.x, w.muzzle.y, w.muzzle.z], "sight": s0, "largo": w.length}
		w.free()
	var f := FileAccess.open(out + "/armas.json", FileAccess.WRITE); f.store_string(JSON.stringify(res, "\t")); f.close()
	print("armas ", res.size()); get_tree().quit()
