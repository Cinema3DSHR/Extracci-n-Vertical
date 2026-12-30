extends Node
## LAS VOCES DE LA CAMPAÑA (data/campania/voces.json, assets/voces). Los nuestros hablan por radio: se oyen en el auricular, estén donde estén. Los mercenarios hablan desde donde
## están parados, con pared de por medio si la hay (espacio.gd). Nunca se repite la misma variante dos veces seguidas; el peligro interrumpe; lo demás espera su turno
## o se calla. Todo se carga antes de empezar. Sin class_name (paquete de código).

signal subtitulo(quien: String, texto: String, seg: float)

const ESPACIO := preload("res://systems/audio/espacio.gd")
const NOMBRE := {"oliver": "OLIVER", "alex": "ALEX", "bruno": "BRUNO", "dante": "DANTE", "merc_a": "MERCENARIO", "merc_b": "MERCENARIO", "merc_c": "MERCENARIO"}
const DIR := "res://assets/voces/"

var datos := {}
var _son := {}                          ## clave → [AudioStream]
var _ult := {}                          ## clave → última variante
var _cuando := {}                       ## clave → cuándo se dijo
var _radio: AudioStreamPlayer
var _bocas: Array = []                  ## AudioStreamPlayer3D
var _cola: Array = []                   ## guion: [clave, pausa antes, callable al empezar]
var _pausa := 0.0
var _peso := 0                          ## importancia de lo que suena por radio
var _t := 0.0
var _habla := 0.0                       ## s que le quedan a lo que suena por radio
var _calla := 0.0                       ## s que faltan para que alguien pueda volver a comentar algo

func _init() -> void:
	name = "Voces"
	datos = JSON.parse_string(FileAccess.get_file_as_string("res://data/campania/voces.json"))

## `solo`: los que hacen falta ([] = todos).
func cargar(respiro := Callable(), solo := []) -> void:
	for k in datos:
		if not solo.is_empty() and not str(k).get_slice(".", 0) in solo:
			continue
		var l := []
		for i in datos[k].textos.size():
			var f := "%s%s_%d.ogg" % [DIR, k, i]
			l.append(load(f) if ResourceLoader.exists(f) else null)
		_son[k] = l
		if respiro.is_valid():
			await respiro.call()

func _ready() -> void:
	_radio = AudioStreamPlayer.new()
	_radio.bus = "SFX"
	_radio.volume_db = 3.0
	add_child(_radio)
	for i in 4:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = 6.0
		p.max_distance = 45.0
		p.panning_strength = 1.4
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_bocas.append(p)

func hablando() -> bool:
	return _habla > 0.0 or not _cola.is_empty() or _pausa > 0.0

func hace(clave: String) -> float:
	return _t - float(_cuando.get(clave, -999.0))

func _elige(clave: String) -> int:
	var n: int = datos[clave].textos.size()
	var i := randi() % n
	if n > 1 and i == int(_ult.get(clave, -1)):
		i = (i + 1) % n
	_ult[clave] = i
	_cuando[clave] = _t
	return i

func _dice(clave: String, donde = null) -> float:
	var i := _elige(clave)
	var st: AudioStream = _son[clave][i] if _son.has(clave) else null
	var quien := clave.get_slice(".", 0)
	var seg := st.get_length() if st != null else 0.8 + str(datos[clave].textos[i]).length() * 0.06
	if donde == null:
		if st != null:
			_radio.stream = st
			_radio.play()
		_habla = seg
	elif st != null:
		var p: AudioStreamPlayer3D = _bocas[0]
		for q in _bocas:
			if not q.playing:
				p = q
				break
		var c: Array = ESPACIO.yo._por_donde(donde, null) if ESPACIO.yo != null else ["SFX", 0.0]
		p.stream = st
		p.bus = c[0]
		p.volume_db = 4.0 + c[1]
		p.global_position = donde
		p.play()
	subtitulo.emit(quien, str(datos[clave].textos[i]), seg)
	return seg

## Un comentario por radio. `peso`: 0 charla · 1 aviso · 2 peligro (corta lo que se esté diciendo). `cada` = s mínimos entre dos iguales. true si se dijo.
func radio(clave: String, peso := 0, cada := 12.0) -> bool:
	if not datos.has(clave) or hace(clave) < cada:
		return false
	if not _cola.is_empty() and peso < 2:
		return false
	if _habla > 0.0 or _pausa > 0.0:
		if peso <= _peso or _habla <= 0.0:
			return false
	elif _calla > 0.0 and peso < 1:
		return false
	if peso >= 2:
		_cola.clear()
		_pausa = 0.0
	_peso = peso
	_calla = _dice(clave) + (3.5 if peso == 0 else 1.8)
	return true

## Responde `clave` cuando termine lo que suena (dentro de `antes` s).
func contesta(clave: String, antes := 0.45) -> void:
	if datos.has(clave):
		_cola.append([clave, antes, Callable()])

## Diálogo escrito: se dice entero y en orden. Cada renglón: clave, o [clave, pausa antes, Callable].
func guion(l: Array) -> void:
	for x in l:
		_cola.append([x, 0.35, Callable()] if x is String else [x[0], float(x[1]), x[2] if x.size() > 2 else Callable()])

func calla() -> void:
	_cola.clear()
	_pausa = 0.0
	_habla = 0.0
	_radio.stop()

## Un mercenario, desde `donde`.
func en(clave: String, donde: Vector3, cada := 0.0) -> bool:
	if not datos.has(clave) or hace(clave) < cada:
		return false
	_dice(clave, donde)
	return true

func _process(dt: float) -> void:
	_t += dt
	_calla = maxf(_calla - dt, 0.0)
	_habla = maxf(_habla - dt, 0.0)
	if _habla > 0.0:
		return
	if _pausa > 0.0:
		_pausa -= dt
		if _pausa > 0.0:
			return
		if not _cola.is_empty():
			var x: Array = _cola.pop_front()
			if (x[2] as Callable).is_valid():
				x[2].call()
			if x[0] != "":
				_peso = 1
				_calla = _dice(x[0]) + 1.5
	elif not _cola.is_empty():
		_pausa = maxf(_cola[0][1], 0.01)
