class_name Market
extends Control
## TIENDA: todo lo que ayuda a pelear se compra con los créditos (CR) que se ganan jugando. Pestañas:
## OFERTAS (3 descuentos del día + paquetes) · MEDICINA · GRANADAS · EQUIPO (con reparación) · DEPÓSITO · VENDER · PREMIUM (sólo aspecto y
## campaña, con dinero real: preparado, sin cobro todavía). Lo comprado va al depósito; desde DEPÓSITO Y EQUIPO se carga al operador.

signal closed

const EQUIPO := preload("res://systems/actor/equipo.gd")
const DESC := {
	"inj_life": "Cura 50 de vida en 1 s. No trata heridas.",
	"inj_adrenaline": "Correr más rápido durante 15 s.",
	"bandage": "Trata hasta 3 heridas leves (1,5 puntos). Entablilla la pierna.",
	"medkit": "Trata hasta 4 heridas (3,5 puntos): hemorragias, brazo, mano y conmoción. No sirve para órganos.",
	"surgical_kit": "Repara hasta 2 órganos (3 puntos): pulmón, hígado, riñón, estómago…",
	"g_frag": "Explota con esquirlas. Daño en área.", "g_smoke": "Nube de humo: corta la vista de los rivales.",
	"g_stun": "Aturde y deja sordos a los que estén cerca.", "g_incendiary": "Fuego en el piso: corta el paso."}

const TABS := [["ofertas", "OFERTAS"], ["medicina", "MEDICINA"], ["granadas", "GRANADAS"], ["equipo", "EQUIPO"], ["deposito", "DEPÓSITO"],
	["vender", "VENDER"], ["premium", "PREMIUM"]]
const K := preload("res://systems/ui/kit_ui.gd")
const RED := Color(1.0, 0.42, 0.32)
const GREEN := Color(0.45, 0.9, 0.55)
const GOLD := Color(1.0, 0.66, 0.2)

static var last_tab := "ofertas"
var _tab := ""
var _credits: Label
var _level: Label
var _tabs := {}
var _scroll: SafeScroll
var _grid: GridContainer
var _icons: WeaponIcons
var _dirty := false

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	K.fondo(self, "contenedores_adentro", 0.26)
	_icons = WeaponIcons.new()
	add_child(_icons)
	_icons.ready_icon.connect(func(_i): _dirty = true)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	# cabecera: título, nivel y créditos bien visibles
	var head := K.cabeza("TIENDA", func(): closed.emit())
	root.add_child(head)
	_credits = head.get_node("Creditos")
	_level = K.texto("", 18, K.SUAVE, 600)
	head.add_child(_level)
	head.move_child(_level, 2)
	# pestañas
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)
	for tb in TABS:
		var b := Button.new()
		b.text = tb[1]
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
		var id: String = tb[0]
		b.pressed.connect(func(): _show(id))
		tabs.add_child(b)
		_tabs[id] = b
	_scroll = SafeScroll.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_scroll.add_child(_grid)
	var foot := Label.new()
	foot.text = "Todo lo que sirve para pelear se compra con créditos ganados jugando. Con dinero real sólo hay aspecto y campaña: nada de ventajas."
	foot.add_theme_font_size_override("font_size", 14)
	foot.add_theme_color_override("font_color", UiTheme.MUTED)
	root.add_child(foot)
	Profile.changed.connect(func(): _dirty = true)
	_show(last_tab)

func _process(_d: float) -> void:
	if _dirty:
		_dirty = false
		_show(_tab, true)

func _cols() -> int:
	return clampi(int((size.x - 40.0) / 300.0), 2, 5)

