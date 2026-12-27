extends Control
## MENÚ DEL JUEGO. Desde la 0.99.7, dos mundos que no se mezclan (dueño 25/12/2026: «extracción es un mundo aparte»), sobre las fotos renderizadas de los mapas:
##  · PORTADA: EXTRACCIÓN y PARTIDAS RÁPIDAS, Armería, Tienda, Ranking, nivel y contratos del día.
##  · TORRE (extracción): el contrato y PREPARAR EQUIPO (systems/ui/preparar_incursion.gd → alijo → LISTO).
##  · EQUIPO (partidas rápidas): con qué se entra (systems/ui/preparar_rapida.gd), sin alijo ni mochila.
##  · ELEGIR (partidas rápidas): modo → mapa → reglas → jugar (systems/ui/elegir_partida.gd); qué se puede y qué está elegido, en systems/ui/opciones_partida.gd.
## Datos: data/mapas.json (tools/mapas/catalogo_menu.py), systems/ui/fotos/. Lo que se baja: systems/core/paquetes.gd.
## Emite `jugar(cfg)` y `abrir(pantalla)`; scenes/main.gd hace el resto. Sin class_name (paquete de código).

signal jugar(cfg: Dictionary)
signal abrir(que: String)

const K := preload("res://systems/ui/kit_ui.gd")
const PREP := preload("res://systems/ui/preparar_incursion.gd")
const GUARDADO := "user://menu.cfg"
const MARGEN := 48.0
const ANCHO := 400.0
const PRAP := preload("res://systems/ui/preparar_rapida.gd")
const ELEGIR := preload("res://systems/ui/elegir_partida.gd")
const OPCIONES := preload("res://systems/ui/opciones_partida.gd")
const BotonMapa := preload("res://systems/ui/boton_mapa.gd")

var paquetes                                  ## systems/core/paquetes.gd (lo pasa main: sigue bajando aunque se cierre el menú)
var aviso := ""
var sel := {"contrato": -1, "liviano": false}                   ## lo elegido para la extracción
var ops                                       ## lo elegido para las partidas rápidas (systems/ui/opciones_partida.gd)
var _mapas := {}
var _fondo: Fondo
var _pag: Control
var _en := ""
var _ficha: Control
var _panel: VBoxContainer
var _jugar: Button                            ## PREPARAR EQUIPO (o bajar la torre)
var _elegir: Control
static var _tex := {}

## Lo que pasa por la portada: el edificio de noche y, entre medio, algunos de sus lugares (nueve fotos y no todas: cada una son 3,7 MB en la placa).
const PORTADA := [["nightfall", "portada"], ["mer_galeria", "portada"], ["mer_estacion", "portada"], ["nightfall", "entrada"], ["mer_banco", "portada"], ["mer_terraza", "portada"],
	["nightfall", "alta"], ["mer_laboratorio", "portada"], ["mer_cocheras", "portada"]]
## Foto de un mapa: la del menú o, si no hay, la que venga adentro del paquete del mapa. null = todavía no hay (se vuelve a buscar: puede llegar con la descarga).
static func foto(id: String, n: String) -> Texture2D:
	var k := id + "_" + n
	if not _tex.has(k):
		for r in ["res://systems/ui/fotos/%s.webp" % k, "res://assets/mapas/%s/%s.webp" % [id, n]]:
			if ResourceLoader.exists(r):
				_tex[k] = load(r)
				break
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
	sel.liviano = bool(c.get_value("jugar", "liviano", false))
	_fondo = Fondo.new()
	_fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fondo)
	if paquetes:
		paquetes.listo.connect(func(_id): Sfx.play_ui("ui_confirm", -8.0))
	if _en == "":
		portada()

func _guardar() -> void:
	var c := ConfigFile.new()
	c.load(GUARDADO)                              # lo de las partidas rápidas queda como está
	c.set_value("jugar", "contrato", sel.contrato)
	c.set_value("jugar", "liviano", sel.liviano)
	c.save(GUARDADO)

