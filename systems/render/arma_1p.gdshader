shader_type spatial;
render_mode unshaded, cull_back;
#include "res://systems/render/arma_1p.gdshaderinc"
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wt = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	wb = normalize((MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	wp = w.xyz;
	POSITION = proyectar_1p(VIEW_MATRIX * w, VIEWPORT_SIZE, PROJECTION_MATRIX[1][1]);
}
void fragment() {
	ALBEDO = color_1p(UV, CAMERA_POSITION_WORLD);
}
