// Lo mismo, en la mano de la 1.ª persona (proyección propia: vista_1p.gdshaderinc).
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://systems/render/vista_1p.gdshaderinc"
#include "res://systems/render/objeto.gdshaderinc"
#include "res://systems/render/luz_sala.gdshaderinc"
void vertex() {
	EJES
	POSITION = proyectar_1p(VIEW_MATRIX * (MODEL_MATRIX * vec4(VERTEX, 1.0)), VIEWPORT_SIZE, PROJECTION_MATRIX[1][1]);
}
void fragment() { ALBEDO = alumbrar(pintar(UV, CAMERA_POSITION_WORLD), NORMAL, VIEW); }
