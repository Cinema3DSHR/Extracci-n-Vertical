extends Node3D
## Vista previa del LAB-02 SIN render de Blender (herramienta de revisión, no es el mapa del juego): arma las cajas de
## data/maps/laboratorio.json con colores planos, carteles con texto y luces de PREVISUALIZACIÓN de Godot en los puntos que
## después prende Cycles (en el juego no habrá luces del motor: la luz se hornea). Saca cortes por nivel y tomas interiores
## a la altura de la cámara de 3.ª persona.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tools/laboratorio/vista.tscn -- <carpeta> [toma ...]
const COL := {
	"losa": Color(0.32, 0.32, 0.33), "cielorraso": Color(0.62, 0.63, 0.64), "pared_lab": Color(0.78, 0.8, 0.8), "pared_ext": Color(0.55, 0.57, 0.58),
	"hormigon": Color(0.42, 0.42, 0.41), "hormigon_pulido": Color(0.5, 0.5, 0.5), "hormigon_claro": Color(0.72, 0.72, 0.7), "zocalo": Color(0.35, 0.37, 0.4),
	"vidrio_lab": Color(0.62, 0.8, 0.86, 0.22), "vidrio_ext": Color(0.2, 0.3, 0.38, 0.45), "marco_acero": Color(0.4, 0.43, 0.46),
	"franja_peligro": Color(0.85, 0.66, 0.1), "puerta_blindada": Color(0.36, 0.4, 0.42),
	"terrazo_claro": Color(0.7, 0.7, 0.68), "vinilico_gris": Color(0.52, 0.54, 0.55), "vinilico_verde": Color(0.42, 0.55, 0.5), "vinilico_azul": Color(0.4, 0.48, 0.58),
	"piso_tecnico": Color(0.45, 0.47, 0.5), "ceramica_blanca": Color(0.8, 0.8, 0.78), "alfombra_gris": Color(0.32, 0.33, 0.36),
	"chapa_antideslizante": Color(0.44, 0.46, 0.47), "tierra_mina": Color(0.3, 0.25, 0.19), "roca_tunel": Color(0.33, 0.29, 0.24), "patio_noche": Color(0.08, 0.09, 0.1),
	"acero_lab": Color(0.7, 0.72, 0.74), "acero_brillo": Color(0.82, 0.84, 0.86), "resina_negra": Color(0.08, 0.08, 0.09), "equipo_blanco": Color(0.88, 0.89, 0.88),
	"equipo_gris": Color(0.55, 0.57, 0.6), "metal_negro": Color(0.16, 0.16, 0.17), "metal_pintado": Color(0.36, 0.42, 0.46), "laminado_gris": Color(0.6, 0.6, 0.6),
	"tela_oscura": Color(0.2, 0.24, 0.3), "locker": Color(0.4, 0.46, 0.5), "rack": Color(0.2, 0.22, 0.25), "caja_carton": Color(0.6, 0.48, 0.32),
	"caja_blanca": Color(0.85, 0.85, 0.82), "biocaja": Color(0.85, 0.65, 0.1), "amarillo_bio": Color(0.92, 0.72, 0.08), "caja_verde": Color(0.3, 0.37, 0.24),
	"madera_palet": Color(0.55, 0.42, 0.28), "verde_maquina": Color(0.25, 0.4, 0.32), "panel_amarillo": Color(0.9, 0.75, 0.2), "rejilla": Color(0.25, 0.26, 0.27),
	"gris_electrico": Color(0.6, 0.62, 0.6), "acento": Color(0.25, 0.3, 0.35), "sabana_verde": Color(0.4, 0.6, 0.5), "oxido": Color(0.5, 0.28, 0.14),
	"mineral": Color(0.3, 0.28, 0.26), "madera_mina": Color(0.42, 0.3, 0.18), "rojo_extintor": Color(0.75, 0.08, 0.06), "maceta_blanca": Color(0.85, 0.85, 0.83),
	"hoja": Color(0.2, 0.42, 0.2), "pizarra": Color(0.9, 0.9, 0.88), "esquema": Color(0.3, 0.4, 0.7), "baranda": Color(0.8, 0.65, 0.1),
	"escalon": Color(0.52, 0.52, 0.52), "nariz_amarilla": Color(0.9, 0.7, 0.1), "acero_estructura": Color(0.3, 0.33, 0.36), "riel": Color(0.55, 0.55, 0.58),
	"durmiente": Color(0.3, 0.22, 0.14), "caño_azul": Color(0.2, 0.35, 0.6), "caño_gris": Color(0.5, 0.52, 0.54), "bandeja": Color(0.45, 0.47, 0.5),
	"panel_apagado": Color(0.55, 0.56, 0.58), "traje_amarillo": Color(0.9, 0.75, 0.15), "visor_traje": Color(0.3, 0.45, 0.5), "especimen": Color(0.05, 0.08, 0.06),
	"vidrio_ambar": Color(0.6, 0.35, 0.1), "vidrio_azul": Color(0.2, 0.35, 0.7), "vidrio_verde": Color(0.2, 0.55, 0.3), "vidrio_claro": Color(0.75, 0.85, 0.88),
	"reactivo_rojo": Color(0.7, 0.1, 0.1), "azul_seguridad": Color(0.15, 0.3, 0.75), "parante": Color(0.6, 0.62, 0.64), "farol_off": Color(0.25, 0.22, 0.18),
	"cartel_rojo": Color(0.7, 0.06, 0.05), "pared_baja": Color(0.36, 0.4, 0.44), "linea_A": Color(0.15, 0.65, 0.8), "linea_B": Color(0.9, 0.5, 0.18),
	"ducto": Color(0.6, 0.62, 0.64), "verde_seguridad": Color(0.1, 0.6, 0.3), "caño_rojo": Color(0.65, 0.1, 0.08), "gas_verde": Color(0.15, 0.45, 0.25),
	"gas_gris": Color(0.5, 0.52, 0.54), "gas_azul": Color(0.15, 0.3, 0.6), "bata_blanca": Color(0.92, 0.93, 0.92), "cartel_verde_pared": Color(0.05, 0.5, 0.25),
	"lector": Color(0.1, 0.1, 0.1),
}
## materiales que brillan (pantallas, paneles encendidos, líquidos, LED): color de emisión
const EMI := {"panel_luz": Color(0.95, 0.97, 1.0), "pantalla_on": Color(0.3, 0.55, 0.85), "led_verde": Color(0.2, 1.0, 0.35), "led_azul": Color(0.25, 0.5, 1.0),
	"led_rojo": Color(1.0, 0.15, 0.1), "led_blanco": Color(1, 1, 1), "liquido_verde": Color(0.3, 1.0, 0.45), "liquido_azul": Color(0.25, 0.55, 1.0),
	"liquido_ambar": Color(1.0, 0.62, 0.2), "luz_uv": Color(0.6, 0.35, 1.0), "panel_azul": Color(0.3, 0.5, 0.9), "farol_on": Color(1.0, 0.7, 0.3),
	"acento_A": Color(0.2, 0.8, 0.95), "acento_B": Color(1.0, 0.55, 0.2)}
