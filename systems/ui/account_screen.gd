class_name AccountScreen
extends Control
## CÓMO QUERÉS JUGAR (dueño 30/12/2026): REGISTRARSE (correo, contraseña y nick), JUGAR COMO INVITADO (sólo el nick; el correo se le pone después y se queda con todo) y, más abajo,
## SIN CONEXIÓN (lo de este teléfono, aparte). Sale la primera vez que se abre el juego y desde CUENTA. Con la sesión iniciada: tu nick, tu número, tus logros. Lo que hace cada cosa: systems/net/en_linea.gd.

signal closed

const K := preload("res://systems/ui/kit_ui.gd")

var primera := false            ## recién abre el juego y todavía no eligió: no hay adónde volver
var _mode := "elegir"           ## elegir | register | login | invitado | correo | recover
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
	sc.offset_right = 24 + 760                     # una columna: los campos no se estiran a todo el ancho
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
	var c := K.cabeza(title, _atras, false)
	c.get_child(0).visible = not (primera and _mode == "elegir")
	_box.add_child(c)

func _atras() -> void:
	if (Online.signed and _mode != "correo") or _mode == "elegir":
		closed.emit()
		return
	_mode = "elegir"
	_build()

func _build() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	if Online.signed and _mode == "correo":
		_build_login()
	elif Online.signed:
		if primera:
			closed.emit()
			return
		_build_account()
	elif _mode == "elegir" and Online.en_linea():
		_build_sin_red()
	elif _mode == "elegir":
		_build_elegir()
	else:
		_build_login()

## Las tres maneras de jugar.
func _build_elegir() -> void:
	_head("¿CÓMO QUERÉS JUGAR?")
	if not Online.available():
		_box.add_child(_lbl("El modo en línea no está configurado en esta versión.", 18, UiTheme.BAD))
	else:
		for q in [["REGISTRARSE", "Correo, contraseña y tu nick. Tu progreso te sigue a cualquier teléfono.", "usuario", true, "register"],
				["JUGAR COMO INVITADO", "Entrás ya, sólo con un nick. El correo se lo ponés cuando quieras y te quedás con todo.", "adelante", false, "invitado"]]:
			var o := Opcion.new(q)
			o.pressed.connect(func():
				_mode = q[4]
				_build())
			_box.add_child(o)
		var ya := K.boton("YA TENGO CUENTA: INICIAR SESIÓN", "", Vector2(0, 46), "plano", 18)
		ya.pressed.connect(func():
			_mode = "login"
			_build())
		_box.add_child(ya)
	var esp := Control.new()
	esp.custom_minimum_size.y = 8
	_box.add_child(esp)
	var nv := int(Progression.level_info(Profile.xp).level)
	var l := Opcion.new(["SIN CONEXIÓN", "Lo de este teléfono%s. No entra en el ranking ni pasa a una cuenta." % (": nivel %d, %s CR" % [nv, Armory._fmt(Profile.credits)] if Online.modo() != "local" and Profile.raids + Profile.xp > 0 else ""), "candado", false, "local"])
	l.custom_minimum_size.y = 78
	l.pressed.connect(func():
		Online.jugar_local()
		closed.emit())
	_box.add_child(l)
	_box.add_child(_lbl("Con cuenta o de invitado empezás de cero, igual que todos: ranking, compras y extracciones los controla el servidor.", 15, UiTheme.MUTED))

## Tiene cuenta pero no hay red (o se venció la sesión).
func _build_sin_red() -> void:
	_head("CUENTA")
	_box.add_child(_lbl("Tu sesión se venció." if Online.caida else "No hay conexión con el servidor.", 24))
	_box.add_child(_lbl("Volvé a iniciar sesión para seguir con tu cuenta." if Online.caida and not Online.invitado() else "Podés jugar las PARTIDAS RÁPIDAS: lo que ganes se sube cuando vuelva la conexión. La extracción con tu cuenta necesita internet para entrar.", 17, UiTheme.MUTED))
	_msg = _lbl("", 16, UiTheme.MUTED)
	var b := K.boton("INICIAR SESIÓN" if Online.caida else "PROBAR DE NUEVO", "", Vector2(0, 54), "fuerte", 21)
	b.pressed.connect(func():
		if Online.caida:
			_mode = "login"
			_build()
			return
		b.disabled = true
		_msg.text = "Conectando…"
		if not await Online.restore() and is_instance_valid(b):
			b.disabled = false
			_msg.text = "Sigue sin haber conexión.")
	_box.add_child(b)
	var l := K.boton("JUGAR SIN CONEXIÓN CON LO DE ESTE TELÉFONO", "", Vector2(0, 48), "", 17)
	l.pressed.connect(func(): _salir_de(func(): Online.sign_out()))
	_box.add_child(l)
	_box.add_child(_msg)

## Salir de la cuenta. El invitado sin correo no tiene cómo volver: se le avisa antes.
func _salir_de(hace: Callable) -> void:
	if not Online.invitado():
		hace.call()
		return
	var d := ConfirmationDialog.new()
	d.title = "Sos invitado"
	d.dialog_text = "Si salís sin ponerle un correo a tu cuenta, no la vas a poder recuperar: perdés el progreso y el puesto en el ranking."
	d.ok_button_text = "SALIR IGUAL"
	d.cancel_button_text = "QUEDARME"
	d.confirmed.connect(func():
		hace.call()
		d.queue_free())
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered(Vector2i(560, 220))

