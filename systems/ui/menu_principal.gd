extends Control
## MENÚ DEL JUEGO. Desde la 0.99.7, dos mundos que no se mezclan (dueño 25/12/2026: «extracción es un mundo aparte»), sobre las fotos renderizadas de los mapas:
##  · PORTADA (0.99.16, sobre la imagen que mandó el dueño): la torre de fondo, siempre, y tu operador parado adelante con lo que lleva puesto (operador_portada.gd). A la izquierda
##    EXTRACCIÓN, PARTIDAS RÁPIDAS y el cuartel; arriba, quién sos y los avisos; a la derecha el nivel, el encargo y los contratos del día.
##  · TORRE (extracción): el contrato y PREPARAR EQUIPO (systems/ui/preparar_incursion.gd → alijo → LISTO).
##  · EQUIPO (partidas rápidas): con qué se entra (systems/ui/stash_screen.gd, la misma pantalla de la extracción).
##  · ELEGIR (partidas rápidas): modo → mapa → reglas → jugar (systems/ui/elegir_partida.gd); qué se puede y qué está elegido, en systems/ui/opciones_partida.gd.
## Datos: data/mapas.json (tools/mapas/catalogo_menu.py), systems/ui/fotos/. Lo que se baja: systems/core/paquetes.gd.
## Emite `jugar(cfg)` y `abrir(pantalla)`; scenes/main.gd hace el resto. Sin class_name (paquete de código).

signal jugar(cfg: Dictionary)
signal abrir(que: String)

const K := preload("res://systems/ui/kit_ui.gd")
const PREP := preload("res://systems/ui/preparar_incursion.gd")
const GUARDADO := "user://menu.cfg"
const ANUNCIO := preload("res://systems/ui/anuncio.gd")
const MARGEN := 48.0
const ANCHO := 400.0
const PRAP := preload("res://systems/ui/bolsa_ui.gd")
const ELEGIR := preload("res://systems/ui/elegir_partida.gd")
const OPCIONES := preload("res://systems/ui/opciones_partida.gd")
const BotonMapa := preload("res://systems/ui/boton_mapa.gd")
const OPER := preload("res://systems/ui/operador_portada.gd")

var paquetes                                  ## systems/core/paquetes.gd (lo pasa main: sigue bajando aunque se cierre el menú)
var aviso := ""
var sel := {"contrato": -1}                   ## lo elegido para la extracción
var ops                                       ## lo elegido para las partidas rápidas (systems/ui/opciones_partida.gd)
var _mapas := {}
var _fondo: Fondo
var _pag: Control
var _en := ""
var _de := ""                                 ## de qué página se vino
var _ficha: Control
var _panel: VBoxContainer
var _jugar: Button                            ## PREPARAR EQUIPO (o bajar la torre)
var _elegir: Control
static var _tex := {}

## Foto de un mapa: la del menú o, si no hay, la que venga adentro del paquete del mapa. null = todavía no hay (se vuelve a buscar: puede llegar con la descarga).
static func foto(id: String, n: String) -> Texture2D:
	var k := id + "_" + n
	if not _tex.has(k):
		for r in ["res://systems/ui/fotos/%s.webp" % k, "res://assets/mapas/%s/%s.webp" % [id, n]]:
			if ResourceLoader.exists(r):
				_tex[k] = load(r)
				break
		if not _tex.has(k) and id.begins_with("s_"):
			var t: Texture2D = load("res://systems/core/paquetes.gd").tapa(id)
			if t:
				_tex[k] = t
	return _tex.get(k)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.make()
	ops = OPCIONES.new()
	ops.cargar()
	_mapas = ops.mapas
	var c := ConfigFile.new()
	c.load(GUARDADO)
	sel.contrato = OPCIONES.entero(c.get_value("jugar", "contrato", -1), -1)
	_fondo = Fondo.new()
	_fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fondo)
	if paquetes:
		paquetes.listo.connect(func(_id): Sfx.play_ui("ui_confirm", -8.0))
		paquetes.sueltos_cambio.connect(func():                  # apareció un mapa nuevo mientras se miraba la lista
			if _en == "elegir" and ELEGIR.etapa <= 0:
				ops.sumar_sueltos()
				_elegir.ir(ELEGIR.etapa))
	if _en == "":
		portada()

func _guardar() -> void:
	var c := ConfigFile.new()
	c.load(GUARDADO)                              # lo de las partidas rápidas queda como está
	c.set_value("jugar", "contrato", sel.contrato)
	c.save(GUARDADO)

func _hoja(nombre: String) -> Control:
	if _pag:
		_pag.queue_free()
	_de = _en
	_en = nombre
	_fondo.entera = false
	_elegir = null
	_pag = Control.new()
	_pag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pag)
	_pag.modulate.a = 0.0
	_pag.create_tween().tween_property(_pag, "modulate:a", 1.0, 0.22)
	return _pag


