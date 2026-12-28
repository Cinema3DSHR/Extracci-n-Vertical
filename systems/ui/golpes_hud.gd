extends Control
## LO QUE SE SIENTE AL PEGAR Y AL RECIBIR (en todos los mapas y modos):
##  * marca de impacto en el lugar exacto donde ENTRÓ la bala: blanca al cuerpo, ámbar a la cabeza, roja al abatir, con su sonido. Si se la frenó la protección no hay
##    marca ni dibujito (dueño 28/12/2026: «no pongas escuditos ni nada de eso»): se escucha contra qué pegó, y el que la recibió acusa el golpe;
##  * cuando te pegan, el borde se pone rojo un instante, entre o no entre la bala;
##  * arco que señala de qué lado te tiraron, y la vista que se sacude para el lado contrario;
##  * con poca vida, marco rojo fino que late y el corazón de fondo.
## Sólo líneas: nada transparente a pantalla completa. Lo crea c90_game. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
var juego
var _marcas: Array = []                     ## [punto en el mundo, clase 0 cuerpo · 1 cabeza · 2 abatido, edad]
var _arcos: Array = []                      ## [posición del que tiró, edad, fuerza]
var _busca := 0.0
var _late := 0.0
var _vida := 1.0
const DURA := [0.16, 0.24, 0.42]
var _rojo := 0.0                            ## el golpe recibido recién (1 → 0)
var _pinto := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	_busca -= dt
	if _busca <= 0.0:
		_busca = 0.4
		for a in get_tree().get_nodes_in_group("actors"):
			if not a.has_meta("golpes_hud"):
				a.set_meta("golpes_hud", true)
				a.damaged.connect(_pego.bind(a))
	var antes := _marcas.size() + _arcos.size()
	for m in _marcas:
		m[2] += dt
	for m in _arcos:
		m[1] += dt
	_marcas = _marcas.filter(func(m): return m[2] < DURA[m[1]])
	_arcos = _arcos.filter(func(m): return m[1] < 1.1)
	var y = juego.player
	var v := 1.0
	if y != null and is_instance_valid(y) and not y.is_dead():
		v = clampf(y.health / y.max_health, 0.0, 1.0)
	if v < 0.35:
		_late -= dt
		if _late <= 0.0:
			_late = lerpf(0.62, 1.0, v / 0.35)
			Sfx.play_ui("heartbeat", lerpf(-7.0, -15.0, v / 0.35))
	_rojo = maxf(_rojo - dt / 0.45, 0.0) if _rojo > 0.0 else 0.0
	if antes > 0 or v < 0.35 or _vida < 0.35 or _rojo > 0.0 or _pinto:
		queue_redraw()
	_vida = v

func _pego(info: Dictionary, victima) -> void:
	var yo = juego.player
	if yo == null or not is_instance_valid(yo):
		return
	if victima == yo:
		var q = info.get("shooter")
		var d: Vector3 = info.get("dir", Vector3.ZERO)
		var de: Vector3 = q.global_position if q is Node3D and is_instance_valid(q) else yo.global_position - d * 6.0
		if str(info.get("type", "")) in ["bullet", "fragment"]:            # se siente adentro del chaleco (o del casco), no como un tiro ajeno
			var f := clampf(float(info.get("final_damage", 20.0)) / 40.0, 0.3, 1.0)
			if int(info.get("freno", -1)) == 2:                     # lo frenó: el golpe adentro, el zumbido si fue el casco y el aire que falta
				Sfx.play_ui("me_dan_casco" if str(info.get("pieza", "")) in ["helmet", "cara"] else "me_dan", -1.0)
				if randf() < 0.5:
					Sfx.play_ui("breath_fast", -12.0)
			else:
				Sfx.play_ui("imp_cuerpo", lerpf(-8.0, -2.0, f))
			if info.has("rota"):
				Sfx.play_ui("placa_rota", -2.0)
		_rojo = maxf(_rojo, 0.8 if int(info.get("freno", -1)) == 2 else 1.0)
		if str(info.get("type", "")) != "fall":
			for m in _arcos:
				if (m[0] as Vector3).distance_to(de) < 3.0:
					m[0] = de
					m[1] = 0.0
					return
			_arcos.append([de, 0.0, clampf(float(info.get("final_damage", 20.0)) / 40.0, 0.4, 1.0)])
		if juego.camera and juego.camera.has_method("golpe"):
			juego.camera.golpe(d, clampf(float(info.get("final_damage", 20.0)) / 30.0, 1.1 if int(info.get("freno", -1)) == 2 else 0.5, 1.8))
		return
	if info.get("shooter") != yo or not (str(info.get("type", "")) in ["bullet", "fragment", "blast", "knife"]):
		return
	if not info.has("lethal"):                                       # ya estaba caído: sin marca
		return
	var cabeza: bool = str(info.get("zone", "")) in ["head", "neck"]
	var frenada := int(info.get("freno", -1)) == 2
	if frenada and not bool(info.lethal):                            # sólo se oye: chapa en el casco, placa en el chaleco, seco en la tela
		Sfx.play_ui(("casco_frena" if str(info.get("pieza", "")) in ["helmet", "cara"] else "placa_frena") if bool(info.get("dura", true)) else "imp_chaleco", -5.0)
		if info.has("rota"):
			Sfx.play_ui("placa_rota", -4.0)
		return
	var clase := 2 if bool(info.lethal) else (1 if cabeza else 0)
	_marcas.append([info.get("point", victima.global_position + Vector3.UP * 1.2), clase, 0.0])
	if _marcas.size() > 6:
		_marcas.pop_front()
	Sfx.play_ui("hitmarker", -9.0 if clase == 0 else -5.0, [1.0, 1.25, 0.8][clase])
	if info.has("rota"):
		Sfx.play_ui("placa_rota", -5.0)

