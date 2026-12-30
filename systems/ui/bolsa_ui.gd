extends RefCounted
## LA BOLSA DE LAS PARTIDAS RÁPIDAS (jeringas y granadas, systems/modes/dotacion.gd) y el renglón «foto · nombre · botón» de las listas de la preparación (systems/ui/stash_screen.gd).
## Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const DOT := preload("res://systems/modes/dotacion.gd")
const COMPRAR := preload("res://systems/ui/comprar_ui.gd")
const FRENA := preload("res://systems/ui/frena_ui.gd")
const CUERPO := [["helmet", "CABEZA"], ["vest", "CHALECO"], ["cuello", "CUELLO"], ["ingle", "INGLE"], ["belt", "CINTURÓN"], ["bolsa", "BOLSA"], ["ojos", "LENTES"], ["oidos", "OÍDOS"], ["cara", "CARA"], ["pack", "MOCHILA"], ["noche", "NOCHE"], ["guilli", "GUILLI"]]
const GASTA := [["inj_life", "JERINGAS", "Repone 50 de vida en 1,2 segundos, caminando. Entran 3 por vida."],
	["g_frag", "FRAGMENTACIÓN", "Mata cerca y hiere hasta 5 metros. Entran 2 por vida."],
	["g_smoke", "HUMO", "Tapa la vista 14 segundos: ni vos ni ellos ven del otro lado. Entra 1 por vida."],
	["g_stun", "ATURDIDORA", "Deja ciego y quieto hasta 4 segundos al que la ve. Entra 1 por vida."],
	["g_incendiary", "INCENDIARIA", "Prende el piso 8 segundos y corta un paso. Entra 1 por vida."]]

static func de(id: String) -> Array:
	for g in GASTA:
		if g[0] == id:
			return g
	return []

## Los paquetes y los kits que traen eso. `fila` = (renglón, qué hace el botón).
static func filas(yo: Node, l: VBoxContainer, id: String, fila: Callable) -> void:
	var g := de(id)
	var t := K.texto("Tenés %d. %s Se descuenta sólo lo que usás." % [DOT.hay(id), g[2]], 15, K.SUAVE, 500)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_child(t)
	for p in DOT.reglas().paquetes[id]:
		var pr := int(p[1])
		fila.call({"e": {"t": "supply", "id": id, "n": 1}, "nom": "%d %s" % [int(p[0]), str(g[1]).to_lower()], "txt": "%s CR cada una" % str(snappedf(float(pr) / float(p[0]), 0.1)).replace(".0", "").replace(".", ","),
			"boton": "COMPRAR", "boton2": "%s CR" % Armory._fmt(pr), "puede": true}, func():
			COMPRAR.abrir(yo, {"nom": str(g[1]).capitalize(), "txt": g[2], "e": {"t": "supply", "id": id, "n": 1}, "precio": pr, "max": 99, "por": int(p[0]), "unidad": "jeringas" if id == "inj_life" else "granadas",
				"hace": func(c: int) -> bool: return DOT.comprar({id: int(p[0]) * c}, pr * c)}))
	l.add_child(K.texto("KITS: VARIAS COSAS JUNTAS, MÁS BARATO", 14, K.SUAVE, 700))
	for k in DOT.reglas().kits:
		if not k.items.has(id):
			continue
		var q := DOT.kit(k)
		fila.call({"e": {"t": "supply", "id": id, "n": 1}, "nom": str(k.name), "txt": trae(q[0]), "marca": "−%d %%" % int(k.off), "boton": "COMPRAR", "boton2": "%s CR" % Armory._fmt(q[1]), "puede": true}, func():
			COMPRAR.abrir(yo, {"nom": str(k.name), "txt": trae(q[0]), "e": {"t": "supply", "id": id, "n": 1}, "precio": int(q[1]), "max": 99, "hace": func(c: int) -> bool:
				var todo := {}
				for i in q[0]:
					todo[i] = int(q[0][i]) * c
				return DOT.comprar(todo, int(q[1]) * c)}))

static func trae(c: Dictionary) -> String:
	var o := []
	for id in c:
		var n: String = {"inj_life": "jeringas", "g_frag": "frag.", "g_smoke": "humo", "g_stun": "aturd.", "g_incendiary": "incend."}.get(id, "balas")
		o.append("%d %s" % [int(c[id]), n])
	return " · ".join(o)

