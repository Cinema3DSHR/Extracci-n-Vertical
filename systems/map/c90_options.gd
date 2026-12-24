extends RefCounted
## Opciones de la partida (cámara en 3.ª persona, visión, controles, laboratorio; el nombre c90 es histórico). Se guardan aparte de Settings (que viaja en
## la APK) para poder agregarlas por paquete de código.
const PATH := "user://c90.cfg"
static var radio := 15.0        ## radio (m) alrededor del operador en que se cargan las zonas del mapa
static var estilo := 1        ## 0 = color de siempre · 1 = color con la luz del render
static var vel := 1.7        ## velocidad máxima de marcha (m/s): paso táctico
static var inclina := 0.03        ## cuánto se asoma al inclinarse (m)
static var fire2 := false        ## segundo botón de disparo
static var fire2_antes := Vector2.ZERO        ## dónde lo había puesto con la versión anterior (el Hud lo pasa al editor de controles, una vez)
static var vibra_tiro := true        ## el teléfono vibra corto con cada disparo propio
static var fire_mira := false        ## el botón de disparo también levanta la mira mientras se aprieta
static var sens_mira := 1.0        ## sensibilidad al apuntar con la mira (× la de siempre; el aumento de la mira ya se descuenta)
static var sens_tiro := 1.0        ## sensibilidad al girar con el dedo que está disparando
static var vista := 1        ## 1 = 1.ª persona (ojos del operador) · 3 = 3.ª persona (sobre el hombro)
static var lado_andar := true        ## 3.ª persona: al desplazarse de costado cambia de lado (pies y hombro)
static var fov_1p := 64.0        ## campo visual en 1.ª persona (°, vertical)
static var fov_3p := 62.0        ## campo visual de la cámara (°)
static var dist_3p := 2.4        ## distancia de la cámara detrás del operador (m)
static var lado_3p := 0.62        ## corrimiento de la cámara hacia el hombro (m)
static var invertir_y := false        ## mirar libre: arrastrar hacia arriba baja la mira
static var mapa_todo_alta := true        ## LAB-02: todo el mapa en alta (comprimido para la placa); false = alta sólo cerca y delante
static var zonas_alta := 14        ## zonas del mapa en alta calidad a la vez (más = más memoria)
static var leyendas := true        ## nombre chico debajo de cada botón de la pantalla
static var hud_v := 0        ## versión de la disposición de los botones (2 = botones chicos con dibujos, 24/12/2026)
static var _loaded := false

## Vuelve todas las opciones a su valor de fábrica (y guarda).
static func reset() -> void:
	radio = 15.0
	estilo = 1
	vel = 1.7
	inclina = 0.03
	fire2 = false
	vibra_tiro = true
	fire_mira = false
	sens_mira = 1.0
	sens_tiro = 1.0
	fov_1p = 64.0
	lado_andar = true
	fov_3p = 62.0
	dist_3p = 2.4
	lado_3p = 0.62
	invertir_y = false
	mapa_todo_alta = true
	zonas_alta = 14
	leyendas = true
	save()

static func load_opts() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		var v := int(cf.get_value("c90", "ver", 1))
		leyendas = bool(cf.get_value("c90", "leyendas", leyendas))
		hud_v = int(cf.get_value("c90", "hud_v", 0))
		radio = clampf(float(cf.get_value("c90", "radio", radio)), 8.0, 30.0)
		estilo = int(cf.get_value("c90", "estilo", estilo))
		vel = clampf(float(cf.get_value("c90", "vel", vel)), 0.8, 4.0)
		inclina = clampf(float(cf.get_value("c90", "inclina", inclina)), 0.05, 0.5)
		fire2 = bool(cf.get_value("c90", "fire2", fire2))
		if cf.has_section_key("c90", "fire2_x"):
			fire2_antes = Vector2(clampf(float(cf.get_value("c90", "fire2_x")), 0.5, 0.97), clampf(float(cf.get_value("c90", "fire2_y", 0.62)), 0.1, 0.95))
			if fire2_antes.distance_to(Vector2(0.88, 0.62)) < 0.005:          # nunca lo movió: ese lugar quedaba encima de GRANADA
				fire2_antes = Vector2.ZERO
		vibra_tiro = bool(cf.get_value("c90", "vibra_tiro", vibra_tiro))
		fire_mira = bool(cf.get_value("c90", "fire_mira", fire_mira))
		sens_mira = clampf(float(cf.get_value("c90", "sens_mira", sens_mira)), 0.2, 2.5)
		sens_tiro = clampf(float(cf.get_value("c90", "sens_tiro", sens_tiro)), 0.2, 2.5)
		vista = 3 if int(cf.get_value("c90", "vista", vista)) == 3 else 1
		lado_andar = bool(cf.get_value("c90", "lado_andar", lado_andar))
		fov_1p = clampf(float(cf.get_value("c90", "fov_1p", fov_1p)), 50.0, 80.0)
		if v >= 2:
			fov_3p = clampf(float(cf.get_value("c90", "fov_3p", fov_3p)), 50.0, 90.0)
		if v >= 2:
			dist_3p = clampf(float(cf.get_value("c90", "dist_3p", dist_3p)), 1.4, 4.5)
		if v >= 2:
			lado_3p = clampf(float(cf.get_value("c90", "lado_3p", lado_3p)), 0.0, 0.9)
		invertir_y = bool(cf.get_value("c90", "invertir_y", invertir_y))
		mapa_todo_alta = bool(cf.get_value("c90", "mapa_todo_alta", mapa_todo_alta))
		zonas_alta = clampi(int(cf.get_value("c90", "zonas_alta", zonas_alta)), 6, 24)

static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("c90", "ver", 2)              # 2 = cámara táctica (22/12/2026): los valores de cámara anteriores no se leen
	cf.set_value("c90", "leyendas", leyendas)
	cf.set_value("c90", "hud_v", hud_v)
	cf.set_value("c90", "radio", radio)
	cf.set_value("c90", "estilo", estilo)
	cf.set_value("c90", "vel", vel)
	cf.set_value("c90", "inclina", inclina)
	cf.set_value("c90", "fire2", fire2)
	cf.set_value("c90", "vibra_tiro", vibra_tiro)
	cf.set_value("c90", "fire_mira", fire_mira)
	cf.set_value("c90", "sens_mira", sens_mira)
	cf.set_value("c90", "sens_tiro", sens_tiro)
	cf.set_value("c90", "vista", vista)
	cf.set_value("c90", "fov_1p", fov_1p)
	cf.set_value("c90", "lado_andar", lado_andar)
	cf.set_value("c90", "fov_3p", fov_3p)
	cf.set_value("c90", "dist_3p", dist_3p)
	cf.set_value("c90", "lado_3p", lado_3p)
	cf.set_value("c90", "invertir_y", invertir_y)
	cf.set_value("c90", "mapa_todo_alta", mapa_todo_alta)
	cf.set_value("c90", "zonas_alta", zonas_alta)
	cf.save(PATH)
