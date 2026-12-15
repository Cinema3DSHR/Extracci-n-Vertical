extends RefCounted
## «RED DE LUZ» de la Hacienda: los personajes y las hojas de las puertas toman la luz del RENDER según dónde están parados.
## Blender pinta una lámina blanca a 1,0 m de altura que sólo ve la cámara (no tapa luz ni hace sombra) iluminada por todas las
## luces de la escena, vista desde arriba a 8 px/m (assets/hacienda/<estilo>/luz.webp, ~672×384 px, unos 60 KB).
## El shader lee ese píxel por la posición XZ de cada vértice y multiplica el color: bajo una lámpara el operador se aclara, en un
## pasillo sin luz casi desaparece, junto a un tacho de fuego se tiñe de naranja, bajo la baliza de emergencia de rojo.
## NO usa luces, sombras ni niebla del motor (regla del dueño para mapas prerenderizados): es una lectura de textura por vértice.
## Sin class_name (paquete de código).

const CODE := """shader_type spatial;
render_mode unshaded, cull_back;
uniform bool use_vc = true;
uniform vec4 base : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform float levels = 6.0;
uniform sampler2D luz : source_color, filter_linear, repeat_disable;
uniform vec4 luz_rect = vec4(0.0, 0.0, 84.0, 48.0);   // x0, z0, ancho, fondo (m)
uniform float ganancia = 1.25;                         // la lámina es gris 0,8: 1/0,8
uniform float piso = 0.05;                             // mínimo para que el propio operador no desaparezca del todo
varying vec3 vc;
varying vec3 lz;
varying float top;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 uv = (wp.xz - luz_rect.xy) / luz_rect.zw;
	vec3 t = max(textureLod(luz, uv, 0.0).rgb * ganancia, vec3(piso));
	float br = max(t.r, max(t.g, t.b));                    // cuánta luz hay (el rojo de emergencia no cuenta como «poca luz»)
	lz = mix(vec3(br), t, 0.6);                            // el tono se tiñe pero el uniforme no se pierde en el rojo
	top = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);
	vc = COLOR.rgb;
}
void fragment() {
	vec3 a = use_vc ? floor(vc * levels + 0.5) / levels : base.rgb;
	ALBEDO = a * lz * mix(0.72, 1.0, top);
}"""

const SHADOW_CODE := """shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D luz : source_color, filter_linear, repeat_disable;
uniform vec4 luz_rect = vec4(0.0, 0.0, 84.0, 48.0);
uniform float fuerza = 0.75;
varying float k;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 l = textureLod(luz, (wp.xz - luz_rect.xy) / luz_rect.zw, 0.0).rgb;
	k = clamp(max(l.r, max(l.g, l.b)) * 1.6, 0.0, 1.0);    // sin luz no hay sombra que se note
}
void fragment() {
	float d = abs(UV.y - 0.5) * 2.0;                       // 0 sobre la hoja, 1 en el borde de la mancha
	float e = smoothstep(1.0, 0.15, d) * smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.9, UV.x);
	ALBEDO = vec3(1.0 - e * fuerza * k);
}"""

static var _shader: Shader
static var _shadow: Shader
static var tex: Texture2D
static var rect := Vector4(0, 0, 84, 48)

static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	return _shader

static func shadow_shader() -> Shader:
	if _shadow == null:
		_shadow = Shader.new()
		_shadow.code = SHADOW_CODE
	return _shadow

## Carga la red de luz de un estilo. Sin archivo queda blanca (luz plena), así la prueba funciona aunque falte el render.
static func load_style(path: String, map_rect: Rect2) -> bool:
	rect = Vector4(map_rect.position.x, map_rect.position.y, map_rect.size.x, map_rect.size.y)
	tex = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
		img.fill(Color(0.8, 0.8, 0.8))
		tex = ImageTexture.create_from_image(img)
		return false
	return true

static func material(color: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = shader()
	sm.set_shader_parameter("use_vc", false)
	sm.set_shader_parameter("base", color)
	_bind(sm)
	return sm

static func shadow_material() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = shadow_shader()
	_bind(sm)
	return sm

static func _bind(sm: ShaderMaterial) -> void:
	sm.set_shader_parameter("luz", tex)
	sm.set_shader_parameter("luz_rect", rect)

## Igual que c90_style.apply (misma firma, para que c90_game lo use en su lugar). Reemplaza cada material tech_color del actor (el del
## mesh, el «surface override» o el material_override, que manda sobre los otros) por la red de luz y guarda los originales para volver.
## Las pieles de línea vienen marcadas no_tech (TechView no las toca); acá sí se tiñen. Láser, domo y similares no son tech_color: quedan igual.
static func apply(actor: Node, on: bool) -> void:
	for mi in actor.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		if on == m.has_meta("hacienda_luz"):
			continue
		if not on:
			var orig: Array = m.get_meta("hacienda_luz")
			m.material_override = orig[0]
			for i in mini(orig.size() - 1, m.mesh.get_surface_count()):
				m.set_surface_override_material(i, orig[i + 1])
			m.remove_meta("hacienda_luz")
			continue
		var orig: Array = [m.material_override]
		var any := false
		var floor_v := 0.35 if actor.get("is_player") or actor.get("team") == 0 else 0.1     # el jugador y su equipo siempre se ven; el rival se pierde en lo oscuro
		var mo := _convert(m.material_override, floor_v)
		if mo:
			m.material_override = mo
			any = true
		for i in m.mesh.get_surface_count():
			var ov := m.get_surface_override_material(i)
			orig.append(ov)
			var sm := _convert(ov if ov != null else m.mesh.surface_get_material(i), floor_v)
			if sm:
				m.set_surface_override_material(i, sm)
				any = true
		if any:
			m.set_meta("hacienda_luz", orig)

static func _convert(src_m: Material, floor_v := 0.06) -> ShaderMaterial:
	var src := src_m as ShaderMaterial
	if src == null or src.shader == null:
		return null
	var path := src.shader.resource_path
	var vc := path.ends_with("tech_color_vc.gdshader")
	if not vc and not path.ends_with("tech_color.gdshader"):
		return null
	var sm := ShaderMaterial.new()
	sm.shader = shader()
	sm.set_shader_parameter("use_vc", vc)
	sm.set_shader_parameter("piso", floor_v)
	if not vc:
		var bc = src.get_shader_parameter("base")
		sm.set_shader_parameter("base", bc if bc != null else Color(0.8, 0.8, 0.8))
	_bind(sm)
	sm.next_pass = src.next_pass
	return sm
