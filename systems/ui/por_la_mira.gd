extends Control
## MIRAR POR LA MIRA sin ir a jugar (dueño 27/12/2026: «que se pueda ver cómo se ve la mira sin ir a probar»). No es una imitación: son los mismos brazos, la misma arma y la misma lente de la
## partida (systems/actor/brazos_1p.gd) en un polígono de tiro, con un rival de verdad parado a 10, 25, 50 o 100 metros. El dedo mueve la vista.
## Sólo existe mientras está abierta. Necesita el paquete de los brazos: `se_puede()`. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const BR := preload("res://systems/actor/brazos_1p.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const LEJOS := [10, 25, 50, 100]
const OJO := 1.62

class Ojo extends Camera3D:
	var _lejos := 25.0                      ## lo que el juego mide al empezar a apuntar: decide el aumento de las variables y con cuál de las dos miras se apunta (PZ.elige)

var arma := ""
var piezas := {}
static var metros := 25
var _vp: SubViewport
var _cam: Ojo
var _yo
var _el
var _br
var _k := 0.0
var _apunta := true
var _giro := Vector2.ZERO
var _giro_a := Vector2.ZERO
var _b_ap: Button
var _b_2: Button                             ## con dos miras: pasar a la otra
var _orden := -1
var _bot := {}
var _dato: Label

static func se_puede() -> bool:
	return BR.disponible()

## Se abre encima de todo: lo tapado no se dibuja mientras tanto y vuelve al cerrar.
static func abrir(arbol: SceneTree, id: String, pz: Dictionary) -> Control:
	var m: Control = load("res://systems/ui/por_la_mira.gd").new()
	m.arma = id
	m.piezas = pz
	var cl := CanvasLayer.new()
	cl.layer = 90
	var tapa := arbol.get_nodes_in_group("pantalla").filter(func(c): return c.visible)
	for c in tapa:
		c.visible = false
	m.tree_exited.connect(func():
		cl.queue_free()
		for c in tapa:
			if is_instance_valid(c):
				c.visible = true)
	arbol.root.add_child(cl)
	cl.add_child(m)
	return m

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var c := SubViewportContainer.new()
	c.stretch = true
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	c.add_child(_vp)
	_poligono()
	_cam = Ojo.new()
	_cam.near = 0.12
	_cam.far = 260.0
	_cam.fov = Opt.fov_1p
	_vp.add_child(_cam)
	_cam.position = Vector3(0, OJO, 0)
	_cam.make_current()
	_yo = _actor(Vector3(0, 0.05, 3.0), 0)
	var w: Firearm = _yo.give_weapon(Profile.slot_for(arma), arma)
	PZ.poner(w, piezas)
	_yo.equip(Profile.slot_for(arma))
	_yo.visible = false
	_el = _actor(Vector3(0, 0.05, -metros), 1)
	PZ.poner(_el.give_weapon("primary", "ak47"), {})
	_el.equip("primary")
	EQUIPO.vestir(_el, EQUIPO.de_piezas([Gear.piece("helmet_1"), Gear.piece("vest_2")]), "")
	_br = BR.new()
	_br.jugador = _yo
	_br.camara = _cam
	_vp.add_child(_br)
	_br.encender(true)
	_calor()
	# ---- botones
	var x := K.cabeza("POR LA MIRA", queue_free, false)
	x.position = Vector2(30, 16)
	add_child(x)
	_dato = K.texto("", 18, K.FUERTE, 700)
	_dato.position = Vector2(104, 66)
	add_child(_dato)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	h.grow_horizontal = Control.GROW_DIRECTION_BOTH
	h.offset_top = -78
	h.offset_bottom = -22
	add_child(h)
	for m in LEJOS:
		var b := K.boton("%d m" % m, "", Vector2(92, 56), "", 22)
		b.name = "m%d" % m
		b.pressed.connect(func(): poner_a(m))
		h.add_child(b)
		_bot[m] = b
	_b_ap = K.boton("BAJAR EL ARMA", "mira", Vector2(230, 56), "fuerte", 20)
	_b_ap.name = "Apuntar"
	_b_ap.pressed.connect(func():
		_apunta = not _apunta
		_b_ap.text = "  BAJAR EL ARMA" if _apunta else "  APUNTAR")
	h.add_child(_b_ap)
	if PZ.tiene_dos(w):
		_b_2 = K.boton("2.ª MIRA", "mira", Vector2(200, 56), "", 20)
		_b_2.name = "Segunda"
		_b_2.pressed.connect(_otra)
		h.add_child(_b_2)
	poner_a(metros)

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST:
		queue_free()

