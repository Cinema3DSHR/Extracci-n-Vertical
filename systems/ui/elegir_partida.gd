extends Control
## PARTIDAS RÁPIDAS en cuatro etapas y siempre en este orden (dueño 26/12/2026, docs/REGLAMENTO_MAPAS.md §2): MODO → MAPA → REGLAS → JUGAR.
##  · Los pasos quedan arriba con lo elegido en cada uno; tocar uno ya hecho vuelve a él. Elegir un modo pasa solo a los mapas; elegir un mapa pasa a las reglas, ya puestas
##    en lo recomendado, y desde ahí se puede JUGAR sin pasar por el resumen.
##  · Todo sale de los datos (systems/ui/opciones_partida.gd): esta pantalla dibuja lo que haya sin saber qué significa. Lo que falte (medidas, rasgos, foto) no se muestra.
## La crea menu_principal.gd, que pone la foto de fondo y escucha las señales. Sin class_name (paquete de código).

signal jugar(cfg: Dictionary)
signal equipo
signal azar
signal volver

const K := preload("res://systems/ui/kit_ui.gd")
const PRAP := preload("res://systems/ui/bolsa_ui.gd")
const BotonMapa := preload("res://systems/ui/boton_mapa.gd")
const PASOS := ["MODO", "MAPA", "REGLAS", "JUGAR"]
const AYUDA := ["elegí qué jugar", "elegí dónde", "a tu gusto", "todo listo"]
const MARGEN := 48.0
const ARRIBA := 92.0                          ## donde termina el encabezado
const ABAJO := 16.0
const HUECO := 12.0
const LEE := 18                                ## letra más chica de lo que hay que leer (pantalla de 1600×720 en un teléfono de 6,7")
const DICE := 16                               ## y de lo secundario. Si no entra se acorta el texto, nunca la letra

static var etapa := 0                         ## queda donde estaba al volver de MI EQUIPO, la tienda o la armería

var menu                                      ## menu_principal.gd: la foto de fondo
var paquetes
var ops                                       ## systems/ui/opciones_partida.gd
var _hecho := 0                               ## hasta qué paso está todo elegido
var _tam := Vector2.ZERO
var _pasos: Array = []
var _azar: Button
var _cuerpo: Control
var _panel: PanelContainer
var _filas: VBoxContainer                     ## las reglas (se rearman al tocar algo)
var _recomendado: Button
var _plano: Plano
var _alto_boton := 48.0
var _nota := ""                               ## por qué se movió la cantidad de jugadores
var _sin_foto: Array = []                     ## tarjetas que esperan su foto: se cargan de a una por cuadro
var _foto_i := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if etapa >= 0 and ops.modo != "":
		ops.grupo = ops.grupo_de(str(ops.c().mapa))
	_hecho = 3 if ops.modo != "" else 0            # si ya se jugó algo, los pasos vienen hechos con eso: se puede ir directo a cualquiera
	etapa = mini(etapa, _hecho)
	if ops.mundos().size() < 2:
		etapa = maxi(etapa, 0)
	elif etapa == 0 and ops.lista_modos().size() == 1:
		etapa = mini(1, _hecho)
	_armar()
	get_viewport().size_changed.connect(_armar)

func _armar() -> void:
	if get_viewport_rect().size == _tam:
		return
	_tam = get_viewport_rect().size
	for h in get_children():
		h.queue_free()
	_cuerpo = null
	_cabeza()
	ir(etapa)

func atras() -> void:
	if etapa < 0 or (etapa == 0 and ops.mundos().size() < 2):
		volver.emit()
	elif etapa == 1 and ops.lista_modos().size() == 1:      # con un solo modo no hay nada que elegir en ese paso
		ir(-1)
	else:
		ir(etapa - 1)

func ir(e: int) -> void:
	var lado := signf(e - etapa)
	etapa = e
	_hecho = maxi(_hecho, e)
	_sin_foto = []
	_foto_i = 0
	_nota = ""
	if _cuerpo:
		_cuerpo.queue_free()
	_cuerpo = Control.new()
	_cuerpo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cuerpo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cuerpo)
	_poner_foto()
	match e:
		-1: _los_mundos()
		0: _los_modos()
		1: _los_mapas()
		2: _las_reglas()
		3: _confirmar()
	_azar.visible = e <= 0
	for p in _pasos:                                    # los pasos empiezan cuando ya se sabe en qué mundo
		p.visible = e >= 0
	if e < 0:
		_hecho = maxi(_hecho, 0)
	_ver_pasos()
	if lado != 0.0:                                     # entra corrido desde el lado al que se va
		var t := _cuerpo.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(_cuerpo, "position:x", 0.0, 0.2).from(36.0 * lado)
		t.tween_property(_cuerpo, "modulate:a", 1.0, 0.16).from(0.0)

func _process(_dt: float) -> void:
	if not _sin_foto.is_empty():
		var t = _sin_foto.pop_front()
		if is_instance_valid(t):
			t.tapa = menu.foto(t.id, ops.fotos(t.id)[0])

func _poner_foto() -> void:
	var id := str(ops.c().get("mapa", "mer_galeria"))
	var f: Array = ops.fotos(id)
	var t: Texture2D = menu.foto(id, f[_foto_i % f.size()])
	if t:
		menu._fondo.pasar([t], 0.0)
	else:
		menu._fondo.liso(color_de(id))
	menu._fondo.velo = [2, 2, 0, 1][maxi(etapa, 0)]
	menu._fondo.luz = [0.16, 0.16, 0.6, 1.0][maxi(etapa, 0)]

func _pon(n: Control, p: Vector2, en: Control = null) -> Control:
	n.position = p
	(en if en else _cuerpo).add_child(n)
	return n

