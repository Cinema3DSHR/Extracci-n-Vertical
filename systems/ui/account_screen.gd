class_name AccountScreen
extends Control
## CUENTA: iniciar sesión o crear una cuenta con correo y contraseña; con la sesión iniciada muestra tu nombre, tu ID de jugador, tus logros
## y permite cambiar el nombre o cerrar la sesión. Tu progreso (créditos, depósito, equipo) queda guardado en la cuenta.

signal closed

var _mode := "login"            ## login | register
var _mail: LineEdit
var _pass: LineEdit
var _name: LineEdit
var _msg: Label
var _box: VBoxContainer

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var sc := SafeScroll.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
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
	var top := HBoxContainer.new()
	_box.add_child(top)
	var t := _lbl(title, 36)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var back := Button.new()
	back.text = "VOLVER"
	back.custom_minimum_size = Vector2(140, 0)
	back.pressed.connect(func(): closed.emit())
	top.add_child(back)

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

func _build_login() -> void:
	_head("CUENTA")
	if not Online.available():
		_box.add_child(_lbl("El modo en línea no está configurado en esta versión.", 18, Color(0.75, 0.15, 0.1)))
		return
	var tabs := HBoxContainer.new()
	_box.add_child(tabs)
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
	_msg = _lbl("", 16, Color(0.75, 0.15, 0.1))
	_box.add_child(_msg)
	var go := Button.new()
	go.text = "ENTRAR" if _mode == "login" else "CREAR MI CUENTA"
	go.custom_minimum_size = Vector2(0, 54)
	go.add_theme_font_size_override("font_size", 22)
	go.pressed.connect(func(): _submit(go))
	_box.add_child(go)
	_box.add_child(_lbl("Al crear la cuenta recibís un ID de jugador. Tus logros y tu progreso se guardan en ella y los recuperás en cualquier dispositivo.", 14, UiTheme.MUTED))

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
		_msg.add_theme_color_override("font_color", Color(0.75, 0.15, 0.1))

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
		p.add_theme_stylebox_override("panel", UiTheme.box(Color(0.9, 0.96, 0.9) if on else Color(0.95, 0.95, 0.96), 8, UiTheme.TEXT if on else UiTheme.MUTED, 1))
		var h := HBoxContainer.new()
		p.add_child(h)
		h.add_child(_lbl("✔" if on else "○", 22, Color(0.1, 0.5, 0.2) if on else UiTheme.MUTED))
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tv)
		tv.add_child(_lbl(str(defs[k].name), 18))
		tv.add_child(_lbl(str(defs[k].desc), 13, UiTheme.MUTED))
		_box.add_child(p)
	_msg.text = "%d de %d logros desbloqueados" % [n, defs.size()]
