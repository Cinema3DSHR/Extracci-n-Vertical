// Humo espeso de la granada de humo: doce copos por nube, un cuadrado cada uno, todos en UN dibujo (MultiMesh «nube» de systems/fx/humo.gd). Lámina: tools/fx/humo.py nube.
// Sin luz del motor: la luz de arriba ya está en la lámina (verde) y el color trae la del lugar. Pegado a la cámara el copo se borra: adentro se ve gris, sin pagar doce pantallas enteras.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled;
uniform sampler2D lamina : filter_linear, repeat_disable, hint_default_black;
uniform float ahora = 0.0;
varying flat vec2 celda;
varying float alfa;
varying vec3 tinta;
varying float alto;
varying flat vec2 tope;
void vertex() {
	float t = mod(ahora - INSTANCE_CUSTOM.x + 16.0, 16.0);
	float dura = max(INSTANCE_CUSTOM.y, 0.001);
	float s = INSTANCE_CUSTOM.w;
	float abre = 1.0 - exp(-t * 2.4);
	vec3 p = mix(MODEL_MATRIX[3].xyz - MODEL_MATRIX[2].xyz, MODEL_MATRIX[3].xyz, abre);      // [2] = de dónde salió: se abre desde la granada
	p += vec3(sin(t * 0.7 + s * 40.0), 0.6 * sin(t * 0.5 + s * 23.0), cos(t * 0.6 + s * 31.0)) * 0.10;
	vec3 v = CAMERA_POSITION_WORLD - p;
	float d = length(v);
	v /= max(d, 0.001);
	vec3 der = normalize(cross(abs(v.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), v));
	vec3 up = cross(v, der);
	float g = sin(t * 0.22 + s * 50.0) * 0.45;
	vec2 q = mat2(vec2(cos(g), sin(g)), vec2(-sin(g), cos(g))) * VERTEX.xy;
	q.x *= fract(s * 7.0) < 0.5 ? 1.0 : -1.0;
	vec3 w = p + (der * q.x + up * q.y) * INSTANCE_CUSTOM.z * (0.25 + 0.75 * abre) * (1.0 + 0.02 * t);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	alto = w.y;
	tope = MODEL_MATRIX[0].xy;                                                            // techo y piso del lugar: ahí se borra de a poco
	alfa = COLOR.a * smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(dura - 3.5, dura, t)) * smoothstep(0.35, 1.1, d);
	if (INSTANCE_CUSTOM.y <= 0.0 || t >= dura || alfa < 0.004) POSITION = vec4(3.0, 3.0, 3.0, 1.0);
	float k = floor(s * 4.0);
	celda = vec2(mod(k, 2.0), floor(k / 2.0));
	tinta = COLOR.rgb;
}
void fragment() {
	vec2 m = texture(lamina, (celda + clamp(UV, 0.01, 0.99)) * 0.5).rg;
	float a = m.r * alfa * clamp((tope.x - alto) * 2.2, 0.0, 1.0) * clamp((alto - tope.y) * 4.0, 0.0, 1.0);
	ALBEDO = tinta * (0.42 + 0.72 * m.g) * a;
	ALPHA = a;
}
