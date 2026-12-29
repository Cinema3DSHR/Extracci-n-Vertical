extends RefCounted
## DIBUJO DE UN CARGADOR (sin imágenes): la forma dice de qué arma es —recto de pistola, largo de subfusil, curvo de fusil, muy curvo de 7,62×39, cajita de
## francotirador, tambor, cartuchera de escopeta, cargador rápido de revólver—, la bala de arriba tiene el color de su tipo y la ranura muestra cuántas quedan.
## Sin class_name (paquete de código).

const CARG := preload("res://systems/inventory/cargadores.gd")
const K := preload("res://systems/ui/kit_ui.gd")
const PUNTA := {"std": Color("b8743a"), "hp": Color("8f979e"), "fl": Color("5fb56a"), "tr": Color("d8452f"), "in": Color("4a86d8"), "ap": Color("23262b")}
const LATON := Color("d6a64a")

## De qué está hecho, según la familia: [ancho/alto, curva, alto, color, relieve de las costillas ("largo" | "agujeros" | "placa" | "cruz")].
static func _forma(cal: String, k: String, cabe: int) -> Array:
	if k.begins_with("p") and k != "p90":
		k = "p"
	elif k.begins_with("m"):
		k = "m"
	match k:
		"p90": return [0.24, 0.0, 0.98, Color(0.46, 0.44, 0.38), "largo"]
		"sg": return [0.52, 0.06, 0.92, Color(0.30, 0.32, 0.33), "cruz"]
		"p", "1911", "deagle": return [0.34, 0.0, 0.84, Color(0.40, 0.43, 0.47), "agujeros"] if cabe < 25 else [0.27, 0.0, 0.98, Color(0.40, 0.43, 0.47), "agujeros"]
		"s": return [0.27, 0.05, 0.98, Color(0.34, 0.37, 0.41), "largo"]
		"m": return [0.70, 0.0, 0.62, Color(0.36, 0.38, 0.40), "placa"]
	if cal == "762x39":
		return [0.38, 0.32, 0.95, Color(0.43, 0.40, 0.37), "largo"]
	if cal in ["762x51", "308"]:
		return [0.50, 0.04, 0.80, Color(0.38, 0.40, 0.36), "cruz"]
	return [0.40, 0.13, 0.93, Color(0.38, 0.42, 0.47), "placa"]

static func pinta(ci: CanvasItem, r: Rect2, id: String, n: int, al := 1.0) -> void:
	var cal := id.get_slice(":", 1)
	var k := id.get_slice(":", 2)
	var t := CARG.tipo(id)
	var cabe := maxi(CARG.cabe(id), 1)
	var l := CARG.letra(id)                                    # el tamaño se ve: el ampliado es más largo, el de tirador lleva su aro y el tambor es otra cosa
	var tambor := l == "t"
	var lleno := clampf(float(n) / cabe, 0.0, 1.0)
	var ft := _foto("tambor" if tambor else k)
	var b := "%s_%s" % [cal, t]
	var rb := recorte(b)
	if n > 0 and k != "e" and rb.size.y > 0.0:                  # la bala que tiene adentro, la de verdad, parada al costado
		var pro := rb.size.x / rb.size.y
		var alto := minf(r.size.y * 0.86, r.size.x * 0.27 / pro)
		var aire := maxf(r.size.y * 0.05, 2.0)
		var cw := minf(r.size.x - alto * pro - aire, r.size.y * 0.80)
		var x := r.get_center().x - (alto * pro + aire + cw) * 0.5
		ci.draw_rect(Rect2(x - aire * 0.5, r.get_center().y - alto * 0.5 - 1.0, alto * pro + aire, alto + 2.0), Color(0.75, 0.82, 0.90, 0.20 * al))      # fondo claro: la punta negra se tiene que ver
		ci.draw_texture_rect_region(_lam, Rect2(x, r.get_center().y - alto * 0.5, alto * pro, alto), rb, Color(1, 1, 1, al))
		r = Rect2(x + alto * pro + aire, r.position.y, cw, r.size.y)
	var rr := r
	if CARG.fisico(id) and not tambor:
		rr = Rect2(r.position + r.size * Vector2(0.06, 0.09 if l != "a" else 0.0), r.size * Vector2(0.88, 0.82 if l != "a" else 1.0))
	if ft != null:
		_con_foto(ci, rr, ft, b, lleno, al, 1.24 if l == "a" else 1.0)
	elif k == "e":
		_cartuchera(ci, r, b, lleno, al)
	elif k == "r":
		_rapido(ci, r, PUNTA.get(t, LATON), n, al)
	else:
		_caja(ci, rr, _forma(cal, k, cabe), b, lleno, al, tambor)
	if l == "r":
		ci.draw_arc(Vector2(rr.get_center().x, rr.end.y), maxf(r.size.y * 0.075, 2.5), 0.0, PI, 10, Color(K.FUERTE, al), maxf(r.size.y * 0.03, 1.5))

