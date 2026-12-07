extends Node
## Arma Aurora con el MISMO TowerBuilder del juego (sin enemigos ni objetos) y exporta SOLO la estructura visible a GLB
## para que Blender le agregue texturas reales, luces y detalle. Las colisiones del juego no cambian.
## Uso: godot --headless --path . tools/aurora/exportar_glb.tscn -- <salida.glb>

func _ready() -> void:
	var tb := TowerBuilder.new()
	add_child(tb)
	tb.build(Aurora.data())
	var root := Node3D.new()
	root.name = "Aurora"
	_collect(tb, root, tb.global_transform)
	var path := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "aurora.glb"
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_scene(root, st)
	if err == OK:
		err = doc.write_to_filesystem(st, path)
	print("GLB: ", path, " err=", err, " mallas=", root.get_child_count())
	get_tree().quit(0 if err == OK else 1)

func _collect(tb: Node, root: Node3D, _xf: Transform3D) -> void:
	## Sólo la estructura: mallas hijas directas del edificio y de cada piso/azotea (losas, paredes, tarimas, escaleras, ascensor).
	## Sin actores, cajas, pickups, velos ni fondo lejano.
	var lvl: Array = [tb]
	for c in tb.get_children():
		if c is Node3D and (str(c.name).begins_with("Piso") or str(c.name).begins_with("Azotea")):
			lvl.append(c)
	for n in lvl:
		for c in n.get_children():
			if c is MeshInstance3D and c.mesh != null and c.visible and not (tb as TowerBuilder).covers.values().has(c):
				var a: AABB = c.mesh.get_aabb()
				if a.size.length() > 150.0 or c.get_parent() == tb and str(c.name).begins_with("_Mesh") and a.size.y < 0.01:
					continue
				var m := MeshInstance3D.new()
				m.mesh = c.mesh
				m.name = "%s__%s" % [n.name, c.name]
				root.add_child(m)
				m.global_transform = c.global_transform
