// Contorno de silueta (casco invertido): la misma malla un poco inflada, dibujada por detrás en tinta. Grosor casi
// constante en pantalla (crece con la distancia a la cámara). Funciona con personajes animados (piel).
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
global uniform float tech_line_w;
global uniform float tech_line_k;
uniform vec3 clip_c = vec3(0.0);
uniform vec3 clip_h = vec3(0.0);
uniform float clip_modo = 0.0;      // 0 nada · 1 oculta lo de ADENTRO de la caja (el cargador del arma) · -1 oculta lo de AFUERA (el cargador suelto)
varying vec3 mpos;
void vertex() {
	mpos = VERTEX;
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float dist = max(-vp.z, 0.5);
	// con la cámara acercada (mira de francotirador: campo angosto) el contorno se achica igual que el mundo; con el
	// campo normal (40°) queda como siempre
	float zoom_k = min(1.0, 2.747 / PROJECTION_MATRIX[1][1]);
	VERTEX += normalize(NORMAL) * tech_line_w * 0.0011 * dist * zoom_k;
}
void fragment() {
	if (clip_modo != 0.0) {
		vec3 q = abs(mpos - clip_c) - clip_h;
		bool dentro = max(q.x, max(q.y, q.z)) < 0.0;
		if ((clip_modo > 0.0) == dentro) { discard; }
	}
	if (tech_line_k < 0.02) { discard; }
	// primera persona: el casco invertido pegado al ojo (arma, brazos) se veía como un relleno oscuro, «el interior»
	if (-VERTEX.z < 0.3) { discard; }
	ALBEDO = mix(vec3(0.94), vec3(0.13, 0.13, 0.14), tech_line_k);
}