## El cargador de verdad de esa arma, de costado (tools/objetos/fotos_cargadores.py). null si no hay: las pistolas, los de tirador y la P90 se dibujan.
static var _fotos := {}
static func _foto(k: String) -> Texture2D:
	if not _fotos.has(k):
		var q := "res://assets/equipo/cg_%s.webp" % k
		_fotos[k] = load(q) if ResourceLoader.exists(q) else null
	return _fotos[k]

## La lámina con una bala parada de cada calibre y tipo, sacada del modelo 3D (tools/objetos/iconos.gd › paradas), y el recorte de la que se pide.
static var _lam: Texture2D
static var _rec := {}
static func recorte(b: String) -> Rect2:
	if _rec.is_empty():
		_lam = load("res://assets/equipo/balas.webp")
		_rec = JSON.parse_string(FileAccess.get_file_as_string("res://data/balas.json"))
	var q: Array = _rec.get(b, [0, 0, 0, 0])
	return Rect2(q[0], q[1], q[2], q[3])
static func _con_foto(ci: CanvasItem, r: Rect2, ft: Texture2D, b: String, lleno: float, al: float, largo := 1.0) -> void:
	var gb := r.size.y * 0.11
	var lb := gb * 3.5
	var ta := ft.get_size()
	var e := minf((r.size.y * 0.94 - gb) / (ta.y * largo), r.size.x * 0.88 / ta.x)
	ta *= e
	ta.y *= largo
	lb = clampf(lb, ta.x * 0.7, r.size.x * 0.80)
	var o := Vector2(r.get_center().x - maxf(ta.x, lb) * 0.5, r.get_center().y - (ta.y + gb) * 0.5 + gb)
	if lleno > 0.0:
		bala(ci, o + Vector2(0, -gb * 0.42), lb, b, al)
	ci.draw_texture_rect(ft, Rect2(o, ta), false, Color(1, 1, 1, al if lleno > 0.0 else al * 0.62))      # vacío, apagado y sin bala

## Esa misma bala, acostada con la punta hacia adelante: la de arriba del cargador. `o` = la mitad del culote.
static func bala(ci: CanvasItem, o: Vector2, l: float, b: String, al := 1.0) -> void:
	var rb := recorte(b)
	if rb.size.y <= 0.0:
		return
	var g := l * rb.size.x / rb.size.y
	ci.draw_set_transform(o + Vector2(l * 0.5, 0), PI * 0.5)
	ci.draw_texture_rect_region(_lam, Rect2(-g * 0.5, -l * 0.5, g, l), rb, Color(1, 1, 1, al))
	ci.draw_set_transform(Vector2.ZERO)

