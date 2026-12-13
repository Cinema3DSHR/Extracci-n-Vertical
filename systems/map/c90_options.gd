extends RefCounted
## Opciones del mapa C90 (cámara cenital 90°). Se guardan aparte de Settings (que viaja en la APK) para poder agregarlas por paquete de código.
##  * altura: distancia de la cámara sobre el operador (m). Menos = más cerca y más detalle; más = ve más casa.
##  * fov: campo visual de la cámara cenital (grados).
##  * lead: cuánto se adelanta la cámara hacia donde apunta (0..1 del radio visible).
##  * radio: radio (m) alrededor del operador en que se cargan los mosaicos del mapa (cargan en CÍRCULO, no por cuadrantes).
const PATH := "user://c90.cfg"
const ALT_MIN := 5.0
const ALT_MAX := 28.0
static var altura := 13.0
static var fov := 40.0
static var lead := 0.18
static var radio := 15.0
static var killcam := true
static var _loaded := false

static func load_opts() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		altura = clampf(float(cf.get_value("c90", "altura", altura)), ALT_MIN, ALT_MAX)
		fov = clampf(float(cf.get_value("c90", "fov", fov)), 20.0, 70.0)
		lead = clampf(float(cf.get_value("c90", "lead", lead)), 0.0, 0.5)
		radio = clampf(float(cf.get_value("c90", "radio", radio)), 8.0, 30.0)
		killcam = bool(cf.get_value("c90", "killcam", killcam))

static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("c90", "altura", altura)
	cf.set_value("c90", "fov", fov)
	cf.set_value("c90", "lead", lead)
	cf.set_value("c90", "radio", radio)
	cf.set_value("c90", "killcam", killcam)
	cf.save(PATH)
