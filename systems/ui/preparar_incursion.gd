extends RefCounted
## PREPARAR LA INCURSIÓN (Nightfall): lo que el menú pone en «elegir» cuando el mapa es la torre, en lugar del plano y los modos.
##  · izquierda: lo que llevás puesto y cargado, y cuánto vale (eso es lo que se pierde si no salís). El equipo se arma en el paso siguiente (stash_screen.gd);
##  · derecha: MERIDIANO de costado y los contratos. Cada contrato pide un nivel y trae más rivales, más tiempo y más botín; el edificio es siempre el mismo.
## Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const PLAN := preload("res://systems/torre/plan.gd")
const DIA := preload("res://systems/modes/dia.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const ENCARGOS := preload("res://systems/modes/encargos.gd")
const PRESTADO := preload("res://systems/modes/prestado.gd")
const PUESTAS := [["helmet", "CABEZA"], ["vest", "CHALECO"], ["cuello", "CUELLO"], ["ingle", "INGLE"], ["pack", "MOCHILA"], ["belt", "CINTURÓN"], ["bolsa", "BOLSA"], ["oidos", "OÍDOS"], ["noche", "NOCHE"]]
const BASICO := [["bandage", 3], ["torniquete", 1], ["medkit", 1], ["g_frag", 1]]

static func nivel() -> int:
	return int(Progression.level_info(Profile.xp).level)

## Contrato elegido: el guardado si todavía te lo ganaste; si no, el más alto de tu nivel.
static func elegido(sel: Dictionary) -> int:
	var tope := PLAN.hasta(nivel())
	var c := int(sel.get("contrato", -1))
	return tope if c < 0 or c > tope else c

static func cfg(sel: Dictionary, m: Dictionary) -> Dictionary:
	var c: Array = PLAN.MERIDIANO[elegido(sel)]
	return {"mapa": "nightfall", "mundo": true, "contrato": elegido(sel), "modo": "incursion", "n": int(c[2]), "tam": "", "variante": "", "plantas": int(c[1]), "semilla": 0,
		"nombre": str(m.nombre), "lema": str(m.lema), "fotos": m.fotos}

## Cuánto vale lo que se pierde si no salís: armas con sus piezas, lo puesto y lo cargado (menos el cinturón y la caja, que se salvan).
static func en_riesgo() -> int:
	var v := 0
	for s in ["primary", "secondary"]:
		var w := str(Profile.equipped.get(s, ""))
		if w != "":
			v += Profile.weapon_price(w) + PZ.valor(TIENDA.piezas(w)) + TIENDA.precio_carg(str(MC.puesto(w).get("id", "")))
	for k in Profile.worn:
		if Profile.worn[k] is Dictionary and k != "belt":
			v += int(Gear.def(str(Profile.worn[k].id)).get("price", 0))
	for k in ["vest", "pack"]:
		for e in Profile.contents.get(k, []):
			if e is Dictionary:
				v += TIENDA.precio_base(str(e.id)) * int(e.n) / maxi(TIENDA.caja_de(str(e.id)), 1)
	return v

static func _cargado(ids: Array) -> int:
	var n := 0
	for k in Profile.contents:
		for e in Profile.contents[k]:
			if e is Dictionary and str(e.id) in ids:
				n += int(e.n)
	return n
static func _de_tipo(t: String) -> int:
	var n := 0
	for k in Profile.contents:
		for e in Profile.contents[k]:
			if e is Dictionary and str(REJ.def(str(e.id)).get("type", "")) == t:
				n += int(e.n)
	return n

static func _usados() -> Array:
	var u := 0
	var t := 0
	for k in REJ.KINDS:
		t += REJ.casillas(k)
		for e in Profile.contents.get(k, []):
			if e is Dictionary:
				var q := REJ.tam(str(e.id))
				u += q.x * q.y
	return [u, t]

## Munición y curación de base: compra lo que falte al precio del día y llena los bolsillos. Devuelve lo que costaría (o costó).
## Lo mismo que cobra `reponer`, dicho en palabras para la tarjeta de compra.
static func que_falta() -> String:
	var o := []
	for q in _faltan():
		var c: int = ceili(maxf(q[1], 0.0) / TIENDA.caja_de(q[0])) * TIENDA.caja_de(q[0])
		if c > 0:
			o.append("%d cargador%s de %s" % [c, "es" if c > 1 else "", ", ".join(CARG.armas_de(str(q[0])).slice(0, 1))] if CARG.es(str(q[0])) else "%d %s%s" % [c, "balas " if str(q[0]).begins_with("ammo:") else "", RUI.nombre(str(q[0])).to_lower()])
	return " · ".join(o)
static func reponer(de_verdad: bool) -> int:
	var costo := 0
	var antes := Profile.credits
	for q in _faltan():
		for _i in ceili(maxf(q[1], 0.0) / TIENDA.caja_de(q[0])):
			costo += TIENDA.precio(q[0])
			if de_verdad and not TIENDA.comprar(q[0]):
				break
	if de_verdad:
		REJ.llenar()
		return antes - Profile.credits
	return costo
static func _faltan() -> Array:
	var falta := []
	for s in ["primary", "secondary"]:
		var w := str(Profile.equipped.get(s, ""))
		if w == "":
			continue
		var id := "ammo:" + Ammo.item_id(w, Profile.ammo_type(w))
		if Progression.level() < TIENDA.nivel_pide(id):
			continue
		var tengo: Array = MC.todos(w).map(func(l): return MC.en(l))
		var hay := Profile._stash_have(id)
		for e in tengo:
			hay += int(e.n)
		if not MC.fisica(w):
			falta.append([id, CARG.CARTUCHERA * int(REJ.LLEVA[s]) + MC.cabe(["arma", w]) - hay])
			continue
		var caben: Array = tengo.map(func(e): return CARG.cabe(str(e.id)))      # los que va a llevar, llenos: el puesto y los más grandes que tenga
		caben.sort()
		caben.reverse()
		caben = caben.slice(0, 1 + int(REJ.LLEVA[s]))
		var mas: int = 1 + int(REJ.LLEVA[s]) - caben.size()
		if mas > 0:
			falta.append([CARG.id_de(w, "std"), mas])
		falta.append([id, caben.reduce(func(x, y): return x + y, 0) + mas * CARG.cabe_en(w) - hay])
	for e in BASICO:
		falta.append([e[0], int(e[1]) - Profile._stash_have(e[0]) - _cargado([e[0]])])
	return falta

# ------------------------------------------------------------------------------------------------ izquierda: tu equipo

static func ficha(menu, f: Control, m: Dictionary) -> void:
	REJ.al_dia()
	menu._pon(f, K.texto(str(m.lugar).to_upper(), 18, K.FUERTE, 600), Vector2(2, 0))
	menu._pon(f, K.texto(str(m.nombre), 62, K.TEXTO, 800), Vector2(0, 14))
	var l := K.texto(str(m.lema), 20, K.TEXTO, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size = Vector2(560, 54)
	menu._pon(f, l, Vector2(2, 90))
	var e := Equipo.new()
	e.size = Vector2(700, 244)
	e.toca.connect(func(l):
		StashScreen.abre_con = l
		menu._jugar.pressed.emit())
	menu._pon(f, e, Vector2(0, 164))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	menu._pon(f, h, Vector2(0, 420))
	for q in [["TIENDA", "tienda", "tienda", 160], ["ARMERÍA", "fusil", "armeria", 160]]:
		var b := K.boton(q[0], q[1], Vector2(q[3], 50), "", 18)
		b.pressed.connect(func(): menu.abrir.emit(q[2]))
		h.add_child(b)
	h.add_child(Pasos.new())
	var en := Encargo.new()
	en.size = Vector2(620, 104)
	en.pressed.connect(func(): menu.abrir.emit("encargos"))
	menu._pon(f, en, Vector2(0, 484))

## ENTRAR CON EQUIPO PRESTADO: un renglón debajo del botón grande. El primer toque muestra qué te dan y con cuánto te quedás; el segundo entra.
static func prestado(menu, v: VBoxContainer, grande) -> void:
	var b := K.boton("SIN ARRIESGAR LO TUYO: EQUIPO PRESTADO", "escudo", Vector2(400, 44), "", 17)
	b.name = "Prestado"
	b.pressed.connect(func():
		if BM.estado_de(menu.paquetes, grande.id) != "listo":      # sin el mapa no hay a dónde ir: baja lo que falte
			grande.apretar()
			return
		var h := Hoja.new()
		h.si.connect(func():
			menu._guardar()
			var c: Dictionary = menu.cfg_actual()
			c["prestado"] = true
			c["contrato"] = 0
			c["n"] = int(PLAN.MERIDIANO[0][2])
			menu.jugar.emit(c))
		menu.add_child(h))
	v.add_child(b)

const BM := preload("res://systems/ui/boton_mapa.gd")
class Hoja extends Control:
	const P := preload("res://systems/ui/preparar_incursion.gd")
	signal si
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var q: Dictionary = P.PRESTADO.equipo()
		var c := PanelContainer.new()
		c.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.97), 3, K.FUERTE, 1, 26, 20))
		c.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		c.grow_horizontal = Control.GROW_DIRECTION_BOTH
		c.grow_vertical = Control.GROW_DIRECTION_BOTH
		add_child(c)
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = 700
		v.add_theme_constant_override("separation", 10)
		c.add_child(v)
		v.add_child(K.texto("EL ARMERO TE PRESTA", 16, K.SUAVE, 700))
		v.add_child(K.texto(q.n, 44, K.TEXTO, 800))
		v.add_child(K.texto(q.t, 20, K.TEXTO, 500))
		var f := Prestan.new()
		f.q = q
		f.custom_minimum_size = Vector2(700, 104)
		v.add_child(f)
		var y := roundi(P.PRESTADO.parte() * 100.0)
		for t in [["Si salís, todo lo que juntaste se vende y te quedás con el %d %%." % y, K.FUERTE], ["Si te bajan, no perdés nada: lo tuyo queda guardado como está.", K.VERDE],
				["Es un RECONOCIMIENTO. Los encargos cuentan igual.", K.SUAVE]]:
			v.add_child(K.texto(t[0], 19, t[1], 600))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		v.add_child(h)
		var n := K.boton("MEJOR CON LO MÍO", "atras", Vector2(280, 58), "", 20)
		n.pressed.connect(queue_free)
		h.add_child(n)
		var b := K.boton("ENTRAR", "jugar", Vector2(408, 58), "fuerte", 28)
		b.name = "Entrar"
		b.pressed.connect(func(): si.emit())
		h.add_child(b)