func _parrafo(t: String, tam: int, c: Color, ancho: float) -> Label:
	var l := K.texto(t, tam, c, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size = Vector2(ancho, 10)
	return l

## Lista que se desplaza con el dedo si no entra, con una hoja adentro donde se acomoda a mano.
func _rollo(alto_total: float) -> Control:
	var sc := SafeScroll.new()
	sc.size = Vector2(_tam.x - MARGEN * 2.0 + 12.0, _tam.y - ARRIBA - ABAJO)
	_pon(sc, Vector2(MARGEN, ARRIBA))
	var h := Control.new()
	h.custom_minimum_size = Vector2(_tam.x - MARGEN * 2.0, alto_total)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(h)
	return h

## El tamaño de letra con que un texto entra en ese ancho, sin bajar de `minimo`.
static func entra(t: String, peso: int, tam: int, ancho: float, minimo := LEE) -> int:
	while tam > minimo and K.letra(peso).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > ancho:
		tam -= 1
	return tam

## Un renglón que entra: primero se achica hasta `minimo`, después se corta con puntos suspensivos. Devuelve el ancho.
static func linea(c: CanvasItem, t: String, p: Vector2, ancho: float, tam: int, col: Color, peso := 600, minimo := LEE, sombra := false) -> float:
	tam = entra(t, peso, tam, ancho, minimo)
	var r := t
	while r.length() > 1 and K.letra(peso).get_string_size(r + ("" if r == t else "…"), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > ancho:
		r = r.left(-1).strip_edges()
	return K.pinta(c, r if r == t else r + "…", p, tam, col, 0, peso, sombra)

## Varios renglones. Si no entra en `lineas` se van las últimas frases enteras (o los últimos rasgos); si es una sola, las últimas palabras.
static func parrafo(c: CanvasItem, t: String, p: Vector2, ancho: float, lineas: int, col: Color) -> void:
	var f := K.letra(500)
	var largo := func(x: String) -> bool: return f.get_multiline_string_size(x, HORIZONTAL_ALIGNMENT_LEFT, ancho, LEE).y > f.get_height(LEE) * (lineas + 0.5)
	for sep in [" · ", ". "]:
		while largo.call(t) and t.contains(sep):
			t = t.left(t.rfind(sep)) + ("." if sep == ". " else "")
	if largo.call(t):
		while largo.call(t + "…") and t.contains(" "):
			t = t.left(t.rfind(" "))
		t += "…"
	c.draw_multiline_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, ancho, LEE, lineas, col)

## El color de un mapa que todavía no tiene foto: uno apagado, siempre el mismo para el mismo tema.
func color_de(id: String) -> Color:
	var f: Dictionary = ops.ficha(id)
	return Color.from_string(str(f.get("color", "")), Color.from_hsv((absi(hash(str(f.get("tema", id)))) % 360) / 360.0, 0.42, 0.34))

# ------------------------------------------------------------------------------------------------ encabezado: los cuatro pasos

func _cabeza() -> void:
	var b := K.boton("", "atras", Vector2(54, 48))
	b.name = "Atras"
	b.pressed.connect(atras)
	_pon(b, Vector2(MARGEN, 24), self)
	_pon(K.texto("PARTIDAS RÁPIDAS", 30, K.AZUL, 800), Vector2(MARGEN + 72, 28), self)
	var x := MARGEN + 72 + K.letra(800).get_string_size("PARTIDAS RÁPIDAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 28.0
	var w := minf((_tam.x - MARGEN - 318.0 - x) / 4.0, 236.0)
	_pasos = []
	for i in 4:
		var p := Paso.new()
		p.yo = self
		p.i = i
		p.size = Vector2(w - 8.0, 52)
		p.pressed.connect(func():
			if i != etapa and i <= _hecho:
				ir(i))
		_pon(p, Vector2(x + w * i, 22), self)
		_pasos.append(p)
	_azar = K.boton("AL AZAR", "cambiar", Vector2(134, 48), "", 18)
	_azar.pressed.connect(func(): azar.emit())
	_pon(_azar, Vector2(_tam.x - MARGEN - 134 - 160, 24), self)
	var q := K.boton("MI EQUIPO", "fusil", Vector2(152, 48), "", 18)               # en todos los pasos (dueño 27/12/2026: «¿puedo equiparme con lo que tengo o sólo en extracción?»)
	q.name = "MiEquipoArriba"
	for st in ["normal", "hover"]:
		q.add_theme_stylebox_override(st, K.caja(Color(K.AZUL, 0.16 if st == "normal" else 0.28), 8, Color(K.AZUL, 0.7), 1, 10))
	q.pressed.connect(func(): equipo.emit())
	_pon(q, Vector2(_tam.x - MARGEN - 152, 24), self)

func _ver_pasos() -> void:
	for p in _pasos:
		p.queue_redraw()

## Qué se eligió en cada paso.
func _elegido(i: int) -> String:
	match i:
		0: return str(ops.def(ops.modo).get("corto", ""))
		1: return str(ops.mapa(str(ops.c().get("mapa", ""))).get("nombre", ""))
		2: return ops.gente(ops.modo, ops.c().n)
	return AYUDA[3] if BotonMapa.estado_de(paquetes, str(ops.c().get("mapa", ""))) == "listo" else "falta bajar el mapa"

# ------------------------------------------------------------------------------------------------ 0 · ¿LA TORRE, UNA OPERACIÓN O UN EXTRA?

func _los_mundos() -> void:
	var l: Array = ops.mundos()
	var w := (_tam.x - MARGEN * 2.0 - (l.size() - 1) * HUECO) / l.size()
	var alto := minf(_tam.y - ARRIBA - ABAJO, 640.0)
	for i in l.size():
		var b := Mundo.new()
		b.yo = self
		b.q = l[i]
		b.id = "nightfall" if l[i].id == "meridiano" else str(l[i].mapas[0])
		b.size = Vector2(w, alto)
		b.pressed.connect(func(): elegir_mundo(l[i].id))
		_pon(b, Vector2(MARGEN + i * (w + HUECO), ARRIBA))
		_sin_foto.append(b)

func elegir_mundo(g: String) -> void:
	ops.grupo = g
	var ms: Array = ops.lista_modos()
	if not ops.modo in ms:                               # lo último jugado era del otro lado: acá se empieza de cero
		_hecho = 0
	if ms.size() == 1:
		elegir_modo(ms[0])
	else:
		ir(0)

# ------------------------------------------------------------------------------------------------ 1 · MODO

func _los_modos() -> void:
	var g: Array = ops.grupos()
	var col := 4 if _tam.x > 1400.0 else 3
	var lugares := []                                   # [grupo, columna, renglón] de cada tarjeta; un grupo que entra entero en lo que queda del renglón va al lado
	var titulos := []
	var r := 0
	var x := 0
	for q in g:
		if x > 0 and q[1].size() > col - x:
			r += 1
			x = 0
		titulos.append([q[0], x, r, mini(q[1].size(), col - x)])
		for m in q[1]:
			if x == col:
				r += 1
				x = 0
			lugares.append([m, x, r])
			x += 1
		if x == col:
			r += 1
			x = 0
	var n := r + (1 if x > 0 else 0)
	var tit := 24.0
	var alto := clampf((_tam.y - ARRIBA - ABAJO - (n - 1) * HUECO) / maxf(n, 1.0) - tit, 120.0, 168.0)
	var h := _rollo(n * (alto + tit) + (n - 1) * HUECO)
	var w := (h.custom_minimum_size.x - (col - 1) * HUECO) / col
	for q in titulos:
		var t := Titulo.new()
		t.t = q[0]
		t.size = Vector2(q[3] * (w + HUECO) - HUECO, tit)
		_pon(t, Vector2(q[1] * (w + HUECO), q[2] * (alto + tit + HUECO)), h)
	for q in lugares:
		var b := Modo.new()
		b.yo = self
		b.m = q[0]
		b.size = Vector2(w, alto)
		b.pressed.connect(func(): elegir_modo(q[0]))
		_pon(b, Vector2(q[1] * (w + HUECO), q[2] * (alto + tit + HUECO) + tit), h)

func elegir_modo(m: String) -> void:
	_hecho = 3 if ops.por_modo.has(m) else 0             # de un modo ya jugado se recuerda todo
	ops.elegir_modo(m)
	ir(1)

# ------------------------------------------------------------------------------------------------ 2 · MAPA

func _los_mapas() -> void:
	var l: Array = ops.lista_mapas(ops.modo)
	var ancho := _tam.x - MARGEN * 2.0
	var col := (4 if l.size() > 3 else 3) if _tam.x > 1400.0 else mini(maxi(l.size(), 2), 3)
	var w := (ancho - (col - 1) * HUECO) / col
	if l.size() == 1:
		w = minf(ancho, 760.0)
	var n := ceili(l.size() / float(col))
	var alto := clampf((_tam.y - ARRIBA - ABAJO - (n - 1) * HUECO) / n, 296.0, 470.0)
	var h := _rollo(n * (alto + HUECO) - HUECO)
	var x0 := maxf(ancho - l.size() * (w + HUECO) + HUECO, 0.0) * 0.5          # pocos: al medio
	for i in l.size():
		var b := Mapa.new()
		b.yo = self
		b.id = l[i]
		b.size = Vector2(w, alto)
		b.pressed.connect(func(): elegir_mapa(l[i]))
		_pon(b, Vector2(x0 + (i % col) * (w + HUECO), (i / col) * (alto + HUECO)), h)
		_sin_foto.append(b)

func elegir_mapa(id: String) -> void:
	ops.elegir_mapa(id)
	_hecho = 3
	ir(2)

# ------------------------------------------------------------------------------------------------ 3 · REGLAS

func _las_reglas() -> void:
	var c: Dictionary = ops.c()
	var d: Dictionary = ops.def(ops.modo)
	var m: Dictionary = ops.mapa(str(c.mapa))
	var izq := 520.0 if _tam.x > 1400.0 else 384.0
	_pon(K.texto(str(d.n), 19, K.FUERTE, 700), Vector2(MARGEN + 2, ARRIBA + 4))
	var nom := str(m.nombre)
	_pon(K.texto(nom, entra(nom, 800, 58, izq), K.TEXTO, 800), Vector2(MARGEN, ARRIBA + 22))
	_pon(_parrafo(str(d.get("desc", "")), 19, K.TEXTO, izq), Vector2(MARGEN + 2, ARRIBA + 98))
	_plano = null
	if m.has("plano"):
		_plano = Plano.new()
		_plano.d = m.plano
		_plano.size = Vector2(izq, minf(250.0, float(m.plano.rect[3]) * izq / float(m.plano.rect[2]) + 30.0))          # un mapa finito no necesita tanto alto
		_plano.zonas = ops.con_zonas(ops.modo)
		_plano.limite = _limite()
		_pon(_plano, Vector2(MARGEN + 2, ARRIBA + 196))
		_plano.create_tween().tween_property(_plano, "k", 1.0, 0.6).from(0.0)
		_pon(_parrafo(str(m.get("patron", "")), LEE, K.SUAVE, izq), Vector2(MARGEN + 2, ARRIBA + 210 + _plano.size.y))
	# las filas
	var x := MARGEN + izq + 32.0
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.84), 2, K.LINEA, 1, 18, 14))
	p.size.x = _tam.x - MARGEN - x
	_pon(p, Vector2(x, ARRIBA))
	_panel = p
	var sc := SafeScroll.new()
	p.add_child(sc)
	_filas = VBoxContainer.new()
	_filas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filas.add_theme_constant_override("separation", 9)
	sc.add_child(_filas)
	_filas.minimum_size_changed.connect(_medir_panel)
	# abajo: volver a lo recomendado, ver el resumen o jugar ya
	var y := _tam.y - ABAJO - 64.0
	_recomendado = K.boton("RECOMENDADO", "recargar", Vector2(182, 64), "", 18)
	_recomendado.pressed.connect(func():
		ops.recomendar()
		_nota = ""
		_armar_filas())
	_pon(_recomendado, Vector2(x, y))
	_jugador(330.0)
	var b := K.boton("RESUMEN", "adelante", Vector2(168, 64), "", 20)
	b.pressed.connect(func(): ir(3))
	_pon(b, Vector2(_tam.x - MARGEN - 330.0 - 10.0 - 168.0, y))
	_armar_filas()