func _draw() -> void:
	var cam: Camera3D = juego.camera
	if cam == null:
		return
	for m in _marcas:
		if cam.is_position_behind(m[0]):
			continue
		var c := cam.unproject_position(m[0])
		var t: float = m[2] / DURA[m[1]]
		var col: Color = [Color.WHITE, K.FUERTE, K.ROJO][m[1]]
		var a := 1.0 - t * t
		var r0: float = lerpf(5.0, 9.0, t) + m[1] * 1.5
		var r1: float = r0 + 8.0 + m[1] * 3.0
		for i in 4:
			var u := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
			draw_line(c + u * r0, c + u * r1, Color(0, 0, 0, a * 0.7), 4.5)
			draw_line(c + u * r0, c + u * r1, Color(col, a), 2.4)
	var yo = juego.player
	if yo != null and is_instance_valid(yo):
		var o := size * 0.5
		for m in _arcos:
			var d: Vector3 = m[0] - yo.global_position
			var ang: float = atan2(d.x, -d.z) - float(cam.yaw_actual()) - PI * 0.5
			var al := clampf(1.25 - m[1] * 1.2, 0.0, 1.0)
			var ancho := lerpf(0.20, 0.34, m[2])
			draw_arc(o, 150.0, ang - ancho, ang + ancho, 14, Color(0, 0, 0, al * 0.45), 9.0, true)
			draw_arc(o, 150.0, ang - ancho, ang + ancho, 14, Color(K.ROJO, al), 5.0, true)
			var p := o + Vector2.from_angle(ang) * 163.0
			var n := Vector2.from_angle(ang + PI * 0.5)
			draw_colored_polygon(PackedVector2Array([p + n * 8.0, p - n * 8.0, p + Vector2.from_angle(ang) * 12.0]), Color(K.ROJO, al))
	_pinto = _rojo > 0.0
	if _pinto:                                                     # sólo el borde: nada transparente sobre la pantalla entera
		for i in 9:
			draw_rect(Rect2(Vector2.ONE * (i * 7.0 + 3.5), size - Vector2.ONE * (i * 14.0 + 7.0)), Color(0.85, 0.05, 0.04, _rojo * 0.62 * (1.0 - i / 9.0)), false, 7.0)
	if _vida < 0.35 and _vida > 0.0:
		var f := (1.0 - _vida / 0.35) * (0.45 + 0.35 * clampf(_late * 2.0 - 0.6, 0.0, 1.0))
		for i in 4:
			draw_rect(Rect2(Vector2.ONE * (i * 5.0 + 2.5), size - Vector2.ONE * (i * 10.0 + 5.0)), Color(0.75, 0.06, 0.05, f * (1.0 - i * 0.24)), false, 5.0)