func _pon(p: Control, n: Control, pos: Vector2) -> Control:
	n.position = pos
	p.add_child(n)
	return n

# ------------------------------------------------------------------------------------------------ PORTADA

func portada() -> void:
	var p := _hoja("portada")
	_fondo.velo = 0
	_fondo.luz = 1.0
	_fondo.entera = true
	_fondo.pasar([foto("nightfall", "portada")], 0.0)
	var op := OPER.new()                                        # entre la torre y los carteles de la derecha
	op.name = "Operador"
	op.anchor_left = 1.0
	op.anchor_right = 1.0
	op.offset_left = -MARGEN - 372 - 376
	op.offset_right = -MARGEN - 372 + 24
	op.offset_top = 96
	op.offset_bottom = 716
	op.toco.connect(func(): abrir.emit("preparar"))
	p.add_child(op)
	var ad := Adorno.new()
	ad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.add_child(ad)
	var lo := TextureRect.new()
	lo.texture = load("res://systems/ui/fotos/logo.webp")
	lo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	lo.size = Vector2(364, 116)
	lo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pon(p, lo, Vector2(MARGEN + 10, 12))
	var y := 140.0
	for q in [["EXTRACCIÓN", "Entrás con lo tuyo, juntás y buscás por dónde\nsalir. Lo que perdés, lo perdés de verdad.", "mochila", "nightfall", K.FUERTE, torre, ANCHO, 106.0],
			["CAMPAÑA", "Entrá callado al banco con Alex, que te guía.\nCapítulo 1: la estación.", "gente", "campania", Color(0.62, 0.86, 0.72), campania, ANCHO, 92.0],
			["PARTIDAS RÁPIDAS", "Modo, mapa y reglas a tu gusto.\nTus armas no se pierden.", "duelo", "mer_galeria", K.AZUL, func(): elegir(-1), ANCHO - 104.0, 92.0]]:
		var d0 := Puerta.new()
		d0.name = "Puerta%d" % int(y)
		d0.tit = q[0]
		d0.txt = q[1]
		d0.icono = q[2]
		d0.col = q[4]
		d0.principal = q[4] == K.FUERTE
		d0.foto = foto(q[3], "entrada" if q[3] == "nightfall" else ("portada" if q[3] == "campania" else ops.fotos(q[3])[0]))
		d0.size = Vector2(q[6], q[7])
		d0.pressed.connect(q[5])
		_pon(p, d0, Vector2(MARGEN, y))
		y += q[7] + 8.0
	var b := _alto("AL AZAR", "cambiar", Vector2(96, 92), 36, 17)              # al lado de su puerta: un toque y a jugar
	b.name = "AlAzar"
	b.pressed.connect(al_azar)
	_pon(p, b, Vector2(MARGEN + ANCHO - 96, y - 100.0))
	for f in [[["ENCARGOS", "contrato", "encargos"], ["REFUGIO", "cuartel", "refugio"]], [["ARMERÍA", "fusil", "armeria"], ["TIENDA", "tienda", "tienda"]]]:
		for i in 2:
			var q: Array = f[i]
			b = K.boton(q[0], q[1], Vector2(ANCHO * 0.5 - 5, 54), "", 22)
			b.name = str(q[2]).capitalize()
			b.pressed.connect(func(): abrir.emit(q[2]))
			_pon(p, b, Vector2(MARGEN + i * (ANCHO * 0.5 + 5), y))
			if (q[2] == "refugio" and _refugio_listo()) or (q[2] == "encargos" and _encargo_listo()):             # hay algo para hacer ahí: un punto
				_pon(b, Punto.new(), Vector2(ANCHO * 0.5 - 22, 8))
		y += 61.0
	# EQUIPO DE RÁPIDAS: con qué se entra a las partidas rápidas (lo tuyo y lo que compres), a mano desde acá
	var me := ELEGIR.MiEquipo.new()
	me.name = "MiEquipo"
	me.size = Vector2(ANCHO, 56)
	me.titulo = "MI EQUIPO PARA RÁPIDAS"
	me.pressed.connect(equipo)
	_pon(p, me, Vector2(MARGEN, y))
	y += 64.0
	var x := MARGEN
	for q in [["RANKING", "trofeo", "ranking"], ["CUENTA", "usuario", "cuenta"], ["AJUSTES", "ajustes", "ajustes"], ["SALIR", "salir", "salir"]]:
		b = _alto(q[0], q[1], Vector2((ANCHO - 30.0) * 0.25, 66), 28, 14)
		b.pressed.connect(func(): abrir.emit(q[2]))
		_pon(p, b, Vector2(x, y))
		x += (ANCHO - 30.0) * 0.25 + 10.0
	# arriba a la derecha: quién sos, los avisos y los ajustes
	var h := HBoxContainer.new()
	h.anchor_left = 1.0
	h.anchor_right = 1.0
	h.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	h.offset_left = -MARGEN
	h.offset_right = -MARGEN
	h.offset_top = 18
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var yo := Yo.new()
	yo.op = op
	yo.pressed.connect(func(): abrir.emit("cuenta"))
	h.add_child(yo)
	var av := avisos()
	b = K.boton("", "campana", Vector2(56, 56))
	b.name = "Avisos"
	b.pressed.connect(func(): _ver_avisos(p, av))
	h.add_child(b)
	if av.any(func(q): return q[1] != "anuncio"):
		_pon(b, Punto.new(), Vector2(38, 7))
	b = K.boton("", "ajustes", Vector2(56, 56))
	b.pressed.connect(func(): abrir.emit("ajustes"))
	h.add_child(b)
	# derecha: nivel, encargo y contratos
	var d := VBoxContainer.new()
	d.anchor_left = 1.0
	d.anchor_right = 1.0
	d.offset_left = -MARGEN - 372
	d.offset_right = -MARGEN
	d.offset_top = 92
	d.add_theme_constant_override("separation", 14)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(d)
	var ev = Online.mundo.get("evento") if Online.signed else null
	if ev is Dictionary:                                        # hay un evento para todos: qué es y cuánto le queda
		var ce := PanelContainer.new()
		ce.name = "Evento"
		ce.add_theme_stylebox_override("panel", K.caja_viva(Color(K.NOCHE, 0.92), K.FUERTE, 10))
		var ve := VBoxContainer.new()
		ve.add_theme_constant_override("separation", 0)
		ce.add_child(ve)
		var q := maxf(Time.get_unix_time_from_datetime_string(str(ev.get("hasta", "")).left(19)) - Time.get_unix_time_from_system(), 0.0) / 3600.0
		ve.add_child(K.texto("EVENTO · quedan %s" % ("%d días" % int(q / 24.0) if q > 48.0 else ("%d h" % int(q) if q >= 2.0 else "%d min" % int(q * 60.0))), 15, K.SUAVE, 600))
		ve.add_child(K.texto(str(ev.get("n", "")), 25, K.FUERTE, 800))
		var te := K.texto(str(ev.get("t", "")), 16, K.TEXTO, 500)
		te.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		te.custom_minimum_size.x = 340
		ve.add_child(te)
		d.add_child(ce)
	d.add_child(_jugador())
	var se := PREP.Encargo.new()
	se.custom_minimum_size = Vector2(372, 132)
	se.pressed.connect(func(): abrir.emit("encargos"))
	d.add_child(se)
	d.add_child(_contratos())
	if aviso != "":
		var a := PanelContainer.new()
		a.add_theme_stylebox_override("panel", K.caja_viva(Color(K.NOCHE, 0.92), K.FUERTE, 10))
		var t := K.texto(aviso, 17, K.TEXTO, 500)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 340
		a.add_child(t)
		d.add_child(a)
	var cr := K.texto("Mapas: Blender · texturas y cielos Poly Haven (CC0) · Animaciones: Mixamo · Letra: Barlow (OFL)", 11, Color(K.SUAVE, 0.6), 500)
	cr.anchor_top = 1.0
	cr.anchor_bottom = 1.0
	cr.offset_top = -17
	cr.offset_left = 330
	p.add_child(cr)
	ANUNCIO.al_entrar(self)

