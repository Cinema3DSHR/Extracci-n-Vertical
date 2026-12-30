extends Control
## EL INFORME DE MUERTE en la pantalla del final (los datos: systems/modes/informe.gd): quién y con qué, desde dónde, los golpes en orden, cómo quedó cada placa y qué hacer distinto.
## Un solo dibujo. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
var r := {}                         ## resultado de la partida (con r.informe)
var clase := ""                     ## cómo juega el que te bajó

func _init(res: Dictionary, ancho: float, c := "") -> void:
	r = res
	clase = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(ancho, 172.0 + maxf((r.informe.golpes as Array).size() * 27.0 + 28.0, 28.0 + (r.informe.piezas as Array).size() * 27.0) + 62.0)

func _draw() -> void:
	var o: Dictionary = r.informe
	var w := size.x
	# ---- quién
	draw_rect(Rect2(0, 0, w, 162), Color(K.NOCHE, 0.84))
	draw_rect(Rect2(0, 0, 5, 162), K.ROJO)
	var por := str(r.por)
	var solo := {"fall": "TE CAÍSTE", "bleed": "TE DESANGRASTE", "blast": "TE AGARRÓ UNA EXPLOSIÓN", "fire": "TE QUEMASTE"}
	K.pinta(self, "TE BAJÓ" if por != "" else "NADIE MÁS TUVO LA CULPA", Vector2(22, 28), 15, K.SUAVE, 0, 700, false)
	var x := 22.0 + K.pinta(self, por.to_upper() if por != "" else str(solo.get(o.tipo, "CAÍSTE")), Vector2(22, 66), 40, K.TEXTO, 0, 800, false)
	if por != "" and clase != "":
		K.pinta(self, clase, Vector2(x + 14, 64), 17, K.ROJO, 0, 600, false)
	var arma := str(r.arma)
	if por != "" and arma != "":
		var t := K.arma(arma)
		if t != null:
			var e := minf(230.0 / t.get_width(), 84.0 / t.get_height())
			var ts := t.get_size() * e
			draw_texture_rect(t, Rect2(Vector2(w - 24 - ts.x, 14 + (84 - ts.y) * 0.5), ts), false)
		K.pinta(self, str(Firearm.all_stats().get(arma, {}).get("name", "")) + (" · " + str(o.bala) if o.bala != "" else ""), Vector2(w - 24, 118), 17, K.TEXTO, 2, 600, false)
	var d := []
	if o.zona != "" and o.tipo != "bleed":
		d.append("EN " + ("LA " if o.zona in ["CABEZA", "PIERNA", "MANO"] else "EL ") + str(o.zona))
	if por != "" and int(o.d) > 0:
		d.append("A %d m" % int(o.d))
	for k in ["lado", "alto"]:
		if o[k] != "":
			d.append(str(o[k]).to_upper())
	if o.tipo == "bleed" and por != "":
		d.push_front("POR LA SANGRE QUE PERDISTE")
	x = 22.0
	for t in d:
		var a: float = K.letra(700).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20.0
		draw_rect(Rect2(x, 80, a, 26), Color(K.ROJO, 0.22))
		K.pinta(self, t, Vector2(x + 10, 99), 16, K.TEXTO, 0, 700, false)
		x += a + 7.0
	var q := []
	if por != "" and int(o.le_quedaba) >= 0:
		q.append("Le quedaba %d %% de vida" % int(o.le_quedaba) if int(o.le_quedaba) > 0 else "Vos también lo bajaste")
	if float(o.seg) > 0.0:
		q.append("La pelea duró %s s" % str(o.seg).replace(".", ","))
	var ri: Dictionary = r.get("rival", {})                         # los rivales son siempre los mismos (systems/ai/padron.gd): si ya se cruzaron, se dice
	if int(ri.get("te", 0)) > 1:
		q.append("Ya te bajó %d veces" % int(ri.te))
	if int(ri.get("lo", 0)) > 0:
		q.append("Vos lo habías bajado %d" % int(ri.lo) if int(ri.lo) > 1 else "Vos ya lo habías bajado")
	K.pinta(self, "   ·   ".join(q), Vector2(22, 138), 18, K.SUAVE, 0, 500, false)
	# ---- los golpes, en orden, y cómo quedó cada placa
	var y := 172.0
	var m := roundf(w * 0.60)
	var alto := size.y - 172.0 - 62.0
	draw_rect(Rect2(0, y, m - 5, alto), Color(K.NOCHE, 0.72))
	draw_rect(Rect2(m + 5, y, w - m - 5, alto), Color(K.NOCHE, 0.72))
	K.pinta(self, "LO QUE RECIBISTE", Vector2(16, y + 21), 14, K.SUAVE, 0, 700, false)
	K.pinta(self, "TU PROTECCIÓN", Vector2(m + 20, y + 21), 14, K.SUAVE, 0, 700, false)
	var yy := y + 46.0
	for g in o.golpes:
		var c: Color = K.ROJO if g.mortal else (K.VERDE if g.bueno else K.TEXTO)
		K.pinta(self, g.zona, Vector2(16, yy), 17, c, 0, 700, false)
		K.pinta(self, g.paso, Vector2(110, yy), 16, K.SUAVE, 0, 500, false)
		K.pinta(self, "−%d" % int(g.dano), Vector2(m - 20, yy), 18, c, 2, 700, false)
		yy += 27.0
	yy = y + 46.0
	for p in o.piezas:
		K.pinta(self, p[0], Vector2(m + 20, yy), 16, K.TEXTO, 0, 600, false)
		K.pinta(self, p[1], Vector2(w - 16, yy), 16, [K.ROJO, K.FUERTE, K.VERDE][p[2]], 2, 600, false)
		yy += 27.0
	# ---- qué hacer distinto
	if o.consejo != "":
		y = size.y - 54.0
		draw_rect(Rect2(0, y, w, 54), Color(K.FUERTE, 0.12))
		draw_rect(Rect2(0, y, 5, 54), K.FUERTE)
		draw_multiline_string(K.letra(600), Vector2(18, y + (32 if K.letra(600).get_string_size(str(o.consejo), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x < w - 34.0 else 22)), str(o.consejo), HORIZONTAL_ALIGNMENT_LEFT, w - 34.0, 17, 2, K.FUERTE)
