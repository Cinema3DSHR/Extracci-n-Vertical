extends Control
## MENÚ DEL JUEGO. Desde la 0.99.7, dos mundos que no se mezclan (dueño 25/12/2026: «extracción es un mundo aparte»), sobre las fotos renderizadas de los mapas:
##  · PORTADA: EXTRACCIÓN y PARTIDAS RÁPIDAS, Armería, Tienda, Ranking, nivel y contratos del día.
##  · TORRE (extracción): el contrato y PREPARAR EQUIPO (systems/ui/preparar_incursion.gd → alijo → LISTO).
##  · EQUIPO (partidas rápidas): con qué se entra (systems/ui/preparar_rapida.gd), sin alijo ni mochila.
##  · ELEGIR (partidas rápidas): mapa (fotos, ficha y el plano en líneas finas), modo, tamaño o vagones, cuántos por equipo, y bajar el mapa si falta.
## Datos: data/mapas.json (tools/mapas/catalogo_menu.py), data/modos.json, systems/ui/fotos/. Lo que se baja: systems/core/paquetes.gd.
## Emite `jugar(cfg)` y `abrir(pantalla)`; scenes/main.gd hace el resto. Sin class_name (paquete de código).

signal jugar(cfg: Dictionary)
signal abrir(que: String)

const K := preload("res://systems/ui/kit_ui.gd")
const PaqS := preload("res://systems/core/paquetes.gd")
const PREP := preload("res://systems/ui/preparar_incursion.gd")
const GUARDADO := "user://menu.cfg"
const MARGEN := 48.0
const ANCHO := 400.0
const PRAP := preload("res://systems/ui/preparar_rapida.gd")

var paquetes                                  ## systems/core/paquetes.gd (lo pasa main: sigue bajando aunque se cierre el menú)
var aviso := ""
var sel := {"rap": "contenedores", "mapa": "contenedores", "modo": "duelo", "n": 4, "tam": "", "vagones": 7, "contrato": -1}
var _mapas := {}
var _modos := {}
var _fondo: Fondo
var _pag: Control
var _en := ""
var _foto_i := 0
var _ficha: Control
var _plano: Plano
var _panel: VBoxContainer
var _jugar: Button
var _tarjetas := {}
var _barra: Control
static var _tex := {}

static func datos() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/mapas.json"))

static func foto(id: String, n: String) -> Texture2D:
	var r := "res://systems/ui/fotos/%s_%s.webp" % [id, n]
	if not _tex.has(r):
		_tex[r] = load(r) if ResourceLoader.exists(r) else null
	return _tex[r]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.make()
	_mapas = datos()
	_modos = JSON.parse_string(FileAccess.get_file_as_string("res://data/modos.json"))
	var c := ConfigFile.new()
	if c.load(GUARDADO) == OK:
		for k in sel:
			sel[k] = c.get_value("jugar", k, sel[k])
	if not _mapas.mapas.has(sel.mapa):
		sel.mapa = "contenedores"
	_fondo = Fondo.new()
	_fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fondo)
	if paquetes:
		paquetes.cambio.connect(_cambio_paquete)
		paquetes.listo.connect(func(_id): Sfx.play_ui("ui_confirm", -8.0))
	if _en == "":
		portada()

func _guardar() -> void:
	var c := ConfigFile.new()
	for k in sel:
		c.set_value("jugar", k, sel[k])
	c.save(GUARDADO)

func _hoja(nombre: String) -> Control:
	if _pag:
		_pag.queue_free()
	_en = nombre
	_pag = Control.new()
	_pag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pag)
	_pag.modulate.a = 0.0
	_pag.create_tween().tween_property(_pag, "modulate:a", 1.0, 0.22)
	return _pag

func _linea(p: Control, desde: Vector2, largo: float, c := K.LINEA, alto := 1.0) -> ColorRect:
	var l := ColorRect.new()
	l.color = c
	l.position = desde
	l.size = Vector2(largo, alto)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l

func _pon(p: Control, n: Control, pos: Vector2) -> Control:
	n.position = pos
	p.add_child(n)
	return n

# ------------------------------------------------------------------------------------------------ PORTADA

