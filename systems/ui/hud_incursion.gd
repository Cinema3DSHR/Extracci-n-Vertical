extends "res://systems/ui/hud_partida.gd"
## PANTALLA de la incursión: reloj, piso y ambiente, cuánto llevás, de dónde vienen los ruidos (y si son de arriba o de abajo), helicóptero, plano del piso,
## panel de lo que encontraste, mochila, tablero del ascensor y cierre. Todo líneas y texto: nada transparente a pantalla completa.
## Sin class_name (paquete de código).

const EQUIPO := preload("res://systems/actor/equipo.gd")
const BOT := preload("res://systems/torre/botin.gd")
const PERSO := preload("res://systems/ai/rivales.gd").PERSO
const MOCHILA := preload("res://systems/ui/mochila_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const INFORME := preload("res://systems/ui/informe_muerte.gd")
const ENCARGOS := preload("res://systems/modes/encargos.gd")
const RASTRO := preload("res://systems/core/rastro.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const SENTIDOS := preload("res://systems/ui/sentidos_hud.gd")
var _ruidos: Array = []                      ## [dónde, fuerza, tipo, s]
var _ojo := 0.0                              ## destello «te vieron»
var _panel: PanelContainer
var _c = null                                ## mueble abierto
var _que := ""                               ## botin · mochila · pisos
var _vida0 := 100.0
var _llevo := [0, 0, 0]                      ## [$, casillas ocupadas, casillas] (se cuenta cuatro veces por segundo)
var _pista := ""
var _amb_t := 0.0
var _amb := ""
var _fijo: Control                         ## reloj, piso, plata y encargo (ver _dibuja_fijo)
var _firma := []
var _plano: Plano
var _cuerpo: Cuerpo
var _pide: Array = []                      ## lo que falta del encargo que seguís (encargos.gd › faltan)
var _pide_n := ""
var _pide_c := Color.WHITE
var _llave: Button                         ## la llave de un auto: al tocarla, el auto contesta si está cerca

func _ready() -> void:
	super._ready()
	_mapa.queue_free()
	_fijo = Control.new()
	_fijo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fijo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fijo.show_behind_parent = true
	_fijo.draw.connect(_dibuja_fijo)
	add_child(_fijo)
	_plano = Plano.new()
	_plano.h = self
	_plano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plano.clip_contents = true
	add_child(_plano)
	_cuerpo = Cuerpo.new()
	_cuerpo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cuerpo)
	_avisos = [["MERIDIANO · %s" % str(p.contrato[5]) if str(p.contrato[5]).find("MERIDIANO") < 0 else str(p.contrato[5]), K.FUERTE, 4.5]]
	p.abrir_botin.connect(_abrir_botin)
	p.ruido.connect(_oye)
	p.descubierto.connect(func(_b): _ojo = 1.1)
	p.pista.connect(func(t: String):
		_pista = t
		_avisos = [[t, K.FUERTE, 6.0]])
	p.pide_pisos.connect(_pisos)
	_llave = K.boton("", "", Vector2(58, 58), "")
	_llave.expand_icon = true
	_llave.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for q in ["normal", "hover", "pressed", "hover_pressed"]:
		_llave.add_theme_stylebox_override(q, K.caja(Color(K.PIZARRA, 0.92 if q == "normal" else 0.6), 2, K.FUERTE, 1, 3, 3))
	_llave.visible = false
	_llave.pressed.connect(func(): juego.hud.toast(p.salidas.llave(p.yo)))
	juego.hud_layer.add_child(_llave)
	_por = K.boton("", "salir", Vector2(58, 58), "")
	_por.visible = false
	_por.pressed.connect(_ver_salidas)
	juego.hud_layer.add_child(_por)
	juego.hud.con_mochila = true
	juego.hud.tarea = "REVISANDO…"

func _col(b) -> Color:
	return K.FUERTE if b == p.yo else K.TEXTO

func _oye(donde: Vector3, fuerza: float, tipo: String) -> void:
	for r in _ruidos:
		if (r[0] as Vector3).distance_to(donde) < 3.0 and r[2] == tipo:
			r[0] = donde
			r[1] = maxf(r[1], fuerza)
			r[3] = 1.4
			return
	_ruidos.append([donde, fuerza, tipo, 1.4])
	if _ruidos.size() > 6:
		_ruidos.pop_front()

func _process(dt: float) -> void:
	super._process(dt)
	for r in _ruidos:
		r[3] -= dt
	_ruidos = _ruidos.filter(func(r): return r[3] > 0.0)
	_ojo = maxf(_ojo - dt, 0.0)
	var f := [size, int(p.tiempo), _amb, _llevo, _pide_n, _pide.map(func(q): return [q[0], q[1], q[2]]), _panel == null, _final, p.yo.a == null, p.sucesos.riesgo if p.sucesos != null else 0]
	if f != _firma:
		_firma = f
		_fijo.queue_redraw()
	_amb_t -= dt
	if _amb_t <= 0.0 and p.yo.a != null and is_instance_valid(p.yo.a):
		_amb_t = 0.25
		var w: Vector3 = p.yo.pos()
		var k: int = p.torre.piso_en(w)
		var n: String = p.torre.nombre_amb(w)
		_amb = "%s%s" % [p.torre.nombre_piso(w), ("  ·  " + n.to_upper()) if n != "" else ""]
		var u := REJ.usadas(p.yo.a)
		_llevo = [p.valor_llevado(), u[0], u[1]]
		_cuerpo.mirar(p.yo.a)
		_pide = p.encargos.faltan()
		var en: Dictionary = ENCARGOS.seguido()
		if not en.is_empty():
			var pe: Dictionary = ENCARGOS.persona(en.q)
			_pide_n = "%s · %s" % [pe.n, en.n]
			_pide_c = ENCARGOS.color(pe)
		if _panel != null:
			_vigilar(w)

func _reloj() -> String:
	return "%d:%02d" % [int(p.tiempo) / 60, int(p.tiempo) % 60]

func _draw() -> void:
	if _final or p.yo.a == null or not is_instance_valid(p.yo.a):
		return
	var s := size
	var cx := s.x * 0.5
	var cam: Camera3D = juego.camera
	if p.sucesos != null:
		for v in p.sucesos.cerradas(p.torre.piso):                  # la valija, si está en este piso
			_marca(cam, v.p + Vector3(0, 0.7, 0), "", K.FUERTE, {}, "maletin")
	_encargo(cam)
	# ---- helicóptero
	var h = p.heli
	if h.estado != "lejos":
		var tx: String = {"viene": "HELICÓPTERO EN %d s", "posado": "SE VA EN %d s", "se_va": "HELICÓPTERO EN EL AIRE"}[h.estado]
		var c: Color = K.VERDE if h.estado == "posado" else K.FUERTE
		K.pinta(self, tx % int(ceil(h.falta())) if "%d" in tx else tx, Vector2(cx, 84), 19, c, 1, 700)
		if h.estado != "se_va":
			_marca(cam, h.base() + Vector3(0, 1.8, 0), "", c, {}, "volar")
	elif p.torre.piso == p.torre.plantas + 1:
		_marca(cam, p.radio() + Vector3(0, 1.3, 0), "", K.FUERTE, {}, "radar")
	var au = p.salidas.auto_de(p.yo) if p.salidas != null and not p.fin else null
	_llave.visible = au != null and _panel == null and juego.hud.visible
	if au != null:
		var ic: Texture2D = EQUIPO.icono("llave_" + au.id)
		if _llave.icon != ic:
			_llave.icon = ic
			for q in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
				_llave.add_theme_color_override(q, Color.WHITE)
		_llave.position = Vector2(s.x - 254, 12)
		if au.visto > 0.0:
			_marca(cam, au.global_position + Vector3(0, 1.7, 0), "", K.VERDE, {}, "auto")
	_por.visible = p.salidas != null and not p.salidas.puntos.is_empty() and not p.fin and _panel == null and juego.hud.visible
	if _por.visible:
		_por.position = Vector2(s.x - 254, 82)
		_las_salidas(cam, cx)
	var sube: Array = ["SUBIENDO", p.bordo[p.yo] / 4.5] if p.bordo.has(p.yo) else (p.salidas.progreso(p.yo) if p.salidas != null else [])
	if not sube.is_empty():
		var by := s.y * 0.70
		K.pinta(self, sube[0], Vector2(cx, by - 8), 20, K.VERDE, 1, 700)
		K.bloque(self, Rect2(cx - 120, by, 240, 6), Color(0, 0, 0, 0.6))
		K.bloque(self, Rect2(cx - 120, by, 240 * clampf(sube[1], 0.0, 1.0), 6), K.VERDE)
	# ---- de dónde viene el ruido: un arco alrededor del centro; ▲ arriba, ▼ abajo
	var o := Vector2(cx, s.y * 0.5)
	var ad: Vector2 = p.yo.a.aim_dir
	var ky: int = p.torre.piso_en(p.yo.pos())
	for r in _ruidos:
		var d: Vector3 = r[0] - p.yo.pos()
		var dp: int = p.torre.piso_en((r[0] as Vector3)) - ky
		var al: float = clampf(r[3], 0.0, 1.0) * clampf(0.35 + r[1], 0.0, 1.0)
		var col: Color = {"tiro": K.ROJO, "puerta": K.FUERTE}.get(r[2], K.TEXTO)
		var ang := Vector2(d.x, -d.z).angle_to(ad) - PI * 0.5
		var rad := s.y * 0.30
		if Vector2(d.x, d.z).length() > 1.5:
			# sin auriculares sólo se sabe más o menos de qué lado; con los tácticos, de dónde; con los Eco o la especialidad ESCUCHA, además a cuántos metros
			var fino: int = ESP.fino(p.yo.a, EQUIPO.oye)
			SENTIDOS.arco(self, o, rad, d, ad, fino, col, al, 0.0 if fino > 0 else sin((r[0] as Vector3).x * 1.7 + (r[0] as Vector3).z) * 0.24, 16.0 if dp != 0 else 0.0)
		if dp != 0:
			var q := o + Vector2.from_angle(ang) * (rad + 18.0)
			var u := -1.0 if dp > 0 else 1.0
			K.figura(self, "_punta", Rect2(q - Vector2(9, 7 * u), Vector2(18, 14 * u)), Color(col, al))
	# ---- lo que hay a mano se está revisando
	var pr: float = p.yo.a.action_progress
	if pr >= 0.0:
		draw_arc(Vector2(cx, s.y * 0.60), 20.0, -PI * 0.5, -PI * 0.5 + TAU * pr, 32, K.FUERTE, 5.0, true)
	# ---- te vieron / a oscuras
	if _ojo > 0.0:
		K.pinta_icono(self, "vista", Vector2(cx, s.y * 0.5 - s.y * 0.30 - 34), 34, Color(K.ROJO, clampf(_ojo * 2.0, 0.0, 1.0)))
	elif p.torre.claridad(p.yo.pos()) < 0.4 and p.yo.a.calor <= 0.05:
		var quieto: bool = p.yo.a.velocity.length() < 0.6
		K.pinta(self, "OCULTO" if quieto and p.yo.a.posture != "stand" else "A OSCURAS", Vector2(cx, s.y - 76), 16, Color(K.AZUL, 0.9 if quieto else 0.55), 1, 600)
	_bajas_y_avisos(s, cx)
	if not _caido.is_empty():
		K.bloque(self, Rect2(cx - 220, s.y * 0.60, 440, 84), Color(K.NOCHE, 0.8))
		K.bloque(self, Rect2(cx - 220, s.y * 0.60 - 1, 440, 2), K.ROJO)
		K.pinta(self, "TE BAJÓ %s" % str(_caido.por).to_upper(), Vector2(cx, s.y * 0.60 + 32), 26, K.TEXTO, 1, 700)
		var q2: String = str(Firearm.all_stats().get(_caido.arma, {}).get("name", "")) if str(_caido.arma) != "" else ""
		K.pinta(self, q2 + ("   ·   perdiste $ %s" % p._miles(p.valor_llevado())), Vector2(cx, s.y * 0.60 + 62), 19, K.SUAVE, 1, 500)
	_plano.position = Vector2(s.x - 186, 12)
	_plano.size = Vector2(172, 128)
	_cuerpo.position = Vector2(cx - 262, s.y - 128)
	_cuerpo.size = Vector2(80, 120)

## Lo que cambia de a ratos (reloj, piso, plata, encargo): en su propia capa, que se redibuja sólo cuando cambia algo.
func _dibuja_fijo() -> void:
	if _final or p.yo.a == null or not is_instance_valid(p.yo.a):
		return
	var cx := size.x * 0.5
	# ---- arriba: reloj, piso, lo que llevás
	K.bloque(_fijo, Rect2(cx - 210, 8, 420, 52), Color(K.NOCHE, 0.62))
	K.bloque(_fijo, Rect2(cx - 210, 60, 420, 1), K.LINEA)
	K.pinta_icono(_fijo, "mochila", Vector2(cx + 198 - 76, 27), 22, K.SUAVE)
	if p.sucesos != null and p.sucesos.riesgo > 0:                # cuánto se corrió la voz: tres rayas al lado de la plata
		for i in 3:
			K.bloque(_fijo, Rect2(cx - 198 + i * 16, 43, 12, 5), K.ROJO if i < p.sucesos.riesgo else Color(1, 1, 1, 0.16))
	K.pinta(_fijo, _reloj(), Vector2(cx, 33), 25, K.TEXTO if p.tiempo > 120.0 else K.ROJO, 1, 700)
	K.pinta(_fijo, _amb, Vector2(cx, 53), 15, K.SUAVE, 1, 500)
	K.pinta(_fijo, "$ %s" % p._miles(_llevo[0]), Vector2(cx - 198, 34), 22, K.FUERTE, 0, 700)
	var us: int = _llevo[1]
	var cap: int = _llevo[2]
	K.pinta(_fijo, "%d / %d" % [us, cap], Vector2(cx + 198, 34), 20, K.TEXTO if us < cap else K.ROJO, 2, 600)
	if _pide_n == "" or _panel != null:                         # el encargo que seguís: arriba a la izquierda, al lado de la pausa; sólo lo que falta
		return
	var y := 30.0
	K.bloque(_fijo, Rect2(88, 13, 3, 24 + _pide.size() * 21 if not _pide.is_empty() else 44), _pide_c)
	K.pinta(_fijo, _pide_n, Vector2(99, y), 15, _pide_c, 0, 700)
	if _pide.is_empty():
		K.pinta(_fijo, "Listo: ahora salí", Vector2(99, y + 20), 16, K.VERDE, 0, 600)
	for q in _pide:
		y += 21.0
		K.pinta(_fijo, "%s%s" % [q[0], "  %d/%d" % [q[1], q[2]] if q[2] > 1 else ""], Vector2(99, y), 16, K.TEXTO, 0, 500)

## Si lo que pide el encargo es una cosa escondida y estás en su sector, una marca dice en qué mueble.
func _encargo(cam: Camera3D) -> void:
	if _pide_n == "" or _panel != null:
		return
	for q in _pide:
		if q[3] != null and p.torre.inst_en(p.yo.pos()) == q[3].inst:
			_marca(cam, q[3].p + Vector3(0, 0.5, 0), "", _pide_c, {}, "contrato")

func _bajas_y_avisos(s: Vector2, cx: float) -> void:
	var y := 196.0
	for l in _lista:
		if not l[6]:
			continue                                              # de lo que pasa lejos no te enterás por un cartel: se oye
		var al := clampf(l[5], 0.0, 1.0)
		var x := s.x - 18.0
		var wv := K.letra(600).get_string_size(l[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		K.pinta(self, l[2], Vector2(x, y), 16, Color(l[3], al), 2, 600)
		K.pinta_icono(self, "calavera" if l[4] else "fusil", Vector2(x - wv - 18, y - 6), 20, Color(1, 1, 1, al))
		K.pinta(self, l[0], Vector2(x - wv - 36, y), 16, Color(l[1], al), 2, 600)
		y += 24.0
	for a in _avisos:
		var al := clampf(a[2] * 2.0, 0.0, 1.0)
		var t := 30 if str(a[0]).length() < 34 else 21
		var w := K.pinta(self, a[0], Vector2(cx, 128), t, Color(a[1], al), 1, 700)
		K.bloque(self, Rect2(cx - w * 0.5, 136, w, 1.5), Color(a[1], al * 0.7))

# ------------------------------------------------------------------------------------------------ paneles

func _abrir(que: String, titulo: String, ancho := 420.0) -> VBoxContainer:
	cerrar_panel()
	_que = que
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.93), 3, K.LINEA, 1, 14, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	v.custom_minimum_size = Vector2(ancho, 0)
	_panel.add_child(v)
	var f := HBoxContainer.new()
	var t := K.texto(titulo, 24, K.TEXTO, 700)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_child(t)
	var b := K.boton("", "cerrar", Vector2(46, 42), "plano")
	b.pressed.connect(cerrar_panel)
	f.add_child(b)
	v.add_child(f)
	juego.hud_layer.add_child(_panel)
	juego.hud.tapa = _panel
	_vida0 = p.yo.a.health
	return v

func cerrar_panel() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null
	_c = null
	_que = ""
	juego.hud.tapa = null

func _acomodar(derecha := true) -> void:
	await get_tree().process_frame
	if _panel != null and is_instance_valid(_panel):
		_panel.reset_size()
		var s := size
		_panel.position = Vector2(s.x - _panel.size.x - 200 if derecha else (s.x - _panel.size.x) * 0.5, clampf((s.y - _panel.size.y) * 0.5, 70.0, 400.0))

## Se cierra solo si te alejás del mueble o te pegan.
func _vigilar(w: Vector3) -> void:
	if p.yo.a.is_dead() or p.yo.a.health < _vida0 - 1.0:
		cerrar_panel()
	elif _que == "botin" and _c != null and Vector2(_c.p.x - w.x, _c.p.z - w.z).length() > maxf(float(_c.d[0]), float(_c.d[2])) * 0.5 + 1.7:
		cerrar_panel()
	elif _que == "pisos" and p.torre.ascensores.all(func(a): return not a.adentro(w)):
		cerrar_panel()

func _abrir_botin(c: Dictionary) -> void:
	var t: String = "LO QUE LLEVABA %s" % str(c.n).to_upper() if c.t == "cuerpo" else str(BOT.mueble(c.t).n)
	if c.items == null or c.items.is_empty():
		var v := _abrir("botin", t, 240.0)
		_c = c
		v.add_child(K.texto("Vacío", 20, K.SUAVE, 500))
		get_tree().create_timer(0.9).timeout.connect(func(): if _c == c and _que == "botin": cerrar_panel())
		_acomodar()
		return
	_ver_mochila(c, t)

## La mochila (y, si se está revisando algo, lo que hay ahí): todo en rejilla (systems/ui/mochila_ui.gd).
func mochila() -> void:
	if _que == "mochila":
		cerrar_panel()
		return
	_ver_mochila(null, "LO QUE LLEVÁS")

func _ver_mochila(c, t: String) -> void:
	var v := _abrir("botin" if c != null else "mochila", t, 0.0)
	_c = c
	var m := MOCHILA.new(p, c)
	m.vacio.connect(cerrar_panel)
	m.cerrar.connect(cerrar_panel)
	v.add_child(m)
	_acomodar()
	RASTRO.anota("panel %s" % _que)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	RASTRO.anota("panel a la vista")

# ---- las salidas

var _por: Button

## Arriba, lo que está pasando con la salida que se eligió (y con el tren y el portón, si se abrieron); en el mundo, su marca.
func _las_salidas(cam: Camera3D, cx: float) -> void:
	var y := 84.0 if p.heli.estado == "lejos" else 108.0
	for e in p.salidas.puntos:
		if e.estado in ["viene", "abierta"] and e.id != "tirolesa":
			var c: Color = K.VERDE if e.estado == "abierta" else K.FUERTE
			K.pinta(self, "%s · %s %d s" % [{"tren": "TREN", "camion": "PORTÓN", "entrada": "PERSIANA"}[e.id], "SE VA EN" if e.id == "tren" and e.estado == "abierta" else ("SE CIERRA EN" if e.estado == "abierta" else ("LLEGA EN" if e.id == "tren" else "SE ABRE EN")), ceili(e.falta())], Vector2(cx, y), 17, c, 1, 700)
			y += 22.0
	if p.salidas.marcada == "":
		return
	for q in p.salidas.lista():
		if q.id == p.salidas.marcada:
			_marca(cam, q.pos + Vector3(0, 1.6, 0), "", K.VERDE if q.ok else K.FUERTE, {}, q.ico)

func _ver_salidas() -> void:
	var v := _abrir("salidas", "SALIDAS", 470.0)
	var ky: int = p.torre.piso_en(p.yo.pos())
	for q in p.salidas.lista():
		var dk: int = q.k - ky
		var b := K.boton("", "", Vector2(470, 62), "fuerte" if q.id == p.salidas.marcada else "")
		var f := HBoxContainer.new()
		f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.add_theme_constant_override("separation", 12)
		var ic := TextureRect.new()
		ic.texture = K.icono(q.ico)
		ic.custom_minimum_size = Vector2(34, 34)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.modulate = K.VERDE if q.ok else K.TEXTO
		f.add_child(ic)
		var t := VBoxContainer.new()
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_constant_override("separation", -2)
		t.add_child(K.texto(q.n, 20, K.TEXTO, 700))
		t.add_child(K.texto(q.d, 15, K.VERDE if q.ok else K.SUAVE, 500))
		f.add_child(t)
		f.add_child(K.texto("acá" if dk == 0 else ("%d arriba" % dk if dk > 0 else "%d abajo" % -dk), 17, K.FUERTE, 600))
		for x in [ic, t, f.get_child(2)] + t.get_children():
			x.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(f)
		b.pressed.connect(func():
			p.salidas.marcada = "" if p.salidas.marcada == q.id else str(q.id)
			cerrar_panel())
		v.add_child(b)
	_acomodar()

# ---- tablero del ascensor

func _pisos(asc) -> void:
	var v := _abrir("pisos", "ASCENSOR", 400.0)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(400, minf(ceilf(asc.stops.size() / 5.0) * 62.0, 380.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	sc.add_child(g)
	v.add_child(sc)
	for i in range(asc.stops.size() - 1, -1, -1):
		var k := int(asc.stops[i])
		var tx := "E" if k == 0 else ("AZ" if k == asc.stops.size() - 1 else str(k))
		var b := K.boton(tx, "", Vector2(72, 54), "fuerte" if k == asc.current else "", 22)
		b.pressed.connect(func():
			asc.go_to(i)
			cerrar_panel())
		g.add_child(b)
	_acomodar(false)

# ------------------------------------------------------------------------------------------------ cierre

func _termino(r: Dictionary) -> void:
	_caido = {}
	cerrar_panel()
	_plano.visible = false
	var ok: bool = r.res == "extraido"
	Sfx.play_ui("cine_win" if ok else "nf_corte", -6.0)
	_final = Control.new()
	_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_final.mouse_filter = Control.MOUSE_FILTER_STOP
	juego.hud_layer.add_child(_final)
	juego.hud.visible = false
	K.fondo(_final, "nightfall_portada", 0.34)
	var s := size
	var c: Color = K.FUERTE if ok else K.ROJO
	var t := K.texto({"extraido": "EXTRAÍDO", "muerto": "NO SALISTE", "perdido": "TE QUEDASTE ADENTRO"}[r.res], 64, c, 800)
	t.position = Vector2(56, 22)
	_final.add_child(t)
	var sub := K.texto((str(r.salida) + "   ·   " if str(r.get("salida", "")) != "" else "") + "%s   ·   %d:%02d   ·   %d bajas   ·   %d lugares revisados" % [str(r.contrato[5]), r.segundos / 60, r.segundos % 60, r.bajas, r.revisados], 20, K.SUAVE, 500)
	sub.position = Vector2(60, 100)
	_final.add_child(sub)
	var sc := ScrollContainer.new()
	sc.position = Vector2(60, 146)
	sc.size = Vector2(s.x - 520, s.y - 170)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_final.add_child(sc)
	var iz := VBoxContainer.new()
	iz.custom_minimum_size = Vector2(s.x - 540, 0)
	iz.add_theme_constant_override("separation", 6)
	sc.add_child(iz)
	for q in r.encargos:                                         # primero lo que cumpliste: es lo que se vino a hacer
		iz.add_child(_cumplido(q, s.x - 560))
	if ok:
		if r.cobro > 0:
			iz.add_child(K.texto("COBRADO   $ %s" % p._miles(int(r.cobro)) + ("   ·   tu parte, %d %%" % roundi(float(r.prestado) * 100.0) if r.prestado > 0.0 else ""), 24, K.FUERTE, 700))
			if not r.botin.is_empty():
				iz.add_child(_rejilla(r.botin, s.x - 560))
		if not r.alijo.is_empty():
			iz.add_child(K.texto("AL ALIJO   ·   vale $ %s" % p._miles(r.alijo.reduce(func(t2, q): return t2 + int(q[2]), 0)), 20, K.VERDE, 700))
			iz.add_child(_rejilla(r.alijo, s.x - 560))
		if r.lleno:
			iz.add_child(K.texto("El alijo está lleno: lo que no entró se vendió. Podés ampliarlo en PREPARAR EQUIPO.", 18, K.FUERTE, 500))
		if r.botin.is_empty() and r.armas.is_empty() and r.alijo.is_empty():
			iz.add_child(K.texto("Saliste con las manos vacías, pero saliste.", 19, K.TEXTO, 500))
		for w in r.armas:
			iz.add_child(K.texto("%s   →   es tuya" % w, 19, K.VERDE, 600))
		for w in r.vendidas:
			iz.add_child(K.texto("%s   →   vendida (ya tenías una); sus piezas, al alijo" % w, 18, K.SUAVE, 500))
		if not r.perdido.is_empty():
			iz.add_child(K.texto("Quedó adentro: " + ", ".join(r.perdido), 18, K.ROJO, 500))
	else:
		if not (r.get("informe", {}) as Dictionary).is_empty():
			iz.add_child(INFORME.new(r, s.x - 560, str(PERSO.get(r.perso, {}).get("n", "")) + (" · NIVEL %d" % int(r.rival.nivel) if r.has("rival") else "")))
		elif str(r.por) != "":
			iz.add_child(K.texto("Te bajó %s con %s" % [r.por, str(Firearm.all_stats().get(r.arma, {}).get("name", "las manos"))], 22, K.TEXTO, 600))
			iz.add_child(K.texto("Juega así: %s. Si te gana seguido vas a cruzarte menos con los de su clase." % str(PERSO.get(r.perso, {}).get("n", "TÁCTICO")).to_lower(), 18, K.SUAVE, 500))
		elif r.res == "perdido":
			iz.add_child(K.texto("Se fue el último helicóptero.", 22, K.TEXTO, 600))
		if r.prestado > 0.0:
			iz.add_child(K.texto("El equipo era prestado: no perdiste nada tuyo.", 20, K.VERDE, 600))
		elif not r.perdido.is_empty():
			iz.add_child(K.texto("Perdiste: " + ", ".join(r.perdido), 19, K.ROJO, 600))
		else:
			iz.add_child(K.texto("Perdiste lo que llevabas encima.", 19, K.ROJO, 600))
		if not r.salvado.is_empty():
			iz.add_child(K.texto("SE SALVÓ LO DEL CINTURÓN Y LA CAJA", 17, K.SUAVE, 600))
			iz.add_child(_rejilla(r.salvado, s.x - 560))
	var otros: Array = r.extraidos.filter(func(n): return n != "VOS")
	if not otros.is_empty():
		iz.add_child(K.texto("Salieron también: " + ", ".join(otros), 17, K.SUAVE, 500))
	var der := VBoxContainer.new()
	der.position = Vector2(s.x - 420, 146)
	der.custom_minimum_size = Vector2(360, 0)
	der.add_theme_constant_override("separation", 11)
	_final.add_child(der)
	der.add_child(K.texto("%s$ %s" % ["+" if r.cr >= 0 else "", p._miles(int(r.cr))], 46, K.FUERTE if ok else K.TEXTO, 800))
	der.add_child(K.texto("+%d XP   ·   nivel %d" % [r.xp, Progression.level()], 22, K.TEXTO, 600))
	if ok and int(r.get("pedido", [0, 0])[0]) > 0:
		der.add_child(K.texto("Pedido del día   +$ %s" % p._miles(int(r.pedido[1])), 20, K.VERDE, 600))
	preload("res://systems/ui/hud_partida.gd").lo_tuyo(der, r)
	if not r.niveles.is_empty():
		der.add_child(K.texto("SUBISTE AL NIVEL %d" % int(r.niveles.back()), 22, K.VERDE, 700))
	for q in r.contratos:
		var l := K.texto("Contrato cumplido: %s   +%d" % [str(q.text), int(q.cr)], 18, K.VERDE, 500)
		l.custom_minimum_size = Vector2(360, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		der.add_child(l)
	for q in [["PREPARAR OTRA", "mochila", "elegir"], ["SALIR AL MENÚ", "salir", "menu"]]:
		var b := K.boton(q[0], q[1], Vector2(360, 58), "fuerte" if q[2] == "elegir" else "", 22)
		b.pressed.connect(func(): juego.match_over.emit({"result": q[2], "partida": r, "mapa": "nightfall"}))
		der.add_child(b)

## Un encargo que avanzó o se cumplió: franja con el color de quien lo pidió.
func _cumplido(q: Dictionary, ancho: float) -> Control:
	var c: Color = ENCARGOS.color(ENCARGOS.persona(q.q))
	var b := PanelContainer.new()
	var e := K.caja(Color(c, 0.2) if q.listo else Color(K.NOCHE, 0.7), 0, c, 0, 14, 7)
	e.border_width_left = 5
	b.add_theme_stylebox_override("panel", e)
	b.custom_minimum_size.x = ancho
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	v.add_child(K.texto("%s · %s%s" % [q.quien, q.n, "   ·   CUMPLIDO" if q.listo else ""], 20, c, 700))
	var l := K.texto(q.premio if q.listo else q.t, 17, K.TEXTO, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	return b

## [[id, cantidad, valor]…] dibujado en casillas.
func _rejilla(l: Array, ancho: float) -> Control:
	var w := maxi(int(ancho / 52.0), 6)
	var r := REJ.empacar(l.map(func(q): return {"t": "supply", "id": str(q[0]), "n": int(q[1])}), w)
	var g := RUI.new("", w, 0, 52.0)
	g.poner(w, 0, r[0].map(func(q): return {"e": q[0], "x": q[1], "y": q[2], "t": q[3]}))
	g.custom_minimum_size = Vector2(w * 52.0, int(r[1]) * 52.0)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g

# ------------------------------------------------------------------------------------------------ plano del piso

## TU CUERPO: qué parte tiene protección y cuánto le queda (clara entera → ámbar gastada → roja casi rota; sólo el contorno = descubierta), dónde sangrás (gota) y
## qué tenés roto. El torso muestra la placa de adelante; el filo de atrás, la de la espalda. Se redibuja sólo cuando algo cambia.
class Cuerpo extends Control:
	const COS := {
		"helmet": [[-8, 2], [0, -2], [8, 2], [10, 11], [-10, 11]], "cara": [[-8, 11], [8, 11], [6, 20], [0, 23], [-6, 20]], "cuello": [[-5, 23], [5, 23], [6, 28], [-6, 28]],
		"df": [[-16, 30], [16, 30], [15, 56], [-15, 56]], "lat_i": [[-20, 31], [-17.5, 31], [-16.5, 55], [-18.5, 55]], "lat_d": [[17.5, 31], [20, 31], [18.5, 55], [16.5, 55]],
		"ingle": [[-14, 58], [14, 58], [10, 68], [0, 73], [-10, 68]],
		"hom_i": [[-31, 32], [-22, 29], [-21.5, 43], [-29, 44]], "hom_d": [[22, 29], [31, 32], [29, 44], [21.5, 43]],
		"ant_i": [[-29, 46], [-22, 45], [-23, 66], [-28, 66]], "ant_d": [[22, 45], [29, 46], [28, 66], [23, 66]],
		"pie_i": [[-16, 70], [-2, 75], [-4, 112], [-13, 112]], "pie_d": [[2, 75], [16, 70], [13, 112], [4, 112]]}
	const VA := {"cuello": "cuello", "cara": "cara", "helmet": "helmet", "df": "df", "lat_i": "lado", "lat_d": "lado", "ingle": "ingle"}
	const GOTA := {"cabeza": Vector2(0, 9), "cuello": Vector2(0, 26), "torso": Vector2(0, 42), "abdomen": Vector2(0, 65), "brazo_d": Vector2(-26, 48), "brazo_i": Vector2(26, 48),
		"pierna_d": Vector2(-9, 90), "pierna_i": Vector2(9, 90)}
	var _e := {}
	var _her := []
	var _rota := false
	var _brazo := false
	var _dolor := false
	var _clave := ""
	var _t := 0.0
	func mirar(a) -> void:
		var e: Dictionary = PROTE.estado(a)
		var c := ""
		for k in e:
			c += "%d," % roundi(e[k] * 20.0)
		_her = a.injuries.bleeds.map(func(b): return [str(b.get("lugar", "torso")), float(b.rate) >= 1.0])
		_rota = a.injuries.leg_broken
		_brazo = a.injuries.arm > 0.0
		_dolor = a.injuries.dolor_t > 0.0
		c += "%s%s%s%s" % [_her, _rota, _brazo, _dolor]
		_e = e
		set_process(not _her.is_empty())
		if c != _clave:
			_clave = c
			queue_redraw()
	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()
	static func _tono(k: float) -> Color:
		return K.ROJO.lerp(K.FUERTE, clampf(k / 0.4, 0.0, 1.0)) if k < 0.4 else K.FUERTE.lerp(Color("c9d6e2"), clampf((k - 0.4) / 0.45, 0.0, 1.0))
	# todas las partes van en una sola malla: un dibujo de la placa en vez de cuarenta
	var _mp := PackedVector2Array()
	var _mc := PackedColorArray()
	var _mi := PackedInt32Array()
	func _parte(pt: PackedVector2Array, col: Color) -> void:
		var b := _mp.size()
		_mp.append_array(pt)
		for i in pt.size():
			_mc.append(col)
		for i in range(1, pt.size() - 1):
			_mi.append_array([b, b + i, b + i + 1])
	## Línea de borde suave: opaca en el centro y transparente en los costados.
	func _borde(pt: PackedVector2Array, col: Color, w: float) -> void:
		var nada := Color(col, 0.0)
		for i in pt.size():
			var a := pt[i]
			var z := pt[(i + 1) % pt.size()]
			var n := (z - a).orthogonal().normalized() * w
			var b := _mp.size()
			_mp.append_array([a - n, z - n, a, z, a + n, z + n])
			_mc.append_array([nada, nada, col, col, nada, nada])
			_mi.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2, b + 2, b + 3, b + 4, b + 3, b + 5, b + 4])
	func _draw() -> void:
		var m := Vector2(size.x * 0.5, 4)
		_mp.clear()
		_mc.clear()
		_mi.clear()
		for n in COS:
			var pt := PackedVector2Array()
			for q in COS[n]:
				pt.append(m + Vector2(q[0], q[1]))
			var v := float(_e.get(VA[n], -1.0)) if VA.has(n) else -1.0
			_parte(pt, Color(_tono(v), 0.92) if v > 0.0 else Color(K.NOCHE, 0.60))
			if v <= 0.0:
				_borde(pt, Color(K.ROJO, 0.95) if v == 0.0 else Color(K.TEXTO, 0.42), 1.3)
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _mi, _mp, _mc)
		var at := float(_e.get("dt", -1.0))
		if at >= 0.0:                                             # la placa de la espalda: filo debajo de la de adelante
			K.bloque(self, Rect2(m + Vector2(-13, 50), Vector2(26, 3.5)), Color(K.NOCHE, 0.85))
			K.bloque(self, Rect2(m + Vector2(-13, 50), Vector2(26.0 * maxf(at, 0.04), 3.5)), _tono(at))
		for q in [[_rota, Vector2(-9, 104)], [_brazo, Vector2(26, 60)]]:
			if q[0]:
				var o: Vector2 = m + q[1]
				draw_polyline(PackedVector2Array([o + Vector2(-8, 3), o + Vector2(-2, -4), o + Vector2(1, 4), o + Vector2(8, -3)]), K.VERDE if _dolor else K.FUERTE, 3.0, true)
		for h in _her:
			var o: Vector2 = m + GOTA.get(h[0], Vector2(0, 42))
			var g := (7.0 if h[1] else 4.6) * (1.0 + (0.18 if h[1] else 0.08) * sin(_t * (9.0 if h[1] else 4.0)))
			K.disco(self, o, g + 3.0, Color(K.NOCHE, 0.85))
			K.pinta_icono(self, "agua", o, g * 2.6, K.ROJO)

class Plano extends Control:
	var h
	var _cd := 0.0
	const M := 19.0
	func _process(dt: float) -> void:
		_cd -= dt
		if _cd <= 0.0:
			_cd = 0.08
			queue_redraw()
	func _draw() -> void:
		var C = h.K
		var yo = h.p.yo
		if yo.a == null or not is_instance_valid(yo.a):
			return
		var t = h.p.torre
		var c: Vector3 = yo.pos()
		var k := size.x / (M * 2.0)
		var yaw := atan2(yo.a.aim_dir.x, yo.a.aim_dir.y)
		var o := size * Vector2(0.5, 0.62)
		C.bloque(self, Rect2(Vector2.ZERO, size), Color(C.NOCHE, 0.66))
		draw_set_transform_matrix(Transform2D(-yaw, Vector2(k, k), 0.0, o) * Transform2D(0.0, Vector2(-c.x, -c.z)))
		var cerca := Rect2(c.x - M * 1.3, c.z - M * 1.3, M * 2.6, M * 2.6)
		for s in t.planta(t.piso_en(c)):
			if s.lejos(c) > M * 1.5:
				continue
			for i in s.mod.ambientes.size():
				var a: Array = s.mod.ambientes[i]
				if s.alto > 1 and absf(s.xf.origin.y + a[4] - c.y) > 1.6:      # el otro piso de una doble altura
					continue
				var e0: Vector3 = s.xf * Vector3(a[0], 0, a[1])
				var e1: Vector3 = s.xf * Vector3(a[2], 0, a[3])
				var r := Rect2(minf(e0.x, e1.x), minf(e0.z, e1.z), a[2] - a[0], a[3] - a[1])
				var esc: bool = str(a[6]).begins_with("Escalera") or str(a[6]).begins_with("Ascensor")
				if not cerca.intersects(r):
					continue
				C.bloque(self, r, Color(1.0, 0.66, 0.2, 0.55) if esc else Color(0.55, 0.64, 0.74, lerpf(0.14, 0.46, s.luz[i].w)))
				C.marco(self, r, Color(0.93, 0.95, 0.97, 0.55), 0.14)
			for v in s.vivas:
				var e := Vector2(0.55, 0.15) if str(v.ori) == "h" else Vector2(0.15, 0.55)
				var q := Vector2(v.p.x, v.p.z)
				if cerca.has_point(q):
					C.bloque(self, Rect2(q - e, e * 2.0), C.ROJO if v.has("llave") and not v.abierta else (C.NOCHE if v.abierta else C.TEXTO))
		for q in h.p.botin.sueltos:
			if q.k == t.piso_en(c) and not (q.items is Array and q.items.is_empty()):
				C.disco(self, Vector2(q.p.x, q.p.z), 0.4, C.FUERTE)
		for b in h.p.gente:
			if b != yo and b.vivo and b.activo and b.a.visible and absf(b.pos().y - c.y) < 1.8 and h.visto(b):
				C.disco(self, Vector2(b.pos().x, b.pos().z), 0.55, C.ROJO)
		draw_set_transform_matrix(Transform2D())
		C.figura(self, "_flecha", Rect2(o - Vector2(8, 8), Vector2(16, 16)), C.FUERTE)
		C.marco(self, Rect2(Vector2.ZERO, size), C.LINEA)
