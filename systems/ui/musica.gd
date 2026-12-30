extends AudioStreamPlayer
## MÚSICA de los menús (0.99.39, elegida por el dueño): suena en todas las pantallas del cuartel, entra y sale con fundido y se calla en la partida.
## Va por el bus «Ambiente»: obedece el volumen de ambiente de CONFIGURACIÓN. La crea scenes/main.gd. Sin class_name (paquete de código).
const PISTA := "res://assets/sonidos/musica_menu.ogg"
const NIVEL := -9.0
var _tw: Tween

func _ready() -> void:
	name = "Musica"
	bus = "Ambiente"
	process_mode = Node.PROCESS_MODE_ALWAYS
	volume_db = -60.0
	if ResourceLoader.exists(PISTA):                       # el paquete de sonidos puede no haber bajado todavía
		var s: AudioStreamOggVorbis = load(PISTA)
		s.loop = true
		stream = s

func suena() -> void:
	if stream == null:
		return
	if not playing:
		play()
	_a(NIVEL, 2.5)

func calla() -> void:
	if playing:
		_a(-60.0, 0.9).tween_callback(stop)

func _a(db: float, t: float) -> Tween:
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "volume_db", db, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if db > -30.0 else Tween.EASE_IN)
	return _tw

func _notification(q: int) -> void:
	if q == NOTIFICATION_APPLICATION_PAUSED:               # el teléfono pasó a otra aplicación
		stream_paused = true
	elif q == NOTIFICATION_APPLICATION_RESUMED:
		stream_paused = false