func portada() -> void:
	var p := _hoja("portada")
	_fondo.velo = 0
	_fondo.pasar(_mapas.orden.map(func(i): return foto(i, _mapas.mapas[i].fotos[0])), 9.0)
	_pon(p, K.texto("EXTRACCIÓN", 31, K.TEXTO, 500), Vector2(MARGEN + 3, 28))
	_pon(p, K.texto("VERTICAL", 84, K.TEXTO, 800), Vector2(MARGEN, 48))
	_linea(p, Vector2(MARGEN + 3, 156), 64, K.FUERTE, 4)
	var y := 176.0
	for q in [["EXTRACCIÓN", "Entrás con lo tuyo, juntás y salís por la azotea.\nLo que perdés, lo perdés de verdad.", "mochila", "nightfall", K.FUERTE, torre],
			["PARTIDAS RÁPIDAS", "Duelo, conquista, bomba y seis modos más.\nTus armas no se pierden.", "duelo", "contenedores", K.AZUL, elegir]]:
		var d0 := Puerta.new()
		d0.tit = q[0]
		d0.txt = q[1]
		d0.icono = q[2]
		d0.col = q[4]
		d0.foto = foto(q[3], _mapas.mapas[q[3]].fotos[0])
		d0.size = Vector2(ANCHO, 118)
		d0.pressed.connect(q[5])
		_pon(p, d0, Vector2(MARGEN, y))
		y += 128.0
	y += 2.0
	var b: Button
	for q in [["ARMERÍA", "fusil", "armeria"], ["TIENDA", "tienda", "tienda"], ["RANKING", "trofeo", "ranking"]]:
		_linea(p, Vector2(MARGEN, y), ANCHO)
		b = K.boton(q[0], q[1], Vector2(ANCHO, 50), "plano", 21)
		b.pressed.connect(func(): abrir.emit(q[2]))
		_pon(p, b, Vector2(MARGEN, y))
		y += 51.0
	_linea(p, Vector2(MARGEN, y), ANCHO)
	var x := MARGEN
	for q in [["CUENTA", "usuario", "cuenta"], ["AJUSTES", "ajustes", "ajustes"], ["SALIR", "salir", "salir"]]:
		b = K.boton("", q[1], Vector2(124, 50), "", 14)
		b.pressed.connect(func(): abrir.emit(q[2]))
		_pon(p, b, Vector2(x, y + 14))
		var t := K.texto(q[0], 13, K.SUAVE, 500)
		t.size = Vector2(124, 18)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pon(p, t, Vector2(x, y + 66))
		x += 138.0
	# derecha: jugador, contratos y qué lugar es la foto
	var d := VBoxContainer.new()
	d.anchor_left = 1.0
	d.anchor_right = 1.0
	d.offset_left = -MARGEN - 372
	d.offset_right = -MARGEN
	d.offset_top = 30
	d.add_theme_constant_override("separation", 14)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(d)
	d.add_child(_jugador())
	if aviso != "":
		var a := PanelContainer.new()
		a.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.86), 2, K.FUERTE, 1))
		var t := K.texto(aviso, 17, K.TEXTO, 500)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 340
		a.add_child(t)
		d.add_child(a)
	var con := _contratos()
	con.anchor_left = 1.0
	con.anchor_right = 1.0
	con.anchor_top = 1.0
	con.anchor_bottom = 1.0
	con.grow_vertical = Control.GROW_DIRECTION_BEGIN
	con.offset_left = -MARGEN - 372
	con.offset_right = -MARGEN
	con.offset_bottom = -34
	p.add_child(con)
	var cr := K.texto("Mapas: Blender · texturas y cielos Poly Haven (CC0) · Animaciones: Mixamo · Letra: Barlow (OFL)", 12, Color(K.SUAVE, 0.75), 500)
	cr.anchor_top = 1.0
	cr.anchor_bottom = 1.0
	cr.offset_top = -24
	cr.offset_left = MARGEN
	p.add_child(cr)

## Nivel, experiencia, créditos, especialidad y si hay conexión.
func _jugador() -> Control:
	var i := Progression.level_info(Profile.xp)
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.72), 2, K.LINEA, 1, 16, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	c.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	h.add_child(K.texto("NIVEL %d" % int(i.level), 26, K.TEXTO, 700))
	var e := Control.new()
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(e)
	h.add_child(_icono("moneda", 24, K.FUERTE))
	h.add_child(K.texto(_miles(Profile.credits), 26, K.FUERTE, 700))
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 5)
	b.show_percentage = false
	b.max_value = float(i.need)
	b.value = float(i.into)
	var riel := StyleBoxFlat.new()
	riel.bg_color = Color(1, 1, 1, 0.16)
	b.add_theme_stylebox_override("background", riel)
	var lleno := StyleBoxFlat.new()
	lleno.bg_color = K.FUERTE
	b.add_theme_stylebox_override("fill", lleno)
	v.add_child(b)
	h = HBoxContainer.new()
	v.add_child(h)
	var t := K.texto("%d de %d XP · rivales nivel %d" % [int(i.into), int(i.need), Progression.bot_level()], 16, K.SUAVE, 500)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var esp := K.boton(Specialty.name_of(Profile.specialty).to_upper(), "persona", Vector2(0, 40), "", 16)
	esp.pressed.connect(func(): abrir.emit("especialidad"))
	h.add_child(esp)
	return c

