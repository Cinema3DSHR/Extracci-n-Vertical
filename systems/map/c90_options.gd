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
static var tilt := 75.0         ## inclinación de la cámara (grados sobre el piso; 90 = recta hacia abajo). Sólo con el mapa horneado
static var estilo := 1         ## 0 = color de siempre · 1 = color con la luz del render
static var haces := 0          ## 1 = haces de luz en el aire (c90_haces.gd), sólo con emergencia roja
static var ambiente := 1       ## 0 = C90 de día (el render de siempre, hojas de puerta pintadas) · 1 = EMERGENCIA ROJA (puertas vivas + red de luz); cambia al reiniciar el mapa
static var vel := 1.7          ## velocidad máxima de marcha (m/s): paso táctico
static var vision := true      ## el operador sólo ve lo que está dentro de su cono y con línea de visión
static var vmodo := "rivales"   ## estilo de visión (c90_niebla.gd): rivales · negro · penumbra · frio · linterna · periferica · adrenalina · humana
static var marcos := true      ## marcos de paredes visibles sobre lo oculto (c90_niebla.gd)
static var vista := 0          ## cámara: 0 = cenital (la de siempre) · 1 = tercera persona (sobre el hombro) · 2 = primera persona (prueba)
static var camrot := 0         ## 1 = la cámara gira para que lo que apuntás quede siempre arriba (prueba) · 0 = fija, norte arriba
static var memoria := false    ## lo ya explorado queda menos oscuro
static var cono := 130.0       ## ancho del cono de visión (grados)
static var inclina := 0.03     ## cuánto se asoma al inclinarse (m)
static var fire2 := false        ## segundo botón de disparo (mirar libre, 1.ª/3.ª persona)
static var fire2_x := 0.88
static var fire2_y := 0.62
static var fov_1p := 70.0        ## campo visual en 1.ª persona (°)
static var fov_3p := 62.0        ## campo visual en 3.ª persona (°)
static var dist_3p := 2.4        ## distancia de la cámara detrás del operador en 3.ª persona (m)
static var lado_3p := 0.45        ## corrimiento de la cámara hacia el hombro en 3.ª persona (m)
static var invertir_y := false        ## mirar libre: arrastrar hacia arriba baja la mira
static var mapa_todo_alta := true   ## LAB-02: todo el mapa en alta (comprimido para la placa); false = alta sólo cerca y delante
static var zonas_alta := 14        ## zonas del mapa en alta calidad a la vez (más = más memoria)
static var _loaded := false

## Vuelve todas las opciones a su valor de fábrica (y guarda). Los valores son los iniciales de arriba.
static func reset() -> void:
	altura = 13.0
	fov = 40.0
	lead = 0.18
	radio = 15.0
	killcam = true
	tilt = 75.0
	estilo = 1
	haces = 0
	ambiente = 1
	vel = 1.7
	vision = true
	vmodo = "rivales"
	marcos = true
	memoria = false
	camrot = 0
	vista = 0
	cono = 130.0
	inclina = 0.03
	fire2 = false
	fov_1p = 70.0
	fov_3p = 62.0
	dist_3p = 2.4
	lado_3p = 0.45
	invertir_y = false
	zonas_alta = 14
	mapa_todo_alta = true
	fire2_x = 0.88
	fire2_y = 0.62
	save()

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
		tilt = clampf(float(cf.get_value("c90", "tilt", tilt)), 55.0, 90.0)
		estilo = int(cf.get_value("c90", "estilo", estilo))
		ambiente = int(cf.get_value("c90", "ambiente", ambiente))
		haces = int(cf.get_value("c90", "haces2", haces))
		vmodo = str(cf.get_value("c90", "vmodo", vmodo))
		memoria = bool(cf.get_value("c90", "memoria", memoria))
		marcos = bool(cf.get_value("c90", "marcos", marcos))
		camrot = int(cf.get_value("c90", "camrot", camrot))
		vista = clampi(int(cf.get_value("c90", "vista", vista)), 0, 2)
		vel = clampf(float(cf.get_value("c90", "vel", vel)), 0.8, 4.0)
		vision = bool(cf.get_value("c90", "vision", vision))
		cono = clampf(float(cf.get_value("c90", "cono", cono)), 60.0, 220.0)
		inclina = clampf(float(cf.get_value("c90", "inclina", inclina)), 0.05, 0.5)
		fov_1p = clampf(float(cf.get_value("c90", "fov_1p", fov_1p)), 55.0, 95.0)
		fov_3p = clampf(float(cf.get_value("c90", "fov_3p", fov_3p)), 50.0, 90.0)
		dist_3p = clampf(float(cf.get_value("c90", "dist_3p", dist_3p)), 1.4, 4.5)
		lado_3p = clampf(float(cf.get_value("c90", "lado_3p", lado_3p)), 0.0, 0.9)
		invertir_y = bool(cf.get_value("c90", "invertir_y", invertir_y))
		mapa_todo_alta = bool(cf.get_value("c90", "mapa_todo_alta", mapa_todo_alta))
		zonas_alta = clampi(int(cf.get_value("c90", "zonas_alta", zonas_alta)), 6, 24)
		fire2 = bool(cf.get_value("c90", "fire2", fire2))
		fire2_x = clampf(float(cf.get_value("c90", "fire2_x", fire2_x)), 0.5, 0.97)
		fire2_y = clampf(float(cf.get_value("c90", "fire2_y", fire2_y)), 0.1, 0.95)

static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("c90", "altura", altura)
	cf.set_value("c90", "fov", fov)
	cf.set_value("c90", "lead", lead)
	cf.set_value("c90", "radio", radio)
	cf.set_value("c90", "killcam", killcam)
	cf.set_value("c90", "tilt", tilt)
	cf.set_value("c90", "estilo", estilo)
	cf.set_value("c90", "ambiente", ambiente)
	cf.set_value("c90", "haces2", haces)
	cf.set_value("c90", "vmodo", vmodo)
	cf.set_value("c90", "memoria", memoria)
	cf.set_value("c90", "marcos", marcos)
	cf.set_value("c90", "camrot", camrot)
	cf.set_value("c90", "vista", vista)
	cf.set_value("c90", "vel", vel)
	cf.set_value("c90", "vision", vision)
	cf.set_value("c90", "cono", cono)
	cf.set_value("c90", "inclina", inclina)
	cf.set_value("c90", "fire2", fire2)
	cf.set_value("c90", "fov_1p", fov_1p)
	cf.set_value("c90", "fov_3p", fov_3p)
	cf.set_value("c90", "dist_3p", dist_3p)
	cf.set_value("c90", "lado_3p", lado_3p)
	cf.set_value("c90", "invertir_y", invertir_y)
	cf.set_value("c90", "zonas_alta", zonas_alta)
	cf.set_value("c90", "mapa_todo_alta", mapa_todo_alta)
	cf.set_value("c90", "fire2_x", fire2_x)
	cf.set_value("c90", "fire2_y", fire2_y)
	cf.save(PATH)
