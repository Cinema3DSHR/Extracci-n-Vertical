extends HBoxContainer
## BANCO DE ARMAS (hoja ARMAS del alijo): a la izquierda tus armas, en el medio el arma tal como queda y sus lugares (mira, boca, cañón, empuñadura, riel, cargador,
## culata y balas), a la derecha qué hay para ese lugar. Tocar una pieza la prueba puesta y muestra qué cambia; el botón la compra, la pone o la saca.
## Con un arma que todavía no es tuya (`nueva`, desde la ARMERÍA) se arma ANTES de comprar, como en Black Veil: se tocan las piezas, se ve cómo queda y cuánto suma
## todo, y se compra sola o así. Al comprarla queda puesta y el banco sigue abierto.
## Sin class_name (paquete de código).

signal comprada(arma: String)

const K := preload("res://systems/ui/kit_ui.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const DOTACION := preload("res://systems/modes/dotacion.gd")
const TIPOS := ["hp", "std", "fl", "tr", "in", "ap"]          ## por nivel

var arma := ""
var rapida := false                  ## abierto desde MI EQUIPO de las partidas rápidas: las balas son las de esa bolsa (las piezas son las mismas: van con el arma)
var nueva := ""                      ## la que se está armando para comprar
var lugar := "mira"
var _carro := {}                     ## {lugar: pieza} elegidas para la que se va a comprar
var _pie: VBoxContainer
var _prueba := ""                    ## pieza que se está probando
var _lista: VBoxContainer
var _op: VBoxContainer
var _lugares: HBoxContainer
var _cifras: GridContainer
var _tit: Label
var _tit2: Label
var _vp: SubViewport
var _cam: Camera3D
var _mod: Node3D
var _eje: Node3D
var _hecho := ""
var _yaw := 0.0
var _alto := 0.0
var _toca := false
var _foco := Vector3.ZERO
var _foco_a := Vector3.ZERO
var _zoom := 1.0
var _zoom_a := 1.0
var _largo := 0.8

func _ready() -> void:
	add_theme_constant_override("separation", 10)
	if arma != "" and Firearm.all_stats().has(arma) and not Profile.owned.has(arma):
		nueva = arma
	elif arma == "" or not Profile.owned.has(arma):
		arma = str(Profile.equipped.get("primary", ""))
	if arma == "":
		arma = str(Profile.equipped.get("secondary", ""))
	if arma == "" and not Profile.owned.is_empty():
		arma = str(Profile.owned[0])
	# --- tus armas
	var p := _panel()
	add_child(p)
	var sc := SafeScroll.new()
	sc.custom_minimum_size = Vector2(228, 0)
	p.add_child(sc)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 6)
	sc.add_child(_lista)
	# --- el arma
	var m := VBoxContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("separation", 8)
	add_child(m)
	_tit = K.texto("", 30, K.TEXTO, 800)
	m.add_child(_tit)
	_tit2 = K.texto("", 16, K.SUAVE, 500)
	m.add_child(_tit2)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.gui_input.connect(_girar)
	m.add_child(svc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	svc.add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = 16.0
	_cam.near = 0.05
	_cam.position = Vector3(0, 0, 3.6)
	_vp.add_child(_cam)
	_eje = Node3D.new()
	_vp.add_child(_eje)
	_lugares = HBoxContainer.new()
	_lugares.add_theme_constant_override("separation", 6)
	m.add_child(_lugares)
	_cifras = GridContainer.new()
	_cifras.columns = 2
	_cifras.add_theme_constant_override("h_separation", 22)
	_cifras.add_theme_constant_override("v_separation", 3)
	m.add_child(_cifras)
	_pie = VBoxContainer.new()
	_pie.add_theme_constant_override("separation", 6)
	m.add_child(_pie)
	# --- qué hay para ese lugar
	var q := _panel()
	add_child(q)
	var sc2 := SafeScroll.new()
	sc2.custom_minimum_size = Vector2(372, 0)
	q.add_child(sc2)
	_op = VBoxContainer.new()
	_op.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_op.add_theme_constant_override("separation", 6)
	sc2.add_child(_op)
	refrescar()                                  # se llena solo: hasta la 0.99.9, abierto desde MI EQUIPO quedaba en negro porque nadie lo refrescaba

## El banco sobre otra pantalla (MI EQUIPO, ARMERÍA): fondo liso, de `arriba` hasta abajo. Devuelve la hoja entera (con `banco` adentro): se cierra con queue_free().
static func hoja(padre: Control, id: String, rap: bool, arriba: float) -> Control:
	var h := Control.new()
	h.name = "HojaBanco"
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_top = arriba
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	var f := ColorRect.new()
	f.color = K.NOCHE
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(f)
	var b: Control = load("res://systems/ui/banco_armas.gd").new()
	b.name = "Banco"
	b.rapida = rap
	b.arma = id
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.offset_left = 30
	b.offset_right = -30
	b.offset_top = 6
	b.offset_bottom = -20
	h.add_child(b)
	padre.add_child(h)
	return h

func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.88), 2, K.LINEA, 1, 10, 10))
	return p

