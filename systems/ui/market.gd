class_name Market
extends Control
## MERCADO: se compran, con los créditos que se sacan en las extracciones, inyecciones, consumibles y granadas.
## Lo comprado queda en el depósito (Profile.supplies) y sale con el operador en la próxima partida; lo que no se use vuelve al extraer.

signal closed

const DESC := {
	"inj_life": "Cura 50 de vida en 1 s. No trata heridas.",
	"inj_adrenaline": "Correr más rápido durante 15 s.",
	"bandage": "Trata hasta 3 heridas leves (1,5 puntos de gravedad). Entablilla la pierna.",
	"medkit": "Trata hasta 4 heridas (3,5 puntos): hemorragias, brazo, mano y conmoción. No sirve para órganos.",
	"surgical_kit": "Repara hasta 2 órganos (3 puntos): pulmón, hígado, riñón, estómago… Una herida grande puede pedir más de uno.",
	"g_frag": "Explota con esquirlas.", "g_smoke": "Nube de humo para cubrirse.",
	"g_stun": "Aturde a los que estén cerca.", "g_incendiary": "Fuego en el piso."}

var _credits: Label
var _counts := {}
var _buttons := {}

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	var t := Label.new()
	t.text = "MERCADO"
	t.add_theme_font_size_override("font_size", 40)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_credits = Label.new()
	_credits.add_theme_font_size_override("font_size", 28)
	head.add_child(_credits)
	var sc := SafeScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(sc)
	var cols := VBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 6)
	sc.add_child(cols)
	var cat := ""
	for e in Profile.SHOP:
		if e[1] != cat:
			cat = e[1]
			var h := Label.new()
			h.text = cat.to_upper()
			h.add_theme_font_size_override("font_size", 22)
			h.add_theme_color_override("font_color", UiTheme.MUTED)
			cols.add_child(h)
		cols.add_child(_row(str(e[0])))
	for kind in Gear.KINDS:
		var gh := Label.new()
		gh.text = str(Gear.KIND_NAME[kind])
		gh.add_theme_font_size_override("font_size", 22)
		gh.add_theme_color_override("font_color", UiTheme.MUTED)
		cols.add_child(gh)
		for id in Gear.data():
			if str(Gear.def(id).kind) == kind:
				cols.add_child(_gear_row(str(id)))
	var sh := Label.new()
	sh.text = "DEPÓSITO"
	sh.add_theme_font_size_override("font_size", 22)
	sh.add_theme_color_override("font_color", UiTheme.MUTED)
	cols.add_child(sh)
	_stash_btn = Button.new()
	_stash_btn.custom_minimum_size = Vector2(0, 46)
	_stash_btn.pressed.connect(func(): Profile.buy_stash_space())
	cols.add_child(_stash_btn)
	var note := Label.new()
	note.text = "Todo lo que comprás va al depósito; ahí lo equipás (menú DEPÓSITO)."
	note.add_theme_color_override("font_color", UiTheme.MUTED)
	cols.add_child(note)
	var back := Button.new()
	back.text = "VOLVER"
	back.custom_minimum_size = Vector2(0, 46)
	back.pressed.connect(func(): closed.emit())
	root.add_child(back)
	Profile.changed.connect(_refresh)
	_refresh()

func _row(id: String) -> Control:
	var d := Inventory.def(id)
	var pnl := PanelContainer.new()
	pnl.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE, 8, UiTheme.TEXT, 1))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pnl.add_child(h)
	var tr := TextureRect.new()
	tr.texture = Gear.icon(id)
	tr.custom_minimum_size = Vector2(64, 64)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(tr)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var n := Label.new()
	n.text = str(d.get("name", id))
	n.add_theme_font_size_override("font_size", 22)
	v.add_child(n)
	var ds := Label.new()
	ds.text = str(DESC.get(id, ""))
	ds.add_theme_font_size_override("font_size", 14)
	ds.add_theme_color_override("font_color", UiTheme.MUTED)
	v.add_child(ds)
	var c := Label.new()
	_counts[id] = c
	h.add_child(c)
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 44)
	b.text = "COMPRAR · %d CR" % Profile.supply_price(id)
	b.pressed.connect(func(): Profile.buy_supply(id))
	_buttons[id] = b
	h.add_child(b)
	return pnl

func _gear_row(id: String) -> Control:
	var d := Gear.def(id)
	var pnl := PanelContainer.new()
	pnl.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE, 8, UiTheme.TEXT, 1))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pnl.add_child(h)
	var tr := TextureRect.new()
	tr.texture = Gear.icon(id)
	tr.custom_minimum_size = Vector2(84, 84)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(tr)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var n := Label.new()
	n.text = "%s · nivel %d" % [str(d.name), int(d.lvl)]
	n.add_theme_font_size_override("font_size", 22)
	v.add_child(n)
	var info: Array[String] = []
	if int(d.slots) > 0:
		info.append("%d espacios" % int(d.slots))
	if float(d.prot) > 0.0:
		info.append("frena %d %% del daño · vida útil %d" % [int(float(d.prot) * 100.0), int(d.dur)])
	var ds := Label.new()
	ds.text = " · ".join(info)
	ds.add_theme_font_size_override("font_size", 14)
	ds.add_theme_color_override("font_color", UiTheme.MUTED)
	v.add_child(ds)
	var b := Button.new()
	b.custom_minimum_size = Vector2(170, 44)
	b.text = "COMPRAR · %d CR" % int(d.price)
	b.pressed.connect(func(): Profile.buy_gear(id))
	h.add_child(b)
	_gear_buttons[id] = b
	return pnl

var _gear_buttons := {}
var _stash_btn: Button

func _refresh() -> void:
	for id in _gear_buttons:
		(_gear_buttons[id] as Button).disabled = not Profile.can_buy_gear(id)
	_stash_btn.text = ("AMPLIAR DEPÓSITO +%d celdas · %d CR  (hoy %d, usadas %d)" % [Profile.STASH_STEP, Profile.STASH_UPGRADE_PRICE, Profile.stash_cap, Profile.stash_used()]) if Profile.stash_cap < Profile.STASH_MAX else "DEPÓSITO AL MÁXIMO (%d celdas)" % Profile.stash_cap
	_stash_btn.disabled = Profile.stash_cap >= Profile.STASH_MAX or Profile.credits < Profile.STASH_UPGRADE_PRICE
	_credits.text = "%d CR" % Profile.credits
	for id in _counts:
		(_counts[id] as Label).text = "tenés %d" % int(Profile.supplies.get(id, 0))
		(_buttons[id] as Button).disabled = Profile.credits < Profile.supply_price(id) or Profile.stash_free() < 1
