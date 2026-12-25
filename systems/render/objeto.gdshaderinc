// OBJETOS (tools/objetos/objetos.py): color horneado con su oclusión y un reflejo de estudio inventado (cielo claro, dos tiras de luz, piso oscuro) para que el
// metal parezca metal sin ninguna luz del motor. tex_n: R,G relieve · B 0–0,5 pintura o plástico, 0,5–1 metal; dentro de cada mitad, el brillo.
// tono: piezas de arma (tools/objetos/piezas.py): lo gris toma el color del metal de cada arma; lentes, letras y botones quedan como son.
instance uniform vec3 tono = vec3(1.0);
uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic;
varying vec3 wn;
varying vec3 wt;
varying vec3 wb;
varying vec3 wp;
#define EJES wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; wt = (MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz; wb = (MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
float estudio(vec3 r, float b) {
	float a = mix(0.55, 0.05, b);                                       // cuánto se difumina el reflejo
	float cielo = mix(0.16, 0.74, smoothstep(-0.25 - a, 0.35 + a, r.y));
	float tira = smoothstep(0.16 + a, 0.02, abs(dot(r, normalize(vec3(0.55, -0.25, -0.35))) - 0.12)) * smoothstep(-0.35, 0.15, r.y);
	float foco = pow(max(dot(r, normalize(vec3(-0.45, 0.72, 0.55))), 0.0), mix(5.0, 34.0, b));
	return cielo + tira * 0.55 * (0.35 + b * 0.65) + foco * (0.5 + b * 1.3);
}
vec3 pintar(vec2 uv, vec3 cam) {
	vec3 c = texture(tex_c, uv).rgb;
	vec3 t = texture(tex_n, uv).rgb;
	float hi = max(c.r, max(c.g, c.b));
	c *= mix(vec3(1.0), tono, (1.0 - smoothstep(0.10, 0.22, (hi - min(c.r, min(c.g, c.b))) / (hi + 0.01))) * (1.0 - smoothstep(0.60, 0.72, hi)));
	vec2 xy = t.xy * 2.0 - 1.0;
	vec3 n = normalize(normalize(wt) * xy.x + normalize(wb) * xy.y + normalize(wn) * sqrt(max(1.0 - dot(xy, xy), 0.0)));
	vec3 v = normalize(cam - wp);
	float metal = step(0.5, t.b);
	float b = clamp((t.b - 0.5 * metal) * 2.0, 0.0, 1.0);
	float e = estudio(reflect(-v, n), b);
	float sh = 0.50 + 0.55 * smoothstep(-0.7, 0.9, dot(n, normalize(vec3(-0.45, 0.75, 0.6))));
	float borde = pow(1.0 - max(dot(n, v), 0.0), 4.0);
	vec3 plastico = c * sh + vec3(e * e) * b * (0.07 + 0.30 * borde);
	vec3 hierro = c * (0.22 * sh + 0.98 * e) + vec3(borde * 0.10);
	return mix(plastico, hierro, metal);
}