func _contratos() -> Control:
	preload("res://systems/modes/premios.gd").limpiar()
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.72), 2, K.LINEA, 1, 16, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	c.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	h.add_child(_icono("contrato", 22, K.SUAVE))
	var t := K.texto("CONTRATOS DE HOY", 18, K.TEXTO, 700)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(K.texto(Progression.time_left_text(), 15, K.SUAVE, 500))
	for q in Progression.contracts():
		var l := ColorRect.new()
		l.color = K.LINEA
		l.custom_minimum_size.y = 1
		v.add_child(l)
		h = HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		v.add_child(h)
		var ya := bool(q.done)
		t = K.texto(Progression.contract_text(q), 18, K.VERDE if ya else K.TEXTO, 500)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		h.add_child(t)
		if ya:
			h.add_child(_icono("listo", 20, K.VERDE))
		else:
			h.add_child(K.texto("%d/%d" % [int(q.prog), int(q.goal)], 17, K.SUAVE, 600))
		h.add_child(K.texto("+%d" % int(q.cr), 18, K.FUERTE, 700))
	return c

static func _icono(n: String, lado: float, c: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = K.icono(n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(lado, lado)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = c
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

static func _miles(n: int) -> String:
	var s := str(absi(n))
	var o := ""
	while s.length() > 3:
		o = "." + s.right(3) + o
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + o

## Un toque y a jugar: un mapa que ya esté bajado y un modo que le vaya bien, distinto del último.
func _rapida() -> void:
	var hay: Array = _mapas.orden.filter(func(i): return PaqS.esta(i) and not _mapas.mapas[i].has("torre"))          # la incursión arriesga tu equipo: se elige, no toca al azar
	if hay.is_empty():
		elegir()
		return
	sel.rap = ""
	if hay.size() > 1:
		hay.erase(sel.mapa)
	sel.mapa = hay.pick_random()
	var m: Dictionary = _mapas.mapas[sel.mapa]
	sel.modo = [str(m.modo), "duelo", str(m.modo), "colina", "todos"].pick_random()
	sel.tam = ""
	_ajustar()
	sel.rap = sel.mapa
	_lanzar()

# ------------------------------------------------------------------------------------------------ ELEGIR MAPA Y MODO

## Los mapas de las partidas rápidas (la torre es de la extracción).
func _rapidos() -> Array:
	return _mapas.orden.filter(func(i): return not _mapas.mapas[i].has("torre"))

## EXTRACCIÓN: el edificio, el contrato y PREPARAR EQUIPO.
func torre() -> void:
	if not _mapas.mapas[sel.mapa].has("torre"):
		sel.rap = sel.mapa
	sel.mapa = _mapas.orden.filter(func(i): return _mapas.mapas[i].has("torre"))[0]
	_pagina("torre", "EXTRACCIÓN")

func elegir() -> void:
	if _mapas.mapas[sel.mapa].has("torre"):
		sel.mapa = str(sel.rap) if str(sel.rap) in _rapidos() else "contenedores"
	_pagina("elegir", "PARTIDAS RÁPIDAS")

## MI EQUIPO para las partidas rápidas.
func equipo() -> void:
	if _mapas.mapas[sel.mapa].has("torre"):
		sel.mapa = str(sel.rap) if str(sel.rap) in _rapidos() else "contenedores"
	_ajustar()
	var p := _hoja("equipo")
	_fondo.velo = 0
	_poner_foto()
	var e := PRAP.new()
	var hay: bool = (paquetes.estado(sel.mapa) == "listo") if paquetes else PaqS.esta(sel.mapa)
	e.destino = {"t": "%s · %s" % [str(_mapas.mapas[sel.mapa].nombre), str(_modos.modos[sel.modo].corto)], "boton": "JUGAR" if hay else "BAJAR EL MAPA", "icono": "jugar" if hay else "bajar"}
	e.volver.connect(elegir)
	e.abrir.connect(func(q): abrir.emit(q))
	e.jugar.connect(func():
		if hay:
			_lanzar()
		else:
			elegir()
			_apretar_jugar())
	p.add_child(e)

func _pagina(en: String, tit: String) -> void:
	var p := _hoja(en)
	_fondo.velo = 1
	_foto_i = 0
	var b := K.boton("", "atras", Vector2(54, 48))
	b.pressed.connect(portada)
	_pon(p, b, Vector2(MARGEN, 24))
	var es_torre := en == "torre"
	var ti := K.texto(tit, 30, K.FUERTE if es_torre else K.AZUL, 800)
	_pon(p, ti, Vector2(MARGEN + 72, 28))
	_pon(p, K.texto("elegí el contrato y prepará tu equipo" if es_torre else "elegí el mapa y el modo", 18, K.SUAVE, 500), Vector2(MARGEN + 72 + K.letra(800).get_string_size(tit, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 16, 38))
	_ficha = Control.new()
	_ficha.position = Vector2(MARGEN, 92)
	_ficha.size = Vector2(620, 460)
	_ficha.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(_ficha)
	# panel derecho
	var c := PanelContainer.new()
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.offset_left = -MARGEN - 440
	c.offset_right = -MARGEN
	c.offset_top = 24
	c.offset_bottom = 690 if es_torre else 564
	c.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.8), 2, K.LINEA, 1, 18, 12))
	p.add_child(c)
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 8)
	c.add_child(_panel)
	# tira de mapas
	_barra = HBoxContainer.new()
	_barra.anchor_right = 1.0
	_barra.anchor_top = 1.0
	_barra.anchor_bottom = 1.0
	_barra.offset_left = MARGEN
	_barra.offset_right = -MARGEN
	_barra.offset_top = -150
	_barra.offset_bottom = -20
	_barra.add_theme_constant_override("separation", 10)
	p.add_child(_barra)
	_tarjetas = {}
	_barra.visible = not es_torre
	for id in ([] if es_torre else _rapidos()):
		var t := Tarjeta.new()
		t.id = id
		t.menu = self
		t.tapa = foto(id, _mapas.mapas[id].fotos[0])
		t.nombre = str(_mapas.mapas[id].nombre)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.pressed.connect(func(): _elegir_mapa(id))
		_barra.add_child(t)
		_tarjetas[id] = t
	_elegir_mapa(str(sel.mapa), true)

