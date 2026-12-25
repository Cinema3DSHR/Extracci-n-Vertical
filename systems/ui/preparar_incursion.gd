extends RefCounted
## PREPARAR LA INCURSIÓN (Nightfall): lo que el menú pone en «elegir» cuando el mapa es la torre, en lugar del plano y los modos.
##  · izquierda: lo que llevás puesto y cargado, cuánto vale (eso es lo que se pierde si no salís) y los botones de ALIJO, MERCADO, ARMERÍA y REPONER;
##  · derecha: el corte de la torre y los contratos. Cada contrato pide un nivel y trae más pisos, más rivales, más tiempo y más botín.
## Sin class_name (paquete de código).

const EQUIPO := preload("res://systems/actor/equipo.gd")
const K := preload("res://systems/ui/kit_ui.gd")
const PLAN := preload("res://systems/torre/plan.gd")
const BASICO := [["bandage", 3], ["medkit", 1], ["inj_life", 1], ["g_frag", 1], ["g_smoke", 1]]

static func nivel() -> int:
	return int(Progression.level_info(Profile.xp).level)

## Contrato elegido: el guardado si todavía te lo ganaste; si no, el más alto de tu nivel.
static func elegido(sel: Dictionary) -> int:
	var tope := PLAN.hasta(nivel())
	var c := int(sel.get("contrato", -1))
	return tope if c < 0 or c > tope else c

static func cfg(sel: Dictionary, m: Dictionary) -> Dictionary:
	var c: Array = PLAN.CONTRATOS[elegido(sel)]
	return {"mapa": "nightfall", "modo": "incursion", "n": int(c[2]), "tam": "", "variante": "", "plantas": int(c[1]), "semilla": 0,
		"nombre": str(m.nombre), "lema": str(m.lema), "fotos": m.fotos}

## Cuánto vale lo que te llevás puesto: armas, equipo y lo cargado.
static func en_riesgo() -> int:
	var v := 0
	for s in ["primary", "secondary"]:
		var w := str(Profile.equipped.get(s, ""))
		if w != "":
			v += Profile.weapon_price(w)
	for k in Gear.KINDS:
		var p = Profile.worn.get(k)
		if p is Dictionary:
			v += int(Gear.def(str(p.id)).get("price", 0))
	for k in Profile.contents:
		for e in Profile.contents[k]:
			if e is Dictionary:
				v += Profile.sell_value({"t": "supply", "id": e.id, "n": e.n}) * 2
	return v

static func _cargado(ids: Array) -> int:
	var n := 0
	for k in Profile.contents:
		for e in Profile.contents[k]:
			if e is Dictionary:
				for i in ids:
					if str(e.id) == i or (i.ends_with("*") and str(e.id).begins_with(i.trim_suffix("*"))):
						n += int(e.n)
	return n

static func _usados() -> Array:
	var u := 0
	for k in Profile.contents:
		for e in Profile.contents[k]:
			u += 1 if e is Dictionary else 0
	return [u, Profile.slots_total()]

## Munición y curación de base: lo que falta, comprado al precio del día y puesto en los bolsillos. Devuelve lo que costaría (o costó).
static func reponer(de_verdad: bool) -> int:
	var costo := 0
	var antes := Profile.credits
	for s in ["primary", "secondary"]:
		var w := str(Profile.equipped.get(s, ""))
		if w == "":
			continue
		var t := Profile.ammo_type(w)
		var it := Ammo.item(w, t)
		var quiere := int(Firearm.all_stats()[w].mag) * (8 if Ammo.is_shotgun(w) else (4 if s == "primary" else 2))
		var hay := Profile.rounds(w, t) + _cargado(["ammo:" + Ammo.item_id(w, t)])
		while hay < quiere and int(it.get("box", 0)) > 0:
			costo += int(it.price)
			hay += int(it.box)
			if de_verdad and not Profile.buy_ammo(w, t):
				break
	for e in BASICO:
		var falta: int = int(e[1]) - int(Profile.supplies.get(e[0], 0)) - _cargado([e[0]])
		for i in maxi(falta, 0):
			costo += Progression.supply_price(e[0])
			if de_verdad and not Profile.buy_supply(e[0]):
				break
	if de_verdad:
		for k in ["vest", "belt", "pack"]:                 # primero al alijo lo de siempre, para no apilar de más cada vez que se toca
			for i in Profile.contents[k].size():
				var x = Profile.contents[k][i]
				if x is Dictionary and (str(x.id).begins_with("ammo:") or Profile.supply_price(str(x.id)) < 1 << 30):
					Profile.take(k, i)
		Profile.auto_fill()
		Profile.save()
		return antes - Profile.credits
	return costo

# ------------------------------------------------------------------------------------------------ izquierda: tu equipo

