extends Node
## LAS VOCES DE LA CAMPAÑA (data/campania/voces.json, assets/voces). Los nuestros hablan por radio: se oyen en el auricular, estén donde estén. Los mercenarios hablan desde donde
## están parados y la voz va con ellos, con pared, puerta o piso de por medio (espacio.gd) y el eco del lugar. Al que cae se le corta la palabra. Nunca se repite la misma
## variante hasta que salieron las demás; el peligro interrumpe; lo demás espera su turno o se calla. Todo se carga antes de empezar (la biblioteca entera son pocos MB:
## traerla del disco en medio de la partida la trabaría). Los textos salen de tools/campania/guion.py. Sin class_name (paquete de código).

signal subtitulo(quien: String, texto: String, seg: float)

const ESPACIO := preload("res://systems/audio/espacio.gd")
const NOMBRE := {"oliver": "OLIVER", "alex": "ALEX", "bruno": "BRUNO", "dante": "DANTE", "merc_a": "MERCENARIO", "merc_b": "MERCENARIO", "merc_c": "MERCENARIO", "merc_m": "MERCENARIO", "merc_r": "MERCENARIO", "merc_h": "MERCENARIO"}
const DIR := "res://assets/voces/"

var datos := {}
var _son := {}                          ## clave → [AudioStream]
var _quedan := {}                       ## clave → variantes que faltan decir (se mezclan de nuevo cuando se acaban)
var _ult := {}                          ## clave → última variante
var no_digas := -1                      ## variante que esta vez no corresponde
var _cuando := {}                       ## clave → cuándo se dijo
var _radio: AudioStreamPlayer
var _bocas: Array = []                  ## AudioStreamPlayer3D
var _de: Array = []                     ## de quién es cada boca (o null)
var _fin_b: Array = []                   ## cuándo termina lo que dice cada una
var _peso_b: Array = []                 ## importancia de lo que dice cada una
var _donde_t := 0.0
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
			var f := "%s%s.ogg" % [DIR, datos[k].get("de", {}).get(str(i), "%s_%d" % [k, i])]
			l.append(load(f) if ResourceLoader.exists(f) else null)
		_son[k] = l
		if respiro.is_valid():
			await respiro.call()

func _ready() -> void:
	_radio = AudioStreamPlayer.new()
	_radio.bus = "SFX"
	_radio.volume_db = 3.0
	add_child(_radio)
	_ecos()
	for i in 6:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = 6.0
		p.max_distance = 45.0
		p.panning_strength = 1.4
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_bocas.append(p)
		_de.append(null)
		_peso_b.append(0)
		_fin_b.append(0.0)

## El eco del lugar: «Seco» para una oficina, «Hondo» para el andén y las cocheras. Cuelgan de los canales de siempre.
func _ecos() -> void:
	for x in [["VozSeca", 0.25, 0.05, 0.0], ["VozHonda", 0.85, 0.24, 0.0], ["VozPared", 0.6, 0.2, 1250.0], ["VozPiso", 0.8, 0.28, 620.0]]:
		if AudioServer.get_bus_index(x[0]) >= 0:
			continue
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, x[0])
		AudioServer.set_bus_send(i, "SFX")
		if x[3] > 0.0:
			var f := AudioEffectLowPassFilter.new()
			f.cutoff_hz = x[3]
			f.resonance = 0.4
			AudioServer.add_bus_effect(i, f)
		var e := AudioEffectReverb.new()
		e.room_size = x[1]
		e.damping = 0.55
		e.wet = x[2]
		e.dry = 1.0
		e.hipass = 0.12
		AudioServer.add_bus_effect(i, e)

func tiene(clave: String) -> bool:
	return datos.has(clave) and _son.has(clave) and _son[clave].any(func(x): return x != null)

func hablando() -> bool:
	return _habla > 0.0 or not _cola.is_empty() or _pausa > 0.0

func hace(clave: String) -> float:
	return _t - float(_cuando.get(clave, -999.0))

