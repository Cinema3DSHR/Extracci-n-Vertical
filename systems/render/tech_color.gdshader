// Superficie lisa de color sólido tenue, sin luces ni texturas: sólo un tono según hacia dónde mira cada cara (4 niveles).
// Se usa en las «pieles» de armas y en el mapa explorable. Costo por píxel: casi nulo.
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec4 base : source_color = vec4(0.8, 0.8, 0.8, 1.0);
varying vec3 wn;
void vertex() { wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	float d = dot(normalize(wn), normalize(vec3(-0.45, 0.75, 0.6)));
	float tone = d > 0.55 ? 1.0 : (d > 0.15 ? 0.93 : (d > -0.25 ? 0.86 : 0.78));
	ALBEDO = base.rgb * tone;
}
