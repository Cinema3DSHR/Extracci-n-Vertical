// LA LENTE DE UNA MIRA CON AUMENTO (systems/actor/lente.gd): lo que ve la segunda cámara, dibujado en el vidrio de atrás de la mira que está en el arma.
// Una sola malla: el vidrio (COLOR.a = 0) y lo pintado (COLOR.a = 1): el aro de goma (UV.x = 2) y el retículo. Sin transparencias.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://systems/render/vista_1p.gdshaderinc"
uniform sampler2D img : source_color, filter_linear, repeat_disable;
uniform float k = 0.0;                        // 0 = vidrio apagado … 1 = el ojo en la mira
uniform float modo = 0.0;                     // 0 a simple vista · 1 nocturna · 2 térmica
uniform vec2 corre = vec2(0.0);               // cuánto se salió el ojo del centro: la sombra del ocular se corre para el otro lado
uniform vec3 vidrio : source_color = vec3(0.03, 0.05, 0.08);
uniform float os = 1.0;                       // la luz del lugar (c90_vista.gd): a oscuras el vidrio no brilla
void vertex() { POSITION = proyectar_1p(VIEW_MATRIX * (MODEL_MATRIX * vec4(VERTEX, 1.0)), VIEWPORT_SIZE, PROJECTION_MATRIX[1][1]); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 c = texture(img, UV).rgb;
	if (modo > 0.5) {
		float g = dot(c, vec3(0.30, 0.59, 0.11));
		if (modo < 1.5) { c = mix(vec3(0.010, 0.055, 0.022), vec3(0.46, 1.0, 0.52), clamp(pow(g, 0.95) * 0.95, 0.0, 1.0)); }
		else {                                                    // los cuerpos llegan en magenta puro (luz_sala.gdshaderinc): eso es calor
			float cuerpo = smoothstep(0.35, 0.12, c.g / max(min(c.r, c.b), 0.004));
			c = mix(mix(vec3(0.030, 0.038, 0.066), vec3(0.24, 0.28, 0.37), g), mix(vec3(0.05, 0.06, 0.10), vec3(1.0, 0.985, 0.93), c.r), cuerpo);
		}
	}
	c *= 1.0 - smoothstep(0.90, 1.02, max(length(p), length(p + corre))) * 0.90;
	ALBEDO = COLOR.a > 0.5 ? COLOR.rgb * (UV.x > 1.5 ? os : k) : mix(vidrio * os * (0.6 + 0.6 * UV.y), c, k);
}