class Prestan extends Control:
	const P := preload("res://systems/ui/preparar_incursion.gd")
	var q := {}
	func _draw() -> void:
		var x := 0.0
		for w in [[q.arma, 250.0], [q.pistola, 130.0]]:
			var r := Rect2(x, 0, w[1], 104)
			draw_rect(r, Color(K.PIZARRA, 0.95))
			var t := K.arma(w[0])
			if t != null:
				var e := minf((r.size.x - 20.0) / t.get_width(), 62.0 / t.get_height())
				draw_texture_rect(t, Rect2(r.position + Vector2(r.size.x * 0.5, 42) - t.get_size() * e * 0.5, t.get_size() * e), false)
			K.pinta(self, str(Firearm.all_stats()[w[0]].name), r.position + Vector2(10, 94), 15, K.TEXTO, 0, 600, false)
			x += w[1] + 8.0
		for g in q.puesto:
			var r := Rect2(x, 0, 96, 104)
			P.RUI.pinta_objeto(self, r, {"t": "worn", "kind": str(Gear.def(g).kind), "id": g, "dur": float(Gear.def(g).dur), "col": "", "n": 1})
			x += 104.0

## El encargo que seguís, en una franja que se toca para ver todos: quién, qué falta y qué te da.
class Encargo extends BaseButton:
	const E := preload("res://systems/modes/encargos.gd")
	func _init() -> void:
		name = "Encargo"
		focus_mode = Control.FOCUS_NONE
		pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	func _corta(t: String, w: float, n: int, peso := 500) -> String:
		if K.letra(peso).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x <= w:
			return t
		while t.length() > 4 and K.letra(peso).get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > w:
			t = t.left(-1)
		return t.strip_edges() + "…"
	func _draw() -> void:
		var e: Dictionary = E.seguido()
		var r := Rect2(Vector2.ZERO, size)
		if e.is_empty():
			K.placa(self, r, Color(K.NOCHE, 0.86), K.LINEA)
			K.pinta(self, "Cumpliste todos los encargos", Vector2(18, 44), 19, K.VERDE, 0, 700, false)
			return
		var p: Dictionary = E.persona(e.q)
		var c: Color = E.color(p)
		var toca := is_pressed() or is_hovered()
		K.placa(self, r, Color(K.NOCHE, 0.88), Color(c, 1.0 if toca else 0.75), 1.0, 12, 0.35 if toca else 0.22)
		var a := 38.0 if size.y > 120.0 else 0.0                    # el premio, en su renglón
		var m := (size.y - a) * 0.5
		draw_colored_polygon(K.contorno(Rect2(1, 1, 64, size.y - a - 1), 11.0, true, false), Color(c, 0.10))
		K.pinta_icono(self, str(p.ico), Vector2(34, m), 40, c)
		K.pinta(self, "%s PIDE" % p.n, Vector2(80, m - 20), 15, c, 0, 700, false)
		K.pinta(self, _corta(e.n, size.x - 98.0, 24, 800), Vector2(80, m + 5), 24, K.TEXTO, 0, 800, false)
		var va: Array = E.va(e)
		var f := []
		for j in e.pide.size():
			if va[j] < int(e.pide[j].n):
				f.append("%s%s" % [e.pide[j].t, " %d/%d" % [va[j], int(e.pide[j].n)] if int(e.pide[j].n) > 1 else ""])
		K.pinta(self, _corta(" · ".join(f) if not f.is_empty() else "Listo: entregalo", size.x - 94.0, 16), Vector2(80, m + 27), 16, K.TEXTO if not f.is_empty() else K.VERDE, 0, 500, false)
		if a > 0.0:
			draw_rect(Rect2(1, size.y - a, size.x - 2, 1), Color(c, 0.35))
			K.pinta_icono(self, "moneda", Vector2(26, size.y - a * 0.5), 20, K.FUERTE)
			K.pinta(self, _corta(E.premio(e), size.x - 60.0, 16, 600), Vector2(44, size.y - a * 0.5 + 6), 16, K.FUERTE, 0, 600, false)