## Botón con el icono arriba y el nombre abajo.
func _alto(t: String, ic: String, tam: Vector2, lado: float, letra: int) -> Button:
	var b := K.boton("", "", tam)
	b.size = tam
	var i := _icono(ic, lado, K.TEXTO)
	i.size = Vector2(lado, lado)
	_pon(b, i, Vector2((tam.x - lado) * 0.5, (tam.y - lado - letra - 6.0) * 0.5))
	var l := K.texto(t, letra, K.TEXTO, 700)
	l.size = Vector2(tam.x, letra + 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pon(b, l, Vector2(0, (tam.y + lado - letra - 4.0) * 0.5))
	return b

static func _encargo_listo() -> bool:
	var e: Dictionary = PREP.ENCARGOS.seguido()
	if e.is_empty():
		return false
	var va: Array = PREP.ENCARGOS.va(e)
	return range(e.pide.size()).all(func(j): return va[j] >= int(e.pide[j].n))

## Lo que hay para hacer ahora mismo, de verdad: [texto, pantalla que lo resuelve]. Sin nada que avisar, la campana no lleva punto.
func avisos() -> Array:
	var l := []
	var lu: Dictionary = ANUNCIO.DIA.hoy().get("lugar", {})
	if not lu.is_empty():
		l.append(["Hoy: %s en %s" % [str(lu.n).to_lower(), str(lu.donde).capitalize()], "anuncio"])
	var r := preload("res://systems/modes/refugio.gd")
	if r.hay_diario():
		l.append(["El refugio juntó algo para vos", "refugio"])
	for c in r.datos():
		if r.falta(c.id) == "":
			l.append(["Ya podés mejorar: %s" % str(c.n).to_lower(), "refugio"])
	if _encargo_listo():
		l.append(["Tenés un encargo listo para entregar", "encargos"])
	if str(Profile.equipped.get("primary", "")) == "":
		l.append(["No llevás arma principal", "armeria"])
	if Online.en_linea() and Online.caida:
		l.append(["Se venció tu sesión: volvé a entrar", "cuenta"])
	elif Online.invitado() and Progression.level() >= 3:
		l.append(["Ponele un correo a tu cuenta para no perderla", "cuenta"])
	return l

func _ver_avisos(p: Control, l: Array) -> void:
	var v := p.get_node_or_null("HojaAvisos")
	if v:
		v.queue_free()
		return
	var c := PanelContainer.new()
	c.name = "HojaAvisos"
	c.add_theme_stylebox_override("panel", K.caja_viva(K.NOCHE, K.FUERTE, 10))
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.offset_left = -MARGEN - 372
	c.offset_right = -MARGEN
	c.offset_top = 86
	p.add_child(c)
	var x := VBoxContainer.new()
	x.add_theme_constant_override("separation", 8)
	c.add_child(x)
	x.add_child(K.texto("AVISOS", 18, K.FUERTE, 700))
	if l.is_empty():
		x.add_child(K.texto("Todo al día.", 18, K.SUAVE, 500))
	for q in l:
		var b := K.boton(q[0], "adelante", Vector2(340, 48), "", 17)
		b.pressed.connect(func():
			if q[1] == "anuncio":
				ANUNCIO.mostrar(self)
			else:
				abrir.emit(q[1]))
		x.add_child(b)

static func _refugio_listo() -> bool:
	var r := preload("res://systems/modes/refugio.gd")
	return r.hay_diario() or r.datos().any(func(c): return r.falta(c.id) == "")

## Nivel, experiencia, contra quién jugás y tu especialidad. Los créditos están arriba, en la barra.
const DATOS := preload("res://systems/modes/datos.gd")
const HAB := preload("res://systems/actor/habilidades.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
func _jugador() -> Control:
	var i := Progression.level_info(Profile.xp)
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.86), 10, K.LINEA, 1, 14, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	c.add_child(h)
	var g := Control.new()
	g.custom_minimum_size = Vector2(46, 56)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.draw.connect(func(): Yo.insignia(g, Vector2(23, 28), 25.0))
	h.add_child(g)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	v.add_child(K.texto("NIVEL %d" % int(i.level), 25, K.TEXTO, 800))
	v.add_child(K.texto("%d / %d XP · promedio %s" % [int(i.into), int(i.need), DATOS.kdr_texto("ext" if int(DATOS.de("ext").p) > 0 else "rap")], 15, K.SUAVE, 500))
	var es: Dictionary = ESP.DEFS[ESP.elegida()]
	var esp := K.boton("MEJORAR", str(es.ic), Vector2(0, 46), "", 16)
	esp.name = "TuOperador"
	esp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	esp.pressed.connect(func(): abrir.emit("operador"))
	h.add_child(esp)
	if HAB.hay():                                    # hay una habilidad para subir
		_pon(esp, Punto.new(), Vector2(4, 2))
	return c

func _contratos() -> Control:
	preload("res://systems/modes/premios.gd").limpiar()
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.86), 10, K.LINEA, 1, 16, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	c.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	h.add_child(_icono("contrato", 24, K.FUERTE))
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
		if not ya:
			h.add_child(_icono("apuntar", 18, K.FUERTE))
		t = K.texto(Progression.contract_text(q), 18, K.VERDE if ya else K.TEXTO, 500)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		h.add_child(t)
		if ya:
			h.add_child(_icono("listo", 20, K.VERDE))
		else:
			h.add_child(K.texto("%d/%d" % [int(q.prog), int(q.goal)], 17, K.SUAVE, 600))
		h.add_child(K.texto("+%d CR" % int(q.cr), 17, K.FUERTE, 700))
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

