// Bocanada de humo de un impacto: un cuadrado por impacto, animado con la lámina de tools/fx/humo.py (simulada). Todas salen en UN dibujo (MultiMesh de systems/fx/humo.gd).
// La niebla roja de un balazo en un cuerpo es lo mismo con otra lámina (niebla.png): ahí también se la ve desde atrás, cuando la bala sale por el otro lado.
// Elige la vista según desde dónde se mira la pared: de frente, a 45° o de costado (ahí el chorro sale en la dirección de la normal). Sin luz del motor: el color ya trae la del lugar.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled;
uniform sampler2D lamina : filter_linear, repeat_disable, hint_default_black;
uniform float ahora = 0.0;
uniform float punta = 1.35;       // cuánto más grande se dibuja de frente
uniform float aplana = 0.0;       // le saca fuerza a lo más cargado: niebla pareja en vez de una mancha maciza
uniform float sube = 0.12;        // m que se va para arriba al deshacerse (la niebla de sangre, para abajo)
varying flat vec2 ca;
varying flat vec2 cb;
varying flat float mezcla;
varying flat float brillo;
varying flat float frente;        // 1 = vista de frente (se desvanece en los cuatro bordes; de costado, no contra la pared)
varying float alfa;
varying vec3 tinta;
void vertex() {
	float u = mod(ahora - INSTANCE_CUSTOM.x + 16.0, 16.0) / max(INSTANCE_CUSTOM.y, 0.001);              // 0 recién salida · 1 se fue
	float lado = INSTANCE_CUSTOM.z * (1.0 + 0.30 * u);
	float s = fract(INSTANCE_CUSTOM.w);
	brillo = floor(INSTANCE_CUSTOM.w) * 0.1;                                             // 0 humo … 1 fuego (suma luz en vez de tapar)
	vec3 p = MODEL_MATRIX[3].xyz;
	vec3 n = normalize(MODEL_MATRIX[2].xyz);
	vec3 v = CAMERA_POSITION_WORLD - p;
	float d = length(v);
	v /= max(d, 0.001);
	float c = dot(n, v);
	vec3 up = n - v * c;
	c = abs(c);
	float fila;
	frente = step(0.86, c);
	float base;
	vec2 q = VERTEX.xy;
	if (c > 0.86) {                                                                      // de frente
		fila = s < 0.5 ? 0.0 : 2.0;
		base = 0.0;
		vec3 e = normalize(cross(abs(v.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), v));
		float g = s * 43.0;
		up = cross(v, e) * cos(g) + e * sin(g);
		lado *= punta;                                                                    // de frente se ve la punta del chorro: sin esto queda un puntito
	} else {
		fila = c > 0.42 ? 4.0 : 6.0;
		base = c > 0.42 ? 0.24 : 0.40;
		up = normalize(up);
		q.x *= s < 0.5 ? 1.0 : -1.0;
	}
	vec3 der = cross(up, v);
	vec3 w = p + n * 0.02 + vec3(0.0, sube * u * u, 0.0) + v * min(0.10, d * 0.3) + (der * q.x + up * (q.y + base)) * lado;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	if (INSTANCE_CUSTOM.y <= 0.0 || u >= 1.0) POSITION = vec4(3.0, 3.0, 3.0, 1.0);                        // apagada: no dibuja nada
	float f = pow(clamp(u, 0.0, 1.0), 0.62) * 15.0;
	mezcla = fract(f);
	float a = floor(f);
	float b = min(a + 1.0, 15.0);
	ca = vec2(mod(a, 8.0), fila + floor(a / 8.0));
	cb = vec2(mod(b, 8.0), fila + floor(b / 8.0));
	tinta = COLOR.rgb;
	alfa = COLOR.a * (1.0 - smoothstep(0.25, 1.0, u)) * smoothstep(0.25, 0.9, d);
}
void fragment() {
	vec2 q = clamp(UV, 0.01, 0.99);
	float m = mix(texture(lamina, (ca + q) / 8.0).r, texture(lamina, (cb + q) / 8.0).r, mezcla);
	vec2 b = smoothstep(vec2(0.0), vec2(0.14), min(UV, 1.0 - UV));
	m *= b.x * mix(UV.y < 0.5 ? b.y : 1.0, b.y, frente);                                 // la bocanada llega al borde del cuadro: sin esto se le ve el corte recto
	float cuerpo = aplana > 0.0 ? 1.35 - 0.65 * m : 1.0;                    // y el borde, más claro que el centro: se lee como nube y no como pintura
	m *= 1.0 - aplana * m;
	float a = m * alfa;
	ALBEDO = tinta * cuerpo * mix(a, m * m * alfa, brillo);                        // premultiplicado; en Compatibility el color sale a pantalla tal cual, sin conversión
	ALPHA = a * (1.0 - brillo);
}
