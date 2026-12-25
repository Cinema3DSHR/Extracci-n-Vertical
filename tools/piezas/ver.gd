extends Node3D
## Hoja con las armas y sus piezas puestas, para revisar que encajen.
##   xvfb-run -a -s "-screen 0 1920x1400x24" godot --path . --rendering-driver opengl3 tools/piezas/ver.tscn -- <salida.png> <mira,boca,…> <arma,arma…|todas:desde:cuántas> [lado|tres|frente] [columnas]
const PZ := preload("res://systems/actor/piezas.gd")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var ids: Array = a[2].split(",")
	if a[2].begins_with("todas"):
		var p := a[2].split(":")
		ids = Firearm.all_stats().keys().slice(int(p[1]), int(p[1]) + int(p[2]))
	var vista: String = a[3] if a.size() > 3 else "tres"
	var cols: int = int(a[4]) if a.size() > 4 else 4
	var filas := ceili(float(ids.size()) / cols)
	get_window().size = Vector2i(1920, mini(int(1920.0 / cols * 0.52) * filas, 2400))
	var amb := WorldEnvironment.new()
	amb.environment = Environment.new()
	amb.environment.background_mode = Environment.BG_COLOR
	amb.environment.background_color = Color("6f757b")
	add_child(amb)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.52 * filas
	cam.position = Vector3(0, 0, 10)
	cam.far = 30.0
	add_child(cam)
	cam.make_current()
	for i in ids.size():
		var w := Firearm.create(ids[i])
		var pz := {}
		for q in a[1].split(","):
			if q != "" and PZ.admite(ids[i], q): pz[str(PZ.ficha(q).s)] = q
			elif q != "" and PZ.ficha(q).get("s", "") == "mira" and PZ.admite(ids[i], "mira_rmr"): pz["mira"] = "mira_rmr"
		PZ.con_laser(w)                                               # como la lleva el jugador
		PZ.poner(w, pz)
		for mi in w.model.find_children("*", "MeshInstance3D", true, false):      # sin la línea de contorno: con cámara ortogonal sale enorme
			for k in mi.mesh.get_surface_count():
				var mt: Material = mi.get_active_material(k)
				if mt != null and mt.next_pass != null:
					mt = mt.duplicate()
					mt.next_pass = null
					mi.set_surface_override_material(k, mt)
		var n := Node3D.new()
		add_child(n)
		n.add_child(w)
		var largo := maxf(w.butt.z - w.muzzle.z, 0.30) + 0.10
		n.scale = Vector3.ONE * 0.93 / largo
		n.position = Vector3((i % cols) - (cols - 1) * 0.5, ((filas - 1) * 0.5 - floorf(float(i) / cols)) * 0.52, 0)
		n.rotation = {"lado": Vector3(0, PI * 0.5, 0), "tres": Vector3(0.35, PI * 0.5 + 0.55, 0), "frente": Vector3(0.12, 0.0, 0), "izq": Vector3(0.3, -PI * 0.5 - 0.5, 0)}[vista]
		w.position = -Vector3(0, w.muzzle.y - 0.02, (w.butt.z + w.muzzle.z) * 0.5)
		var t := Label3D.new()
		t.text = "%s  %s" % [ids[i], "" if pz.size() > 0 else "(ninguna)"]
		t.font_size = 26
		t.pixel_size = 0.001
		t.position = n.position + Vector3(-0.34, 0.235, 3)
		add_child(t)
	var cs := cam.size * 1920.0 / get_window().size.x * 0 + cam.size
	cam.size = maxf(cs, float(cols) * get_window().size.y / 1920.0)
	for k in 6: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0])
	print("listo ", ids.size())
	get_tree().quit()
