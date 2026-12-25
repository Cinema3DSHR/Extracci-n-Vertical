// OPERADOR CON TELA: el mismo sombreado de assets/lined/s/personaje_textura.gdshader, con el uniforme (camo_u) y el chaleco con sus bolsillos (camo_e) en la tela elegida.
// tex_traje (tools/trajes/trajes.py): R,G lugar sobre la tela · B 0 uniforme, 0,5 nada, 1 chaleco · A pliegues y costuras (0,5 = liso). Sin tela (con_u, con_e = 0) queda el uniforme de siempre.
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_traje : filter_linear;
uniform sampler2D tex_parche : source_color, filter_linear_mipmap;              // el muslo donde estaba la pistolera esculpida, repintado como el otro
uniform sampler2D camo_u : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D camo_e : source_color, filter_linear_mipmap, repeat_enable;
uniform float con_u = 0.0;
uniform float con_e = 0.0;
uniform float brillo = 0.05;
uniform float dureza = 10.0;
#include "res://systems/render/luz_sala.gdshaderinc"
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
	vec4 p = texture(tex_parche, UV);
	c = mix(c, p.rgb, p.a);
	vec4 m = texture(tex_traje, UV);
	vec2 q = (m.rg - 0.5) * 2.04;                 // metros × 1,7 repeticiones por metro (igual que la mochila)
	c = mix(c, texture(camo_u, q).rgb * m.a * 1.66, smoothstep(0.30, 0.18, m.b) * con_u);
	c = mix(c, texture(camo_e, q + vec2(0.37, 0.61)).rgb * m.a * 1.62, smoothstep(0.70, 0.82, m.b) * con_e);
	vec3 tn = texture(tex_normal, UV).xyz * 2.0 - 1.0;
	tn = mix(tn, vec3(0.0, 0.0, 1.0), p.a * 0.85);
	vec3 n = normalize(wt * tn.x + wb * tn.y + normalize(wn) * tn.z);
	vec3 l = normalize(vec3(-0.45, 0.75, 0.6));
	float sh = 0.6 + 0.4 * smoothstep(-0.7, 0.9, dot(n, l));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float s = max(dot(reflect(-l, n), v), 0.0);
	ALBEDO = alumbrar((c * sh + vec3(pow(s, dureza) * brillo)), NORMAL, VIEW);
}