func _elegir_mapa(id: String, primera := false) -> void:
	if id == str(sel.mapa) and not primera:
		_foto_i += 1                                  # tocar de nuevo la misma tarjeta: otra foto
		_poner_foto()
		return
	sel.mapa = id
	sel.tam = "" if not primera else sel.tam
	_foto_i = 0
	_ajustar()
	_poner_foto()
	_armar_ficha()
	_armar_panel()
	for t in _tarjetas.values():
		t.queue_redraw()

func _poner_foto() -> void:
	var f: Array = _mapas.mapas[sel.mapa].fotos
	_foto_i = posmod(_foto_i, f.size())
	_fondo.pasar([foto(sel.mapa, f[_foto_i])], 0.0)
	if _ficha and _ficha.has_meta("puntos"):
		_ficha.get_meta("puntos").queue_redraw()

func _armar_ficha() -> void:
	if _ficha.has_meta("puntos"):
		_ficha.remove_meta("puntos")                          # (la incursión no los tiene: quedaba apuntando a un nodo ya borrado y el juego se cerraba)
	for h in _ficha.get_children():
		h.queue_free()
	var m: Dictionary = _mapas.mapas[sel.mapa]
	_plano = null
	if m.has("torre"):
		PREP.ficha(self, _ficha, m)
		return
	_pon(_ficha, K.texto(str(m.lugar).to_upper(), 18, K.FUERTE, 600), Vector2(2, 0))
	var n := K.texto(str(m.nombre), 62, K.TEXTO, 800)
	_pon(_ficha, n, Vector2(0, 14))
	var l := K.texto(str(m.lema), 21, K.TEXTO, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size = Vector2(540, 60)
	_pon(_ficha, l, Vector2(2, 92))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for q in [["gente", "%d a %d" % [int(m.jugadores[0]), int(m.jugadores[1])]], ["mapa", "%d ambientes" % int(m.ambientes)],
			["tamano", "%d niveles" % int(m.niveles)]]:
		h.add_child(_icono(q[0], 22, K.FUERTE))
		h.add_child(K.texto(q[1] + "   ", 18, K.TEXTO, 600))
	_pon(_ficha, h, Vector2(2, 158))
	_plano = Plano.new()
	_plano.menu = self
	_plano.d = m.plano
	_plano.size = Vector2(560, 236)
	_pon(_ficha, _plano, Vector2(2, 200))
	_plano.create_tween().tween_property(_plano, "k", 1.0, 0.7).from(0.0)
	var pt := K.texto(str(m.patron), 17, K.SUAVE, 500)
	pt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pt.size = Vector2(560, 24)
	pt.position = Vector2(2, 440)
	_ficha.add_child(pt)
	# fotos: flechas y rayitas
	var r := Rayitas.new()
	r.menu = self
	r.size = Vector2(120, 40)
	_pon(_ficha, r, Vector2(430, 148))
	_ficha.set_meta("puntos", r)

## Modos que se pueden jugar en ese mapa.
func _modos_de(id: String) -> Array:
	return _modos.orden.filter(func(q): return not _modos.modos[q].has("solo") or id in _modos.modos[q].solo)

func _max_n() -> int:
	var m: Dictionary = _mapas.mapas[sel.mapa]
	var tope := int(m.jugadores[1])
	if str(sel.tam) != "" and m.has("tamanos") and m.tamanos.has(sel.tam):
		tope = int(m.tamanos[sel.tam].max)
	return maxi(tope / 2, 1)

func _ajustar() -> void:
	var m: Dictionary = _mapas.mapas[sel.mapa]
	if not str(sel.modo) in _modos_de(sel.mapa):
		sel.modo = str(m.modo)
	if not m.has("tamanos"):
		sel.tam = ""
	if m.has("vagones") and not int(sel.vagones) in m.vagones.map(func(v): return int(v)):
		sel.vagones = 7
	sel.n = clampi(int(sel.n), 1, _max_n())

func _titulo(t: String) -> void:
	_panel.add_child(K.texto(t, 15, K.SUAVE, 600))

func _armar_panel() -> void:
	for h in _panel.get_children():
		h.queue_free()
	if _mapas.mapas[sel.mapa].has("torre"):
		PREP.panel(self, _panel)
		_boton_jugar()
		return
	_titulo("MODO DE JUEGO")
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_panel.add_child(g)
	for q in _modos_de(sel.mapa):
		var b := K.boton(str(_modos.modos[q].corto), str(_modos.modos[q].icono), Vector2(130, 50), "fuerte" if q == sel.modo else "", 16)
		for e in ["normal", "hover", "pressed"]:
			(b.get_theme_stylebox(e) as StyleBoxFlat).content_margin_left = 10
			(b.get_theme_stylebox(e) as StyleBoxFlat).content_margin_right = 4
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.pressed.connect(func():
			sel.modo = q
			_armar_panel())
		g.add_child(b)
	var md: Dictionary = _modos.modos[sel.modo]
	var de := K.texto(str(md.desc), 17, K.TEXTO, 500)
	de.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	de.custom_minimum_size = Vector2(400, 44)
	_panel.add_child(de)
	var m: Dictionary = _mapas.mapas[sel.mapa]
	if m.has("tamanos"):
		_fila("TAMAÑO", [["COMPLETO", ""], ["CHICO", "chico"]], "tam")
	elif m.has("vagones"):
		_fila("VAGONES", m.vagones.map(func(v): return [str(int(v)), int(v)]), "vagones")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_panel.add_child(h)
	var eq := bool(md.equipos)
	var t := K.texto("JUGADORES", 18, K.TEXTO, 600)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	if sel.modo == "practica":
		h.add_child(K.texto("VOS Y 4 RIVALES", 20, K.FUERTE, 700))
		t.custom_minimum_size.y = 46
	else:
		for s in [-1, 0, 1]:
			if s == 0:
				var v := K.texto(("%d CONTRA %d" % [sel.n, sel.n]) if eq else "%d EN TOTAL" % (int(sel.n) * 2), 20, K.FUERTE, 700)
				v.custom_minimum_size.x = 132
				v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				h.add_child(v)
				continue
			var b := K.boton("−" if s < 0 else "+", "", Vector2(56, 46), "", 26)
			b.disabled = (s < 0 and int(sel.n) <= 1) or (s > 0 and int(sel.n) >= _max_n())
			b.pressed.connect(func():
				sel.n = clampi(int(sel.n) + s, 1, _max_n())
				_armar_panel())
			h.add_child(b)
	_boton_jugar()
	if _plano:
		_plano.queue_redraw()

func _boton_jugar() -> void:
	var hueco := Control.new()
	hueco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(hueco)
	if not _mapas.mapas[sel.mapa].has("torre"):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		_panel.add_child(h)
		var e := MiEquipo.new()
		e.pressed.connect(equipo)
		h.add_child(e)
		var az := K.boton("AL AZAR", "cambiar", Vector2(118, 58), "", 16)
		az.pressed.connect(_rapida)
		h.add_child(az)
	_jugar = K.boton("JUGAR", "jugar", Vector2(400, 60), "fuerte", 30)
	_jugar.pressed.connect(_apretar_jugar)
	_panel.add_child(_jugar)
	_ver_jugar()

func _fila(t: String, ops: Array, clave: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_panel.add_child(h)
	var l := K.texto(t, 18, K.TEXTO, 600)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	for o in ops:
		var b := K.boton(o[0], "", Vector2(124 if ops.size() < 3 else 62, 46), "fuerte" if str(sel[clave]) == str(o[1]) else "", 18)
		b.pressed.connect(func():
			sel[clave] = o[1]
			_ajustar()
			_armar_panel())
		h.add_child(b)

# ------------------------------------------------------------------------------------------------ jugar / bajar

func _ver_jugar() -> void:
	if _jugar == null or not is_instance_valid(_jugar):
		return
	var e: String = paquetes.estado(sel.mapa) if paquetes else ("listo" if PaqS.esta(sel.mapa) else "falta")
	var mb: float = paquetes.mb(sel.mapa) if paquetes else 0.0
	var pide := (" · %d MB" % roundi(mb)) if mb > 0.0 else ""
	match e:
		"listo": _jugar.text = "  PREPARAR EQUIPO" if _mapas.mapas[sel.mapa].has("torre") else "  JUGAR"
		"nuevo": _jugar.text = "  ACTUALIZAR MAPA" + pide
		"falta": _jugar.text = "  BAJAR MAPA" + pide
		"error": _jugar.text = "  SEGUIR BAJANDO" + pide
		"espera": _jugar.text = "  EN ESPERA…"
		"bajando": _jugar.text = "  BAJANDO %d %%" % int(paquetes.avance() * 100.0)
	_jugar.icon = K.icono(("mochila" if _mapas.mapas[sel.mapa].has("torre") else "jugar") if e == "listo" else ("reloj" if e == "espera" else "bajar"))
	_jugar.add_theme_font_size_override("font_size", 30 if e == "listo" else 25)
	var err := ""
	if e == "error":
		err = str(paquetes.error.get(sel.mapa, ""))
	if _panel.has_node("Error"):
		_panel.get_node("Error").text = err
	elif err != "":
		var t := K.texto(err, 15, K.ROJO, 500)
		t.name = "Error"
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 400
		_panel.add_child(t)

func _apretar_jugar() -> void:
	var e: String = paquetes.estado(sel.mapa) if paquetes else "listo"
	match e:
		"listo":
			if _mapas.mapas[sel.mapa].has("torre"):
				_guardar()
				abrir.emit("preparar")
			else:
				_lanzar()
		"bajando", "espera": paquetes.cancelar(sel.mapa)
		_: paquetes.bajar(sel.mapa)
	_ver_jugar()

func _lanzar() -> void:
	_guardar()
	jugar.emit(cfg_de(sel, _mapas.mapas[sel.mapa]))

func cfg_actual() -> Dictionary:
	return cfg_de(sel, _mapas.mapas[sel.mapa])
static func cfg_de(s: Dictionary, m: Dictionary) -> Dictionary:
	if m.has("torre"):
		return PREP.cfg(s, m)
	return {"mapa": str(s.mapa), "modo": str(s.modo), "n": int(s.n), "tam": str(s.tam), "variante": ("_%d" % int(s.vagones)) if m.has("vagones") else "",
		"nombre": str(m.nombre), "lema": str(m.lema), "fotos": m.fotos}

var _ref := 0.0
func _process(dt: float) -> void:
	_ref -= dt
	if _ref <= 0.0:
		_ref = 0.25
		if _en in ["elegir", "torre"] and paquetes and paquetes.actual != "":
			_ver_jugar()
			if _tarjetas.has(paquetes.actual):
				_tarjetas[paquetes.actual].queue_redraw()

func _cambio_paquete(id: String) -> void:
	if not _en in ["elegir", "torre"]:
		return
	if id == str(sel.mapa):
		_ver_jugar()
	if _tarjetas.has(id):
		_tarjetas[id].queue_redraw()

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree():
		if _en in ["elegir", "torre"]:
			portada()
		elif _en == "equipo":
			elegir()

# ================================================================================================ dibujos

## Foto a pantalla completa que se acerca muy de a poco y pasa a la siguiente fundiéndose. Encima, sombra para que se lea.
class Fondo extends Control:
	var fotos: Array = []
	var cada := 0.0
	var i := 0
	var t := 0.0
	var antes: Texture2D
	var fundido := 1.0
	var velo := 0                                     ## 0 portada (sombra a la izquierda) · 1 elegir (también abajo)
	static var _sombra: GradientTexture2D
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _sombra == null:
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.3, 0.75, 1.0])
			g.colors = PackedColorArray([Color(0.035, 0.047, 0.062, 0.95), Color(0.035, 0.047, 0.062, 0.74), Color(0.035, 0.047, 0.062, 0.12), Color(0.035, 0.047, 0.062, 0.0)])
			_sombra = GradientTexture2D.new()
			_sombra.gradient = g
			_sombra.width = 256
			_sombra.height = 4
	func pasar(l: Array, cada_s: float) -> void:
		l = l.filter(func(x): return x != null)
		if l.is_empty():
			return
		if not fotos.is_empty():
			antes = fotos[i]
		fotos = l
		cada = cada_s
		i = 0 if cada_s <= 0.0 else randi() % l.size()
		t = 0.0
		fundido = 0.0 if antes != null and antes != fotos[i] else 1.0
	func _process(dt: float) -> void:
		t += dt
		fundido = minf(fundido + dt / 0.6, 1.0)
		if cada > 0.0 and t > cada and fotos.size() > 1:
			antes = fotos[i]
			i = (i + 1) % fotos.size()
			t = 0.0
			fundido = 0.0
		queue_redraw()
	func _una(f: Texture2D, k: float, a: float) -> void:
		var fs := f.get_size()
		var e := maxf(size.x / fs.x, size.y / fs.y) * k
		draw_texture_rect(f, Rect2((size - fs * e) * Vector2(0.5, 0.5), fs * e), false, Color(1, 1, 1, a))
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.047, 0.062))
		if fotos.is_empty():
			return
		if fundido < 1.0 and antes:
			_una(antes, 1.06, 1.0)
		_una(fotos[i], 1.02 + 0.05 * (1.0 - exp(-t * 0.12)), fundido)
		draw_texture_rect(_sombra, Rect2(0, 0, size.x * 0.62, size.y), false)
		if velo == 1:
			draw_set_transform(Vector2(0, size.y), -PI / 2.0)
			draw_texture_rect(_sombra, Rect2(0, 0, 330, size.x), false)
			draw_set_transform(Vector2.ZERO)

