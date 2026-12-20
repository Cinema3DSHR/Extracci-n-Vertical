// PRIMERA PERSONA (sólo el cuerpo del jugador, lo pone c90_actor al entrar en 1.ª persona): igual que assets/lined/s/personaje_textura
// más el recorte de lo que queda pegado al ojo. Vive en el paquete de código para no tocar el paquete de personajes.
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform float brillo = 0.05;
uniform float dureza = 10.0;
varying vec3 wn;
varying vec3 wt;
varying vec3 wb;
varying vec3 wp;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wt = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	wb = normalize((MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// lo del propio cuerpo pegado al ojo (cuello, hombros, chaleco al correr) no se dibuja: se veía el «interior»
	if (length(VERTEX) < 0.09) { discard; }
	vec3 c = texture(tex_color, UV).rgb;
	vec3 tn = texture(tex_normal, UV).xyz * 2.0 - 1.0;
	vec3 n = normalize(wt * tn.x + wb * tn.y + normalize(wn) * tn.z);
	vec3 l = normalize(vec3(-0.45, 0.75, 0.6));
	float d = dot(n, l);
	float sh = 0.6 + 0.4 * smoothstep(-0.7, 0.9, d);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float s = max(dot(reflect(-l, n), v), 0.0);
	ALBEDO = c * sh + vec3(pow(s, dureza) * brillo);
}
