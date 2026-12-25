extends "res://systems/ui/hud_partida.gd"
## PANTALLA de la incursión: reloj, piso y ambiente, cuánto llevás, de dónde vienen los ruidos (y si son de arriba o de abajo), helicóptero, plano del piso,
## panel de lo que encontraste, mochila, tablero del ascensor y cierre. Todo líneas y texto: nada transparente a pantalla completa.
## Sin class_name (paquete de código).

const EQUIPO := preload("res://systems/actor/equipo.gd")
const BOT := preload("res://systems/torre/botin.gd")
const PERSO := preload("res://systems/ai/rivales.gd").PERSO
var _ruidos: Array = []                      ## [dónde, fuerza, tipo, s]
var _ojo := 0.0                              ## destello «te vieron»
var _panel: PanelContainer
var _c = null                                ## mueble abierto
var _que := ""                               ## botin · mochila · pisos
var _vida0 := 100.0
var _sel := []                               ## espacio elegido en la mochila
var _pista := ""
var _amb_t := 0.0
var _amb := ""
var _plano: Plano

func _ready() -> void:
	super._ready()
	_mapa.queue_free()
	_plano = Plano.new()
	_plano.h = self
	_plano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plano.clip_contents = true
	add_child(_plano)
	_avisos = [["%s · %d PLANTAS" % [str(p.contrato[5]), int(p.contrato[1])], K.FUERTE, 4.5]]
	p.abrir_botin.connect(_abrir_botin)
	p.ruido.connect(_oye)
	p.descubierto.connect(func(_b): _ojo = 1.1)
	p.pista.connect(func(t: String):
		_pista = t
		_avisos = [[t, K.FUERTE, 6.0]])
	p.pide_pisos.connect(_pisos)
	juego.hud.con_mochila = true
	juego.hud.tarea = "REVISANDO…"