func _show(tab: String, keep_scroll := false) -> void:
	var sc := _scroll.scroll_vertical if keep_scroll else 0
	_tab = tab
	last_tab = tab
	for id in _tabs:
		var on: bool = id == tab
		(_tabs[id] as Button).add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT if on else UiTheme.PANEL_HI, 2, UiTheme.LINE, 1))
		(_tabs[id] as Button).add_theme_color_override("font_color", UiTheme.BG if on else UiTheme.TEXT)
	(_tabs["premium"] as Button).add_theme_color_override("font_color", UiTheme.BG if tab == "premium" else GOLD)
	for c in _grid.get_children():
		c.queue_free()
	_grid.columns = _cols()
	var lv := Progression.level_info(Profile.xp)
	_level.text = "ofertas nuevas en %s   ·   NIVEL %d" % [Progression.time_left_text(), int(lv.level)]
	_credits.text = "%s CR" % Armory._fmt(Profile.credits)
	match tab:
		"ofertas":
			for d in Progression.deals():
				if str(d.t) == "gear":
					_grid.add_child(_gear_card(str(d.id)))
				else:
					_grid.add_child(_supply_card(str(d.id)))
			for b in Progression.bundles():
				_grid.add_child(_bundle_card(b))
		"medicina":
			for e in Profile.SHOP:
				if str(e[1]) != "Granadas":
					_grid.add_child(_supply_card(str(e[0])))
			for b in Progression.bundles():
				if str(b.id) != "kit_asalto":
					_grid.add_child(_bundle_card(b))
		"granadas":
			for e in Profile.SHOP:
				if str(e[1]) == "Granadas":
					_grid.add_child(_supply_card(str(e[0])))
			for b in Progression.bundles():
				if str(b.id) == "kit_asalto":
					_grid.add_child(_bundle_card(b))
		"equipo":
			for k in ["helmet", "vest"]:
				if Progression.repair_cost(k) > 0:
					_grid.add_child(_repair_card(k))
			for kind in Gear.KINDS:
				for id in Gear.data():
					if not str(id).begins_with("_") and str(Gear.def(str(id)).kind) == kind:
						_grid.add_child(_gear_card(str(id)))
		"deposito":
			_grid.add_child(_stash_card())
		"vender":
			_fill_sell()
		"premium":
			for p in Progression.premium_items():
				_grid.add_child(_premium_card(p))
	if keep_scroll:
		await get_tree().process_frame
		_scroll.scroll_vertical = sc

# ---------------------------------------------------------------- tarjetas

## Tarjeta base: franja de color con la etiqueta, ícono, nombre, descripción, línea de estado y botón.
func _card(icon: Texture2D, title: String, desc: String, status: String, button: String, enabled: bool, cb: Callable, badge := "", badge_col := RED, old_price := "") -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(280, 250)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UiTheme.box(UiTheme.PANEL, 2, UiTheme.LINE, 1)
	sb.content_margin_top = 0
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var strip := Label.new()
	strip.text = badge
	strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	strip.add_theme_font_size_override("font_size", 15)
	strip.add_theme_color_override("font_color", badge_col)
	strip.custom_minimum_size = Vector2(0, 22)
	v.add_child(strip)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var tr := TextureRect.new()
	tr.texture = icon
	tr.custom_minimum_size = Vector2(92, 92)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(tr)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	var n := Label.new()
	n.text = title
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.add_theme_font_size_override("font_size", 20)
	tv.add_child(n)
	var st := Label.new()
	st.text = status
	st.add_theme_font_size_override("font_size", 15)
	st.add_theme_color_override("font_color", UiTheme.ACCENT)
	tv.add_child(st)
	var ds := Label.new()
	ds.text = desc
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.add_theme_font_size_override("font_size", 14)
	ds.add_theme_color_override("font_color", UiTheme.MUTED)
	v.add_child(ds)
	if old_price != "":
		var op := Label.new()
		op.text = old_price
		op.add_theme_font_size_override("font_size", 13)
		op.add_theme_color_override("font_color", UiTheme.MUTED)
		v.add_child(op)
	var b := Button.new()
	b.text = button
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", 20)
	b.disabled = not enabled
	if enabled:
		b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT, 2))
		b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.ACCENT.lightened(0.12), 2))
		b.add_theme_color_override("font_color", UiTheme.BG)
		b.add_theme_color_override("font_hover_color", UiTheme.BG)
	b.pressed.connect(func():
		cb.call()
		Sfx.play_ui("ui_confirm", -6.0))
	v.add_child(b)
	return p

