class_name SniperCamera
extends SideCamera
## HISTORIA: la vista SIEMPRE es la mira del francotirador, desde el otro edificio (Chapter1.SNIPER_POS, enfrente en z +). La
## mira apunta a un punto del plano de juego (aim, z = 0); se arrastra para mover y tiene 3 aumentos. Se balancea un poco con
## la respiración (menos con CONTENER). La cámara de bala (BulletTime / Sniper) la toma prestada con override_target(); con
## snap = true va pegada a la bala (sin suavizado).

const ZOOMS := [22.0, 11.0, 5.5]       ## campo de visión (grados) de ×2, ×4 y ×8
var origin := Vector3(14.0, 15.0, 58.0)
var aim := Vector3(-30.0, 1.5, 0.0)     ## centro de la mira en el plano z = 0
var zoom_i := 0
var limits := Rect2(-46.0, -1.0, 84.0, 26.0)
var hold_breath := false
var snap := false
var steady := false                    ## (pruebas) sin balanceo
var _sway_t := 0.0
var sway := Vector2.ZERO                ## desvío actual de la mira por la respiración (m en el plano)

func _ready() -> void:
	super._ready()
	far = 200.0
	fov = ZOOMS[zoom_i]
	global_position = origin
	look_at(aim, Vector3.UP)

func set_zoom(i: int) -> void:
	zoom_i = clampi(i, 0, ZOOMS.size() - 1)

func cycle_zoom() -> void:
	set_zoom((zoom_i + 1) % ZOOMS.size())

## Metros del plano por píxel de pantalla con el aumento actual (para arrastrar la mira).
func meters_per_px() -> float:
	var d := origin.distance_to(aim)
	var h := 2.0 * d * tan(deg_to_rad(float(ZOOMS[zoom_i])) * 0.5)
	return h / maxf(get_viewport().get_visible_rect().size.y, 1.0)

func pan(px: Vector2) -> void:
	var k := meters_per_px()
	aim.x = clampf(aim.x - px.x * k, limits.position.x, limits.end.x)
	aim.y = clampf(aim.y + px.y * k, limits.position.y, limits.end.y)

## Punto donde pega la mira ahora (centro de la pantalla) en el plano z = 0.
func reticle_point() -> Vector3:
	return aim + Vector3(sway.x, sway.y, 0)

func _process(delta: float) -> void:
	var rd := minf(delta / maxf(Engine.time_scale, 0.05), 0.05)
	if override_active:
		if snap:
			global_position = override_pos
			fov = override_fov
			look_at(override_look, Vector3.UP)
			return
		super._process(delta)
		return
	_sway_t += rd
	var amp := 0.0 if steady else (0.02 if hold_breath else 0.09)
	amp *= float(ZOOMS[0]) / float(ZOOMS[zoom_i]) * 0.35 + 0.65
	sway = Vector2(sin(_sway_t * 0.9) * amp, sin(_sway_t * 1.4 + 0.7) * amp * 0.7)
	global_position = global_position.lerp(origin, clampf(rd * 3.0, 0.0, 1.0))
	fov = lerpf(fov, float(ZOOMS[zoom_i]), clampf(rd * 8.0, 0.0, 1.0))
	look_at(reticle_point(), Vector3.UP)

func release_override() -> void:
	override_active = false
	snap = false