## Plano del mapa en líneas finas: ambientes, paredes por piso, bases y las zonas del modo elegido. Se dibuja solo de izquierda a derecha.
class Plano extends Control:
	var menu
	var d := {}
	var k := 1.0:
		set(v):
			k = v
			queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var K2 = menu.K
		var r: Array = d.rect
		var e := minf(size.x / float(r[2]), size.y / float(r[3]))
		var o := Vector2(0, (size.y - float(r[3]) * e) * 0.5) - Vector2(r[0], r[1]) * e
		var xk := float(r[0]) + float(r[2]) * k
		var tam: String = str(menu.sel.tam)
		var lim = menu._mapas.mapas[menu.sel.mapa].get("tamanos", {}).get(tam, {}).get("rect") if tam != "" else null
		for a in d.amb:
			if a[0] > xk:
				continue
			var q := Rect2(Vector2(a[0], a[1]) * e + o, Vector2(minf(a[2], xk) - a[0], a[3] - a[1]) * e)
			draw_rect(q, Color(0.7, 0.8, 0.9, 0.05 if a[5] else 0.085))
		var n: int = d.niv.size()
		for w in d.muros:
			if minf(w[0], w[2]) > xk:
				continue
			var alto := float(w[4]) / maxf(n - 1, 1)
			var c := Color(0.93, 0.96, 1.0).lerp(K2.FUERTE, alto * 0.55)
			c.a = 0.85 if w[4] == mini(1, n - 1) else 0.42
			if lim and (maxf(w[0], w[2]) < lim[0] - 0.3 or minf(w[0], w[2]) > lim[2] + 0.3 or maxf(w[1], w[3]) < lim[1] - 0.3 or minf(w[1], w[3]) > lim[3] + 0.3):
				c.a *= 0.22
			draw_line(Vector2(w[0], w[1]) * e + o, Vector2(minf(w[2], xk) if w[2] > w[0] else w[2], w[3]) * e + o, c, 1.0, true)
		if lim:
			draw_rect(Rect2(Vector2(lim[0], lim[1]) * e + o, Vector2(lim[2] - lim[0], lim[3] - lim[1]) * e), Color(K2.FUERTE, 0.8), false, 1.0)
		if k < 1.0:
			draw_line(Vector2(xk * e + o.x, 0), Vector2(xk * e + o.x, size.y), Color(K2.FUERTE, 0.7), 1.0)
			return
		if menu.sel.modo in ["conquista", "vagones", "colina"]:
			var ya: Array = []
			for z in d.zonas:
				var c := Vector2((z[1] + z[3]) * 0.5, (z[2] + z[4]) * 0.5) * e + o
				while ya.any(func(u): return u.distance_to(c) < 26.0):      # una arriba de la otra (distinto piso): se corren
					c.x += 28.0
				ya.append(c)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -13), c + Vector2(13, 0), c + Vector2(0, 13), c + Vector2(-13, 0)]), K2.NOCHE)
				draw_polyline(PackedVector2Array([c + Vector2(0, -13), c + Vector2(13, 0), c + Vector2(0, 13), c + Vector2(-13, 0), c + Vector2(0, -13)]), K2.FUERTE, 1.5, true)
				K2.pinta(self, str(z[0]), c + Vector2(0, 6), 16, K2.FUERTE, 1, 700, false)
		for b in d.bases:
			var c: Vector2 = Vector2(d.bases[b][0], d.bases[b][1]) * e + o
			draw_circle(c, 6.0, K2.AZUL if b == "A" else K2.ROJO)
			draw_arc(c, 10.0, 0, TAU, 24, Color(K2.AZUL if b == "A" else K2.ROJO, 0.7), 1.2, true)