# ------------------------------------------------------------------------------------------------ PARTIDAS RÁPIDAS

## Un toque y a jugar: un modo cualquiera y un mapa aprobado que ya esté bajado, con las reglas recomendadas. No cambia lo que tenías elegido.
func al_azar() -> void:
	var c: Dictionary = ops.al_azar()
	if c.is_empty():
		elegir(0)
	else:
		jugar.emit(c)

## ¿La torre o una operación? (-1) → modo → mapa → reglas → jugar. Sin decir cuál, la que estaba.
func elegir(etapa := -9) -> void:
	ops.sumar_sueltos()
	if paquetes:
		paquetes.pedir_sueltos()
	var p := _hoja("elegir")
	if etapa >= -1:
		ELEGIR.etapa = etapa
	_elegir = ELEGIR.new()
	_elegir.menu = self
	_elegir.paquetes = paquetes
	_elegir.ops = ops
	_elegir.volver.connect(portada)
	_elegir.azar.connect(al_azar)
	_elegir.equipo.connect(equipo)
	_elegir.jugar.connect(func(c): jugar.emit(c))
	p.add_child(_elegir)

## MI EQUIPO para las partidas rápidas.
func equipo() -> void:
	var p := _hoja("equipo")
	_fondo.velo = 0
	_fondo.luz = 1.0
	if ops.modo == "" or _de == "portada":                     # desde la portada: sólo a prepararse; LISTO lleva a elegir la partida
		var s := _preparar()
		_fondo.pasar([foto("mer_galeria", ops.fotos("mer_galeria")[0])], 0.0)
		s.destino = {"t": "Con esto entrás a cualquier partida rápida", "boton": "ELEGIR PARTIDA", "icono": "adelante"}
		s.closed.connect(portada if _de != "elegir" else elegir)
		s.listo.connect(func(): elegir(-1))
		p.add_child(s)
		return
	var c: Dictionary = ops.cfg()
	_fondo.pasar([foto(c.mapa, c.fotos[0])], 0.0)
	var e := _preparar()
	var hay := BotonMapa.estado_de(paquetes, c.mapa) == "listo"
	e.destino = {"t": "%s · %s · %s" % [ops.def(c.modo).corto, c.nombre, ops.gente(c.modo, c.n)], "boton": "JUGAR" if hay else "BAJAR EL MAPA", "icono": "jugar" if hay else "bajar"}
	e.closed.connect(elegir)
	e.listo.connect(func():
		if hay:
			jugar.emit(c)
		else:
			elegir()
			if paquetes:
				paquetes.bajar(c.mapa))
	p.add_child(e)
