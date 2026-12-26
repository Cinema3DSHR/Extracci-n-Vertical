// CAMUFLAJE GUILLI (de Operación Nexus): cada tira es una tarjeta cuyos vértices están TODOS en su raíz, sobre la ropa (así el motor la mueve con los huesos sin deformarla);
// acá se la estira. Cuelga con la gravedad de verdad en cualquier postura: de pie, agachado, cuerpo a tierra o cayendo. Luz pareja como el resto de los operadores (luz_sala).
//   UV = lámina · UV2 = (medio ancho con signo, largo) m · CUSTOM0 = (0 raíz … 1 punta, zona del cuerpo /15, giro, cuánto se levanta) · COLOR = tinte
//   NORMAL = para afuera del cuerpo · TANGENT = para dónde está peinada
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, unshaded;
#include "res://systems/render/luz_sala.gdshaderinc"
uniform sampler2D tiras : source_color, filter_linear_mipmap;
uniform vec3 arrastre = vec3(0.0);         // al moverse las tiras quedan atrás
uniform int cortado = 0;                   // un bit por zona: miembro perdido
varying float sombra;
varying float luz;

void vertex() {
	vec3 raiz = VERTEX;
	vec3 n = normalize(NORMAL);
	float t = CUSTOM0.r;
	int zona = int(CUSTOM0.g * 15.0 + 0.5);
	float giro = (CUSTOM0.b - 0.5) * 2.2;
	float cerca = smoothstep(0.35, 1.2, distance(CAMERA_POSITION_WORLD, raiz));   // pegadas a la cámara se acortan: no tapan la pantalla
	float largo = UV2.y * mix(0.2, 1.0, cerca);
	vec3 g = vec3(0.0, -1.0, 0.0) + arrastre * t;
	float arriba = smoothstep(0.35, 0.95, n.y);                     // la tela mira al cielo: la tira se acuesta para donde está peinada
	vec3 cae = g - n * min(dot(g, n), 0.0);
	vec3 pein = TANGENT - n * min(dot(TANGENT, n), 0.0);             // sin meterse en el cuerpo
	vec3 dir = normalize(cae + pein * (0.18 + 0.8 * arriba) + n * 0.06);
	vec3 p = raiz + dir * largo * t + n * (0.010 + (0.02 + CUSTOM0.a * 0.05) * sin(3.1416 * min(t * 0.9 + 0.08, 1.0)));
	p.y -= largo * (zona == 0 ? 0.55 : 0.16) * t * t * arriba;       // en la cabeza sigue la curva del cráneo
	vec3 s = normalize(cross(dir, n) + vec3(0.0001));
	s = s * cos(giro) + cross(dir, s) * sin(giro);
	VERTEX = ((cortado >> zona) & 1) == 1 ? raiz : p + s * UV2.x * mix(0.4, 1.0, cerca);
	vec3 no = normalize(n + vec3(0.0, 0.30, 0.0) + s * sign(UV2.x) * 0.45);
	NORMAL = no;
	luz = 0.52 + 0.50 * smoothstep(-0.7, 0.9, dot(no, normalize(vec3(-0.45, 0.75, 0.6))));
	sombra = mix(0.34, 1.0, smoothstep(0.0, 0.6, t));
}

void fragment() {
	vec4 c = texture(tiras, UV);
	if (c.a < 0.42) { discard; }
	vec3 co = mix(COLOR.rgb, vec3(dot(COLOR.rgb, vec3(0.3, 0.59, 0.11))), 0.28);
	vec3 det = mix(vec3(dot(c.rgb, vec3(0.3, 0.59, 0.11))), c.rgb, 0.35);          // la lámina pone sobre todo la luz y la sombra; el color, el tinte
	ALBEDO = alumbrar(min(co * mix(vec3(1.0), det * 1.9, 0.62) * sombra * luz * 1.7, vec3(0.92)), NORMAL, VIEW);
}