func _col(b) -> Color:
	return K.FUERTE if b == p.yo else (K.TEXTO if b == null or b.par != null else K.TEXTO)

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
	_amb_t -= dt
	if _amb_t <= 0.0 and p.yo.a != null and is_instance_valid(p.yo.a):
		_amb_t = 0.25
		var w: Vector3 = p.yo.pos()
		var k: int = p.torre.piso_de(w.y)
		var n: String = p.torre.nombre_amb(w)
		_amb = "%s%s" % [str(p.torre.plano[k].n), ("  ·  " + n.to_upper()) if n != "" else ""]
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
	# ---- arriba: reloj, piso, lo que llevás
	draw_rect(Rect2(cx - 210, 8, 420, 52), Color(K.NOCHE, 0.62))
	draw_line(Vector2(cx - 210, 60), Vector2(cx + 210, 60), K.LINEA, 1.0)
	K.pinta(self, _reloj(), Vector2(cx, 33), 25, K.TEXTO if p.tiempo > 120.0 else K.ROJO, 1, 700)
	K.pinta(self, _amb, Vector2(cx, 53), 15, K.SUAVE, 1, 500)
	K.pinta(self, "$ %s" % p._miles(p.valor_llevado()), Vector2(cx - 198, 34), 22, K.FUERTE, 0, 700)
	var cap := Carry.capacity()
	var us := Carry.used(p.yo.a)
	K.pinta(self, "%d / %d" % [us, cap], Vector2(cx + 198, 34), 20, K.TEXTO if us < cap else K.ROJO, 2, 600)
	K.pinta_icono(self, "mochila", Vector2(cx + 198 - 76, 27), 22, K.SUAVE)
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
	if p.bordo.has(p.yo):
		var by := s.y * 0.70
		K.pinta(self, "SUBIENDO", Vector2(cx, by - 8), 20, K.VERDE, 1, 700)
		draw_rect(Rect2(cx - 120, by, 240, 6), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(cx - 120, by, 240 * clampf(p.bordo[p.yo] / 4.5, 0.0, 1.0), 6), K.VERDE)
	# ---- de dónde viene el ruido: un arco alrededor del centro; ▲ arriba, ▼ abajo
	var o := Vector2(cx, s.y * 0.5)
	var ad: Vector2 = p.yo.a.aim_dir
	var ky: int = p.torre.piso_de(p.yo.pos().y)
	for r in _ruidos:
		var d: Vector3 = r[0] - p.yo.pos()
		var dp: int = p.torre.piso_de((r[0] as Vector3).y) - ky
		var al: float = clampf(r[3], 0.0, 1.0) * clampf(0.35 + r[1], 0.0, 1.0)
		var col: Color = {"tiro": K.ROJO, "puerta": K.FUERTE}.get(r[2], K.TEXTO)
		var ang := Vector2(d.x, -d.z).angle_to(ad) - PI * 0.5
		var rad := s.y * 0.30
		if Vector2(d.x, d.z).length() > 1.5:
			draw_arc(o, rad, ang - 0.13, ang + 0.13, 8, Color(col, al), 4.0, true)
		if dp != 0:
			var q := o + Vector2.from_angle(ang) * (rad + 18.0)
			var u := -1.0 if dp > 0 else 1.0
			draw_colored_polygon(PackedVector2Array([q + Vector2(-8, -5 * u), q + Vector2(8, -5 * u), q + Vector2(0, 7 * u)]), Color(col, al))
	# ---- lo que hay a mano se está revisando
	var pr: float = p.yo.a.action_progress
	if pr >= 0.0:
		draw_arc(Vector2(cx, s.y * 0.60), 20.0, -PI * 0.5, -PI * 0.5 + TAU * pr, 32, K.FUERTE, 5.0, true)
	# ---- te vieron / a oscuras
	if _ojo > 0.0:
		K.pinta_icono(self, "vista", Vector2(cx, s.y * 0.5 - s.y * 0.30 - 34), 34, Color(K.ROJO, clampf(_ojo * 2.0, 0.0, 1.0)))
	elif p.torre.claridad(p.yo.pos()) < 0.4 and p.yo.a.calor <= 0.05:
		var quieto: bool = p.yo.a.velocity.length() < 0.6
		K.pinta(self, "OCULTO" if quieto and p.yo.a.posture != "stand" else "A OSCURAS", Vector2(cx, s.y - 18), 16, Color(K.AZUL, 0.9 if quieto else 0.55), 1, 600)
	_bajas_y_avisos(s, cx)
	if not _caido.is_empty():
		draw_rect(Rect2(cx - 220, s.y * 0.60, 440, 84), Color(K.NOCHE, 0.8))
		draw_line(Vector2(cx - 220, s.y * 0.60), Vector2(cx + 220, s.y * 0.60), K.ROJO, 2.0)
		K.pinta(self, "TE BAJÓ %s" % str(_caido.por).to_upper(), Vector2(cx, s.y * 0.60 + 32), 26, K.TEXTO, 1, 700)
		var q2: String = str(Firearm.all_stats().get(_caido.arma, {}).get("name", "")) if str(_caido.arma) != "" else ""
		K.pinta(self, q2 + ("   ·   perdiste $ %s" % p._miles(p.valor_llevado())), Vector2(cx, s.y * 0.60 + 62), 19, K.SUAVE, 1, 500)
	_plano.position = Vector2(s.x - 186, 12)
	_plano.size = Vector2(172, 128)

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
		draw_line(Vector2(cx - w * 0.5, 137), Vector2(cx + w * 0.5, 137), Color(a[1], al * 0.7), 1.5)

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
	_sel = []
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