## El botón de jugar (o de bajar el mapa), abajo a la derecha. Si hay un problema para contar, crece para arriba.
func _jugador(ancho: float) -> void:
	var j := BotonMapa.new()
	j.name = "Jugar"
	j.paquetes = paquetes
	j.id = str(ops.c().mapa)
	j.tam = Vector2(ancho, 64)
	j.listo.connect(func(): jugar.emit(ops.cfg()))
	j.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	j.grow_vertical = Control.GROW_DIRECTION_BEGIN
	j.offset_left = -MARGEN - ancho
	j.offset_right = -MARGEN
	j.offset_top = -ABAJO - 64.0
	j.offset_bottom = -ABAJO
	_cuerpo.add_child(j)

func _limite() -> Variant:
	return ops.mapa(str(ops.c().mapa)).get("tamanos", {}).get(str(ops.c().tam), {}).get("rect")

func _armar_filas() -> void:
	for h in _filas.get_children():
		h.visible = false                                 # (hasta que se borra, que no ocupe lugar)
		h.queue_free()
	var c: Dictionary = ops.c()
	var m: Dictionary = ops.mapa(str(c.mapa))
	var eq: bool = ops.por_equipos(ops.modo)
	var n: int = 1 + ops.reglas_de(ops.modo).size() + ["tam", "variante"].filter(func(q): return ops.lugares(q).size() > 1).size()
	_alto_boton = clampf((_tam.y - ARRIBA - ABAJO - 106.0) / n - 19.0, 48.0, 56.0)
	# jugadores
	var fija: String = ops.gente_fija(ops.modo)
	var l := []
	if fija != "":
		l = [[fija, true, Callable()]]
	else:
		for x in ops.cantidades():
			l.append([ops.gente(ops.modo, x) if eq else str(x * 2), x == c.n, func(): _toca(func(): ops.poner_n(x))])
	_fila("JUGADORES", "dos equipos" if eq and fija == "" else ("" if eq else "todos rivales"), l, false, _nota)
	# tamaño y variante, si el mapa los tiene
	for q in [["tam", "TAMAÑO"], ["variante", "VAGONES" if m.has("vagones") else "VERSIÓN"]]:
		var lu: Array = ops.lugares(q[0])
		if lu.size() < 2:
			continue
		var chico := str(m.get("tamanos", {}).get(str(c.tam), {}).get("n", "")) if q[0] == "tam" else ""
		_fila(q[1], chico.to_lower(), lu.map(func(v): return [ops.nombre_lugar(q[0], v), v == c[q[0]], func(): _toca(func(): _mover(q[0], v))]), false, "")
	# las del modo, como vengan
	for r in ops.reglas_de(ops.modo):
		var k := str(r.k)
		_fila(str(r.get("t", k)), "", r.ops.map(func(o): return [ops.texto_de(r, o[0]), ops.igual(o[0], c.reglas[k]), func(): _toca(func(): ops.poner_regla(k, o[0]))]), ops.es_cambio(r), "")
	_recomendado.visible = not ops.es_recomendada()
	if _plano:
		_plano.visible = str(c.variante) == str(ops.recomendada(ops.modo, str(c.mapa)).variante)              # el dibujo es del largo de siempre: con otro no va
		_plano.limite = _limite()
		_plano.queue_redraw()
	_ver_pasos()

