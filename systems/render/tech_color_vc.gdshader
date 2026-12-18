// Personaje «de piel»: sus COLORES REALES, tomados de la textura original y guardados en los colores de los vértices (sin aplanar ni
// aclarar), y un tono suave según hacia dónde mira cada cara para que tenga volumen. Sin luces ni sombras. Funciona con mallas con
// esqueleto. (Antes: 5 niveles por canal y 30 % hacia el blanco: se veía lavado y en manchas.)
shader_type spatial;
render_mode unshaded, cull_back;
uniform float tenue = 0.0;         // cuánto se aclara hacia el papel (0 = color original · 1 = blanco)
varying vec3 wn;
varying vec3 vc;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = COLOR.rgb;
}
void fragment() {
	float d = dot(normalize(wn), normalize(vec3(-0.45, 0.75, 0.6)));
	vec3 c = mix(vc, vec3(0.96, 0.955, 0.94), tenue);
	ALBEDO = c * (0.68 + 0.32 * smoothstep(-0.7, 0.9, d));
}