func _preparar() -> StashScreen:
	var s := StashScreen.new()
	s.rapida = true
	s.tienda.connect(func(): abrir.emit("tienda"))
	s.armeria.connect(func(): abrir.emit("armeria"))
	return s

# ------------------------------------------------------------------------------------------------ EXTRACCIÓN

func _torre() -> String:
	return _mapas.orden.filter(func(i): return _mapas.mapas[i].has("torre"))[0]

## LA CAMPAÑA: de qué va, dónde quedaste y entrar. El equipo lo pone la misión.
func campania() -> void:
	var p := _hoja("campania")
	_fondo.velo = 1
	_fondo.luz = 1.0
	_fondo.pasar([foto("campania", "portada")], 0.0)
	var b := K.boton("", "atras", Vector2(54, 48))
	b.pressed.connect(portada)
	_pon(p, b, Vector2(MARGEN, 24))
	_pon(p, K.texto("CAMPAÑA", 30, K.FUERTE, 800), Vector2(MARGEN + 72, 28))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.anchor_top = 1.0
	v.anchor_bottom = 1.0
	v.offset_left = MARGEN
	v.offset_right = MARGEN + 640
	v.offset_bottom = -40
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.add_child(v)
	v.add_child(K.texto("CAPÍTULO 1", 22, K.SUAVE, 700))
	v.add_child(K.texto("LA ESTACIÓN", 58, K.TEXTO, 800))
	var t := K.texto("Alguien va a vender una lista: testigos protegidos y los nombres de los nuestros. Sos Oliver. Entrás con Alex por la estación mientras Bruno y Dante caen sobre la azotea. Escuchalo: sabe cuándo esperar y cuándo tirar. Si hacés ruido, vienen todos.", 19, K.TEXTO, 500)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 620
	v.add_child(t)
	var g: Dictionary = load("res://systems/campania/mision.gd").leer()
	var paso := int(g.get("paso", 0))
	var cfg := {"mapa": "nightfall", "modo": "campania", "n": 0, "tam": "", "variante": "", "mundo": true, "nombre": "LA ESTACIÓN", "modo_n": "CAMPAÑA · CAPÍTULO 1", "capitulo": "c1", "fotos": ["estacion"]}
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 12)
	v.add_child(f)
	var j := BotonMapa.new()
	j.paquetes = paquetes
	j.id = "nightfall"
	j.custom_minimum_size.x = 380
	j.texto = "EMPEZAR" if paso == 0 else "SEGUIR DONDE QUEDÉ"
	j.icono = "jugar"
	j.listo.connect(func(): jugar.emit(cfg))
	f.add_child(j)
	if paso > 0:
		var d := K.boton("DESDE CERO", "cambiar", Vector2(220, 60), "", 20)
		d.pressed.connect(func():
			load("res://systems/campania/mision.gd").anotar_en(g.merged({"paso": 0}, true))
			campania())
		f.add_child(d)