## Con pocas filas, un panel más chico; con muchas, hasta el botón de jugar y se desplaza.
func _medir_panel() -> void:
	_panel.size.y = minf(_filas.get_combined_minimum_size().y + 30.0, _tam.y - ARRIBA - ABAJO - 76.0)

func _toca(que: Callable) -> void:
	_nota = ""
	que.call()
	_armar_filas()

func _mover(k: String, v: String) -> void:
	if ops.poner_lugar(k, v):
		_nota = "Acá se juega %s: se ajustó a %s." % [ops.rango_de(ops.cantidades()), ops.gente(ops.modo, ops.c().n)]

## Una fila: a la izquierda qué es, a la derecha las opciones; la elegida, llena. Con una sola opción no hay nada que tocar: se lee y listo.
func _fila(t: String, sub: String, opciones: Array, cambiada: bool, nota: String) -> void:
	if _filas.get_child_count() > 0 and not _filas.get_child(-1).is_queued_for_deletion():
		var l := ColorRect.new()
		l.color = Color(K.LINEA, 0.14)
		l.custom_minimum_size.y = 1
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_filas.add_child(l)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_filas.add_child(h)
	var v := VBoxContainer.new()
	var ancho := 178.0 if _tam.x > 1400.0 else 164.0
	v.custom_minimum_size = Vector2(ancho, _alto_boton)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	for q in [[t, entra(t, 600, 20, ancho), K.FUERTE if cambiada else K.TEXTO, 600], [sub, DICE, K.SUAVE, 500]]:
		if q[0] != "":
			var e := K.texto(q[0], q[1], q[2], q[3])
			e.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			e.clip_text = true
			v.add_child(e)
	var d := VBoxContainer.new()
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.add_theme_constant_override("separation", 6)
	d.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(d)
	if opciones.size() == 1:
		d.add_child(K.texto(str(opciones[0][0]), 21, K.FUERTE, 700))
	else:
		var f := HFlowContainer.new()
		f.add_theme_constant_override("h_separation", 8)
		f.add_theme_constant_override("v_separation", 8)
		d.add_child(f)
		for o in opciones:
			var b := K.boton(str(o[0]), "", Vector2(110 if _tam.x > 1400.0 else 82, _alto_boton), "fuerte" if o[1] else "", 20)
			for e in ["normal", "hover", "pressed"]:
				(b.get_theme_stylebox(e) as StyleBoxFlat).content_margin_left = 8
				(b.get_theme_stylebox(e) as StyleBoxFlat).content_margin_right = 8
			b.pressed.connect(o[2])
			f.add_child(b)
	if nota != "":
		var a := K.texto(nota, LEE, K.FUERTE, 600)
		d.add_child(a)
		a.create_tween().set_loops(2).tween_property(a, "modulate:a", 1.0, 0.35).from(0.25)

# ------------------------------------------------------------------------------------------------ 4 · CONFIRMAR

