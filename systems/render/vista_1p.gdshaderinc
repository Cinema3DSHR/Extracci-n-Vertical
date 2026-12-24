// VISTA EN 1.ª PERSONA (systems/actor/brazos_1p.gd): los brazos y el arma propios se proyectan con SU campo visual (55°) y SU plano cercano (1,2 cm), y su
// profundidad ocupa sólo la franja más cercana del mapa. Por eso no entran en las paredes, no los recorta la cámara y no cambian de forma al apuntar con zoom.
// Godot 4.3+ usa la profundidad al revés: cerca = +1, lejos = −1. d = distancia a la cámara: z/w = A + B/d, con 1,0 a 1,2 cm y 0,8 a 3 m.
const float FOCO_1P = 1.9210;                 // 1 / tan(55° / 2)
const float B_1P = 0.0024097;                 // 0,2 / (1/0,012 − 1/3)
const float A_1P = 0.7991971;                 // 1 − B/0,012
// (el signo de la fila Y se copia de la proyección del motor: Compatibility dibuja dado vuelta y lo endereza al final)
vec4 proyectar_1p(vec4 v, vec2 pantalla, float y) {
	return vec4(v.x * FOCO_1P * pantalla.y / pantalla.x, v.y * FOCO_1P * sign(y), A_1P * -v.z + B_1P, -v.z);
}