static func icono_de(id: String) -> Texture2D:
	var d := Inventory.def("ammo_" + id.substr(5) if id.begins_with("ammo:") else id)
	if str(d.get("type", "")) == "arma":
		return K.arma(str(d.weapon))
	if str(d.get("type", "")) == "equipo":
		return EQUIPO.icono(str(d.gear))
	var ic := str(d.get("icon", ""))
	ic = {"cash_stack_small": "it_billetes", "bandage": "it_venda", "medkit": "it_botiquin", "surgical_kit": "it_botiquin", "inj_life": "it_inyeccion",
		"inj_adrenaline": "it_inyeccion", "grenade_frag": "it_granada"}.get(ic, ic)
	if ic.begins_with("ammo/"):
		ic = "it_municion"
	if ic.begins_with("it_"):
		return K.icono(ic)
	var r := "res://assets/icons/%s.png" % ic
	return load(r) if ResourceLoader.exists(r) else K.icono("caja")

static func nombre_de(id: String) -> String:
	return str(Inventory.def("ammo_" + id.substr(5) if id.begins_with("ammo:") else id).get("name", id))

func _abrir_botin(c: Dictionary) -> void:
	var t: String = "LO QUE LLEVABA %s" % str(c.n).to_upper() if c.t == "cuerpo" else str(BOT.mueble(c.t).n)
	var v := _abrir("botin", t)
	_c = c
	if c.items == null or c.items.is_empty():
		v.add_child(K.texto("Vacío", 20, K.SUAVE, 500))
		get_tree().create_timer(1.1).timeout.connect(func(): if _c == c and _que == "botin": cerrar_panel())
		_acomodar()
		return
	for i in c.items.size():
		v.add_child(_fila(c, i))
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 8)
	var todo := K.boton("TOMAR TODO", "mochila", Vector2(230, 50), "fuerte", 20)
	todo.pressed.connect(func(): _tomar_todo(c))
	f.add_child(todo)
	var l := K.texto("%d / %d espacios" % [Carry.used(p.yo.a), Carry.capacity()], 17, K.SUAVE, 500)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	f.add_child(l)
	v.add_child(f)
	_acomodar()

func _fila(c: Dictionary, i: int) -> Button:
	var it: Array = c.items[i]
	var id := str(it[0])
	var df := Inventory.def(id)
	var arma: bool = str(df.get("type", "")) == "arma"
	var b := K.boton("", "", Vector2(410, 56))
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var t := TextureRect.new()
	t.texture = icono_de(id)
	t.custom_minimum_size = Vector2(92 if arma else 44, 44)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(t)
	var n := K.texto(str(df.name) + ("  ×%d" % int(it[1]) if int(it[1]) > 1 else ""), 19, K.FUERTE if str(df.get("type", "")) == "llave" else K.TEXTO, 600)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n.clip_text = true
	h.add_child(n)
	var vl := BOT.valor_de(id) * int(it[1])
	var eq: bool = str(df.get("type", "")) == "equipo"
	if eq:
		var gd := Gear.def(str(df.gear))
		n.text += "  +%d esp." % int(gd.slots) if str(gd.kind) == "pack" else "  %d %%" % int(float(gd.prot) * 100.0)
	var tx := ("PONERSE" if p.mejora(it) else "CAMBIAR") if eq else "CAMBIAR" if arma and _ocupada(str(df.weapon)) else ("$ %s" % p._miles(vl) if vl > 0 and str(df.get("type", "")) in ["componente", "especial", "moneda", "arma"] else "")
	var x := K.texto(tx, 18, K.FUERTE, 600)
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(x)
	b.pressed.connect(func():
		juego.hud.toast(p.tomar(c, i, arma and _ocupada(str(df.weapon))))
		Sfx.play_ui("pickup", -10.0)
		if c.items.is_empty():
			cerrar_panel()
		else:
			_abrir_botin(c))
	return b

## ¿Ya no entra otra de ésas? (dos largas, una pistola): se ofrece cambiarla por la que tenés en la mano.
func _ocupada(wid: String) -> bool:
	var w: Dictionary = p.yo.a.weapons
	if str(Firearm.all_stats()[wid].get("hold", "rifle")) == "pistol":
		return w.has("secondary")
	return w.has("primary") and w.has("back")

