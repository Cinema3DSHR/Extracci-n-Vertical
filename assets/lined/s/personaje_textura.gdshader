// Personaje con TEXTURAS PROPIAS horneadas en Blender (Cinema3DSHR, prerender/personajes/hornear_personaje.py): color (la oclusión
// ya viene multiplicada en el color) + mapa de normales (costuras, bolsillos, trama de la tela). Sin luces del motor (regla de los
// mapas prerenderizados): sombreado con una luz fija dentro del shader, como arma_textura, y un brillo muy leve (tela, goma del guante).
// Funciona con piel animada: el motor deforma VERTEX/NORMAL/TANGENT antes de vertex().
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform float brillo = 0.05;
uniform float dureza = 10.0;
varying vec3 wn;
varying vec3 wt;
varying vec3 wb;
varying vec3 wp;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wt = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	wb = normalize((MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 c = texture(tex_color, UV).rgb;
	vec3 tn = texture(tex_normal, UV).xyz * 2.0 - 1.0;
	vec3 n = normalize(wt * tn.x + wb * tn.y + normalize(wn) * tn.z);
	vec3 l = normalize(vec3(-0.45, 0.75, 0.6));
	float d = dot(n, l);
	float sh = 0.6 + 0.4 * smoothstep(-0.7, 0.9, d);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float s = max(dot(reflect(-l, n), v), 0.0);
	ALBEDO = c * sh + vec3(pow(s, dureza) * brillo);
}
