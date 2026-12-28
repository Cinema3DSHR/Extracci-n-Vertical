extends RefCounted
## Opciones de la partida (cámara, controles; el nombre c90 es histórico). Se guardan aparte de Settings (que viaja en la APK) para poder agregarlas por
## paquete de código. Lo que NO se elige (dueño 24/12/2026: «hay configuraciones que el usuario no debe tener»: distancia y corrida de la cámara, campo
## visual de 3.ª persona, velocidad de marcha, luz de los personajes, sacudida y vibración del disparo) son valores fijos: no se guardan ni se leen.
const PATH := "user://c90.cfg"
static var radio := 15.0        ## radio (m) alrededor del operador en que se cargan las zonas del mapa
static var vel := 1.7        ## velocidad máxima de marcha (m/s): paso táctico
static var fire2 := true        ## segundo botón de disparo
static var fire2_antes := Vector2.ZERO        ## dónde lo había puesto con la versión anterior (el Hud lo pasa al editor de controles, una vez)
static var fire_mira := true        ## el botón de disparo también levanta la mira mientras se aprieta
static var sens_mira := 1.0        ## sensibilidad al apuntar con la mira (× la de siempre; el aumento de la mira ya se descuenta)
static var sens_tiro := 1.0        ## sensibilidad al girar con el dedo que está disparando
static var vista := 1        ## 1 = 1.ª persona (ojos del operador) · 3 = 3.ª persona (sobre el hombro)
static var lado_andar := true        ## 3.ª persona: al desplazarse de costado cambia de lado (pies y hombro)
static var fov_1p := 64.0        ## campo visual en 1.ª persona (°, vertical)
static var fov_3p := 62.0        ## campo visual de la cámara (°)
static var dist_3p := 2.4        ## distancia de la cámara detrás del operador (m)
static var lado_3p := 0.62        ## corrimiento de la cámara hacia el hombro (m)
static var invertir_y := false        ## mirar libre: arrastrar hacia arriba baja la mira
static var mapa_todo_alta := true        ## todas las imágenes del mapa en alta (LAB-02: 236 MB); false = sólo las 14 más cercanas (70 MB). La torre no lo usa: carga por piso
static var zonas_alta := 14        ## zonas del mapa en alta calidad a la vez (más = más memoria)
static var leyendas := true        ## nombre chico debajo de cada botón de la pantalla
static var hud_v := 0        ## versión de la disposición de los botones (2 = botones chicos con dibujos, 24/12/2026)
static var alto_3d := 720        ## alto en píxeles con que se dibuja el 3D (0 = el de la pantalla). Los botones y textos van siempre a la resolución de la pantalla
static var detalle := 100        ## % de detalle de personajes y armas: menos = versiones con menos polígonos desde más cerca
static var fps_lugar := 0        ## dónde se escriben los cuadros por segundo: 0 arriba · 1 izquierda · 2 derecha · 3 abajo
static var marca := 0        ## lo que se ve adonde va el tiro cuando el arma no lleva láser: 0 punto · 1 círculo · 2 cruz · 3 nada
static var bordes := 0        ## suavizado de bordes (MSAA): 0 no · 1 = 2× · 2 = 4×
static var _loaded := false

## Lleva a la pantalla las opciones de IMAGEN. Settings (viaja en la APK) las tiene fijas al arrancar: acá mandan éstas.
static func imagen() -> void:
	Settings.render_scale = 100.0 if alto_3d <= 0 else alto_3d / 720.0
	Settings.msaa = bordes
	Settings.apply()                         # avisa con `changed`: los brazos de 1.ª persona cambian ahí de versión (brazos_1p._detalle)
	var vp := Settings.get_viewport()
	if vp:
		vp.mesh_lod_threshold = {100: 1.0, 75: 3.0, 50: 6.0, 25: 14.0}.get(detalle, 1.0)