func _tomar_todo(c: Dictionary) -> void:
	var i := 0
	while i < c.items.size():
		var id := str(c.items[i][0])
		if str(Inventory.def(id).get("type", "")) == "arma" and _ocupada(str(Inventory.def(id).weapon)):
			i += 1
			continue
		if str(Inventory.def(id).get("type", "")) == "equipo" and not p.mejora(c.items[i]):
			i += 1
			continue
		var n: int = c.items.size()
		juego.hud.toast(p.tomar(c, i))
		if c.items.size() == n:
			i += 1
	Sfx.play_ui("pickup", -8.0)
	if c.items.is_empty():
		cerrar_panel()
	else:
		_abrir_botin(c)

# ---- mochila: todo lo que llevás, por contenedor; tocar elige, abajo se usa o se tira

func mochila() -> void:
	if _que == "mochila":
		cerrar_panel()
		return
	_ver_mochila()

func _ver_mochila() -> void:
	var sel := _sel
	var v := _abrir("mochila", "MOCHILA", 520.0)
	_sel = sel
	var a = p.yo.a
	Carry.sync_layout(a)
	for slot in [["primary", "EN LA MANO"], ["back", "AL COSTADO DE LA MOCHILA"], ["secondary", "PISTOLA"]]:
		var w: Firearm = a.weapons.get(slot[0])
		var f := HBoxContainer.new()
		f.add_theme_constant_override("separation", 10)
		var t := TextureRect.new()
		t.texture = K.arma(w.id) if w != null else null
		t.custom_minimum_size = Vector2(118, 40)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		f.add_child(t)
		var n := K.texto("%s   %d / %d" % [str(w.stats.name), w.mag, w.reserve] if w != null else "—", 18, K.TEXTO if w != null else K.SUAVE, 600)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		f.add_child(n)
		if w != null:
			var b := K.boton("SOLTAR", "", Vector2(96, 40), "", 16)
			b.pressed.connect(func():
				_soltar_arma(slot[0])
				_ver_mochila())
			f.add_child(b)
		v.add_child(f)
	for k in [["belt", "CINTURÓN · se salva si te bajan"], ["vest", "CHALECO"], ["pack", "MOCHILA"]]:
		var arr: Array = a.layout.get(k[0], [])
		if arr.is_empty():
			continue
		v.add_child(K.texto(k[1], 14, K.SUAVE, 500))
		var g := GridContainer.new()
		g.columns = 8
		g.add_theme_constant_override("h_separation", 5)
		g.add_theme_constant_override("v_separation", 5)
		v.add_child(g)
		for i in arr.size():
			var e = arr[i]
			var b := K.boton("", "", Vector2(60, 56))
			if e is Dictionary:
				var t := TextureRect.new()
				t.texture = icono_de(str(e.id))
				t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
				t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				t.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(t)
				if int(e.n) > 1:
					var c := K.texto(str(int(e.n)), 14, K.TEXTO, 700)
					c.position = Vector2(5, 36)
					b.add_child(c)
			if _sel.size() == 2 and _sel[0] == k[0] and _sel[1] == i:
				b.add_theme_stylebox_override("normal", K.caja(Color(0.2, 0.16, 0.08, 0.95), 2, K.FUERTE, 2))
			b.pressed.connect(func():
				if e is Dictionary:
					_sel = [k[0], i] if _sel != [k[0], i] else []
				elif _sel.size() == 2:                                 # lugar vacío con algo elegido: lo pasa ahí
					Carry.layout_move(a, _sel[0], _sel[1], k[0], i)
					_sel = []
				_ver_mochila())
			g.add_child(b)
	if _sel.size() == 2 and a.layout[_sel[0]][_sel[1]] is Dictionary:
		var e: Dictionary = a.layout[_sel[0]][_sel[1]]
		var f := HBoxContainer.new()
		f.add_theme_constant_override("separation", 8)
		var n := K.texto(nombre_de(str(e.id)), 17, K.TEXTO, 600)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		f.add_child(n)
		if str(Inventory.def(str(e.id)).get("type", "")) == "medico":
			var u := K.boton("USAR", "curar", Vector2(120, 46), "fuerte")
			u.pressed.connect(func():
				if not a.use_medical(str(e.id)):
					juego.hud.toast("Ahora no hace falta")
				cerrar_panel())
			f.add_child(u)
		var x := K.boton("TIRAR", "bajar", Vector2(120, 46))
		x.pressed.connect(func():
			p.tirar(str(e.id), int(e.n))
			_sel = []
			_ver_mochila())
		f.add_child(x)
		v.add_child(f)
	for id in p.conocidas:
		v.add_child(K.texto("%s: %s" % [str(Inventory.def(id).name), p.conocidas[id]], 16, K.FUERTE, 500))
	_acomodar(false)

