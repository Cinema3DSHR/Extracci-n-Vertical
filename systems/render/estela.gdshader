// Estela de una bala, la de Black Veil (BVVaporTrail): dos hebras de humo que giran en REMOLINO alrededor del recorrido, se abren y se deshacen, y un tramo corto y claro pegado a la bala.
// Allá la arma el procesador punto por punto; acá sale entera de la placa y todas en un dibujo (MultiMesh de systems/fx/humo.gd). La trazante y la incendiaria suman una línea que brilla.
// La transformación trae el origen y, en la z, el tramo entero. UV2.x: 0 y 1 = hebras de humo · 2 = lo pegado a la bala y el brillo.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled;
uniform float ahora = 0.0;
const float VEL = 320.0;          // m/s a los que se dibuja correr la bala
const float VIDA = 0.75;          // s que tarda en irse el humo de cada punto
const float CHOQUE = 0.045;       // s que dura lo que va pegado a la bala
varying float alfa;
varying vec3 tinta;
varying flat float suma;          // 1 = luz (no tapa lo de atrás)
void vertex() {
	float t = mod(ahora - INSTANCE_CUSTOM.x + 16.0, 16.0);
	float grueso = INSTANCE_CUSTOM.z;
	float sem = fract(INSTANCE_CUSTOM.w) * 60.0;
	float brilla = step(1.0, INSTANCE_CUSTOM.w);
	vec3 d = MODEL_MATRIX[2].xyz;
	float l = length(d);
	vec3 tg = d / max(l, 0.001);
	float s0 = clamp(dot(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz, tg), 0.0, l);        // donde pasa más cerca de la cámara van más cortes: ahí la espiral se ve grande
	float ka = pow(s0, 0.55);
	float kb = pow(l - s0, 0.55);
	float k0 = ka / max(ka + kb, 0.001);
	float s = UV.x < k0 ? s0 - s0 * pow((k0 - UV.x) / max(k0, 0.001), 1.818) : s0 + (l - s0) * pow((UV.x - k0) / max(1.0 - k0, 0.001), 1.818);
	float edad = t - s / VEL;                                                              // la bala pasó por acá hace…
	float f = clamp(edad / VIDA, 0.0, 1.0);
	vec3 p = MODEL_MATRIX[3].xyz + tg * s;
	vec3 n1 = normalize(cross(tg, abs(tg.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 n2 = cross(tg, n1);
	float dist = length(CAMERA_POSITION_WORLD - p);
	float px = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);                  // lo que mide un punto de la pantalla ahí
	float w;
	if (UV2.x < 1.5) {
		float ang = s * 4.2 + t * 5.0 + sem + UV2.x * PI;                                  // una vuelta cada 1,5 m; la otra hebra, media vuelta corrida
		float abre = smoothstep(0.0, 2.0, s);
		float r = (0.007 + 0.052 * pow(f, 0.65)) * grueso * abre;
		p += (n1 * cos(ang) + n2 * sin(ang)) * r;
		float m = 0.022 * f * f * grueso;                                                  // y el aire del lugar lo va moviendo
		p += n1 * sin(s * 1.3 + sem + t * 3.1) * m + n2 * sin(s * 2.2 + sem + t * 2.3) * m + vec3(0.0, 0.035 * f * f, 0.0);
		w = max((0.0050 + 0.022 * f) * grueso, px * 1.25);
		alfa = COLOR.a * pow(1.0 - f, 1.15) * (UV2.x < 0.5 ? 1.0 : 0.72) * step(0.0, edad) * step(edad, VIDA);
		alfa *= smoothstep(0.15, 1.3, s) * smoothstep(0.35, 1.6, dist) * smoothstep(-0.5, 0.6, (l - s) + 0.55);
		alfa *= 0.80 + 0.20 * sin(s * 3.1 + sem);
		tinta = COLOR.rgb;
		suma = 0.0;
	} else {
		float u = clamp(edad / (brilla > 0.5 ? 0.16 : CHOQUE), 0.0, 1.0);
		w = max((0.003 + 0.006 * u) * grueso, px * mix(0.9, 1.5, brilla));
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
	float a = pow(clamp(1.0 - abs(UV.y * 2.0 - 1.0), 0.0, 1.0), 1.2) * clamp(alfa, 0.0, 1.0);                                 // más cargada en el medio
	ALBEDO = min(tinta * a * (1.0 + suma), vec3(1.0));                       // premultiplicado; en Compatibility el color sale a pantalla tal cual, sin conversión
	ALPHA = a * (1.0 - suma);
}
