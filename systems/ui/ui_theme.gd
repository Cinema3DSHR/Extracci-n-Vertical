class_name UiTheme
extends RefCounted
## Estilo común de los menús (0.94): noche, líneas finas y un solo color fuerte (ámbar), con la letra Barlow Condensed. Los colores y las cajas
## nuevas están en kit_ui.gd; esto los aplica a los controles comunes (botones, listas, casillas) de Armería, Depósito, Tienda, Ranking y Cuenta.

const K := preload("res://systems/ui/kit_ui.gd")
const BG := Color(0.035, 0.047, 0.062)
const PANEL := Color(0.075, 0.095, 0.12, 0.96)
const PANEL_HI := Color(0.10, 0.125, 0.155, 1.0)
const ACCENT := Color(1.0, 0.66, 0.2)
const ACCENT_DIM := Color(0.24, 0.20, 0.13)
const TEXT := Color(0.93, 0.95, 0.97)
const MUTED := Color(0.62, 0.68, 0.75)
const LINE := Color(0.62, 0.72, 0.82, 0.28)
const OK := Color(0.45, 0.9, 0.55)
const BAD := Color(1.0, 0.42, 0.32)

static func box(c: Color, radius := 3, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(radius if radius < 3 else 7)
	sb.corner_detail = 1                                   # esquina cortada: el estilo de todos los menús (systems/ui/kit_ui.gd)
	sb.border_color = border
	sb.set_border_width_all(mini(bw, 1) if border != ACCENT else bw)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb

## Barra de desplazamiento fina (5 px): en el teléfono la lista se arrastra con el dedo, la barra sólo dice dónde estás.
static func _barra(c: Color) -> StyleBoxFlat:
	var sb := box(c, 2)
	sb.set_content_margin_all(2.5)
	return sb

static func make() -> Theme:
	var t := Theme.new()
	t.default_font = K.letra(600)
	t.set_font_size("font_size", "Label", 20)
	t.set_color("font_color", "Label", TEXT)
	for cls in ["Button", "OptionButton"]:
		t.set_stylebox("normal", cls, box(PANEL_HI, 3, LINE, 1))
		t.set_stylebox("hover", cls, box(Color(0.13, 0.16, 0.2), 3, Color(ACCENT, 0.55), 1))
		t.set_stylebox("pressed", cls, box(ACCENT, 3))
		t.set_stylebox("disabled", cls, box(Color(PANEL_HI, 0.4), 3, Color(LINE, 0.12), 1))
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, TEXT)
		t.set_color("font_focus_color", cls, TEXT)
		t.set_color("font_pressed_color", cls, BG)
		t.set_color("font_hover_pressed_color", cls, BG)
		t.set_color("font_disabled_color", cls, Color(MUTED, 0.5))
		t.set_font_size("font_size", cls, 20)
	t.set_stylebox("panel", "PopupMenu", box(PANEL_HI, 3, LINE, 1))
	t.set_stylebox("hover", "PopupMenu", box(ACCENT_DIM, 3))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", ACCENT)
	t.set_font_size("font_size", "PopupMenu", 21)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 3, LINE, 1))
	t.set_stylebox("normal", "LineEdit", box(Color(0.02, 0.028, 0.038), 3, LINE, 1))
	t.set_stylebox("focus", "LineEdit", box(Color(0.02, 0.028, 0.038), 3, ACCENT, 1))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.6))
	t.set_stylebox("normal", "TextEdit", box(Color(0.02, 0.028, 0.038), 3, LINE, 1))
	t.set_color("font_color", "TextEdit", TEXT)
	var track := box(Color(0.2, 0.23, 0.28), 2)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, 2))
	var knob := GradientTexture2D.new()
	knob.width = 30
	knob.height = 30
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.8, 0.9, 1.0])
	g.colors = PackedColorArray([ACCENT, ACCENT, Color(ACCENT, 0.0), Color(ACCENT, 0.0)])
	knob.gradient = g
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(k, "HSlider", knob)
	t.set_font_size("font_size", "CheckBox", 20)
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_constant("h_separation", "CheckBox", 12)
	t.set_stylebox("panel", "TabContainer", box(Color(0, 0, 0, 0), 0))
	t.set_stylebox("background", "ProgressBar", box(Color(0.2, 0.23, 0.28), 1))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 1))
	for sb in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb, _barra(Color(0, 0, 0, 0.0)))
		t.set_stylebox("grabber", sb, _barra(Color(MUTED, 0.2)))
		t.set_stylebox("grabber_highlight", sb, _barra(Color(MUTED, 0.35)))
		t.set_stylebox("grabber_pressed", sb, _barra(ACCENT))
	return t
