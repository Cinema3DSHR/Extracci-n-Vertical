extends Control
## MARCADOR de la partida: puntos y reloj arriba, zonas con su avance, marcas de objetivo en el mundo, compañeros, mapa chico del piso, quién bajó
## a quién, avisos, pantalla de caído y tabla final. Todo líneas y texto (nada transparente a pantalla completa: la GPU del teléfono manda).
## Lo crea c90_game cuando hay modo. Sin class_name (paquete de código).

signal cerrar(que: String)

const DOT := preload("res://systems/modes/dotacion.gd")
const K := preload("res://systems/ui/kit_ui.gd")
const MEDUI := preload("res://systems/ui/medallas_ui.gd")
var juego
var p                                        ## partida.gd
var _avisos: Array = []                      ## [texto, color, segundos]
var _lista: Array = []                       ## bajas: [quién, col, víctima, col, cabeza, segundos]
var _mapa: Mapita
var _t := 0.0
var _consigna := ["", 0.0]                        ## qué hay que hacer, los primeros segundos: [frase, cuánto le queda]
var _caido := {}                             ## {por, arma, t}
var _final: Control
var _frente: Control                          ## el tren para elegir dónde volver (sólo CONFLICTO)
var _med                                      ## medallas de las bajas (sólo partidas rápidas)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.aviso.connect(func(t: String, c: Color): _avisos = [[t, c, 3.2]])
	p.baja.connect(_baja)
	p.termino.connect(_termino)
	_mapa = Mapita.new()
	_mapa.h = self
	_mapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mapa.clip_contents = true
	add_child(_mapa)
	if p.modo == "conflicto":
		_frente = preload("res://systems/ui/frente_ui.gd").new()
		_frente.p = p
		add_child(_frente)
	_avisos = [[str(p.cfg.n), K.FUERTE, 5.0]]
	_consigna = [str(p.cfg.get("que", "")), 7.0]
	if p.medallas != null:
		_med = MEDUI.new()
		add_child(_med)
		p.medalla.connect(_med.suma)

func _baja(quien, victima, cabeza: bool) -> void:
	var cq: Color = _col(quien) if quien != null else K.SUAVE
	_lista.push_front([quien.nombre if quien != null else "", cq, victima.nombre, _col(victima), cabeza, 5.0, quien == p.yo or victima == p.yo])
	if _lista.size() > 4:
		_lista.pop_back()
	if victima == p.yo:
		_caido = {"por": quien.nombre if quien != null else "la caída", "arma": quien.arma if quien != null and quien != p.yo else "", "q": quien}

func volvio() -> void:
	_caido = {}

func _col(b) -> Color:
	if b == p.yo:
		return K.FUERTE
	return K.AZUL if b.eq == 1 else K.ROJO

func _process(dt: float) -> void:
	_t += dt
	for a in _avisos:
		a[2] -= dt
	for l in _lista:
		l[5] -= dt
	_avisos = _avisos.filter(func(a): return a[2] > 0.0)
	_lista = _lista.filter(func(a): return a[5] > 0.0)
	_consigna[1] -= dt
	if _med:
		juego.hud.alto_carteles(0.795 if not _med.visible else (0.69 if _caido.is_empty() else 0.56))
	queue_redraw()

func _reloj() -> String:
	var s: float = p.tiempo
	if p.modo == "bomba":
		s = p.ronda.get("bt", 0.0) if p.ronda.get("estado") == "plantada" else p.ronda.get("t", 0.0)
	elif p.regla != null:
		s = p.regla.reloj()
	elif p.subita:
		return "SÚBITA"
	return "%d:%02d" % [int(s) / 60, int(s) % 60]

