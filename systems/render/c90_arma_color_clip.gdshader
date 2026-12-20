// CAMBIO DE CARGADOR (c90_actor): igual que assets/lined/s/arma_color más un recorte por caja en el espacio del arma, para sacar el cargador
// de la malla única del arma durante la recarga y dibujar SÓLO el cargador en la mano. Vive en el paquete de código.
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 clip_c = vec3(0.0);
uniform vec3 clip_h = vec3(0.0);
uniform float clip_modo = 0.0;      // 0 nada · 1 oculta lo de ADENTRO de la caja (el cargador del arma) · -1 oculta lo de AFUERA (el cargador suelto)
varying vec3 mpos;
varying vec3 wn;
varying vec3 vc;
void vertex() {
	mpos = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = COLOR.rgb;
}
void fragment() {
	if (clip_modo != 0.0) {
		vec3 q = abs(mpos - clip_c) - clip_h;
		bool dentro = max(q.x, max(q.y, q.z)) < 0.0;
		if ((clip_modo > 0.0) == dentro) { discard; }
	}
	float d = dot(normalize(wn), normalize(vec3(-0.45, 0.75, 0.6)));
	ALBEDO = vc * (0.6 + 0.4 * smoothstep(-0.7, 0.9, d));
}
