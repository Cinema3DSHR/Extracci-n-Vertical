// Arma de 1.ª persona: las MISMAS texturas horneadas que en 3.ª (color, normales, ORM = oclusión, rugosidad, metal), con la luz fija de siempre más cielo y brillo:
// de cerca el metal necesita reflejar algo.
#include "res://systems/render/vista_1p.gdshaderinc"
uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_orm : filter_linear_mipmap_anisotropic;
uniform float destello = 0.0;
varying vec3 wn;
varying vec3 wt;
varying vec3 wb;
varying vec3 wp;
vec3 color_1p(vec2 uv, vec3 cam) {
	vec3 c = texture(tex_color, uv).rgb;
	vec3 orm = texture(tex_orm, uv).rgb;
	vec3 t = texture(tex_normal, uv).xyz * 2.0 - 1.0;
	t.z = sqrt(max(1.0 - dot(t.xy, t.xy), 0.0));
	vec3 n = normalize(wt * t.x + wb * t.y + normalize(wn) * t.z);
	vec3 v = normalize(cam - wp);
	vec3 l = normalize(vec3(-0.45, 0.75, 0.6));
	vec3 r = reflect(-v, n);
	float cielo = n.y * 0.5 + 0.5;
	float sh = mix(0.42, 0.72, cielo) + 0.45 * smoothstep(-0.4, 1.0, dot(n, l));
	float liso = 1.0 - orm.g;
	float s = pow(max(dot(r, l), 0.0), mix(6.0, 60.0, liso)) * (0.05 + 0.42 * orm.b) * (0.35 + liso);
	float amb = smoothstep(-0.25, 0.9, r.y) * (0.02 + 0.16 * orm.b) * (0.3 + liso);
	float f = pow(1.0 - max(dot(n, v), 0.0), 4.0) * 0.12 * (0.3 + liso);
	return (c * sh + vec3(s + amb + f)) * orm.r * (1.0 + destello * vec3(1.6, 1.1, 0.6));
}