func elegir(id: String) -> void:
	arma = id
	_prueba = ""
	refrescar()

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if not _toca and _prueba == "":
		_yaw = lerpf(_yaw, sin(Time.get_ticks_msec() * 0.0004) * 0.22, minf(dt * 1.6, 1.0))
		_alto = lerpf(_alto, 0.10, minf(dt * 1.6, 1.0))
	_foco = _foco.lerp(_foco_a, minf(dt * 5.0, 1.0))
	_zoom = lerpf(_zoom, _zoom_a, minf(dt * 5.0, 1.0))
	_eje.rotation = Vector3(_alto, _yaw, 0)
	var asp := float(_vp.size.x) / maxf(_vp.size.y, 1.0)
	var ancho := _largo * 1.12 / _zoom
	_cam.position = Vector3(0, 0, maxf(ancho / asp, ancho * 0.32) * 0.5 / tan(deg_to_rad(_cam.fov * 0.5)))
	_eje.position = -(_eje.basis * _foco)

func _girar(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_toca = ev.pressed
	elif ev is InputEventMouseMotion and _toca:
		_yaw += ev.relative.x * 0.008
		_alto = clampf(_alto + ev.relative.y * 0.006, -0.9, 0.9)

# ------------------------------------------------------------------------------------------------ dibujo

func refrescar() -> void:
	if _lista == null:
		return
	if not Profile.owned.has(arma) and arma != nueva:
		arma = str(Profile.owned[0]) if not Profile.owned.is_empty() else ""
	for c in _lista.get_children() + _op.get_children() + _lugares.get_children() + _cifras.get_children() + _pie.get_children():
		c.queue_free()
	if arma == "":
		_tit.text = "SIN ARMAS"
		return
	var l: Array = Profile.owned.duplicate()
	l.sort_custom(func(a, b): return _orden(a) < _orden(b))
	if nueva != "" and not nueva in l:
		_lista.add_child(_fila_arma(nueva))
	for id in l:
		_lista.add_child(_fila_arma(str(id)))
	var compra := _comprando()
	var pz: Dictionary = _carro if compra else TIENDA.piezas(arma)
	var ver := pz.duplicate()
	if _prueba != "":
		if str(ver.get(lugar, "")) == _prueba:
			_prueba = ""
		else:
			ver[lugar] = _prueba
	ver = PZ.limpias(arma, ver)
	_mostrar(ver)
	var st: Dictionary = Firearm.all_stats()[arma]
	_tit.text = str(st.name).to_upper()
	_tit2.text = "%s · %s · %s" % [str(st.get("caliber", "")).trim_suffix(" postas"), Armory._cls_name(str(st.get("class", ""))), "%d piezas puestas" % pz.size() if pz.size() != 1 else "1 pieza puesta"]
	for q in PZ.lugares(arma) + ([] if compra else ["balas"]):
		_lugares.add_child(_chip(str(q), pz))
	_poner_cifras({} if compra else pz, ver)
	if compra:
		_tit2.text = "%s · %s · armala antes de comprarla: tocá una pieza y mirá cómo queda" % [str(st.get("caliber", "")).trim_suffix(" postas"), Armory._cls_name(str(st.get("class", "")))]
		_poner_pie(st)
	if (lugar == "balas" and compra) or (lugar != "balas" and not lugar in PZ.lugares(arma)):
		lugar = str(PZ.lugares(arma)[0]) if not PZ.lugares(arma).is_empty() else "balas"
	_op.add_child(K.texto("BALAS" if lugar == "balas" else PZ.nombre_lugar(lugar), 22, K.FUERTE, 700))
	if lugar == "balas" and compra:
		return
	if lugar == "balas":
		_op.add_child(_nota_balas())
		for t in (["std", "hp", "tr", "in", "ap", "fl"] if Ammo.is_shotgun(arma) else TIPOS):
			_op.add_child(_fila_bala(t))
		return
	if lugar == "carg" and not compra:
		_op.add_child(_fila_resorte())
	if lugar == "laser" and ver.has("laser"):
		_op.add_child(_fila_rayo(str(ver.laser)))
	var op := PZ.para(arma, lugar)
	if lugar == "mira2":
		op = op.filter(func(i): return PZ.traba(pz, i) == "")
		var ayu := K.texto("Con una mira de aumento va el punto rojo arriba; con un punto rojo, el aumento 3× atrás." if not op.is_empty() else "Primero poné una mira: prismática, tritio o variable para el punto rojo de arriba; punto rojo, holográfica o reflex para el aumento 3×.", 15, K.SUAVE, 500)
		ayu.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_op.add_child(ayu)
	var suyas: Array = TIENDA.propias(arma)
	op.sort_custom(func(a, b): return [0 if str(pz.get(lugar, "")) == a else 1, 0 if a in suyas or Profile._stash_have("pz_" + a) > 0 else 1, int(PZ.ficha(a).precio)] < [0 if str(pz.get(lugar, "")) == b else 1, 0 if b in suyas or Profile._stash_have("pz_" + b) > 0 else 1, int(PZ.ficha(b).precio)])
	for i in op:
		_op.add_child(_fila_pieza(str(i), str(pz.get(lugar, "")) == i))

func _comprando() -> bool:
	return arma != "" and arma == nueva and not Profile.owned.has(arma)

## Lo que suma y los tres botones: lo recomendado que alcance, comprarla sola, o comprarla así.
func _poner_pie(st: Dictionary) -> void:
	var sola := Profile.weapon_price(arma)
	var asi: int = TIENDA.precio_asi(arma, _carro)
	var falta := maxi((asi if not _carro.is_empty() else sola) - Profile.credits, 0)
	var t := K.texto("Arma %s CR  +  piezas %s CR  =  %s CR" % [Armory._fmt(sola), Armory._fmt(asi - sola), Armory._fmt(asi)] + ("   ·   te faltan %s" % Armory._fmt(falta) if falta > 0 else ""), 18, K.ROJO if falta > 0 else K.FUERTE, 700)
	_pie.add_child(t)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	_pie.add_child(h)
	var rec: Dictionary = TIENDA.recomendada(arma, maxi(Profile.credits - sola, 0))
	var b := K.boton("  RECOMENDADA", "ajustes", Vector2(0, 50), "", 17)
	b.name = "Recomendada"
	b.disabled = rec.is_empty() or rec == _carro
	b.pressed.connect(func():
		_carro = rec
		_toco_lugar = false
		refrescar())
	h.add_child(b)
	var lleno := Profile.stash_free() < 1
	b = K.boton("ALIJO LLENO" if lleno else "COMPRAR SOLA · %s" % Armory._fmt(sola), "", Vector2(0, 50), "fuerte" if _carro.is_empty() else "", 17)
	b.name = "Sola"
	b.disabled = not Profile.can_buy_weapon(arma)
	b.pressed.connect(func(): _comprar({}))
	h.add_child(b)
	b = K.boton("COMPRAR ASÍ · %s" % Armory._fmt(asi), "", Vector2(0, 50), "" if _carro.is_empty() else "fuerte", 17)
	b.name = "Asi"
	b.disabled = _carro.is_empty() or lleno or Profile.credits < asi
	b.pressed.connect(func(): _comprar(_carro.duplicate()))
	h.add_child(b)
	for q in h.get_children():
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
func _comprar(pz: Dictionary) -> void:
	var id := arma
	if not TIENDA.comprar_asi(id, pz):
		return
	Sfx.play_ui("ui_confirm", -6.0)
	nueva = ""
	_carro = {}
	_toco_lugar = false
	comprada.emit(id)                                     # la pantalla que lo abrió la pone donde corresponde
	refrescar()

func _orden(id) -> Array:
	return [0 if Profile.equipped.get("primary") == id else (1 if Profile.equipped.get("secondary") == id else 2), str(Firearm.all_stats()[id].get("class", "")), str(id)]

func _mostrar(pz: Dictionary) -> void:
	var k := PZ.id_arma(arma, pz)
	var m: Dictionary = PZ.montaje(arma, pz)
	if k != _hecho:
		var otra := _hecho.get_slice("+", 0) != k.get_slice("+", 0)
		_hecho = k
		if _mod:
			_mod.queue_free()
		_mod = PZ.copia_de(arma, pz)
		_mod.rotation.y = PI * 0.5
		_eje.add_child(_mod)
		var box := AABB()
		var uno := true
		for mi: MeshInstance3D in _mod.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.visible:
				continue
			var x := _mod.transform
			var p: Node = mi
			var y := Transform3D()
			while p != _mod:
				y = (p as Node3D).transform * y
				p = p.get_parent()
			var bb: AABB = x * y * mi.get_aabb()
			box = bb if uno else box.merge(bb)
			uno = false
		_largo = maxf(box.size.x, 0.25)
		_mod.set_meta("centro", box.get_center())
		if otra:
			_foco = box.get_center()
	var c: Vector3 = _mod.get_meta("centro")
	_foco_a = c
	_zoom_a = 1.0
	if _prueba != "" or (lugar in pz and _toco_lugar):                 # se acerca a lo que se está mirando
		var v := Vector3(0, 0, 0)
		match lugar:
			"mira", "mira2": v = Vector3(0, float(m.riel[0]) + 0.03, (float(m.riel[1]) + float(m.riel[2])) * 0.5) if m.has("riel") else v
			"boca", "cano": v = Vector3(0, float(m[lugar if m.has(lugar) else "boca"][0]), float(m[lugar if m.has(lugar) else "boca"][1]))
			"abajo": v = Vector3(0, float(m.abajo[0]) - 0.03, float(m.abajo[1])) if m.has("abajo") else v
			"lado": v = Vector3(0, float(m.lado[1]), float(m.lado[2])) if m.has("lado") else v
			"carg": v = Vector3(float(m.carg[0]), float(m.carg[1]), float(m.carg[2])) if m.has("carg") else v
			"culata": v = Vector3(0, float(m.culata[0]), float(m.culata[1])) if m.has("culata") else v
		if v != Vector3.ZERO:
			_foco_a = (_mod.basis * v).lerp(c, 0.35)
			_zoom_a = 1.7
var _toco_lugar := false

func _chip(q: String, pz: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 84)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var on := q == lugar
	var id := ""
	if q == "balas":
		id = "ammo:" + Ammo.item_id(arma, _bala())
	elif pz.has(q):
		id = "pz_" + str(pz[q])
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		if id != "":
			RUI.pinta_objeto(c, r, {"t": "supply", "id": id, "n": 1}, false, on)
		else:
			c.draw_rect(r, Color(0.045, 0.058, 0.075, 0.9))
			c.draw_rect(r.grow(-0.5), Color(0.30, 0.37, 0.44, 0.5), false, 1.0)
			K.pinta(c, "+", Vector2(r.size.x * 0.5, 56), 30, Color(K.SUAVE, 0.55), 1, 500, false)
		K.pinta(c, "BALAS" if q == "balas" else {"abajo": "AGARRE", "lado": "LUZ", "carg": "CARGADOR"}.get(q, PZ.nombre_lugar(q)), Vector2(6, 16), 13, K.TEXTO, 0, 600)
		if on:
			c.draw_rect(r.grow(-1.0), K.FUERTE, false, 2.0))
	_tocable(c, func():
		lugar = q
		_prueba = ""
		_toco_lugar = true
		refrescar())
	return c