## carteles: fondo y color del texto
const CARTEL := {"cartel": [Color(0.88, 0.88, 0.86), Color(0.1, 0.1, 0.12)], "cartel_amarillo": [Color(0.95, 0.75, 0.1), Color(0.08, 0.08, 0.08)],
	"cartel_rojo": [Color(0.72, 0.07, 0.06), Color(1, 1, 1)], "cartel_verde": [Color(0.05, 0.5, 0.25), Color(1, 1, 1)], "cartel_bio": [Color(0.95, 0.72, 0.05), Color(0.6, 0.0, 0.0)],
	"cartel_azul": [Color(0.1, 0.3, 0.7), Color(1, 1, 1)], "cartel_acento": [Color(0.1, 0.12, 0.15), Color(0.6, 0.9, 1.0)], "cartel_nivel": [Color(0.12, 0.13, 0.15), Color(1.0, 0.85, 0.2)],
	"cartel_placa": [Color(0.16, 0.18, 0.2), Color(0.92, 0.94, 0.96)]}
var out := "/tmp/lab"
var d: Dictionary
var _mats := {}
var nodos: Array = []           ## [MeshInstance3D / Label3D, parte]
var luces: Array = []           ## [OmniLight3D, dato]
var cam: Camera3D

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	var solo: Array = a.slice(1) if a.size() > 1 else []
	DirAccess.make_dir_recursive_absolute(out)
	d = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/laboratorio.json"))
	for f in d.pisos:
		var p := {"s": "box", "c": [float(f.x) + float(f.w) * 0.5, float(f.z) + float(f.d) * 0.5], "y0": float(f.y) - 0.01, "t": [float(f.w), 0.012, float(f.d)],
			"rot": 0.0, "m": f.m, "nivel": f.nivel, "tag": "piso"}
		_pieza(p)
	for p in d.partes:
		_pieza(p)
	for l in d.luces:
		if not bool(l.on):
			continue
		var o := OmniLight3D.new()
		var c: Array = l.color
		o.light_color = Color(float(c[0]), float(c[1]), float(c[2]))
		o.light_energy = clampf(float(l.e) / 120.0, 0.25, 3.0)
		o.omni_range = float(l.rango) if float(l.rango) > 0.0 else 6.0
		o.omni_attenuation = 1.4
		o.position = Vector3(float(l.c[0]), float(l.y), float(l.c[1]))
		o.visible = false
		add_child(o)
		luces.append([o, l])
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.025, 0.035)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.62, 0.72)
	env.environment.ambient_light_energy = 0.16
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.glow_enabled = true
	env.environment.glow_intensity = 0.6
	add_child(env)
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 300.0
	add_child(cam)
	cam.make_current()
	var Y := 4.6
	# [posición, mira, corte: altura máxima visible (−99 = sin corte), nivel mínimo visible, fov]
	var tomas := {
		"corte_PB": [Vector3(37, 52, 64), Vector3(37, 0, 14), 2.75, -1.0, 45.0],
		"corte_P1": [Vector3(37, 56, 64), Vector3(37, Y, 14), Y + 2.75, 3.0, 45.0],
		"corte_S": [Vector3(37, 46, 62), Vector3(37, -Y, 14), -Y + 2.75, -99.0, 45.0],
		"vestibulo_A": [Vector3(9.3, 2.1, 29.3), Vector3(2.5, 1.0, 19.0), 99.0, -99.0, 70.0],
		"analisis_A": [Vector3(21.6, 2.4, 29.2), Vector3(12.0, 0.6, 19.5), 99.0, -99.0, 70.0],
		"genetica_A": [Vector3(21.6, Y + 2.4, 29.2), Vector3(12.0, Y + 0.6, 19.5), 99.0, -99.0, 70.0],
		"control_A": [Vector3(9.3, Y + 2.1, 9.4), Vector3(3.5, Y + 0.8, 0.5), 99.0, -99.0, 70.0],
		"servidores_A": [Vector3(8.5, 2.0, 9.4), Vector3(1.5, 1.0, 1.0), 99.0, -99.0, 70.0],
		"esclusa_A": [Vector3(17.0, 2.1, 0.8), Vector3(23.5, 1.0, 15.0), 99.0, -99.0, 70.0],
		"galeria_nucleo": [Vector3(25.2, 2.0, 16.6), Vector3(40.0, 1.3, 14.6), 99.0, -99.0, 70.0],
		"puente": [Vector3(24.6, Y + 1.9, 7.2), Vector3(49.0, Y + 1.3, 4.5), 99.0, -99.0, 70.0],
		"tunel": [Vector3(24.8, -Y + 1.9, 23.2), Vector3(49.0, -Y + 1.0, 25.5), 99.0, -99.0, 70.0],
		"maquinas_A": [Vector3(23.4, -Y + 2.6, 9.4), Vector3(11.0, -Y + 0.8, 1.0), 99.0, -99.0, 70.0],
		"anden_A": [Vector3(10.6, -Y + 2.3, 29.4), Vector3(23.5, -Y + 1.0, 23.0), 99.0, -99.0, 70.0],
		"escalera_A": [Vector3(5.6, 2.3, 17.7), Vector3(1.6, -0.6, 12.2), 99.0, -99.0, 75.0],
		"vestuario_A": [Vector3(9.4, Y + 2.0, 18.6), Vector3(2.0, Y + 1.0, 28.0), 99.0, -99.0, 70.0],
	}
	for k in tomas:
		if not solo.is_empty() and not solo.has(k):
			continue
		var t: Array = tomas[k]
		_corte(float(t[2]), float(t[3]), k.begins_with("corte"))
		cam.fov = float(t[4])
		cam.global_position = t[0]
		cam.look_at(t[1], Vector3.UP)
		_luces_cerca(t[0], 70.0 if k.begins_with("corte") else 26.0)
		for _i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("lab_%s.png" % k))
		print("toma ", k)
	get_tree().quit()

