extends Control
## TU OPERADOR en la portada (dueño 27/12/2026): parado en la vereda mojada de la torre, vestido y armado como vas a entrar a la extracción. Con su reflejo en el piso. Tocarlo abre el equipo.
## Es el mismo escenario 3D que usa la pantalla de equipo (operator_stage.gd), sin el disco blanco. De ahí sale también el retrato de la barra de arriba. Sin class_name (paquete de código).

signal toco

const EQUIPO := preload("res://systems/actor/equipo.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
var _e: OperatorStage
var _p := Vector2.ZERO
var _sk: Skeleton3D
var _n := 0                          ## cuadros desde que se armó: en los dos primeros la cámara todavía no tiene lugar

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_e = OperatorStage.new()
	_e.plataforma = false
	_e.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_e)
	_e.focus(0.93, 3.75)
	_e._yaw = 56.0
	_e._update_cam()
	vestir()
	Profile.changed.connect(vestir)

func vestir() -> void:
	var w := str(Profile.equipped.get("primary", ""))
	if w == "":
		w = str(Profile.equipped.get("secondary", ""))
	_e.hold(w, TIENDA.piezas(w) if w != "" else {})
	_e.op.aim_dir = Vector2(0.93, -0.36)                       # el arma baja: está esperando, no apuntando
	EQUIPO.vestir(_e.op, EQUIPO.de_perfil(), EQUIPO.tela())

func _process(_dt: float) -> void:
	_n += 1
	queue_redraw()

## Altura de los pies en este control.
func piso() -> float:
	return _e.project(Vector3(0, 0.05, 0)).y if _e and _e._cam and _e._cam.is_inside_tree() else size.y

## El pedazo del visor donde está la cabeza (para el retrato).
func cara() -> Rect2:
	if _sk == null:
		for q: Skeleton3D in _e.op.find_children("*", "Skeleton3D", true, false):
			if q.find_bone("mixamorig_Head") >= 0:
				_sk = q
				break
	if _sk == null:
		return Rect2(0, 0, 8, 8)
	var h := _sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone("mixamorig_Head")).origin
	var c := _e.project(h + Vector3(0, 0.08, 0))
	var l := absf(_e.project(h + Vector3(0, 0.42, 0)).y - _e.project(h).y)
	return Rect2(c.x - l * 0.5, c.y - l * 0.5, l, l)

func imagen() -> Texture2D:
	return _e.vp.get_texture() if _n > 2 and _e.vp else null

func _draw() -> void:
	var t := imagen()
	if t == null or t.get_width() < 8 or not _e._cam.is_current() or not is_visible_in_tree():
		return
	var y := piso()                                            # el reflejo: la misma imagen dada vuelta, que se pierde hacia abajo
	var h := minf(size.y - y + 60.0, 130.0)
	var pts := PackedVector2Array([Vector2(0, y), Vector2(size.x, y), Vector2(size.x, y + h), Vector2(0, y + h)])
	var v0 := y / size.y
	var v1 := (y - h * 1.6) / size.y
	draw_polygon(pts, PackedColorArray([Color(0.9, 0.85, 0.8, 0.42), Color(0.9, 0.85, 0.8, 0.42), Color(0.6, 0.68, 0.8, 0.0), Color(0.6, 0.68, 0.8, 0.0)]),
		PackedVector2Array([Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)]), t)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_p = ev.position
		elif ev.position.distance_to(_p) < 14.0:
			Sfx.play_ui("ui_click", -12.0)
			toco.emit()
	elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_e._yaw -= ev.relative.x * 0.4
		_e._update_cam()
