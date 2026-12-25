extends RefCounted
## DIBUJO DE UN CARGADOR (sin imágenes): la forma dice de qué arma es —recto de pistola, largo de subfusil, curvo de fusil, muy curvo de 7,62×39, cajita de
## francotirador, tambor, cartuchera de escopeta, cargador rápido de revólver—, la bala de arriba tiene el color de su tipo y la ranura muestra cuántas quedan.
## Sin class_name (paquete de código).

const CARG := preload("res://systems/inventory/cargadores.gd")
const PUNTA := {"std": Color("b8743a"), "hp": Color("8f979e"), "fl": Color("5fb56a"), "tr": Color("d8452f"), "in": Color("4a86d8"), "ap": Color("23262b")}
const LATON := Color("d6a64a")

## [ancho/alto, curva, alto] según la familia.
static func _forma(cal: String, k: String, cabe: int) -> Array:
	match k:
		"p": return [0.30, 0.0, 0.86] if cabe < 25 else [0.24, 0.0, 0.98]
		"s": return [0.24, 0.05, 0.98]
		"m": return [0.62, 0.0, 0.62]
	if cal == "762x39":
		return [0.36, 0.30, 0.95]
	if cal in ["762x51", "308"]:
		return [0.46, 0.05, 0.78]
	return [0.36, 0.13, 0.92]

static func pinta(ci: CanvasItem, r: Rect2, id: String, n: int, al := 1.0) -> void:
	var cal := id.get_slice(":", 1)
	var k := id.get_slice(":", 2)
	var t := CARG.tipo(id)
	var cabe := maxi(CARG.cabe(CARG.fam(id)), 1)
	var lleno := clampf(float(n) / cabe, 0.0, 1.0)
	if k == "e":
		_cartuchera(ci, r, preload("res://systems/actor/piezas.gd").COLOR_12.get(t, Color.RED), lleno, al)
	elif k == "p" and cabe <= 6:
		_rapido(ci, r, PUNTA.get(t, LATON), n, al)
	else:
		_caja(ci, r, _forma(cal, k, cabe), PUNTA.get(t, LATON), lleno, al, k == "f" and cabe >= 50)