## Cada mundo del juego, en la portada: su foto, qué es y su color.
class Puerta extends BaseButton:
	var tit := ""
	var txt := ""
	var icono := ""
	var col := Color.WHITE
	var foto: Texture2D
	static var _somb: GradientTexture2D
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)
		pressed.connect(func(): Sfx.play_ui("ui_click", -10.0))
		if _somb == null:
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
			g.colors = PackedColorArray([Color(0.035, 0.047, 0.062, 0.94), Color(0.035, 0.047, 0.062, 0.72), Color(0.035, 0.047, 0.062, 0.10)])
			_somb = GradientTexture2D.new()
			_somb.gradient = g
			_somb.width = 256
			_somb.height = 4
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var toca := is_pressed() or is_hovered()
		if foto:
			var fs := foto.get_size()
			var h := fs.x * size.y / size.x
			draw_texture_rect_region(foto, r, Rect2(0, (fs.y - h) * 0.5, fs.x, h), Color(1.15, 1.15, 1.15) if toca else Color(0.92, 0.92, 0.92))
		draw_texture_rect(_somb, r, false)
		draw_rect(Rect2(0, 0, 5, size.y), col)
		PRAP.K.pinta_icono(self, icono, Vector2(38, 34), 34, col)
		PRAP.K.pinta(self, tit, Vector2(66, 45), 34, PRAP.K.TEXTO, 0, 800)
		var y := 73.0
		for l in txt.split("\n"):
			PRAP.K.pinta(self, l, Vector2(22, y), 17, Color(PRAP.K.TEXTO, 0.88), 0, 500)
			y += 23.0
		PRAP.K.pinta_icono(self, "adelante", Vector2(size.x - 24, size.y * 0.5), 26, col)
		draw_rect(r.grow(-0.5), Color(col, 0.95 if toca else 0.45), false, 2.0 if toca else 1.0)

