// Cómo llega la luz del lugar a lo VIVO (systems/torre/luz_viva.gd pone el valor por instancia):
//   r ≥ 0  color y claridad del ambiente (multiplica) · r = −1  por la mira térmica: g = calor (1 vivo … 0,1 un objeto) · r = −2  por la mira nocturna: g = ganancia
instance uniform vec3 luz_sala = vec3(1.0);
vec3 alumbrar(vec3 c, vec3 n, vec3 v) {
	if (luz_sala.r >= 0.0) { return c * luz_sala; }
	float g = dot(c, vec3(0.30, 0.59, 0.11));
	if (luz_sala.r > -1.5) {
		float t = luz_sala.g * (0.62 + 0.30 * abs(dot(normalize(n), normalize(v))) + g * 0.22);
		return mix(vec3(0.05, 0.06, 0.10), vec3(1.0, 0.985, 0.93), clamp(t, 0.0, 1.0));
	}
	return mix(vec3(0.010, 0.055, 0.022), vec3(0.46, 1.0, 0.52), clamp((0.10 + pow(g, 0.72) * 1.05) * luz_sala.g, 0.0, 1.0));
}