## CONTRATO → EQUIPO → LISTO: en qué paso está.
class Pasos extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(286, 50)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var x := 14.0
		for i in 3:
			var on := i == 0
			draw_circle(Vector2(x + 11, 25), 11.0, K.FUERTE if on else Color(K.PIZARRA, 0.95))
			K.pinta(self, str(i + 1), Vector2(x + 11, 31), 16, K.NOCHE if on else K.SUAVE, 1, 800, false)
			x += 27.0 + K.pinta(self, ["CONTRATO", "EQUIPO", "LISTO"][i], Vector2(x + 27, 31), 15, K.FUERTE if on else K.SUAVE, 0, 700, false) + 12.0

## Las armas con sus piezas, lo puesto con su desgaste (cada parte del cuerpo cuenta) y lo que hay en los bolsillos. Un solo dibujo.
class Equipo extends Control:
	const P := preload("res://systems/ui/preparar_incursion.gd")
	signal toca(lugar)                              ## tocar CABEZA, CHALECO… abre PREPARAR EQUIPO con lo que podés ponerte ahí
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			if ev.position.y < 113.0 and ev.position.x < 620.0:                # el arma: su hoja
				toca.emit("primary" if ev.position.x < 376.0 else "secondary")
				return
			var i := int(ev.position.x / 78.5)
			if ev.position.y > 118.0 and ev.position.y < 214.0 and i >= 0 and i < P.PUESTAS.size():
				toca.emit(P.PUESTAS[i][0])
	func _draw() -> void:
		var x := 0.0
		for s in ["primary", "secondary"]:
			var w := str(Profile.equipped.get(s, ""))
			var r := Rect2(x, 0, 372 if s == "primary" else 240, 112)
			if w == "":
				K.placa(self, r, Color(K.NOCHE, 0.78), K.LINEA)
				K.pinta(self, "SIN ARMA PRINCIPAL" if s == "primary" else "SIN PISTOLA", r.get_center() + Vector2(0, 6), 17, K.SUAVE, 1, 600, false)
			else:
				draw_rect(r, Color(K.NOCHE, 0.78))
				P.RUI.pinta_objeto(self, Rect2(r.position, Vector2(r.size.x, 82)), {"t": "weapon", "id": w, "n": 1})
				K.pinta(self, str(Firearm.all_stats()[w].get("name", w)), r.position + Vector2(10, 102), 18, K.TEXTO, 0, 700, false)
				var id := "ammo:" + Ammo.item_id(w, Profile.ammo_type(w))
				var c: Dictionary = P.CARG.cuenta(Profile.contents, w)
				var col: Color = P.RUI.COL[P.RUI.nivel(id)].lightened(0.3)
				draw_rect(Rect2(r.position, Vector2(4, r.size.y)), col)
				K.pinta(self, "%d a mano" % c.mano + (" +%d" % c.lejos if c.lejos > 0 else ""), r.position + Vector2(r.size.x - 10, 102), 16, K.ROJO if c.mano == 0 else K.TEXTO, 2, 600, false)
			x += r.size.x + 8.0
		x = 0.0
		for q in P.PUESTAS:
			var r := Rect2(x, 120, 70.5, 92)
			var p = Profile.worn.get(q[0])
			if p is Dictionary:
				P.RUI.pinta_objeto(self, r, {"t": "worn", "kind": q[0], "id": str(p.id), "dur": float(p.dur), "col": str(p.get("col", "")), "n": 1})
			else:
				draw_rect(r, Color(K.NOCHE, 0.78))
				draw_rect(r.grow(-0.5), Color(K.ROJO, 0.4) if q[0] == "helmet" else Color(K.LINEA, 0.2), false, 1.0)
				K.pinta(self, "NADA", r.get_center() + Vector2(0, 8), 15, K.ROJO if q[0] == "helmet" else Color(K.SUAVE, 0.6), 1, 600, false)
			K.pinta(self, q[1], r.position + Vector2(5, 14), 12, Color(K.TEXTO, 0.8), 0, 600)
			x += 78.5
		x = 0.0
		var u: Array = P._usados()
		var med: int = P._de_tipo("medico")
		for q in [["curar", "%d curaciones" % med, med == 0], ["granada", "%d granadas" % P._de_tipo("explosivo"), false], ["mochila", "%d de %d casillas" % u, false]]:
			K.pinta_icono(self, q[0], Vector2(x + 11, 230), 21, K.ROJO if q[2] else K.FUERTE)
			x += 28.0 + K.pinta(self, q[1], Vector2(x + 28, 237), 18, K.ROJO if q[2] else K.TEXTO, 0, 600) + 20.0
		K.pinta(self, "ARRIESGÁS %s" % P.miles(P.en_riesgo()), Vector2(620, 237), 20, K.FUERTE, 2, 700)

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
	t.custom_minimum_size = Vector2(74, 301)
	h.add_child(t)
	t.create_tween().tween_property(t, "k", 1.0, 0.45).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 5)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	for i in PLAN.MERIDIANO.size():
		var f := Fila.new()
		f.c = PLAN.MERIDIANO[i]
		f.act = i == cual
		f.puede = niv >= int(PLAN.MERIDIANO[i][0])
		f.custom_minimum_size = Vector2(300, 46)
		f.disabled = not f.puede
		f.pressed.connect(func():
			menu.sel["contrato"] = i
			menu._armar_panel())
		l.add_child(f)
	var hoy := Hoy.new()
	hoy.d = DIA.hoy()
	hoy.pedido = DIA.texto_pedido()
	hoy.custom_minimum_size = Vector2(400, 128)
	v.add_child(hoy)

