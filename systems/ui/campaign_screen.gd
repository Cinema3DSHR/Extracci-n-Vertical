class_name CampaignScreen
extends Control
## HISTORIA: lugar reservado para la campaña (el contenido lo define el dueño). Capítulos 1–3 gratis; del 4 en adelante con el
## «Desbloqueo de campaña» (un solo pago, ver docs/ECONOMIA_Y_PROGRESION.md). El capítulo 1 se juega (NORMAL o VETERANO,
## ver CampaignGame y docs/CAMPANA_CAP1.md); el resto dice «próximamente».

signal closed
signal play(chapter: int, difficulty: String)

const PLAYABLE := [1]

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	root.add_theme_constant_override("separation", 12)
	add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	var t := Label.new()
	t.text = "HISTORIA"
	t.add_theme_font_size_override("font_size", 42)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var back := Button.new()
	back.text = "VOLVER"
	back.custom_minimum_size = Vector2(140, 48)
	back.pressed.connect(func(): closed.emit())
	head.add_child(back)
	var s := Label.new()
	s.text = "Los 3 primeros capítulos son gratis. El resto se abre con un único Desbloqueo de campaña (sin ventajas para el modo extracción)."
	s.add_theme_font_size_override("font_size", 17)
	s.add_theme_color_override("font_color", UiTheme.MUTED)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(s)
	var sc := SafeScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(sc)
	var g := GridContainer.new()
	g.columns = 4
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	sc.add_child(g)
	for c in Progression.chapters():
		g.add_child(_chapter(c))

func _chapter(c: Dictionary) -> Control:
	var open := Progression.chapter_open(c)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(280, 200)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE if open else Color(0.88, 0.89, 0.91), 12, UiTheme.TEXT, 2))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var n := Label.new()
	n.text = "CAPÍTULO %d" % int(c.n)
	n.add_theme_font_size_override("font_size", 16)
	n.add_theme_color_override("font_color", Color(0.1, 0.45, 0.2) if bool(c.free) else Color(0.85, 0.62, 0.12))
	v.add_child(n)
	var t := Label.new()
	t.text = str(c.name)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_font_size_override("font_size", 24)
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(t)
	var tag := Label.new()
	tag.text = "GRATIS" if bool(c.free) else ("INCLUIDO" if open else "🔒 DESBLOQUEO DE CAMPAÑA")
	tag.add_theme_font_size_override("font_size", 15)
	tag.add_theme_color_override("font_color", UiTheme.MUTED)
	v.add_child(tag)
	if int(c.n) in PLAYABLE and open:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		for d in [["NORMAL", "normal"], ["VETERANO", "veterano"]]:
			var pb := Button.new()
			pb.text = d[0]
			pb.custom_minimum_size = Vector2(0, 44)
			pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var chapter := int(c.n)
			var dif: String = d[1]
			pb.pressed.connect(func(): play.emit(chapter, dif))
			row.add_child(pb)
		return p
	var b := Button.new()
	b.text = "PRÓXIMAMENTE"
	b.disabled = true
	b.custom_minimum_size = Vector2(0, 44)
	v.add_child(b)
	return p
