// Estela de una bala: UNA línea de humo con el remolino adentro. Las dos hebras giran a menos distancia que el diámetro de la bala (o sea, que la boca del caño por la que salió)
// y al rato se funden en una sola (dueño 25/12/2026: «se debe ver como una línea de humo que deja la bala; juntalas más que la apertura de la boca del cañón que sea»).
// Es una cinta sola y las hebras se dibujan adentro, punto por punto; todas las estelas van en un dibujo (MultiMesh de systems/fx/humo.gd).
// La transformación trae el origen y, en la z, el tramo entero. INSTANCE_CUSTOM: cuándo salió, cuánto dura, calibre en mm, brillo y azar.
// UV2.x: 0 = humo · 1 = lo pegado a la bala; en la trazante y la incendiaria, la línea que brilla.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled;
uniform float ahora = 0.0;
const float VEL = 320.0;          // m/s a los que se dibuja correr la bala
const float VIDA = 0.75;          // s que tarda en irse el humo de cada punto
const float CHOQUE = 0.045;       // s que dura lo que va pegado a la bala
const float RADIO = 0.42;         // lo que se aparta cada hebra del centro, en calibres: entre las dos, 0,84 de la boca del caño
const float GIRO = 17.0;          // radianes por metro: una vuelta cada 37 cm
varying float alfa;
varying vec3 tinta;
varying float ang;                // por dónde va el remolino
varying float hebra;              // a cuánto del centro va cada hebra, en medios anchos de la cinta
varying float fino;               // ancho de cada hebra, igual
varying flat float suma;          // 1 = luz (no tapa lo de atrás)
varying flat float humo;
void vertex() {
	float t = mod(ahora - INSTANCE_CUSTOM.x + 16.0, 16.0);
	float cal = INSTANCE_CUSTOM.z * 0.001;
	float sem = fract(INSTANCE_CUSTOM.w) * 60.0;
	float brilla = step(1.0, INSTANCE_CUSTOM.w);
	vec3 d = MODEL_MATRIX[2].xyz;
	float l = length(d);
	vec3 tg = d / max(l, 0.001);
	float s0 = clamp(dot(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz, tg), 0.0, l);        // donde pasa más cerca de la cámara van más cortes
	float ka = pow(s0, 0.55);
	float kb = pow(l - s0, 0.55);
	float k0 = ka / max(ka + kb, 0.001);
	float s = UV.x < k0 ? s0 - s0 * pow((k0 - UV.x) / max(k0, 0.001), 1.818) : s0 + (l - s0) * pow((UV.x - k0) / max(1.0 - k0, 0.001), 1.818);
	float edad = t - s / VEL;                                                              // la bala pasó por acá hace…
	float f = clamp(edad / VIDA, 0.0, 1.0);
	vec3 p = MODEL_MATRIX[3].xyz + tg * s;
	float dist = length(CAMERA_POSITION_WORLD - p);
	float px = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);                  // lo que mide un punto de la pantalla ahí
	float w;
	humo = 1.0 - step(0.5, UV2.x);
	ang = s * GIRO + t * 6.0 + sem;
	hebra = 0.0;
	fino = 0.5;
	if (UV2.x < 0.5) {
		vec3 n1 = normalize(cross(tg, abs(tg.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 n2 = cross(tg, n1);
		float m = 0.014 * f * f;                                                           // el aire del lugar mueve la línea entera
		p += n1 * sin(s * 1.3 + sem + t * 3.1) * m + n2 * sin(s * 2.2 + sem + t * 2.3) * m + vec3(0.0, 0.030 * f * f, 0.0);
		float real = cal * (1.0 + 1.9 * f);                                                // medio ancho: recién salida, dos calibres de lado a lado
		w = max(real, px * 1.7);
		hebra = RADIO * cal / w;
		fino = max(cal * (0.30 + 0.75 * f), px * 0.85) / w;
		alfa = COLOR.a * pow(1.0 - f, 1.15) * step(0.0, edad) * step(edad, VIDA);
		alfa *= smoothstep(0.15, 1.3, s) * smoothstep(0.35, 1.3, dist) * smoothstep(-0.5, 0.6, (l - s) + 0.55);
		alfa *= mix(1.0, 0.62 + 0.38 * sin(s * 2.6 + sem) * sin(s * 5.9 + sem * 1.7), f);    // al irse se corta en jirones
		tinta = COLOR.rgb;
		suma = 0.0;
	} else {
		float u = clamp(edad / (brilla > 0.5 ? 0.16 : CHOQUE), 0.0, 1.0);
		w = max(cal * (0.5 + u), px * mix(0.9, 1.5, brilla));
		alfa = (brilla > 0.5 ? 1.0 : 0.40 * COLOR.a) * pow(1.0 - u, 1.6) * step(0.0, edad) * smoothstep(0.2, 1.5, s);
		tinta = brilla > 0.5 ? (INSTANCE_CUSTOM.w < 2.0 ? vec3(1.0, 0.36, 0.16) : vec3(1.0, 0.62, 0.20)) : COLOR.rgb;
		suma = brilla;
	}
	vec3 lado = cross(tg, CAMERA_POSITION_WORLD - p);
	p += lado / max(length(lado), 0.0001) * (UV.y - 0.5) * 2.0 * w;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	if (INSTANCE_CUSTOM.y <= 0.0 || t > INSTANCE_CUSTOM.y) POSITION = vec4(3.0, 3.0, 3.0, 1.0);   // apagada: no dibuja nada
}
void fragment() {
	float v = clamp(UV.y * 2.0 - 1.0, -1.0, 1.0);
	float a = pow(1.0 - abs(v), 1.2);                                          // más cargada en el medio
	if (humo > 0.5) {
		float ve = 1.0 - smoothstep(0.7, 2.0, fwidth(ang));                    // de lejos o de punta la vuelta no entra en un punto: queda la línea pareja
		vec2 h = (v + vec2(-1.0, 1.0) * cos(ang) * hebra * ve) / max(fino, 0.05);
		h = exp(-h * h) * (0.72 + vec2(0.28, -0.28) * sin(ang) * ve);          // la de adelante, más clara que la de atrás
		a = (1.0 - (1.0 - h.x) * (1.0 - h.y)) * (1.0 - v * v);
	}
	a *= clamp(alfa, 0.0, 1.0);
	ALBEDO = min(tinta * a * (1.0 + suma), vec3(1.0));                       // premultiplicado; en Compatibility el color sale a pantalla tal cual, sin conversión
	ALPHA = a * (1.0 - suma);
}