func _tocable(c: Control, f: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				c.set_meta("p", ev.position)
			elif c.has_meta("p") and ev.position.distance_to(c.get_meta("p")) < 14.0:
				Sfx.play_ui("ui_click", -14.0)
				f.call())

func _fila_arma(id: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(220, 82)
	var sin := id == nueva and not Profile.owned.has(id)
	var e := {"t": "weapon", "id": id, "n": 1}
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		RUI.pinta_objeto(c, r, e, false, id == arma)
		K.pinta(c, str(Firearm.all_stats()[id].name), Vector2(7, 17), 15, K.TEXTO, 0, 600)
		if (id in [DOTACION.arma("primary"), DOTACION.arma("secondary")]) if rapida else (Profile.equipped.get("primary") == id or Profile.equipped.get("secondary") == id):
			K.pinta(c, "PUESTA", Vector2(7, r.size.y - 8), 13, K.VERDE, 0, 700)
		if sin:
			K.pinta(c, "SIN COMPRAR", Vector2(7, r.size.y - 8), 13, K.FUERTE, 0, 700)
		if id == arma:
			c.draw_rect(r.grow(-1.0), K.FUERTE, false, 2.0))
	_tocable(c, func(): elegir(id))
	return c

## Fila de la derecha: foto, nombre, qué hace, y el botón.
func _fila(ic: String, nom: String, txt: String, marca: String, bt: String, on: bool, puede: bool, fuerte: bool, toca: Callable, hace: Callable) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(0.05, 0.065, 0.084), 2, K.FUERTE if on else Color(K.LINEA, 0.22), 2 if on else 1, 8, 7))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var f := Control.new()
	f.custom_minimum_size = Vector2(76, 76)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	f.draw.connect(func(): RUI.pinta_objeto(f, Rect2(Vector2.ZERO, f.size), {"t": "supply", "id": ic, "n": 1}))
	h.add_child(f)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var h2 := HBoxContainer.new()
	h2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h2)
	var n := K.texto(nom, 18, K.TEXTO, 700)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.clip_text = true
	h2.add_child(n)
	h2.add_child(K.texto(marca, 14, RUI.COL[RUI.nivel(ic)].lightened(0.25), 700))
	var t := K.texto(txt, 14, K.SUAVE, 500)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_constant_override("line_spacing", -2)
	v.add_child(t)
	if bt != "":
		var b := K.boton(bt, "", Vector2(0, 38), "fuerte" if fuerte else "", 15)
		b.disabled = not puede
		b.pressed.connect(hace)
		v.add_child(b)
	if toca.is_valid():
		_tocable(p, toca)
	return p

