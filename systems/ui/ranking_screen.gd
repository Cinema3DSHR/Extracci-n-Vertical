class_name RankingScreen
extends Control
## RANKING en línea: tu puesto y los mejores de la temporada. Funciona sólo con red; sin ella dice que no hay conexión.

signal closed

var _list: VBoxContainer
var _me: Label
var _status: Label
var _name_edit: LineEdit

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	const K := preload("res://systems/ui/kit_ui.gd")
	K.fondo(self, "petrolera_torre", 0.26)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	root.add_child(K.cabeza("RANKING", func(): closed.emit(), false))
	_me = Label.new()
	_me.add_theme_font_size_override("font_size", 20)
	root.add_child(_me)
	var nr := HBoxContainer.new()
	root.add_child(nr)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Tu nombre (3 a 20 letras)"
	_name_edit.max_length = 20
	_name_edit.custom_minimum_size = Vector2(300, 40)
	nr.add_child(_name_edit)
	var rb := Button.new()
	rb.text = "CAMBIAR NOMBRE"
	rb.pressed.connect(_rename)
	nr.add_child(rb)
	_status = Label.new()
	_status.add_theme_color_override("font_color", UiTheme.MUTED)
	nr.add_child(_status)
	var sc := SafeScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	sc.add_child(_list)
	_load()

func _row(cols: Array, bold := false, hl := false) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.ACCENT_DIM if hl else UiTheme.PANEL, 3, UiTheme.LINE, 1))
	var h := HBoxContainer.new()
	p.add_child(h)
	var widths := [70, 0, 110, 110, 110, 110]
	for i in cols.size():
		var l := Label.new()
		l.text = str(cols[i])
		l.add_theme_font_size_override("font_size", 18 if not bold else 15)
		if int(widths[i]) == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.custom_minimum_size = Vector2(int(widths[i]), 0)
		h.add_child(l)
	return p

func _load() -> void:
	_me.text = "Conectando…"
	if not Online.available() or not (Online.signed or await Online.restore()):
		_me.text = "Iniciá sesión en CUENTA para ver el ranking."
		return
	_name_edit.text = Online.player_name
	var mine: Dictionary = await Online.my_rank()
	_me.text = ("%s · puesto %d · %d puntos · %d extracciones · %d bajas" % [Online.player_name, int(mine.rank), int(mine.points), int(mine.extractions), int(mine.kills)]) if not mine.is_empty() else "%s · todavía sin partidas en el ranking" % Online.player_name
	var top: Array = await Online.top_players(50)
	for c in _list.get_children():
		c.queue_free()
	_list.add_child(_row(["#", "JUGADOR", "PUNTOS", "EXTRAC.", "BAJAS", "PARTIDAS"], true))
	for r in top:
		_list.add_child(_row([int(r.rank), str(r.name), int(r.points), int(r.extractions), int(r.kills), int(r.matches)], false, str(r.name) == Online.player_name))
	if top.is_empty():
		_list.add_child(_row(["", "Todavía no hay partidas: jugá una con el modo en línea encendido."]))

func _rename() -> void:
	_status.text = "…"
	var err: String = await Online.rename_player(_name_edit.text)
	_status.text = "Listo" if err == "" else err
	if err == "":
		_load()