## Corte: oculta lo que está por encima de `alto` y, si `minimo` > −99, lo que es de niveles más bajos que ese piso (no se ve igual).
func _corte(alto: float, minimo: float, es_corte: bool) -> void:
	for n in nodos:
		var p: Dictionary = n[1]
		var y0 := float(p.y0)
		var vis := y0 < alto
		if es_corte and str(p.get("nivel", "")) == "exterior" and str(p.get("tag", "")) != "piso":
			vis = false
		if es_corte and minimo > -99.0 and y0 + float(p.t[1]) < minimo - 0.6 and str(p.get("nivel", "")) != "exterior":
			vis = false
		if es_corte and alto < 0.0 and str(p.get("nivel", "")) == "exterior":
			vis = false
		(n[0] as Node3D).visible = vis

func _luces_cerca(pos: Vector3, r: float) -> void:
	for l in luces:
		(l[0] as OmniLight3D).visible = (l[0] as OmniLight3D).position.distance_to(pos) < r

func _mat(m: String) -> Material:
	if _mats.has(m):
		return _mats[m]
	var sm := StandardMaterial3D.new()
	var c: Color = COL.get(m, Color(0.6, 0.6, 0.6))
	if m.begins_with("acento_"):
		c = EMI[m]
	sm.albedo_color = c
	sm.roughness = 0.75
	if c.a < 1.0:
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.roughness = 0.1
		sm.metallic = 0.3
	if EMI.has(m):
		sm.albedo_color = EMI[m] * 0.6
		sm.emission_enabled = true
		sm.emission = EMI[m]
		sm.emission_energy_multiplier = 1.6
	if m.begins_with("acero") or m in ["riel", "baranda", "acero_estructura"]:
		sm.metallic = 0.5
		sm.roughness = 0.45
	_mats[m] = sm
	return sm

