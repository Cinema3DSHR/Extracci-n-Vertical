class_name Radio
extends Node
## Radio de la HISTORIA: frases grabadas con ElevenLabs (assets/audio/story/<personaje>/<id>.ogg, ya con filtro de radio) y
## sus subtítulos (data/campaign/voices.json). Una sola voz a la vez: las frases esperan en cola; las urgentes («¡Me vieron!»)
## cortan la que suena. Cada frase tiene un descanso para no repetirse. Sin archivo, igual se muestra el subtítulo.

signal subtitle(who: String, text: String)
signal said(id: String)

const WHO := {"lobo": "LOBO", "sombra": "SOMBRA", "condor": "CÓNDOR"}
var lines := {}
var log: Array = []                 ## [id] en el orden en que sonaron (pruebas y resumen)
var _queue: Array = []
var _player: AudioStreamPlayer
var _busy_until := 0.0
var _last := {}                     ## id → cuándo sonó (tiempo real)
var muted := false                  ## (pruebas) no reproduce audio, sólo subtítulos

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign/voices.json"))
	if d is Dictionary:
		lines = d.get("lines", {})
	_player = AudioStreamPlayer.new()
	_player.bus = "Master"
	add_child(_player)

func _clock() -> float:
	return Time.get_ticks_msec() / 1000.0

## Pide una frase. cooldown: segundos mínimos entre dos veces la misma; urgent: corta lo que suena.
func say(id: String, cooldown := 8.0, urgent := false) -> void:
	if not lines.has(id):
		return
	if _last.has(id) and _clock() - float(_last[id]) < cooldown:
		return
	_last[id] = _clock()
	if urgent:
		_queue.clear()
		_busy_until = 0.0
		_player.stop()
	if _queue.size() >= 3:
		_queue.pop_front()             # nunca se acumulan frases viejas
	_queue.append(id)

func _process(_d: float) -> void:
	if _queue.is_empty() or _clock() < _busy_until:
		return
	var id: String = _queue.pop_front()
	var who := id.split("/")[0]
	var text := str((lines[id] as Dictionary).get("text", ""))
	var dur := 0.9 + text.length() * 0.065
	var p := "res://assets/audio/story/%s.ogg" % id
	if not muted and ResourceLoader.exists(p):
		var st: AudioStream = load(p)
		_player.stream = st
		_player.volume_db = 2.0
		_player.play()
		dur = st.get_length() + 0.35
		Sfx.play_ui("radio_click", -10.0)
	_busy_until = _clock() + dur
	log.append(id)
	subtitle.emit(str(WHO.get(who, who.to_upper())), text)
	said.emit(id)

func busy() -> bool:
	return _clock() < _busy_until or not _queue.is_empty()