## Cada arma lleva sus piezas: las que ya son de ésta se ponen y se sacan gratis; una suelta del depósito queda en ésta; comprarla es para ésta.
func _fila_pieza(i: String, puesta: bool) -> Control:
	var f := PZ.ficha(i)
	if _comprando():
		var pr0: int = TIENDA.cuesta(arma, i)
		var va: bool = TIENDA.se_puede(arma, i)
		var cambia := func():
			if puesta:
				_carro.erase(lugar)
			elif va:
				_carro[lugar] = i
			_toco_lugar = true
			refrescar()
		return _fila("pz_" + i, str(f.n), str(f.d), "PUESTA" if puesta else "NIVEL %d" % int(f.tier), "SACAR" if puesta else ("SE VENDE DESDE EL NIVEL %d" % TIENDA.nivel_pide("pz_" + i) if not va
			else ("PONER · YA LA TENÉS" if pr0 == 0 else "PONER · +%s CR" % Armory._fmt(pr0))), puesta, puesta or va, false, cambia, cambia)
	var suya: bool = i in TIENDA.propias(arma)
	var hay := Profile._stash_have("pz_" + i)
	var pr: int = TIENDA.precio("pz_" + i)
	var niv: int = TIENDA.nivel_pide("pz_" + i)
	var no: bool = Progression.level() < niv
	var bt := "SACAR" if puesta else ("PONER" if suya else ("PONER LA SUELTA · QUEDA EN ESTA ARMA" if hay > 0 else ("SE VENDE DESDE EL NIVEL %d" % niv if no else "COMPRAR PARA ESTA ARMA · %s CR" % Armory._fmt(pr))))
	return _fila("pz_" + i, str(f.n), str(f.d), "PUESTA" if puesta else ("DE ESTA ARMA" if suya else ("SUELTAS %d" % hay if hay > 0 else "NIVEL %d" % int(f.tier))), bt, puesta or _prueba == i, puesta or suya or hay > 0 or (Profile.credits >= pr and not no), not puesta and (suya or hay > 0),
		func():
			_prueba = "" if puesta or _prueba == i else i
			_toco_lugar = true
			refrescar(),
		func():
			_prueba = ""
			if puesta:
				TIENDA.desmontar(arma, lugar)
			elif suya or hay > 0:
				TIENDA.montar(arma, i)
			else:
				TIENDA.comprar_para(arma, i)
			Sfx.play_ui("nf_pieza", -5.0))

