// Superficie «pintada» del mapa vertical: color sólido por pieza (como tech_flat) + luz y sombra DIBUJADAS en la propia superficie,
// sin luces reales ni texturas: zócalo oscuro con franja amarilla en las paredes, charco de luz cálida bajo cada lámpara, oscurecimiento
// de contacto contra pisos y techos, y brillo de piso tipo cemento pulido. Una sola pasada, unas pocas decenas de operaciones por píxel.
shader_type spatial;
render_mode unshaded, cull_back;
global uniform float tech_shade;
global uniform float tech_contrast;
uniform vec3 base_color : source_color = vec3(0.80, 0.78, 0.74);
uniform int paint = 0;                    // 0 liso (objetos) · 1 pared · 2 piso
uniform vec3 wain_color : source_color = vec3(0.30, 0.33, 0.40);       // zócalo
uniform vec3 stripe_color : source_color = vec3(0.96, 0.72, 0.12);     // franja de seguridad
uniform vec3 lamp_color : source_color = vec3(1.00, 0.82, 0.55);       // luz cálida de las lámparas
uniform float floor_h = 4.5;
uniform vec4 lamp_a[8];                   // focos reales por piso: x de hasta 4 lámparas (-999 = sin lámpara)
uniform vec4 lamp_b[8];                   // x de las lámparas 5 y 6 del piso (zw sin uso)
uniform vec3 line_color : source_color = vec3(0.10, 0.12, 0.17);       // línea de las franjas pintadas
uniform float lamp_y = 3.7;               // altura de las lámparas dentro del piso
uniform float strength = 1.0;             // 0 = sin luz pintada · 1 = completa
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = normalize(wn);
	float t;
	if (n.y > 0.6) t = 1.0;
	else if (n.y < -0.6) t = 0.78;
	else if (abs(n.z) > abs(n.x)) t = 0.94;
	else t = 0.86;
	t = mix(0.92, t, tech_shade);
	float fy = mod(wp.y, floor_h);
	vec3 col = base_color;
	if (paint == 1 && abs(n.z) > 0.7) {
		// zócalo azul acero hasta ~1,1 m, franja amarilla de ~0,3 m y pared clara arriba
		float wain = 1.0 - smoothstep(1.06, 1.1, fy);
		float stripe = smoothstep(1.06, 1.1, fy) * (1.0 - smoothstep(1.38, 1.42, fy));
		col = mix(col, wain_color, wain);
		col = mix(col, stripe_color, stripe);
		// línea dibujada en los bordes de cada franja (como el resto de la geometría)
		float ln = max(1.0 - smoothstep(0.012, 0.03, abs(fy - 1.08)), 1.0 - smoothstep(0.012, 0.03, abs(fy - 1.4)));
		col = mix(col, line_color, ln * 0.85);
	}
	// charco de luz de la lámpara más cercana (pared y piso): gaussiana horizontal por la altura de la lámpara
	int fi = clamp(int(floor(wp.y / floor_h)), 0, 7);
	vec4 la = lamp_a[fi];
	vec4 lb = lamp_b[fi];
	float dx = min(min(abs(wp.x - la.x), abs(wp.x - la.y)), min(min(abs(wp.x - la.z), abs(wp.x - la.w)), min(abs(wp.x - lb.x), abs(wp.x - lb.y))));
	float dy = fy - lamp_y;
	float pool = exp(-(dx * dx) * 0.085 - dy * dy * 0.38);
	float lit = 0.0;
	if (paint == 1) lit = pool * 0.62;
	else if (paint == 2) lit = exp(-(dx * dx) * 0.060) * 0.20;      // reflejo suave de la lámpara en el piso pulido
	else lit = pool * 0.30;
	// sombra de contacto: abajo (contra el piso) y arriba (contra el techo)
	float ao = mix(0.74, 1.0, smoothstep(0.0, 0.7, fy)) * mix(0.80, 1.0, 1.0 - smoothstep(floor_h - 0.8, floor_h - 0.05, fy));
	if (paint == 2) ao = 1.0;
	vec3 c = col * t * ao;
	c = mix(c * 0.90, c * (vec3(0.82) + lamp_color * 0.62), clamp(lit * 1.6, 0.0, 1.0) * strength);
	c += lamp_color * lit * 0.08 * strength;
	ALBEDO = mix(vec3(0.85), c, tech_contrast);
}
