extends Control
## TU OPERADOR: el árbol de HABILIDADES, la ESPECIALIDAD que llevás y tus DATOS (promedio de bajas de cada modo). Se abre desde la portada (NIVEL).
## Las cuentas viven en systems/actor/habilidades.gd, systems/actor/especialidades.gd y systems/modes/datos.gd. Sin class_name (paquete de código).

signal cerrar

const K := preload("res://systems/ui/kit_ui.gd")
const HAB := preload("res://systems/actor/habilidades.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const DATOS := preload("res://systems/modes/datos.gd")
const HOJAS := [["hab", "HABILIDADES", "rayo"], ["esp", "ESPECIALIDADES", "radar"], ["dat", "TUS DATOS", "trofeo"]]
const COL := {"tiro": Color(1.0, 0.56, 0.40), "manos": Color(0.98, 0.80, 0.42), "piernas": Color(0.52, 0.86, 0.62), "sentidos": Color(0.50, 0.78, 1.0)}
const ARRIBA := 154.0
const DER := 384.0
static var hoja := "hab"
static var _sel := "mira"
var _ver := ""
var _p: Control
var _tabs: HBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.make()
	K.fondo(self, "nightfall_entrada", 0.22)
	var h := K.cabeza("TU OPERADOR", func(): cerrar.emit(), false)
	h.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	h.offset_left = 48
	h.offset_right = -48
	h.offset_top = 20
	h.offset_bottom = 70
	add_child(h)
	_tabs = HBoxContainer.new()
	_tabs.position = Vector2(48, 88)
	_tabs.add_theme_constant_override("separation", 10)
	add_child(_tabs)
	_p = Control.new()
	_p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_p)
	_ver = ESP.elegida()
	armar()

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree() and not load("res://systems/ui/comprar_ui.gd").abierta():
		cerrar.emit()

func armar() -> void:
	for n in _tabs.get_children() + _p.get_children():
		n.queue_free()
	for q in HOJAS:
		var b := K.boton(q[1], q[2], Vector2(230, 50), "fuerte" if hoja == q[0] else "", 19)
		b.name = "Hoja_" + q[0]
		b.pressed.connect(func():
			hoja = q[0]
			armar())
		_tabs.add_child(b)
	var i := Progression.level_info(Profile.xp)
	var t := K.texto("NIVEL %d" % int(i.level), 24, K.TEXTO, 800)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var se := Control.new()
	se.custom_minimum_size.x = 14
	_tabs.add_child(se)
	_tabs.add_child(t)
	var t2 := K.texto("%s de habilidad" % HAB.en_puntos(HAB.libre()), 20, K.FUERTE, 700)
	t2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tabs.add_child(t2)
	match hoja:
		"hab": _habilidades()
		"esp": _especialidades()
		_: _datos()

## De dónde salen los puntos y cuánto falta para los próximos.
func _como() -> String:
	var i := Progression.level_info(Profile.xp)
	var tope: bool = int(i.level) >= int(Progression.cfg("xp").max_level)
	var falta: int = HAB.PASADO - int(i.into) % HAB.PASADO if tope else int(i.need) - int(i.into)
	return "Los puntos se ganan jugando, al subir de nivel. La experiencia no se gasta. Te faltan %s XP para %s más." % [_miles(falta), HAB.en_puntos(1 if tope else HAB.premio(int(i.level) + 1))]

func _ancho() -> float:
	return size.x if size.x > 400.0 else 1600.0

static func _miles(n: int) -> String:
	return preload("res://systems/ui/menu_principal.gd")._miles(n)

func _panel(x: float, y: float, an: float, al: float) -> VBoxContainer:
	var m := PanelContainer.new()
	m.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.88), 2, K.LINEA, 1, 20, 16))
	m.position = Vector2(x, y)
	m.size = Vector2(an, al)
	_p.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	m.add_child(v)
	return v

func _parrafo(t: String, n: int, c: Color, peso := 500) -> Label:
	var l := K.texto(t, n, c, peso)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -1)
	return l
## La foto de cada especialidad y de cada habilidad (tests/operador_fotos.tscn → tools/ui/fotos_operador.sh).
static func foto(id: String) -> Texture2D:
	var p := "res://systems/ui/fotos/op_%s.webp" % id
	return load(p) if ResourceLoader.exists(p) else null

