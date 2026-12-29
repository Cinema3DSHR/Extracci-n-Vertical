extends Control
## REJILLA dibujada: una sola pieza para el alijo, los contenedores, la mochila en plena partida y lo que hay en un mueble. Cada objeto ocupa sus casillas,
## con su foto, cuántos hay, cuánta vida útil le queda y el fondo del color de su nivel. Un toque elige, dos toques hacen lo lógico y manteniendo se arrastra.
## Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const CDIB := preload("res://systems/ui/cargador_dib.gd")

signal tocado(q: Dictionary, casilla: int)        ## q = {} si la casilla está vacía
signal doble(q: Dictionary)

## Niveles, como la munición: 0 sin nivel · 1 gris · 2 verde · 3 azul · 4 violeta · 5 dorado · 6 NEGRO (casi no existe; se dibuja negro con filo de plata).
const COL := [Color(0.30, 0.35, 0.41), Color(0.52, 0.57, 0.62), Color(0.30, 0.66, 0.40), Color(0.25, 0.55, 0.90), Color(0.60, 0.38, 0.88), Color(0.92, 0.66, 0.18), Color(0.80, 0.84, 0.90)]
const CLASE := ["", "I", "II", "III", "IV", "V", "NEGRO · VI"]
const RAREZA := ["", "común", "poco común", "raro", "muy raro", "excepcional", "casi único"]
const NIVEL_BALA := {"hp": 1, "std": 2, "fl": 2, "tr": 3, "in": 4, "ap": 5}
const NIVEL_12 := {"std": 1, "hp": 2, "tr": 3, "in": 4, "ap": 5, "fl": 5}      ## cartuchos de escopeta: postas, balón, dardos, aliento de dragón, balón perforante, explosiva

var lugar := ""                         ## "alijo" · belt · vest · pack · caja · botin · slot:<lugar>
var w := 6
var total := 0                          ## casillas utilizables
var c := 42.0
var cosas := []                         ## [{e, x, y, t}]   e = {t, id, n, …, i = casilla de su esquina}
var elegida := ""                       ## clave de lo elegido (ver clave())
var recibe := Callable()                ## func(datos, casilla) -> bool
var suelta := Callable()                ## func(datos, casilla)
var vacia := ""                         ## texto cuando no hay nada (puestos del cuerpo)
var tenue := {}                         ## claves que se dibujan apagadas
var _sobre := -1
var _sobre_t := Vector2i.ONE
var _sobre_ok := false
var _apreto := Vector2.ZERO
var _ult := -1.0
var _ult_c := -1

func _init(lug := "", ancho_ := 6, total_ := 0, celda := 42.0) -> void:
	lugar = lug
	mouse_filter = Control.MOUSE_FILTER_STOP
	poner(ancho_, total_, [], celda)

func poner(ancho_: int, total_: int, l: Array, celda := 0.0) -> void:
	w = maxi(ancho_, 1)
	total = total_
	cosas = l
	if celda > 0.0:
		c = celda
	custom_minimum_size = Vector2(w * c, ceilf(float(total) / w) * c)
	queue_redraw()

## Llena desde un contenedor ({belt: [...], …}).
func contenedor(lay: Dictionary, k: String) -> void:
	lugar = k
	var arr: Array = lay.get(k, [])
	var an := REJ.ancho(k)
	var l := []
	for i in arr.size():
		if arr[i] is Dictionary:
			l.append({"e": {"t": "slot", "kind": k, "i": i, "id": str(arr[i].id), "n": int(arr[i].n), "r": int(arr[i].get("r", 0))}, "x": i % an, "y": i / an, "t": REJ.gira(REJ.tam(str(arr[i].id)), int(arr[i].get("r", 0)))})
	poner(an, arr.size(), l)

static func clave(e: Dictionary) -> String:
	return "%s|%s|%s|%s" % [e.get("t", ""), e.get("kind", e.get("slot", "")), e.get("idx", e.get("i", e.get("k", ""))), e.get("id", "")]

