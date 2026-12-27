class_name AccountScreen
extends Control
## CUENTA: iniciar sesión o crear una cuenta con correo y contraseña; con la sesión iniciada muestra tu nombre, tu ID de jugador, tus logros
## y permite cambiar el nombre o cerrar la sesión. Tu progreso (créditos, depósito, equipo) queda guardado en la cuenta.

signal closed

const K := preload("res://systems/ui/kit_ui.gd")

var _mode := "login"            ## login | register | recover
var _mail: LineEdit
var _pass: LineEdit
var _name: LineEdit
var _msg: Label
var _box: VBoxContainer

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	K.fondo(self, "mer_piso_portada", 0.26)
	var sc := SafeScroll.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	sc.anchor_right = 0.0
	sc.offset_right = 24 + 720                     # una columna: los campos no se estiran a todo el ancho
	add_child(sc)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 10)
	sc.add_child(_box)
	Online.signed_in.connect(_build)
	Online.signed_out.connect(_build)
	_build()

func _lbl(t: String, size := 18, col := UiTheme.TEXT) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _head(title: String) -> void:
	_box.add_child(K.cabeza(title, func(): closed.emit(), false))

func _build() -> void:
	for c in _box.get_children():
		c.queue_free()
	if Online.signed:
		_build_account()
	else:
		_build_login()

func _field(label: String, secret := false, placeholder := "") -> LineEdit:
	_box.add_child(_lbl(label, 15, UiTheme.MUTED))
	var e := LineEdit.new()
	e.secret = secret
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(0, 46)
	e.add_theme_font_size_override("font_size", 20)
	_box.add_child(e)
	return e

const DATOS := preload("res://systems/modes/datos.gd")
func _build_login() -> void:
	_head("CUENTA")
	if not Online.available():
		_box.add_child(_lbl("El modo en línea no está configurado en esta versión.", 18, UiTheme.BAD))
		return
	var tabs := HBoxContainer.new()
	_box.add_child(tabs)
	if _mode == "recover":
		_build_recover()
		return
	for m in [["login", "INICIAR SESIÓN"], ["register", "CREAR CUENTA"]]:
		var b := Button.new()
		b.text = m[1]
		b.toggle_mode = true
		b.button_pressed = _mode == m[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = m[0]
		b.pressed.connect(func():
			_mode = key
			_build())
		tabs.add_child(b)
	_mail = _field("Correo electrónico", false, "tu@correo.com")
	_pass = _field("Contraseña (mínimo 8 caracteres)", true)
	if _mode == "register":
		_name = _field("Nombre de jugador (3 a 20 letras; es el que ven los demás)", false, "Operador")
		_name.max_length = 20
	_msg = _lbl("", 16, UiTheme.BAD)
	_box.add_child(_msg)
	var go := Button.new()
	go.text = "ENTRAR" if _mode == "login" else "CREAR MI CUENTA"
	go.custom_minimum_size = Vector2(0, 54)
	go.add_theme_font_size_override("font_size", 22)
	go.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT, 2))
	go.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.ACCENT.lightened(0.12), 2))
	go.add_theme_color_override("font_color", UiTheme.BG)
	go.add_theme_color_override("font_hover_color", UiTheme.BG)
	go.pressed.connect(func(): _submit(go))
	_box.add_child(go)
	if _mode == "login":
		var fb := Button.new()
		fb.text = "¿Olvidaste tu contraseña?"
		fb.flat = true
		fb.pressed.connect(func():
			_mode = "recover"
			_build())
		_box.add_child(fb)
	_box.add_child(_lbl("Al crear la cuenta recibís un ID de jugador. Tus logros y tu progreso se guardan en ella y los recuperás en cualquier dispositivo.", 14, UiTheme.MUTED))

## Recuperar la contraseña en dos pasos: 1) pedir el código al correo; 2) escribir el código y la contraseña nueva.
var _code: LineEdit

func _build_recover() -> void:
	_box.add_child(_lbl("Recuperar contraseña", 26))
	_mail = _field("Correo electrónico de tu cuenta", false, "tu@correo.com")
	var ask := Button.new()
	ask.text = "ENVIAR CÓDIGO AL CORREO"
	ask.custom_minimum_size = Vector2(0, 48)
	_box.add_child(ask)
	_code = _field("Código que llegó al correo", false, "123456")
	_pass = _field("Contraseña nueva (mínimo 8 caracteres)", true)
	_msg = _lbl("", 16, UiTheme.MUTED)
	_box.add_child(_msg)
	var go := Button.new()
	go.text = "CAMBIAR LA CONTRASEÑA Y ENTRAR"
	go.custom_minimum_size = Vector2(0, 54)
	_box.add_child(go)
	var back := Button.new()
	back.text = "Volver a iniciar sesión"
	back.flat = true
	back.pressed.connect(func():
		_mode = "login"
		_build())
	_box.add_child(back)
	_box.add_child(_lbl("Si el correo trae un enlace en vez de un código, abrilo en el navegador para elegir la contraseña nueva y después iniciá sesión acá.", 14, UiTheme.MUTED))
	ask.pressed.connect(func():
		if _mail.text.strip_edges() == "":
			_msg.text = "Escribí tu correo."
			return
		ask.disabled = true
		_msg.text = "Enviando…"
		var e: String = await Online.request_recovery(_mail.text)
		if is_instance_valid(ask):
			ask.disabled = false
			_msg.text = e if e != "" else "Si ese correo tiene una cuenta, te mandamos un mensaje. Revisá también el spam."
			_msg.add_theme_color_override("font_color", UiTheme.BAD if e != "" else UiTheme.MUTED))
	go.pressed.connect(func():
		go.disabled = true
		_msg.text = "Comprobando…"
		var e: String = await Online.reset_password(_mail.text, _code.text, _pass.text)
		if e != "" and is_instance_valid(go):
			go.disabled = false
			_msg.text = e
			_msg.add_theme_color_override("font_color", UiTheme.BAD))