## Con qué entrás a la partida rápida, en un botón: el arma, lo puesto y las jeringas que quedan.
class MiEquipo extends BaseButton:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 58)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	func _draw() -> void:
		var D := PRAP.DOT
		draw_rect(Rect2(Vector2.ZERO, size), Color(PRAP.K.PIZARRA, 0.95))
		var w: String = D.arma("primary")
		PRAP.RUI.pinta_objeto(self, Rect2(1, 1, 92, size.y - 2), {"t": "weapon", "id": w, "n": 1})
		PRAP.K.pinta(self, "MI EQUIPO", Vector2(103, 23), 19, PRAP.K.TEXTO, 0, 700, false)
		var x := 112.0
		for q in [["escudo", "%d/6" % PRAP.CUERPO.filter(func(c): return D.pieza(c[0]) is Dictionary).size()], ["jeringa", str(D.hay("inj_life"))], ["granada", str(D.hay("g_frag"))]]:
			PRAP.K.pinta_icono(self, q[0], Vector2(x, 41), 17, PRAP.K.AZUL)
			x += 11.0 + PRAP.K.pinta(self, q[1], Vector2(x + 11, 47), 15, PRAP.K.SUAVE, 0, 600, false) + 17.0
		draw_rect(Rect2(Vector2.ZERO, size).grow(-0.5), Color(PRAP.K.AZUL, 0.6), false, 1.0)