static func ficha(menu, f: Control, m: Dictionary) -> void:
	menu._pon(f, K.texto(str(m.lugar).to_upper(), 18, K.FUERTE, 600), Vector2(2, 0))
	menu._pon(f, K.texto(str(m.nombre), 62, K.TEXTO, 800), Vector2(0, 14))
	var l := K.texto(str(m.lema), 20, K.TEXTO, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size = Vector2(560, 54)
	menu._pon(f, l, Vector2(2, 90))
	var e := Equipo.new()
	e.size = Vector2(620, 238)
	menu._pon(f, e, Vector2(0, 164))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	menu._pon(f, h, Vector2(0, 410))
	for q in [["ALIJO", "caja", "deposito", 118], ["MERCADO", "tienda", "tienda", 142], ["ARMERÍA", "fusil", "armeria", 138]]:
		var b := K.boton(q[0], q[1], Vector2(q[3], 50), "", 18)
		b.pressed.connect(func(): menu.abrir.emit(q[2]))
		h.add_child(b)
	var c := reponer(false)
	var r := K.boton("REPONER BÁSICO" + (" · %d" % c if c > 0 else ""), "curar", Vector2(200, 50), "", 18)
	r.disabled = c > 0 and Profile.credits < c / 3
	r.pressed.connect(func():
		reponer(true)
		Sfx.play_ui("ui_confirm", -8.0)
		menu._armar_ficha())
	h.add_child(r)

## Las armas, el equipo con su desgaste y lo que hay en los bolsillos. Un solo dibujo.
class Equipo extends Control:
	const P := preload("res://systems/ui/preparar_incursion.gd")
	var _fotos: Array = []                       ## quien dibuja tiene que retener la textura: si se suelta al salir de _draw, se ve blanca
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var y := 0.0
		var x := 0.0
		for s in ["primary", "secondary"]:
			var w := str(Profile.equipped.get(s, ""))
			var r := Rect2(x, y, 372 if s == "primary" else 240, 112)
			draw_rect(r, Color(K.NOCHE, 0.78))
			draw_rect(r, K.LINEA, false, 1.0)
			if w == "":
				K.pinta(self, "SIN ARMA PRINCIPAL" if s == "primary" else "SIN PISTOLA", r.get_center() + Vector2(0, 6), 17, K.SUAVE, 1, 600, false)
			else:
				var t := K.arma(w)
				_fotos.append(t)
				if t:
					var ts := t.get_size()
					var e := minf((r.size.x - 28) / ts.x, 66.0 / ts.y)
					draw_texture_rect(t, Rect2(Vector2(r.get_center().x, r.position.y + 42) - ts * e * 0.5, ts * e), false)
				K.pinta(self, str(Firearm.all_stats()[w].get("name", w)), r.position + Vector2(12, 101), 18, K.TEXTO, 0, 700, false)
				var bal: int = P._cargado(["ammo:" + Ammo.item_id(w, Profile.ammo_type(w))])
				K.pinta(self, "%d balas" % bal, r.position + Vector2(r.size.x - 12, 101), 16, K.ROJO if bal < int(Firearm.all_stats()[w].mag) else K.SUAVE, 2, 600, false)
			x += r.size.x + 8.0
		x = 0.0
		y = 120.0
		for k in Gear.KINDS:
			var r := Rect2(x, y, 149, 74)
			draw_rect(r, Color(K.NOCHE, 0.78))
			draw_rect(r, K.LINEA, false, 1.0)
			var p = Profile.worn.get(k)
			K.pinta(self, str(Gear.KIND_NAME[k]), r.position + Vector2(64, 24), 14, K.SUAVE, 0, 600, false)
			if p is Dictionary:
				var d := Gear.def(str(p.id))
				var ic := EQUIPO.icono(str(p.id))
				_fotos.append(ic)
				if ic:
					draw_texture_rect(ic, Rect2(r.position + Vector2(8, 11), Vector2(50, 50)), false)
				K.pinta(self, "NIVEL %d" % int(d.lvl), r.position + Vector2(64, 44), 18, K.TEXTO, 0, 700, false)
				if float(d.dur) > 0.0:
					var f := clampf(float(p.dur) / float(d.dur), 0.0, 1.0)
					draw_rect(Rect2(r.position + Vector2(64, 56), Vector2(74, 4)), Color(1, 1, 1, 0.14))
					draw_rect(Rect2(r.position + Vector2(64, 56), Vector2(74 * f, 4)), K.ROJO if f < 0.35 else K.VERDE)
				else:
					K.pinta(self, "%d espacios" % int(d.slots), r.position + Vector2(64, 63), 14, K.SUAVE, 0, 500, false)
			else:
				K.pinta(self, "NADA", r.position + Vector2(64, 46), 18, K.ROJO, 0, 700, false)
			x += 157.0
		y = 222.0
		x = 0.0
		var u: Array = P._usados()
		for q in [["curar", "%d curaciones" % P._cargado(["bandage", "medkit", "inj_life", "surgical_kit"]), P._cargado(["bandage", "medkit", "inj_life"]) == 0],
				["granada", "%d granadas" % P._cargado(["g_*"]), false], ["mochila", "%d de %d espacios" % u, false]]:
			K.pinta_icono(self, q[0], Vector2(x + 11, y + 2), 21, K.ROJO if q[2] else K.FUERTE)
			x += 28.0 + K.pinta(self, q[1], Vector2(x + 28, y + 9), 18, K.ROJO if q[2] else K.TEXTO, 0, 600) + 22.0
		K.pinta(self, "ARRIESGÁS %s" % P.miles(P.en_riesgo()), Vector2(620, y + 9), 20, K.FUERTE, 2, 700)

static func miles(n: int) -> String:
	return preload("res://systems/ui/menu_principal.gd")._miles(n)

# ------------------------------------------------------------------------------------------------ derecha: contratos

static func panel(menu, v: VBoxContainer) -> void:
	menu._titulo("CONTRATO")
	var niv := nivel()
	var cual := elegido(menu.sel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var t := Corte.new()
	t.plantas = int(PLAN.CONTRATOS[cual][1])
	t.custom_minimum_size = Vector2(74, 356)
	h.add_child(t)
	t.create_tween().tween_property(t, "k", 1.0, 0.45).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 5)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	for i in PLAN.CONTRATOS.size():
		var f := Fila.new()
		f.c = PLAN.CONTRATOS[i]
		f.act = i == cual
		f.puede = niv >= int(PLAN.CONTRATOS[i][0])
		f.custom_minimum_size = Vector2(300, 55)
		f.disabled = not f.puede
		f.pressed.connect(func():
			menu.sel["contrato"] = i
			menu._armar_panel())
		l.add_child(f)
	var c: Array = PLAN.CONTRATOS[cual]
	var d := K.texto("Entrás por el estacionamiento con otros %d. El helicóptero sale de la azotea: si no te subís, perdés lo que llevás." % int(c[2]), 16, K.SUAVE, 500)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(400, 44)
	v.add_child(d)

## Un contrato: nombre, pisos, rivales, minutos y cuánto multiplica el botín.
class Fila extends BaseButton:
	var c: Array = []
	var act := false
	var puede := true
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	func _draw() -> void:
		var col := K.TEXTO if puede else Color(K.SUAVE, 0.5)
		draw_rect(Rect2(Vector2.ZERO, size), Color(K.FUERTE, 0.16) if act else Color(K.PIZARRA, 0.9 if puede else 0.4))
		draw_rect(Rect2(Vector2.ZERO, size), K.FUERTE if act else Color(K.LINEA, 0.2), false, 2.0 if act else 1.0)
		K.pinta(self, str(c[5]), Vector2(12, 22), 19, K.FUERTE if act else col, 0, 700, false)
		K.pinta(self, "%d pisos · %d rivales · %d min" % [c[1], c[2], c[3]], Vector2(12, 44), 15, K.SUAVE if puede else col, 0, 500, false)
		if puede:
			K.pinta(self, "BOTÍN ×%s" % str(c[4]).replace(".", ","), Vector2(size.x - 12, 33), 17, K.FUERTE, 2, 700, false)
		else:
			K.pinta_icono(self, "candado", Vector2(size.x - 86, 27), 18, col)
			K.pinta(self, "NIVEL %d" % int(c[0]), Vector2(size.x - 12, 33), 17, col, 2, 600, false)

## La torre de costado: un renglón por piso, ventanas prendidas al azar, el estacionamiento abajo y el helicóptero arriba.
class Corte extends Control:
	var plantas := 4
	var k := 1.0:
		set(v):
			k = v
			queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var n := plantas
		var alto := (size.y - 58.0) / 30.0
		var base := size.y - 18.0
		draw_rect(Rect2(0, base, size.x, 12), Color(K.FUERTE, 0.8))
		K.pinta(self, "P", Vector2(size.x * 0.5, base + 11), 12, K.NOCHE, 1, 700, false)
		var hasta := int(ceilf(n * k))
		for i in 30:
			var y := base - (i + 1) * alto
			if i >= hasta:
				if i < 30 and i % 2 == 0:
					draw_line(Vector2(8, y + alto), Vector2(size.x - 8, y + alto), Color(1, 1, 1, 0.05), 1.0)
				continue
			draw_rect(Rect2(6, y + 1, size.x - 12, alto - 1.5), Color(0.13, 0.16, 0.2))
			for j in 7:
				var a := absi(hash(i * 31 + j * 7 + 5)) % 10
				if a < 5:
					draw_rect(Rect2(10 + j * 8, y + 2.5, 5, alto - 4.5), Color(K.FUERTE, 0.25 + a * 0.13) if a < 4 else Color(K.AZUL, 0.55))
		if k >= 1.0:
			var y := base - n * alto
			draw_rect(Rect2(2, y - 2, size.x - 4, 2), K.TEXTO)
			var c := Vector2(size.x * 0.56, y - 15)
			draw_line(c + Vector2(-24, -8), c + Vector2(24, -8), K.TEXTO, 1.5)
			draw_line(c + Vector2(0, -8), c, K.TEXTO, 2.0)
			draw_circle(c + Vector2(2, 1), 6.0, K.TEXTO)
			draw_line(c, c + Vector2(-20, -2), K.TEXTO, 2.5)
			draw_line(c + Vector2(-20, -6), c + Vector2(-20, 2), K.TEXTO, 1.5)
			draw_line(c + Vector2(-7, 9), c + Vector2(11, 9), K.TEXTO, 1.5)