func _submit(btn: Button) -> void:
	if _mail.text.strip_edges() == "" or _pass.text == "":
		_msg.text = "Completá el correo y la contraseña."
		return
	btn.disabled = true
	_msg.text = "Conectando…"
	_msg.add_theme_color_override("font_color", UiTheme.MUTED)
	var err: String
	if _mode == "register":
		err = await Online.sign_up(_mail.text, _pass.text, _name.text)
	else:
		err = await Online.sign_in(_mail.text, _pass.text)
	if err != "" and is_instance_valid(btn):
		btn.disabled = false
		_msg.text = err
		_msg.add_theme_color_override("font_color", UiTheme.BAD)

## Borrar la cuenta pide escribir BORRAR para confirmar (no se puede deshacer).
func _ask_delete() -> void:
	var d := ConfirmationDialog.new()
	d.title = "Borrar mi cuenta"
	d.dialog_text = "Se borran tu cuenta, tu ID, tus logros, tu ranking y tu progreso guardado en el servidor. No se puede deshacer.\n\nEscribí BORRAR para confirmar:"
	d.ok_button_text = "BORRAR PARA SIEMPRE"
	d.cancel_button_text = "Cancelar"
	var le := LineEdit.new()
	d.add_child(le)
	d.get_ok_button().disabled = true
	le.text_changed.connect(func(t: String): d.get_ok_button().disabled = t.strip_edges().to_upper() != "BORRAR")
	d.confirmed.connect(func():
		var e: String = await Online.delete_account()
		if e != "" and _msg and is_instance_valid(_msg):
			_msg.text = e
		d.queue_free())
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered(Vector2i(560, 240))

func _build_account() -> void:
	_head("MI CUENTA")
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE, 10, UiTheme.TEXT, 1))
	_box.add_child(card)
	var v := VBoxContainer.new()
	card.add_child(v)
	v.add_child(_lbl(Online.player_name, 30))
	v.add_child(_lbl("ID de jugador: %d" % Online.player_no, 20, UiTheme.ACCENT))
	v.add_child(_lbl(Online.email, 15, UiTheme.MUTED))
	var nr := HBoxContainer.new()
	_box.add_child(nr)
	_name = LineEdit.new()
	_name.text = Online.player_name
	_name.max_length = 20
	_name.custom_minimum_size = Vector2(300, 44)
	nr.add_child(_name)
	var rb := Button.new()
	rb.text = "CAMBIAR NOMBRE"
	rb.pressed.connect(func():
		var e: String = await Online.rename_player(_name.text)
		_msg.text = e if e != "" else "Nombre actualizado."
		if e == "":
			_build())
	nr.add_child(rb)
	var out := Button.new()
	out.text = "CERRAR SESIÓN"
	out.pressed.connect(func(): Online.sign_out())
	nr.add_child(out)
	_msg = _lbl("", 15, UiTheme.MUTED)
	_box.add_child(_msg)
	var del := Button.new()
	del.text = "BORRAR MI CUENTA"
	del.add_theme_color_override("font_color", UiTheme.BAD)
	del.pressed.connect(_ask_delete)
	_box.add_child(del)
	for q in ["ext", "rap"]:                                  # el promedio de cada modo (el detalle, en TU OPERADOR › TUS DATOS)
		var d := DATOS.de(q)
		_box.add_child(_lbl("%s   ·   promedio %s   ·   %d bajas, %d muertes, %d partidas" % [DATOS.NOMBRE[q], DATOS.kdr_texto(q), int(d.b), int(d.m), int(d.p)], 18))
	_box.add_child(_lbl("LOGROS", 24))
	var unlocked := {}
	for a in await Online.my_achievements():
		unlocked[str(a.key)] = true
	if not is_inside_tree():
		return
	var defs := Achievements.defs()
	var n := 0
	for k in defs:
		var on: bool = unlocked.has(k)
		n += 1 if on else 0
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.ACCENT_DIM if on else UiTheme.PANEL_HI, 8, UiTheme.TEXT if on else UiTheme.MUTED, 1))
		var h := HBoxContainer.new()
		p.add_child(h)
		h.add_child(_lbl("✔" if on else "○", 22, UiTheme.ACCENT if on else UiTheme.MUTED))
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tv)
		tv.add_child(_lbl(str(defs[k].name), 18))
		tv.add_child(_lbl(str(defs[k].desc), 13, UiTheme.MUTED))
		_box.add_child(p)
	_msg.text = "%d de %d logros desbloqueados" % [n, defs.size()]