## El edificio, el contrato y PREPARAR EQUIPO.
func torre() -> void:
	var p := _hoja("torre")
	_fondo.velo = 1
	_fondo.luz = 1.0
	var b := K.boton("", "atras", Vector2(54, 48))
	b.pressed.connect(portada)
	_pon(p, b, Vector2(MARGEN, 24))
	_pon(p, K.texto("EXTRACCIÓN", 30, K.FUERTE, 800), Vector2(MARGEN + 72, 28))
	_pon(p, K.texto("elegí el contrato y prepará tu equipo", 18, K.SUAVE, 500), Vector2(MARGEN + 72 + K.letra(800).get_string_size("EXTRACCIÓN", HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 16, 38))
	_ficha = Control.new()
	_ficha.position = Vector2(MARGEN, 92)
	_ficha.size = Vector2(620, 460)
	_ficha.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(_ficha)
	var c := PanelContainer.new()
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.offset_left = -MARGEN - 440
	c.offset_right = -MARGEN
	c.offset_top = 24
	c.offset_bottom = 690
	c.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.8), 2, K.LINEA, 1, 18, 12))
	p.add_child(c)
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 8)
	c.add_child(_panel)
	_fondo.pasar([foto(_torre(), ops.fotos(_torre())[0])], 0.0)
	_armar_ficha()
	_armar_panel()

func _armar_ficha() -> void:
	for h in _ficha.get_children():
		h.queue_free()
	PREP.ficha(self, _ficha, _mapas.mapas[_torre()])

func _titulo(t: String) -> void:
	_panel.add_child(K.texto(t, 15, K.SUAVE, 600))

func _armar_panel() -> void:
	for h in _panel.get_children():
		h.queue_free()
	PREP.panel(self, _panel)
	var hueco := Control.new()
	hueco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(hueco)
	var j := BotonMapa.new()
	j.paquetes = paquetes
	j.id = _torre()
	j.texto = "PREPARAR EQUIPO"
	j.icono = "mochila"
	j.listo.connect(func():
		_guardar()
		abrir.emit("preparar"))
	_panel.add_child(j)
	_jugar = j.boton
	PREP.prestado(self, _panel, j)

## La extracción elegida (scenes/main.gd la guarda mientras se prepara el equipo).
func cfg_actual() -> Dictionary:
	return PREP.cfg(sel, _mapas.mapas[_torre()])

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree() and not load("res://systems/ui/comprar_ui.gd").abierta():
		match _en:
			"torre", "campania": portada()
			"equipo":
				if _de != "elegir" and (_de == "portada" or ops.modo == ""): portada()
				else: elegir()
			"elegir": _elegir.atras()

# ================================================================================================ dibujos

## Foto a pantalla completa que se acerca muy de a poco y pasa a la siguiente fundiéndose. Encima, sombra para que se lea.
class Fondo extends Control:
	var fotos: Array = []
	var cada := 0.0
	var i := 0
	var t := 0.0
	var antes: Texture2D
	var fundido := 1.0
	var velo := 0                                     ## 0 sombra a la izquierda · 1 también abajo · 2 ninguna (con la foto apagada)
	var luz := 1.0                                    ## la foto misma más oscura: nada encima de toda la pantalla
	var _l := 1.0
	var base := Color(0.035, 0.047, 0.062)
	var entera := false                                ## la portada: la foto entera de arriba a abajo (el cartel de la torre y el piso), los costados en espejo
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
		i = 0
		t = 0.0
		fundido = 0.0 if antes != null and antes != fotos[i] else 1.0
	## Sin foto: un color y nada más.
	func liso(c: Color) -> void:
		fotos = []
		antes = null
		fundido = 1.0
		base = c.darkened(0.3)
	func _process(dt: float) -> void:
		t += dt
		fundido = minf(fundido + dt / 0.6, 1.0)
		_l = move_toward(_l, luz, dt * 3.0)
		if cada > 0.0 and t > cada and fotos.size() > 1:
			antes = fotos[i]
			i = (i + 1) % fotos.size()
			t = 0.0
			fundido = 0.0
		queue_redraw()
	func _una(f: Texture2D, k: float, a: float) -> void:
		var fs := f.get_size()
		var e := maxf(size.x / fs.x, size.y / fs.y) * k
		draw_texture_rect(f, Rect2((size - fs * e) * Vector2(0.5, 0.5), fs * e), false, Color(_l, _l, _l, a))
	func _draw() -> void:
		if fotos.is_empty():
			draw_rect(Rect2(Vector2.ZERO, size), Color(base.r * _l, base.g * _l, base.b * _l))
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.047, 0.062))
		if fundido < 1.0 and antes:
			_una(antes, 1.06, 1.0)
		if entera:
			var f: Texture2D = fotos[i]
			var fs := f.get_size()
			var an := size.y * fs.x / fs.y
			var x0 := clampf(size.x - an - 100.0, 0.0, maxf(size.x - an, 0.0))
			var cl := Color(_l, _l, _l, fundido)
			draw_texture_rect(f, Rect2(x0, 0, an, size.y), false, cl)
			var k := fs.y / size.y
			for lado in [[0.0, x0, 0.0], [x0 + an, size.x - x0 - an, fs.x]]:
				if lado[1] > 0.5:                                  # lo que falta, el borde de la foto dado vuelta
					var u: float = lado[1] * k
					var xa: float = lado[0]
					var xb: float = xa + lado[1]
					var ua: float = u if lado[2] == 0.0 else fs.x
					var ub: float = 0.0 if lado[2] == 0.0 else fs.x - u
					draw_polygon(PackedVector2Array([Vector2(xa, 0), Vector2(xb, 0), Vector2(xb, size.y), Vector2(xa, size.y)]), PackedColorArray([cl]),
						PackedVector2Array([Vector2(ua / fs.x, 0), Vector2(ub / fs.x, 0), Vector2(ub / fs.x, 1), Vector2(ua / fs.x, 1)]), f)
			draw_texture_rect(_sombra, Rect2(0, 0, size.x * 0.50, size.y), false)
			return
		_una(fotos[i], 1.02 + 0.05 * (1.0 - exp(-t * 0.12)), fundido)
		if velo == 2:
			return
		draw_texture_rect(_sombra, Rect2(0, 0, size.x * 0.62, size.y), false)
		if velo == 1:
			draw_set_transform(Vector2(0, size.y), -PI / 2.0)
			draw_texture_rect(_sombra, Rect2(0, 0, 330, size.x), false)
			draw_set_transform(Vector2.ZERO)