func _pieza(p: Dictionary) -> void:
	var t: Array = p.t
	var cc: Array = p.c
	var pos := Vector3(float(cc[0]), float(p.y0) + float(t[1]) * 0.5, float(cc[1]))
	var rot := -deg_to_rad(float(p.rot))
	var s := str(p.s)
	var mi := MeshInstance3D.new()
	if s == "cartel":
		var cm: Array = CARTEL.get(str(p.m), CARTEL["cartel"])
		var bm := BoxMesh.new()
		bm.size = Vector3(float(t[0]), float(t[1]), 0.03)
		mi.mesh = bm
		var sm := StandardMaterial3D.new()
		sm.albedo_color = cm[0]
		sm.emission_enabled = true
		sm.emission = cm[0]
		sm.emission_energy_multiplier = 0.35
		mi.material_override = sm
		mi.position = pos
		mi.rotation.y = rot
		add_child(mi)
		nodos.append([mi, p])
		var lb := Label3D.new()
		var txt := str(p.texto)
		lb.text = txt
		lb.font_size = 64
		lb.outline_size = 0
		lb.modulate = cm[1]
		var alto_txt := float(t[1]) * (0.5 if str(p.get("sub", "")) != "" else 0.7)
		lb.pixel_size = minf(alto_txt / 64.0, float(t[0]) * 0.92 / (maxf(txt.length(), 1) * 0.6 * 64.0))
		lb.position = pos + Basis(Vector3.UP, rot) * Vector3(0, float(t[1]) * (0.12 if str(p.get("sub", "")) != "" else 0.0), 0.02)
		lb.rotation.y = rot
		lb.shaded = false
		lb.double_sided = false
		add_child(lb)
		nodos.append([lb, p])
		if str(p.get("sub", "")) != "":
			var l2 := Label3D.new()
			l2.text = str(p.sub)
			l2.font_size = 64
			l2.outline_size = 0
			l2.modulate = cm[1]
			l2.pixel_size = minf(float(t[1]) * 0.24 / 64.0, float(t[0]) * 0.92 / (maxf(str(p.sub).length(), 1) * 0.6 * 64.0))
			l2.position = pos + Basis(Vector3.UP, rot) * Vector3(0, -float(t[1]) * 0.3, 0.02)
			l2.rotation.y = rot
			l2.double_sided = false
			add_child(l2)
			nodos.append([l2, p])
		return
	if s == "box":
		var bm := BoxMesh.new()
		bm.size = Vector3(maxf(float(t[0]), 0.005), maxf(float(t[1]), 0.003), maxf(float(t[2]), 0.005))
		mi.mesh = bm
	elif s == "sph":
		var sp := SphereMesh.new()
		sp.radius = float(t[0]) * 0.5
		sp.height = float(t[1])
		sp.radial_segments = 16
		sp.rings = 8
		mi.mesh = sp
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = float(t[0]) * 0.5
		cm.bottom_radius = float(t[0]) * 0.5
		cm.height = float(t[1])
		cm.radial_segments = 16
		mi.mesh = cm
	mi.material_override = _mat(str(p.m))
	mi.position = pos
	mi.rotation.y = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	nodos.append([mi, p])
