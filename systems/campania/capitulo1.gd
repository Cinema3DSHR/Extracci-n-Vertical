extends RefCounted
## CAPÍTULO 1 · LA ESTACIÓN Y LAS COCHERAS: el plano de la misión. Todo en metros del mundo (y = 0 andén, 7,2 subsuelo). Los lugares se corren al punto pisable más cercano.
## Lo que pasa y cuándo está en mision.gd (`_paso_*`). Sin class_name (paquete de código).

const NOMBRE := "LA ESTACIÓN"
const SECTORES := ["subte", "cochera_o", "cochera_e", "deposito_super", "tecnica", "archivo", "nucleo_s", "datos", "muelles", "armeria"]
const CON_LLAVE := ["tarjeta_bunker"]
const N := Vector3.INF                  ## «mira para donde va»
const ABIERTAS := [Vector3(45, 7.2, 13.5)]
## La escalera del oeste, cerrada con chapa abajo y arriba: por ahí se salteaba la estación entera. [lugar, la chapa corre a lo largo de z, ancho, alto]
const CERRADO := [[Vector3(-28.1, 0, 34.38), false, 1.9, 2.55], [Vector3(-28.1, 7.2, 34.38), false, 1.9, 2.55]]
## Y los pasos de un sector a otro que por eso dejan de contar para los caminos.
const SIN_PASO := [Vector3(-28.1, 7.2, 34.5)]

## Los pasos, en orden: qué hay que hacer, dónde, y con qué gente (tramo).
const PASOS := [
	{"id": "estacion", "tx": "Cruzá la estación hasta la escalera del fondo", "p": Vector3(24.2, 0, 35.0), "r": 3.2, "tramo": 1},
	{"id": "cocheras", "tx": "Cruzá las cocheras hasta el archivo", "p": Vector3(-18, 7.2, 14.2), "r": 3.0, "tramo": 2},
	{"id": "tablero", "tx": "Cortá la luz en la sala de máquinas", "p": Vector3(-38, 7.2, 0), "r": 1.6, "tramo": 3},
	{"id": "armeria", "tx": "Entrá a la armería por la sala de datos", "p": Vector3(32.5, 7.2, 6.5), "r": 3.0, "tramo": 4},
	{"id": "tarjeta", "tx": "Buscá la tarjeta en el vestuario de los guardias", "p": Vector3(56.0, 7.2, 8.0), "r": 1.8, "tramo": 5},
	{"id": "salida", "tx": "Salí por la escalera de emergencia de los muelles", "p": Vector3(57.5, 7.2, 34.6), "r": 2.4, "tramo": 6}]

## Desde dónde se vuelve a intentar cada paso: [lugar, hacia dónde mira].
const PUNTOS := [
	{"p": Vector3(-39.5, 0, 28.5), "a": Vector3(1, 0, 0.1)},
	{"p": Vector3(24.2, 7.2, 34.0), "a": Vector3(-0.3, 0, -1)},
	{"p": Vector3(-18, 7.2, 11.0), "a": Vector3(0, 0, -1)},
	{"p": Vector3(-38, 7.2, 1.0), "a": Vector3(1, 0, 0)},
	{"p": Vector3(31.8, 7.2, 6.5), "a": Vector3(1, 0, 0)},
	{"p": Vector3(55.0, 7.2, 8.6), "a": Vector3(-1, 0, 0)}]

