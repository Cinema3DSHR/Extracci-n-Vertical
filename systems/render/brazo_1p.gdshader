// GUANTE Y MANGA de 1.ª persona (assets/brazos, hechos con tools/brazos_1p). Sin luces del motor: una luz fija y el cielo dentro del shader, como los personajes.
// tex_detalle: R relieve pintado (0,5 = neutro) · G rugosidad · B oclusión. tex_zonas: qué color del uniforme va en cada parte (c0 tela, R c1, G c2, B c3).
shader_type spatial;
render_mode unshaded, cull_back;
#include "res://systems/render/vista_1p.gdshaderinc"
uniform sampler2D tex_detalle : filter_linear_mipmap_anisotropic;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_zonas : filter_linear_mipmap;
uniform vec3 c0 : source_color;
uniform vec3 c1 : source_color;
uniform vec3 c2 : source_color;
uniform vec3 c3 : source_color;
uniform sampler2D camo : source_color, filter_linear_mipmap, repeat_enable;     // la tela del traje en la manga
uniform float con_camo = 0.0;
uniform float esc_camo = 1.0;
uniform float destello = 0.0;                 // el fogonazo ilumina la mano un instante
varying vec3 wn;
varying vec3 wt;
varying vec3 wb;
varying vec3 wp;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wt = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	wb = normalize((MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	wp = w.xyz;
	POSITION = proyectar_1p(VIEW_MATRIX * w, VIEWPORT_SIZE, PROJECTION_MATRIX[1][1]);
}
void fragment() {
	vec3 d = texture(tex_detalle, UV).rgb;
	vec3 z = texture(tex_zonas, UV).rgb;
	vec3 t = texture(tex_normal, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(1.0 - dot(t.xy, t.xy), 0.0));
	vec3 n = normalize(wt * t.x + wb * t.y + normalize(wn) * t.z);
	vec3 c = mix(mix(mix(c0, c1, z.r), c2, z.g), c3, z.b);
	c = mix(c, texture(camo, UV * esc_camo).rgb, con_camo) * d.r * 2.0;
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 l = normalize(vec3(-0.45, 0.75, 0.6));
	float cielo = n.y * 0.5 + 0.5;
	float sh = mix(0.34, 0.66, cielo) + 0.55 * smoothstep(-0.3, 1.0, dot(n, l));
	float s = pow(max(dot(normalize(l + v), n), 0.0), mix(70.0, 8.0, d.g)) * mix(0.30, 0.03, d.g);
	float f = pow(1.0 - max(dot(n, v), 0.0), 4.0) * 0.10 * (1.2 - d.g);
	ALBEDO = (c * sh + vec3(s + f) * sh) * d.b * (1.0 + destello * vec3(1.6, 1.1, 0.6));
}