func _confirmar() -> void:
	var c: Dictionary = ops.c()
	var d: Dictionary = ops.def(ops.modo)
	var m: Dictionary = ops.mapa(str(c.mapa))
	var ancho := minf(_tam.x - MARGEN * 2.0 - 60.0, 860.0)
	var ic := Icono.new()
	ic.n = str(d.get("icono", ""))
	ic.size = Vector2(44, 44)
	_pon(ic, Vector2(MARGEN, ARRIBA + 26))
	_pon(K.texto(str(d.n), 30, K.FUERTE, 800), Vector2(MARGEN + 56, ARRIBA + 28))
	var nom := str(m.nombre)
	_pon(K.texto(nom, entra(nom, 800, 92, ancho), K.TEXTO, 800), Vector2(MARGEN - 2, ARRIBA + 62))
	var lugar: Array = [str(ops.ficha(str(c.mapa)).get("tema", "")), str(m.get("lugar", ""))]
	_pon(K.texto("   ·   ".join(lugar.filter(func(s): return s != "")), 20, K.TEXTO, 500), Vector2(MARGEN + 2, ARRIBA + 176))
	# lo que define la partida, en grande
	var l := []
	if ops.gente_fija(ops.modo) != "":
		l.append([ops.gente_fija(ops.modo), "SIN CONTAR PUNTOS"])
	elif ops.por_equipos(ops.modo):
		l.append([ops.gente(ops.modo, c.n), "2 EQUIPOS · %d JUGADORES" % (c.n * 2)])
	else:
		l.append([str(c.n * 2), "JUGADORES, TODOS RIVALES"])
	if not ops.objetivo().is_empty():
		l.append(ops.objetivo())
	l.append(ops.duracion())
	for q in [["tam", "TAMAÑO"], ["variante", "VAGONES" if m.has("vagones") else "VERSIÓN"]]:
		if ops.lugares(q[0]).size() > 1:
			l.append([ops.nombre_lugar(q[0], str(c[q[0]])), q[1]])
	var x := MARGEN
	for q in l:
		var t := Dato.new()
		t.v = str(q[0])
		t.t = str(q[1])
		t.size = Vector2(t.ancho(), 86)
		_pon(t, Vector2(x, ARRIBA + 226))
		x += t.size.x + HUECO
	# las reglas que tocaste
	var cam: Array = ops.cambios().filter(func(q): return not q[0] in l.map(func(z): return z[1]))
	_pon(K.texto("REGLAS CAMBIADAS" if not cam.is_empty() else "LAS DEMÁS REGLAS, COMO SE RECOMIENDA", LEE, K.SUAVE, 600), Vector2(MARGEN + 2, ARRIBA + 334))
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	f.size = Vector2(ancho, 40)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pon(f, Vector2(MARGEN, ARRIBA + 362))
	for q in cam:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.8), 2, Color(K.FUERTE, 0.6), 1, 12, 5))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		p.add_child(h)
		h.add_child(K.texto(q[0], LEE, K.TEXTO, 500))
		h.add_child(K.texto(q[1], LEE, K.FUERTE, 700))
		f.add_child(p)
	if ops.fotos(str(c.mapa)).size() > 1:
		var r := Rayitas.new()
		r.yo = self
		r.size = Vector2(200, 48)
		_pon(r, Vector2(_tam.x - MARGEN - 200, ARRIBA))
	var e := MiEquipo.new()
	e.name = "MiEquipo"
	e.size = Vector2(330, 64)
	e.pressed.connect(func(): equipo.emit())
	_pon(e, Vector2(_tam.x - MARGEN - 400 - 10 - 330, _tam.y - ABAJO - 64))
	_jugador(400.0)

# ================================================================================================ dibujos

## Un paso de arriba: su número (o el tilde), qué es y qué se eligió.
class Paso extends BaseButton:
	var yo
	var i := 0
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		pressed.connect(func():
			if i <= yo._hecho:
				Sfx.play_ui("ui_click", -12.0))
	func _draw() -> void:
		var act: bool = i == yo.etapa
		var ya: bool = i <= yo._hecho and not act
		var col := K.FUERTE if act else (K.TEXTO if ya else Color(K.SUAVE, 0.55))
		K.placa(self, Rect2(Vector2.ZERO, size), K.NOCHE.lerp(K.FUERTE, 0.16) if act else (Color(0.12, 0.15, 0.19) if ya and is_hovered() else Color(K.NOCHE, 0.86)))
		draw_rect(Rect2(0, size.y - 3, size.x, 3), K.FUERTE if act else (Color(K.FUERTE, 0.45) if ya else Color(K.LINEA, 0.16)))
		var c := Vector2(24, size.y * 0.5 - 1)
		if act:
			draw_circle(c, 13, K.FUERTE)
			K.pinta(self, str(i + 1), c + Vector2(0, 7), 18, K.NOCHE, 1, 800, false)
		elif ya:
			K.pinta_icono(self, "listo", c, 22, K.FUERTE)
		else:
			draw_arc(c, 12.5, 0, TAU, 28, col, 1.4, true)
			K.pinta(self, str(i + 1), c + Vector2(0, 6), 16, col, 1, 600, false)
		var t: String = yo._elegido(i) if ya or i == 3 and act else (AYUDA[i] if act else "")
		K.pinta(self, PASOS[i], Vector2(46, 22 if t != "" else 32), LEE, col, 0, 700, false)
		if t != "":
			yo.linea(self, t, Vector2(46, 42), size.x - 52.0, DICE, K.SUAVE if act else K.TEXTO, 500, DICE)

class Titulo extends Control:
	var t := ""
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := K.pinta(self, t, Vector2(1, 16), DICE, K.SUAVE, 0, 700, false)
		draw_rect(Rect2(w + 14, 10, size.x - w - 14, 1), Color(K.LINEA, 0.2))

class Icono extends Control:
	var n := ""
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		K.pinta_icono(self, n, size * 0.5, size.x, K.FUERTE)

## Lo que tienen en común las tarjetas que se tocan.
class Tarjeta extends BaseButton:
	var yo
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for s in [mouse_entered, mouse_exited, button_down, button_up]:
			s.connect(queue_redraw)
		pressed.connect(func(): Sfx.play_ui("ui_click", -10.0))
	func borde(act: bool) -> void:
		var toca := is_pressed() or is_hovered()
		K.placa(self, Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0), K.FUERTE if act else (Color(K.FUERTE, 0.55) if toca else K.LINEA), 2.0 if act else 1.0)

