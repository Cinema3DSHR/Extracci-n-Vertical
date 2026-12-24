// Piezas simples de 1.ª persona (vaina, cartucho, cargador de pistola, cuchillo, máscara de la mira): un color con la luz fija.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://systems/render/vista_1p.gdshaderinc"
uniform vec3 color : source_color = vec3(0.5);
uniform float brillo = 0.2;
uniform float plano = 0.0;                    // 1 = color puro, sin luz
varying vec3 wn;
varying vec3 wp;
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	wp = w.xyz;
	POSITION = proyectar_1p(VIEW_MATRIX * w, VIEWPORT_SIZE, PROJECTION_MATRIX[1][1]);
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	n = dot(n, v) < 0.0 ? -n : n;
	vec3 l = normalize(vec3(-0.45, 0.75, 0.6));
	float sh = mix(0.40, 0.70, n.y * 0.5 + 0.5) + 0.45 * smoothstep(-0.4, 1.0, dot(n, l));
	float s = pow(max(dot(reflect(-v, n), l), 0.0), 24.0) * brillo;
	ALBEDO = mix(color * sh + vec3(s), color, plano);
}