## La foto grande de la ficha, con el nombre encima.
class Grande extends Control:
	var t: Texture2D
	var nombre := ""
	var abajo := ""
	var col := Color.WHITE
	func _init() -> void:
		clip_contents = true
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		K.pinta_foto(self, t, r, K.NOCHE, 0.0, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.35), Vector2(size.x, size.y * 0.35), size, Vector2(0, size.y)]), PackedColorArray([Color(K.NOCHE, 0), Color(K.NOCHE, 0), Color(K.NOCHE, 0.94), Color(K.NOCHE, 0.94)]))
		draw_rect(Rect2(0, size.y - 3, size.x, 3), col)
		var tam := 32
		while K.letra(800).get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > size.x - 24 and tam > 18:
			tam -= 1
		K.pinta(self, nombre, Vector2(12, size.y - 34), tam, K.TEXTO, 0, 800)
		K.pinta(self, abajo, Vector2(12, size.y - 13), 16, col, 0, 700)
func _grande(v: Control, id: String, nombre: String, abajo: String, col: Color, alto: float) -> void:
	var g := Grande.new()
	g.t = foto(id)
	g.nombre = nombre
	g.abajo = abajo
	g.col = col
	g.custom_minimum_size.y = alto
	v.add_child(g)

func _relleno(v: Control) -> void:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(c)

# ------------------------------------------------------------------------------------------------ habilidades

func _habilidades() -> void:
	var al := (size.y if size.y > 300.0 else 720.0) - ARRIBA - 24.0
	var an := (_ancho() - 96.0 - DER - 14.0 * 4) / 4.0
	var alto := (al - 44.0 - 14.0 * 3) / 4.0
	for i in HAB.RAMAS.size():
		var r: Dictionary = HAB.RAMAS[i]
		var x := 48.0 + i * (an + 14.0)
		var ti := Titulo.new()
		ti.r = r
		ti.col = COL[r.id]
		ti.position = Vector2(x, ARRIBA)
		ti.size = Vector2(an, 38)
		_p.add_child(ti)
		for j in r.l.size():
			var b := Nodo.new()
			b.id = r.l[j]
			b.foto = foto("h_" + b.id)
			b.name = "H_" + b.id
			b.col = COL[r.id]
			b.act = b.id == _sel
			b.ultimo = j == r.l.size() - 1
			b.position = Vector2(x, ARRIBA + 44.0 + j * (alto + 14.0))
			b.size = Vector2(an, alto)
			b.pressed.connect(func():
				_sel = b.id
				armar())
			_p.add_child(b)
	var v := _panel(_ancho() - 48.0 - DER, ARRIBA, DER, al)
	var q: Dictionary = HAB.H[_sel]
	var n := HAB.paso(_sel)
	var c: Color = COL[HAB.RAMAS.filter(func(r): return _sel in r.l)[0].id]
	_grande(v, "h_" + _sel, q.n, "PASO %d DE %d" % [n, HAB.TOPE], c, 168)
	v.add_child(_parrafo(q.t, 19, Color(K.TEXTO, 0.88)))
	v.add_child(K.texto("AHORA   " + (HAB.dice(_sel, n) if n > 0 else "como todos"), 19, K.TEXTO, 600))
	if n < HAB.TOPE:
		v.add_child(K.texto("EL QUE SIGUE   " + HAB.dice(_sel, n + 1), 19, K.VERDE, 700))
		v.add_child(K.texto("CUESTA   " + HAB.en_puntos(int(HAB.CUESTA[n])), 19, K.FUERTE, 700))
	v.add_child(K.texto("AL MÁXIMO   " + HAB.dice(_sel, HAB.TOPE), 16, K.SUAVE, 600))
	_relleno(v)
	var f := HAB.falta(_sel)
	v.add_child(_parrafo(_como(), 15, K.SUAVE))
	var b := K.boton("SUBIR AL PASO %d" % (n + 1) if f == "" else f, "listo" if f == "" else "candado", Vector2(0, 56), "fuerte" if f == "" else "", 20)
	b.name = "Subir"
	b.disabled = f != ""
	b.pressed.connect(func():
		load("res://systems/ui/comprar_ui.gd").abrir(self, {"nom": "%s · paso %d" % [q.n, n + 1], "txt": HAB.dice(_sel, n + 1), "icono": "chispa", "precio": int(HAB.CUESTA[n]), "puntos": HAB.libre(), "verbo": "SUBIR", "ico": "listo", "hace": func(_c: int) -> bool:
			if not HAB.subir(_sel):
				return false
			armar()
			return true}))
	v.add_child(b)

