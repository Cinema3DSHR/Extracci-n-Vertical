extends SubViewportContainer
## EL ARMA SOLA, para mirarla bien antes de comprarla (dueño 27/12/2026: «sólo el arma, así veo sus piezas, la doy vuelta… al acercar y girar»). Un dedo la gira para cualquier lado, dos la
## acercan hasta seis veces, doble toque la endereza. Con `carteles`, cada lugar dice qué pieza lleva: tocarlo se acerca (señal `toco`). La usan la ARMERÍA y el banco de piezas.
## Sin class_name (paquete de código).

signal toco(lugar: String)
signal corre(paso: int)              ## se tocó un puntito de la regla: correr hasta ahí lo que está en ese riel

const K := preload("res://systems/ui/kit_ui.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const RUI2 := preload("res://systems/ui/rieles_ui.gd")
const RI := preload("res://systems/actor/rieles.gd")
const CERCA_MAX := 6.0
## Desde dónde se mira cada riel: [vuelta, altura]
const DESDE := {"arr": [0.35, 0.30], "enc": [0.35, 0.22], "dd": [PI - 0.35, 0.42], "di": [0.35, 0.42], "izq": [0.18, 0.06], "der": [PI - 0.18, 0.06], "aba": [0.22, -0.34]}

var carteles := false
var arma := ""
var lugar := ""                      ## el que se está mirando (cartel encendido)
var piezas := {}
var _vp: SubViewport
var _cam: Camera3D
var _eje: Node3D
var _mod: Node3D
var _hecho := ""
var _largo := 0.8
var _altura := 0.3
var _centro := Vector3.ZERO
var _yaw := 0.0
var _alto := 0.10
var _vy := 0.0                       ## envión del dedo: sigue girando un poco al soltarla
var _foco := Vector3.ZERO
var _foco_a := Vector3.ZERO
var _zoom := 1.0
var _zoom_a := 1.0
var _toca := false
var _movio := 0.0
var _quieta := 0.0                   ## s sin tocarla: a los 4 vuelve a mecerse
var _dedos := {}
var _pinza := 0.0
var _yaw_a := NAN                    ## hacia dónde gira sola para mostrar el riel elegido
var _alto_a := NAN
var con_regla := true
var _regla := []                     ## [paso, ¿se puede?] de lo que está en el riel elegido
var _puntos := []                    ## [paso, dónde se dibujó]
var _aca := 0
var _capa: Control
var _cajas := {}                     ## lugar → Rect2 del cartel

func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = 10.0
	_cam.near = 0.05
	_vp.add_child(_cam)
	_eje = Node3D.new()
	_vp.add_child(_eje)
	_capa = Control.new()
	_capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.clip_contents = true
	_capa.draw.connect(_dibujar)
	add_child.call_deferred(_capa)
	gui_input.connect(_tocar)
	_yaw = 0.35

## El arma con esas piezas. Si es otra arma, vuelve a verse entera.
func mostrar(id: String, pz: Dictionary, sin_cargador := false) -> void:
	var k := PZ.id_arma(id, pz) + ("+-" if sin_cargador else "")
	arma = id
	piezas = pz
	_medir_regla()
	if k == _hecho:
		return
	var otra := _hecho.get_slice("+", 0) != id and _hecho.get_slice("+", 0) != k.get_slice("+", 0)
	_hecho = k
	if _mod:
		_mod.queue_free()
	_mod = PZ.copia_de(id, pz)
	_mod.rotation.y = PI * 0.5
	if sin_cargador:                                             # se lo sacaste: se ve el brocal vacío
		for mi: MeshInstance3D in _mod.find_children("*", "MeshInstance3D", true, false):
			mi.mesh = PZ.recortar(mi.get_meta("malla0", mi.mesh), pz, 0, PZ.G_CARG)
	_eje.add_child(_mod)
	var box := AABB()
	var uno := true
	for mi: MeshInstance3D in _mod.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible:
			continue
		var x := Transform3D()
		var p: Node = mi
		while p != _mod:
			x = (p as Node3D).transform * x
			p = p.get_parent()
		var bb: AABB = _mod.transform * x * mi.get_aabb()
		box = bb if uno else box.merge(bb)
		uno = false
	_largo = maxf(box.size.x, 0.25)
	_altura = box.size.y
	_centro = box.get_center()
	if otra:
		_foco = _centro
		_yaw = 0.35
		_alto = 0.10
	entera()

## Los lugares del riel que se está mirando, de a un centímetro: dónde puede ir lo que tiene puesto y dónde no.
func _medir_regla() -> void:
	_regla = []
	var s: String = RUI2.se_corre(arma, piezas, lugar) if carteles and con_regla else ""
	if s == "":
		return
	_aca = int(RI.puesto(piezas).get(s, ["", 0])[1])
	var si := RI.pasos(arma, piezas, s, lugar)
	if si.size() < 2:
		return
	for k in range(int(si.min()) - 3, int(si.max()) + 4):
		if k in si:
			_regla.append([k, true])
		elif not RI.paso(arma, piezas, s, lugar, k).begins_with("Ahí"):
			_regla.append([k, false])

func entera() -> void:
	_yaw_a = NAN
	_alto_a = NAN
	_foco_a = _centro
	_zoom_a = 1.0

## Se acerca a un lugar del arma (mira, boca, carg…).
func enfocar(lugar: String, cuanto := 1.7) -> void:
	var v = punto(lugar)
	if v == null:
		entera()
		return
	_foco_a = (_mod.basis * (v as Vector3)).lerp(_centro, 0.35 if cuanto < 2.0 else 0.0)
	_zoom_a = cuanto
	if DESDE.has(lugar):
		_yaw_a = DESDE[lugar][0]
		_alto_a = DESDE[lugar][1]

## Dónde está cada lugar, en el espacio del arma. null = esta arma no lo tiene.
func punto(lugar: String) -> Variant:
	if RUI2.es_riel(lugar):
		return RI.punto(arma, piezas, lugar)
	var m: Dictionary = PZ.montaje(arma, piezas)
	match lugar:
		"mira", "mira2": return Vector3(0, float(m.riel[0]) + 0.03, (float(m.riel[1]) + float(m.riel[2])) * 0.5) if m.has("riel") else null
		"boca", "cano": return Vector3(0, float(m[lugar if m.has(lugar) else "boca"][0]), float(m[lugar if m.has(lugar) else "boca"][1]))
		"abajo": return Vector3(0, float(m.abajo[0]) - 0.03, float(m.abajo[1])) if m.has("abajo") else null
		"lado": return Vector3(0, float(m.lado[1]), float(m.lado[2])) if m.has("lado") else null
		"laser": return Vector3(float(m.laser[0]), float(m.laser[1]), float(m.laser[2])) if m.has("laser") else null
		"carg": return Vector3(float(m.carg[0]), float(m.carg[1]), float(m.carg[2])) if m.has("carg") else null
		"culata": return Vector3(0, float(m.culata[0]), float(m.culata[1])) if m.has("culata") else null
	return null

func _process(dt: float) -> void:
	if not is_visible_in_tree() or _mod == null:
		return
	if _toca:
		_quieta = 0.0
		_yaw_a = NAN
		_alto_a = NAN
	else:
		_quieta += dt
		_yaw += _vy * dt
		_vy = move_toward(_vy, 0.0, absf(_vy) * 4.0 * dt + 0.02 * dt)
		if _quieta > 4.0 and _zoom_a <= 1.05:
			_yaw += dt * 0.18                                  # sola, da la vuelta entera muy despacio
	if not is_nan(_yaw_a):
		_yaw = lerp_angle(_yaw, _yaw_a, minf(dt * 7.0, 1.0))
		_alto = lerpf(_alto, _alto_a, minf(dt * 7.0, 1.0))
		_vy = 0.0
	_foco = _foco.lerp(_foco_a, minf(dt * 6.0, 1.0))
	_zoom = lerpf(_zoom, _zoom_a, minf(dt * 8.0, 1.0))
	_eje.rotation = Vector3(_alto, _yaw, 0)
	var asp := float(_vp.size.x) / maxf(_vp.size.y, 1.0)
	var ancho := _largo * (1.30 if carteles else 1.12) / _zoom
	_cam.position = Vector3(0, 0, maxf(ancho / asp, _altura * (1.75 if carteles else 1.2) / _zoom) * 0.5 / tan(deg_to_rad(_cam.fov * 0.5)))
	_eje.position = -(_eje.basis * _foco)
	if carteles:
		_capa.queue_redraw()

func _tocar(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed: _dedos[ev.index] = ev.position
		else: _dedos.erase(ev.index)
		_pinza = 0.0
		if _dedos.size() > 1:
			_movio = 99.0
	elif ev is InputEventScreenDrag:
		_dedos[ev.index] = ev.position
		if _dedos.size() > 1:
			var l: Array = _dedos.values()
			var d: float = (l[0] as Vector2).distance_to(l[1])
			if _pinza > 0.0:
				acercar(d / _pinza)
			_pinza = d
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed: acercar(1.15)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed: acercar(1.0 / 1.15)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			_toca = ev.pressed
			if ev.pressed:
				_movio = 0.0 if _dedos.size() < 2 else 99.0
				_vy = 0.0
				if ev.double_click:
					_yaw = 0.0
					_alto = 0.10
					entera()
			elif _movio < 12.0 and not _en_regla(ev.position):
				for q in _cajas:
					if (_cajas[q] as Rect2).grow(6).has_point(ev.position):
						Sfx.play_ui("ui_click", -12.0)
						toco.emit(str(q))
						break
	elif ev is InputEventMouseMotion and _toca and _dedos.size() < 2:
		_movio += ev.relative.length()
		var k := 0.008 / sqrt(_zoom)
		_yaw += ev.relative.x * k
		_vy = clampf(ev.velocity.x * k * 0.5, -4.0, 4.0)
		_alto = clampf(_alto + ev.relative.y * k * 0.8, -1.3, 1.3)

func _en_regla(p: Vector2) -> bool:
	var b := 26.0
	var k = null
	for q in _puntos:
		if p.distance_to(q[1]) < b:
			b = p.distance_to(q[1])
			k = q[0]
	if k == null:
		return false
	if int(k) != _aca:
		corre.emit(int(k))
	return true

static func corto(q: String) -> String:
	return RUI2.corto(q)

func acercar(k: float) -> void:
	_zoom_a = clampf(_zoom_a * k, 0.8, CERCA_MAX)
	_quieta = 0.0

func _dibujar() -> void:
	_cajas.clear()
	if not carteles or _mod == null or arma == "":
		return
	var arr := []
	var aba := []
	_dibujar_regla()
	for q in RUI2.lugares(arma, piezas):
		var v = punto(str(q))
		var pu: Array = RUI2.hay(arma, piezas, str(q))
		if v == null or str(q) == "mira2" or (str(q) in ["dd", "di"] and pu.is_empty() and str(q) != lugar):
			continue
		var p := _en_pantalla(v)
		if not Rect2(Vector2.ZERO, _capa.size).has_point(p):          # de cerca, sólo los lugares que se están viendo
			continue
		var e := {"q": str(q), "p": p, "n": " + ".join(pu.map(func(i): return PZ.nombre(str(i)))), "v": "libre" if RUI2.es_riel(str(q)) and str(q) != "arr" else "de fábrica"}
		if str(q) in ["mira", "boca", "cano", "laser", "lado", "arr", "enc", "dd", "di"]: arr.append(e)
		else: aba.append(e)
	for g in [[arr, 20.0], [aba, _capa.size.y - 54.0]]:
		var l: Array = g[0]
		l.sort_custom(func(a, b): return a.p.x < b.p.x)
		var ws := l.map(func(e): return maxf(K.letra(600).get_string_size(e.n if e.n != "" else e.v, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, 74.0) + 24.0)
		var xs := []
		for i in l.size():
			xs.append(maxf(clampf(l[i].p.x - ws[i] * 0.5, 8.0, _capa.size.x - ws[i] - 8.0), (xs[i - 1] + ws[i - 1] + 8.0) if i > 0 else 8.0))
		for i in range(l.size() - 1, -1, -1):                      # si no entran, se corren para la izquierda
			xs[i] = minf(xs[i], (xs[i + 1] - 8.0 if i < l.size() - 1 else _capa.size.x - 8.0) - ws[i])
		for i in l.size():
			var e: Dictionary = l[i]
			var r := Rect2(xs[i], g[1], ws[i], 42)
			var hay: bool = e.n != ""
			var c: Color = K.FUERTE if hay else K.SUAVE
			var de := Vector2(r.get_center().x, r.end.y if g[1] < 100.0 else r.position.y)
			_capa.draw_line(de, e.p, Color(c, 0.55), 1.0, true)
			_capa.draw_circle(e.p, 3.5, c)
			K.placa(_capa, r, K.NOCHE.lerp(K.FUERTE, 0.24) if e.q == lugar else Color(K.NOCHE, 0.86), K.FUERTE if e.q == lugar else Color(c, 0.6), 1.0, 6)
			K.pinta(_capa, corto(e.q), r.position + Vector2(12, 16), 12, c, 0, 700, false)
			K.pinta(_capa, e.n if hay else e.v, r.position + Vector2(12, 34), 16, K.TEXTO if hay else K.SUAVE, 0, 600, false)
			_cajas[e.q] = r

func _en_pantalla(v: Vector3) -> Vector2:
	return _cam.unproject_position(_eje.global_transform * (_mod.transform * v))

## La regla: un puntito por centímetro a lo largo del riel. Lleno = puede ir ahí (se toca y va); apagado = la mano, el fogonazo o la otra pieza lo tapan.
func _dibujar_regla() -> void:
	_puntos.clear()
	if _regla.is_empty() or _zoom < 1.3:
		return
	var corrido := Vector2(0, 40.0) if lugar != "arr" else Vector2(0, 34.0)
	var ps := []
	for q in _regla:
		var v = RI.punto(arma, piezas, lugar, q[0])
		if v == null:
			continue
		var p := _en_pantalla(v) + corrido
		if Rect2(Vector2.ZERO, _capa.size).grow(-6).has_point(p) and (ps.is_empty() or p.distance_to(ps[-1][1]) > 3.0):
			ps.append([q[0], p, q[1]])
	if ps.size() < 2:
		return
	_capa.draw_line(ps[0][1], ps[-1][1], Color(K.NOCHE, 0.75), 16.0, true)
	for q in ps:
		var aca: bool = int(q[0]) == _aca
		_capa.draw_circle(q[1], 7.0 if aca else (4.0 if q[2] else 2.5), K.FUERTE if aca else (K.TEXTO if q[2] else Color(K.ROJO, 0.8)), true, -1.0, true)
		if q[2]:
			_puntos.append([q[0], q[1]])
