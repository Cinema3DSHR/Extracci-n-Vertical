class_name SafeScroll
extends ScrollContainer
## Lista que se desplaza con el dedo SIN apretar los botones que hay dentro: un gesto rápido y vertical (tocar y arrastrar) mueve la lista y
## se traga el toque (ningún botón se activa al soltar); un toque corto sin moverse sí aprieta el botón; mantener apretado más de 0,25 s antes
## de mover deja pasar el gesto (arrastrar un objeto de una celda). También funciona con el mouse y con la rueda.
## Ver tests/run_tests.gd → g_scroll.

const DEADZONE := 12.0
const HOLD_TO_DRAG := 0.25

var de_costado := false                ## la lista va de izquierda a derecha (las piezas de la ARMERÍA)
var _tracking := false
var _scrolling := false
var _decided := false
var _start := Vector2.ZERO
var _last := Vector2.ZERO
var _t0 := 0.0

func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if de_costado else ScrollContainer.SCROLL_MODE_DISABLED
	if de_costado:
		vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		get_h_scroll_bar().custom_minimum_size.y = 5.0
	scroll_deadzone = 100000                       # el desplazamiento táctil nativo se apaga: lo hace este control (si no, se movería doble)
	get_v_scroll_bar().custom_minimum_size.x = 5.0

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			_tracking = get_global_rect().has_point(mb.global_position) and _can_scroll()
			_scrolling = false
			_decided = false
			_start = mb.global_position
			_last = mb.global_position
			_t0 = Time.get_ticks_msec() / 1000.0
		else:
			if _scrolling:
				get_viewport().set_input_as_handled()          # soltar después de desplazar no es un toque: ningún botón se activa
				var f := get_viewport().gui_get_focus_owner()
				if f:
					f.release_focus()                          # (y el botón que estaba apretado vuelve a su aspecto normal)
			_tracking = false
			_scrolling = false
	elif ev is InputEventMouseMotion and _tracking:
		var mm := ev as InputEventMouseMotion
		if not (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_tracking = false
			return
		if not _decided:
			var d := mm.global_position - _start
			if d.length() < DEADZONE:
				return
			_decided = true
			var held := Time.get_ticks_msec() / 1000.0 - _t0
			if held <= HOLD_TO_DRAG and (absf(d.x) > absf(d.y) * 1.2 if de_costado else absf(d.y) > absf(d.x) * 1.2):
				_scrolling = true
				var f := get_viewport().gui_get_focus_owner()
				if f:
					f.release_focus()
			else:
				_tracking = false                              # gesto de arrastrar un objeto (o lateral): no se desplaza
				return
		if _scrolling:
			if de_costado:
				scroll_horizontal = int(scroll_horizontal - (mm.global_position.x - _last.x))
			else:
				scroll_vertical = int(scroll_vertical - (mm.global_position.y - _last.y))
			_last = mm.global_position
			get_viewport().set_input_as_handled()

func _can_scroll() -> bool:
	var bar: ScrollBar = get_h_scroll_bar() if de_costado else get_v_scroll_bar()
	return bar.max_value > bar.page + 1.0