## Una opción grande: icono, título y para qué sirve.
class Opcion extends Button:
	var q: Array
	func _init(o: Array) -> void:
		q = o
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(0, 104)
		for n in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(n, StyleBoxEmpty.new())
		pressed.connect(func(): Sfx.play_ui("ui_click", -10.0))
		for s in [mouse_entered, mouse_exited, button_down, button_up]:
			s.connect(queue_redraw)
	func _draw() -> void:
		var f: bool = q[3]
		var c: Color = K.FUERTE if f else K.TEXTO
		var t := is_pressed() or is_hovered()
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.NOCHE, 0.90).lerp(K.FUERTE, 0.12 if t else 0.0), Color(c, 0.9 if f or t else 0.35), 2.0 if f else 1.2, 12)
		K.pinta_icono(self, q[2], Vector2(46, size.y * 0.5), 40, c)
		K.pinta(self, q[0], Vector2(92, size.y * 0.5 - 6), 30 if size.y > 90 else 25, c, 0, 800, false)
		var m := 17
		while K.letra(500).get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, m).x > size.x - 108 and m > 11:
			m -= 1
		K.pinta(self, q[1], Vector2(93, size.y * 0.5 + 21), m, Color(K.TEXTO, 0.85), 0, 500, false)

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
const TIT := {"login": "INICIAR SESIÓN", "register": "REGISTRARSE", "invitado": "JUGAR COMO INVITADO", "correo": "PONERLE CORREO A TU CUENTA", "recover": "RECUPERAR CONTRASEÑA"}
const DALE := {"login": "ENTRAR", "register": "CREAR MI CUENTA", "invitado": "JUGAR", "correo": "GUARDAR"}
func _build_login() -> void:
	_head(TIT[_mode])
	if _mode == "recover":
		_build_recover()
		return
	if _mode in ["register", "invitado"]:
		_name = _field("Tu nick (3 a 20 letras; es el que ven los demás)", false, "")
		_name.max_length = 20
	if _mode != "invitado":
		_mail = _field("Correo electrónico", false, "tu@correo.com")
		_mail.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
		_pass = _field("Contraseña%s" % ("" if _mode == "login" else " (mínimo 8 caracteres)"), true)
		var ver := K.boton("VER LA CONTRASEÑA", "", Vector2(0, 34), "plano", 14)
		ver.pressed.connect(func(): _pass.secret = not _pass.secret)
		_box.add_child(ver)
	_msg = _lbl("", 16, UiTheme.BAD)
	var go := K.boton(DALE[_mode], "", Vector2(0, 58), "fuerte", 23)
	go.name = "Dale"
	go.pressed.connect(func(): _submit(go))
	_box.add_child(go)
	_box.add_child(_msg)
	if _mode == "login" and bool(Online.cfg.get("correos", false)):       # los correos de Supabase sólo le llegan al dueño hasta que se cargue un servidor de correo propio (docs/SERVIDOR.md)
		var fb := K.boton("¿OLVIDASTE TU CONTRASEÑA?", "", Vector2(0, 44), "plano", 16)
		fb.pressed.connect(func():
			_mode = "recover"
			_build())
		_box.add_child(fb)
	if _mode in ["register", "correo"]:
		_box.add_child(_lbl("Anotá la contraseña: por ahora no hay forma de recuperarla por correo.", 15, UiTheme.MUTED))

## Recuperar la contraseña en dos pasos: 1) pedir el código al correo; 2) escribir el código y la contraseña nueva.
var _code: LineEdit

func _build_recover() -> void:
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
	if _mode != "invitado" and (_mail.text.strip_edges() == "" or _pass.text == ""):
		_msg.text = "Completá el correo y la contraseña."
		return
	if _mode in ["register", "invitado"] and _name.text.strip_edges().length() < 3:
		_msg.text = "El nick tiene que tener entre 3 y 20 letras."
		return
	btn.disabled = true
	_msg.text = "Conectando…"
	_msg.add_theme_color_override("font_color", UiTheme.MUTED)
	var err := ""
	match _mode:
		"register": err = await Online.sign_up(_mail.text, _pass.text, _name.text)
		"invitado": err = await Online.invitado_nuevo(_name.text)
		"correo":
			err = await Online.poner_correo(_mail.text, _pass.text)
			if err == "" and is_inside_tree():
				_mode = "elegir"
				_build()
		_: err = await Online.sign_in(_mail.text, _pass.text)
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
	card.add_theme_stylebox_override("panel", K.caja_viva(Color(K.NOCHE, 0.92), K.LINEA, 12))
	_box.add_child(card)
	var v := VBoxContainer.new()
	card.add_child(v)
	v.add_child(_lbl(Online.player_name, 30))
	v.add_child(_lbl("ID de jugador: %d" % Online.player_no, 20, UiTheme.ACCENT))
	v.add_child(_lbl("Invitado: tu progreso está sólo en este teléfono hasta que le pongas un correo." if Online.invitado() else Online.email, 15, UiTheme.MUTED))
	if Online.invitado():
		var pc := K.boton("PONERLE CORREO Y CONTRASEÑA", "usuario", Vector2(0, 52), "fuerte", 19)
		pc.pressed.connect(func():
			_mode = "correo"
			_build())
		_box.add_child(pc)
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
	out.pressed.connect(func(): _salir_de(func(): Online.sign_out()))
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
