extends Node
## Variantes de ESTILO de los personajes sobre el mapa C90 prerenderizado (sólo para elegir; no cambia el juego).
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 tests/c90_estilos.tscn -- <carpeta>
const SUN := "vec3(-0.5, 0.72, -0.48)"      # hacia dónde está el sol del render (viene del noroeste, alto)
const CEL := """shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 c_light : source_color = vec3(1.0);
uniform vec3 c_mid : source_color = vec3(0.6);
uniform vec3 c_dark : source_color = vec3(0.25);
uniform float cuts = 3.0;
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = dot(n, normalize(SUN)) * 0.5 + 0.5;
	vec3 c = d > 0.66 ? c_light : (d > 0.36 ? c_mid : c_dark);
	if (cuts < 2.5) c = d > 0.5 ? c_light : c_dark;
	ALBEDO = c;
}"""
const SMOOTH := """shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 c_top : source_color = vec3(0.35);
uniform vec3 c_side : source_color = vec3(0.05);
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = clamp(dot(n, normalize(SUN)) * 0.5 + 0.5, 0.0, 1.0);
	d = d * d;
	ALBEDO = mix(c_side, c_top, d);
}"""
const OUTLINE := """shader_type spatial;
render_mode unshaded, cull_front;
uniform float w = 0.012;
uniform vec3 ink : source_color = vec3(0.02);
void vertex() { VERTEX += NORMAL * w; }
void fragment() { ALBEDO = ink; }"""
var g

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	await _w(40)
	g.controller.set_physics_process(false)
	g.player.global_position = Vector3(10.0, 0, 6.6)
	g.player.velocity = Vector3.ZERO
	g.player.aim_dir = Vector2(0, 1)
	g.camera._p = Vector3(10, 9.5, 6.6)
	await _w(40)
	var estilos := {
		"0_actual": null,
		"1_silueta_negra": _flat(Color(0.03, 0.03, 0.035), Color(0.03, 0.03, 0.035), 0.0),
		"2_silueta_blanca": _flat(Color(0.95, 0.95, 0.94), Color(0.95, 0.95, 0.94), 0.0),
		"3_negro_con_volumen": _smooth(Color(0.42, 0.43, 0.46), Color(0.03, 0.03, 0.04), Color(0.03, 0.03, 0.04), Color(0.03, 0.03, 0.04)),
		"4_caricatura_color": _cel(Color(0.78, 0.8, 0.62), Color(0.5, 0.55, 0.38), Color(0.24, 0.27, 0.2), 0.014, Color(0.03, 0.03, 0.03)),
		"5_caricatura_gris": _cel(Color(0.92, 0.92, 0.9), Color(0.62, 0.62, 0.6), Color(0.3, 0.3, 0.3), 0.014, Color(0.02, 0.02, 0.02)),
		"7_color_con_luz_render": "LIT",
		"6_mate_integrado": _cel(Color(0.55, 0.52, 0.46), Color(0.42, 0.4, 0.36), Color(0.3, 0.28, 0.25), 0.0, Color(0, 0, 0)),
	}
	for k in estilos:
		_apply(estilos[k])
		await _w(8)
		get_viewport().get_texture().get_image().save_png(out.path_join(k + ".png"))
	get_tree().quit()

func _sh(code: String) -> Shader:
	var s := Shader.new()
	s.code = code.replace("SUN", SUN)
	return s

func _flat(a: Color, b: Color, _x: float) -> Dictionary:
	return {"main": _cel_mat(a, a, b, 3.0), "outline": null}
func _cel_mat(l: Color, m: Color, d: Color, cuts: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _sh(CEL)
	mat.set_shader_parameter("c_light", l)
	mat.set_shader_parameter("c_mid", m)
	mat.set_shader_parameter("c_dark", d)
	mat.set_shader_parameter("cuts", cuts)
	return mat
func _cel(l: Color, m: Color, d: Color, w: float, ink: Color) -> Dictionary:
	var out = null
	if w > 0.0:
		out = ShaderMaterial.new()
		out.shader = _sh(OUTLINE)
		out.set_shader_parameter("w", w)
		out.set_shader_parameter("ink", ink)
	return {"main": _cel_mat(l, m, d, 3.0), "outline": out}
func _smooth(top: Color, side: Color, _a: Color, ink: Color) -> Dictionary:
	var mat := ShaderMaterial.new()
	mat.shader = _sh(SMOOTH)
	mat.set_shader_parameter("c_top", top)
	mat.set_shader_parameter("c_side", side)
	return {"main": mat, "outline": null}

var _saved := {}
const LIT := """shader_type spatial;
render_mode unshaded, cull_back;
uniform bool use_vc = true;
uniform vec4 base : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform float levels = 6.0;
uniform vec3 c_lit : source_color = vec3(1.04, 0.99, 0.9);
uniform vec3 c_shade : source_color = vec3(0.62, 0.64, 0.72);
varying vec3 wn;
varying vec3 vc;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = COLOR.rgb;
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 a = use_vc ? floor(vc * levels + 0.5) / levels : base.rgb;
	float d = clamp(dot(n, normalize(SUN)) * 0.5 + 0.5, 0.0, 1.0);
	d = smoothstep(0.2, 0.85, d);
	float top = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 light = mix(c_shade, c_lit, clamp(d * 0.7 + top * 0.3, 0.0, 1.0));
	ALBEDO = a * light * 0.93;
}"""
func _apply_lit() -> void:
	for a in [g.player] + g.npcs:
		for mi in a.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m == a.laser or m == a.laser_dot or m.mesh == null or m.mesh is BoxMesh or m.mesh is SphereMesh:
				continue
			for i in m.mesh.get_surface_count():
				var src := m.get_active_material(i) as ShaderMaterial
				if src == null or src.shader == null:
					continue
				var path := src.shader.resource_path
				if path.ends_with("tech_color_vc.gdshader") or path.ends_with("tech_color.gdshader"):
					var sm := ShaderMaterial.new()
					sm.shader = _sh(LIT)
					var vc := path.ends_with("tech_color_vc.gdshader")
					sm.set_shader_parameter("use_vc", vc)
					if not vc:
						var bc = src.get_shader_parameter("base")
						sm.set_shader_parameter("base", bc if bc != null else Color(0.8, 0.8, 0.8))
					m.set_surface_override_material(i, sm)

func _apply(st) -> void:
	for a in [g.player] + g.npcs:
		for mi in a.find_children("*", "MeshInstance3D", true, false):
			var m0 := mi as MeshInstance3D
			if m0.mesh != null:
				for i in m0.mesh.get_surface_count():
					m0.set_surface_override_material(i, null)
	for m in _saved:
		if is_instance_valid(m):
			(m as MeshInstance3D).material_override = _saved[m][0]
	if st is String:
		_apply_lit()
		return
	for a in [g.player] + g.npcs:
		for mi in a.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m == a.laser or m == a.laser_dot or m.mesh is BoxMesh or m.mesh is SphereMesh:
				continue
			if not _saved.has(m):
				_saved[m] = [m.material_override, m.material_overlay]
			if st == null:
				m.material_override = _saved[m][0]
				continue
			var mat: ShaderMaterial = (st.main as ShaderMaterial).duplicate()
			if st.outline != null:
				mat.next_pass = (st.outline as ShaderMaterial).duplicate()
			m.material_override = mat

func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
