class_name SniperCamera
extends SideCamera
## HISTORIA: la vista es SIEMPRE la mira del francotirador, desde el edificio de enfrente (Chapter1.SNIPER_POS, ~300 m en z +).
## Aumento continuo ×3…×20 (la regla graduada del HUD); la retícula está en el primer plano focal (las milésimas valen lo
## mismo con cualquier aumento). Balanceo de respiración (CONTENER lo calma unos segundos y después tiembla), patada al
## disparar. Las tomas de la bala la toman prestada con override_target(); con snap = true va pegada a la bala.

const MAG_MIN := 3.0
const MAG_MAX := 20.0
const FOV_1X := 50.0                   ## campo vertical de «×1» (el aumento divide la tangente)
var origin := Vector3(12.0, 27.0, 300.0)
var aim := Vector3(-30.0, 1.5, 0.0)     ## centro de la mira en el plano z = 0
var mag := 4.0                          ## aumento actual
var limits := Rect2(-46.0, -1.0, 84.0, 30.0)
var hold_breath := false
var breath := 1.0                       ## aire que queda para contener (0..1)
var snap := false
var steady := false                    ## (pruebas) sin balanceo
var _sway_t := 0.0
var _kick := 0.0                        ## milirradianes de patada que quedan
var sway := Vector2.ZERO                ## desvío actual (m en el plano del blanco)

func _ready() -> void:
	super._ready()
	far = 1500.0
	near = 1.5
	fov = fov_for(mag)
	global_position = origin
	look_at(aim, Vector3.UP)

func fov_for(m: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV_1X) * 0.5) / m))

func set_mag(m: float) -> void:
	mag = clampf(m, MAG_MIN, MAG_MAX)

## Compatibilidad: 0/1/2 = ×4/×8/×16.
func set_zoom(i: int) -> void:
	set_mag([4.0, 8.0, 16.0][clampi(i, 0, 2)])

func cycle_zoom() -> void:
	set_mag(4.0 if mag >= 15.0 else (8.0 if mag < 7.5 else 16.0))

var zoom_i: int:
	get:
		return 0 if mag < 6.0 else (1 if mag < 12.0 else 2)

func range_to_aim() -> float:
	return origin.distance_to(aim)

## Píxeles por milésima (0,001 rad) con el aumento actual: para dibujar la retícula.
func px_per_mil() -> float:
	var h := get_viewport().get_visible_rect().size.y
	return h / (2.0 * tan(deg_to_rad(fov) * 0.5)) * 0.001

func meters_per_px() -> float:
	return range_to_aim() * 0.001 / maxf(px_per_mil(), 0.0001)

func pan(px: Vector2) -> void:
	var k := meters_per_px()
	aim.x = clampf(aim.x - px.x * k, limits.position.x, limits.end.x)
	aim.y = clampf(aim.y + px.y * k, limits.position.y, limits.end.y)

func kick() -> void:
	_kick = 22.0

## Punto del plano del blanco al que apunta el centro de la mira (con balanceo y patada).
func reticle_point() -> Vector3:
	var r := range_to_aim() * 0.001
	return aim + Vector3(sway.x, sway.y + _kick * r, 0)

func _process(delta: float) -> void:
	var rd := minf(delta / maxf(Engine.time_scale, 0.05), 0.05)
	near = 0.02 if override_active else 1.5
	if override_active:
		if snap:
			global_position = override_pos
			fov = override_fov
			look_at(override_look, Vector3.UP)
			return
		super._process(delta)
		return
	_sway_t += rd
	# respiración: contener calma el pulso ~5 s; sin aire, tiembla más hasta recuperarlo
	if hold_breath and breath > 0.0:
		breath = maxf(breath - rd / 5.0, 0.0)
	else:
		breath = minf(breath + rd / 4.0, 1.0)
	var amp_mil := 0.9
	if steady:
		amp_mil = 0.0
	elif hold_breath and breath > 0.0:
		amp_mil = 0.12
	elif breath < 0.25:
		amp_mil = 1.6
	var r := range_to_aim() * 0.001
	var target := Vector2(sin(_sway_t * 0.8) * 0.9 + sin(_sway_t * 2.3) * 0.25, sin(_sway_t * 1.25 + 0.7) * 0.6 + sin(_sway_t * 3.1) * 0.15) * amp_mil * r
	sway = sway.lerp(target, clampf(rd * 4.0, 0.0, 1.0))
	_kick = move_toward(_kick, 0.0, rd * (40.0 if _kick > 6.0 else 12.0))
	global_position = global_position.lerp(origin, clampf(rd * 3.0, 0.0, 1.0))
	fov = lerpf(fov, fov_for(mag), clampf(rd * 10.0, 0.0, 1.0))
	look_at(reticle_point(), Vector3.UP)

func release_override() -> void:
	override_active = false
	snap = false