func _soltar_arma(slot: String) -> void:
	var a = p.yo.a
	var w: Firearm = a.weapons.get(slot)
	if w == null:
		return
	p.botin.soltar(a.global_position, [["w_" + w.id, 1]])
	a.weapons.erase(slot)
	w.queue_free()
	if a.current == slot:
		a.current = "fists"
		for s in ["primary", "back", "secondary"]:
			if a.weapons.has(s):
				a.equip(s)
				break
	BackGear.update(a)
	Carry.sync_layout(a)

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
	Sfx.play_ui("cine_win" if ok else "mission_fail", -6.0)
	_final = Control.new()
	_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_final.mouse_filter = Control.MOUSE_FILTER_STOP
	juego.hud_layer.add_child(_final)
	juego.hud.visible = false
	K.fondo(_final, "nightfall_portada", 0.34)
	var s := size
	var c: Color = K.FUERTE if ok else K.ROJO
	var t := K.texto({"extraido": "EXTRAÍDO", "muerto": "CAÍSTE EN LA TORRE", "perdido": "TE QUEDASTE ADENTRO"}[r.res], 64, c, 800)
	t.position = Vector2(56, 22)
	_final.add_child(t)
	var sub := K.texto("NIGHTFALL   ·   %s   ·   %d plantas   ·   %d:%02d   ·   %d bajas   ·   %d lugares revisados" % [str(r.contrato[5]), r.plantas, r.segundos / 60, r.segundos % 60, r.bajas, r.revisados], 20, K.SUAVE, 500)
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
	if ok:
		iz.add_child(K.texto("LO QUE SACASTE", 17, K.SUAVE, 600))
		for q in r.botin:
			iz.add_child(_linea(str(q[0]), int(q[1]), int(q[2])))
		if r.botin.is_empty() and r.armas.is_empty():
			iz.add_child(K.texto("Saliste con las manos vacías, pero saliste.", 19, K.TEXTO, 500))
		for w in r.armas:
			iz.add_child(K.texto("%s   →   al alijo" % w, 19, K.VERDE, 600))
		for w in r.vendidas:
			iz.add_child(K.texto("%s   →   vendida (ya la tenías o no había lugar)" % w, 18, K.SUAVE, 500))
		if not r.perdido.is_empty():
			iz.add_child(K.texto("Quedó adentro: " + ", ".join(r.perdido), 18, K.ROJO, 500))
	else:
		if str(r.por) != "":
			iz.add_child(K.texto("Te bajó %s con %s" % [r.por, str(Firearm.all_stats().get(r.arma, {}).get("name", "las manos"))], 22, K.TEXTO, 600))
			iz.add_child(K.texto("Juega así: %s. Si te gana seguido vas a cruzarte menos con los de su clase." % str(PERSO.get(r.perso, {}).get("n", "TÁCTICO")).to_lower(), 18, K.SUAVE, 500))
		elif r.res == "perdido":
			iz.add_child(K.texto("Se fue el último helicóptero.", 22, K.TEXTO, 600))
		if not r.perdido.is_empty():
			iz.add_child(K.texto("Perdiste: " + ", ".join(r.perdido), 19, K.ROJO, 600))
		else:
			iz.add_child(K.texto("Perdiste lo que llevabas encima.", 19, K.ROJO, 600))
		if not r.salvado.is_empty():
			iz.add_child(K.texto("SE SALVÓ LO DEL CINTURÓN", 17, K.SUAVE, 600))
			for q in r.salvado:
				iz.add_child(_linea(str(q[0]), int(q[1]), 0))
	if not r.extraidos.is_empty():
		iz.add_child(K.texto("Salieron también: " + ", ".join(r.extraidos.filter(func(n): return n != "VOS")), 17, K.SUAVE, 500))
	var der := VBoxContainer.new()
	der.position = Vector2(s.x - 420, 146)
	der.custom_minimum_size = Vector2(360, 0)
	der.add_theme_constant_override("separation", 11)
	_final.add_child(der)
	der.add_child(K.texto("%s$ %s" % ["+" if r.cr >= 0 else "", p._miles(int(r.cr))], 46, K.FUERTE if ok else K.TEXTO, 800))
	der.add_child(K.texto("+%d XP   ·   nivel %d" % [r.xp, Progression.level()], 22, K.TEXTO, 600))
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

