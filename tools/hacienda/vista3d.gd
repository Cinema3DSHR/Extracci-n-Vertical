extends Node3D
## Vista 3D de inspección de la Hacienda SIN render de Blender: arma cajas simples desde data/maps/hacienda.json y saca capturas desde arriba.
## Herramienta de revisión del plano (no es el mapa del juego). Uso:
##   xvfb-run -a -s "-screen 0 1800x1000x24" godot --path . --rendering-driver opengl3 tools/hacienda/vista3d.tscn -- <carpeta>
const COLORES := {
	"tierra": Color(0.36, 0.3, 0.2), "tierra_mina": Color(0.3, 0.24, 0.17), "hormigon": Color(0.5, 0.5, 0.5), "madera_calida": Color(0.55, 0.38, 0.22),
	"pared": Color(0.82, 0.8, 0.74), "pared_ext": Color(0.76, 0.72, 0.64), "roca": Color(0.42, 0.38, 0.34), "roca_col": Color(0.42, 0.38, 0.34),
	"follaje": Color(0.18, 0.42, 0.16), "madera_mina": Color(0.5, 0.33, 0.16), "puerta": Color(0.45, 0.3, 0.18), "riel": Color(0.7, 0.7, 0.72),
	"durmiente": Color(0.35, 0.24, 0.14), "tablon": Color(0.45, 0.32, 0.2), "farol": Color(1.0, 0.8, 0.3), "vela": Color(1.0, 0.85, 0.5), "baliza": Color(1.0, 0.2, 0.15),
	"vidrio": Color(0.6, 0.8, 0.9), "tapiado": Color(0.4, 0.28, 0.18),
	"metal_pintado": Color(0.36, 0.42, 0.38), "oxido": Color(0.6, 0.3, 0.15), "caja_militar": Color(0.35, 0.42, 0.25), "pintura_verde": Color(0.2, 0.4, 0.25),
	"grava": Color(0.55, 0.52, 0.47), "vereda": Color(0.6, 0.6, 0.58),
}
var out := "/tmp/vista3d"

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/hacienda.json"))
	var rect: Array = d.rect
	for f in d.pisos:                                          # pisos (lo primero = terreno)
		var c: Color = COLORES.get(str(f.m), Color(0.5, 0.45, 0.35))
		_box(Vector3(float(f.x) + float(f.w) * 0.5, float(f.y) - 0.05, float(f.z) + float(f.d) * 0.5), Vector3(float(f.w), 0.1, float(f.d)), 0.0, c * (1.0 if f.has("n") else 0.8))
	for p in d.partes:
		var m := str(p.m)
		if str(p.s) == "roca" or str(p.get("tag", "")) in ["vidrio", "dintel"]:
			continue
		var t: Array = p.t
		var cc: Array = p.c
		var col: Color = COLORES.get(m, Color(0.6, 0.4, 0.35))
		var pos := Vector3(float(cc[0]), float(p.y0) + float(t[1]) * 0.5, float(cc[1]))
		if str(p.s) == "box":
			_box(pos, Vector3(maxf(float(t[0]), 0.04), maxf(float(t[1]), 0.04), maxf(float(t[2]), 0.04)), float(p.rot), col)
		elif str(p.s) == "sph":
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = float(t[0]) * 0.5
			sm.height = float(t[1])
			mi.mesh = sm
			mi.material_override = _mat(col)
			mi.position = pos
			add_child(mi)
		else:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = float(t[0]) * 0.5
			cm.bottom_radius = float(t[0]) * 0.5
			cm.height = float(t[1])
			mi.mesh = cm
			mi.material_override = _mat(col)
			mi.position = pos
			add_child(mi)
	if d.has("objetivo"):                                      # carga y puntos de extracción (marcadores de inspección)
		var o: Dictionary = d.objetivo
		_marca(Vector3(float(o.carga[0]), 0.0, float(o.carga[1])), 1.2, Color(1.0, 0.85, 0.1))
		var cols := {"A": Color(0.2, 0.9, 0.3), "B": Color(0.2, 0.5, 1.0)}
		for k in o.extraccion:
			var e: Array = o.extraccion[k]
			_marca(Vector3(float(e[0]), 0.0, float(e[1])), float(e[2]), cols[k])
		for k in d.equipos:
			var pts: Array = d.equipos[k].puntos
			_marca(Vector3(float(pts[0][0]), 0.0, float(pts[0][1])), 1.0, cols[k] * 0.6)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.06, 0.07, 0.09)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.72, 0.8)
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.far = 400.0
	add_child(cam)
	cam.make_current()
	var views := {
		"todo_oblicua": [Vector3(42, 95, 110), Vector3(42, 0, 30)],
		"todo_cenital": [Vector3(42, 125, 36.1), Vector3(42, 0, 36)],
		"mina_oblicua": [Vector3(70, 55, 70), Vector3(70, 0, 25)],
		"mina_cenital": [Vector3(70, 62, 24.1), Vector3(70, 0, 24)],
		"casa_oblicua": [Vector3(26, 52, 62), Vector3(28, 0, 20)],
		"galpon_cenital": [Vector3(60, 52, 58.1), Vector3(60, 0, 58)],
		"galpon_oblicua": [Vector3(62, 38, 92), Vector3(62, 0, 56)],
	}
	for k in views:
		cam.global_position = views[k][0]
		cam.look_at(views[k][1], Vector3(0, 0, -1) if k.ends_with("cenital") else Vector3.UP)
		for _i in 4:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.path_join("vista3d_%s.png" % k))
	get_tree().quit()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func _box(pos: Vector3, size: Vector3, rot_deg: float, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c)
	mi.position = pos
	mi.rotation.y = -deg_to_rad(rot_deg)
	add_child(mi)

func _marca(pos: Vector3, r: float, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.12
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.1, 0)
	add_child(mi)