## Cómo amaneció la torre y qué está comprando alguien hoy (systems/modes/dia.gd).
class Hoy extends Control:
	var d := {}
	var pedido := ""
	func _draw() -> void:
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.PIZARRA, 0.9))
		draw_rect(Rect2(0, 0, 3, size.y), K.FUERTE)
		var w := K.pinta(self, "HOY", Vector2(14, 22), 15, K.SUAVE, 0, 700, false)
		K.pinta(self, str(d.n), Vector2(14 + w + 10, 22), 18, K.FUERTE, 0, 700, false)
		K.pinta(self, str(d.t), Vector2(14, 43), 15, K.TEXTO, 0, 500, false)
		draw_line(Vector2(14, 54), Vector2(size.x - 12, 54), K.LINEA, 1.0)
		var i: Texture2D = RUI.icono(str(d.pedido[0]))
		if i != null:
			var k := minf(44.0 / i.get_width(), 38.0 / i.get_height())
			var t := i.get_size() * k
			draw_texture_rect(i, Rect2(Vector2(34, 77) - t * 0.5, t), false)
		K.pinta(self, "PEDIDO DEL DÍA", Vector2(64, 71), 13, K.SUAVE, 0, 600, false)
		K.pinta(self, pedido, Vector2(64, 90), 15, K.VERDE, 0, 600, false)
		var lu: Dictionary = d.get("lugar", {})                      # el lugar del día
		if not lu.is_empty():
			draw_line(Vector2(14, 102), Vector2(size.x - 12, 102), K.LINEA, 1.0)
			K.pinta_icono(self, "mira", Vector2(24, 115), 15, K.FUERTE)
			K.pinta(self, "%s: %s, %s" % [lu.n, lu.donde, lu.piso], Vector2(38, 120), 15, K.FUERTE, 0, 700, false)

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
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.FUERTE, 0.16) if act else Color(K.PIZARRA, 0.9 if puede else 0.4), K.FUERTE if act else Color(K.LINEA, 0.2), 2.0 if act else 1.0)
		K.pinta(self, str(c[5]), Vector2(12, 19), 18, K.FUERTE if act else col, 0, 700, false)
		K.pinta(self, "%d rivales · %d min" % [c[2], c[3]], Vector2(12, 38), 14, K.SUAVE if puede else col, 0, 500, false)
		if puede:
			K.pinta(self, "BOTÍN ×%s" % str(c[4]).replace(".", ","), Vector2(size.x - 12, 29), 17, K.FUERTE, 2, 700, false)
		else:
			K.pinta_icono(self, "candado", Vector2(size.x - 86, 23), 18, col)
			K.pinta(self, "NIVEL %d" % int(c[0]), Vector2(size.x - 12, 29), 17, col, 2, 600, false)

