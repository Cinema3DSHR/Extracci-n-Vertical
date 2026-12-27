extends RefCounted
## MEDALLAS de las partidas rápidas (dueño 25/12/2026): cada baja tuya da una. Acá se decide CUÁL; el dibujo va en systems/ui/medallas_ui.gd y la imagen
## (una sola, systems/ui/medallas.webp) la hace tools/medallas/medallas.py. En la EXTRACCIÓN no hay medallas ni carteles: es más realista (regla del dueño).
## Una baja puede valer por varias cosas: en pantalla sale la de más galones, en el resumen del final se cuentan todas. Sin class_name (paquete de código).

const TANDA := 4.0                 ## s sin otra baja: la fila se va y se corta la tanda (doble, triple, multi)
const CERCA := 3.0                 ## m
const LEJOS := 35.0                ## m
const CALMA := 6.0                 ## s sin ver a ningún rival: estaba desprevenido
const CELDA := Vector2(176, 212)   ## cada medalla en la lámina
const ORDEN := ["kill", "headshot", "quemarropa", "lejano", "granada", "fuego", "silencioso", "atraves", "sangre", "venganza", "doble", "triple", "multi", "racha5", "racha10", "colateral"]   ## el de la lámina (LISTA en medallas.py)
const M := {                       ## nombre, galones
	"kill": ["KILL", 1], "headshot": ["HEADSHOT", 2], "quemarropa": ["QUEMARROPA", 2], "lejano": ["TIRO LEJANO", 2], "granada": ["GRANADA", 2], "fuego": ["FUEGO", 2],
	"silencioso": ["SILENCIOSO", 2], "atraves": ["TRASPASADO", 2], "sangre": ["PRIMERA SANGRE", 3], "venganza": ["VENGANZA", 3], "doble": ["DOBLE KILL", 2],
	"triple": ["TRIPLE KILL", 3], "multi": ["MULTI KILL", 4], "racha5": ["RACHA DE 5", 4], "racha10": ["RACHA DE 10", 4], "colateral": ["COLATERAL", 4]}
const GANA := ["racha10", "colateral", "racha5", "multi", "venganza", "sangre", "triple", "atraves", "silencioso", "headshot", "lejano", "quemarropa", "granada", "fuego", "doble", "kill"]   ## de la más valiosa a la que menos (a igual cantidad de galones, la primera)

var yo                             ## participante del jugador (bot_tactico)
var ganadas := {}                  ## id → cuántas
var dano := 0.0                    ## vida que le sacaste a los rivales
var racha := 0
var racha_max := 0
var _tanda := 0
var _ult := -99.0
var _tiro := -1
var _me_bajo = null                ## el último que te eliminó
var _hubo := false                 ## ya cayó alguien en la partida
var _sorpresa := {}                ## rival → [cuándo le diste el primer tiro, si estaba desprevenido]

static var _lam: Texture2D
static func lamina() -> Texture2D:
	if _lam == null:
		_lam = load("res://systems/ui/medallas.webp")
	return _lam
static func region(id: String) -> Rect2:
	var i := ORDEN.find(id)
	return Rect2(Vector2(i % 4, i / 4) * CELDA, CELDA)
## La dibuja apoyada en `pie`, de `alto` px.
static func dibuja(c: CanvasItem, id: String, pie: Vector2, alto: float, col := Color.WHITE) -> void:
	var t := Vector2(alto * CELDA.x / CELDA.y, alto)
	c.draw_texture_rect_region(lamina(), Rect2(pie - Vector2(t.x * 0.5, t.y), t), region(id), col)

## Le pegaste a `b` (señal damaged del cuerpo): suma el daño y anota si estaba desprevenido cuando empezó.
func pego(b, info: Dictionary, t: float) -> void:
	if yo.a == null or info.get("shooter") != yo.a or b.eq == yo.eq:
		return
	dano += maxf(float(info.get("final_damage", 0.0)) + minf(b.a.health, 0.0), 0.0)
	var s: Array = _sorpresa.get(b, [-99.0, false])
	if t - float(s[0]) > 3.0:
		s = [t, not b.ve and b.perdido_t > CALMA]
	if b.ve and b.blanco == yo:
		s[1] = false
	_sorpresa[b] = s

