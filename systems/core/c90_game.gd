extends Node3D
## PARTIDA en un mapa PRERENDERIZADO (desde el 22/12/2026 el único mapa es el laboratorio LAB-02, systems/map/laboratorio_map.gd). Joystick izquierdo
## mueve, a la derecha se mira y apunta; cámara TÁCTICA en 3.ª persona (c90_camera.gd). Al abatir no hay cámara lenta ni rayos X: el juego sigue a
## velocidad normal y el abatido «tarda en caer» porque se tambalea (muerte de trapo, c90_trapo).
## Lo estático lo dibujó Blender; aquí sólo hay colisiones y lo vivo, sin luces ni sombreado del motor. (El prefijo c90_ es histórico: el mapa C90
## y la Hacienda se borraron; el motor quedó.)
## Sin class_name (se carga con preload desde scenes/main.gd): viaja en el paquete de código.

signal match_over(result: Dictionary)

const SEGUN := preload("res://systems/actor/segun_distancia.gd")
const MapS := preload("res://systems/map/laboratorio_map.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const CamS := preload("res://systems/camera/c90_camera.gd")
const BrazosS := preload("res://systems/actor/brazos_1p.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const Style := preload("res://systems/map/c90_style.gd")
const BakeOpt := preload("res://systems/map/bake_options.gd")
const ShotsS := preload("res://systems/map/c90_shots.gd")
const CamRotS := preload("res://systems/core/c90_camrot.gd")
const SangreS := preload("res://systems/map/c90_sangre_lab.gd")
const ManchasS := preload("res://systems/map/c90_blood.gd")
const PartidaS := preload("res://systems/modes/partida.gd")
const EspacioS := preload("res://systems/audio/espacio.gd")
const DOTACION := preload("res://systems/modes/dotacion.gd")
const RASTRO := preload("res://systems/core/rastro.gd")

var map
var map_script: Script = MapS          ## otro mapa con la misma interfaz (hereda de systems/map/c90_map.gd); se fija antes de agregar el nodo
var map_estilo := ""                   ## estilo del render del mapa (el laboratorio usa "laboratorio")
var map_id := ""                       ## mapas de combate (mapa_horneado.gd): carpeta de assets/mapas
var map_variante := ""                 ## tren: "_5" / "_7" / "_9" / "_11"
var map_tam := ""                      ## "" = completo · "chico" = con pasos cerrados
var modo := ""                         ## modo de juego (data/modos.json); "" = recorrido libre del laboratorio
var modo_n := 5                        ## jugadores por equipo
var reglas := {}                      ## lo elegido antes de jugar: {clave: valor} de `reglas` en data/modos.json
var luz_viva = null                    ## la luz del ambiente sobre lo vivo (systems/torre/luz_viva.gd)
var torre                              ## el mapa, si es un edificio por pisos (NIGHTFALL)
var espacio_s                          ## sonido con lugar (systems/audio/espacio.gd)
var partida                            ## árbitro (systems/modes/partida.gd) cuando hay modo
var hud_p                              ## marcador de la partida (systems/ui/hud_partida.gd)
var pide_uso := false                  ## el modo ofrece una acción con USAR (plantar / desactivar)
var style_script = Style               ## estilo de personajes (c90_style.gd)
var style_always := false              ## true = el estilo de personajes va siempre (no depende de la opción de C90)
var player
var camera
var hud: Hud
var mirar                       ## mirar libre táctil (c90_mirar.gd)
var hud_layer: CanvasLayer
var golpes
var controller: PlayerController
var npcs: Array = []
var kills := 0
var _panel: Control                    ## pausa y ajustes (systems/ui/settings_menu.gd)
var brazos                             ## vista en 1.ª persona (systems/actor/brazos_1p.gd)
var _tira_t := 0.0                     ## s que faltan para bajar la mira que puso el botón de disparo (Opt.fire_mira)
var _ads := false                      ## MIRA puesta (un toque la pone, otro la saca)
var _shade0 := 1.0
var _respawn := {}
var _lean_hold := 0             ## -1 / +1 mientras se mantiene apretado un botón (o Q / E)
var _lean_val := 0.0            ## inclinación actual -1..1: sube de a poco mientras se mantiene y SE QUEDA donde la dejás
var _vis_t := 0.0
var _style_t := 0.0
var _styled := {}
var _keys_prev := {}

## La partida se arma en varios cuadros cuando la abre el menú (main.gd): todo quieto (PROCESS_MODE_DISABLED) hasta que está lista. En las pruebas, de una.
var por_partes := false
var armada := false
var medir := false                      ## sólo para medir el teléfono (medir.gd): la incursión no usa ni toca lo guardado
var humo
signal lista
var _corte_t := 0

func respiro() -> void:
	if por_partes and Time.get_ticks_msec() - _corte_t > 12:
		await get_tree().process_frame
		_corte_t = Time.get_ticks_msec()

func _ready() -> void:
	if por_partes:
		process_mode = Node.PROCESS_MODE_DISABLED
	await _armar()
	if por_partes:
		process_mode = Node.PROCESS_MODE_INHERIT
	armada = true
	lista.emit()

func _armar() -> void:
	var ra = RASTRO.new()
	ra.name = "Rastro"
	ra.d = {"mapa": map_id if map_id != "" else "laboratorio", "modo": modo}
	add_child(ra)
	PlayerController.setup_input_map()
	Opt.load_opts()
	BakeOpt.load_opts()
	Fx.attach(self)
	humo = preload("res://systems/fx/humo.gd").new()          # estela de las balas y bocanada donde pegan
	humo.name = "Humo"
	preload("res://systems/fx/granadas.gd").limpiar()
	add_child(humo)
	_sangre_del_laboratorio()
	child_entered_tree.connect(_hijo_nuevo)
	_environment()
	add_child(preload("res://systems/audio/c90_sonidos.gd").new())
	map = map_script.new()
	map.name = "Mapa"
	if map_estilo != "":
		map.estilo = map_estilo
	if map_id != "":
		map.id_mapa = map_id
		map.variante = map_variante
		map.tam = map_tam
	map.por_partes = por_partes
	add_child(map)
	await respiro()
	await map.build()
	ManchasS.clear()
	ManchasS.set_mapa(map.d)
	var pasos = preload("res://systems/audio/c90_pasos.gd")
	pasos.set_mapa(map.d)
	_sabe = map.has_method("puede_verse")
	torre = map if map.has_method("planta") else null       # edificio por pisos (systems/torre/torre_map.gd): él responde qué hay bajo cada pie
	if torre:
		pasos.torre = map
		humo.mapa = map
		pasos.multinivel = true
		ManchasS.torre = map
		var lv = load("res://systems/torre/luz_viva.gd").new()       # la luz de cada ambiente sobre personas, armas y brazos
		lv.torre = map
		lv.juego = self
		add_child(lv)
		luz_viva = lv
	espacio_s = EspacioS.new()
	espacio_s.torre = torre
	add_child(espacio_s)
	map.radius = Opt.radio
	_apply_clean()
	await respiro()
	if modo != "":
		partida = (load("res://systems/modes/incursion.gd") if modo == "incursion" else PartidaS).new()
		partida.name = "Partida"
		partida.modo = modo
		partida.por_equipo = modo_n
		partida.nivel = 4 if medir else DATOS.nivel(DATOS.cual(modo))      # tu promedio de bajas en este modo
		partida.sin_premio = medir
		partida.preparar(self)
	await respiro()
	_spawn_player()
	await respiro()
	preload("res://systems/actor/c90_heridas.gd").real = modo == "incursion"
	if modo == "":
		for n in map.npcs:
			_spawn_npc(n)
	camera = CamS.new()
	camera.target = player
	camera.interior = torre != null
	espacio_s.oyente = player
	ShotsS.baked = map.baked
	add_child(camera)
	if map.get("alcance") != null:
		camera.far = map.alcance
	camera.make_current()
	_fx_sin_interpolacion()
	var cr := CamRotS.new()
	cr.juego = self
	add_child(cr)
	Settings.xray = 0                                    # sin anatomía ni rayos X en este juego (dueño 22/12/2026)
	Settings.xray_hits = 0
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	hud = Hud.new()
	hud.player = player
	hud.camera = camera
	hud.game = self
	hud_layer.add_child(hud)
	await respiro()
	hud.con_mochila = modo == ""
	hud.pause_pressed.connect(_toggle_panel)
	hud.boton.connect(_boton)
	golpes = preload("res://systems/ui/golpes_hud.gd").new()      # marca de impacto, de dónde te tiran, poca vida
	golpes.juego = self
	hud_layer.add_child(golpes)
	var se = preload("res://systems/ui/sentidos_hud.gd").new()    # detector, ruidos en las rápidas y trampas a la vista
	se.juego = self
	hud_layer.add_child(se)
	if partida and modo != "incursion":
		partida.ruido.connect(se.oido)
	mirar = preload("res://systems/core/c90_mirar.gd").new()
	add_child(mirar)
	mirar.setup(hud, camera, player)
	controller = PlayerController.new()
	controller.actor = player
	controller.hud = hud
	controller.camera = camera
	add_child(controller)
	ShotsS.oyente = player
	player.pateo.connect(camera.patada)
	brazos = BrazosS.new()
	brazos.jugador = player
	brazos.camara = camera
	add_child(brazos)
	player.brazos = brazos
	await respiro()
	var vs = preload("res://systems/core/c90_vista.gd").new()       # miras nocturna y térmica, linternas
	vs.juego = self
	add_child(vs)
	_vista()
	map.set_focus(player.global_position)
	_sonido_ambiente()
	if partida:
		add_child(partida)
		await partida.armar(player)
		var l: Array = partida.lugar_jugador()
		_poner_jugador(l[0], l[1])
		for a in npcs:
			vestir(a)
			await respiro()
		hud_p = (load("res://systems/ui/hud_incursion.gd") if modo == "incursion" else preload("res://systems/ui/hud_partida.gd")).new()
		hud_p.juego = self
		hud_p.p = partida
		hud_layer.add_child(hud_p)
		partida.termino.connect(func(_r: Dictionary):
			DOTACION.anotar(player)
			ESP.guardar()
			controller.set_physics_process(false))

## Suave: el ambiente acompaña y deja oír los pasos (dueño 24/12/2026: «los ambientes saturan, mucho ruido de agua»).
func _sonido_ambiente() -> void:
	var s := str(map.d.get("sonido", "interior")) if modo != "" or map_id != "" else "interior"
	match s:
		"agua": Sfx.ambient("amb_agua", -24.0)
		"mar": Sfx.ambient("amb_mar", -22.0)
		"tren": Sfx.ambient("amb_tren", -17.0)
		"edificio": Sfx.ambient("nf_ambiente", -20.0)
		"amb_wind", "exterior": Sfx.ambient("amb_viento", -22.0)
		_: Sfx.ambient("amb_sala", -23.0)

## Pone al jugador en su lugar mirando hacia el mapa.
func _poner_jugador(donde: Vector3, hacia: Vector3) -> void:
	player.global_position = donde
	var f := Vector2(hacia.x, -hacia.z)
	if f.length() > 0.1:
		player.aim_dir = f.normalized()
		player._yaw = atan2(player.aim_dir.x, -player.aim_dir.y)
	player.pitch = 0.0
	map.set_focus(donde)

## El árbitro decidió que volvés a entrar.
func volver_jugador() -> void:
	var l: Array = partida.lugar_jugador()
	if player == null or not is_instance_valid(player) or not player.revivir(l[0]):
		_respawn_player()
	else:
		_ads = false
		_lean_val = 0.0
	partida.yo.a = player
	player.team = 1
	for b in partida.gente:
		if b != partida.yo and b.eq == 1 and is_instance_valid(b.a):
			player.add_collision_exception_with(b.a)
			b.a.add_collision_exception_with(player)
	_poner_jugador(l[0], l[1])
	vestir(player)
	if rapida():                                        # otra vida: tu protección como la trajiste y el tope de cada cosa de nuevo
		proteger(player)
		DOTACION.cargar(player, gasta())
	if hud_p:
		hud_p.volvio()

## Partidas rápidas (y el recorrido libre): el jugador lleva lo que eligió; los demás, algo acorde a su nivel, nuevo en cada aparición.
func proteger(a) -> void:
	if a == player:
		DOTACION.proteger(a)
	else:
		DOTACION.proteger_otro(a)
func rapida() -> bool:
	return modo != "incursion"
## ¿Se descuenta de la bolsa lo que se use? En práctica y recorriendo el laboratorio, no.
func gasta() -> bool:
	return not modo in ["", "practica", "incursion"]
func _notification(q: int) -> void:
	if q in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:       # el teléfono puede cerrar el juego estando atrás
		DOTACION.anotar(player)

func vestir(a) -> void:
	EQUIPO.basico(a)
	style_script.apply(a, Opt.estilo == 1 or style_always)

## La sangre de siempre (Blood) asume un mapa de un solo piso y cajas visibles: en el laboratorio dejaba manchas en el aire.
func _sangre_del_laboratorio() -> void:
	var vieja := Blood.instance
	if vieja == null:
		return
	var nueva = SangreS.new()
	nueva.name = "SangreLab"
	vieja.get_parent().add_child(nueva)             # su _ready la deja como Blood.instance
	vieja.queue_free()

func _exit_tree() -> void:
	ESP.guardar()
	TechView.set_param("shade", _shade0)
	Engine.time_scale = 1.0

func _environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.64, 0.66, 0.66) if map_estilo == "" else Color(0.02, 0.026, 0.05)     # fuera del mapa: oscuro
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 1.0
	env.environment = e
	add_child(env)

## Sin sombreado de 4 tonos, sin luces ni sombras del motor (el mapa ya trae su luz): regla permanente del dueño para mapas prerenderizados.
func _apply_clean() -> void:
	_shade0 = TechView.shade
	TechView.set_param("shade", 0.0)
	Settings.shadows = 0
	Settings.lights = 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		_mute(l as Light3D)
	get_tree().node_added.connect(func(n: Node): if n is Light3D: _mute(n as Light3D))

func _mute(l: Light3D) -> void:
	l.light_cull_mask = 0
	l.shadow_enabled = false
	l.visible = false

const DATOS := preload("res://systems/modes/datos.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
var _mej = null
func _spawn_player() -> void:
	player = ActorS.new()
	player.name = "Jugador"
	player.character_id = "oliver"
	player.is_player = true
	player.team = 0
	player.max_health = 100.0
	add_child(player)
	player.global_position = map.start
	player.aim_dir = Vector2(0, 1)                      # norte (hacia la casa)
	player._yaw = 0.0
	player.add_to_group("perf_personajes_jugador")
	for slot in ["primary", "secondary"]:
		var wid := str(Profile.equipped.get(slot, ""))
		if rapida():
			wid = DOTACION.arma(slot)
		elif wid == "" or not Firearm.all_stats().has(wid):
			wid = DOTACION.DE_FABRICA[slot]
		var w: Firearm = player.give_weapon(slot, wid)
		PZ.poner(w, TIENDA.piezas(wid))                 # las piezas que le pusiste en el banco de armas
	BackGear.update(player)
	player.with_pack = modo in ["", "incursion"]        # mochila a la espalda (acción MOCHILA: bajarla, revisar, cerrar, colgarla)
	player.equip("primary")
	if _mej == null:                                    # tus habilidades y tu especialidad (la misma toda la partida, aunque vuelvas a entrar)
		_mej = ESP.efecto({}, "radar", 1) if medir else ESP.del_jugador()
	player.mej = _mej
	if medir or modo in ["", "practica"]:
		player.set_meta("sin_exp", true)
	EQUIPO.vestir(player, DOTACION.vestido() if rapida() else EQUIPO.de_perfil())
	if partida and partida.has_method("equipar"):            # incursión: sale con lo que hay en el alijo
		partida.equipar(player)
	else:
		if partida:
			partida.permitir(player)                    # ARMAS PERMITIDAS: sólo pistolas, sólo precisión…
		proteger(player)
		DOTACION.cargar(player, gasta())
	if partida:
		player.team = 1
		player.died.connect(func(info: Dictionary):
			DOTACION.anotar(player)
			partida.murio_jugador(info))
	else:
		player.died.connect(func(_i): get_tree().create_timer(2.5, true, false, true).timeout.connect(_respawn_player))

func _respawn_player() -> void:
	if player and is_instance_valid(player):
		player.queue_free()
	_spawn_player()
	camera.target = player
	brazos.encender(false)
	brazos.jugador = player
	player.brazos = brazos
	player.pateo.connect(camera.patada)
	hud.player = player
	espacio_s.oyente = player
	controller.actor = player
	if mirar:
		mirar.player = player
	_ads = false

func _spawn_npc(n: Dictionary) -> void:
	var a = ActorS.new()
	a.name = "NPC_" + str(n.get("n", "x"))
	a.character_id = "oliver"
	a.team = 1
	a.max_health = 100.0
	add_child(a)
	var c: Array = n.c
	a.global_position = Vector3(float(c[0]), float(n.get("y", 0.0)), float(c[1]))
	var yaw := deg_to_rad(float(n.get("yaw", 0.0)))              # brújula: 0 = norte, 90 = este
	a.aim_dir = Vector2(sin(yaw), cos(yaw))
	a._yaw = atan2(sin(yaw), -cos(yaw))
	a.add_to_group("enemies")
	var w: Firearm = a.give_weapon("primary", "m4a1")
	w.mag = w.mag_cap()
	a.equip("primary")
	a.died.connect(func(info: Dictionary): _on_npc_died(a, n, info))
	npcs.append(a)

func _on_npc_died(a: Node3D, n: Dictionary, info: Dictionary) -> void:
	if info.get("shooter") == player:
		kills += 1
		TimeFx.shake(0.12)                                 # sacudón corto al abatir; el juego NO se frena (sin cámara lenta ni pausa)
	# el cuerpo QUEDA un buen rato; el reemplazo entra más tarde y sólo si no lo ves aparecer (antes «revivía» a los 6 s en tu cara)
	get_tree().create_timer(CUERPO_S, true, false, true).timeout.connect(func():
		if is_instance_valid(a):
			a.queue_free()
		npcs.erase(a))
	get_tree().create_timer(RELEVO_S, true, false, true).timeout.connect(func(): _relevo(n))

const CUERPO_S := 40.0
const RELEVO_S := 20.0
func _relevo(n: Dictionary) -> void:
	if player == null or not is_instance_valid(player) or not is_inside_tree():
		return
	var c: Array = n.c
	var donde := Vector3(float(c[0]), float(n.get("y", 0.0)) + 1.2, float(c[1]))
	var ojo: Vector3 = camera.global_position
	var a_la_vista: bool = not camera.is_position_behind(donde) and get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(ojo, donde, 1 | 16)).is_empty()
	if player.global_position.distance_to(donde) < 9.0 or a_la_vista:
		get_tree().create_timer(3.0, true, false, true).timeout.connect(func(): _relevo(n))
		return
	_spawn_npc(n)

## Miembro cortado (Limb, lo crea Dismember junto al actor): la piel del personaje guarda debajo un material «papel» del dibujo técnico
## (tech_surface_vc) y Dismember copia ése, por eso los miembros salían blancos. Se lo reemplaza por el color real de los vértices
## (tech_color_vc), con el mismo estilo que el resto del cuerpo.
static var _vc_shader: Shader
func _hijo_nuevo(n: Node) -> void:
	if n is RigidBody3D:
		(n as RigidBody3D).collision_mask |= 16                 # pisos de los mapas de varios niveles
	if n is Limb:
		_colorear_miembro.call_deferred(n)

func _colorear_miembro(l: Limb) -> void:
	if not is_instance_valid(l) or l.suit == null or not (l.suit.mesh is ArrayMesh):
		return
	if _vc_shader == null:
		_vc_shader = load("res://systems/render/tech_color_vc.gdshader")
	var am := l.suit.mesh as ArrayMesh
	for i in am.get_surface_count():
		var src := am.surface_get_material(i) as ShaderMaterial
		if src == null or src.shader == null or not src.shader.resource_path.ends_with("tech_surface_vc.gdshader"):
			continue
		var vm := ShaderMaterial.new()
		vm.shader = _vc_shader
		am.surface_set_material(i, vm)

## Aplica el estilo a los actores nuevos (reaparecen NPC, cambia el equipo del jugador, se equipa otra arma).
func _restyle_new() -> void:
	if Opt.estilo != 1 and not style_always:
		return
	_restyle()

## Con la interpolación de física activa, los emisores reutilizados (fogonazos, polvo, chispas, marcas) se veían «viajar» desde donde estuvieron la vez anterior:
## la ráfaga salía lejos de la boca del arma. Los efectos de Fx se colocan a mano en el punto exacto, así que se les apaga la interpolación (sin tocar fx.gd, que está congelado).
func _fx_sin_interpolacion() -> void:
	for arr in Fx._pools.values():
		for n in arr:
			if is_instance_valid(n):
				(n as Node).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for lst in [Fx._marks, Fx._lights, Fx._debris]:
		for n in lst:
			if n is RigidBody3D:
				(n as RigidBody3D).collision_mask |= 16
			if is_instance_valid(n):
				(n as Node).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _restyle() -> void:
	if player and is_instance_valid(player):
		style_script.apply(player, Opt.estilo == 1 or style_always)
	for a in npcs:
		if is_instance_valid(a):
			style_script.apply(a, Opt.estilo == 1 or style_always)

## Mapas grandes: los NPC lejos del jugador se duermen (sin animación, física ni IA) y se despiertan al acercarse.
## Medido en el contenedor: 16 NPC activos cuestan ≈ 7 ms de script y ≈ 3 ms de física por cuadro (cada NPC: 73 nodos, 18 hitbox en huesos, 2 modificadores de esqueleto).
const NPC_DESPIERTA_M := 15.0
var _dormir_t := 0.0
func _dormir_lejanos(dt: float) -> void:
	_dormir_t -= dt
	if _dormir_t > 0.0 or player == null or not is_instance_valid(player):
		return
	_dormir_t = 0.3
	var pp: Vector3 = player.global_position
	for a in npcs + [player]:                                  # armas guardadas (espalda/funda) creadas después de aplicar el estilo: mismo color que la empuñada
		if is_instance_valid(a) and a.get("_stowed") is Dictionary:
			for n in a._stowed.values():
				if is_instance_valid(n) and not n.has_meta("estilo_ok"):
					style_script.apply(n, Opt.estilo == 1 or style_always)
					n.set_meta("estilo_ok", true)
	for a in get_tree().get_nodes_in_group("enemies") if partida == null else []:      # en los modos lo decide el árbitro (partida._lod)
		if not is_instance_valid(a) or a == player:
			continue
		var lejos: bool = a.global_position.distance_to(pp) > NPC_DESPIERTA_M + (4.0 if a.process_mode == Node.PROCESS_MODE_DISABLED else 0.0)
		a.process_mode = Node.PROCESS_MODE_DISABLED if lejos else Node.PROCESS_MODE_INHERIT
	camera.excluye.clear()
	# Las puertas nunca se duermen: dormida, la hoja quedaba sin choque (se veía cerrada y pasaban las balas, la vista y la gente) y no giraba aunque la abrieran.
	for dr in map.get("doors") if map.get("doors") != null else []:
		if is_instance_valid(dr):
			if dr.is_open() and dr.leaf != null and (dr as Node3D).global_position.distance_to(pp) < 3.5:
				camera.excluye.append(dr.leaf.get_rid())       # la hoja abierta no empuja la cámara

## 1.ª o 3.ª persona según Opt.vista (botón VISTA, tecla T o ajustes). Muerto, se mira el cuerpo desde afuera.
func _vista() -> void:
	camera.primera = Opt.vista == 1 and BrazosS.disponible()
	var on: bool = camera.primera and player != null and is_instance_valid(player) and not player.is_dead()
	brazos.encender(on)
	brazos.apuntar = camera.aim_k if on else 0.0
	if player != null and is_instance_valid(player):
		player.ocultar_cuerpo(on or (camera.pegada and not camera.primera))
		player.lado_andar = Opt.lado_andar and not on

func _process(dt: float) -> void:
	_dormir_lejanos(dt)
	_vista()
	if player and is_instance_valid(player):
		_tira_t = 0.45 if hud.hold.fire else maxf(_tira_t - dt, 0.0)
		camera.apuntar = (_ads or (Opt.fire_mira and _tira_t > 0.0) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) and not player.is_dead()
		player.apunta_mira = camera.aim_k
		SEGUN.mirar(camera, player)
	if player and is_instance_valid(player):
		map.set_focus(player.global_position)
		for k in [KEY_Q, KEY_E]:                 # Q / E: igual que los botones (un toque = inclinarse del todo; otro toque = recto)
			var on := Input.is_key_pressed(k)
			if on and not _keys_prev.get(k, false):
				_inclinar(-1 if k == KEY_Q else 1)
			_keys_prev[k] = on
		player.lean_in = _lean_val if _lean_val != 0.0 else _asomarse_solo(dt)
		_operator_keys()
		_update_ctx()
		_vis_t -= dt
		if _vis_t <= 0.0:
			_vis_t = 0.045
			_update_vision()
		_style_t -= dt
		if _style_t <= 0.0:
			_style_t = 1.0
			_restyle_new()
			_fx_sin_interpolacion()
	RenderingServer.global_shader_parameter_set("flash_c", Vector4(0, 0, 0, 1))      # sin destello global del motor

# ---------------------------------------------------------------------------------------------- visión

## QUÉ RIVALES SE DIBUJAN (dueño 24/12: «si es una parte del enemigo debo ver igual»). Antes un solo rayo al pecho prendía o apagaba el cuerpo entero: en una
## esquina o detrás de una pared baja desaparecía aunque asomara la cabeza o el arma. Ahora se dibuja si desde la CÁMARA se ve cualquier parte: rayos a todo el
## contorno (cabeza, costados, piernas, punta del arma), un poco más ancho que el cuerpo y adelantado a la velocidad, para que esté dibujado antes de asomar.
## Dónde lo corta la pared lo resuelve la placa, píxel por píxel. De cerca se dibuja siempre. Apagar los tapados sólo ahorra trabajo: no decide qué se ve.
## `asoma` (meta) = hay línea libre a alguna parte: con eso el árbitro lo mantiene despierto (partida._lod).
const CERCA_M := 7.0
var _sabe := false                     ## el mapa sabe qué ambientes se alcanzan a ver desde la cámara (puede_verse)
const CONTORNO := [Vector2(0, 0.94), Vector2(0, 0.6), Vector2(-1, 0.78), Vector2(1, 0.78), Vector2(-1, 0.45), Vector2(1, 0.45), Vector2(0, 0.1), Vector2(-1, 0.12), Vector2(1, 0.12)]
var _vis_n := 0
func _update_vision() -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_vis_n += 1
	var ojo: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_basis.z
	var borde := cos(minf(atan(tan(deg_to_rad(cam.fov) * 0.5) * get_viewport().get_visible_rect().size.aspect()) + 0.55, 1.5))
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var ahora := Time.get_ticks_msec()
	var q := PhysicsRayQueryParameters3D.create(ojo, ojo, 1 | 16)
	q.exclude = map.transparentes() if map.has_method("transparentes") else []
	var turno := 0
	for a in get_tree().get_nodes_in_group("enemies"):
		var n := a as Node3D
		if n == null or not is_instance_valid(n):
			continue
		turno += 1
		if n.visible and (turno + _vis_n) % 2 == 0:              # los que ya se ven se revisan la mitad de las veces
			continue
		var pts := _contorno(n, ojo)
		var libre := -1
		var ini := int(n.get_meta("vis_i", 0))                    # empieza por la parte que se vio la última vez: casi siempre alcanza con un rayo
		for i in pts.size():
			var m: int = (ini + i) % pts.size()
			var d: Vector3 = pts[m] - ojo
			if d.length_squared() > 1.0 and d.normalized().dot(fwd) < borde:
				continue
			q.to = pts[m]
			if space.intersect_ray(q).is_empty():
				libre = m
				break
		if libre >= 0:
			n.set_meta("vis_i", libre)
			n.set_meta("vis_t", ahora)
		n.set_meta("asoma", libre >= 0)
		var d2 := n.global_position - ojo
		var cerca: bool = absf(d2.y) < 3.0 and Vector2(d2.x, d2.z).length() < CERCA_M
		var tapado: bool = cerca and _sabe and not map.puede_verse(n.global_position)      # al lado, pero en un cuarto que no se ve por ningún vano
		n.visible = libre >= 0 or ahora - int(n.get_meta("vis_t", -9999)) < 300 or (cerca and not tapado)
		n.set_meta("tapado", tapado and not n.visible)

## Puntos del contorno de un rival, visto desde `ojo`.
func _contorno(n: Node3D, ojo: Vector3) -> PackedVector3Array:
	var res := PackedVector3Array()
	var tr = n.get("trapo")
	if tr != null and tr.activo:
		for x in tr.x:                                             # caído: los puntos del cuerpo de trapo
			res.append((x as Vector3) + Vector3.UP * 0.12)
		return res
	var p: Vector3 = n.global_position
	var vel: Vector3 = n.get("velocity") if n.get("velocity") != null else Vector3.ZERO
	var av := Vector2(n.get("aim_dir").x, -n.get("aim_dir").y) if n.get("aim_dir") != null else Vector2.ZERO
	var frente := Vector3(av.x, 0.0, av.y)
	var post := str(n.get("posture"))
	if post == "prone":
		for k in [1.0, 0.45, -0.3, -0.95]:
			res.append(p + frente * k + Vector3.UP * (0.42 if k > 0.0 else 0.28))
		return res
	var lado := (p - ojo).cross(Vector3.UP).normalized()
	var alto := 1.82 if post != "crouch" else 1.32
	var ancho: float = 0.42 + minf((absf(vel.dot(lado)) + absf(player.velocity.dot(lado))) * 0.08, 0.4)
	var pre := p + vel * 0.06
	for c in CONTORNO:
		res.append(pre + lado * (c.x * ancho) + Vector3.UP * (alto * c.y))
	res.append(pre + frente * 0.8 + Vector3.UP * alto * 0.8)      # la punta del arma
	return res

## Asomarse / inclinarse (dueño 18/12: «de a poco es lento»): un toque en ◀ o ▶ inclina DEL TODO hacia ese lado (rápido, ~0,15 s) y la cámara
## acompaña (se corre al costado y rota un poco, c90_camera). Otro toque en el mismo lado vuelve al centro.

## Botones del HUD que resuelve la partida. Teclado: Q / E inclinarse · Z tenderse · X hombro · B mochila · V volar puerta / arrastrar.
## ABRIR una puerta es el botón USAR; PATEARLA es GOLPE cerca de la puerta (c90_actor._melee).
func _boton(n: String) -> void:
	if player == null or not is_instance_valid(player) or player.is_dead():
		return
	match n:
		"ads": _ads = not _ads
		"lean_l": _inclinar(-1)
		"lean_r": _inclinar(1)
		"prone": _toggle_prone()
		"shoulder": _toggle_shoulder()
		"laser":
			Settings.laser = not Settings.laser
			Settings.save_settings()
		"vista":
			Opt.vista = 3 if Opt.vista == 1 else 1
			Opt.save()
		"linterna": player.linterna = not player.linterna
		"visor": player.set_meta("visor", not player.get_meta("visor", false))
		"pack": _mochila()
		"ctx": _ctx_action()
		"ctx2":
			var c: Array = _ctx_target()
			if c[0] == "ARRASTRAR":
				player.revive(c[1])

func _mochila() -> void:
	if hud_p != null and hud_p.has_method("mochila"):
		hud_p.mochila()
	else:
		player.backpack()

func _inclinar(side: int) -> void:
	_lean_val = 0.0 if side == 0 or is_equal_approx(_lean_val, float(side)) else float(side)

## ASOMARSE SOLO (dueño 24/12/2026): dos o tres pasos lentos de costado = estás por mirar por el borde de algo, así que se inclina hacia ese lado. Se queda asomado
## mientras no te muevas y se endereza al caminar para otro lado, correr o a los pocos segundos. El botón de inclinarse manda siempre.
const ASOMA_M := 1.7                     ## al descubierto, unos tres pasos lentos de costado
const ASOMA_ESQUINA_M := 0.6             ## con una esquina al lado alcanza con uno: está por mirar del otro lado
var _asoma_d := 0.0                    ## m recorridos de costado (con signo: + derecha)
var _asoma_s := 0.0
var _asoma_t := 0.0
func _asomarse_solo(dt: float) -> float:
	var v: Vector3 = player.velocity
	v.y = 0.0
	var f: Vector3 = player.aim_world()
	var der := f.cross(Vector3.UP).normalized()
	var lat := v.dot(der)
	var ade := v.dot(f)
	if player.gait == "run" or player.posture == "prone" or absf(ade) > maxf(0.5, absf(lat) * 0.75) or v.length() > 2.6 or player.busy():
		_asoma_d = 0.0
		_asoma_s = 0.0
	elif absf(lat) > 0.25:
		if signf(lat) != signf(_asoma_d):
			_asoma_d = 0.0
			_asoma_s = 0.0
		_asoma_d += lat * dt
		_asoma_t = 2.8
		if absf(_asoma_d) > (ASOMA_ESQUINA_M if _esquina(f, der * signf(lat)) else ASOMA_M):
			_asoma_s = signf(_asoma_d)
	else:
		_asoma_t -= dt
		if _asoma_s != 0.0 and _asoma_t < 0.4 and _esquina(f, der * _asoma_s):      # sigue pegado a la esquina: se queda asomado
			_asoma_t = 0.4
		if _asoma_t < 2.3 and _asoma_s == 0.0:
			_asoma_d = 0.0
		if _asoma_t <= 0.0:
			_asoma_d = 0.0
			_asoma_s = 0.0
	return _asoma_s

## ¿Tiene una pared adelante que se termina para ese lado? (el canto de una puerta, una columna, un pasillo que dobla)
func _esquina(f: Vector3, lado: Vector3) -> bool:
	var o: Vector3 = player.global_position + Vector3.UP * (1.35 if player.posture == "stand" else 0.95)
	var e: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var libre := func(p: Vector3, d: Vector3) -> bool: return e.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + d, 1)).is_empty()
	return libre.call(o, lado * 0.75) and libre.call(o + lado * 0.75, f * 2.2) and not (libre.call(o - lado * 0.1, f * 1.8) and libre.call(o - lado * 0.45, f * 1.8))