## Un modo: icono, nombre, en cuántos mapas se juega y de qué se trata.
class Modo extends Tarjeta:
	var m := ""
	func _draw() -> void:
		var d: Dictionary = yo.ops.def(m)
		var act: bool = m == yo.ops.modo
		var ic := str(d.get("icono", ""))
		if K.icono(ic) == null and not K.LAM.has(ic):
			ic = "apuntar"
		K.placa(self, Rect2(Vector2.ZERO, size), Color(0.115, 0.135, 0.16, 0.96) if is_pressed() or is_hovered() else Color(K.PIZARRA, 0.94))
		K.pinta_icono(self, ic, Vector2(size.x - size.y * 0.42, size.y * 0.52), size.y * 0.82, Color(K.TEXTO, 0.045))
		K.barra(self, size.y, K.FUERTE if act else Color(K.FUERTE, 0.35), 4.0)
		var alta := size.y >= 150.0                       # con lugar, abajo: dónde se juega y cuántos entran
		var y := 14.0 if alta else 9.0
		K.pinta_icono(self, ic, Vector2(38, y + 18), 36, K.FUERTE)
		var l: Array = yo.ops.lista_mapas(m)
		if l.is_empty():                                  # se está yendo de la pantalla: el otro mundo no tiene este modo
			return
		var t := "%d mapas" % l.size() if l.size() > 1 else str(yo.ops.mapa(l[0]).nombre)
		var w := 0.0
		if alta:
			draw_rect(Rect2(20, size.y - 34, size.x - 36, 1), Color(K.LINEA, 0.16))
			K.pinta(self, t, Vector2(20, size.y - 12), DICE, K.SUAVE, 0, 600, false)
			K.pinta(self, yo.ops.rango(m, l).to_lower(), Vector2(size.x - 16, size.y - 12), DICE, K.SUAVE, 2, 600, false)
		else:
			w = K.pinta(self, t, Vector2(size.x - 14, y + 24), DICE, K.SUAVE, 2, 600, false) + 10.0
		yo.linea(self, str(d.n), Vector2(68, y + 27), size.x - 68 - w - 14, 28 if alta else 25, K.TEXTO, 800, 20)
		yo.parrafo(self, str(d.get("desc", "")), Vector2(20, y + 54), size.x - 34, 3, Color(K.TEXTO, 0.86))
		borde(act)

## Uno de los mundos: la foto entera, el nombre grande, de qué se trata y cuánto hay.
class Mundo extends Tarjeta:
	var q := {}
	var id := ""
	var tapa: Texture2D:
		set(v):
			tapa = v
			queue_redraw()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		K.placa(self, r, K.PIZARRA)
		if tapa:
			var fs := tapa.get_size()
			var v := size * minf(fs.x / size.x, fs.y / size.y)
			K.recorte(self, tapa, K.contorno(r, K.CORTE), r, Rect2((fs - v) * 0.5, v), Color.WHITE if is_pressed() or is_hovered() else Color(0.9, 0.9, 0.9))
		else:
			K.pinta_icono(self, "mapa", size * Vector2(0.5, 0.38), 150.0, Color(K.TEXTO, 0.12))
		if Mapa._somb == null:
			Mapa._sombra()
		draw_texture_rect(Mapa._somb, Rect2(0, size.y - 230, size.x, 230), false)
		K.barra(self, size.y, K.FUERTE, 5.0)
		yo.linea(self, str(q.n), Vector2(28, size.y - 104), size.x - 56, 54, K.TEXTO, 800, 32, true)
		yo.parrafo(self, str(q.desc), Vector2(30, size.y - 72), size.x - 60, 2, Color(K.TEXTO, 0.92))
		var n: Array = [q.mapas.size(), q.modos.size()]
		K.pinta(self, "%d %s   ·   %s" % [n[0], "MAPAS" if n[0] != 1 else "MAPA", "%d MODOS" % n[1] if n[1] != 1 else "MODO %s" % str(yo.ops.def(q.modos[0]).corto)], Vector2(30, size.y - 16), 18, K.FUERTE, 0, 700, true)
		borde(false)