func _draw() -> void:
	if _final:
		return
	var s := size
	var cx := s.x * 0.5
	# ---- marcador de arriba
	if p.modo != "practica":
		K.bloque(self, Rect2(cx - 132, 8, 264, 34), Color(K.NOCHE, 0.62))
		K.bloque(self, Rect2(cx - 132, 41, 92, 2), K.AZUL)
		K.bloque(self, Rect2(cx + 40, 41, 92, 2), K.ROJO)
		K.pinta(self, _reloj(), Vector2(cx, 33), 24, K.TEXTO if (p.regla.reloj() if p.regla != null else p.tiempo) > (30.0 if p.vuelve_solo() else 10.0) else K.ROJO, 1, 600)
		if p.equipos():
			K.pinta(self, str(int(p.puntos[1])), Vector2(cx - 86, 35), 28, K.AZUL, 1, 700)
			K.pinta(self, str(int(p.puntos[2])), Vector2(cx + 86, 35), 28, K.ROJO, 1, 700)
			var ro: Array = p.regla.rotulos() if p.regla != null else []
			if not ro.is_empty():
				K.pinta(self, ro[0], Vector2(cx - 140, 31), 14, K.AZUL, 2, 600)
				K.pinta(self, ro[1], Vector2(cx + 140, 31), 14, K.ROJO, 0, 600)
		else:
			var t: Array = p.tabla()
			K.pinta(self, str(p.valor(p.yo)), Vector2(cx - 86, 35), 28, K.FUERTE, 1, 700)
			var otro = t[0] if t[0] != p.yo else t[1]
			K.pinta(self, str(p.valor(otro)), Vector2(cx + 86, 35), 28, K.ROJO, 1, 700)
	# ---- zonas
	var zs: Array = p.zonas if p.modo in ["conquista", "vagones", "toma", "conflicto"] else p.zonas_vivas()
	var vivas: Array = p.zonas_vivas()
	for i in zs.size():
		var z: Dictionary = zs[i]
		var c := Vector2(cx + (i - (zs.size() - 1) * 0.5) * 40.0, 64)
		_rombo(c, 15.0, z, z in vivas)
	# ---- marcas en el mundo
	var cam: Camera3D = juego.camera
	var pr2: Dictionary = p.colina_proxima()
	if not pr2.is_empty():
		_marca(cam, pr2.c + Vector3(0, 1.9, 0), "", Color(1, 1, 1, 0.75), {}, "reloj")
	if p.regla != null:
		for q in p.regla.marcas():
			if q.get("chica", false):
				_marca_chica(cam, q)
			else:
				_marca(cam, q.p, str(q.get("letra", "")), q.col, {}, str(q.get("icono", "")))
	for z in vivas:
		_marca(cam, z.c + Vector3(0, 1.9, 0), str(z.id), K.AZUL if z.duenio == 1 else (K.ROJO if z.duenio == 2 else K.TEXTO), z)
	if p.modo == "bomba":
		if p.ronda.get("estado") == "plantada":
			_marca(cam, p.ronda.plantada.c + Vector3(0, 1.4, 0), "", K.FUERTE, {}, "bomba")
		else:
			for q in p.sitios():
				_marca(cam, q.c + Vector3(0, 1.6, 0), q.id, K.FUERTE if p.atacan() == 1 else K.AZUL)
	elif p.modo == "maletin":
		var l = p.maletin.get("lleva")
		if l != p.yo:
			_marca(cam, p.maletin.pos + Vector3(0, 2.1 if l != null else 0.9, 0), "", K.FUERTE if l == null else _col(l), {}, "maletin")
		else:
			_marca(cam, p.base(1) + Vector3(0, 1.6, 0), "", K.VERDE, {}, "bandera")
	elif p.modo == "caza" and p.presa != null and p.presa != p.yo and p.presa.vivo:
		_marca(cam, p.presa.pos() + Vector3(0, 2.1, 0), "", K.FUERTE, {}, "mira")
	# ---- compañeros
	var cerca := []
	for b in p.gente:
		if b == p.yo or b.eq != 1 or not b.vivo:
			continue
		var w: Vector3 = b.pos() + Vector3(0, 2.0, 0)
		if cam.is_position_behind(w):
			continue
		var q := cam.unproject_position(w)
		var d: float = w.distance_to(cam.global_position)
		var a := clampf(1.4 - d / 40.0, 0.35, 0.95)
		K.figura(self, "_punta", Rect2(q - Vector2(6, 8), Vector2(12, 9)), Color(K.AZUL, a))
		if d < 16.0:
			cerca.append([b.nombre, q + Vector2(0, -11), Color(K.AZUL, a)])
	for q in cerca:
		K.pinta(self, q[0], q[1], 14, q[2], 1, 500)
	# ---- quién bajó a quién (arriba a la derecha, debajo del mapa)
	var y := 196.0
	for l in _lista:
		var al := clampf(l[5], 0.0, 1.0)
		var x := s.x - 18.0
		var wv := K.letra(600).get_string_size(l[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var wq := K.letra(600).get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		if l[6]:
			K.bloque(self, Rect2(x - wv - wq - 46, y - 16, wv + wq + 54, 22), Color(K.NOCHE, 0.6 * al))
		K.pinta(self, l[2], Vector2(x, y), 16, Color(l[3], al), 2, 600)
		K.pinta_icono(self, "calavera" if l[4] else "fusil", Vector2(x - wv - 18, y - 6), 20, Color(1, 1, 1, al))
		K.pinta(self, l[0], Vector2(x - wv - 36, y), 16, Color(l[1], al), 2, 600)
		y += 24.0
	# ---- avisos
	for a in _avisos:
		var al := clampf(a[2] * 2.0, 0.0, 1.0)
		var w := K.pinta(self, a[0], Vector2(cx, 128), 30, Color(a[1], al), 1, 700)
		K.bloque(self, Rect2(cx - w * 0.5, 136, w, 1.5), Color(a[1], al * 0.7))
	if p.modo == "maletin" and p.maletin.get("lleva") == p.yo:
		K.pinta(self, "LLEVÁS EL MALETÍN · VOLVÉ A TU BASE", Vector2(cx, 96), 18, K.FUERTE, 1, 600)
	elif p.modo == "caza" and p.presa == p.yo:
		K.pinta(self, "SOS LA PRESA · AGUANTÁ", Vector2(cx, 96), 18, K.FUERTE, 1, 600)
	else:
		var fr: Array = p.regla.frase() if p.regla != null else []
		if _consigna[1] > 0.0 and _consigna[0] != "":
			fr = [_consigna[0], K.TEXTO]
		if not fr.is_empty():
			K.pinta(self, fr[0], Vector2(cx, 96), 18, fr[1], 1, 600)
	# ---- barra de tomar / plantar
	var pr := -1.0
	var tx := ""
	for z in vivas:
		if p.en_zona(p.yo, z):
			tx = "EN DISPUTA" if z.pelea else ("ZONA TOMADA" if z.duenio == 1 else "TOMANDO %s" % str(z.n).to_upper())
			pr = clampf(z.prog * 0.5 + 0.5, 0.0, 1.0)
	if p.plantar > 0.0:
		tx = "PLANTANDO" if p.atacan() == 1 else "DESACTIVANDO"
		pr = p.plantar
	elif juego.pide_uso and p.modo == "bomba":
		tx = "MANTENÉ USAR"
		pr = 0.0
	if pr >= 0.0:
		var by := s.y * 0.72
		K.pinta(self, tx, Vector2(cx, by - 8), 18, K.TEXTO, 1, 600)
		K.bloque(self, Rect2(cx - 110, by, 220, 5), Color(0, 0, 0, 0.6))
		K.bloque(self, Rect2(cx - 110, by, 220 * pr, 5), K.AZUL if p.plantar <= 0.0 else K.FUERTE)
	# ---- caído
	if not _caido.is_empty():
		K.bloque(self, Rect2(cx - 190, s.y * 0.60, 380, 84), Color(K.NOCHE, 0.78))
		K.bloque(self, Rect2(cx - 190, s.y * 0.60 - 1, 380, 2), K.ROJO)
		K.pinta(self, "TE BAJÓ %s" % str(_caido.por).to_upper(), Vector2(cx, s.y * 0.60 + 32), 26, K.TEXTO, 1, 700)
		var q2: String = "ESPERÁ LA PRÓXIMA RONDA" if p.modo == "bomba" else "VOLVÉS EN %d" % maxi(int(ceil(p.yo.reaparece_t)), 0)
		if p.regla != null and p.regla.caido() != "":
			q2 = p.regla.caido()
		if str(_caido.arma) != "":
			q2 = "%s   ·   %s" % [str(Firearm.all_stats().get(_caido.arma, {}).get("name", _caido.arma)), q2]
		K.pinta(self, q2, Vector2(cx, s.y * 0.60 + 62), 19, K.SUAVE, 1, 500)
	if _frente:
		_frente.size = Vector2(minf(s.x * 0.8, 1150.0), 168.0)
		_frente.position = Vector2(cx - _frente.size.x * 0.5, s.y * 0.60 - 176.0)
	_mapa.position = Vector2(s.x - 186, 12)
	_mapa.size = Vector2(172, 128)

func _rombo(c: Vector2, r: float, z: Dictionary, viva: bool) -> void:
	var col: Color = K.AZUL if z.duenio == 1 else (K.ROJO if z.duenio == 2 else Color(0.75, 0.8, 0.85))
	var q := Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
	K.figura(self, "_rombo", q, Color(col, 0.78) if z.duenio != 0 else Color(K.NOCHE, 0.6))
	K.figura(self, "_rombo_l", q, Color(col, 1.0 if viva else 0.45))
	if viva and z.duenio == 0 and absf(z.prog) > 0.02:
		K.bloque(self, Rect2(c.x - r, c.y + r + 3, r * 2.0 * absf(z.prog), 3), K.AZUL if z.prog > 0.0 else K.ROJO)
	if z.pelea and fmod(_t, 0.5) < 0.25:
		K.figura(self, "_rombo_l", q.grow(1.5), K.FUERTE)
	K.pinta(self, str(z.id), c + Vector2(0, 6), 17, Color.WHITE if viva else Color(1, 1, 1, 0.6), 1, 700)

## Marca que sólo se ve si está en cuadro, sin pegarse al borde (las chapas: puede haber varias).
func _marca_chica(cam: Camera3D, m: Dictionary) -> void:
	if cam.is_position_behind(m.p):
		return
	var q := cam.unproject_position(m.p)
	var d: float = (m.p as Vector3).distance_to(cam.global_position)
	if d < 7.0:
		return                                                 # de cerca ya se ve la cosa
	K.pinta_icono(self, str(m.icono), q, clampf(46.0 - d, 20.0, 34.0), Color(m.col, clampf(1.6 - d / 26.0, 0.45, 1.0)))

## Marca de un objetivo: donde está, o pegada al borde de la pantalla si queda fuera de cuadro.
func _marca(cam: Camera3D, w: Vector3, letra: String, col: Color, z := {}, icono := "") -> void:
	if absf(cam.to_local(w).z) < 0.01:                         # justo a la altura de los ojos y de costado: no se puede proyectar
		return
	var s := size
	var atras := cam.is_position_behind(w)
	var q := cam.unproject_position(w)
	var m := 70.0
	var dentro := not atras and q.x > m and q.x < s.x - m and q.y > 90.0 and q.y < s.y - 110.0
	if not dentro:
		var c := s * 0.5
		var d := q - c
		if atras:
			d = -d
			if absf(d.y) < 40.0:
				d.y = 200.0
		var k := minf((s.x * 0.5 - m) / maxf(absf(d.x), 1.0), (s.y * 0.5 - 120.0) / maxf(absf(d.y), 1.0))
		q = c + d * k
	var dist: float = w.distance_to(p.yo.pos())
	if not z.is_empty():
		_rombo(q, 14.0, z, true)
	else:
		K.disco(self, q, 15.0, Color(K.NOCHE, 0.6))
		K.aro(self, q, 15.0, col)
		if icono != "":
			K.pinta_icono(self, icono, q, 20, col)
		else:
			K.pinta(self, letra, q + Vector2(0, 6), 17, col, 1, 700)
	if dist > 3.0:
		K.pinta(self, "%d m" % int(dist), q + Vector2(0, 32), 13, Color(1, 1, 1, 0.8), 1, 500)

# ------------------------------------------------------------------------------------------------ final

static func _de_bolsa(id: String) -> String:
	if id.begins_with("ammo:"):
		return "balas " + str(Ammo.data().items.get(id.substr(5), {}).get("name", "")).get_slice(" · ", 1).to_lower().get_slice(" (", 0)
	return {"inj_life": "jeringas", "g_frag": "granadas", "g_smoke": "de humo", "g_stun": "aturdidoras", "g_incendiary": "incendiarias"}.get(id, id)

## Lo que ganó tu especialidad y cómo quedó tu promedio en este modo. También la usa la extracción.
static func lo_tuyo(der: Control, r: Dictionary) -> void:
	var e: Dictionary = r.get("esp", {})
	if e.is_empty():
		return
	var sube: bool = int(e.nivel) > int(e.antes)
	der.add_child(K.texto("%s   +%d XP%s" % [e.n, int(e.gano), "   ·   NIVEL %d" % int(e.nivel) if sube else ""], 20, K.VERDE if sube else K.AZUL, 700))
	var pu := 0
	for lv in r.get("niveles", []):
		pu += HAB.premio(int(lv))
	if pu > 0:
		der.add_child(K.texto("+%s DE HABILIDAD" % HAB.en_puntos(pu).to_upper(), 20, K.FUERTE, 700))
	var q := DATOS.cual(str(r.modo))
	var d := DATOS.de(q)
	der.add_child(K.texto("PROMEDIO %s   ·   %d bajas, %d muertes" % [DATOS.kdr_texto(q), int(d.b), int(d.m)], 18, K.SUAVE, 600))

const DATOS := preload("res://systems/modes/datos.gd")
const HAB := preload("res://systems/actor/habilidades.gd")
func _termino(r: Dictionary) -> void:
	_caido = {}
	_mapa.visible = false
	if _med:
		_med.visible = false
	Sfx.play_ui("cine_win" if r.gano else "nf_corte", -6.0)
	_final = Control.new()
	_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_final.mouse_filter = Control.MOUSE_FILTER_STOP
	juego.hud_layer.add_child(_final)
	juego.hud.visible = false
	var fondo := ColorRect.new()
	fondo.color = Color(K.NOCHE, 0.94)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_final.add_child(fondo)
	var c: Color = K.FUERTE if r.gano else (K.SUAVE if r.empate else K.ROJO)
	var t := K.texto("VICTORIA" if r.gano else ("EMPATE" if r.empate else "DERROTA"), 72, c, 800)
	t.position = Vector2(56, 24)
	_final.add_child(t)
	var sub := K.texto("%s   ·   %s%s" % [str(juego.map.d.nombre), str(p.cfg.n), ("   ·   %d — %d" % [r.p1, r.p2]) if p.equipos() else ("   ·   ganó %s" % str(r.ganador))], 22, K.SUAVE, 500)
	sub.position = Vector2(60, 110)
	_final.add_child(sub)
	var tab := GridContainer.new()
	tab.columns = 5
	tab.position = Vector2(60, 160)
	tab.add_theme_constant_override("h_separation", 34)
	tab.add_theme_constant_override("v_separation", 5)
	_final.add_child(tab)
	var col2 := "EQUIPO" if p.equipos() else ("ARMA" if p.modo == "armas" else ("DE PRESA" if p.modo == "caza" else "PUESTO"))
	for h in ["JUGADOR", col2, "BAJAS", "CAÍDAS", "PUNTOS"]:
		tab.add_child(K.texto(h, 15, K.SUAVE, 500))
	var tb: Array = p.tabla()
	for b in tb:
		var cb := _col(b)
		var v2: String = ("AZUL" if b.eq == 1 else "ROJO") if p.equipos() else (str(p.valor(b)) + (" S" if p.modo == "caza" else "") if p.modo in ["armas", "caza"] else str(tb.find(b) + 1))
		for v in [b.nombre, v2, str(b.bajas), str(b.muertes), str(b.puntos)]:
			tab.add_child(K.texto(v, 20, cb if v == b.nombre else K.TEXTO, 700 if b == p.yo else 500))
	if r.has("medallas"):
		var v := MEDUI.Vitrina.new()
		v.r = r
		v.position = Vector2(size.x - 420 - 30 - 560, 160)
		v.size = Vector2(560, size.y - 160 - 30)
		_final.add_child(v)
	var der := VBoxContainer.new()
	der.position = Vector2(size.x - 420, 160)
	der.custom_minimum_size = Vector2(360, 0)
	der.add_theme_constant_override("separation", 12)
	_final.add_child(der)
	der.add_child(K.texto("+%d XP" % r.xp, 40, K.TEXTO, 700))
	der.add_child(K.texto("+%d créditos" % r.cr, 26, K.FUERTE, 600))
	lo_tuyo(der, r)
	if not r.get("niveles", []).is_empty():
		der.add_child(K.texto("SUBISTE AL NIVEL %d   ·   +%d CR" % [int(r.niveles.back()), int(r.get("premio_nivel", 0))], 20, K.VERDE, 700))
	for q in r.get("contratos", []):
		var l := K.texto("Contrato cumplido: %s   +%d CR" % [str(q.text), int(q.cr)], 18, K.VERDE, 500)
		l.custom_minimum_size = Vector2(360, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		der.add_child(l)
	var g: Dictionary = r.get("gasto", {})
	if not g.is_empty():                                       # lo que se usó y cuánto queda en la bolsa
		var gl := K.texto("GASTASTE  " + " · ".join(g.keys().map(func(id): return "%d %s (te quedan %d)" % [int(g[id]), _de_bolsa(str(id)), DOT.tengo(str(id)) if str(id).begins_with("ammo:") else DOT.hay(str(id))])), 16, K.SUAVE, 500)
		gl.custom_minimum_size = Vector2(360, 0)
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		der.add_child(gl)
	for q in [["OTRA VEZ", "recargar", "otra"], ["CAMBIAR MAPA O MODO", "mapa", "elegir"], ["SALIR AL MENÚ", "salir", "menu"]]:
		var b := Button.new()
		b.text = "  " + q[0]
		b.icon = K.icono(q[1])
		b.add_theme_constant_override("icon_max_width", 26)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(360, 58)
		b.add_theme_font_override("font", K.letra(700))
		b.add_theme_font_size_override("font_size", 22)
		var f: bool = q[2] == "otra"
		b.add_theme_color_override("font_color", K.NOCHE if f else K.TEXTO)
		b.add_theme_color_override("icon_normal_color", K.NOCHE if f else K.TEXTO)
		for e in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(e, K.caja(K.FUERTE if f else Color(K.PIZARRA, 0.95), 2, K.LINEA, 0 if f else 1))
		b.pressed.connect(func(): juego.match_over.emit({"result": q[2], "partida": r}))
		der.add_child(b)

# ------------------------------------------------------------------------------------------------ mapa chico (piso donde estás)

class Mapita extends Control:
	var h
	var _cd := 0.0
	var _piso := PackedFloat32Array()
	const M := 17.0                                        ## metros a cada lado
	func _process(dt: float) -> void:
		_cd -= dt
		if _cd <= 0.0:
			_cd = 0.08
			queue_redraw()
	func _draw() -> void:
		var K2 = h.K
		var yo = h.p.yo
		if yo.a == null or not is_instance_valid(yo.a):
			return
		var c: Vector3 = yo.pos()
		var k := size.x / (M * 2.0)
		var yaw := atan2(yo.a.aim_dir.x, yo.a.aim_dir.y)          # la vista siempre hacia arriba
		var o := size * Vector2(0.5, 0.62)
		K2.bloque(self, Rect2(Vector2.ZERO, size), Color(K2.NOCHE, 0.62))
		draw_set_transform_matrix(Transform2D(-yaw, Vector2(k, k), 0.0, o) * Transform2D(0.0, Vector2(-c.x, -c.z)))
		if h.juego.map.has_method("planta"):                # un pedazo de MERIDIANO: los mismos cuartos y puertas que en la extracción
			preload("res://systems/ui/sentidos_hud.gd").cuartos(self, h.juego.map, c, M)
		for a in h.juego.map.d.pisos:
			if a.get("invis", false) or absf(float(a.y) - c.y) > 1.6:
				continue
			if absf(float(a.x) + float(a.w) * 0.5 - c.x) > M * 1.5 + float(a.w) * 0.5 or absf(float(a.z) + float(a.d) * 0.5 - c.z) > M * 1.5 + float(a.d) * 0.5:
				continue
			K2.bloque(self, Rect2(a.x, a.z, a.w, a.d), Color(0.55, 0.64, 0.74, 0.5))
		for r in h.juego.map.d.rampas:
			var y0 := minf(r.desde[1], r.hasta[1])
			var y1 := maxf(r.desde[1], r.hasta[1])
			if c.y > y0 - 1.0 and c.y < y1 + 1.0:
				K2.bloque(self, Rect2(r.rect[0], r.rect[1], r.rect[2] - r.rect[0], r.rect[3] - r.rect[1]), Color(1.0, 0.66, 0.2, 0.75))
		var cerca := Rect2(c.x - M * 1.3, c.z - M * 1.3, M * 2.6, M * 2.6)
		for w in h.muros(c.y):
			var t: Rect2 = Rect2(w[0], Vector2.ZERO).expand(w[1]).grow(0.08)
			if not cerca.intersects(t):
				continue
			if minf(t.size.x, t.size.y) < 0.3:                 # casi todas son derechas
				K2.bloque(self, t, Color(0.93, 0.95, 0.97, 0.85))
			else:
				draw_line(w[0], w[1], Color(0.93, 0.95, 0.97, 0.85), 0.16)
		for z in h.p.zonas_vivas():
			K2.marco(self, Rect2(z.rect[0], z.rect[1], z.rect[2] - z.rect[0], z.rect[3] - z.rect[1]), Color(K2.AZUL if z.duenio == 1 else (K2.ROJO if z.duenio == 2 else K2.TEXTO), 0.9), 0.25)
		for b in h.p.gente:
			if not b.vivo or b == yo:
				continue
			var q := Vector2(b.pos().x, b.pos().z)
			if b.eq == 1:
				K2.disco(self, q, 0.5, K2.AZUL)
			elif is_instance_valid(b.a) and b.activo and b.a.visible and b.pos().distance_to(c) < 30.0 and h.visto(b):
				K2.disco(self, q, 0.55, K2.ROJO)
		draw_set_transform_matrix(Transform2D())
		K2.figura(self, "_flecha", Rect2(o - Vector2(8, 8), Vector2(16, 16)), K2.FUERTE)
		K2.marco(self, Rect2(Vector2.ZERO, size), K2.LINEA)
		preload("res://systems/ui/sentidos_hud.gd").radar(self, yo.a, o, yaw, k)

## Rival en el mapa chico: lo ve un compañero, lo tenés a la vista vos (sin pared de por medio) o acaba de tirar. Nunca a través de las paredes.
func visto(b) -> bool:
	if b.a.calor > 0.05:
		return true
	for o in p.gente:
		if o.eq == 1 and o != p.yo and o.vivo and o.ve and o.blanco == b:
			return true
	if not juego.camera.is_position_in_frustum(b.pecho()):
		return false
	var q := PhysicsRayQueryParameters3D.create(juego.camera.global_position, b.pecho(), 1 | 16)
	return p.yo.a.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Paredes del nivel (cajas altas y finas de «partes»), una vez por altura.
var _muros := {}
func muros(y: float) -> Array:
	var k := roundi(y / 1.5)
	if _muros.has(k):
		return _muros[k]
	var r := []
	for q in juego.map.d.partes:
		if not q.get("solid", false) or str(q.get("s", "box")) != "box":
			continue
		var t: Array = q.t
		var c: Array = q.c
		var y0: float = float(q.get("y0", 0.0))
		if float(t[1]) < 1.5 or minf(t[0], t[2]) > 0.6 or maxf(t[0], t[2]) < 0.8:
			continue
		if y0 > y + 1.4 or y0 + float(t[1]) < y + 0.8:
			continue
		var a := deg_to_rad(float(q.get("rot", 0.0)))
		var e := Vector2(cos(a), sin(a)) if t[0] >= t[2] else Vector2(-sin(a), cos(a))
		var m := Vector2(c[0], c[-1])
		r.append([m - e * maxf(t[0], t[2]) * 0.5, m + e * maxf(t[0], t[2]) * 0.5])
	_muros[k] = r
	return r
