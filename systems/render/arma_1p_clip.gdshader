// Igual que arma_1p, con el recorte por caja del cambio de cargador (ver c90_arma_textura_clip): 1 = sin el cargador · −1 = sólo el cargador.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://systems/render/arma_1p.gdshaderinc"
uniform vec3 clip_c = vec3(0.0);
uniform vec3 clip_h = vec3(0.0);
uniform float clip_modo = 0.0;
varying vec3 mpos;
void vertex() {
	mpos = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wt = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	wb = normalize((MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	wp = w.xyz;
	POSITION = proyectar_1p(VIEW_MATRIX * w, VIEWPORT_SIZE, PROJECTION_MATRIX[1][1]);
}
void fragment() {
	vec3 q = abs(mpos - clip_c) - clip_h;
	if ((clip_modo > 0.0) == (max(q.x, max(q.y, q.z)) < 0.0)) { discard; }
	// por dentro es negro: el brocal vacío se ve hondo y no transparente
	ALBEDO = dot(normalize(wn), normalize(CAMERA_POSITION_WORLD - wp)) < -0.12 ? vec3(0.012) : color_1p(UV, CAMERA_POSITION_WORLD);
}