## Un mapa aprobado para ese modo: foto, nombre, si está bajado, cuántos entran, medidas, a qué distancia se pelea y qué tiene.
class Mapa extends Tarjeta:
	var id := ""
	var tapa: Texture2D:
		set(v):
			tapa = v
			if v == null:
				return
			_k = 0.0
			create_tween().tween_property(self, "_k", 1.0, 0.18)
	var _k := 0.0:
		set(v):
			_k = v
			queue_redraw()
	var _ref := 0.0
	var bajar: Button                                    ## si el mapa falta: lo baja desde acá, sin pasar a las reglas
	const INFO := 142.0
	static var _somb: GradientTexture2D
	func _ready() -> void:
		bajar = K.boton(" ", "bajar", Vector2(112, 48), "", DICE)
		bajar.pressed.connect(func():
			if yo.paquetes:
				if BotonMapa.estado_de(yo.paquetes, id) in ["bajando", "espera"]:
					yo.paquetes.cancelar(id)
				else:
					yo.paquetes.bajar(id))
		add_child(bajar)
		_estado()
		if yo.paquetes:
			yo.paquetes.cambio.connect(_cambio)
		if _somb == null:
			_sombra()
	static func _sombra() -> void:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(K.NOCHE, 0.0), Color(K.NOCHE, 0.72), Color(K.NOCHE, 0.95)])
		_somb = GradientTexture2D.new()
		_somb.gradient = g
		_somb.width = 4
		_somb.height = 64
		_somb.fill_to = Vector2(0, 1)
	func _cambio(q: String) -> void:
		if q == BotonMapa.PaqS.de(id):
			if tapa == null:                                  # quizás la foto vino con el mapa que se acaba de bajar
				yo._sin_foto.append(self)
			_estado()
			yo._ver_pasos()
			queue_redraw()
	func _process(dt: float) -> void:
		_ref -= dt
		if _ref <= 0.0:
			_ref = 0.25
			if yo.paquetes and yo.paquetes.actual == BotonMapa.PaqS.de(id):
				_estado()
				queue_redraw()
	func _draw() -> void:
		var m: Dictionary = yo.ops.mapa(id)
		var f: Dictionary = yo.ops.ficha(id)
		var modo: String = yo.ops.modo
		var act: bool = yo._hecho >= 2 and id == str(yo.ops.c().mapa)
		var fh := size.y - INFO
		K.placa(self, Rect2(Vector2.ZERO, size), Color(0.115, 0.135, 0.16, 0.97) if is_pressed() or is_hovered() else Color(K.PIZARRA, 0.96))
		if tapa:
			var fs := tapa.get_size()
			var e := minf(fs.x / size.x, fs.y / fh)
			var q := Vector2(size.x, fh) * e
			K.recorte(self, tapa, K.contorno(Rect2(0, 0, size.x, fh), K.CORTE, true, false), Rect2(0, 0, size.x, fh), Rect2((fs - q) * 0.5, q), Color(_k, _k, _k))
		else:                                                    # todavía sin foto: el color del tema y un icono
			var ct: Color = yo.color_de(id)
			draw_colored_polygon(K.contorno(Rect2(0, 0, size.x, fh), K.CORTE, true, false), ct)
			K.pinta_icono(self, str(f.get("icono", "mapa")), Vector2(size.x * 0.5, fh * 0.40), minf(fh * 0.56, 150.0), ct.lightened(0.38))
		draw_texture_rect(_somb, Rect2(0, fh - 104, size.x, 104), false)
		yo.linea(self, str(f.get("tema", m.get("lugar", ""))).to_upper(), Vector2(14, fh - 37), size.x - 28, DICE, K.FUERTE, 600, DICE, true)
		yo.linea(self, str(m.nombre), Vector2(13, fh - 9), size.x - 26, 32, K.TEXTO, 800, 22, true)
		if not bajar.visible:                                    # ya está en el teléfono
			var rb := Rect2(size.x - 96, 8, 88, 28)
			draw_rect(rb, Color(K.NOCHE, 0.86))
			K.pinta_icono(self, "listo", rb.position + Vector2(17, 14), 17, K.VERDE)
			K.pinta(self, "BAJADO", rb.position + Vector2(32, 20), DICE, K.TEXTO, 0, 700, false)
		elif BotonMapa.estado_de(yo.paquetes, id) == "bajando":
			draw_rect(Rect2(0, fh - 3, size.x * yo.paquetes.avance(), 3), K.FUERTE)
		# cuántos
		var y := fh + 25.0
		K.pinta_icono(self, "gente", Vector2(24, y - 6), 21, K.FUERTE)
		var r: String = yo.ops.rango(modo, [id])
		var rec: String = "" if yo.ops.gente_fija(modo) != "" else yo.ops.gente(modo, yo.ops.recomendada(modo, id).n)
		var w := 0.0
		if rec != "" and not r.ends_with(rec):
			w = K.pinta(self, rec.trim_suffix(" JUGADORES"), Vector2(size.x - 14, y), LEE, K.FUERTE, 2, 700, false) + 6.0
			w += K.pinta(self, "IDEAL", Vector2(size.x - 14 - w, y), DICE, K.SUAVE, 2, 600, false) + 10.0
		yo.linea(self, r, Vector2(42, y), size.x - 56 - w, LEE, K.TEXTO, 700)
		# medidas
		y += 25.0
		var t := _medidas(m, f)
		if t != "":
			K.pinta_icono(self, "tamano", Vector2(24, y - 6), 19, K.SUAVE)
			yo.linea(self, t, Vector2(42, y), size.x - 56, LEE, K.SUAVE, 500)
			y += 24.0
		# a qué distancia se pelea
		var di := _distancias(f)
		if not di.is_empty():
			var a := (size.x - 28.0 - 28.0) / 3.0
			var x := 14.0
			for q in di:
				var b := K.pinta(self, q[0], Vector2(x, y), DICE, K.SUAVE, 0, 600, false) + 8.0
				draw_rect(Rect2(x + b, y - 9, a - b, 6), Color(1, 1, 1, 0.14))
				draw_rect(Rect2(x + b, y - 9, (a - b) * q[1], 6), K.FUERTE)
				x += a + 14.0
			y += 24.0
		var ra: Array = yo.ops._lista(f.get("rasgos"))
		yo.parrafo(self, " · ".join(ra) if not ra.is_empty() else str(m.get("lema", "")), Vector2(14, y), size.x - 28, 3 if di.is_empty() else 2, Color(K.TEXTO, 0.86))
		borde(act)
	static func _num(v) -> float:
		return float(v) if v is float or v is int else 0.0
	## Las tres barras, de 0 a 1. Si la ficha no trae el dato (o viene todo en cero), [] y no se dibujan.
	func _distancias(f: Dictionary) -> Array:
		var d: Dictionary = yo.ops._dic(f.get("distancias"))
		var l := [["CERCA", _num(d.get("corta"))], ["MEDIA", _num(d.get("media"))], ["LEJOS", _num(d.get("larga"))]].map(func(q): return [q[0], clampf(q[1], 0.0, 1.0)])
		return l if l.any(func(q): return q[1] > 0.0) else []
	## Largo × ancho y alto si la ficha los trae; si no, cuántos ambientes; si tampoco, nada.
	func _medidas(m: Dictionary, f: Dictionary) -> String:
		var d: Array = yo.ops._lista(f.get("medidas")).map(_num)
		var l := []
		if d.size() > 1 and d[0] > 0.0 and d[1] > 0.0:
			l.append("%d × %d m" % [roundi(d[0]), roundi(d[1])])
			if d.size() > 2 and d[2] >= 3.0:                    # de una sola planta no se dice
				l.append("%d m de alto" % roundi(d[2]))
		elif int(m.get("ambientes", 0)) > 0:
			l.append("%d ambientes" % int(m.ambientes))
		if int(m.get("niveles", 0)) > 1:
			l.append("%d pisos" % int(m.niveles))
		return " · ".join(l)
	## Arriba a la derecha: BAJADO o el botón para bajarlo, con lo que pesa o por dónde va. Tocarlo mientras baja lo frena.
	func _estado() -> void:
		var e: String = BotonMapa.estado_de(yo.paquetes, id)
		bajar.visible = e != "listo"
		if e == "listo":
			return
		var t: String = {"espera": "EN ESPERA", "error": "SEGUIR", "nuevo": "ACTUALIZAR", "bajando": "BAJANDO"}.get(e, "BAJAR")
		if e == "bajando":
			t = BotonMapa.avance(yo.paquetes).strip_edges()
		elif e != "espera" and BotonMapa.peso(yo.paquetes, id) != "":
			t += " · " + BotonMapa.peso(yo.paquetes, id)
		bajar.text = " " + t
		bajar.icon = K.icono("reloj" if e == "espera" else "bajar")
		for c in ["icon_normal_color", "icon_hover_color"]:
			bajar.add_theme_color_override(c, K.ROJO if e == "error" else K.FUERTE)
		bajar.reset_size()
		bajar.position = Vector2(size.x - bajar.size.x - 8.0, 8.0)

