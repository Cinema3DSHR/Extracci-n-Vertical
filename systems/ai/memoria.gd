extends RefCounted
## LO QUE RECUERDA UN RIVAL de extracción (evolución de la IA, fase 1). Cada uno tiene la suya y nadie lee la de otro. Separa tres cosas que antes eran una sola:
##   · recordar un lugar           el recuerdo existe (confianza: cuánto vale todavía como pista)
##   · creer que sigue ahí         sigue(): baja mucho más rápido, la gente se mueve
##   · saber que está ahí ahora    tipo ENEMIGO_VISTO: lo está mirando. Apenas lo pierde pasa a ULTIMA_POSICION
## Ocho lugares fijos en arreglos que se reusan: recordar no crea nada. No corre por cuadro: la confianza sale de la hora del recuerdo recién cuando alguien la pregunta, y lo
## vencido se pisa solo al anotar otra cosa. No consulta caminos ni la vista. Los cuartos revisados siguen en bot_humano._vistas. Sin class_name (paquete de código).

const CABEN := 8
enum {NADA, ENEMIGO_VISTO, ULTIMA_POSICION, AMENAZA, DISPARO, MOVIMIENTO, RUIDO, HABITACION_INVESTIGADA}
enum {VISTA, OIDO, GOLPE, AVISO}                       ## de dónde salió: lo vio, lo oyó, se lo pegaron, se lo dijeron
## s en que la confianza baja a un tercio. Los de ruido y SIGUE salen de medir cuánto se aleja la gente del lugar donde se la oyó o se la vio (docs/IA_FASE1_MEMORIA.md §3)
const TAU := [1.0, 20.0, 20.0, 15.0, 35.0, 25.0, 18.0, 20.0]
const SIGUE := 9.0
const PESO := [0.0, 1.2, 1.2, 1.3, 1.0, 0.55, 0.45, 0.12]      ## cuánto importa cada cosa
const VENCE := 0.08
const JUNTA_M2 := 16.0                                 ## dos ruidos iguales a menos de 4 m y de 4 s son el mismo
const JUNTA_S := 4.0

var tenaz := 1.0                                       ## el que espera y el sigiloso retienen un poco más (0,85 … 1,2)
var tipo := PackedInt32Array()
var lugar := PackedVector3Array()
var hacia := PackedVector3Array()                      ## para dónde iba (visto) o de dónde vino la bala (golpe)
var c0 := PackedFloat32Array()                         ## confianza al anotarlo; nunca se toca: la de ahora se calcula
var hora := PackedFloat32Array()
var fuente := PackedInt32Array()
var quien := PackedInt64Array()                        ## a quién vio (0: no sabe quién fue)
var testigo := PackedInt64Array()                      ## quién se lo dijo (0: él mismo)
# de los que vio: lo que notó
var arma := PackedStringArray()
var aguante := PackedFloat32Array()
var me_miraba := PackedByteArray()
var _ene := -1                                         ## el que está mirando

func _init() -> void:
	for x in [tipo, lugar, hacia, c0, hora, fuente, quien, testigo, arma, aguante, me_miraba]:
		x.resize(CABEN)

func olvidar() -> void:
	tipo.fill(NADA)
	_ene = -1

func cuantos(ahora: float) -> int:
	var n := 0
	for i in CABEN:
		n += int(tipo[i] != NADA and confianza(i, ahora) > VENCE)
	return n

func confianza(i: int, ahora: float) -> float:
	return c0[i] * exp(-(ahora - hora[i]) / (TAU[tipo[i]] * tenaz))

## Cuánto cree que el otro sigue en ese lugar.
func sigue(i: int, ahora: float) -> float:
	return c0[i] * exp(-(ahora - hora[i]) / SIGUE)

## Cuánto pesa hoy, parado en `de`: qué es, cuánto lo cree y qué tan cerca (un piso cuenta como cinco metros).
func valor(i: int, ahora: float, de: Vector3) -> float:
	var d := lugar[i] - de
	return PESO[tipo[i]] * confianza(i, ahora) / (1.0 + (Vector2(d.x, d.z).length() + absf(d.y) * 1.4) / 12.0)

# ------------------------------------------------------------------------------------------------ anotar