func _hoja(nombre: String) -> Control:
	if _pag:
		_pag.queue_free()
	_en = nombre
	_elegir = null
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
	_fondo.luz = 1.0
	_fondo.pasar(PORTADA.map(func(x): return foto(x[0], x[1])), 9.0)
	_pon(p, K.texto("EXTRACCIÓN", 31, K.TEXTO, 500), Vector2(MARGEN + 3, 28))
	_pon(p, K.texto("VERTICAL", 84, K.TEXTO, 800), Vector2(MARGEN, 48))
	_linea(p, Vector2(MARGEN + 3, 156), 64, K.FUERTE, 4)
	var y := 176.0
	for q in [["EXTRACCIÓN", "Entrás con lo tuyo, juntás y buscás por dónde salir.\nLo que perdés, lo perdés de verdad.", "mochila", "nightfall", K.FUERTE, torre],
			["PARTIDAS RÁPIDAS", "Elegís el modo, el mapa y las reglas.\nTus armas no se pierden.", "duelo", "mer_galeria", K.AZUL, func(): elegir(0)]]:
		var d0 := Puerta.new()
		d0.tit = q[0]
		d0.txt = q[1]
		d0.icono = q[2]
		d0.col = q[4]
		d0.foto = foto(q[3], ops.fotos(q[3])[0])
		d0.size = Vector2(ANCHO, 118)
		d0.pressed.connect(q[5])
		_pon(p, d0, Vector2(MARGEN, y))
		y += 128.0
	var b := K.boton("", "", Vector2(96, 118), "", 14)              # al lado de su puerta: un toque y a jugar
	b.name = "AlAzar"
	b.add_theme_stylebox_override("normal", K.caja(Color(K.NOCHE, 0.86), 0, Color(K.AZUL, 0.45), 1))
	b.pressed.connect(al_azar)
	_pon(p, b, Vector2(MARGEN + ANCHO + 8, y - 128.0))
	var ia := _icono("cambiar", 34, K.AZUL)
	ia.size = Vector2(34, 34)
	_pon(b, ia, Vector2(31, 26))
	var ta := K.texto("AL AZAR", 18, K.TEXTO, 700)
	ta.size = Vector2(96, 24)
	ta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pon(b, ta, Vector2(0, 70))
	y += 2.0
	for f in [[["ENCARGOS", "contrato", "encargos"], ["REFUGIO", "cuartel", "refugio"]], [["ARMERÍA", "fusil", "armeria"], ["TIENDA", "tienda", "tienda"]]]:
		for i in 2:
			var q: Array = f[i]
			b = K.boton(q[0], q[1], Vector2(ANCHO * 0.5 - 4, 68), "", 22)
			b.name = str(q[2]).capitalize()
			b.pressed.connect(func(): abrir.emit(q[2]))
			_pon(p, b, Vector2(MARGEN + i * (ANCHO * 0.5 + 4), y))
			if q[2] == "refugio" and _refugio_listo():             # hay algo para hacer ahí: un punto
				var pt := ColorRect.new()
				pt.color = K.FUERTE
				pt.size = Vector2(10, 10)
				_pon(b, pt, Vector2(ANCHO * 0.5 - 22, 8))
		y += 76.0
	var x := MARGEN
	for q in [["RANKING", "trofeo", "ranking"], ["CUENTA", "usuario", "cuenta"], ["AJUSTES", "ajustes", "ajustes"], ["SALIR", "salir", "salir"]]:
		b = K.boton("", q[1], Vector2(94, 50), "", 14)
		b.pressed.connect(func(): abrir.emit(q[2]))
		_pon(p, b, Vector2(x, y + 4))
		var t := K.texto(q[0], 13, K.SUAVE, 500)
		t.size = Vector2(94, 18)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pon(p, t, Vector2(x, y + 56))
		x += 102.0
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
	var se := PREP.Encargo.new()
	se.custom_minimum_size = Vector2(372, 104)
	se.pressed.connect(func(): abrir.emit("encargos"))
	d.add_child(se)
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

static func _refugio_listo() -> bool:
	var r := preload("res://systems/modes/refugio.gd")
	return r.hay_diario() or r.datos().any(func(c): return r.falta(c.id) == "")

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

# ------------------------------------------------------------------------------------------------ PARTIDAS RÁPIDAS

## Un toque y a jugar: un modo cualquiera y un mapa aprobado que ya esté bajado, con las reglas recomendadas. No cambia lo que tenías elegido.
func al_azar() -> void:
	var c: Dictionary = ops.al_azar()
	if c.is_empty():
		elegir(0)
	else:
		jugar.emit(c)

## Modo → mapa → reglas → jugar. `etapa` = -1 deja la que estaba.
func elegir(etapa := -1) -> void:
	var p := _hoja("elegir")
	if etapa >= 0:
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
	if ops.modo == "":
		elegir(0)
		return
	var p := _hoja("equipo")
	_fondo.velo = 0
	_fondo.luz = 1.0
	var c: Dictionary = ops.cfg()
	_fondo.pasar([foto(c.mapa, c.fotos[0])], 0.0)
	var e := PRAP.new()
	var hay := BotonMapa.estado_de(paquetes, c.mapa) == "listo"
	e.destino = {"t": "%s · %s · %s" % [ops.def(c.modo).corto, c.nombre, ops.gente(c.modo, c.n)], "boton": "JUGAR" if hay else "BAJAR EL MAPA", "icono": "jugar" if hay else "bajar"}
	e.volver.connect(elegir)
	e.abrir.connect(func(q): abrir.emit(q))
	e.jugar.connect(func():
		if hay:
			jugar.emit(c)
		else:
			elegir()
			if paquetes:
				paquetes.bajar(c.mapa))
	p.add_child(e)

# ------------------------------------------------------------------------------------------------ EXTRACCIÓN

func _torre() -> String:
	return _mapas.orden.filter(func(i): return _mapas.mapas[i].has("torre"))[0]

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
	j.tambien = "liviano" if bool(sel.liviano) else ""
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
	if q == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree():
		match _en:
			"torre": portada()
			"equipo": elegir()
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
