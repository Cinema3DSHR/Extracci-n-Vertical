// Personaje «de piel»: color sólido tenue tomado de los colores de los vértices (aplanado en pocos niveles, sin manchas de
// textura), un tono por cara según hacia dónde mira, sin luces ni sombras. Funciona con mallas con esqueleto.
shader_type spatial;
render_mode unshaded, cull_back;
uniform float tenue = 0.30;        // cuánto se aclara hacia el papel (0 = color original · 1 = blanco)
uniform float levels = 5.0;        // niveles por canal: aplana el camuflaje y las manchas
uniform float fp_on = 0.0;          // primera persona: se recorta el cuerpo propio (cabeza y torso) alrededor del eje del jugador
uniform vec4 fp_cut = vec4(0.0, 0.0, 0.3, 0.3);   // x, z del eje · radio · altura mínima
varying vec3 wn;
varying vec3 vc;
varying vec3 wp;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = COLOR.rgb;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (fp_on > 0.5 && wp.y > fp_cut.w && length(wp.xz - fp_cut.xy) < fp_cut.z) { discard; }
	float d = dot(normalize(wn), normalize(vec3(-0.45, 0.75, 0.6)));
	float tone = d > 0.55 ? 1.0 : (d > 0.15 ? 0.93 : (d > -0.25 ? 0.86 : 0.78));
	vec3 c = floor(vc * levels + 0.5) / levels;
	c = mix(c, vec3(0.96, 0.955, 0.94), tenue);
	ALBEDO = c * tone;
}