func _toggle_prone() -> void:
	if player and is_instance_valid(player):
		player.prone_in = not player.prone_in
		if player.prone_in:
			hud.crouch_toggle = false

## HOMBRO: elige el hombro de tiro cuando el tronco está recto (con la inclinación automática, asomarse a la izquierda lo pasa solo al izquierdo).
func _toggle_shoulder() -> void:
	if player and is_instance_valid(player):
		player.cambiar_hombro()

func _operator_keys() -> void:
	for k in [KEY_Z, KEY_X, KEY_B, KEY_V, KEY_T]:
		var on := Input.is_key_pressed(k)
		if on and not _keys_prev.get(k, false):
			match k:
				KEY_Z: _toggle_prone()
				KEY_X: _toggle_shoulder()
				KEY_B: _mochila()
				KEY_V: _ctx_action()
				KEY_T: _boton("vista")
		_keys_prev[k] = on

func _ctx_target():
	if player._drag != null:
		return ["SOLTAR", null]
	var d = player._door_near()
	if d != null and d.can_kick():
		return ["VOLAR", d]
	for a in get_tree().get_nodes_in_group("actors"):
		if a != player and is_instance_valid(a) and a.state == Actor.State.DOWN and a.team == player.team and (a as Node3D).global_position.distance_to(player.global_position) < 1.6:
			return ["ARRASTRAR", a]
	if torre != null and torre.vidrios.paso(player.global_position, player.aim_world()).size() > 0:
		return ["SALTAR", null]                              # mampara rota adelante
	return ["", null]

