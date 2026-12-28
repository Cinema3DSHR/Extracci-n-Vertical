extends Control
## QUÉ FRENA (dueño 28/12/2026: «las municiones según el calibre no hacen daño… debe ser lógico y real»). Cinco casillas que salen de la misma cuenta que usa la bala
## (proteccion.gd › contra): para una pieza, contra cada familia de armas; para una bala, contra cada chaleco y cada casco. Sin class_name (paquete de código).
const K := preload("res://systems/ui/kit_ui.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
const ALTO := 40.0
const FAMILIAS := [["PISTOLA", "9x19"], ["MAGNUM", "44mag"], ["FUSIL", "556"], ["PESADO", "762x51"], ["FRANCO", "338"]]
const DICE := ["pistola", "magnum", "fusil", "fusil pesado", "francotirador"]
const CHALECOS := [["REGLAM.", "vest_1"], ["SOMBRA", "vest_2"], ["ASALTO", "vest_3"], ["MURALLA", "vest_4"], ["NEGRO", "vest_6"]]
const CASCOS := [["REGLAM.", "helmet_1"], ["VIGÍA", "helmet_5"], ["TÁCTICO", "helmet_3"], ["FORTALEZA", "helmet_7"], ["NEGRO", "helmet_8"]]
var _q := []                               ## [nombre, lo que pasa, color]

static func _col(n: int) -> Color:
	return [K.VERDE, K.AZUL, K.FUERTE, K.ROJO][n]

static func _vida(g: String, dur: float) -> float:
	return clampf(dur / maxf(float(Gear.def(g).get("dur", 1.0)), 1.0), 0.0, 1.0) if dur >= 0.0 else 1.0

## Las casillas que le tocan a eso (id del alijo: «eq_…» o «ammo:…»): [título, casillas]. Vacío si no frena ni perfora nada.
static func de(id: String, dur := -1.0) -> Array:
	var r := []
	if id.begins_with("eq_"):
		var g := id.substr(3).get_slice("@", 0)
		if "@" in id:
			dur = float(id.get_slice("@", 1))
		if PROTE.CLASE.has(g):
			var l := []
			for f in FAMILIAS:
				var c: Array = PROTE.contra(g, f[1], "std", [], 1.0, _vida(g, dur))
				l.append([f[0], ["FRENA", "DESDE %d m" % c[1], "UN TIRO", "PASA"][c[0]], _col(c[0])])
			r.append(["", l])
	elif id.begins_with("ammo:") or id.begins_with("ammo_"):
		var it: Dictionary = Ammo.data().items.get(id.substr(5), {})
		var t := str(it.get("type", "std"))
		var fz: Array = (Ammo.data().shotgun_types.get(t, {}) as Dictionary).get("fuerza", []) if str(it.get("caliber", "")).begins_with("12") else []
		for x in [["CONTRA CHALECOS", CHALECOS], ["CONTRA CASCOS", CASCOS]]:
			var l := []
			for f in x[1]:
				var c: Array = PROTE.contra(f[1], str(it.get("caliber", "9x19")), t, fz)
				l.append([f[0], ["NO PASA", "HASTA %d m" % c[1], "AL 2.º TIRO", "PASA"][c[0]], _col(3 - c[0])])
			r.append([x[0], l])
	return r

## TU CUERPO contra un fusil común, con lo que llevás puesto ({lugar: pieza}): dónde te salva y dónde no tenés nada.
static func cuerpo(q: Dictionary) -> Array:
	var l := []
	for z in [["CABEZA", "helmet"], ["CARA", "cara"], ["CUELLO", "cuello"], ["PECHO", "vest"], ["INGLE", "ingle"]]:
		var p = q.get(z[1])
		var parte := 1.0
		if z[1] == "cara" and not PROTE.frena(p) and q.get("helmet") is Dictionary and str(q.helmet.id) == "helmet_7":
			p = q.helmet                                         # la visera del Fortaleza
			parte = 0.85
		if not PROTE.frena(p) or float(p.get("dur", 1.0)) <= 0.0:
			l.append([z[0], "NADA", K.ROJO])
			continue
		var c: Array = PROTE.contra(str(p.id), "556", "std", [], parte, _vida(str(p.id), float(p.get("dur", -1.0))))
		l.append([z[0], ["FRENA", "DESDE %d m" % c[1], "UN TIRO", "PASA"][c[0]], _col(c[0])])
	return l

## Lo mismo en una línea, para los renglones: lo más fuerte que frena siempre y qué pasa con lo que sigue.
static func dice(g: String) -> String:
	if not PROTE.CLASE.has(g):
		return ""
	var n := 0
	while n < FAMILIAS.size() and PROTE.contra(g, FAMILIAS[n][1])[0] == 0:
		n += 1
	var s := "Frena %s" % DICE[n - 1] if n > 0 else "Casi no frena"
	if n < FAMILIAS.size():
		var c: Array = PROTE.contra(g, FAMILIAS[n][1])
		s += {1: " · %s desde %d m" % [DICE[n], c[1]], 2: " · %s, un tiro" % DICE[n]}.get(c[0], "")
	return s

static func nuevo(l: Array) -> Control:
	var c = load("res://systems/ui/frena_ui.gd").new()
	c._q = l
	c.custom_minimum_size = Vector2(0, ALTO)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _draw() -> void:
	var w := (size.x - 4.0 * (_q.size() - 1)) / maxf(_q.size(), 1.0)
	for i in _q.size():
		var r := Rect2(i * (w + 4.0), 0, w, ALTO)
		var col: Color = _q[i][2]
		draw_rect(r, Color(col, 0.13))
		draw_rect(Rect2(r.position + Vector2(0, ALTO - 3), Vector2(w, 3)), col)
		for t in [[_q[i][0], 14.0, K.SUAVE, 12], [_q[i][1], 31.0, col.lightened(0.25), 14]]:
			var n: int = t[3]
			var an := K.letra(700).get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
			if an > w - 6.0:
				n = maxi(int(n * (w - 6.0) / an), 9)
			K.pinta(self, t[0], r.position + Vector2(w * 0.5, t[1]), n, t[2], 1, 700, false)
