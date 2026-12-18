extends RefCounted
## Estilo de los personajes sobre el mapa prerenderizado C90: «color con la luz del render». Mantiene el color actual (colores de vértice del uniforme
## y del arma) pero lo tiñe con la luz del render de Blender: caras hacia el sol (noroeste, alto) cálidas y las del lado opuesto frías y más oscuras,
## sin luces ni sombras del motor (es un cálculo de color por cara dentro del shader, sin ninguna Light3D).
const SUN := "vec3(-0.5, 0.72, -0.48)"
const CODE := """shader_type spatial;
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
	vec3 a = use_vc ? vc : base.rgb;                       // colores reales (sin aplanar en niveles)
	float d = clamp(dot(n, normalize(SUN)) * 0.5 + 0.5, 0.0, 1.0);
	d = smoothstep(0.2, 0.85, d);
	float top = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 light = mix(c_shade, c_lit, clamp(d * 0.7 + top * 0.3, 0.0, 1.0));
	ALBEDO = a * light * 0.93;
}"""
static var _shader: Shader

static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE.replace("SUN", SUN)
	return _shader

## Activa o desactiva el estilo en un actor (y en lo que lleve: fusil, chaleco). Los materiales originales quedan intactos (se usan «surface override»).
static func apply(actor: Node, on: bool) -> void:
	for mi in actor.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.mesh is BoxMesh or m.mesh is SphereMesh or m.has_meta("no_tech"):
			continue
		if on and m.has_meta("c90_style"):
			continue                                   # ya tiene el estilo
		for i in m.mesh.get_surface_count():
			if not on:
				if m.has_meta("c90_style"):
					m.set_surface_override_material(i, null)
				continue
			var src := m.mesh.surface_get_material(i) as ShaderMaterial
			if src == null or src.shader == null:
				continue
			var path := src.shader.resource_path
			var vc := path.ends_with("tech_color_vc.gdshader")
			if not vc and not path.ends_with("tech_color.gdshader"):
				continue
			var sm := ShaderMaterial.new()
			sm.shader = shader()
			sm.set_shader_parameter("use_vc", vc)
			if not vc:
				var bc = src.get_shader_parameter("base")
				sm.set_shader_parameter("base", bc if bc != null else Color(0.8, 0.8, 0.8))
			sm.next_pass = src.next_pass
			m.set_surface_override_material(i, sm)
			m.set_meta("c90_style", true)
		if not on:
			m.remove_meta("c90_style")
