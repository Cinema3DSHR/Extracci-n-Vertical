extends Node
## LA APERTURA: Bruno y Dante caminan por el costado de la bodega hasta la rampa y saltan. Es el mapa del avión con el motor de siempre (c90_game sin modo), sin pantalla ni
## controles, con tres cámaras; de noche con un velo azul. Se saltea tocando. Si el avión no está bajado (es una descarga aparte), se oye igual, en negro.
## Sin class_name (paquete de código).

signal fin
signal lista

const GameS := preload("res://systems/core/c90_game.gd")
const NAV := preload("res://systems/ai/nav_mapa.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const VOCES := preload("res://systems/campania/voces.gd")
const K := preload("res://systems/ui/kit_ui.gd")
const ROPA := ["helmet_3", "noche_1", "vest_3", "belt_3", "bolsa_3", "pack_3", "oidos_1", "ojos_5", "cara_3", "cuello_4"]
const Z := 7.1                           ## el pasillo del costado
const BORDE := -32.6

var g
var a                                    ## Bruno
var b                                    ## Dante
var voces
var _cam: Camera3D
var _capa: CanvasLayer
var _telon: ColorRect
var _noche: ColorRect
var _txt := []                           ## [Label quién, Label qué]
var _nav
var _t := 0.0
var _anda := false
var _toma := 0
var _salto := -1.0
var _saltando := {}                      ## actor → s en el aire
var _termina := false
var _desde := 0.0

static func hay() -> bool:
	return FileAccess.file_exists("res://assets/mapas/avion/h/indice.json")

func _ready() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 40
	add_child(_capa)
	_noche = ColorRect.new()                                 # de noche: se multiplica lo que ya está dibujado (una sola capa, y sólo en esta escena)
	_noche.color = Color(0.56, 0.68, 0.95)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_noche.material = m
	_capa.add_child(_llena(_noche))
	for y in [0.0, 1.0]:                                         # franjas de cine
		var f := ColorRect.new()
		f.color = Color.BLACK
		f.anchor_right = 1.0
		f.anchor_top = y
		f.anchor_bottom = y
		f.offset_top = 0.0 if y == 0.0 else -74.0
		f.offset_bottom = 74.0 if y == 0.0 else 0.0
		_capa.add_child(f)
	_telon = ColorRect.new()
	_telon.color = Color.BLACK
	_telon.mouse_filter = Control.MOUSE_FILTER_STOP
	_telon.gui_input.connect(func(e: InputEvent):
		if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed and _t > 1.0:
			_cerrar())
	_capa.add_child(_llena(_telon))
	for i in 2:
		var l := K.texto("", [15, 22][i], K.SUAVE if i == 0 else K.TEXTO, 700 if i == 0 else 600)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.anchor_right = 1.0
		l.anchor_top = 1.0
		l.anchor_bottom = 1.0
		l.offset_top = [-66.0, -44.0][i]
		l.offset_bottom = l.offset_top + 30.0
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_capa.add_child(l)
		_txt.append(l)
	var ti := K.texto("02:10   ·   MIL METROS SOBRE EL BANCO MERIDIANO", 20, K.TEXTO, 600)
	ti.position = Vector2(56, 26)
	_capa.add_child(ti)
	var sa := K.texto("TOCÁ PARA SALTEAR", 14, Color(K.SUAVE, 0.7), 600)
	sa.anchor_left = 1.0
	sa.anchor_right = 1.0
	sa.offset_left = -220.0
	sa.offset_top = 30.0
	_capa.add_child(sa)
	voces = VOCES.new()
	add_child(voces)
	voces.subtitulo.connect(func(q: String, t: String, _s: float):
		_txt[0].text = VOCES.NOMBRE[q]
		_txt[1].text = t)
	await voces.cargar(Callable(), ["bruno", "dante"])
	if hay():
		await _escena()
	lista.emit()

func _llena(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

func _escena() -> void:
	g = GameS.new()
	g.map_script = load("res://systems/map/cual.gd").de("avion")
	g.map_estilo = "mapa"
	g.map_id = "avion"
	g.modo = ""
	g.por_partes = true
	add_child(g)
	if not g.armada:
		await g.lista
	g.hud_layer.visible = false
	g.controller.set_physics_process(false)
	g.controller.set_process(false)
	for h in g.get_children():
		if h.get_script() != null and str(h.get_script().resource_path).get_file() in ["c90_camrot.gd", "c90_mirar.gd"]:
			h.queue_free()
	_nav = NAV.new()
	_nav.cargar("res://assets/mapas/avion/nav.json")
	g.player.visible = false                                     # el del motor no actúa: queda guardado, lejos
	g.player.process_mode = Node.PROCESS_MODE_DISABLED
	if g.brazos != null:
		g.brazos.process_mode = Node.PROCESS_MODE_DISABLED
		g.brazos.visible = false
	a = _actor()
	b = _actor()
	for q in [a, b]:
		q.give_weapon("primary", "m4a1" if q == a else "mp7")
		q.equip_now("primary")
		PZ.poner(q.weapons.primary, {"mira": "mira_holo", "boca": "silenciador"})
		EQUIPO.vestir(q, EQUIPO.de_piezas(ROPA.map(func(i):
			var z: Dictionary = Gear.piece(i)
			z["col"] = "negro"
			return z), "negro"), "negro")
	a.add_collision_exception_with(b)
	b.add_collision_exception_with(a)
	for q in [[a, Vector3(-10.0, 0, Z), Vector3(BORDE + 2.4, -1.0, 0.6)], [b, Vector3(-7.6, 0, Z), Vector3(BORDE + 4.0, -0.8, -1.2)]]:
		q[0].global_position = _piso(q[1])
		q[0].set_meta("ruta", _nav.camino(_piso(q[1]), _piso(q[2])))
		q[0].set_meta("i", 1)
	for q in [a, b]:
		q.aim_dir = Vector2(-1, 0)
		q._yaw = atan2(-1.0, 0.0)
	_cam = Camera3D.new()
	_cam.far = 700.0
	_cam.fov = 48.0
	g.add_child(_cam)
	_cam.make_current()
	_camara(0.0)

func _actor():
	var q = g.ActorS.new()
	q.character_id = "oliver"
	q.team = 1
	q.vista_persona = true
	g.add_child(q)
	g.npcs.append(q)
	return q

func _piso(p: Vector3) -> Vector3:
	return _nav.punto(maxi(_nav.cerca(p), 0))

## Se abre el telón.
func empezar() -> void:
	_anda = true
	if g == null:
		_txt[0].text = ""
	voces.guion([["bruno.av_minuto", 1.2], ["dante.av_veces", 0.9], "bruno.av_contando", "dante.av_gracioso", ["bruno.av_posicion", 0.8], ["dante.av_edificio", 0.7],
		["bruno.av_salto", 0.6, func(): _salto = 1.5], ["", 3.4, _cerrar]])

func _process(dt: float) -> void:
	_telon.modulate.a = move_toward(_telon.modulate.a, 1.0 if _termina or not _anda or g == null else 0.0, dt * (1.6 if _termina else 0.8))
	if voces._habla <= 0.0 and _txt.size() == 2:
		_txt[0].text = ""
		_txt[1].text = ""
	if not _anda:
		return
	_t += dt
	if g == null or a == null:
		return
	_llevar(a, dt)
	_llevar(b, dt)
	if _salto > 0.0:
		_salto -= dt
		if _salto <= 0.0:
			_saltando[a] = 0.0
			get_tree().create_timer(1.1, false).timeout.connect(func(): _saltando[b] = 0.0)
	_camara(dt)

## Camina hasta su lugar en la rampa y ahí espera; al saltar, corre los últimos pasos y se lo lleva el aire.
func _llevar(q, dt: float) -> void:
	if not is_instance_valid(q):
		return
	if _saltando.has(q):
		_saltando[q] += dt
		var s: float = _saltando[q]
		if q.is_physics_processing() and (q.global_position.x < BORDE + 1.1 or s > 0.8):
			q.set_physics_process(false)
			q._play("lab_d_falling_down", 0.15, 0.6, true)
			q.set_meta("v", Vector3(-3.6, 4.7, 0))
		if q.has_meta("v"):
			var v: Vector3 = q.get_meta("v")
			v.y -= 9.8 * dt
			v.x += 5.0 * dt                                       # el viento lo frena: se va para atrás del avión
			q.set_meta("v", v)
			q.global_position += Vector3(minf(v.x - 7.0 * minf(s, 2.0), -2.0), v.y, 0) * dt
			q.rotate_object_local(Vector3.RIGHT, dt * 0.5)
			return
		q.inp.move = Vector2(-1, 0)
		return
	var r: PackedVector3Array = q.get_meta("ruta")
	var n: int = q.get_meta("i")
	while n < r.size() and Vector2(r[n].x - q.global_position.x, r[n].z - q.global_position.z).length() < 0.45:
		n += 1
	q.set_meta("i", n)
	if n >= r.size():
		q.inp.move = Vector2.ZERO
		q.aim_dir = Vector2(-1, 0)
		return
	var d := Vector2(r[n].x - q.global_position.x, -(r[n].z - q.global_position.z)).normalized()
	q.inp.move = d * 0.85
	q.aim_dir = q.aim_dir.slerp(d, minf(dt * 5.0, 1.0)).normalized()

func _camara(_dt: float) -> void:
	var m: Vector3 = (a.global_position + b.global_position) * 0.5
	var toma := 0 if m.x > -13.4 else (1 if m.x > -26.5 else 2)
	if toma != _toma:
		_toma = toma
		_desde = _t
		_noche.color = Color(0.27, 0.34, 0.55) if toma == 2 else Color(0.56, 0.68, 0.95)      # afuera era de día en la foto
	var k := _t - _desde
	match _toma:
		0:                                                        # de frente, bajo, retrocediendo con ellos por el pasillo
			_cam.fov = 40.0
			_cam.global_position = Vector3(-17.0, 1.35 + sin(_t * 1.7) * 0.02, 6.9)
			_cam.look_at(m + Vector3(0, 1.4, 0))
		1:                                                        # desde la rampa: salen de entre la carga
			_cam.fov = 34.0
			_cam.global_position = Vector3(-31.6, 0.2 + k * 0.02, 1.6)
			_cam.look_at(m + Vector3(0, 1.15, 0))
		2:                                                        # desde adentro: la rampa y la nada
			_cam.fov = 50.0
			_cam.global_position = Vector3(-24.4 - k * 0.12, 1.35, 0.9)
			_cam.look_at(Vector3(-33.0, 0.55, -0.2))

func _cerrar() -> void:
	if _termina:
		return
	_termina = true
	voces.calla()
	await get_tree().create_timer(0.8, true, false, true).timeout
	fin.emit()