func _bala() -> String:
	return DOTACION.bala(arma, false) if rapida else Profile.ammo_type(arma)

func _fila_bala_rapida(t: String) -> Control:
	var id: String = DOTACION.id_bala(arma, t)
	var n: int = DOTACION.hay(id)
	var d: Dictionary = (Ammo.data().shotgun_types if Ammo.is_shotgun(arma) else Ammo.data().types)[t]
	var p: Array = DOTACION.paquete_bala(arma, t)
	return _fila(id, PZ.nombre_bala(arma, t), "%s. %s" % [PZ.bala_dice(arma, t), str(d.text)], "SIN LÍMITE" if t == "std" else "TENÉS %d" % n,
		"" if t == "std" else "COMPRAR %d · %s CR" % [int(p[0]), Armory._fmt(int(p[1]))], _bala() == t, Profile.credits >= int(p[1]), false,
		func():
			if t == "std" or n > 0:
				DOTACION.elegir_bala(arma, t),
		func():
			if DOTACION.comprar({id: int(p[0])}, int(p[1])):
				DOTACION.elegir_bala(arma, t)
				Sfx.play_ui("nf_mochila", -8.0))

func _fila_bala(t: String) -> Control:
	if rapida:
		return _fila_bala_rapida(t)
	var k := Ammo.item_id(arma, t)
	var it := Ammo.item(arma, t)
	var d: Dictionary = (Ammo.data().shotgun_types if Ammo.is_shotgun(arma) else Ammo.data().types)[t]
	var hay := Profile.rounds(arma, t)
	var on := Profile.ammo_type(arma) == t
	var pr: int = TIENDA.precio("ammo:" + k)
	var niv: int = TIENDA.nivel_pide("ammo:" + k)
	var no: bool = Progression.level() < niv
	return _fila("ammo:" + k, "%s · %d" % [PZ.nombre_bala(arma, t), hay], "%s. %s" % [PZ.bala_dice(arma, t), str(d.text)], "NIVEL %d" % RUI.nivel("ammo:" + k),
		"SE VENDE DESDE EL NIVEL %d" % niv if no else "COMPRAR %d · %s CR" % [int(it.get("box", 0)), Armory._fmt(pr)], on, Profile.credits >= pr and not no, false,
		func(): Profile.select_ammo(arma, t),
		func():
			TIENDA.comprar("ammo:" + k)
			Sfx.play_ui("nf_mochila", -8.0))