func _supply_card(id: String) -> Control:
	var base := Profile.supply_price(id)
	var pr := Progression.supply_price(id)
	var off := Progression.deal_off(id)
	var st := maxi(Carry.stack_of(id), 1)
	var cell := int(Profile.supplies.get(id, 0)) % st == 0
	var ok := Profile.credits >= pr and (not cell or Profile.stash_free() >= 1)
	var why := "COMPRAR · %d CR" % pr
	if Profile.credits < pr:
		why = "FALTAN %d CR" % (pr - Profile.credits)
	elif cell and Profile.stash_free() < 1:
		why = "DEPÓSITO LLENO"
	return _card(EQUIPO.icono(id), str(Inventory.def(id).get("name", id)), str(DESC.get(id, "")), "tenés %d" % int(Profile.supplies.get(id, 0)),
		why, ok, func(): Profile.buy_supply(id), ("−%d %% HOY" % off) if off > 0 else "", RED, ("antes %d CR" % base) if off > 0 else "")

func _gear_card(id: String) -> Control:
	var d := Gear.def(id)
	var pr := Progression.gear_price(id)
	var off := Progression.deal_off(id)
	var need := Progression.gear_min_level(id)
	var info: Array[String] = []
	if int(d.slots) > 0:
		info.append("%d espacios" % int(d.slots))
	if float(d.prot) > 0.0:
		info.append("frena %d %% del daño · vida útil %d" % [int(float(d.prot) * 100.0), int(d.dur)])
	var have := 0
	for g in Profile.gear:
		if str(g.id) == id:
			have += 1
	var worn: bool = Profile.worn.get(str(d.kind)) is Dictionary and str(Profile.worn[str(d.kind)].id) == id
	var status := "%s · nivel %d" % [str(Gear.KIND_NAME[str(d.kind)]), int(d.lvl)]
	if worn:
		status += " · PUESTO"
	elif have > 0:
		status += " · tenés %d" % have
	var lvl_ok := Progression.level() >= need
	var why := "COMPRAR · %d CR" % pr
	if not lvl_ok:
		why = "NIVEL %d" % need
	elif Profile.credits < pr:
		why = "FALTAN %d CR" % (pr - Profile.credits)
	elif Profile.stash_free() < 1:
		why = "DEPÓSITO LLENO"
	var badge := ("−%d %% HOY" % off) if off > 0 else ("se desbloquea en el nivel %d" % need if not lvl_ok else "")
	return _card(EQUIPO.icono(id), str(d.name), " · ".join(info), status, why, Profile.can_buy_gear(id), func(): Profile.buy_gear(id), badge,
		RED if off > 0 else UiTheme.MUTED, ("antes %d CR" % int(d.price)) if off > 0 else "")

func _bundle_card(b: Dictionary) -> Control:
	var pr := Progression.bundle_price(b)
	var first := str((b.items as Dictionary).keys()[0])
	var why := "COMPRAR · %d CR" % pr
	if Profile.credits < pr:
		why = "FALTAN %d CR" % (pr - Profile.credits)
	elif Progression.bundle_cells(b) > Profile.stash_free():
		why = "DEPÓSITO LLENO"
	var sum := 0
	for id in b.items:
		sum += Profile.supply_price(str(id)) * int(b.items[id])
	return _card(EQUIPO.icono(first), "PAQUETE · " + str(b.name), str(b.desc), "ahorrás %d CR" % (sum - pr), why, Progression.can_buy_bundle(b),
		func(): Progression.buy_bundle(b), "−%d %% PAQUETE" % int(b.off), GREEN, "por separado %d CR" % sum)

func _repair_card(kind: String) -> Control:
	var p: Dictionary = Profile.worn[kind]
	var d := Gear.def(str(p.id))
	var c := Progression.repair_cost(kind)
	return _card(EQUIPO.icono(str(p.id)), "REPARAR " + str(d.name), "Vuelve a la vida útil completa. Una pieza gastada frena menos y rota no protege.",
		"vida útil %d de %d" % [int(p.dur), int(d.dur)], ("REPARAR · %d CR" % c) if Profile.credits >= c else "FALTAN %d CR" % (c - Profile.credits),
		Profile.credits >= c, func(): Progression.repair(kind), "DESGASTADO", RED)