static func _caja(ci: CanvasItem, r: Rect2, f: Array, cual: String, lleno: float, al: float, tambor: bool) -> void:
	var h: float = r.size.y * float(f[2]) * 0.80
	var w: float = h * float(f[0])
	var curva: float = h * (0.0 if tambor else float(f[1]))
	var e := minf(1.0, r.size.x * 0.88 / (maxf(w, h * 0.66) if tambor else w * 1.12 + curva))
	h *= e
	w *= e
	curva *= e
	var gb := h * 0.105                                        # grueso de la bala: se tiene que ver de qué tipo es
	var o := r.get_center() + Vector2(-w * 0.5 - curva * 0.42, -h * 0.5 + gb * 0.9)
	var g := maxf(w * 0.05, 1.0)
	var base: Color = f[3]
	var claro := Color(base.lightened(0.16), al)
	var medio := Color(base.darkened(0.30), al)
	var osc := Color(base.darkened(0.62), al)
	var filo := Color(0.04, 0.05, 0.06, al)
	# las dos de arriba, asomadas entre los labios
	if lleno > 0.0:
		if lleno > 0.08:
			bala(ci, o + Vector2(w * 0.05, gb * 0.12), w * 0.98, cual, al)
		bala(ci, o + Vector2(w * 0.02, -gb * 0.62), w * 1.06, cual, al)
	# el cuerpo, en tajadas para que doble
	var N := 9
	var hc := h * (0.40 if tambor else 1.0)
	var iz := PackedVector2Array()
	var de := PackedVector2Array()
	for i in N + 1:
		var q := float(i) / N
		var ab := w * 0.16 * q * q if tambor else 0.0          # la torre del tambor se abre hacia abajo
		var x := o.x + curva * q * q
		var y := o.y + hc * q
		iz.append(Vector2(x - ab, y))
		de.append(Vector2(x + w + ab, y - w * 0.30 * float(f[1]) / 0.32 * q if curva > 0.0 else y))
	if curva > 0.0:                                            # la punta de adelante de los curvos queda más arriba
		for i in N + 1:
			de[i].y += (o.y + hc * float(i) / N - de[i].y) * 0.35
	var c2 := Vector2(o.x + w * 0.5, o.y + h * 0.66)
	var ra := h * 0.35
	if tambor:
		ci.draw_circle(c2, ra * 1.03, filo)
	var cont := iz.duplicate()
	for i in range(N, -1, -1):
		cont.append(de[i])
	cont.append(iz[0])
	for i in N:
		var a := iz[i].lerp(de[i], 0.34)
		var b := iz[i + 1].lerp(de[i + 1], 0.34)
		ci.draw_polygon(PackedVector2Array([iz[i], a, b, iz[i + 1]]), PackedColorArray([medio, claro, claro, medio]))
		ci.draw_polygon(PackedVector2Array([a, de[i], de[i + 1], b]), PackedColorArray([claro, osc, osc, claro]))
	ci.draw_polyline(cont, filo, g)
	ci.draw_line(iz[0].lerp(iz[1], 0.5) + Vector2(g, 0), de[0].lerp(de[1], 0.5) - Vector2(g, 0), Color(claro.lightened(0.25), al * 0.8), g * 0.7)
	if tambor:
		ci.draw_circle(c2, ra * 0.97, medio)
		ci.draw_arc(c2, ra * 0.93, PI * 0.9, PI * 1.75, 20, Color(claro, al * 0.9), g * 0.8)
		for i in 12:
			var d := Vector2.from_angle(TAU * i / 12.0)
			ci.draw_line(c2 + d * ra * 0.50, c2 + d * ra * 0.64, osc, g * 1.2)
		ci.draw_arc(c2, ra * 0.78, 0.0, TAU, 28, Color(0, 0, 0, al * 0.45), maxf(ra * 0.13, 1.5))
		if lleno > 0.0:
			ci.draw_arc(c2, ra * 0.78, -PI * 0.5, -PI * 0.5 + TAU * lleno, 28, Color(LATON, al), maxf(ra * 0.12, 1.5))
		ci.draw_circle(c2, ra * 0.36, osc)
		ci.draw_circle(c2, ra * 0.31, claro)
		ci.draw_circle(c2, ra * 0.16, medio)
		return
	var en := func(u: float, v: float) -> Vector2:            # un punto del costado: u de atrás a adelante, v de arriba a abajo
		var t := v * N
		var i := mini(int(t), N - 1)
		return iz[i].lerp(iz[i + 1], t - i).lerp(de[i].lerp(de[i + 1], t - i), u)
	var trazo := func(u: float, v0: float, v1: float, co: Color, gr: float) -> void:
		var l := PackedVector2Array()
		for i in 7:
			l.append(en.call(u, lerpf(v0, v1, i / 6.0)))
		ci.draw_polyline(l, co, gr)
	match str(f[4]):
		"largo":
			for u in [0.24, 0.76]:
				trazo.call(u, 0.20, 0.92, Color(osc, al), g * 1.5)
				trazo.call(u + 0.05, 0.20, 0.92, Color(claro.lightened(0.18), al * 0.8), g * 0.7)
		"placa":
			for u in [0.20, 0.80]:
				trazo.call(u, 0.34, 0.92, Color(osc, al), g * 1.3)
			ci.draw_polyline(PackedVector2Array([en.call(0.20, 0.34), en.call(0.32, 0.26), en.call(0.68, 0.26), en.call(0.80, 0.34)]), Color(osc, al), g * 1.3)
		"cruz":
			for v in [0.24, 0.42, 0.60, 0.78]:
				ci.draw_line(en.call(0.12, v), en.call(0.88, v), Color(osc, al), g * 1.3)
				ci.draw_line(en.call(0.12, v + 0.03), en.call(0.88, v + 0.03), Color(claro.lightened(0.12), al * 0.6), g * 0.7)
	# la ranura del medio: cuántas quedan
	var n := 7
	for i in n:
		var c: Vector2 = en.call(0.5, 0.20 + 0.70 * i / float(n - 1) * 0.98)
		var t := Vector2(w * 0.26, h * 0.048)
		ci.draw_rect(Rect2(c - t * 0.5 - Vector2.ONE * g * 0.4, t + Vector2.ONE * g * 0.8), Color(0.05, 0.06, 0.07, al))
		if 1.0 - float(i) / n <= lleno + 0.02:
			ci.draw_rect(Rect2(c - t * 0.5, t), Color(LATON, al))
			ci.draw_rect(Rect2(c - t * 0.5, Vector2(t.x, t.y * 0.35)), Color(LATON.lightened(0.35), al))
	# la base
	var p := iz[N]
	var u2 := de[N]
	var bs := PackedVector2Array([p + Vector2(-w * 0.07, -g * 0.5), u2 + Vector2(w * 0.07, -g * 0.5), u2 + Vector2(w * 0.05, h * 0.060), p + Vector2(-w * 0.05, h * 0.060)])
	ci.draw_colored_polygon(bs, Color(base.darkened(0.45), al))
	ci.draw_line(bs[0], bs[1], Color(claro.lightened(0.1), al), g * 0.8)

static func _cartuchera(ci: CanvasItem, r: Rect2, b: String, lleno: float, al: float) -> void:
	var n := 5
	var rb := recorte(b)
	var h := minf(r.size.y * 0.72, r.size.x * 0.88 / n / maxf(rb.size.x / maxf(rb.size.y, 1.0), 0.1))
	var w := h * rb.size.x / maxf(rb.size.y, 1.0) * 1.06
	var o := r.get_center() - Vector2(w * n * 0.5, h * 0.5)
	for i in n:
		ci.draw_texture_rect_region(_lam, Rect2(o.x + i * w, o.y, w / 1.06, h), rb, Color(1, 1, 1, al if float(i) / n < lleno else al * 0.18))
	ci.draw_rect(Rect2(o.x - w * 0.2, o.y + h * 0.42, w * (n + 0.4), h * 0.20), Color(0.24, 0.25, 0.21, al))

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