class Titulo extends Control:
	var r := {}
	var col := Color.WHITE
	func _draw() -> void:
		K.pinta_icono(self, r.ic, Vector2(16, 18), 28, col)
		K.pinta(self, r.n, Vector2(38, 27), 22, K.TEXTO, 0, 800, false)
		var t := 0
		for id in r.l:
			t += HAB.paso(id)
		K.pinta(self, "%d/%d" % [t, HAB.TOPE * r.l.size()], Vector2(size.x, 27), 17, col, 2, 700, false)

## Una habilidad del árbol: la línea de abajo la une con la que abre.
class Nodo extends BaseButton:
	var id := ""
	var col := Color.WHITE
	var act := false
	var ultimo := false
	var foto: Texture2D
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	func _draw() -> void:
		var q: Dictionary = HAB.H[id]
		var n := HAB.paso(id)
		var a := HAB._anterior(id)
		var abierta := a == "" or HAB.paso(a) >= HAB.ABRE
		var c := col if abierta else Color(K.SUAVE, 0.55)
		if not ultimo:
			draw_rect(Rect2(30, size.y, 3, 14), Color(col, 0.9 if n >= HAB.ABRE else 0.25))
		draw_rect(Rect2(Vector2.ZERO, size), K.NOCHE)
		K.pinta_foto(self, foto, Rect2(size.x * 0.28, 0, size.x * 0.72, size.y), K.NOCHE, 1.0, 0.05, 1.0 if abierta else 0.35)
		draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.45), Vector2(size.x, size.y * 0.45), size, Vector2(0, size.y)]), PackedColorArray([Color(K.NOCHE, 0), Color(K.NOCHE, 0), Color(K.NOCHE, 0.85), Color(K.NOCHE, 0.85)]))
		K.marco(self, Rect2(Vector2.ZERO, size), c if act else Color(K.LINEA, 0.25), 2.0 if act else 1.0)
		draw_rect(Rect2(0, 0, 5, size.y), Color(c, 1.0 if n > 0 else 0.35))
		var tam := 18
		while K.letra(800).get_string_size(q.n, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > size.x - 62 and tam > 13:
			tam -= 1
		K.pinta(self, q.n, Vector2(16, 26), tam, K.TEXTO if abierta else K.SUAVE, 0, 800)
		if not abierta:
			K.pinta_icono(self, "candado", Vector2(size.x - 26, size.y * 0.5), 28, K.TEXTO)
		K.pinta(self, HAB.dice(id, n) if n > 0 else ("Sin mejorar" if abierta else "Con la de arriba en %d" % HAB.ABRE), Vector2(16, size.y - 26), 15, c if n > 0 else K.TEXTO, 0, 600)
		K.pinta(self, str(n), Vector2(size.x - 14, 28), 26, c if n > 0 else Color(K.TEXTO, 0.6), 2, 800)
		var w := (size.x - 28.0 - 9 * 4.0) / 10.0
		for i in HAB.TOPE:
			draw_rect(Rect2(14 + i * (w + 4.0), size.y - 16, w, 6), c if i < n else Color(K.TEXTO, 0.13))
		if HAB.falta(id) == "":                              # se puede subir ya
			draw_circle(Vector2(size.x - 38, 20), 5.0, K.FUERTE)

# ------------------------------------------------------------------------------------------------ especialidades

func _especialidades() -> void:
	var al := (size.y if size.y > 300.0 else 720.0) - ARRIBA - 24.0
	var der := 560.0
	var an := (_ancho() - 96.0 - der - 14.0 * 2) / 2.0
	var alto := (al - 14.0 * 3) / 4.0
	for i in ESP.ORDEN.size():
		var b := Placa.new()
		b.id = ESP.ORDEN[i]
		b.foto = foto(b.id)
		b.name = "E_" + b.id
		b.act = b.id == _ver
		b.position = Vector2(48.0 + (i % 2) * (an + 14.0), ARRIBA + (i / 2) * (alto + 14.0))
		b.size = Vector2(an, alto)
		b.pressed.connect(func():
			_ver = b.id
			armar())
		_p.add_child(b)
	var d: Dictionary = ESP.DEFS[_ver]
	var n := ESP.nivel(_ver)
	var x := ESP.xp(_ver)
	var v := _panel(_ancho() - 48.0 - der, ARRIBA, der, al)
	_grande(v, _ver, d.n, "NIVEL %d DE %d   ·   %s" % [n, ESP.TOPE, "al máximo" if n >= ESP.TOPE else "%d / %d XP de %s" % [x, int(ESP.UMBRAL[n]), str(d.n).to_lower()]], d.col, 138)
	var ba := Barra.new()
	ba.k = 1.0 if n >= ESP.TOPE else float(x - int(ESP.UMBRAL[n - 1])) / float(int(ESP.UMBRAL[n]) - int(ESP.UMBRAL[n - 1]))
	ba.col = d.col
	ba.custom_minimum_size.y = 8
	v.add_child(ba)
	v.add_child(K.texto("SIEMPRE", 15, K.SUAVE, 700))
	v.add_child(_parrafo(ESP.siempre(_ver, n), 19, K.TEXTO))
	v.add_child(K.texto("CON EL JOYSTICK" if str(d.ley) == "" else "CON EL BOTÓN «%s»   ·   cada %d s" % [d.ley, roundi(ESP.v(n, d.cd[0], d.cd[1]))], 15, K.SUAVE, 700))
	v.add_child(_parrafo(ESP.boton(_ver, n), 19, K.TEXTO))
	v.add_child(K.texto("SUBE CON", 15, K.SUAVE, 700))
	v.add_child(_parrafo(d.sube, 19, K.VERDE))
	if n < ESP.TOPE:
		v.add_child(K.texto("EN NIVEL 10", 15, K.SUAVE, 700))
		v.add_child(_parrafo(ESP.siempre(_ver, ESP.TOPE) if str(d.ley) == "" else ESP.boton(_ver, ESP.TOPE), 16, Color(K.TEXTO, 0.7)))
	_relleno(v)
	var es: bool = ESP.elegida() == _ver
	var b := K.boton("ES LA QUE LLEVÁS" if es else "LLEVAR ESTA", "listo" if es else str(d.ic), Vector2(0, 54), "" if es else "fuerte", 21)
	b.name = "Elegir"
	b.disabled = es
	b.pressed.connect(func():
		ESP.elegir(_ver)
		Sfx.play_ui("ui_confirm", -6.0)
		armar())
	v.add_child(b)

class Barra extends Control:
	var k := 0.0
	var col := Color.WHITE
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(K.TEXTO, 0.13))
		draw_rect(Rect2(0, 0, size.x * clampf(k, 0.0, 1.0), size.y), col)