## Quiénes hay en cada tramo. Cada grupo: sus puestos; un puesto es una ronda [[lugar, hacia dónde mira o N], …]. "par": se conocen, charlan y se extrañan si uno no contesta.
const GENTE := {
	1: [
		{"id": "columna", "g": [[[Vector3(4, 0, 28.5), Vector3(14, 0, 29)], [Vector3(-3, 0, 27.2), Vector3(4, 0, 26)]]]},
		{"id": "charla", "par": true, "g": [[[Vector3(17.6, 0, 30.6), Vector3(19.4, 0, 30.2)]], [[Vector3(19.4, 0, 30.2), Vector3(17.6, 0, 30.6)]]]},
		{"id": "fondo", "g": [[[Vector3(30, 0, 27), N], [Vector3(14, 0, 26.6), N]]]},
		{"id": "norte", "g": [[[Vector3(-12, 0, 17.5), N], [Vector3(14, 0, 17.5), N]]]},
		{"id": "seguridad", "g": [[[Vector3(-15.8, 0, 36), Vector3(-15.8, 0, 33)], [Vector3(-15.8, 0, 31.2), N]]]}],
	2: [
		{"id": "pago", "par": true, "g": [[[Vector3(16.0, 7.2, 24.0), Vector3(14.2, 7.2, 23.4)]], [[Vector3(14.2, 7.2, 23.4), Vector3(16.0, 7.2, 24.0)]]]},
		{"id": "ronda_e", "g": [[[Vector3(25, 7.2, 18), N], [Vector3(8, 7.2, 18), N], [Vector3(8, 7.2, 30), N]]]},
		{"id": "persiana", "g": [[[Vector3(-2.0, 7.2, 21.5), Vector3(6, 7.2, 21.5)], [Vector3(-2.0, 7.2, 31.0), N]]]},
		{"id": "ronda_o", "g": [[[Vector3(-26, 7.2, 30), N], [Vector3(-26, 7.2, 17), N], [Vector3(-12, 7.2, 17), N]], [[Vector3(-9, 7.2, 31), N], [Vector3(-20, 7.2, 25), N]]]},
		{"id": "archivo_p", "par": true, "g": [[[Vector3(-16.6, 7.2, 15.6), Vector3(-19, 7.2, 16.4)]], [[Vector3(-19.2, 7.2, 16.4), Vector3(-16.6, 7.2, 15.6)]]]}],
	3: [
		{"id": "archivo", "g": [[[Vector3(-22, 7.2, 4), N], [Vector3(-12, 7.2, -6), N], [Vector3(-26, 7.2, -9), N]]]},
		{"id": "pasillo", "g": [[[Vector3(-32.5, 7.2, -8), N], [Vector3(-32.5, 7.2, 8), N]]]},
		{"id": "maquinas", "par": true, "g": [[[Vector3(-47, 7.2, 1), Vector3(-49, 7.2, 1.5)]], [[Vector3(-49, 7.2, 1.5), Vector3(-47, 7.2, 1)]]]},
		{"id": "calderas", "g": [[[Vector3(-40, 7.2, 7), N], [Vector3(-50, 7.2, 8), N]]]}],
	4: [
		{"id": "a_mirar", "g": [[[Vector3(-24, 7.2, -9), N], [Vector3(-32.5, 7.2, 0), N]]]},
		{"id": "nucleo", "g": [[[Vector3(-1, 7.2, 8), N], [Vector3(2, 7.2, -8), N]]]},
		{"id": "cruce", "par": true, "g": [[[Vector3(14, 7.2, 6.5), Vector3(18, 7.2, 5)]], [[Vector3(18.5, 7.2, 4.5), Vector3(14, 7.2, 6.5)]]]},
		{"id": "datos", "g": [[[Vector3(24, 7.2, 8), N], [Vector3(20, 7.2, -8), N]]]}],
	5: [
		{"id": "hall", "par": true, "g": [[[Vector3(43.5, 7.2, 8), Vector3(46, 7.2, 8.8)]], [[Vector3(46.4, 7.2, 8.8), Vector3(43.5, 7.2, 8)]]]},
		{"id": "pasillo", "g": [[[Vector3(33, 7.2, 1), N], [Vector3(56, 7.2, 1), N]]]},
		{"id": "vestuario", "g": [[[Vector3(54, 7.2, 6), Vector3(57, 7.2, 4)]], [[Vector3(57.5, 7.2, 10.5), Vector3(54, 7.2, 11)]]]},
		{"id": "celdas", "g": [[[Vector3(34, 7.2, -6), N], [Vector3(36, 7.2, 1), N]]]}],
	6: [
		{"id": "porton", "par": true, "g": [[[Vector3(42, 7.2, 24), Vector3(44, 7.2, 25)]], [[Vector3(44, 7.2, 25), Vector3(42, 7.2, 24)]]]},
		{"id": "ronda_m", "g": [[[Vector3(36, 7.2, 20), N], [Vector3(54, 7.2, 20), N], [Vector3(54, 7.2, 29), N]]]},
		{"id": "escalera", "g": [[[Vector3(53, 7.2, 34), Vector3(46, 7.2, 30)]], [[Vector3(48, 7.2, 30.5), N], [Vector3(38, 7.2, 31), N]]]}]}

## De dónde vienen los refuerzos, según dónde esté la pelea (el más lejano que no esté a la vista).
const REFUERZOS := [Vector3(38, 0, 26), Vector3(-39, 0, 34.5), Vector3(26, 7.2, 38), Vector3(-26, 7.2, 30), Vector3(-6.5, 7.2, 6.5), Vector3(-55, 7.2, 10), Vector3(56, 7.2, 17), Vector3(12, 7.2, -9), Vector3(56, 7.2, 1), Vector3(33, 7.2, 30)]
