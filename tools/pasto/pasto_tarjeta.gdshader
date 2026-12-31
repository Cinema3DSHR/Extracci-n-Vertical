// PASTIZAL ALTO (prueba). Cada mata es una instancia; las hojas son triángulos macizos, sin recorte de transparencia: en la placa del teléfono lo que está atrás no se pinta.
//   UV.y = 0 raíz … 1 punta · COLOR = tinte de la hoja · cuerpos[] = quién pasa: xyz lugar, w cuánto empuja (1 encima … 0 ya se enderezó)
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
uniform sampler2D dibujo : source_color, filter_linear_mipmap;
uniform vec4 cuerpos[24];
uniform int cuantos = 0;
uniform float hora = 0.0;
varying vec3 co;
void vertex() {
	vec3 raiz = MODEL_MATRIX[3].xyz;
	float t = clamp((VERTEX.y - raiz.y) / 1.8, 0.0, 1.0);
	float cerca = smoothstep(0.25, 1.1, distance(CAMERA_POSITION_WORLD.xz, VERTEX.xz));     // pegadas al ojo se achican, como en el guilli
	vec2 emp = vec2(0.0);
	for (int i = 0; i < cuantos; i++) {
		vec2 d = raiz.xz - cuerpos[i].xz;
		float r = length(d);
		float k = cuerpos[i].w * smoothstep(0.95, 0.15, r);
		emp += d / max(r, 0.05) * k + vec2(sin(hora * 7.0 + raiz.x * 9.0), cos(hora * 6.0 + raiz.z * 9.0)) * 0.10 * k;
	}
	float l = min(length(emp), 1.0);
	VERTEX.xz += emp * t * t * 0.75;
	VERTEX.y -= l * t * t * 0.55;
	VERTEX.y = mix(raiz.y + (VERTEX.y - raiz.y) * 0.35, VERTEX.y, cerca);
	co = COLOR.rgb * mix(0.20, 1.0, smoothstep(0.0, 0.85, t)) * (0.86 + 0.28 * fract(sin(dot(raiz.xz, vec2(12.9, 78.2))) * 43758.5));
}
void fragment() { vec4 c = texture(dibujo, UV); if (c.a < 0.45) { discard; } ALBEDO = co * c.rgb; }
