// CAMBIO DE CARGADOR (c90_actor): igual que assets/lined/s/arma_textura más un recorte por caja en el espacio del arma, para sacar el cargador
// de la malla única del arma durante la recarga y dibujar SÓLO el cargador en la mano. Vive en el paquete de código.
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 clip_c = vec3(0.0);
uniform vec3 clip_h = vec3(0.0);
uniform float clip_modo = 0.0;      // 0 nada · 1 oculta lo de ADENTRO de la caja (el cargador del arma) · -1 oculta lo de AFUERA (el cargador suelto)
varying vec3 mpos;
uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_orm : filter_linear_mipmap;
varying vec3 wn;
varying vec3 wt;
varying vec3 wb;
varying vec3 wp;
void vertex() {
	mpos = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wt = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	wb = normalize((MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (clip_modo != 0.0) {
		vec3 q = abs(mpos - clip_c) - clip_h;
		bool dentro = max(q.x, max(q.y, q.z)) < 0.0;
		if ((clip_modo > 0.0) == dentro) { discard; }
	}
	vec3 c = texture(tex_color, UV).rgb;
	vec3 orm = texture(tex_orm, UV).rgb;
	vec3 tn = texture(tex_normal, UV).xyz * 2.0 - 1.0;
	vec3 n = normalize(wt * tn.x + wb * tn.y + normalize(wn) * tn.z);
	vec3 l = normalize(vec3(-0.45, 0.75, 0.6));
	float d = dot(n, l);
	float sh = 0.58 + 0.42 * smoothstep(-0.7, 0.9, d);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float s = max(dot(reflect(-l, n), v), 0.0);
	float k = mix(48.0, 6.0, orm.g);
	float spec = pow(s, k) * (0.06 + 0.32 * orm.b) * (1.0 - orm.g * 0.7);
	ALBEDO = c * orm.r * sh + vec3(spec);
}