func _actor(p: Vector3, eq: int):
	var a = ActorS.new()
	a.character_id = "oliver"
	a.team = eq
	a.laser_enabled = false
	_vp.add_child(a)
	a.global_position = p
	return a

## La otra mira. La de 45° izquierda sólo se usa con el fusil en el hombro izquierdo: cambia de hombro, como en la partida.
func _otra() -> void:
	_orden = 0 if PZ.con_segunda(PZ.mira_de(_yo.weapon()), _cam._lejos) else 1
	_yo.shoulder_left = _orden == 1 and PZ.canto(_yo.weapon()) < 0.0
	poner_a(metros, true)

func poner_a(m: int, elegida := false) -> void:
	if not elegida:                                      # otra distancia: vuelve a elegir sola
		_orden = -1
		_yo.shoulder_left = false
	metros = m
	_el.global_position = Vector3(0, 0.05, -m)
	_el.reset_physics_interpolation()
	if _el.get("_yaw") != null:
		_el._yaw = PI
	_cam._lejos = PZ.elige(_yo.weapon(), float(m), _orden, -1.0 if _yo.shoulder_left else 1.0)
	_giro_a = Vector2(0, -atan(0.34 / float(m)))         # al pecho
	_giro = _giro_a
	_br.apuntar = 0.0                                    # las dobles eligen con cuál se mira al empezar a apuntar
	_k = 0.0
	for q in _bot:
		_bot[q].add_theme_stylebox_override("normal", K.caja(Color(K.FUERTE, 0.28) if q == m else Color(K.PIZARRA, 0.92), 8, K.FUERTE if q == m else K.LINEA, 1))
	var f: Dictionary = PZ.mira_de(_yo.weapon())
	var au: float = PZ.aumento(_yo.weapon(), true, _cam._lejos)
	var seg := PZ.con_segunda(f, _cam._lejos)
	var nom := str(f.get("n", "Mira de fábrica"))
	if seg and _orden == 1 or seg and PZ.ficha(str(PZ.de(_yo.weapon()).get("mira2", ""))).get("va", "") == "lente":
		nom = PZ.nombre(str(PZ.de(_yo.weapon()).mira2)) + {0.0: "", 1.0: " a 45°, inclinando el fusil", -1.0: " a 45°, del hombro izquierdo"}[PZ.canto(_yo.weapon())]
	if _b_2 != null:
		_b_2.text = "  VOLVER A LA 1.ª" if seg else "  2.ª MIRA"
	_dato.text = "%s  ·  %s  ·  rival a %d m" % [nom, "aumenta %s×" % str(snappedf(au, 0.1)).trim_suffix(".0").replace(".", ",") if au > 1.0 else "sin aumento", m]

## La térmica y la nocturna reciben los cuerpos como en la partida (systems/torre/luz_viva.gd).
func _calor() -> void:
	var ve := int(PZ.mira_de(_yo.weapon()).get("ve", 0))
	if ve > 0:
		for mi in _el.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).set_instance_shader_parameter("por_lente", Vector2(ve, 1.0))

func _process(dt: float) -> void:
	_k = move_toward(_k, 1.0 if _apunta else 0.0, dt / 0.35)
	var k := _k * _k * (3.0 - 2.0 * _k)
	_br.apuntar = _k
	_cam.fov = lerpf(Opt.fov_1p, _campo(), k)
	_giro = _giro.lerp(_giro_a, minf(dt * 14.0, 1.0))
	_cam.rotation = Vector3(_giro.y, _giro.x, 0)

## El mismo campo visual que da la cámara de la partida al apuntar (systems/camera/c90_camera.gd › _fov_1p).
func _campo() -> float:
	var w = _yo.weapon()
	var au: float = PZ.aumento(w, true, _cam._lejos)
	if PZ.en_la_lente(w, _cam._lejos):
		au = 1.2
	if au <= 0.0:
		var c := str(w.stats.get("class", ""))
		au = 4.0 if c in ["sniper", "dmr"] else (1.15 if c == "pistol" else 1.3)
	return rad_to_deg(atan(tan(deg_to_rad(Opt.fov_1p) * 0.5) / au) * 2.0)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var s := _cam.fov * 0.00003
		_giro_a = Vector2(clampf(_giro_a.x - ev.relative.x * s, -0.35, 0.35), clampf(_giro_a.y - ev.relative.y * s, -0.24, 0.2))

# ------------------------------------------------------------------------------------------------ el polígono

