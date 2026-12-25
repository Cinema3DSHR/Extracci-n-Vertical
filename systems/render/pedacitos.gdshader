// Pedacitos que saltan de la pared (cascote, astilla, chapa): seis por impacto, todos en un dibujo. El vuelo se calcula acá: nada se mueve desde el código.
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float ahora = 0.0;
varying flat vec3 tinta;
float azar(float n) { return fract(sin(n * 91.345) * 47453.5453); }
void vertex() {
	float t = mod(ahora - INSTANCE_CUSTOM.x + 16.0, 16.0);
	float u = t / max(INSTANCE_CUSTOM.y, 0.001);
	float s = INSTANCE_CUSTOM.w * 37.0 + UV2.x * 11.0;
	vec3 n = normalize(MODEL_MATRIX[2].xyz);
	vec3 e = normalize(cross(abs(n.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), n));
	vec3 f = cross(n, e);
	float a = azar(s) * 6.2832;
	float r = 0.75 * sqrt(azar(s + 1.7));
	vec3 vel = normalize(n + (e * cos(a) + f * sin(a)) * r) * mix(1.1, 3.8, azar(s + 3.1)) * INSTANCE_CUSTOM.z;
	float g = t * mix(6.0, 22.0, azar(s + 5.3));
	mat3 giro = mat3(vec3(cos(g), sin(g), 0.0), vec3(-sin(g), cos(g), 0.0), vec3(0.0, 0.0, 1.0)) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(a), sin(a)), vec3(0.0, -sin(a), cos(a)));
	float tam = mix(0.006, 0.019, azar(s + 7.9) * azar(s + 2.2)) * (1.0 - smoothstep(0.65, 1.0, u));
	vec3 w = MODEL_MATRIX[3].xyz + n * 0.015 + vel * t - vec3(0.0, 4.9 * t * t, 0.0) + giro * (VERTEX * tam);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	if (INSTANCE_CUSTOM.y <= 0.0 || u >= 1.0) POSITION = vec4(3.0, 3.0, 3.0, 1.0);
	tinta = COLOR.rgb * mix(0.62, 1.05, (giro * NORMAL).y * 0.5 + 0.5);
}
void fragment() {
	ALBEDO = tinta;
}
