shader_type spatial;
// Alfa Full: superficie realista del escenario (pisos, paredes, columnas, vigas, perfiles). PBR con luces reales:
// color + normal + «arm» (oclusión / rugosidad / metal) de Poly Haven, proyectadas en espacio mundo (las mallas del
// BoxBatcher ya traen UV de mundo). Encima, en la misma pasada y sin capas transparentes:
//  * oclusión de contacto: oscurece donde la pared toca el piso y el techo (rincones), como haría la luz rebotada;
//  * suciedad por altura: zócalo gastado abajo y hollín / manchas de agua que chorrean desde el techo;
//  * variación grande de color (manchas) para que el mosaico de la textura no se note.
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_scale = 1.0;            // repeticiones por cada unidad de UV del batcher (UV = metros × 0,5)
uniform float rough_mul = 1.0;
uniform float metal_mul = 1.0;            // multiplica el canal de metal de la textura
uniform float metal_add = 0.0;            // metal fijo (pintura sobre acero: 0)
uniform float normal_k = 1.0;
uniform float floor_h = 4.5;
uniform float slab = 0.3;
uniform float contact_ao = 0.55;          // cuánto oscurecen los rincones piso/pared y techo/pared
uniform float grime = 0.5;                // suciedad por altura (zócalo y chorreaduras)
uniform float mottle = 0.25;              // manchas grandes de color
uniform vec4 grime_color : source_color = vec4(0.16, 0.14, 0.12, 1.0);

varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 col = texture(albedo_tex, uv).rgb * tint.rgb;
	vec3 arm = texture(arm_tex, uv).rgb;
	// altura dentro del piso (0 = piso terminado, floor_h - slab = techo)
	float fy = mod(wp.y + 0.001, floor_h);
	float ceil_y = floor_h - slab;
	float vertical = 1.0 - abs(wn.y);
	// manchas grandes: rompen la repetición
	vec2 mp = vertical > 0.5 ? wp.xy : wp.xz;
	float m = fbm(mp * 0.35);
	col *= mix(1.0, 0.72 + 0.56 * m, mottle);
	// suciedad: zócalo gastado y chorreaduras desde el techo (sólo en caras verticales)
	float g = 0.0;
	if (vertical > 0.5) {
		float base = 1.0 - smoothstep(0.0, 0.55 + 0.25 * vnoise(wp.xz * 3.0 + wp.x), fy);
		float streak = fbm(vec2(wp.x * 2.6 + wp.z * 2.6, fy * 0.25));
		float drip = smoothstep(0.55, 0.85, streak) * smoothstep(ceil_y - 2.6, ceil_y - 0.1, fy);
		g = clamp(base * 0.8 + drip * 0.6, 0.0, 1.0);
	} else if (wn.y > 0.5) {
		// pisos: huellas y polvo acumulado contra la pared del fondo
		g = (1.0 - smoothstep(-1.25, -0.55, wp.z)) * 0.6 + smoothstep(0.55, 0.9, fbm(wp.xz * 1.3)) * 0.35;
	}
	col = mix(col, col * grime_color.rgb * 2.2, g * grime);
	// oclusión de contacto (rincones con el piso y con el techo)
	float ao = 1.0;
	if (vertical > 0.5) {
		ao *= mix(1.0 - contact_ao, 1.0, smoothstep(0.0, 0.45, fy));
		ao *= mix(1.0 - contact_ao * 0.8, 1.0, smoothstep(0.0, 0.5, ceil_y - fy));
	} else if (wn.y > 0.5) {
		ao *= mix(1.0 - contact_ao * 0.7, 1.0, smoothstep(-1.15, -0.6, wp.z));
	} else {
		ao *= 0.8;                            // cara inferior de losas y vigas
	}
	ALBEDO = col;
	AO = arm.r * ao;
	AO_LIGHT_AFFECT = 0.65;
	ROUGHNESS = clamp(arm.g * rough_mul + g * 0.15, 0.04, 1.0);
	METALLIC = clamp(arm.b * metal_mul + metal_add, 0.0, 1.0);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_k;
}
