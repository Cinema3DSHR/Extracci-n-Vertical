// OLIVER VESTIDO: el cuerpo y todo lo que lleva puesto en un solo dibujo (systems/actor/ropa.gd). Luz pareja como el resto de los operadores (luz_sala), sin luces del motor.
// Vértice: COLOR.r sombra propia · COLOR.g lámina · COLOR.b material (fila de la tabla; en el cuerpo, 0 tela … 1 accesorio) · COLOR.a parte que se esconde al usarse (en el cuerpo, 1 = toma el color del traje) · UV2 lugar sobre la tela, en metros
// dibujo: en las piezas, R desgaste, G sombra y trama, B pintura; en las tres láminas del cuerpo, su foto · relieve: R,G normal · tabla: por color y material, dos puntos (color y aspereza · color gastado y metal; rojo negativo = número de tela camuflada)
shader_type spatial;
render_mode unshaded, cull_back;
#include "res://systems/render/luz_sala.gdshaderinc"
uniform sampler2DArray dibujo : filter_linear_mipmap;
uniform sampler2DArray relieve : filter_linear_mipmap;
uniform sampler2DArray telas : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tabla : filter_nearest;
uniform int pal[36];                    // color de cada lámina
uniform int oculto = 0;                 // un bit por cosa que ya no está en su hueco
uniform vec4 traje = vec4(0.0);         // color de la tela · a: 0 como viene, 1 liso, 2 + n camuflado
uniform vec4 accesorio = vec4(0.0);     // rodilleras, pañuelo, guantes y botas · a = 1 si cambian
// heridas (systems/actor/heridas_ropa.gd), en el cuerpo quieto · donde: lugar y ancho del agujero · hacia: por dónde iba la bala y qué dibujo · abajo: hacia dónde corre y hasta dónde llegó
uniform int heridas = 0;
uniform vec4 h_donde[6];
uniform vec4 h_hacia[6];
uniform vec4 h_abajo[6];
uniform sampler2D h_dibujo : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D h_corre : filter_linear, repeat_disable;
varying vec3 quieto;
varying flat vec4 e0;
varying flat vec4 e1;
varying flat vec2 lam;                  // lámina · 1 = cuerpo
varying vec3 zo;                        // sombra propia, zona del traje, accesorio
varying vec3 wn;
varying vec3 wt;
varying vec3 wb;
varying vec3 wp;
// las telas de Nexus están pintadas oscuras, para otra luz: se levantan y se aprietan los claros
vec3 curva(vec3 x) { return clamp(x * (2.51 * x + 0.10) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }
void vertex() {
	int la = int(COLOR.g * 255.0 + 0.5);
	int nu = int(COLOR.a * 255.0 + 0.5);
	bool cuerpo = la >= 19 && la <= 21;
	int fi = int(COLOR.b * 255.0 + 0.5) * 2;
	e0 = texelFetch(tabla, ivec2(fi, pal[la]), 0);
	e1 = texelFetch(tabla, ivec2(fi + 1, pal[la]), 0);
	lam = vec2(la == 24 ? 17.0 : la == 25 ? 18.0 : la == 34 ? 31.0 : la == 35 ? 15.0 : la > 25 ? float(la - 2) : float(la), cuerpo ? 1.0 : 0.0);      // (34 faldón y 35 caretas: en huecos libres de otras láminas)
	if (!cuerpo && nu > 0 && ((oculto >> (nu - 1)) & 1) == 1) { VERTEX = vec3(0.0); }
	zo = vec3(COLOR.r, COLOR.a, COLOR.b);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wt = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	wb = normalize((MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	quieto = CUSTOM0.xyz;
}
void fragment() {
	vec3 k = texture(dibujo, vec3(UV, lam.x)).rgb;
	vec2 q = texture(relieve, vec3(UV, lam.x)).xy * 2.0 - 1.0;
	vec3 n = normalize(wt * q.x - wb * q.y + normalize(wn) * sqrt(max(1.0 - dot(q, q), 0.04)));
	vec3 c;
	float brillo = 0.05;
	float duro = 10.0;
	if (lam.y > 0.5) {
		c = pow(k, vec3(2.2));
		if (traje.a > 0.5 && zo.y > 0.5) {
			float g = min(pow(dot(c, vec3(0.2126, 0.7152, 0.0722)) / 0.044, lam.x > 20.5 ? 0.40 : 0.62), 2.6);
			vec3 te = (traje.a > 1.5 ? texture(telas, vec3(UV2, traje.a - 2.0)).rgb * 0.40 : traje.rgb) * g;
			c = mix(te, mix(c, accesorio.rgb * g, accesorio.a), smoothstep(0.44, 0.56, zo.z));
		}
	} else {
		vec3 tn = e0.r < -0.5 ? texture(telas, vec3(UV2, -e0.r - 1.0)).rgb * 0.45 : e0.rgb;
		c = mix(mix(tn * k.g * k.g * 4.0, e1.rgb, k.r), vec3(0.54), k.b);
		duro = mix(40.0, 4.0, e0.a);
		brillo = mix(0.05, 0.5, e1.a) * smoothstep(1.05, 0.5, e0.a) * k.g;
	}
	if (heridas > 0) {
		vec3 gx = dFdx(quieto);
		vec3 gy = dFdy(quieto);
		for (int i = 0; i < heridas; i++) {
			vec3 r = quieto - h_donde[i].xyz;
			vec3 h = h_hacia[i].xyz;
			float z = abs(dot(r, h));
			if (z > 0.075 || dot(r, r) > 0.05) { continue; }
			vec3 ab = h_abajo[i].xyz;
			vec3 la = cross(ab, h);
			vec2 u = vec2(dot(r, la), dot(r, ab));
			float hondo = smoothstep(0.075, 0.05, z);
			float n_ = floor(h_hacia[i].w);
			// la sangre que empapa y baja
			vec3 co = textureLod(h_corre, u / 0.30 + 0.5, 0.0).rgb;
			float llega = n_ == 4.0 || n_ == 5.0 ? co.b : mod(n_, 2.0) < 0.5 ? co.r : co.g;
			float t = h_abajo[i].w;
			float orilla = smoothstep(t - 0.16, t - 0.01, llega);
			float moja = (1.0 - smoothstep(t - 0.035, t + 0.004, llega)) * mix(0.94, 0.78, orilla) * hondo;
			c = mix(c, mix(vec3(0.034, 0.0012, 0.0014), vec3(0.052, 0.0024, 0.0024), orilla), moja);
			brillo = mix(brillo, 0.30, moja * (1.0 - orilla));
			duro = mix(duro, 34.0, moja * (1.0 - orilla));
			// el agujero
			float g = fract(h_hacia[i].w) * 6.2832;
			mat2 gi = mat2(vec2(cos(g), sin(g)), vec2(-sin(g), cos(g))) / h_donde[i].w;
			vec2 d = gi * u;
			if (max(abs(d.x), abs(d.y)) < 0.49) {
				vec2 e = vec2(0.25, 0.5);
				vec4 a = textureGrad(h_dibujo, (vec2(mod(n_, 4.0), floor(n_ * 0.25)) + d + 0.5) * e, gi * vec2(dot(gx, la), dot(gx, ab)) * e, gi * vec2(dot(gy, la), dot(gy, ab)) * e);
				c = mix(c, a.rgb * (a.rgb * 0.6 + 0.14), a.a * hondo);          // (la curva de la sala levanta los oscuros)
			}
		}
	}
	vec3 l = normalize(vec3(-0.45, 0.75, 0.6));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float sh = (0.52 + 0.50 * smoothstep(-0.7, 0.9, dot(n, l))) * mix(0.45, 1.0, zo.x);
	float s = pow(max(dot(reflect(-l, n), v), 0.0), duro) * brillo;
	ALBEDO = alumbrar(curva((c * sh + vec3(s) * (0.3 + c)) * 2.3), NORMAL, VIEW);
}