func _elige(clave: String) -> int:
	var n: int = datos[clave].textos.size()
	var l: Array = _quedan.get(clave, [])
	if l.is_empty():
		l = range(n)
		if _son.has(clave) and _son[clave].any(func(x): return x != null):
			l = l.filter(func(i): return _son[clave][i] != null)
		l.shuffle()
		if l.size() > 1 and l[-1] == int(_ult.get(clave, -1)):
			l.reverse()
	var i: int = l.pop_back()
	if i == no_digas and n > 1:
		var otro: int = l.pop_back() if not l.is_empty() else (i + 1) % n
		l.append(i)
		i = otro
	no_digas = -1
	_quedan[clave] = l
	_ult[clave] = i
	_cuando[clave] = _t
	return i

## [canal, decibeles] de una voz en `donde`: libre, detrás de algo (pared o puerta cerrada) o en otro piso; el eco, según el tamaño del lugar.
func _canal(donde: Vector3) -> Array:
	if ESPACIO.yo == null:
		return ["SFX", 0.0]
	var c: Array = ESPACIO.yo._por_donde(donde, null, 0.0)
	if c[0] == "Pared":
		return ["VozPared", 1.0]
	if c[0] == "Piso":
		return ["VozPiso", 1.0]
	var t = ESPACIO.yo.torre
	if t != null:
		var a: Array = t.ambiente(donde)
		if a[1] >= 0:
			var q: Array = a[0].mod.ambientes[a[1]]
			if absf(float(q[2]) - float(q[0])) * absf(float(q[3]) - float(q[1])) > 140.0:
				return ["VozHonda", 0.0]
	return ["VozSeca", 0.0]

func _dice(clave: String, donde = null, quien_ = null, peso := 0) -> float:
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
		var k := -1
		for q in _bocas.size():
			if _de[q] != null and _de[q] == quien_:                       # el que ya estaba hablando se corta a sí mismo
				k = q
				break
			if not _bocas[q].playing and k < 0:
				k = q
		if k < 0:
			for q in _bocas.size():
				if _peso_b[q] < peso:
					k = q
					break
		if k < 0:
			return 0.0
		var p: AudioStreamPlayer3D = _bocas[k]
		var c := _canal(donde)
		_de[k] = quien_
		_peso_b[k] = peso
		_fin_b[k] = _t + seg
		p.stream = st
		p.bus = c[0]
		p.volume_db = 4.0 + c[1]
		p.global_position = donde
		p.play()
	if donde == null or ESPACIO.yo == null or ESPACIO.yo.oyente == null or ESPACIO.yo.oyente.global_position.distance_to(donde) < 26.0:
		subtitulo.emit(quien, str(datos[clave].textos[i]), seg)
	return seg

## Se calla el que hablaba (cayó, o vio algo): se apaga en un suspiro, sin chasquido.
func corta(quien) -> void:
	for q in _bocas.size():
		if _de[q] == quien and _bocas[q].playing:
			_de[q] = null
			var p: AudioStreamPlayer3D = _bocas[q]
			var w := create_tween()
			w.tween_property(p, "volume_db", -40.0, 0.09)
			w.tween_callback(p.stop)

func habla_de(quien) -> bool:
	for q in _bocas.size():
		if _de[q] == quien and _t < _fin_b[q]:
			return true
	return false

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
func en(clave: String, donde: Vector3, cada := 0.0, quien = null, peso := 0) -> bool:
	if not datos.has(clave) or hace(clave) < cada:
		return false
	return _dice(clave, donde, quien, peso) > 0.0

func _process(dt: float) -> void:
	_t += dt
	_donde_t -= dt
	var ve := _donde_t <= 0.0
	if ve:
		_donde_t = 0.4
	for q in _bocas.size():                                               # la voz va con el que habla, y cambia si se abre o se cierra una puerta en el medio
		if _de[q] != null and _bocas[q].playing:
			if not is_instance_valid(_de[q]) or not _de[q].vivo:
				corta(_de[q])
				continue
			var w: Vector3 = _de[q].ojo()
			_bocas[q].global_position = w
			if ve:
				var c := _canal(w)
				if _bocas[q].bus != c[0]:
					_bocas[q].bus = c[0]
					_bocas[q].volume_db = 4.0 + c[1]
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
