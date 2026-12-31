// PASTIZAL (systems/map/pastizal.gd). Cada mata es una instancia; las hojas son triángulos macizos, sin recorte: en la placa del teléfono lo que está atrás no se pinta.
//   cuerpos[] = quién pasa o pasó hace un ratito: xyz lugar, w cuánto empuja (1 encima … 0 ya se enderezó)
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
uniform vec4 cuerpos[24];
uniform int cuantos = 0;
uniform float hora = 0.0;
uniform vec3 tono = vec3(1.0);
uniform sampler2D hoja : source_color, filter_linear_mipmap, hint_default_white;           // fotos de hojas de verdad; opaca: la forma la da el triángulo
varying vec3 co;
void vertex() {
	vec3 raiz = MODEL_MATRIX[3].xyz;
	float e = length(MODEL_MATRIX[1].xyz);                                                  // 1 = mata alta; en los claros, la mitad
	float t = clamp((VERTEX.y - raiz.y) / (1.8 * e), 0.0, 1.0);
	float cerca = smoothstep(0.25, 1.1, distance(CAMERA_POSITION_WORLD.xz, VERTEX.xz));     // pegadas al ojo se achican, como en el guilli
	if (cuantos > 0) {
		vec2 emp = vec2(0.0);
		for (int i = 0; i < cuantos; i++) {
			vec2 d = raiz.xz - cuerpos[i].xz;
			float r = length(d);
			float k = cuerpos[i].w * smoothstep(0.95, 0.15, r);
			emp += d / max(r, 0.05) * k + vec2(sin(hora * 7.0 + raiz.x * 9.0), cos(hora * 6.0 + raiz.z * 9.0)) * 0.10 * k;
		}
		VERTEX.xz += emp * t * t * 0.75 * e;
		VERTEX.y -= min(length(emp), 1.0) * t * t * 0.55 * e;
	}
	VERTEX.y = mix(raiz.y + (VERTEX.y - raiz.y) * 0.35, VERTEX.y, cerca);
	co = COLOR.rgb * mix(0.20, 1.0, smoothstep(0.0, 0.85, t)) * (0.86 + 0.28 * fract(sin(dot(raiz.xz, vec2(12.9, 78.2))) * 43758.5)) * tono;
}
void fragment() { ALBEDO = co * texture(hoja, UV).rgb; }