## Cayó alguien. Si lo bajaste vos devuelve {id, todas, tanda, partes: [[texto, tono]]} para mostrar; si no, {}. Tono: 0 blanco · 1 ámbar · 2 rojo.
func baja(por, b, info: Dictionary, t: float) -> Dictionary:
	var primera := not _hubo
	if por != null and por.eq != b.eq:
		_hubo = true
	if b == yo:
		racha = 0
		if por != null and por != yo:
			_me_bajo = por
		return {}
	if por != yo or b.eq == yo.eq:
		return {}
	racha += 1
	racha_max = maxi(racha_max, racha)
	_tanda = _tanda + 1 if t - _ult <= TANDA else 1
	_ult = t
	# ---- cómo cayó
	var tipo := str(info.get("type", ""))
	var bala := tipo == "bullet"
	var lejos: float = b.pos().distance_to(yo.pos())
	var tec := []
	if bala and int(info.get("muros", 0)) > 0:
		tec.append("atraves")
	if tipo in ["knife", "punch", "kick"] or (_sorpresa.has(b) and bool(_sorpresa[b][1]) and not (b.ve and b.blanco == yo) and tipo in ["bullet", "fire"]):
		tec.append("silencioso")
	if bala and str(info.get("zone", "")) == "head":
		tec.append("headshot")
	if bala and lejos > LEJOS:
		tec.append("lejano")
	if bala and lejos < CERCA:
		tec.append("quemarropa")
	if tipo == "fragment" or (tipo == "blast" and not str(info.get("explosion", "")) in ["cartucho", "trampa"]):
		tec.append("granada")
	if tipo == "fire" or (bala and str(info.get("ammo", "")) == "in"):
		tec.append("fuego")
	_sorpresa.erase(b)
	# ---- qué más fue
	var todas := tec.duplicate()
	if bala and int(info.get("tiro", -1)) == _tiro and _tiro > 0:
		todas.append("colateral")
	_tiro = int(info.get("tiro", -1)) if bala else -1
	if b == _me_bajo:
		todas.append("venganza")
		_me_bajo = null
	if primera:
		todas.append("sangre")
	if _tanda in [2, 3, 4]:
		todas.append(["doble", "triple", "multi"][_tanda - 2])
	if racha == 5:
		todas.append("racha5")
	elif racha % 10 == 0:
		todas.append("racha10")
	if todas.is_empty():
		todas.append("kill")
	todas.sort_custom(antes)
	for k in todas:
		ganadas[k] = int(ganadas.get(k, 0)) + 1
	return {"id": todas[0], "todas": todas, "tanda": _tanda, "partes": _dice(str(todas[0]), str(tec[0]) if not tec.is_empty() else "", b.nombre, lejos)}

static func antes(x: String, y: String) -> bool:
	return GANA.find(x) < GANA.find(y)

func _dice(id: String, tec: String, quien: String, lejos: float) -> Array:
	var r := []
	if not id in ["kill", "headshot", "quemarropa", "lejano", "granada", "fuego", "silencioso", "atraves"]:
		r.append([str(M[id][0]) + "  ·  ", 1])
	elif _tanda > 1:
		r.append([str(M[["doble", "triple", "multi"][mini(_tanda, 4) - 2]][0]) + "  ·  ", 1])
	r.append(["Eliminaste a ", 0])
	r.append([quien, 2])
	var como: String = {"headshot": " con un tiro a la cabeza", "quemarropa": " a quemarropa", "granada": " con una granada", "fuego": " con fuego", "silencioso": " sin que te viera",
		"atraves": " a través de la pared", "lejano": " a %d metros" % roundi(lejos)}.get(tec, "")
	if como != "":
		r.append([como, 0])
	return r
