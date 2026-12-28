extends Node
## Sonido (autoload «Sfx»): efectos 3D con un grupo fijo de reproductores reutilizables, ambiente en bucle y un poco de eco.
## Cada sonido 3D también puede generar ruido para la IA (NoiseBus).
##
## Los archivos están en res://assets/sounds/<nombre>.(ogg|wav). Variantes: <nombre>_0, _1… se eligen al azar.
## Para reemplazar un sonido por una grabación mejor basta dejar un archivo con el mismo nombre.

const DIR := "res://assets/sounds/"
const POOL_3D := 28
const POOL_2D := 8

var _streams := {}            ## nombre → Array[AudioStream] (variantes)
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var _amb := {}                ## nombre → AudioStreamPlayer (ambiente)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = 6.0
		p.max_distance = 60.0
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_p3.append(p)
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_p2.append(p)

func _make_buses() -> void:
	for bus_name in ["SFX", "Ambiente"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, "Master")
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var eco := AudioEffectReverb.new()             # paredes cerca: siempre bajo techo
		eco.room_size = 0.4
		eco.damping = 0.6
		eco.wet = 0.12
		eco.dry = 1.0
		AudioServer.add_bus_effect(sfx, eco)
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(sfx, lim)
		_sordo = AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(0, _sordo, 0)
		AudioServer.set_bus_effect_enabled(0, 0, false)

## Tímpanos rotos (explosión cerca): todo suena apagado unos segundos.
var _sordo: AudioEffectLowPassFilter
func set_deaf(seconds: float) -> void:
	_sordo.cutoff_hz = lerpf(20000.0, 450.0, clampf(seconds / 3.0, 0.0, 1.0))
	AudioServer.set_bus_effect_enabled(0, 0, seconds > 0.0)

func has(sound: String) -> bool:
	return not _variants(sound).is_empty()

func _variants(sound: String) -> Array:
	if _streams.has(sound):
		return _streams[sound]
	var out := []
	for ext in ["ogg", "wav", "mp3"]:
		var p: String = DIR + sound + "." + ext
		if ResourceLoader.exists(p):
			out.append(load(p))
	for i in 8:
		for ext in ["ogg", "wav", "mp3"]:
			var p: String = "%s%s_%d.%s" % [DIR, sound, i, ext]
			if ResourceLoader.exists(p):
				out.append(load(p))
	_streams[sound] = out
	return out

func _pick(sound: String) -> AudioStream:
	var v := _variants(sound)
	if v.is_empty():
		return null
	return v[randi() % v.size()]


func play(sound: String, pos: Vector3, volume_db := 0.0, pitch := 1.0, noise := 0.0, source: Node = null) -> void:
	if noise > 0.0:
		NoiseBus.emit_noise(pos, noise, source)
	var s := _pick(sound)
	if s == null:
		return
	var p := _p3[_i3]
	_i3 = (_i3 + 1) % POOL_3D
	p.stream = s
	p.global_position = pos
	p.volume_db = volume_db
	p.pitch_scale = maxf(pitch * randf_range(0.95, 1.05), 0.05)
	p.play()

## Sonido de interfaz o del propio jugador (sin posición).
func play_ui(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	var s := _pick(sound)
	if s == null:
		return
	var p := _p2[_i2]
	_i2 = (_i2 + 1) % POOL_2D
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func ambient(sound: String, volume_db := -10.0) -> void:
	if _amb.has(sound):
		return
	var s := _pick(sound)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	elif s is AudioStreamWAV:
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(s as AudioStreamWAV).loop_end = (s as AudioStreamWAV).data.size()
	var p := AudioStreamPlayer.new()
	p.bus = "Ambiente"
	p.stream = s
	p.volume_db = volume_db
	add_child(p)
	p.play()
	_amb[sound] = p


func stop_ambient() -> void:
	for k in _amb:
		(_amb[k] as AudioStreamPlayer).queue_free()
	_amb.clear()
