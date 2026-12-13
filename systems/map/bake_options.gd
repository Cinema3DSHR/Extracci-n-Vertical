extends RefCounted
## Opciones del mapa PRERENDERIZADO (se guardan aparte de Settings para poder cambiarse por paquete de código, sin APK nueva).
## `clean` = sin sombreado ni luces ni sombras del motor: el mapa ya trae su luz pintada y encima el motor no agrega nada.
const PATH := "user://prerender.cfg"
static var clean := true
static var _loaded := false

static func load_opts() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		clean = bool(cf.get_value("prerender", "sin_luces_motor", true))

static func set_clean(v: bool) -> void:
	clean = v
	var cf := ConfigFile.new()
	cf.set_value("prerender", "sin_luces_motor", v)
	cf.save(PATH)