func _stash_card() -> Control:
	var can := Profile.stash_cap < Profile.STASH_MAX and Profile.credits >= Profile.STASH_UPGRADE_PRICE
	var why := "AMPLIAR · %d CR" % Profile.STASH_UPGRADE_PRICE
	if Profile.stash_cap >= Profile.STASH_MAX:
		why = "AL MÁXIMO"
	elif Profile.credits < Profile.STASH_UPGRADE_PRICE:
		why = "FALTAN %d CR" % (Profile.STASH_UPGRADE_PRICE - Profile.credits)
	return _card(EQUIPO.icono("pack_4"), "AMPLIAR DEPÓSITO +%d celdas" % Profile.STASH_STEP,
		"Más lugar para guardar armas encontradas, munición y equipo. Hasta %d celdas." % Profile.STASH_MAX,
		"hoy %d celdas · usadas %d · libres %d" % [Profile.stash_cap, Profile.stash_used(), Profile.stash_free()], why, can, func(): Profile.buy_stash_space())

func _premium_card(p: Dictionary) -> Control:
	var owned := Progression.owns_premium(str(p.id))
	var icon := EQUIPO.icono("helmet_4") if str(p.kind) == "cosmetic" else EQUIPO.icono("hard_drive")
	return _card(icon, str(p.name), str(p.desc), "SÓLO ASPECTO" if str(p.kind) == "cosmetic" else "HISTORIA",
		"YA ES TUYO" if owned else "%s · PRÓXIMAMENTE" % str(p.price), false, func(): pass, "PREMIUM", GOLD)

# ---------------------------------------------------------------- vender

## Lo que hay en el depósito y se puede vender (lo equipado no: se desequipa antes en DEPÓSITO Y EQUIPO).
func _fill_sell() -> void:
	var any := false
	for id in Profile.owned:
		if str(Profile.equipped.get("primary", "")) == id or str(Profile.equipped.get("secondary", "")) == id:
			continue
		var e := {"t": "weapon", "id": str(id), "n": 1}
		_grid.add_child(_sell_card(e, _icons.get_icon(str(id)), str(Firearm.all_stats()[id].get("name", id)), "arma (40 % del precio)"))
		any = true
	for i in Profile.gear.size():
		var gid := str(Profile.gear[i].id)
		var e := {"t": "gear", "id": gid, "idx": i, "n": 1}
		_grid.add_child(_sell_card(e, EQUIPO.icono(gid), str(Gear.def(gid).name), "equipo sin usar (40 %)"))
		any = true
	for id in Profile.supplies.keys():
		var n := int(Profile.supplies[id])
		if n <= 0:
			continue
		var e := {"t": "supply", "id": str(id), "n": n}
		_grid.add_child(_sell_card(e, EQUIPO.icono(str(id)), "%s ×%d" % [str(Inventory.def(str(id)).get("name", id)), n], "consumible (50 %)"))
		any = true
	for k in Profile.ammo.keys():
		var n := int(Profile.ammo[k])
		if n <= 0:
			continue
		var e := {"t": "supply", "id": "ammo:" + str(k), "n": n}
		var path := "res://assets/icons/ammo/%s.png" % str(k)
		var ic: Texture2D = load(path) if ResourceLoader.exists(path) else null
		_grid.add_child(_sell_card(e, ic, "%s ×%d" % [str(Ammo.data().items.get(str(k), {}).get("name", k)), n], "munición (50 %)"))
		any = true
	if not any:
		var l := Label.new()
		l.text = "No hay nada para vender en el depósito (lo equipado se saca antes en DEPÓSITO Y EQUIPO)."
		l.add_theme_color_override("font_color", UiTheme.MUTED)
		_grid.add_child(l)

func _sell_card(e: Dictionary, icon: Texture2D, title: String, what: String) -> Control:
	var v := Profile.sell_value(e)
	return _card(icon, title, "Se vende al toque y libera lugar en el depósito.", what, "VENDER · %d CR" % v, v > 0,
		func(): Profile.sell(e), "", RED)