## Las balas de la extracción y las de las partidas rápidas son dos cuentas aparte.
func _nota_balas() -> Control:
	var n := K.texto(("Las de las PARTIDAS RÁPIDAS. Entran %d por vida; la común no se acaba." % maxi(DOTACION.tope(arma, _bala()), int(PZ.cifras(arma, TIENDA.piezas(arma)).mag))) if rapida
		else "Las de la EXTRACCIÓN: van al alijo y desde ahí cargás tus cargadores. Las de partidas rápidas se eligen en MI EQUIPO.", 14, K.VERDE, 500)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return n

## Con un láser puesto: de qué color tira el rayo en esta arma. No cuesta nada y se cambia cuando uno quiera.
func _fila_rayo(pieza: String) -> Control:
	var verde := PZ.rayo_verde(arma, str(PZ.ficha(pieza).get("rayo", "")) == "verde")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var t := K.texto("COLOR DEL RAYO", 15, K.SUAVE, 600)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	for c in ["rojo", "verde"]:
		var on: bool = (c == "verde") == verde
		var b := K.boton("   " + c.to_upper(), "", Vector2(112, 44), "fuerte" if on else "", 16)
		b.name = "rayo_" + c
		b.draw.connect(func(): b.draw_rect(Rect2(9, b.size.y * 0.5 - 7, 14, 14), Color(0.93, 0.10, 0.06) if c == "rojo" else Color(0.10, 0.80, 0.24)))
		b.pressed.connect(func():
			Profile.selected["rayo:" + arma] = c
			Profile.save()
			refrescar())
		h.add_child(b)
	return h