static func _caja(ci: CanvasItem, r: Rect2, f: Array, punta: Color, lleno: float, al: float, tambor: bool) -> void:
	var h: float = r.size.y * float(f[2]) * 0.86
	var w: float = h * float(f[0])
	var curva: float = h * float(f[1])
	if w + curva > r.size.x * 0.92:
		var e := r.size.x * 0.92 / (w + curva)
		h *= e
		w *= e
		curva *= e
	var o := r.get_center() + Vector2(-w * 0.5 - curva * 0.5, -h * 0.5 + h * 0.07)
	var g := maxf(w * 0.05, 1.0)
	# la primera bala, asomada
	var by := o.y - h * 0.02
	var bw := w * 0.86
	var bh := h * 0.075
	ci.draw_rect(Rect2(o.x + w * 0.05, by - bh, bw * 0.62, bh), Color(LATON, al) if lleno > 0.0 else Color(0, 0, 0, 0.0))
	if lleno > 0.0:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(o.x + w * 0.05 + bw * 0.62, by - bh), Vector2(o.x + w * 0.05 + bw * 0.88, by - bh * 0.88), Vector2(o.x + w * 0.05 + bw, by - bh * 0.5),
			Vector2(o.x + w * 0.05 + bw * 0.88, by - bh * 0.12), Vector2(o.x + w * 0.05 + bw * 0.62, by)]), Color(punta.lightened(0.12), al))
	# el cuerpo, en tajadas para que doble
	var N := 7
	var iz := PackedVector2Array()
	var de := PackedVector2Array()
	for i in N + 1:
		var q := float(i) / N
		var x := o.x + curva * q * q
		var y := o.y + h * q * (0.55 if tambor else 1.0)
		iz.append(Vector2(x, y))
		de.append(Vector2(x + w, y + (w * 0.10 * q if curva > 0.0 else 0.0)))
	var claro := Color(0.40, 0.44, 0.49, al)
	var medio := Color(0.25, 0.28, 0.32, al)
	var osc := Color(0.13, 0.15, 0.18, al)
	for i in N:
		var a := iz[i].lerp(de[i], 0.30)
		var b := iz[i + 1].lerp(de[i + 1], 0.30)
		ci.draw_polygon(PackedVector2Array([iz[i], a, b, iz[i + 1]]), PackedColorArray([medio, claro, claro, medio]))
		ci.draw_polygon(PackedVector2Array([a, de[i], de[i + 1], b]), PackedColorArray([claro, osc, osc, claro]))
	for q2 in [0.28, 0.72]:                                    # nervios
		var l := PackedVector2Array()
		for i in N + 1:
			if i > 0:
				l.append(iz[i].lerp(de[i], q2))
		ci.draw_polyline(l, Color(0.10, 0.12, 0.14, al * 0.8), g)
	# la ranura: cuántas quedan
	for i in 6:
		var q3 := 0.16 + 0.115 * i
		if not tambor and 1.0 - float(i) / 6.0 <= lleno + 0.02:
			var c := o + Vector2(curva * q3 * q3 + w * 0.5, h * q3)
			ci.draw_rect(Rect2(c - Vector2(w * 0.13, h * 0.030), Vector2(w * 0.26, h * 0.060)), Color(LATON, al))
	if tambor:
		var c2 := iz[N].lerp(de[N], 0.5) + Vector2(0, h * 0.16)
		var ra := h * 0.29
		ci.draw_circle(c2, ra, osc)
		ci.draw_circle(c2, ra * 0.88, medio)
		ci.draw_arc(c2, ra * 0.70, -PI * 0.5, -PI * 0.5 + TAU * lleno, 24, Color(LATON, al), maxf(ra * 0.13, 1.5))
		ci.draw_circle(c2, ra * 0.32, claro)
		ci.draw_circle(c2, ra * 0.16, osc)
	else:                                                      # la base
		var p := iz[N]
		var u := de[N]
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.05, 0), u + Vector2(w * 0.05, 0), u + Vector2(w * 0.04, h * 0.055), p + Vector2(-w * 0.04, h * 0.055)]), Color(0.33, 0.36, 0.41, al))

static func _cartuchera(ci: CanvasItem, r: Rect2, c: Color, lleno: float, al: float) -> void:
	var n := 5
	var w := minf(r.size.x * 0.80 / n, r.size.y * 0.17)
	var h := r.size.y * 0.66
	var o := r.get_center() - Vector2(w * n * 0.5, h * 0.5)
	for i in n:
		var a := al if float(i) / n < lleno else al * 0.18
		ci.draw_rect(Rect2(o.x + i * w + w * 0.08, o.y, w * 0.84, h * 0.72), Color(c, a))
		ci.draw_rect(Rect2(o.x + i * w + w * 0.18, o.y, w * 0.16, h * 0.72), Color(c.lightened(0.35), a))
		ci.draw_rect(Rect2(o.x + i * w + w * 0.04, o.y + h * 0.72, w * 0.92, h * 0.28), Color(LATON, a))
	ci.draw_rect(Rect2(o.x - w * 0.2, o.y + h * 0.36, w * (n + 0.4), h * 0.20), Color(0.24, 0.25, 0.21, al))

static func _rapido(ci: CanvasItem, r: Rect2, punta: Color, n: int, al: float) -> void:
	var c := r.get_center()
	var ra := minf(r.size.x, r.size.y) * 0.38
	ci.draw_circle(c, ra, Color(0.13, 0.15, 0.18, al))
	ci.draw_circle(c, ra * 0.92, Color(0.25, 0.28, 0.32, al))
	for i in 6:
		var p := c + Vector2.from_angle(TAU * i / 6.0 - PI * 0.5) * ra * 0.60
		ci.draw_circle(p, ra * 0.25, Color(0.09, 0.10, 0.12, al))
		if i < n:
			ci.draw_circle(p, ra * 0.22, Color(LATON, al))
			ci.draw_circle(p, ra * 0.13, Color(punta.lightened(0.12), al))
	ci.draw_circle(c, ra * 0.20, Color(0.40, 0.44, 0.49, al))