## Un dato en grande con qué es debajo.
class Dato extends Control:
	var v := ""
	var t := ""
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func ancho() -> float:
		return maxf(maxf(K.letra(800).get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x, K.letra(600).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, LEE).x) + 36.0, 150.0)
	func _draw() -> void:
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.NOCHE, 0.8))
		K.barra(self, size.y, K.FUERTE, 4.0)
		K.pinta(self, v, Vector2(18, 46), 38, K.TEXTO, 0, 800, false)
		K.pinta(self, t, Vector2(18, 71), LEE, K.SUAVE, 0, 600, false)

## Plano del mapa en líneas finas: ambientes, paredes por piso, bases y, si el modo las usa, las zonas. Se dibuja solo de izquierda a derecha.
class Plano extends Control:
	var d := {}
	var zonas := false
	var limite = null                                    ## rectángulo que se juega en el tamaño chico
	var k := 1.0:
		set(v):
			k = v
			queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
	func _draw() -> void:
		var r: Array = d.rect
		var e := minf(size.x / float(r[2]), size.y / float(r[3]))
		var o := Vector2(0, (size.y - float(r[3]) * e) * 0.5) - Vector2(r[0], r[1]) * e
		var xk := float(r[0]) + float(r[2]) * k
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
			var c := Color(0.93, 0.96, 1.0).lerp(K.FUERTE, alto * 0.55)
			c.a = 0.85 if w[4] == mini(1, n - 1) else 0.42
			if limite and (maxf(w[0], w[2]) < limite[0] - 0.3 or minf(w[0], w[2]) > limite[2] + 0.3 or maxf(w[1], w[3]) < limite[1] - 0.3 or minf(w[1], w[3]) > limite[3] + 0.3):
				c.a *= 0.22
			draw_line(Vector2(w[0], w[1]) * e + o, Vector2(minf(w[2], xk) if w[2] > w[0] else w[2], w[3]) * e + o, c, 1.0, true)
		if limite:
			draw_rect(Rect2(Vector2(limite[0], limite[1]) * e + o, Vector2(limite[2] - limite[0], limite[3] - limite[1]) * e), Color(K.FUERTE, 0.8), false, 1.0)
		if k < 1.0:
			draw_line(Vector2(xk * e + o.x, 0), Vector2(xk * e + o.x, size.y), Color(K.FUERTE, 0.7), 1.0)
			return
		var adentro := func(x: float, y: float) -> bool: return not limite or (x > limite[0] and x < limite[2] and y > limite[1] and y < limite[3])
		if zonas:
			var ya: Array = []
			for z in d.zonas:
				if not adentro.call((z[1] + z[3]) * 0.5, (z[2] + z[4]) * 0.5):
					continue
				var c := Vector2((z[1] + z[3]) * 0.5, (z[2] + z[4]) * 0.5) * e + o
				while ya.any(func(u): return u.distance_to(c) < 26.0):      # una arriba de la otra (distinto piso): se corren
					c.x += 28.0
				ya.append(c)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -13), c + Vector2(13, 0), c + Vector2(0, 13), c + Vector2(-13, 0)]), K.NOCHE)
				draw_polyline(PackedVector2Array([c + Vector2(0, -13), c + Vector2(13, 0), c + Vector2(0, 13), c + Vector2(-13, 0), c + Vector2(0, -13)]), K.FUERTE, 1.5, true)
				K.pinta(self, str(z[0]), c + Vector2(0, 6), 16, K.FUERTE, 1, 700, false)
		for b in d.bases:
			if not adentro.call(d.bases[b][0], d.bases[b][1]):
				continue                                      # en el chico cada equipo entra desde adentro
			var c: Vector2 = Vector2(d.bases[b][0], d.bases[b][1]) * e + o
			draw_circle(c, 6.0, K.AZUL if b == "A" else K.ROJO)
			draw_arc(c, 10.0, 0, TAU, 24, Color(K.AZUL if b == "A" else K.ROJO, 0.7), 1.2, true)

## Con qué entrás a la partida rápida, en un botón: el arma, lo puesto y las jeringas que quedan.
class MiEquipo extends BaseButton:
	var titulo := "MI EQUIPO"
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	func _draw() -> void:
		var D := PRAP.DOT
		var h := size.y * 0.5
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.PIZARRA, 0.95))
		PRAP.RUI.pinta_objeto(self, Rect2(1, 1, 104, size.y - 2), {"t": "weapon", "id": D.arma("primary"), "n": 1})
		K.pinta(self, titulo, Vector2(117, h - 6), 20, K.TEXTO, 0, 700, false)
		var x := 126.0
		for q in [["escudo", "%d/6" % PRAP.CUERPO.filter(func(c): return D.pieza(c[0]) is Dictionary).size()], ["jeringa", str(D.hay("inj_life"))], ["granada", str(D.hay("g_frag"))]]:
			K.pinta_icono(self, q[0], Vector2(x, h + 13), 18, K.AZUL)
			x += 12.0 + K.pinta(self, q[1], Vector2(x + 12, h + 19), DICE, K.SUAVE, 0, 600, false) + 18.0
		K.pinta_icono(self, "adelante", Vector2(size.x - 20, h), 20, K.AZUL)
		K.placa(self, Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0), Color(K.AZUL, 0.6), 1.0)

## Las fotos del mapa: tocá para ver la siguiente.
class Rayitas extends Control:
	var yo
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			yo._foto_i += 1
			yo._poner_foto()
			queue_redraw()
			Sfx.play_ui("ui_click", -14.0)
	func _draw() -> void:
		var n: int = yo.ops.fotos(str(yo.ops.c().mapa)).size()
		K.pinta(self, "VER OTRA FOTO", Vector2(size.x, 20), LEE, K.TEXTO, 2, 600)
		var w := (size.x - 6.0 * (n - 1)) / n
		for i in n:
			draw_rect(Rect2(i * (w + 6.0), 32, w, 3), K.FUERTE if i == yo._foto_i % n else Color(1, 1, 1, 0.45))
