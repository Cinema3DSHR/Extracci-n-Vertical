class_name TouchStick
extends Control
## Joystick táctil analógico. Aparece donde se apoya el dedo dentro de su zona (mitad izquierda / derecha de la pantalla)
## y devuelve un vector -1..1 proporcional a cuánto se estira: el movimiento usa la inclinación para la velocidad
## (sin botón de correr) y el apuntado usa la dirección. persist = true: al soltar, value queda en la última dirección
## (el apuntado no vuelve al centro).

signal released

@export var persist := false
@export var base_radius := 90.0
@export var tint := Color(0.93, 0.95, 0.97)
var value := Vector2.ZERO          ## -1..1 (y hacia abajo en pantalla)
var active := false
var _touch := -1
var _center := Vector2.ZERO
var _knob := Vector2.ZERO
var _rest := Vector2.ZERO
var doble := false                     ## con anillo de afuera: pasarse del borde es correr a fondo (sólo el de caminar)
var pasado := false
var aire := 1.0                        ## lo que le queda para correr a fondo (lo pone el HUD); -1 = sin aire
const AFUERA := 1.5
var key := ""                          ## nombre en la disposición personalizada (stick_l / stick_r)
var rest_frac := Vector2(0.5, 0.62)    ## posición de reposo del dibujo dentro de la zona (fracción)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rest = size * rest_frac

func set_rest_frac(f: Vector2) -> void:
	rest_frac = f
	_rest = size * f
	queue_redraw()

func radius() -> float:
	return base_radius * Settings.joystick_size * float(Settings.ctl_scale.get(key, 1.0))

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_rest = size * rest_frac

## Lo llama el HUD con los eventos táctiles (posición en coordenadas del HUD). Devuelve true si lo tomó.
func touch_event(index: int, pos: Vector2, pressed: bool, is_drag: bool) -> bool:
	var local := pos - global_position
	if pressed and not is_drag and _touch < 0 and Rect2(Vector2.ZERO, size).has_point(local):
		_touch = index
		active = true
		_center = local
		_update(local)
		return true
	if index != _touch:
		return false
	if is_drag:
		_update(local)
	elif not pressed:
		_touch = -1
		active = false
		pasado = false
		if not persist:
			value = Vector2.ZERO
		_knob = Vector2.ZERO
		released.emit()
		queue_redraw()
	return true

func _update(local: Vector2) -> void:
	var d := local - _center
	var r := radius()
	var tope := r * (AFUERA if doble else 1.0)
	if d.length() > tope:
		# el centro acompaña al dedo si se pasa del borde (no hay que volver para corregir)
		_center = local - d.normalized() * tope
		d = local - _center
	pasado = doble and d.length() > r * (1.12 if pasado else 1.25)
	_knob = d
	value = (d / r).limit_length(1.0)
	queue_redraw()

func _draw() -> void:
	var r := radius()
	var c := _center if active else _rest
	var k := c + (_knob if active else (value * r * 0.6 if persist else Vector2.ZERO))
	const K := preload("res://systems/ui/kit_ui.gd")
	K.disco(self, c, r, Color(0.035, 0.047, 0.062, 0.34))
	K.aro(self, c, r, Color(tint, 0.8 if active else 0.5), 0.45)
	if doble and active and value.length() > 0.85:                 # el anillo de afuera: hasta acá se estira para correr a fondo
		var ca := K.ROJO if aire < 0.0 else (K.FUERTE if pasado else tint)
		K.aro(self, c, r * AFUERA, Color(ca, 0.85 if pasado else 0.35), 0.45)
		K.pinta_icono(self, "rayo", c + value.normalized() * r * AFUERA, 20.0, Color(ca, 1.0 if pasado else 0.6))
	for i in 4:                                                   # cuatro marcas: para dónde y, cerca del borde, correr
		var u := Vector2.from_angle(i * PI * 0.5)
		K.bloque(self, Rect2(c + u * (r - 6.0) - Vector2.ONE - u.abs() * 2.0, Vector2(2, 2) + u.abs() * 4.0), Color(tint, 0.7))
	K.disco(self, k, r * 0.36, Color(0.035, 0.047, 0.062, 0.75))
	K.disco(self, k, r * 0.31, Color(tint, 0.85 if active else 0.42))