## Cada mundo del juego, en la portada: su foto, qué es y su color.
class Puerta extends BaseButton:
	var tit := ""
	var txt := ""
	var icono := ""
	var col := Color.WHITE
	var foto: Texture2D
	var principal := false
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
		var q := 12.0
		var cae := 14.0 if principal else 0.0                       # la principal, con el costado derecho en diagonal
		var pts := PackedVector2Array([Vector2(0, q), Vector2(q, 0), Vector2(size.x - q, 0), Vector2(size.x, q), Vector2(size.x - cae, size.y - q), Vector2(size.x - cae - q, size.y), Vector2(q, size.y), Vector2(0, size.y - q)])
		var lin := pts.duplicate()
		lin.append(pts[0])
		for w in [[9.0, 0.07], [5.0, 0.13]]:                          # el resplandor
			draw_polyline(lin, Color(col, float(w[1]) * (1.8 if toca else 1.0) * (1.0 if principal else 0.6)), w[0])
		if foto:
			var fs := foto.get_size()
			var h := fs.x * size.y / size.x
			PRAP.K.recorte(self, foto, pts, r, Rect2(0, clampf((fs.y - h) * 0.6, 0, fs.y), fs.x, minf(h, fs.y)), Color(1.15, 1.15, 1.15) if toca else Color(0.92, 0.92, 0.92))
		PRAP.K.recorte(self, _somb, pts, r, Rect2(Vector2.ZERO, _somb.get_size()))
		draw_colored_polygon(PackedVector2Array([Vector2(0, q), Vector2(q, 0), Vector2(66, 0), Vector2(66, size.y), Vector2(q, size.y), Vector2(0, size.y - q)]), Color(col, 0.14))
		PRAP.K.pinta_icono(self, icono, Vector2(33, size.y * 0.5), 40, col if principal else PRAP.K.TEXTO)
		var n := txt.count("\n") + 1
		var y := (size.y - (34.0 + n * 21.0)) * 0.5 + 29.0
		PRAP.K.pinta(self, tit, Vector2(80, y), 34 if principal else 29, PRAP.K.TEXTO, 0, 800)
		y += 25.0
		for l in txt.split("\n"):
			PRAP.K.pinta(self, l, Vector2(81, y), 16, Color(PRAP.K.TEXTO, 0.88), 0, 500)
			y += 21.0
		if principal:                                                  # » »
			for k in 2:
				var c := Vector2(size.x - 44 + k * 11, 34)
				draw_polyline(PackedVector2Array([c + Vector2(-5, -9), c + Vector2(4, 0), c + Vector2(-5, 9)]), col, 3.0, true)
		draw_polyline(lin, Color(col, 1.0 if toca else 0.85) if principal else Color(PRAP.K.TEXTO.lerp(col, 0.5), 0.9 if toca else 0.55), 2.0 if principal or toca else 1.2, true)
		draw_polyline(PackedVector2Array([Vector2(1, size.y * 0.6), pts[0], pts[1], Vector2(size.x * 0.3, 0)]), col, 3.0, true)      # la esquina encendida

