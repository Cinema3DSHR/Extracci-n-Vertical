class_name SettingsMenu
extends PanelContainer
## AJUSTES y PAUSA (la misma pantalla en el menú y en la partida; si `juego` está puesto, el juego quedó en pausa y se puede SEGUIR o SALIR).
## Secciones: CONTROLES · CÁMARA · IMAGEN · SONIDO. Cada valor se cambia con − y + (sin deslizadores: en el teléfono se movían solos al desplazar).
## Las opciones de la partida viven en c90_options (user://c90.cfg) y las generales en Settings (user://settings.cfg).

signal closed
signal salir
signal medir

const K := preload("res://systems/ui/kit_ui.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const SECCIONES := [["CONTROLES", "hombro"], ["CÁMARA", "apuntar"], ["IMAGEN", "chispa"], ["SONIDO", "radar"]]

var juego = null                    ## c90_game en pausa, o null en el menú
var _lista: VBoxContainer
var _nav := {}
var _sec := "CONTROLES"

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Opt.load_opts()
	add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.985 if juego == null else 0.93), 0, Color(), 0, 40, 26))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 36)
	add_child(h)
	var nav := VBoxContainer.new()
	nav.custom_minimum_size = Vector2(270, 0)
	nav.add_theme_constant_override("separation", 8)
	h.add_child(nav)
	nav.add_child(K.texto("PAUSA" if juego else "AJUSTES", 46, K.TEXTO, 800))
	if juego:
		nav.add_child(K.texto(str(juego.map.d.get("nombre", "LABORATORIO LAB-02")), 18, K.SUAVE, 500))
		var b := K.boton("SEGUIR", "jugar", Vector2(270, 58), "fuerte", 23)
		b.pressed.connect(func(): closed.emit())
		nav.add_child(b)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	nav.add_child(sp)
	for s in SECCIONES:
		var b := K.boton(s[0], s[1], Vector2(270, 52), "plano", 21)
		b.pressed.connect(_abrir.bind(s[0]))
		nav.add_child(b)
		_nav[s[0]] = b
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav.add_child(fill)
	var fin := K.boton("SALIR DE LA PARTIDA" if juego else "VOLVER", "salir" if juego else "atras", Vector2(270, 52))
	fin.pressed.connect(func(): if juego: salir.emit() else: closed.emit())
	nav.add_child(fin)
	var sc := SafeScroll.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(sc)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 0)
	sc.add_child(_lista)
	_abrir(_sec)

