// Cómo llega la luz del lugar a lo VIVO (systems/torre/luz_viva.gd pone el valor por instancia):
//   r ≥ 0  color y claridad del ambiente (multiplica) · r = −1  por la mira térmica: g = calor (1 vivo … 0,1 un objeto) · r = −2  por la mira nocturna: g = ganancia
//   por_lente: lo mismo, pero sólo adentro de la lente de una mira que está en el arma (lente.gd): x = 1 nocturna, 2 térmica · y = ganancia o calor. La lente es la
//   única vista cuadrada. Ahí se manda gris (nocturna) o magenta puro (calor): el color final lo pone lente_1p.gdshader.
instance uniform vec3 luz_sala = vec3(1.0);
instance uniform vec2 por_lente = vec2(0.0);
#define alumbrar(c, n, v) alumbrar_(c, n, v, VIEWPORT_SIZE)
vec3 alumbrar_(vec3 c, vec3 n, vec3 v, vec2 vista) {
	if (por_lente.x > 0.5 && vista.x == vista.y) {
		float q = dot(c, vec3(0.30, 0.59, 0.11));
		if (por_lente.x < 1.5) { return vec3(clamp((0.10 + pow(q, 0.72) * 1.05) * por_lente.y, 0.0, 1.0)); }
		return vec3(1.0, 0.0, 1.0) * clamp(por_lente.y * (0.62 + 0.30 * abs(dot(normalize(n), normalize(v))) + q * 0.22), 0.02, 1.0);
	}
	if (luz_sala.r >= 0.0) { return luz_sala == vec3(0.0) ? c * 0.8 : c * luz_sala; }      // cero justo: la placa no le dio lugar a esta malla
	float g = dot(c, vec3(0.30, 0.59, 0.11));
	if (luz_sala.r > -1.5) {
		float t = luz_sala.g * (0.62 + 0.30 * abs(dot(normalize(n), normalize(v))) + g * 0.22);
		return mix(vec3(0.05, 0.06, 0.10), vec3(1.0, 0.985, 0.93), clamp(t, 0.0, 1.0));
	}
	return mix(vec3(0.010, 0.055, 0.022), vec3(0.46, 1.0, 0.52), clamp((0.10 + pow(g, 0.72) * 1.05) * luz_sala.g, 0.0, 1.0));
}