## MERIDIANO de costado: la base ancha (estación, estacionamiento, galería y terraza), la torre encima y un punto verde en cada salida.
class Corte extends Control:
	const SALE := [[-3, 0.0], [-1, 20.0], [-1, 56.0], [0, 0.0], [2, 0.0], [30, 0.0]]      ## [nivel, x en m]
	var k := 1.0:
		set(v):
			k = v
			queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _medio(n: int) -> float:
		return 44.0 if n < -1 else (60.0 if n < 2 else 30.0)
	func _draw() -> void:
		var alto := (size.y - 26.0) / 34.0
		var m := size.x / 122.0
		var cx := size.x * 0.5
		var y0 := size.y - 2.0
		var calle := y0 - 3.0 * alto
		draw_rect(Rect2(0, calle, size.x, y0 - calle), Color(0.10, 0.085, 0.07))
		var hasta := int(ceilf(33.0 * k))
		for i in 33:
			if i >= hasta:
				break
			var n := i - 3
			var w := _medio(n) * m
			var y := y0 - (i + 1) * alto
			draw_rect(Rect2(cx - w, y + 0.5, w * 2.0, alto - 1.0), Color(0.13, 0.16, 0.2) if n > 1 else Color(0.17, 0.19, 0.22))
			var c := int(w * 2.0 / 7.0)
			for j in c:
				var a := absi(hash(i * 31 + j * 7 + 5)) % 10
				if a < 5:
					draw_rect(Rect2(cx - w + 2.5 + j * (w * 2.0 - 4.0) / c, y + 2.0, 4.0, alto - 4.0), Color(K.FUERTE, 0.25 + a * 0.13) if a < 4 else Color(K.AZUL, 0.55))
		draw_line(Vector2(0, calle), Vector2(size.x, calle), Color(K.TEXTO, 0.5), 1.0)
		if k >= 1.0:
			for q in SALE:
				var p := Vector2(cx + q[1] * m, y0 - (q[0] + 3.5) * alto)
				draw_circle(p, 4.5, K.NOCHE)
				draw_circle(p, 3.0, K.VERDE)
			var t := Vector2(cx + 3.0, y0 - 33.0 * alto - 9.0)
			draw_line(t + Vector2(-14, -6), t + Vector2(14, -6), K.TEXTO, 1.5)
			draw_circle(t, 4.0, K.TEXTO)
			draw_line(t, t + Vector2(-13, -1), K.TEXTO, 2.0)
