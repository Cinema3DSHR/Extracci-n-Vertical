// Arma con sus COLORES REALES (los del modelo original, horneados en los colores de vértice por tools/weapon_skin/color_real.gd, con un
// desgaste leve: aristas gastadas más claras y algo de mugre). Sin luces ni texturas: el mismo costo que tech_color, un tono según
// hacia dónde mira cada cara para que tenga volumen.
shader_type spatial;
render_mode unshaded, cull_back;
varying vec3 wn;
varying vec3 vc;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = COLOR.rgb;
}
void fragment() {
	float d = dot(normalize(wn), normalize(vec3(-0.45, 0.75, 0.6)));
	ALBEDO = vc * (0.6 + 0.4 * smoothstep(-0.7, 0.9, d));
}