## Teléfono viejo: placa de video de la época de Android 5 y 6, o menos de 2,2 GB de memoria.
static func viejo() -> bool:
	if not OS.has_feature("mobile"):
		return false
	var placa := RenderingServer.get_video_adapter_name().to_lower()
	for x in ["adreno (tm) 3", "adreno (tm) 4", "adreno (tm) 50", "mali-4", "mali-t", "powervr rogue g6", "powervr rogue ge8"]:
		if x in placa:
			return true
	return int(OS.get_memory_info().get("physical", 4000000000)) < 2200000000

## Tamaño real con que se está dibujando el 3D, para mostrarlo.
static func tam_3d() -> Vector2i:
	var w := DisplayServer.window_get_size()
	return Vector2i(Vector2(w) * Settings.effective_scale())

## Vuelve todas las opciones a su valor de fábrica (y guarda).
static func reset() -> void:
	marca = 0
	fire2 = true
	fire_mira = true
	sens_mira = 1.0
	sens_tiro = 1.0
	fov_1p = 64.0
	lado_andar = true
	invertir_y = false
	mapa_todo_alta = true
	leyendas = true
	save()

static func load_opts() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		if viejo():                      # la primera vez en un teléfono de hace años (Moto G3…): arranca con la imagen más liviana; después manda lo que elija
			alto_3d = 480
			detalle = 25
		return
	leyendas = bool(cf.get_value("c90", "leyendas", leyendas))
	hud_v = int(cf.get_value("c90", "hud_v", 0))
	if int(cf.get_value("c90", "ver", 1)) >= 3:      # antes de la 3 venían apagados de fábrica: se encienden una vez; desde ahí manda lo que elija
		fire2 = bool(cf.get_value("c90", "fire2", fire2))
		fire_mira = bool(cf.get_value("c90", "fire_mira", fire_mira))
	if cf.has_section_key("c90", "fire2_x"):
		fire2_antes = Vector2(clampf(float(cf.get_value("c90", "fire2_x")), 0.5, 0.97), clampf(float(cf.get_value("c90", "fire2_y", 0.62)), 0.1, 0.95))
		if fire2_antes.distance_to(Vector2(0.88, 0.62)) < 0.005:          # nunca lo movió: ese lugar quedaba encima de GRANADA
			fire2_antes = Vector2.ZERO
	sens_mira = clampf(float(cf.get_value("c90", "sens_mira", sens_mira)), 0.2, 2.5)
	sens_tiro = clampf(float(cf.get_value("c90", "sens_tiro", sens_tiro)), 0.2, 2.5)
	vista = 3 if int(cf.get_value("c90", "vista", vista)) == 3 else 1
	lado_andar = bool(cf.get_value("c90", "lado_andar", lado_andar))
	fov_1p = clampf(float(cf.get_value("c90", "fov_1p", fov_1p)), 50.0, 80.0)
	invertir_y = bool(cf.get_value("c90", "invertir_y", invertir_y))
	mapa_todo_alta = bool(cf.get_value("c90", "mapa_todo_alta", mapa_todo_alta))
	alto_3d = int(cf.get_value("c90", "alto_3d", alto_3d))
	fps_lugar = clampi(int(cf.get_value("c90", "fps_lugar", fps_lugar)), 0, 3)
	detalle = int(cf.get_value("c90", "detalle", detalle))
	bordes = clampi(int(cf.get_value("c90", "bordes", bordes)), 0, 2)
	marca = clampi(int(cf.get_value("c90", "marca", marca)), 0, 3)

static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("c90", "ver", 3)
	var d := {"leyendas": leyendas, "hud_v": hud_v, "fire2": fire2, "fire_mira": fire_mira, "sens_mira": sens_mira, "sens_tiro": sens_tiro, "vista": vista,
		"fov_1p": fov_1p, "lado_andar": lado_andar, "invertir_y": invertir_y, "mapa_todo_alta": mapa_todo_alta,
		"alto_3d": alto_3d, "detalle": detalle, "bordes": bordes, "fps_lugar": fps_lugar, "marca": marca}
	for k in d:
		cf.set_value("c90", k, d[k])
	cf.save(PATH)
