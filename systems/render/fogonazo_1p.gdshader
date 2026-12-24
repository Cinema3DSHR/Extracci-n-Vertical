// Fogonazo de 1.ª persona: estrella dibujada por cuenta (sin textura), suma de luz, un cuadro o dos.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
#include "res://systems/render/vista_1p.gdshaderinc"
uniform float fuerza = 1.0;
uniform float semilla = 0.0;
void vertex() {
	POSITION = proyectar_1p(VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0), VIEWPORT_SIZE, PROJECTION_MATRIX[1][1]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float puntas = 0.42 + 0.30 * cos(a * 5.0 + semilla) + 0.16 * cos(a * 3.0 - semilla * 2.3);
	float k = clamp(1.0 - r / max(puntas, 0.08), 0.0, 1.0);
	float nucleo = clamp(1.0 - r / 0.26, 0.0, 1.0);
	ALBEDO = (vec3(1.0, 0.52, 0.16) * k * k * 1.6 + vec3(1.0, 0.86, 0.6) * nucleo * 1.4) * fuerza;
}