const ICONO_CTX := {"VOLAR": "volar", "ARRASTRAR": "arrastrar", "SOLTAR": "soltar", "SALTAR": "saltar", "": ""}
func _update_ctx() -> void:
	var c: Array = _ctx_target()
	hud.contexto("ctx", ICONO_CTX.get(c[0], ""), c[0])
	hud.contexto("ctx2", "reanimar" if c[0] == "ARRASTRAR" else "", "REANIMAR")
	hud.marcar("ads", camera.apuntar)
	hud.contexto("laser", "laser" if player.weapon() != null and player.weapon().stats.has("pz_laser") else "", "LÁSER")      # sólo si el arma lleva láser
	hud.marcar("laser", Settings.laser)
	hud.contexto("linterna", "linterna" if torre != null and player.weapon() != null and player.weapon().stats.has("pz_luz") else "", "LINTERNA")
	hud.marcar("linterna", player.linterna)
	var nv: bool = modo == "incursion" and preload("res://systems/actor/equipo.gd").lleva(player, "noche")      # la visión nocturna del casco: sólo sirve en la extracción
	hud.contexto("visor", "vista" if nv else "", "VISOR")
	hud.marcar("visor", nv and player.get_meta("visor", false))
	hud.marcar("prone", player.prone_in)
	hud.marcar("shoulder", player._izq)
	hud.marcar("lean_l", _lean_val < -0.5)
	hud.marcar("lean_r", _lean_val > 0.5)
	hud.marcar("crouch", hud.crouch_toggle and not player.prone_in)

func _ctx_action() -> void:
	if player == null or not is_instance_valid(player):
		return
	var c: Array = _ctx_target()
	match c[0]:
		"SOLTAR": player.drag_stop()
		"VOLAR": player.door_breach(c[1])
		"SALTAR": player.vault_window()
		"ARRASTRAR": player.drag_start(c[1])

# ---------------------------------------------------------------------------------------------- interfaz

## PAUSA: el juego se detiene y se abren los ajustes (los mismos del menú) con SEGUIR y SALIR.
func _toggle_panel() -> void:
	if _panel and is_instance_valid(_panel):
		_panel.queue_free()
		_panel = null
		get_tree().paused = false
		hud.oculto = false
		hud._layout()
		_restyle()
		return
	if partida and partida.fin:
		return
	get_tree().paused = true
	hud.oculto = true
	hud._layout()
	_panel = SettingsMenu.new()
	_panel.juego = self
	_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	hud_layer.add_child(_panel)
	_panel.closed.connect(_toggle_panel)
	_panel.salir.connect(func():
		Opt.save()
		DOTACION.anotar(player)
		get_tree().paused = false
		Engine.time_scale = 1.0
		match_over.emit({"result": "menu"}))