class Placa extends BaseButton:
	var id := ""
	var act := false
	var foto: Texture2D
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	func _draw() -> void:
		var d: Dictionary = ESP.DEFS[id]
		var c: Color = d.col
		var n := ESP.nivel(id)
		var es: bool = ESP.elegida() == id
		draw_rect(Rect2(Vector2.ZERO, size), K.NOCHE)
		K.pinta_foto(self, foto, Rect2(size.x * 0.34, 0, size.x * 0.66, size.y), K.NOCHE, 1.0, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.6), Vector2(size.x, size.y * 0.6), size, Vector2(0, size.y)]), PackedColorArray([Color(K.NOCHE, 0), Color(K.NOCHE, 0), Color(K.NOCHE, 0.8), Color(K.NOCHE, 0.8)]))
		K.marco(self, Rect2(Vector2.ZERO, size), c if act else Color(K.LINEA, 0.25), 2.0 if act else 1.0)
		draw_rect(Rect2(0, 0, 6, size.y), c if es else Color(c, 0.35))
		var cy := size.y * 0.5
		K.pinta_icono(self, d.ic, Vector2(34, cy - 10), 32, c)
		K.pinta(self, d.n, Vector2(60, cy - 6), 26, K.TEXTO, 0, 800)
		K.pinta(self, "Nivel %d" % n, Vector2(60, cy + 17), 17, c, 0, 700)
		if es:
			draw_rect(Rect2(size.x - 86, 8, 78, 22), Color(K.NOCHE, 0.85))
			K.pinta(self, "LA LLEVÁS", Vector2(size.x - 16, 24), 14, K.VERDE, 2, 800)
		var w := (size.x - 36.0 - 9 * 4.0) / 10.0
		for i in ESP.TOPE:
			draw_rect(Rect2(20 + i * (w + 4.0), size.y - 18, w, 6), c if i < n else Color(K.TEXTO, 0.13))

