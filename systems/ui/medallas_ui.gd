extends Control
## MEDALLAS en pantalla (partidas rápidas): cada baja agrega la suya abajo, arriba de la vida y las balas; la última sale más grande y a los 4 s sin otra baja se van solas.
## Un renglón dice a quién bajaste. Todo sale de una sola imagen (un dibujo de la placa) y sólo se redibuja mientras se ven. Qué medalla toca: systems/modes/medallas.gd.
## `Vitrina` es el cuadro TUS MEDALLAS del final de la partida. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const MED := preload("res://systems/modes/medallas.gd")
const ALTO := 95.0                       ## las que ya estaban
const PASO := 79.0
const ULTIMA := 1.3                      ## la más nueva, cuánto más grande
const VEN := 5                           ## a la vista; las más viejas quedan en un «+N»
const SALE := 0.35

var bajo := false                        ## apuntando por la mira o recién eliminado (está el cartel de quién fue): todas chicas y más abajo
var _fila: Array = []                    ## {id, x, s, t}
var _cola: Array = []
var _prox := 0.0
var _queda := 0.0
var _partes: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	MED.lamina()                                 # se carga al entrar, no en la primera baja
	_apaga()

func _apaga() -> void:
	_fila.clear()
	_partes = []
	visible = false
	set_process(false)

func suma(q: Dictionary) -> void:
	_cola.append(q)
	visible = true
	set_process(true)

func _process(dt: float) -> void:
	_prox -= dt
	if not _cola.is_empty() and _prox <= 0.0:                # varias en el mismo instante (una granada): entran de a una
		var q: Dictionary = _cola.pop_front()
		if int(q.tanda) == 1:
			_fila.clear()
		_fila.append({"id": q.id, "x": NAN, "s": ULTIMA, "t": 0.0})
		_partes = q.partes
		_queda = MED.TANDA + SALE
		_prox = 0.14
	_queda -= dt
	if _queda <= 0.0 and _cola.is_empty():
		_apaga()
		return
	var n := _fila.size()
	var ven := mini(n, VEN)
	var ult := 1.0 if bajo else ULTIMA
	var extra := PASO * (ult - 1.0)
	var x := -(PASO * (ven - 1) + extra) * 0.5
	var k := 1.0 - exp(-dt * 16.0)
	for i in n:
		var m: Dictionary = _fila[i]
		m.t += dt
		var va := x + PASO * maxi(i - (n - ven), 0) + (extra * 0.5 + 4.0 if i == n - 1 and n > 1 else 0.0) + (extra * 0.5 if n == 1 else 0.0)
		m.x = va if is_nan(m.x) else lerpf(m.x, va, k)
		m.s = lerpf(m.s, ult if i == n - 1 else 1.0, k)
	queue_redraw()

func _draw() -> void:
	if _fila.is_empty():
		return
	var al := clampf(_queda / SALE, 0.0, 1.0)
	var c := Vector2(size.x * 0.5, size.y - (102.0 if bajo else 120.0) + (1.0 - al) * 10.0)
	var n := _fila.size()
	for i in range(maxi(n - VEN - 1, 0), n):
		var m: Dictionary = _fila[i]
		var a := al
		if i < n - VEN:                                        # la que se va para adentro del número
			a *= clampf(1.0 - _fila[n - 1].t * 6.0, 0.0, 1.0)
			if a <= 0.0:
				continue
		var e := clampf(m.t / 0.22, 0.0, 1.0)
		var luz := 1.0 + 1.3 * (1.0 - e)                       # entra grande y con un destello
		MED.dibuja(self, m.id, c + Vector2(m.x, 0), ALTO * m.s * (1.0 + 0.7 * pow(1.0 - e, 3.0)), Color(luz, luz, luz, a * clampf(m.t / 0.08, 0.0, 1.0)))
	if n > VEN:
		K.pinta(self, "+%d" % (n - VEN), c + Vector2(_fila[n - VEN].x - 58.0, -36), 24, Color(K.TEXTO, al), 1, 800)
	var f := K.letra(600)
	var fn := K.letra(800)
	var w := 0.0
	for q in _partes:
		w += (fn if q[1] == 1 else f).get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var o := c + Vector2(-w * 0.5, 27)
	for q in _partes:
		o.x += K.pinta(self, q[0], o, 22, Color([K.TEXTO, K.FUERTE, K.ROJO][q[1]], al), 0, 800 if q[1] == 1 else 600)

# ------------------------------------------------------------------------------------------------ final de la partida

## TUS MEDALLAS: las tres mejores adelante, el resto contado y los números de la partida.
class Vitrina extends Control:
	var r := {}                              ## resultado de partida.gd
	var _t := 0.0
	var _ids: Array = []
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_ids = (r.get("medallas", {}) as Dictionary).keys()
		_ids.sort_custom(MED.antes)
	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()
		if _t > 1.2:
			set_process(false)
	func _draw() -> void:
		var cx := size.x * 0.5
		K.pinta(self, "TUS MEDALLAS", Vector2(cx, 16), 15, K.SUAVE, 1, 500, false)
		var m: Dictionary = r.get("medallas", {})
		if _ids.is_empty():
			K.pinta(self, "Esta vez, ninguna.", Vector2(cx, 130), 24, K.SUAVE, 1, 500, false)
		var top := _ids.slice(0, 3)
		var lugar: Array = [[0.0], [-86.0, 86.0], [0.0, -166.0, 166.0]][maxi(top.size(), 1) - 1]
		for i in top.size():
			var e := clampf((_t - 0.1 - 0.16 * i) / 0.24, 0.0, 1.0)
			var alto := 214.0 if i == 0 and top.size() != 2 else 158.0
			var pie := Vector2(cx + lugar[i], 246)
			var luz := 1.0 + 1.2 * (1.0 - e)
			MED.dibuja(self, top[i], pie, alto * (1.0 + 0.5 * pow(1.0 - e, 3.0)), Color(luz, luz, luz, minf(e * 2.0, 1.0)))
			K.pinta(self, "×%d" % int(m[top[i]]), pie + Vector2(0, 26), 23, Color(K.TEXTO, e), 1, 700, false)
		var resto := _ids.slice(3)
		var por := 6 if resto.size() <= 12 else 7
		var al := clampf((_t - 0.6) / 0.3, 0.0, 1.0)
		var y := 292.0
		for i in range(0, resto.size(), por):
			var f := resto.slice(i, i + por)
			for j in f.size():
				var x := cx + (j - (f.size() - 1) * 0.5) * (540.0 / por)
				MED.dibuja(self, f[j], Vector2(x - 15, y + 66), 66, Color(1, 1, 1, al))
				K.pinta(self, "×%d" % int(m[f[j]]), Vector2(x + 15, y + 42), 19, Color(K.TEXTO, al), 0, 700, false)
			y += 72.0
		y = size.y - 70.0
		K.bloque(self, Rect2(0, y, size.x, 1), K.LINEA)
		var d := [["BAJAS", str(int(r.get("bajas", 0)))], ["A LA CABEZA", str(int(r.get("cabezas", 0)))], ["MEJOR RACHA", str(int(r.get("racha", 0)))], ["DAÑO", _miles(int(r.get("dano", 0)))]]
		for i in d.size():
			var x := size.x * (i + 0.5) / d.size()
			K.pinta(self, d[i][0], Vector2(x, y + 26), 15, K.SUAVE, 1, 500, false)
			K.pinta(self, d[i][1], Vector2(x, y + 60), 30, K.TEXTO, 1, 700, false)
	static func _miles(n: int) -> String:
		return str(n) if n < 1000 else "%d.%03d" % [n / 1000, n % 1000]
