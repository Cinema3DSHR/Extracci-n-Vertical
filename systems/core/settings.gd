extends Node
## Configuración del jugador (autoload «Settings»): imagen, sonido y controles. Se guarda en user://settings.cfg. Los sistemas leen
## los valores y escuchan «changed» para reaplicarlos. (Las opciones del menú que no viajan en la APK están en systems/map/c90_options.gd.)

signal changed

const PATH := "user://settings.cfg"

## ---------- imagen ----------
var quality_preset := 1             ## sangre, chispas y polvo: 0 baja · 1 media · 2 alta
var particles := 1                  ## lo mismo, para los efectos
var render_scale := 1.0             ## resolución 3D relativa a 720p de alto (1.0 = 720p); el HUD siempre a resolución completa
var msaa := 0                       ## suavizado de bordes: 0 · 1 = 2x · 2 = 4x
var fps_target := 30                ## 30 o 60
var show_fps := false
## ---------- sonido ----------
var vol_master := 0.9
var vol_sfx := 1.0
var vol_ambient := 0.7
## ---------- controles ----------
var laser := true                   ## láser del arma del jugador
var haptics := true
var joystick_size := 1.0            ## escala de los joysticks virtuales
var ctl_pos := {}                   ## nombre del control → posición en fracciones de pantalla (Vector2); vacío = la de fábrica
var ctl_scale := {}                 ## nombre del control → escala propia (1.0 = normal)
var ctl_opacity := 0.9              ## transparencia de los controles táctiles
var ctl_mirror := false             ## modo zurdo: espeja todo el HUD táctil
## ---------- apuntado (joystick derecho) ----------
var aim_sens_h := 0.7               ## sensibilidad horizontal (1 = velocidad máxima de giro completa)
var aim_sens_v := 0.55              ## sensibilidad vertical (un poco menor: subir / bajar con control)
var aim_deadzone := 0.2             ## zona muerta del joystick (0..0.5)
var aim_curve := 1.8                ## curva de respuesta: 1 = lineal · >1 = más fino cerca del centro (apuntado lejano)
var aim_max_speed := 170.0          ## velocidad máxima de giro (grados por segundo)
var aim_smooth := 0.25              ## suavizado (0 = directo · 0.8 = muy suave)

## Valores de fábrica del apuntado (botón RESTABLECER).
const APUNTADO := {"aim_sens_h": 0.7, "aim_sens_v": 0.55, "aim_deadzone": 0.2, "aim_curve": 1.8, "aim_max_speed": 170.0, "aim_smooth": 0.25}

const KEYS := ["quality_preset", "particles", "render_scale", "msaa", "fps_target", "show_fps", "vol_master", "vol_sfx", "vol_ambient",
	"laser", "haptics", "joystick_size", "ctl_pos", "ctl_scale", "ctl_opacity", "ctl_mirror",
	"aim_sens_h", "aim_sens_v", "aim_deadzone", "aim_curve", "aim_max_speed", "aim_smooth"]

## Multiplicadores que usan los efectos (cantidad de partículas, vida del humo…).
static func level_mult(level: int) -> float:
	return [0.35, 0.7, 1.0][clampi(level, 0, 2)]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply()

func preset(level: int) -> void:
	quality_preset = clampi(level, 0, 2)
	particles = quality_preset
	apply()
	save_settings()

## Cambia un valor suelto (desde el menú).
func set_value(key: String, value) -> void:
	set(key, value)
	apply()
	save_settings()

## Punto de partida la primera vez (teléfono con poca placa de video → BAJA).
func autodetect() -> int:
	if not OS.has_feature("mobile"):
		return 2
	var placa := RenderingServer.get_video_adapter_name().to_lower()
	for floja in ["mali-4", "mali-t", "adreno (tm) 3", "adreno (tm) 50", "powervr", "mali-g5"]:
		if floja in placa:
			return 0
	return 1

## Escala 3D real: se calcula contra el alto de la pantalla para que 1.0 sea siempre 720p (un teléfono de 1080×2400 no
## dibuja 2,5 veces más píxeles de los que hacen falta). Nunca agranda por encima de la resolución nativa.
func effective_scale() -> float:
	var h := float(maxi(DisplayServer.window_get_size().y, 1))
	return clampf(720.0 * render_scale / h, 0.3, 1.0)

func apply() -> void:
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = effective_scale()
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(msaa, 0, 2)]
	Engine.max_fps = fps_target
	for b in [["Master", vol_master], ["SFX", vol_sfx], ["Ambiente", vol_ambient]]:
		var i := AudioServer.get_bus_index(b[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(b[1], 0.0001)))
	changed.emit()

func reset_aim() -> void:
	for k in APUNTADO:
		set(k, APUNTADO[k])
	save_settings()
	changed.emit()

func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in KEYS:
		cf.set_value("ajustes", k, get(k))
	cf.save(PATH)

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		quality_preset = autodetect()
		particles = quality_preset
		return
	for k in KEYS:
		if cf.has_section_key("ajustes", k):
			set(k, cf.get_value("ajustes", k))
	if quality_preset > 2:              # («personalizada» de versiones anteriores)
		quality_preset = clampi(particles, 0, 2)