func _abrir(s: String) -> void:
	_sec = s
	for n in _nav:
		var on: bool = n == s
		(_nav[n] as Button).add_theme_color_override("font_color", K.FUERTE if on else K.SUAVE)
		(_nav[n] as Button).add_theme_color_override("icon_normal_color", K.FUERTE if on else K.SUAVE)
	for c in _lista.get_children():
		_lista.remove_child(c)
		c.queue_free()
	match s:
		"CONTROLES":
			_accion("Mover y agrandar los botones de la pantalla", "EDITAR", "tamano", _editor)
			_si("Nombre debajo de cada botón", func(): return Opt.leyendas, func(v): Opt.leyendas = v; _redibujar())
			_paso("Tamaño de botones y joystick", 0.7, 1.6, 0.05, func(): return Settings.joystick_size, func(v): Settings.joystick_size = v, "%d %%", 100.0)
			_paso("Opacidad de los controles", 0.2, 1.0, 0.1, func(): return Settings.ctl_opacity, func(v): Settings.ctl_opacity = v, "%d %%", 100.0)
			_si("Zurdo (espejar los controles)", func(): return Settings.ctl_mirror, func(v): Settings.ctl_mirror = v)
			_paso("Sensibilidad para girar", 0.2, 2.5, 0.05, func(): return Settings.aim_sens_h, func(v): Settings.aim_sens_h = v)
			_paso("Sensibilidad para subir y bajar", 0.2, 2.5, 0.05, func(): return Settings.aim_sens_v, func(v): Settings.aim_sens_v = v)
			_paso("Sensibilidad al apuntar con la mira", 0.2, 2.5, 0.05, func(): return Opt.sens_mira, func(v): Opt.sens_mira = v)
			_paso("Sensibilidad mientras disparás", 0.2, 2.5, 0.05, func(): return Opt.sens_tiro, func(v): Opt.sens_tiro = v)
			_si("Invertir arriba y abajo", func(): return Opt.invertir_y, func(v): Opt.invertir_y = v)
			_si("El botón de disparo también levanta la mira", func(): return Opt.fire_mira, func(v): Opt.fire_mira = v)
			_si("Segundo botón de disparo (se mueve con EDITAR)", func(): return Opt.fire2, func(v): Opt.fire2 = v)
			_si("Vibración del teléfono", func(): return Settings.haptics, func(v): Settings.haptics = v)
			if juego:
				_si("Cambiar de hombro solo al inclinarse", func(): return juego.player.shoulder_auto, func(v): juego.player.shoulder_auto = v)
				_si("   y también al desplazarse de costado (3.ª persona)", func(): return Opt.lado_andar, func(v): Opt.lado_andar = v)
			_accion("Controles y cámara como vienen de fábrica", "RESTAURAR", "recargar", _restaurar)
		"CÁMARA":
			_lista_op("Vista", ["1.ª PERSONA", "3.ª PERSONA"], func(): return 0 if Opt.vista == 1 else 1, func(i): Opt.vista = 1 if i == 0 else 3)
			_paso("Campo visual en 1.ª persona", 50.0, 80.0, 2.0, func(): return Opt.fov_1p, func(v): Opt.fov_1p = v, "%d °")
			_lista_op("Marca para apuntar sin láser", ["PUNTO", "CÍRCULO", "CRUZ", "NADA"], func(): return Opt.marca, func(i): Opt.marca = i)
			_explica("El láser se compra en la tienda o se gana en la torre: hay uno para cada tipo de arma. Los de precisión y los revólveres no llevan. Con el láser puesto aparece el botón LÁSER para prenderlo y apagarlo; apagado, vuelve la marca.")
		"IMAGEN":
			var altos := [360, 480, 540, 720, 900, 0]
			_lista_op("Resolución", ["360", "480", "540", "720", "900", "NATIVA"], func(): return maxi(altos.find(Opt.alto_3d), 0), func(i):
				Opt.alto_3d = altos[i]
				_imagen())
			var det := [25, 50, 75, 100]
			_lista_op("Detalle de personajes y armas", ["25 %", "50 %", "75 %", "100 %"], func(): return maxi(det.find(Opt.detalle), 0), func(i):
				Opt.detalle = det[i]
				_imagen())
			_lista_op("Suavizado de bordes", ["NO", "2×", "4×"], func(): return Opt.bordes, func(i):
				Opt.bordes = i
				_imagen())
			_nota = _explica("")
			_imagen()
			_lista_op("Cuadros por segundo", ["30", "60"], func(): return 0 if Settings.fps_target <= 30 else 1, func(i): Settings.set_value("fps_target", 30 if i == 0 else 60))
			_lista_op("Sangre, chispas y polvo", ["BAJA", "MEDIA", "ALTA"], func(): return clampi(Settings.quality_preset, 0, 2), func(i): Settings.preset(i))
			_lista_op("Mostrar cuadros por segundo", ["NO", "ARRIBA", "IZQUIERDA", "DERECHA", "ABAJO"], func(): return Opt.fps_lugar + 1 if Settings.show_fps else 0, func(i):
				Settings.show_fps = i > 0
				if i > 0:
					Opt.fps_lugar = i - 1)
			_si("Todo el mapa en alta calidad (se aplica al volver a entrar)", func(): return Opt.mapa_todo_alta, func(v): Opt.mapa_todo_alta = v)
			_explica("Las paredes, pisos y muebles son imágenes comprimidas para la placa de video (GPU). Prendido: se carga el mapa entero nítido en la placa; al moverte no hay nada que cargar (LAB-02: unos 240 MB). Apagado: nítidas sólo las más cercanas y el resto se va cargando mientras avanzás; hasta que llega se ve borroso (unos 70 MB). No cambia los cuadros por segundo: apagalo sólo si el teléfono anda corto de memoria. NIGHTFALL hace siempre lo mismo que prendido, por piso: el tuyo entero, y después el de arriba y el de abajo.")
			if juego == null and load("res://systems/torre/torre_map.gd").instalado():
				_accion("Medir MERIDIANO en este teléfono (3 minutos, juega solo)", "MEDIR", "radar", func(): medir.emit())
		"SONIDO":
			_paso("General", 0.0, 1.0, 0.05, func(): return Settings.vol_master, func(v): Settings.set_value("vol_master", v), "%d %%", 100.0)
			_paso("Disparos y golpes", 0.0, 1.0, 0.05, func(): return Settings.vol_sfx, func(v): Settings.set_value("vol_sfx", v), "%d %%", 100.0)
			_paso("Ambiente", 0.0, 1.0, 0.05, func(): return Settings.vol_ambient, func(v): Settings.set_value("vol_ambient", v), "%d %%", 100.0)