# ------------------------------------------------------------------------------------------------ cómo se ve un objeto (lo usan todas las pantallas)

static func icono(id: String) -> Texture2D:
	if id.begins_with("ammo:") or id.begins_with("ammo_"):
		return EQUIPO.icono("mun_" + id.substr(5))
	if id.begins_with("w_"):
		return WeaponIcons.get_icon(id.substr(2))
	if id.begins_with("eq_"):
		return EQUIPO.icono(id.substr(3).get_slice("@", 0), id.get_slice("@", 2) if id.get_slice_count("@") > 2 else "")
	return EQUIPO.icono(id)
static func icono_e(e: Dictionary) -> Texture2D:
	match str(e.get("t", "")):
		"weapon", "wslot": return icono(PZ.id_arma(str(e.id), TIENDA.piezas(str(e.id))))
		"gear", "worn": return EQUIPO.icono(str(e.id), str(e.get("col", "")))
	return icono(str(e.id))

## Para mostrarlo en una lista de la tienda: el cargador, con lo que le entra.
static func muestra(id: String, n := 1) -> Dictionary:
	return {"t": "supply", "id": id, "n": CARG.cabe(id) if CARG.fisico(id) else n, "cat": true}

static func nombre(id: String) -> String:
	if id.begins_with("ammo:"):
		id = "ammo_" + id.substr(5)
	return str(REJ.def(id).get("name", id)).trim_prefix("Munición ") + (" NEGRA" if id.begins_with("w_") and PZ.es_negra(id) else "")

static func nivel(id: String) -> int:
	if CARG.es(id):
		id = CARG.bala(id)
	if id.begins_with("ammo:") or id.begins_with("ammo_"):
		return int((NIVEL_12 if "_12ga_" in id or ":12ga_" in id else NIVEL_BALA).get(id.get_slice("_", id.get_slice_count("_") - 1), 1))
	if id.begins_with("pz_"):
		return clampi(int(PZ.ficha(id.substr(3)).get("tier", 1)), 1, 6)
	if id.begins_with("eq_"):
		return clampi(int(Gear.def(id.substr(3).get_slice("@", 0)).get("lvl", 1)), 1, 6)
	if id.begins_with("w_"):
		if PZ.es_negra(id):
			return 6
		return clampi(int(Firearm.all_stats().get(id.substr(2).get_slice("+", 0), {}).get("tier", 1)), 1, 5)
	var d := REJ.def(id)
	if str(d.get("type", "")) == "llave":
		return 5
	if str(d.get("type", "")) in ["medico", "explosivo"]:
		return 2 if int(d.get("value", 0)) < 100 else 3
	var v := int(d.get("value", 0))
	return 0 if v < 60 else (1 if v < 200 else (2 if v < 450 else (3 if v < 900 else (4 if v < 2000 else (5 if v < 8000 else 6)))))
static func nivel_e(e: Dictionary) -> int:
	match str(e.get("t", "")):
		"weapon", "wslot": return nivel(PZ.id_arma(str(e.id), TIENDA.piezas(str(e.id))))
		"gear", "worn": return nivel("eq_" + str(e.id))
	return nivel(str(e.id))

## Vida útil 0…1 de una pieza de equipo; −1 si no se gasta.
static func vida(e: Dictionary) -> float:
	var g := str(e.id).trim_prefix("eq_").get_slice("@", 0)
	var d := float(e.dur) if e.has("dur") else (float(str(e.id).get_slice("@", 1)) if "@" in str(e.id) else -1.0)
	if d < 0.0 or not Gear.is_gear(g) or float(Gear.def(g).get("dur", 0)) <= 0.0:
		return -1.0
	return clampf(d / float(Gear.def(g).dur), 0.0, 1.0)

