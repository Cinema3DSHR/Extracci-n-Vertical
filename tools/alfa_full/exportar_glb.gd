extends Node
## Arma Alfa Full con TODO el detalle (mismo AlfaFullBuilder del juego) y exporta, para que Blender/Cycles lo prerenderice:
##   · alfa_full.glb  → todas las mallas ESTÁTICAS (nombre "<n>__pbr_<material>"; los materiales PBR los rearma Blender);
##   · escena.json    → materiales PBR, decorado (id de GLB + transformación), luces, sol y medidas del mapa.
## Lo vivo (cajas, puertas, ascensor, actores, plataformas) NO se exporta: se dibuja en Godot.
## Uso: godot --headless --path . tools/alfa_full/exportar_glb.tscn -- <carpeta_salida>
const Builder := preload("res://systems/map/alfa_full_builder.gd")

func _ready() -> void:
	var out_dir := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "."
	DirAccess.make_dir_recursive_absolute(out_dir)
	var b = Builder.new()
	b.export_mode = true
	add_child(b)
	b.build(AlfaFull.data())
	var root := Node3D.new()
	root.name = "AlfaFull"
	var props := []
	var lamps := []
	var n_mesh := 0
	var skipped := 0
	var placeholder := {}                      # clave pbr → material marcador (Blender lo reemplaza)
	for n in b.find_children("*", "", true, false):
		if not (n is Node3D) or not (n as Node3D).is_visible_in_tree():
			continue
		if n is Light3D:
			if n is DirectionalLight3D or not b.is_static_visual(n):
				continue
			var l := n as Light3D
			var d := {"type": "spot" if n is SpotLight3D else "omni", "pos": _v(l.global_position), "color": [l.light_color.r, l.light_color.g, l.light_color.b],
				"energy": l.light_energy, "range": (l as SpotLight3D).spot_range if n is SpotLight3D else (l as OmniLight3D).omni_range}
			if n is SpotLight3D:
				d["angle"] = (l as SpotLight3D).spot_angle
				d["dir"] = _v(-l.global_transform.basis.z)
			lamps.append(d)
			continue
		if n.has_meta("prop_id"):
			props.append({"id": str(n.get_meta("prop_id")), "xf": _xf(n.global_transform)})
			continue
		if not (n is GeometryInstance3D) or not b.is_static_visual(n):
			continue
		if _inside_prop(n, b) or _is_cover(n, b):
			continue
		var mesh: Mesh = null
		var mat: Material = null
		var xf: Transform3D = (n as Node3D).global_transform
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
			mat = (n as MeshInstance3D).material_override
		elif n is MultiMeshInstance3D:
			mesh = _merge_multimesh(n as MultiMeshInstance3D)
			mat = (n as MultiMeshInstance3D).material_override
			xf = (n as Node3D).global_transform
		if mesh == null:
			continue
		var big: AABB = mesh.get_aabb()
		if big.size.length() > 150.0:
			skipped += 1
			continue
		var m2: Mesh = mesh.duplicate()
		for s in m2.get_surface_count():
			var sm: Material = mat if mat != null else m2.surface_get_material(s)
			if sm == null:
				sm = StandardMaterial3D.new()
			if sm is ShaderMaterial:
				var key: String = str(sm.get_meta("pbr_key", "dark"))
				if not placeholder.has(key):
					var pm := StandardMaterial3D.new()
					pm.resource_name = "pbr_" + key
					placeholder[key] = pm
				m2.surface_set_material(s, placeholder[key])
			else:
				m2.surface_set_material(s, sm)
		var mi := MeshInstance3D.new()
		mi.mesh = m2
		mi.name = "m%04d" % n_mesh
		root.add_child(mi)
		mi.global_transform = xf
		n_mesh += 1
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_scene(root, st)
	if err == OK:
		err = doc.write_to_filesystem(st, out_dir.path_join("alfa_full.glb"))
	var sun := b.get_node("Sol") as DirectionalLight3D
	var data := AlfaFull.data()
	var js := {
		"version": 1,
		"materiales": b.surf_defs,
		"props": props,
		"luces": lamps,
		"sol": {"dir": _v(-sun.global_transform.basis.z), "color": [sun.light_color.r, sun.light_color.g, sun.light_color.b], "energy": sun.light_energy},
		"piso_alto": float(data.get("floor_h", 4.5)),
		"pisos": (data.floors as Array).size(),
		"ancho": 60.0,
	}
	var f := FileAccess.open(out_dir.path_join("escena.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(js, "\t"))
	f.close()
	print("EXPORTADO: mallas=%d props=%d luces=%d omitidas=%d glb_err=%d" % [n_mesh, props.size(), lamps.size(), skipped, err])
	get_tree().quit(0 if err == OK else 1)

func _v(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

func _xf(t: Transform3D) -> Array:
	var b := t.basis
	return [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, t.origin.x, t.origin.y, t.origin.z]

func _inside_prop(n: Node, b: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != b:
		if p.has_meta("prop_id"):
			return true
		p = p.get_parent()
	return false

func _is_cover(n: Node, b) -> bool:
	return b.covers.values().has(n)

## Un MultiMesh (tornillos) → una sola malla con todas las instancias ya colocadas.
func _merge_multimesh(mmi: MultiMeshInstance3D) -> Mesh:
	var mm := mmi.multimesh
	if mm == null or mm.mesh == null:
		return null
	var st := SurfaceTool.new()
	var first := true
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		for s in mm.mesh.get_surface_count():
			st.append_from(mm.mesh, s, t)
	var m := st.commit()
	return m