# ------------------------------------------------------------------------------------------------ datos

func _datos() -> void:
	var al := (size.y if size.y > 300.0 else 720.0) - ARRIBA - 24.0
	var an := (_ancho() - 96.0 - 14.0) / 2.0
	var i := 0
	for q in ["ext", "rap"]:
		var f := Ficha.new()
		f.q = q
		f.name = "D_" + q
		f.position = Vector2(48.0 + i * (an + 14.0), ARRIBA)
		f.size = Vector2(an, al)
		_p.add_child(f)
		i += 1

class Ficha extends Control:
	var q := "ext"
	func _draw() -> void:
		var d: Dictionary = DATOS.de(q)
		var c: Color = K.FUERTE if q == "ext" else K.AZUL
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.NOCHE, 0.88), Color(K.LINEA, 0.3))
		draw_rect(Rect2(0, 0, 6, size.y), c)
		K.pinta(self, DATOS.NOMBRE[q], Vector2(30, 44), 26, K.TEXTO, 0, 800, false)
		K.pinta(self, DATOS.kdr_texto(q), Vector2(28, 134), 88, c, 0, 800, false)
		var w := K.letra(800).get_string_size(DATOS.kdr_texto(q), HORIZONTAL_ALIGNMENT_LEFT, -1, 88).x
		K.pinta(self, "PROMEDIO (KDR)", Vector2(44 + w, 104), 18, K.TEXTO, 0, 700, false)
		K.pinta(self, "bajas por cada muerte", Vector2(44 + w, 128), 16, K.SUAVE, 0, 500, false)
		var l := [["BAJAS", int(d.b)], ["MUERTES", int(d.m)], ["A LA CABEZA", "%d %%" % roundi(100.0 * float(d.c) / maxf(float(d.b), 1.0))], ["PARTIDAS", int(d.p)],
			["EXTRACCIONES" if q == "ext" else "GANADAS", "%d (%d %%)" % [int(d.g), roundi(100.0 * float(d.g) / maxf(float(d.p), 1.0))]]]
		var an := (size.x - 60.0) / 5.0
		for i in l.size():
			var x := 30.0 + an * i
			K.pinta(self, l[i][0], Vector2(x, 186), 14, K.SUAVE, 0, 700, false)
			K.pinta(self, str(l[i][1]), Vector2(x, 216), 25, K.TEXTO, 0, 800, false)
		# las últimas partidas: bajas para arriba, muertes para abajo
		K.pinta(self, "TUS ÚLTIMAS PARTIDAS", Vector2(30, 266), 15, K.SUAVE, 0, 700, false)
		var u: Array = d.ult
		var y := size.y - 142.0
		var paso := (size.x - 60.0) / DATOS.ULTIMAS
		var tope := 4.0
		for r in u:
			tope = maxf(tope, maxf(float(r[0]), float(r[1])))
		var sube := (y - 296.0) / tope
		var baja := minf(sube, 44.0 / tope)
		draw_rect(Rect2(30, y, size.x - 60, 2), Color(K.TEXTO, 0.25))
		for i in DATOS.ULTIMAS:
			var x := 30.0 + paso * i + 6.0
			if i >= u.size():
				draw_rect(Rect2(x, y - 4, paso - 12, 4), Color(K.TEXTO, 0.08))
				continue
			var b := float(u[i][0])
			var m := float(u[i][1])
			draw_rect(Rect2(x, y - maxf(b * sube, 2.0), paso - 12, maxf(b * sube, 2.0)), c)
			draw_rect(Rect2(x, y + 2, paso - 12, m * baja), Color(K.ROJO, 0.75))
			if b > 0:
				K.pinta(self, str(int(b)), Vector2(x + (paso - 12) * 0.5, y - b * sube - 6), 14, K.TEXTO, 1, 700, false)
		var nv := DATOS.nivel(q)
		K.pinta(self, "TUS RIVALES", Vector2(30, size.y - 58), 15, K.SUAVE, 0, 700, false)
		K.pinta(self, "Nivel %d de 10" % nv, Vector2(30, size.y - 30), 24, K.TEXTO, 0, 800, false)
		K.pinta(self, "Sale de estas partidas. Cada uno varía: los", Vector2(220, size.y - 50), 15, K.SUAVE, 0, 500, false)
		K.pinta(self, "hay bastante peores y bastante mejores.", Vector2(220, size.y - 30), 15, K.SUAVE, 0, 500, false)
