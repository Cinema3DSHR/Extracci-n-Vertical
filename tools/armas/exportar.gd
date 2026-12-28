extends Node
## RETOPOLOGÍA DE LAS ARMAS, paso 1 de 3: saca las mallas en números sueltos, con el GRUPO de cada triángulo (tools/armas/README.md).
##   godot --headless --path . tools/armas/exportar.tscn -- <carpeta>
## Grupo (se suman): 1 = la mira de fábrica (se va al poner otra) · 2 = lo que saca la conversión · 4 = el cargador · 8 = la corredera o el bombeo.
## Los que se simplifican juntos son los de un mismo grupo: así cada parte se sigue pudiendo sacar o mover sola.
const PZ := preload("res://systems/actor/piezas.gd")
const ACT := preload("res://systems/actor/c90_actor.gd")

func _ready() -> void:
	var sal: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(sal)
	var partes = JSON.parse_string(FileAccess.get_file_as_string("res://data/partes_1p.json"))
	var ind := {}
	for id in Firearm.all_stats():
		var f := Firearm.create(id)
		ACT.ajustar_arma(f)
		var mis := f.model.find_children("*", "MeshInstance3D", true, false)
		assert(mis.size() == 1)
		var x := PZ._en_arma(mis[0], f)
		var mesh: Mesh = mis[0].mesh
		var mj := PZ.montaje(id)
		var bs := []
		for k in [[mj.get("saca", []), 1], [mj.kit.saca if mj.has("kit") else [], 2]]:
			for c in k[0]:
				bs.append([AABB(Vector3(c[0], c[1], c[2]), Vector3(c[3] - c[0], c[4] - c[1], c[5] - c[2])), k[1]])
		var caja = f.get_meta("mag_box") if f.has_meta("mag_box") else null
		var tam := mj.has("caja")                                       # el cargador, contando lo que entra en el cajón (no se ve): es lo que se va al poner el tambor
		var cj := AABB()
		if tam:
			var c: Array = mj.caja[0]
			var h: Array = mj.caja[1]
			cj = AABB(Vector3(c[0] - h[0], c[1] - h[1] - 0.01, c[2] - h[2]), Vector3(h[0], h[1], h[2]) * 2.0 + Vector3(0, 0.01 - 0.003, 0))
		elif caja != null:
			var h := Vector3(caja.h[0], caja.h[1], caja.h[2])
			bs.append([AABB(Vector3(caja.c[0], caja.c[1], caja.c[2]) - h, h * 2.0), 4])
		var o := FileAccess.open("%s/%s.bin" % [sal, id], FileAccess.WRITE)
		var van := 0
		var sup := []
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var uv = a[Mesh.ARRAY_TEX_UV]
			var den := []
			for b in bs:
				var d := PackedByteArray()
				d.resize(v.size())
				for i in v.size():
					d[i] = int((b[0] as AABB).has_point(x * v[i]))
				den.append(d)
			var car := PackedByteArray()                                # 0 lejos del cargador · 1 arriba o abajo de su caja · 2 adentro
			car.resize(v.size())
			for i in (v.size() if tam else 0):
				var p := x * v[i]
				car[i] = 2 if cj.has_point(p) else (1 if cj.has_point(Vector3(p.x, cj.position.y + 0.001, p.z)) else 0)
			var gr := PackedInt32Array()
			var tr: Array = partes[id].tramos[s] if partes.has(id) and s < partes[id].get("tramos", []).size() else []
			var ya: PackedInt32Array = mesh.get_meta("partes")[s].g if mesh.has_meta("partes") else PackedInt32Array()      # malla ya rehecha: los grupos los trae ella
			for t in ix.size() / 3:
				var g := 0
				for k in range(0, ya.size(), 3):
					if t * 3 >= ya[k + 1] and t * 3 < ya[k + 1] + ya[k + 2]:
						g = ya[k]
				for j in bs.size():
					if den[j][ix[t * 3]] + den[j][ix[t * 3 + 1]] + den[j][ix[t * 3 + 2]] == 3:
						g |= bs[j][1]
				var c3 := [car[ix[t * 3]], car[ix[t * 3 + 1]], car[ix[t * 3 + 2]]]
				if c3.min() > 0 and c3.max() == 2:
					g |= 4
				for q in mj.get("quita", []):
					if van >= int(q[0]) and van < int(q[0]) + int(q[1]):
						g |= 1
				for j in range(0, tr.size(), 2):
					if t * 3 >= int(tr[j]) and t * 3 < int(tr[j]) + int(tr[j + 1]):
						g |= 8
				gr.append(g)
				van += 1
			o.store_buffer(v.to_byte_array())
			o.store_buffer((a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
			if uv != null:
				o.store_buffer((uv as PackedVector2Array).to_byte_array())
			o.store_buffer(ix.to_byte_array())
			o.store_buffer(gr.to_byte_array())
			sup.append({"v": v.size(), "i": ix.size(), "uv": uv != null})
		o.close()
		ind[id] = {"modelo": str(f.stats.model), "sup": sup, "largo": f.length, "viaje": float(partes[id].viaje) if partes.has(id) else 0.0, "doble": bool(mis[0].mesh.surface_get_material(0).next_pass != null)}
		if caja != null:                                                # el recorte con que se dibuja sin cargador (arma_1p_clip)
			ind[id].clip = [caja.c, caja.h]
		f.free()
	# las piezas que se le ponen a un arma y todo lo que se cuelga o se lleva en la mano (assets/piezas y assets/equipo): un solo grupo
	for dir in ["res://assets/piezas/", "res://assets/equipo/"]:
		for a in ResourceLoader.list_directory(dir):
			if not a.ends_with(".glb"):
				continue
			var e := (load(dir + a) as PackedScene).instantiate()
			for mi in ([e] if e is MeshInstance3D else []) + e.find_children("*", "MeshInstance3D", true, false):
				var o := FileAccess.open("%s/%s.%s.bin" % [sal, a.get_basename(), mi.name], FileAccess.WRITE)
				var sup := []
				for s in mi.mesh.get_surface_count():
					var q: Array = mi.mesh.surface_get_arrays(s)
					o.store_buffer((q[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
					o.store_buffer((q[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
					if q[Mesh.ARRAY_TEX_UV] != null:
						o.store_buffer((q[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
					o.store_buffer((q[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
					var gr := PackedInt32Array()
					gr.resize(q[Mesh.ARRAY_INDEX].size() / 3)
					o.store_buffer(gr.to_byte_array())
					sup.append({"v": q[Mesh.ARRAY_VERTEX].size(), "i": q[Mesh.ARRAY_INDEX].size(), "uv": q[Mesh.ARRAY_TEX_UV] != null})
				ind["%s.%s" % [a.get_basename(), mi.name]] = {"pieza": "%s/%s" % [a.get_basename(), mi.name], "sup": sup}
			e.free()
	var j := FileAccess.open(sal + "/armas.json", FileAccess.WRITE)
	j.store_string(JSON.stringify(ind))
	j.close()
	print("LISTO ", ind.size(), " mallas")
	get_tree().quit()