static func pinta_objeto(ci: CanvasItem, r: Rect2, e: Dictionary, girado := false, fuerte := false, apagado := false) -> void:
	var col: Color = COL[nivel_e(e)]
	var al := 0.35 if apagado else 1.0
	if nivel_e(e) == 6:                                              # NEGRO: fondo negro de verdad, filo de plata y un brillo cruzado
		K.bloque(ci, r, Color(0.075, 0.08, 0.09) if fuerte else Color(0.008, 0.008, 0.012))
		var an := minf(r.size.x, r.size.y) * 0.34
		ci.draw_colored_polygon(PackedVector2Array([r.position + Vector2(r.size.x - an * 1.7, 0), r.position + Vector2(r.size.x - an * 0.9, 0), r.position + Vector2(r.size.x - an * 0.9 - r.size.y * 0.5, r.size.y), r.position + Vector2(r.size.x - an * 1.7 - r.size.y * 0.5, r.size.y)]) if r.size.x > r.size.y * 0.5 + an * 1.7 else PackedVector2Array([r.position, r.position + Vector2(an, 0), r.position + Vector2(0, an)]), Color(0.75, 0.80, 0.90, 0.10 * al))
		K.marco(ci, r, Color(0.80, 0.84, 0.90, 0.85 * al), 1.5)
	else:
		K.bloque(ci, r, K.NOCHE.lerp(col, 0.24 if fuerte else 0.17))
	K.bloque(ci, Rect2(r.position + Vector2(0, r.size.y - 2), Vector2(r.size.x, 2)), Color(col, 0.9 * al))
	var es_carg := CARG.es(str(e.id))
	if es_carg:
		CDIB.pinta(ci, r.grow(-2.0), str(e.id), int(e.get("n", 1)), al)
	var t := icono_e(e) if not es_carg else null
	var v := vida(e)
	if t:
		var caja := r.grow(-3.0)
		if v >= 0.0:
			caja.size.y -= 4.0
		var ts := t.get_size()
		if girado:
			var k := minf(caja.size.y / ts.x, caja.size.x / ts.y)
			ci.draw_set_transform(caja.get_center(), -PI * 0.5)
			ci.draw_texture_rect(t, Rect2(-ts * k * 0.5, ts * k), false, Color(1, 1, 1, al))
			ci.draw_set_transform(Vector2.ZERO)
		else:
			var k2 := minf(caja.size.x / ts.x, caja.size.y / ts.y)
			ci.draw_texture_rect(t, Rect2(caja.get_center() - ts * k2 * 0.5, ts * k2), false, Color(1, 1, 1, al))
		if str(e.get("t", "")) in ["weapon", "wslot"]:
			WeaponIcons.piezas(ci, r, PZ.id_arma(str(e.id), TIENDA.piezas(str(e.id))), girado, al)
		elif "+" in str(e.id):
			WeaponIcons.piezas(ci, r, str(e.id), girado, al)
	if v >= 0.0:
		K.bloque(ci, Rect2(r.position + Vector2(4, r.size.y - 8), Vector2(r.size.x - 8, 3)), Color(0, 0, 0, 0.6))
		K.bloque(ci, Rect2(r.position + Vector2(4, r.size.y - 8), Vector2((r.size.x - 8) * v, 3)), K.VERDE.lerp(K.ROJO, 1.0 - clampf(v * 1.6, 0.0, 1.0)))
	if int(e.get("n", 1)) > 1 or CARG.fisico(str(e.id)):
		K.pinta(ci, CARG.dice(str(e.id), int(e.n)) if CARG.fisico(str(e.id)) else str(int(e.n)), r.end - Vector2(4, 5), 15 if not es_carg or int(e.n) >= CARG.cabe(str(e.id)) else 13, Color(K.FUERTE if es_carg and int(e.n) < CARG.cabe(str(e.id)) else K.TEXTO, al), 2, 700)