# ---------------------------------------------------------------- filas

func _fila(t: String) -> HBoxContainer:
	var p := PanelContainer.new()
	var s := K.caja(Color(0, 0, 0, 0), 0, K.LINEA, 0, 6, 7)
	s.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(0, 46)
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var l := K.texto(t, 21, K.TEXTO, 500)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	h.add_child(l)
	_lista.add_child(p)
	return h

func _guardar() -> void:
	Opt.save()
	Settings.save_settings()
	Settings.changed.emit()
	if juego:
		juego.hud._layout()

func _paso(t: String, lo: float, hi: float, st: float, lee: Callable, pone: Callable, f := "%.2f", k := 1.0) -> void:
	var h := _fila(t)
	var v := K.texto("", 21, K.FUERTE, 700)
	v.custom_minimum_size = Vector2(92, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ver := func(): v.text = f % (roundf(float(lee.call()) * k * 100.0) / 100.0)
	for sg in [-1.0, 1.0]:
		var b := K.boton("−" if sg < 0.0 else "+", "", Vector2(58, 46), "", 26)
		b.pressed.connect(func():
			pone.call(clampf(snappedf(float(lee.call()) + sg * st, st), lo, hi))
			ver.call()
			_guardar())
		h.add_child(b)
		if sg < 0.0:
			h.add_child(v)
	ver.call()

func _si(t: String, lee: Callable, pone: Callable) -> void:
	var h := _fila(t)
	var b := Llave.new()
	b.on = bool(lee.call())
	b.custom_minimum_size = Vector2(64, 46)
	b.cambio.connect(func(v: bool):
		pone.call(v)
		_guardar())
	h.add_child(b)

func _lista_op(t: String, ops: Array, lee: Callable, pone: Callable) -> void:
	var h := _fila(t)
	var bs: Array = []
	var ver := func():
		for i in bs.size():
			var on: bool = i == int(lee.call())
			(bs[i] as Button).add_theme_stylebox_override("normal", K.caja(K.FUERTE if on else Color(K.PIZARRA, 0.9), 2, K.LINEA, 0 if on else 1))
			(bs[i] as Button).add_theme_color_override("font_color", K.NOCHE if on else K.TEXTO)
	for i in ops.size():
		var b := K.boton(ops[i], "", Vector2(92, 46))
		b.pressed.connect(func():
			pone.call(i)
			ver.call()
			_guardar())
		bs.append(b)
		h.add_child(b)
	ver.call()

## Renglón chico que explica la opción de arriba.
func _explica(t: String) -> Label:
	var l := K.texto(t, 17, K.SUAVE, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lista.add_child(l)
	return l

var _nota: Label
func _imagen() -> void:
	Opt.imagen()
	var a: Vector2i = Opt.tam_3d()
	var w := DisplayServer.window_get_size()
	_nota.text = "El juego se dibuja a %d × %d y tu pantalla es de %d × %d. Más baja = más rápido y más borroso. Los botones y textos no cambian." % [a.x, a.y, w.x, w.y]

func _accion(t: String, b_t: String, ic: String, cb: Callable) -> void:
	var b := K.boton(b_t, ic, Vector2(180, 46))
	b.pressed.connect(cb)
	_fila(t).add_child(b)

func _redibujar() -> void:
	if juego:
		for b in juego.hud.buttons.values():
			b.queue_redraw()

func _restaurar() -> void:
	Opt.reset()
	Settings.reset_camera_aim()
	Settings.laser = true
	Settings.haptics = true
	Settings.joystick_size = 1.0
	Settings.ctl_opacity = 0.9
	Settings.ctl_mirror = false
	_guardar()
	_abrir(_sec)

func _editor() -> void:
	var ce := ControlsEditor.new()
	get_parent().add_child(ce)
	ce.closed.connect(func():
		ce.queue_free()
		_abrir(_sec))

## Llave de encendido: riel fino y perilla.
class Llave extends Control:
	signal cambio(v: bool)
	const KU := preload("res://systems/ui/kit_ui.gd")
	var on := false
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not e.pressed and Rect2(Vector2.ZERO, size).has_point(e.position):
			on = not on
			Sfx.play_ui("ui_click", -12.0)
			cambio.emit(on)
			queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var r := Rect2(c - Vector2(28, 14), Vector2(56, 28))
		var s := KU.caja(KU.FUERTE if on else Color(KU.PIZARRA, 0.95), 14, KU.LINEA, 0 if on else 1)
		draw_style_box(s, r)
		draw_circle(c + Vector2(14 if on else -14, 0), 10.0, KU.NOCHE if on else KU.SUAVE)
