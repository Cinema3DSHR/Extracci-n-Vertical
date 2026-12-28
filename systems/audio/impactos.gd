extends RefCounted
## LO QUE SUENA CUANDO LLEGA UNA BALA (dueño 25/12/2026: «los impactos en pared, madera y chapas, el suelo, los cuerpos y los disparos que pasan cerca»).
##  * PARED, MUEBLE, AUTO: el material de cada choque sale de data/materiales.json (tools/mapas/materiales.py); el piso, de c90_pasos.superficie. Suena desde donde pega, tapado si hay una pared en el medio.
##  * REBOTE: de costado contra algo duro, la bala sale silbando.
##  * CUERPO: distinto en la cabeza, el torso y los brazos o piernas. (Lo que frena la protección lo suena c90_actor.)
##  * LA QUE PASA CERCA: chasquido si es más rápida que el sonido, silbido si no (silenciada de pistola, .45, perdigones). Se oye hasta PASA_M metros, más fuerte cuanto más cerca.
## Sin class_name (paquete de código). Sonidos: tools/sfx/tiros.py.

const ESPACIO := preload("res://systems/audio/espacio.gd")
const PASOS := preload("res://systems/audio/c90_pasos.gd")
const LETRA := {"h": "hormigon", "y": "yeso", "m": "madera", "c": "chapa", "a": "acero", "p": "piso", "t": "tierra", "s": "tela", "v": "vidrio"}
const DE_SUP := {"concrete": "hormigon", "wood": "madera", "metal": "chapa", "glass": "vidrio", "dirt": "tierra"}
const DE_PISO := {"concrete": "hormigon", "asphalt": "hormigon", "tile": "piso", "wood": "madera", "metal": "acero", "dirt": "tierra", "grass": "tela"}
const EFECTO := {"hormigon": "concrete", "yeso": "concrete", "piso": "concrete", "madera": "wood", "chapa": "metal", "acero": "metal", "vidrio": "glass"}
const VOL := {"hormigon": -3.0, "yeso": -4.0, "madera": -3.0, "chapa": -4.0, "acero": -3.0, "piso": -4.0, "tierra": -5.0, "tela": -5.0, "vidrio": -4.0}
const REBOTA := {"hormigon": 0.45, "piso": 0.45, "acero": 0.75, "chapa": 0.55}      ## chance de salir silbando cuando pega muy de costado
const PASA_M := 6.0
const POR_TIRO := 3                          ## los perdigones de un escopetazo no suenan de a ocho

static var ultimo := ""                      ## el último sonido pedido (lo mira tests/impactos.gd)
static var _tabla := {}
static var _quien := 0
static var _cuadro := -1
static var _n := 0
static var _paso := {}                       ## tirador → cuadro en que ya pasó una suya

static func tabla(mapa: String) -> String:
	if _tabla.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/materiales.json"))
		_tabla = j if j is Dictionary else {"": ""}
	return str(_tabla.get(mapa, ""))

## El choque que se acaba de agregar a `sb` es de este material (se llama una vez por forma, en orden).
static func anota(sb: Object, letras: String, i: int) -> void:
	sb.set_meta("mat", str(sb.get_meta("mat", "")) + (letras[i] if i < letras.length() else "-"))

static func material(col: Object, forma: int, punto: Vector3) -> String:
	if col == null:
		return "hormigon"
	if col.has_meta("piso"):
		return DE_PISO.get(PASOS.superficie(punto + Vector3.UP * 0.05), "hormigon")
	var s := str(col.get_meta("mat", ""))
	if forma >= 0 and forma < s.length() and LETRA.has(s[forma]):
		return LETRA[s[forma]]
	return DE_SUP.get(str(col.get_meta("surface", "concrete")), "hormigon")

static func efecto(mat: String) -> String:
	return EFECTO.get(mat, "suave")

## ¿Este sonido entra, o ya sonaron bastantes perdigones del mismo tiro? Devuelve cuánto bajarlo, o 1 si no entra.
static func _cupo(quien: Node) -> float:
	var id := quien.get_instance_id() if quien != null else 0
	var c := Engine.get_physics_frames()
	if id != _quien or c != _cuadro:
		_quien = id
		_cuadro = c
		_n = 0
	_n += 1
	return 1.0 if _n > POR_TIRO else -3.0 * (_n - 1)

static func _suena(n: String, p: Vector3, vol: float, tono: float, ruido: float, quien: Node) -> void:
	ultimo = n
	ESPACIO.golpe(n, p, vol, tono, ruido, quien)

static func pega(mat: String, p: Vector3, normal: Vector3, dir: Vector3, quien: Node) -> void:
	var baja := _cupo(quien)
	if baja > 0.0:
		return
	p += normal * 0.12                                          # apenas despegado: que la propia pared no lo tape
	_suena("imp_" + mat, p, float(VOL.get(mat, -4.0)) + baja, 1.0, 6.0, quien)
	if absf(dir.dot(normal)) < 0.36 and randf() < float(REBOTA.get(mat, 0.0)):
		ESPACIO.golpe("rebote", p, -6.0 + baja, randf_range(0.9, 1.15), 0.0, quien)

## La que rebotó en un casco o en una placa y se fue silbando.
static func rebota(p: Vector3, quien: Node) -> void:
	ESPACIO.golpe("rebote", p, -5.0, randf_range(0.95, 1.2), 0.0, quien)

static func cuerpo(zona: String, p: Vector3, quien: Node) -> void:
	var baja := _cupo(quien)
	if baja > 0.0:
		return
	_suena("imp_cabeza" if zona in ["head", "neck"] else ("imp_cuerpo" if zona in ["torso", "pelvis"] else "imp_miembro"), p, baja, 1.0, 0.0, quien)

## ¿La bala de esta arma va más rápido que el sonido? (por el calibre real: la velocidad del juego no lo dice)
static func supersonica(w) -> bool:
	if w == null:
		return true
	var c := str(w.stats.get("caliber", ""))
	if c.begins_with(".45 A") or c.begins_with(".38") or c.begins_with("12"):
		return false
	return not (bool(w.stats.get("suppressed", false)) and str(w.stats.get("class", "")) in ["pistol", "smg"])      # con silenciador, las de pistola se usan con munición lenta

static func pasa(donde: Vector3, d: float, quien: Node) -> void:
	var c := Engine.get_physics_frames()
	var id := quien.get_instance_id() if quien != null else 0
	if d > PASA_M or int(_paso.get(id, -1)) == c:
		return
	if _paso.size() > 40:
		_paso.clear()
	_paso[id] = c
	var w = quien.weapon() if quien != null and quien.has_method("weapon") else null
	_suena("pasa_super" if supersonica(w) else "pasa_sub", donde, lerpf(0.0, -13.0, clampf((d - 0.4) / (PASA_M - 0.4), 0.0, 1.0)), randf_range(0.92, 1.1), 0.0, null)