## Punto ámbar: hay algo para hacer.
class Punto extends Control:
	func _init() -> void:
		size = Vector2(12, 12)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_circle(Vector2(6, 6), 9.0, Color(PRAP.K.FUERTE, 0.25))
		draw_circle(Vector2(6, 6), 5.0, PRAP.K.FUERTE)

## La barra de arriba: la cara de tu operador, quién sos, el nivel y los créditos.
class Yo extends BaseButton:
	var op
	func _init() -> void:
		custom_minimum_size = Vector2(404, 56)
		focus_mode = Control.FOCUS_NONE
		pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	func _process(_dt: float) -> void:
		queue_redraw()
	static func insignia(ci: CanvasItem, c: Vector2, l: float) -> void:
		var e := PackedVector2Array([c + Vector2(-0.8, -0.95) * l, c + Vector2(0, -1.1) * l, c + Vector2(0.8, -0.95) * l, c + Vector2(0.8, 0.45) * l, c + Vector2(0, 1.1) * l, c + Vector2(-0.8, 0.45) * l])
		ci.draw_colored_polygon(e, Color(PRAP.K.FUERTE, 0.10))
		e.append(e[0])
		ci.draw_polyline(e, PRAP.K.FUERTE, 2.2, true)
		for k in 3:
			var y := (-0.38 + k * 0.38) * l
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.42 * l, y - 0.12 * l), c + Vector2(0, y + 0.16 * l), c + Vector2(0.42 * l, y - 0.12 * l)]), PRAP.K.TEXTO if k < 2 else PRAP.K.FUERTE, 3.0, true)
	func _draw() -> void:
		var k := PRAP.K
		k.placa(self, Rect2(Vector2.ZERO, size), Color(k.NOCHE, 0.88), Color(k.FUERTE, 0.55) if is_pressed() or is_hovered() else k.LINEA, 1.0, 10)
		var r := Rect2(4, 4, 48, 48)
		k.placa(self, r, Color(0.13, 0.16, 0.20), Color(k.TEXTO, 0.5), 1.0, 8)
		var t: Texture2D = op.imagen() if is_instance_valid(op) else null
		if t and t.get_width() > 8:
			k.recorte(self, t, k.contorno(r.grow(-1), 7.0), r.grow(-1), op.cara())
		var i := Progression.level_info(Profile.xp)
		var n: String = Online.player_name if Online.player_name != "" else ("Sin conexión" if Online.modo() == "local" else "Operador")
		var m := 21
		while k.letra(700).get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, m).x > 120.0 and m > 13:
			m -= 1
		k.pinta(self, n, Vector2(64, 25), m, k.TEXTO, 0, 700, false)
		k.pinta(self, "NV. %d" % int(i.level), Vector2(64, 46), 17, k.FUERTE, 0, 700, false)
		k.pinta(self, "%d / %d XP" % [int(i.into), int(i.need)], Vector2(252, 25), 14, k.SUAVE, 2, 500, false)
		draw_rect(Rect2(122, 37, 130, 6), Color(1, 1, 1, 0.16))
		draw_rect(Rect2(122, 37, 130 * clampf(float(i.into) / maxf(float(i.need), 1.0), 0, 1), 6), k.FUERTE)
		k.pinta_icono(self, "moneda", Vector2(280, 28), 24, k.FUERTE)
		var cr: String = Armory._fmt(Profile.credits) + " CR"
		k.pinta(self, cr, Vector2(297, 36), mini(23, int(23.0 * 98.0 / maxf(k.letra(700).get_string_size(cr, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x, 1.0))), k.FUERTE, 0, 700, false)

## El marco de abajo: una línea fina con escalones y rayas de obra en las puntas.
class Adorno extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var h := size.y
		var w := size.x
		var c: Color = PRAP.K.FUERTE
		for s in [[0.0, 1.0], [w, -1.0]]:
			var x: float = s[0]
			var d: float = s[1]
			var l := PackedVector2Array([Vector2(x, h - 30), Vector2(x + 210 * d, h - 30), Vector2(x + 236 * d, h - 6), Vector2(x + w * 0.5 * d, h - 6)])
			draw_colored_polygon(PackedVector2Array([Vector2(x, h - 30), Vector2(x + 210 * d, h - 30), Vector2(x + 236 * d, h - 6), Vector2(x + 236 * d, h), Vector2(x, h)]), Color(PRAP.K.NOCHE, 0.85))
			draw_polyline(l, Color(PRAP.K.TEXTO, 0.28), 1.2, true)
			draw_line(l[0], Vector2(x + 90 * d, h - 30), c, 2.0)
			for k in 5:
				var a: float = x + (28 + k * 26) * d
				draw_colored_polygon(PackedVector2Array([Vector2(a + 14, h - 23), Vector2(a + 27, h - 23), Vector2(a + 13, h - 6), Vector2(a, h - 6)]), Color(c, 0.75 - k * 0.12))
