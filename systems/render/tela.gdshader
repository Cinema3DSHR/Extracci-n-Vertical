// MOCHILAS, CASCOS, CINTURONES, PLACAS Y PISTOLERA: una tela de camuflaje (assets/equipo/camo_*, en metros por UV2) con el detalle horneado de cada pieza (tools/equipo/equipo.py):
// tex_d: R tono (0,5 = neutro: pliegues, costuras, oclusión) · G qué es tela y qué es hebilla, goma o vidrio · B brillo · A 0 = la cruz del botiquín (rojo o blanco según G). Sin luces del motor: la luz fija de los personajes.
shader_type spatial;
render_mode unshaded, cull_back;
#include "res://systems/render/luz_sala.gdshaderinc"
uniform sampler2D tex_d : filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D camo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 duro : source_color = vec3(0.17, 0.175, 0.185);
uniform float trama = 1.7;                    // repeticiones por metro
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
	vec4 d = texture(tex_d, UV);
	vec3 t = texture(tex_n, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(1.0 - dot(t.xy, t.xy), 0.0));
	vec3 n = normalize(wt * t.x + wb * t.y + normalize(wn) * t.z);
	vec3 c = mix(mix(vec3(0.50, 0.012, 0.012), vec3(0.78, 0.77, 0.73), d.g), mix(duro, texture(camo, UV2 * trama).rgb, d.g), d.a) * d.r * 2.0;
	vec3 l = normalize(vec3(-0.45, 0.75, 0.6));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float sh = 0.52 + 0.50 * smoothstep(-0.7, 0.9, dot(n, l));
	float s = pow(max(dot(reflect(-l, n), v), 0.0), mix(8.0, 40.0, d.b)) * d.b * 0.5;
	ALBEDO = alumbrar((c * sh + vec3(s)), NORMAL, VIEW);
}