func _poligono() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cara := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, q: Color, e: Color) -> void:
		for p in [[a, q], [b, q], [c, e], [a, q], [c, e], [d, e]]:
			st.set_color(p[1])
			st.add_vertex(p[0])
	for i in 24:                                              # tramos de 5 m: la luz cae entre lámpara y lámpara
		var z0 := 5.0 - i * 5.0
		var z1 := z0 - 5.0
		var l0 := 0.55 if i % 2 == 0 else 1.0
		var l1 := 1.0 if i % 2 == 0 else 0.55
		var piso := Color(0.23, 0.24, 0.25)
		var pared := Color(0.33, 0.35, 0.37)
		cara.call(Vector3(-4, 0, z0), Vector3(4, 0, z0), Vector3(4, 0, z1), Vector3(-4, 0, z1), piso * l0, piso * l1)
		cara.call(Vector3(-4, 3.4, z0), Vector3(4, 3.4, z0), Vector3(4, 3.4, z1), Vector3(-4, 3.4, z1), pared * 0.45 * l0, pared * 0.45 * l1)
		for s in [-4.0, 4.0]:
			cara.call(Vector3(s, 0, z0), Vector3(s, 1.1, z0), Vector3(s, 1.1, z1), Vector3(s, 0, z1), Color(0.16, 0.20, 0.22) * l0, Color(0.16, 0.20, 0.22) * l1)
			cara.call(Vector3(s, 1.1, z0), Vector3(s, 3.4, z0), Vector3(s, 3.4, z1), Vector3(s, 1.1, z1), pared * l0, pared * l1)
		if i % 2 == 0:
			cara.call(Vector3(-1.2, 3.38, z1 + 0.4), Vector3(1.2, 3.38, z1 + 0.4), Vector3(1.2, 3.38, z1 - 0.4), Vector3(-1.2, 3.38, z1 - 0.4), Color(1, 0.96, 0.88), Color(1, 0.96, 0.88))
	for x in [-1.3, 1.3]:
		cara.call(Vector3(x - 0.04, 0.01, 5), Vector3(x + 0.04, 0.01, 5), Vector3(x + 0.04, 0.01, -112), Vector3(x - 0.04, 0.01, -112), Color(0.75, 0.52, 0.16), Color(0.75, 0.52, 0.16))
	cara.call(Vector3(-4, 0, -112), Vector3(4, 0, -112), Vector3(4, 3.4, -112), Vector3(-4, 3.4, -112), Color(0.20, 0.17, 0.14), Color(0.30, 0.26, 0.22))
	for m in LEJOS:                                            # raya, número y dos siluetas de papel a los costados
		var z := -float(m)
		cara.call(Vector3(-4, 0.012, z + 0.06), Vector3(4, 0.012, z + 0.06), Vector3(4, 0.012, z - 0.06), Vector3(-4, 0.012, z - 0.06), Color(0.85, 0.86, 0.86), Color(0.85, 0.86, 0.86))
		for s in [-2.5, 2.5]:
			var pa := Color(0.80, 0.78, 0.70)
			cara.call(Vector3(s - 0.32, 0.75, z), Vector3(s + 0.32, 0.75, z), Vector3(s + 0.32, 1.85, z), Vector3(s - 0.32, 1.85, z), pa, pa)
			var ng := Color(0.07, 0.07, 0.08)
			cara.call(Vector3(s - 0.21, 0.80, z + 0.02), Vector3(s + 0.21, 0.80, z + 0.02), Vector3(s + 0.23, 1.46, z + 0.02), Vector3(s - 0.23, 1.46, z + 0.02), ng, ng)
			cara.call(Vector3(s - 0.09, 1.46, z + 0.02), Vector3(s + 0.09, 1.46, z + 0.02), Vector3(s + 0.09, 1.72, z + 0.02), Vector3(s - 0.09, 1.72, z + 0.02), ng, ng)
			cara.call(Vector3(s - 0.05, 1.15, z + 0.03), Vector3(s + 0.05, 1.15, z + 0.03), Vector3(s + 0.05, 1.25, z + 0.03), Vector3(s - 0.05, 1.25, z + 0.03), Color(0.9, 0.25, 0.12), Color(0.9, 0.25, 0.12))
		var n := Label3D.new()
		n.text = "%d" % m
		n.font = K.letra(800)
		n.font_size = 96
		n.pixel_size = 0.006
		n.modulate = Color(K.FUERTE, 1.0)
		n.position = Vector3(-3.4, 2.75, z)
		_vp.add_child(n)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.vertex_color_is_srgb = true
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mt
	_vp.add_child(mi)
	var f := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(10, 0.4, 260)
	cs.shape = bx
	cs.position.y = -0.2
	f.add_child(cs)
	_vp.add_child(f)
