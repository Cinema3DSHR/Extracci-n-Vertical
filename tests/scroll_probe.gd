extends Node
## Prueba de las listas desplazables con eventos de mouse reales (los mismos que genera el dedo emulado). Necesita pantalla:
##   xvfb-run -a godot --path . --rendering-driver opengl3 tests/scroll_probe.tscn
## (no corre con --headless, que no entrega eventos de mouse a la interfaz). Termina con «OK» o «FALLA …».
var presses := 0

func _mouse(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = pos
	e.global_position = pos
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)

func _move(pos: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)

func _setup() -> ScrollContainer:
	for c in get_children():
		c.free()
	presses = 0
	var sc := SafeScroll.new()
	sc.position = Vector2(100, 100)
	sc.size = Vector2(300, 200)
	add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	for i in 30:
		var b := Button.new()
		b.text = "Botón %d" % i
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(func(): presses += 1)
		v.add_child(b)
	await get_tree().process_frame
	await get_tree().process_frame
	return sc

func _swipe(hold: float, dx := 0.0) -> void:
	var p := Vector2(200, 250)
	_mouse(p, true)
	await get_tree().process_frame
	if hold > 0.0:
		await get_tree().create_timer(hold).timeout
	for i in 10:
		p += Vector2(dx, -15)
		_move(p, Vector2(dx, -15))
		await get_tree().process_frame
	_mouse(p, false)
	await get_tree().process_frame
	await get_tree().process_frame

func _ready() -> void:
	var err := ""
	var sc := await _setup()
	await _swipe(0.0)
	if sc.scroll_vertical < 100 or presses != 0:
		err += "deslizar rápido: scroll %d, apretados %d. " % [sc.scroll_vertical, presses]
	sc = await _setup()
	_mouse(Vector2(200, 120), true)
	await get_tree().process_frame
	_mouse(Vector2(200, 120), false)
	await get_tree().process_frame
	if presses != 1 or sc.scroll_vertical != 0:
		err += "toque corto: apretados %d, scroll %d. " % [presses, sc.scroll_vertical]
	sc = await _setup()
	await _swipe(0.4)
	if sc.scroll_vertical != 0:
		err += "mantener y mover no debe desplazar (scroll %d). " % sc.scroll_vertical
	sc = await _setup()
	await _swipe(0.0, 20.0)
	if sc.scroll_vertical != 0 or presses != 0:
		err += "gesto lateral no debe desplazar ni apretar (scroll %d, apretados %d). " % [sc.scroll_vertical, presses]
	print("OK" if err == "" else "FALLA " + err)
	get_tree().quit(0 if err == "" else 1)