## Qué hace, en una línea: lo que frena sale de la cuenta de la bala (frena_ui.gd).
static func frena(id: String) -> String:
	if FRENA.dice(id) != "":
		return FRENA.dice(id)
	return {"gorro_1": "No frena nada", "gorro_2": "No frena · quieto te ven menos", "gorro_3": "No frena · quieto te ven menos",
		"ojos_1": "Las aturdidoras duran menos", "oidos_1": "Oís los pasos más fuerte",
		"ojos_2": "Se ve más en lo apagado", "ojos_3": "La gente se despega del fondo", "ojos_4": "La sangre del piso se enciende", "ojos_5": "Aturdidora y linterna molestan poco", "oidos_2": "Te marca de dónde viene el ruido",
		"guilli_1": "Esconde algo, en cualquier lado", "guilli_2": "Esconde entre cemento y chapa", "guilli_3": "Esconde en lo oscuro", "guilli_4": "Esconde en lo oscuro", "guilli_5": "Esconde con luz", "guilli_6": "Esconde con luz"}.get(id, "")
static func kg(id: String) -> String:
	return "Pesa %s kg" % str(snappedf(float(Gear.def(id).get("kg", 0.0)), 0.1)).replace(".", ",")

## Una opción: foto, nombre, dos renglones y, a la derecha, el botón con el precio. Tocar el renglón la elige; el botón compra o repara.
class Renglon extends Control:
	var d := {}
	var toca := Callable()
	var hace := Callable()
	var _p := Vector2.INF
	const B := 104.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _boton() -> Rect2:
		return Rect2(size.x - B - 7, 13, B, size.y - 26) if d.has("boton") else Rect2()
	func _draw() -> void:
		var on: bool = d.get("on", false)
		var te: bool = d.get("tenue", false)
		K.bloque(self, Rect2(Vector2.ZERO, size), Color(K.FUERTE, 0.13) if on else Color(0.05, 0.065, 0.084))
		var an := float(d.get("ancho", 86))
		if d.has("e"):
			RUI.pinta_objeto(self, Rect2(1, 1, an, size.y - 2), d.e, false, on, te)
		else:
			K.bloque(self, Rect2(1, 1, an, size.y - 2), Color(K.PIZARRA, 0.9))
			K.pinta_icono(self, str(d.icono), Vector2(an * 0.5, size.y * 0.5), 32, K.FUERTE if on else K.SUAVE)
		var x := an + 11.0
		var hasta := size.x - 8.0 - (B + 8.0 if d.has("boton") else 0.0)
		var m := str(d.get("marca", ""))
		_t(str(d.nom), Vector2(x, 24), 18, K.SUAVE if te else K.TEXTO, 700, hasta - x)
		var y := 44.0
		if m != "" and d.has("boton"):
			_t(m, Vector2(x, y), 14, K.FUERTE, 700, hasta - x)
			y += 18.0
		elif m != "":
			K.pinta(self, m, Vector2(size.x - 9, size.y - 11), 14, K.FUERTE if on else K.SUAVE, 2, 700, false)
		if str(d.get("txt", "")) != "":
			_t(str(d.txt), Vector2(x, y), 14, K.SUAVE, 500, hasta - x)
			y += 18.0
		if str(d.get("txt2", "")) != "" and y < size.y - 4:
			_t(str(d.txt2), Vector2(x, y), 14, Color(K.SUAVE, 0.85), 500, hasta - x - (92.0 if m != "" and not d.has("boton") else 0.0))
		if d.has("boton"):
			var r := _boton()
			var si: bool = d.get("puede", true)
			K.bloque(self, r, K.FUERTE if si else Color(K.PIZARRA, 0.95))
			if not si:
				K.marco(self, r, K.LINEA)
			var c := K.NOCHE if si else (K.SUAVE if te else K.ROJO)
			var dos := str(d.get("boton2", "")) != ""
			K.pinta(self, str(d.boton), Vector2(r.get_center().x, r.get_center().y + (-3 if dos else 6)), 16, c if si else K.SUAVE, 1, 700, false)
			if dos:
				K.pinta(self, str(d.boton2), Vector2(r.get_center().x, r.get_center().y + 16), 16, c, 1, 700, false)
		K.marco(self, Rect2(Vector2.ZERO, size), K.FUERTE if on else Color(K.LINEA, 0.2), 2.0 if on else 1.0)
	func _t(t: String, p: Vector2, tam: int, c: Color, peso: int, cabe: float) -> void:
		var f := K.letra(peso)
		while t.length() > 4 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > cabe:
			t = t.substr(0, t.length() - 2).strip_edges() + "…"
		K.pinta(self, t, p, tam, c, 0, peso, false)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_p = ev.global_position
			elif ev.global_position.distance_to(_p) < 14.0:
				if d.has("boton") and _boton().grow(8).has_point(ev.position):
					if d.get("puede", true) and hace.is_valid():
						hace.call()
					else:
						Sfx.play_ui("ui_click", -18.0)
				elif toca.is_valid():
					Sfx.play_ui("ui_click", -13.0)
					toca.call()