## Rayitas de las fotos del mapa: tocá para ver la siguiente.
class Rayitas extends Control:
	var menu
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			menu._foto_i += 1
			menu._poner_foto()
			Sfx.play_ui("ui_click", -14.0)
	func _draw() -> void:
		var n: int = menu._mapas.mapas[menu.sel.mapa].fotos.size()
		var w := (size.x - 6.0 * (n - 1)) / n
		for i in n:
			draw_rect(Rect2(i * (w + 6.0), size.y * 0.5, w, 3), menu.K.FUERTE if i == menu._foto_i else Color(1, 1, 1, 0.35))

## Tarjeta de un mapa: tapa, nombre y si está bajado.
class Tarjeta extends BaseButton:
	var menu
	var id := ""
	var nombre := ""
	var tapa: Texture2D
	func _init() -> void:
		custom_minimum_size = Vector2(120, 130)
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	func _draw() -> void:
		var K2 = menu.K
		var act: bool = id == str(menu.sel.mapa)
		var e: String = menu.paquetes.estado(id) if menu.paquetes else "listo"
		var alto := size.y - 34.0
		if tapa:
			var fs := tapa.get_size()
			var h := fs.x * alto / size.x
			var src := Rect2(0, (fs.y - h) * 0.5, fs.x, h) if h <= fs.y else Rect2((fs.x - fs.y * size.x / alto) * 0.5, 0, fs.y * size.x / alto, fs.y)
			draw_texture_rect_region(tapa, Rect2(0, 0, size.x, alto), src, Color.WHITE if act else Color(0.62, 0.66, 0.72))
		draw_rect(Rect2(0, alto, size.x, 34), Color(K2.NOCHE, 0.9))
		var tam := 19
		while tam > 13 and K2.letra(700).get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > size.x - 20.0:
			tam -= 1
		K2.pinta(self, nombre, Vector2(10, alto + 23), tam, K2.TEXTO if act else K2.SUAVE, 0, 700, false)
		if e != "listo":
			var c := Vector2(size.x - 20, 20)
			draw_circle(c, 15, Color(K2.NOCHE, 0.85))
			if e == "bajando":
				draw_arc(c, 12, -PI / 2, -PI / 2 + TAU * menu.paquetes.avance(), 32, K2.FUERTE, 3.0, true)
			else:
				K2.pinta_icono(self, "reloj" if e == "espera" else "bajar", c, 18, K2.ROJO if e == "error" else K2.TEXTO)
		draw_rect(Rect2(Vector2.ZERO, size), K2.FUERTE if act else K2.LINEA, false, 2.0 if act else 1.0)
