extends Node
## LA TENSIÓN: un zumbido grave, como un enjambre lejos, que crece con un mercenario cerca aunque no se lo vea, y un pulso que entra cuando el jugador se queda estudiando a uno.
## Dos pistas nada más, siempre bajitas: por encima se tienen que oír los pasos. Sin class_name (paquete de código).

var m
var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _ka := 0.0
var _kb := 0.0
var _t := 0.0
var _qa := 0.0
var _qb := 0.0

func _ready() -> void:
	_a = _pista("camp_enjambre")
	_b = _pista("camp_pulso")

func _pista(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "SFX"
	p.volume_db = -80.0
	var f := "res://assets/voces/%s.ogg" % n
	if ResourceLoader.exists(f):
		p.stream = load(f)
		p.stream.set("loop", true)
	add_child(p)
	return p

func _process(dt: float) -> void:
	if m.yo == null or m.yo.a == null or _a.stream == null:
		return
	_t -= dt
	if _t <= 0.0:
		_t = 0.25
		var d := 99.0
		for b in m._mercs:
			if b.vivo and not b.afuera and absf(b.pos().y - m.yo.pos().y) < 2.5:
				d = minf(d, b.pos().distance_to(m.yo.pos()))
		_qa = 0.0 if m.fin or m.intocable else clampf(1.0 - (d - 7.0) / 18.0, 0.0, 1.0)
		var est: bool = not m.en_alarma() and (m._mira_s > 0.4 or m._parado_s > 2.0 and d < 24.0 and m._peligro != null and m._peligro.vivo and m.transcurrido - m._peligro_t < 1.0)
		_qb = 1.0 if est and not m.fin else (0.85 if m.en_alarma() else 0.0)
	_ka = move_toward(_ka, _qa, dt * 0.35)
	_kb = move_toward(_kb, _qb, dt * (0.4 if _qb > _kb else 0.25))
	for x in [[_a, _ka, -15.0], [_b, _kb, -14.0]]:
		if x[1] > 0.01:
			if not x[0].playing:
				x[0].play()
			x[0].volume_db = linear_to_db(x[1]) + x[2]
		elif x[0].playing:
			x[0].stop()