func _linea(id: String, n: int, v: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var t := TextureRect.new()
	t.texture = icono_de(id)
	t.custom_minimum_size = Vector2(40, 36)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(t)
	var l := K.texto(nombre_de(id) + ("  ×%d" % n if n > 1 else ""), 20, K.TEXTO, 500)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if v > 0:
		h.add_child(K.texto("$ %s" % p._miles(v), 20, K.FUERTE, 600))
	return h

# ------------------------------------------------------------------------------------------------ plano del piso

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
		draw_rect(Rect2(Vector2.ZERO, size), Color(C.NOCHE, 0.66))
		draw_set_transform_matrix(Transform2D(-yaw, Vector2(k, k), 0.0, o) * Transform2D(0.0, Vector2(-c.x, -c.z)))
		for s in t.planta(t.piso_de(c.y)):
			var g := -1.0 if s.giro else 1.0
			for i in s.mod.ambientes.size():
				var a: Array = s.mod.ambientes[i]
				var r := Rect2(minf(a[0] * g, a[2] * g), minf(a[1] * g, a[3] * g), a[2] - a[0], a[3] - a[1])
				var esc: bool = str(a[6]).begins_with("Escalera") or str(a[6]).begins_with("Ascensor")
				draw_rect(r, Color(1.0, 0.66, 0.2, 0.55) if esc else Color(0.55, 0.64, 0.74, lerpf(0.14, 0.46, s.luz[i].w)))
				draw_rect(r, Color(0.93, 0.95, 0.97, 0.55), false, 0.14)
			for v in s.vivas:
				var e := Vector2(0.55, 0) if str(v.ori) == "h" else Vector2(0, 0.55)
				var q := Vector2(v.p.x, v.p.z)
				draw_line(q - e, q + e, C.ROJO if v.has("llave") and not v.abierta else (C.NOCHE if v.abierta else C.TEXTO), 0.3)
		for q in h.p.botin.sueltos:
			if q.inst.piso == t.piso_de(c.y) and not (q.items is Array and q.items.is_empty()):
				draw_circle(Vector2(q.p.x, q.p.z), 0.4, C.FUERTE)
		for b in h.p.gente:
			if b != yo and b.vivo and b.activo and b.a.visible and absf(b.pos().y - c.y) < 1.8 and h.visto(b):
				draw_circle(Vector2(b.pos().x, b.pos().z), 0.55, C.ROJO)
		draw_set_transform_matrix(Transform2D())
		draw_colored_polygon(PackedVector2Array([o + Vector2(0, -8), o + Vector2(6, 6), o + Vector2(0, 3), o + Vector2(-6, 6)]), C.FUERTE)
		draw_rect(Rect2(Vector2.ZERO, size), C.LINEA, false, 1.0)