## Devuelve en qué lugar quedó, o −1 si todo lo que recuerda le importa más. Si es otra vez lo mismo, lo pone al día.
func anotar(que: int, p: Vector3, conf: float, de_donde: int, ahora: float, de: Vector3, id := 0, dijo := 0, rumbo := Vector3.ZERO) -> int:
	var va := -1
	var peor := -1
	var pv := 1e9
	for i in CABEN:
		var t := tipo[i]
		if t == NADA:
			va = i
			continue
		if quien[i] == id and (id != 0 or (t == que and ahora - hora[i] < JUNTA_S and lugar[i].distance_squared_to(p) < JUNTA_M2)):
			va = i
			peor = -1
			break
		var v := valor(i, ahora, de)
		if i != _ene and v < pv:
			pv = v
			peor = i
	if va < 0:
		var d := p - de
		if confianza(peor, ahora) > VENCE and PESO[que] * conf / (1.0 + (Vector2(d.x, d.z).length() + absf(d.y) * 1.4) / 12.0) < pv:
			return -1
		va = peor
	if quien[va] != id or tipo[va] == NADA:
		arma[va] = ""
		aguante[va] = 0.0
		me_miraba[va] = 0
	tipo[va] = que
	lugar[va] = p
	hacia[va] = rumbo
	c0[va] = conf
	hora[va] = ahora
	fuente[va] = de_donde
	quien[va] = id
	testigo[va] = dijo
	return va

## Lo está viendo. Se llama en cada mirada: si es el de siempre, sólo pone al día su lugar.
func viendo(id: int, p: Vector3, rumbo: Vector3, mira: bool, ahora: float) -> int:
	if _ene < 0 or quien[_ene] != id or tipo[_ene] == NADA:
		perdio()
		_ene = anotar(ENEMIGO_VISTO, p, 1.0, VISTA, ahora, p, id)
	tipo[_ene] = ENEMIGO_VISTO
	lugar[_ene] = p
	hacia[_ene] = rumbo
	c0[_ene] = 1.0
	hora[_ene] = ahora
	fuente[_ene] = VISTA
	testigo[_ene] = 0
	me_miraba[_ene] = int(mira)
	return _ene

## Dejó de verlo: lo que era seguro pasa a ser un recuerdo.
func perdio() -> void:
	if _ene >= 0 and tipo[_ene] == ENEMIGO_VISTO:
		tipo[_ene] = ULTIMA_POSICION
	_ene = -1

## Qué recuerda de esa persona (−1: nada).
func de(id: int) -> int:
	for i in CABEN:
		if tipo[i] != NADA and quien[i] == id:
			return i
	return -1

## Lo vio caer: ya no lo busca.
func olvida_a(id: int) -> void:
	var i := de(id)
	if i >= 0:
		tipo[i] = NADA

## Fue y no había nadie: las pistas de ahí ya no sirven, y se acuerda de que lo miró.
func revisado(p: Vector3, ahora: float) -> void:
	for i in CABEN:
		if tipo[i] != NADA and i != _ene and absf(lugar[i].y - p.y) < 1.6 and lugar[i].distance_squared_to(p) < JUNTA_M2:
			tipo[i] = NADA
	anotar(HABITACION_INVESTIGADA, p, 0.9, VISTA, ahora, p)

## ¿Miró ahí hace poco y no había nadie? 0 … 1
func vacio(p: Vector3, ahora: float) -> float:
	var x := 0.0
	for i in CABEN:
		if tipo[i] == HABITACION_INVESTIGADA and lugar[i].distance_squared_to(p) < JUNTA_M2:
			x = maxf(x, confianza(i, ahora))
	return x

# ------------------------------------------------------------------------------------------------ preguntar

## La pista que más pesa ahora, con al menos `minimo` de confianza (−1: ninguna). Lo que está mirando y lo ya revisado no son pistas.
func pista(ahora: float, de_p: Vector3, minimo := VENCE) -> int:
	var r := -1
	var mv := 0.0
	for i in CABEN:
		if tipo[i] == NADA or tipo[i] == ENEMIGO_VISTO or tipo[i] == HABITACION_INVESTIGADA or confianza(i, ahora) < minimo:
			continue
		var v := valor(i, ahora, de_p)
		if v > mv:
			mv = v
			r = i
	return r