## Los cargadores propios mejoran de a 20 % (tres niveles), aparte de la pieza.
func _fila_resorte() -> Control:
	var lv := Profile.mag_level(arma)
	var al := lv >= 3
	var pr := int(Profile.MAG_PRICE[mini(lv + 1, 3)])
	return _fila("pz_carg_amp", "Cargadores reforzados · %d de 3" % lv, "Cada nivel suma un 20 %% de tiros. Hoy entran %d." % roundi(float(PZ.cifras(arma, TIENDA.piezas(arma)).mag) * (1.0 + 0.2 * lv)), "+%d %%" % (lv * 20),
		"AL MÁXIMO" if al else "MEJORAR · %s CR" % Armory._fmt(pr), false, not al and Profile.credits >= pr, false, Callable(), func(): Profile.buy_mag(arma))

func _poner_cifras(pz: Dictionary, ver: Dictionary) -> void:
	var t := _bala()
	var a := PZ.cifras(arma, pz, t)
	var b := PZ.cifras(arma, ver, t)
	var mx := Armory._maxes()
	var filas := [
		["Daño", float(a.damage) * maxf(float(a.pellets), 1), float(b.damage) * maxf(float(b.pellets), 1), mx.dmg, "%d", false],
		["Firmeza", float(a.recoil), float(b.recoil), mx.recoil, "%.1f°", true],
		["Precisión", float(a.spread), float(b.spread), mx.spread, "%.1f°", true],
		["Sin apuntar", float(a.spread) * float(a.get("pz_cadera", 1.0)), float(b.spread) * float(b.get("pz_cadera", 1.0)), mx.spread, "%.1f°", true],
		["Apuntar rápido", 100.0 * float(a.get("pz_mira", 1.0)), 100.0 * float(b.get("pz_mira", 1.0)), 130.0, "%d %%", false],
		["Alcance", float(a.range), float(b.range), mx.range, "%d m", false],
		["Tiros", float(a.mag), float(b.mag), mx.mag, "%d", false],
		["Se oye a", float(a.get("noise", 40)), float(b.get("noise", 40)), 80.0, "%d m", true]]
	for f in filas:
		var c := Control.new()
		c.custom_minimum_size = Vector2(0, 25)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var k0 := clampf((1.0 - float(f[1]) / float(f[3]) * 0.9) if f[5] else float(f[1]) / float(f[3]), 0.02, 1.0)
		var k1 := clampf((1.0 - float(f[2]) / float(f[3]) * 0.9) if f[5] else float(f[2]) / float(f[3]), 0.02, 1.0)
		c.draw.connect(func():
			var x := 108.0
			var an := c.size.x - x - 66.0
			K.pinta(c, f[0], Vector2(0, 17), 15, K.SUAVE, 0, 500, false)
			c.draw_rect(Rect2(x, 10, an, 5), Color(1, 1, 1, 0.10))
			c.draw_rect(Rect2(x, 10, an * minf(k0, k1), 5), K.TEXTO)
			if absf(k1 - k0) > 0.002:
				c.draw_rect(Rect2(x + an * minf(k0, k1), 10, an * absf(k1 - k0), 5), K.VERDE if k1 > k0 else K.ROJO)
			K.pinta(c, f[4] % f[2], Vector2(c.size.x, 17), 16, K.TEXTO if absf(k1 - k0) < 0.002 else (K.VERDE if k1 > k0 else K.ROJO), 2, 700, false))
		_cifras.add_child(c)