func _draw() -> void:
	var filas := ceili(float(total) / w)
	for j in filas:
		var n := mini(w, total - j * w)
		K.bloque(self, Rect2(0, j * c, n * c, c), Color(0.045, 0.058, 0.075))
	for i in total:
		K.marco(self, Rect2((i % w) * c, (i / w) * c, c, c), Color(0.30, 0.37, 0.44, 0.30))
	if vacia != "" and cosas.is_empty():
		K.pinta(self, vacia, Vector2(size.x * 0.5, size.y * 0.5 + 5), 13, Color(K.SUAVE, 0.75), 1, 600, false)
	for q in cosas:
		var r := Rect2(q.x * c + 1.0, q.y * c + 1.0, q.t.x * c - 2.0, q.t.y * c - 2.0)
		var si: bool = elegida != "" and clave(q.e) == elegida
		pinta_objeto(self, r, q.e, int(q.e.get("r", 0)) == 1, si, tenue.has(clave(q.e)))
		if si:
			K.marco(self, r, K.FUERTE, 2.0)
	if _sobre >= 0:
		draw_rect(Rect2((_sobre % w) * c, (_sobre / w) * c, mini(_sobre_t.x, w - _sobre % w) * c, _sobre_t.y * c), Color(K.VERDE if _sobre_ok else K.ROJO, 0.28))

func casilla(p: Vector2) -> int:
	var x := int(p.x / c)
	var y := int(p.y / c)
	var i := y * w + x
	return i if x >= 0 and x < w and y >= 0 and i < total else -1

func en(i: int) -> Dictionary:
	if i >= 0:
		for q in cosas:
			if Rect2i(q.x, q.y, q.t.x, q.t.y).has_point(Vector2i(i % w, i / w)):
				return q
	return {}

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_apreto = ev.position
		elif ev.position.distance_to(_apreto) < 14.0:
			var i := casilla(ev.position)
			var q := en(i)
			var ya := Time.get_ticks_msec() / 1000.0
			if not q.is_empty() and ya - _ult < 0.38 and i == _ult_c:
				_ult = -1.0
				doble.emit(q.e)
			else:
				_ult = ya
				_ult_c = i
				tocado.emit(q.e if not q.is_empty() else {}, i)

func _get_drag_data(p: Vector2) -> Variant:
	var q := en(casilla(p))
	if q.is_empty() or q.e.get("fijo", false):
		return null
	var m := Control.new()
	var d := Control.new()
	m.add_child(d)
	d.size = Vector2(q.t) * c
	d.position = -d.size * 0.5
	d.modulate.a = 0.85
	d.draw.connect(func(): pinta_objeto(d, Rect2(Vector2.ZERO, d.size), q.e, int(q.e.get("r", 0)) == 1, true))
	set_drag_preview(m)
	var e: Dictionary = q.e.duplicate()
	e["_t"] = q.t
	return e

## Casilla donde caería la esquina del objeto que se trae con el dedo en su centro.
func _esquina(p: Vector2, t: Vector2i) -> int:
	var x := clampi(roundi(p.x / c - t.x * 0.5), 0, maxi(w - t.x, 0))
	var y := clampi(roundi(p.y / c - t.y * 0.5), 0, maxi(ceili(float(total) / w) - t.y, 0))
	return y * w + x

func _can_drop_data(p: Vector2, e: Variant) -> bool:
	if not (e is Dictionary and recibe.is_valid()):
		return false
	var t: Vector2i = e.get("_t", Vector2i.ONE)
	var i := _esquina(p, t)
	var ok: bool = recibe.call(e, i)
	if i != _sobre or ok != _sobre_ok:
		_sobre = i
		_sobre_t = t
		_sobre_ok = ok
		queue_redraw()
	return ok

func _drop_data(p: Vector2, e: Variant) -> void:
	var i := _esquina(p, e.get("_t", Vector2i.ONE))
	_sobre = -1
	queue_redraw()
	if suelta.is_valid():
		suelta.call(e, i)

func _notification(q: int) -> void:
	if (q == NOTIFICATION_DRAG_END or q == NOTIFICATION_MOUSE_EXIT) and _sobre >= 0:
		_sobre = -1
		queue_redraw()
