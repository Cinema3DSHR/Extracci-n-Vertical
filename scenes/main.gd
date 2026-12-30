extends Node
## Pantalla principal: portada, elección de mapa y modo (systems/ui/menu_principal.gd), partidas y pantallas del cuartel.
## Argumentos (pruebas y capturas): --laboratorio (entra directo al laboratorio) · --baja / --media / --alta (fuerza ese preset de calidad)

var partida: Node3D
var musica                                   ## systems/ui/musica.gd: la música de los menús
var menu: Control
var stage: Node3D                 ## (sin uso: la portada ya no dibuja la Torre; queda por compatibilidad con _free_stage)
var ui: CanvasLayer
var paquetes: Node                ## mapas que se bajan aparte (systems/core/paquetes.gd)
var _cfg := {}                    ## la partida que se está jugando (para OTRA VEZ)
const MenuS := preload("res://systems/ui/menu_principal.gd")
const CargandoS := preload("res://systems/ui/cargando.gd")
const PrestadoS := preload("res://systems/modes/prestado.gd")
const EnLineaS := preload("res://systems/net/en_linea.gd")
const PaquetesS := preload("res://systems/core/paquetes.gd")

func _ready() -> void:
	_dar_por_buena()
	preload("res://systems/core/al_dia.gd").poner()        # primero de todo: el catálogo de la actualización, no el de la APK
	EnLineaS.poner(Online)                       # y la cuenta de la actualización
	_smooth_motion()
	_borrar_paquetes_viejos()
	PrestadoS.sacar()                            # si se cerró en medio de una partida con equipo prestado, lo tuyo vuelve (y no se perdió nada)
	Profile.recover_raid()                       # ¿quedó una partida abierta de la vez anterior? (se perdió lo que se llevaba)
	Online.retomar()
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	var args := OS.get_cmdline_user_args()
	for lv in ["baja", "media", "alta"]:
		if "--" + lv in args:
			Settings.preset(["baja", "media", "alta"].find(lv))
	var opt = preload("res://systems/map/c90_options.gd")
	opt.load_opts()
	opt.imagen()                                 # resolución, detalle y bordes elegidos en AJUSTES › IMAGEN
	get_window().size_changed.connect(opt.imagen)
	if "--laboratorio" in args or "--c90" in args:
		start_partida()
		return
	Online.aviso.connect(_cartel)
	Online.novedades.connect(_novedades)
	if Online.available() and Online.modo() == "":              # la primera vez: cómo querés jugar
		_account(true)
		return
	show_menu()

## El lanzador espera 15 s para dar por buena una actualización; si el juego se cierra antes, la descarta. Salir a buscar el correo o cerrarlo a propósito
## no es una falla: con la primera pantalla ya puesta, se da por buena en ese momento. (Un cuelgue no avisa nada de esto: sigue contando como falla.)
func _notification(q: int) -> void:
	if ui != null and ui.get_child_count() > 0 and q in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE]:
		_sirve()

const PENDIENTE := "user://content/arranque_pendiente"
static func _sirve() -> void:
	if FileAccess.file_exists(PENDIENTE):
		DirAccess.remove_absolute(PENDIENTE)

## Y sin esperar a que se cierre (dueño 30/12/2026: bajó la 0.99.41 y el juego volvió al de la APK, sin OPERACIONES): si el teléfono mata el juego sin avisar en esos 15 s, la marca
## queda, y la próxima apertura descarta lo que haya, aunque sea una actualización recién bajada. Con la primera pantalla 2 s a la vista, ya sirve.
func _dar_por_buena() -> void:
	await get_tree().create_timer(2.0).timeout
	for i in 3:
		await get_tree().process_frame
	if ui != null and ui.get_child_count() > 0:
		_sirve()

## Si el lanzador descartó una actualización anterior, por qué. Se dice una vez, ya con otra que funciona.
func _descartada() -> String:
	const MALO := "user://content/codigo_malo.json"
	if not FileAccess.file_exists(MALO):
		return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string(MALO))
	DirAccess.remove_absolute(MALO)
	if not d is Dictionary:
		return ""
	var a: String = preload("res://systems/core/rastro.gd").motivo_android(4)
	return "Una actualización anterior no quedó puesta: %s.%s" % [str(d.get("motivo", "")), "\nEl teléfono dice: " + a if a != "" else ""]

## Paquetes de mapas que ya no existen (el cargador de la APK monta todo .pck que encuentre y nunca borra): se borran del teléfono para
## liberar lugar (C90 ≈ 338 MB, Hacienda ≈ 295 MB, Alfa Full). Si están montados en esta sesión, el espacio se libera al cerrar el juego.
const PAQUETES_VIEJOS := ["c90_prerender", "hacienda_prerender", "mapa_alfa_full", "alfa_full_prerender"]
func _borrar_paquetes_viejos() -> void:
	var dir := DirAccess.open("user://content")
	if dir == null:
		return
	var inst = JSON.parse_string(FileAccess.get_file_as_string("user://content/instalado.json")) if FileAccess.file_exists("user://content/instalado.json") else null
	var cambio := false
	for f in dir.get_files():
		for n in PAQUETES_VIEJOS:
			if f == n + ".pck" or f.begins_with(n + ".pck.") or f.begins_with(n + ".seg") or f == n + ".ver":   # paquete y partes a medio bajar
				dir.remove(f)
		if f.ends_with(".pck") and inst is Dictionary and inst.has(f.get_basename()) and f.get_basename() in PAQUETES_VIEJOS:
			inst.erase(f.get_basename())
			cambio = true
	if cambio:
		var fl := FileAccess.open("user://content/instalado.json", FileAccess.WRITE)
		if fl:
			fl.store_string(JSON.stringify(inst))

## Portada nueva (0.94): systems/ui/menu_principal.gd. `en` = "elegir" abre directo PARTIDAS RÁPIDAS desde el modo.
func show_menu(notice := "", en := "") -> void:
	if en == "preparar":
		_loadout()
		return
	PrestadoS.sacar()
	if musica == null:
		musica = load("res://systems/ui/musica.gd").new()
		add_child(musica)
	musica.suena()
	if menu:
		menu.queue_free()
	if paquetes == null:
		paquetes = PaquetesS.new()                              # vive acá: los mapas siguen bajando aunque se juegue o se cambie de pantalla
		paquetes.name = "Paquetes"
		paquetes.ocupado = func(): return partida != null
		add_child(paquetes)
	var notas: Array[String] = []
	if notice != "":
		notas.append(notice)
	var kit := Progression.emergency_kit()                     # contra la bancarrota: nunca quedás sin poder salir
	if kit != "":
		notas.append(kit)
	if not Profile.recovered.is_empty():
		notas.append("La partida anterior se interrumpió (el juego se cerró o se cortó): se perdió lo que llevabas, como si hubieras abandonado.")
		Profile.recovered = {}
	var ra: String = preload("res://systems/core/rastro.gd").informe()
	if ra != "":
		notas.append(ra)
	var de := _descartada()
	if de != "":
		notas.append(de)
	menu = MenuS.new()
	menu.paquetes = paquetes
	menu.aviso = "\n".join(notas)
	ui.add_child(menu)
	menu.jugar.connect(start_partida)
	menu.abrir.connect(_abrir)
	match en:
		"elegir": menu.elegir(0)
		"torre": menu.torre()
		"equipo": menu.equipo()
	_conectar_cuenta()

## Desde la preparación de la incursión se entra y se sale del alijo, el mercado y la armería: se vuelve a donde se estaba.
var _de_menu := ""
var _prep := {}                       ## la extracción que se está preparando

func _abrir(q: String) -> void:
	_de_menu = str(menu._en) if menu else ""
	match q:
		"armeria": _armory()
		"deposito", "preparar":
			_prep = menu.cfg_actual() if menu else _prep
			_loadout()
		"tienda": _market()
		"ranking": _ranking()
		"cuenta": _account()
		"ajustes": _settings()
		"encargos", "refugio", "operador": _hoja_de(q)
		"salir": get_tree().quit()

## ENCARGOS, TU REFUGIO y TU OPERADOR: se abren desde la portada o desde la extracción y vuelven a donde estabas.
func _hoja_de(q: String) -> void:
	if menu:
		menu.queue_free()
		menu = null
	var h: Control = load("res://systems/ui/%s_ui.gd" % q).new()
	ui.add_child(h)
	h.cerrar.connect(func():
		h.queue_free()
		show_menu("", _de_menu))

func _conectar_cuenta() -> void:
	if Online.available() and not Online.signed:
		await Online.restore()
	else:
		await Online.entrada()

## Lo que dice el servidor (que no aceptó algo, un logro): un cartelito abajo, de a uno, que se va solo en 3 segundos o apenas se lo toca (dueño 30/12/2026: el de arriba
## «tardó como un minuto… es molesto porque justo estaba preparando el equipo»). Los regalos van en la tarjeta de la portada (systems/ui/anuncio.gd).
var _cart: CanvasLayer
func _cartel(t: String) -> void:
	if t.begins_with("RECIBISTE"):                             # un regalo: en la tarjeta de la portada, que se cierra cuando uno quiere
		preload("res://systems/ui/anuncio.gd").regalos.append(t)
		_novedades()
		return
	const K := preload("res://systems/ui/kit_ui.gd")
	if _cart == null:
		_cart = CanvasLayer.new()
		_cart.layer = 70
		add_child(_cart)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		v.grow_horizontal = Control.GROW_DIRECTION_BOTH
		v.grow_vertical = Control.GROW_DIRECTION_BEGIN
		v.offset_bottom = -10
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cart.add_child(v)
	var c := PanelContainer.new()
	c.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: c.queue_free())
	c.add_theme_stylebox_override("panel", K.caja_viva(Color(K.NOCHE, 0.95), K.FUERTE, 10))
	var l := K.texto(t, 19, K.TEXTO, 600)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)
	for x in _cart.get_child(0).get_children():
		x.queue_free()
	_cart.get_child(0).add_child(c)
	var w := c.create_tween()
	w.tween_interval(3.0)
	w.tween_property(c, "modulate:a", 0.0, 0.5)
	w.tween_callback(c.queue_free)
func _novedades() -> void:
	if menu != null and is_instance_valid(menu) and menu._en == "portada" and menu.get_index() == ui.get_child_count() - 1:      # con la tienda o el equipo adelante, no
		menu.portada.call_deferred()

func _account(primera := false) -> void:
	_free_stage()
	var a := AccountScreen.new()
	a.primera = primera
	ui.add_child(a)
	a.closed.connect(func():
		a.queue_free()
		show_menu("", _de_menu))

func _free_stage() -> void:
	if stage:
		stage.queue_free()
		stage = null

## cfg = {mapa, modo, n, tam, variante, nombre, fotos, reglas, resumen} (systems/ui/opciones_partida.gd › cfg). Vacío = recorrido libre de LAB-02.
func start_partida(cfg := {}) -> void:
	if musica:
		musica.calla()
	_free_stage()
	_cfg = cfg
	var carga = CargandoS.new()
	carga.cfg = cfg if not cfg.is_empty() else {"mapa": "laboratorio", "nombre": "LAB-02", "fotos": ["nucleo"]}
	add_child(carga)
	if menu:
		menu.queue_free()
		menu = null
	if partida:
		partida.queue_free()
		partida = null
	await get_tree().process_frame                              # que la foto llegue a la pantalla antes de armar el mapa
	await get_tree().process_frame
	await carga.calentar()
	var mundo := {}
	if str(cfg.get("modo", "")) == "incursion" and not cfg.has("medir"):       # con cuenta, la extracción la abre el servidor
		mundo = await Online.abrir_incursion(int(cfg.get("contrato", 0)), bool(cfg.get("prestado", false)))
		if mundo.has("error"):
			carga.queue_free()
			show_menu(str(mundo.error), "torre")
			return
		carga.evento(mundo.get("evento"))
	if str(cfg.get("modo", "")) == "campania":                 # la misión entra con su equipo; lo tuyo queda guardado hasta que salgas
		var mis = load("res://systems/campania/mision.gd")
		if int(mis.leer().get("paso", 0)) == 0:
			var ci = load("res://systems/campania/cine_avion.gd").new()
			add_child(ci)
			await ci.lista
			carga.queue_free()
			ci.empezar()
			await ci.fin
			ci.queue_free()
			carga = CargandoS.new()
			carga.cfg = cfg
			add_child(carga)
			await get_tree().process_frame
			await get_tree().process_frame
		PrestadoS.fijo = mis.KIT
		PrestadoS.poner()
		PrestadoS.fijo = {}
	elif bool(cfg.get("prestado", false)):
		PrestadoS.poner()
	partida = load("res://systems/core/c90_game.gd").new()
	if cfg.has("medir"):
		partida.set_meta("medir", true)
	if not mundo.is_empty():
		partida.set_meta("mundo", mundo)
	if cfg.is_empty() or str(cfg.mapa) == "laboratorio":
		partida.map_script = load("res://systems/map/laboratorio_map.gd")
		partida.map_estilo = "laboratorio"
	elif str(cfg.modo) == "campania":
		partida.map_script = load("res://systems/campania/mapa_mision.gd")
		partida.map_estilo = "mapa"
		partida.map_id = "nightfall"
		partida.map_variante = "29:%d:4:%s" % [int(cfg.get("semilla", 7)), str(cfg.get("capitulo", "c1"))]
	elif str(cfg.mapa) == "nightfall":
		partida.map_script = load("res://systems/torre/%s.gd" % ("mundo_map" if bool(cfg.get("mundo", false)) else "torre_map"))
		partida.map_estilo = "mapa"
		partida.map_id = "nightfall"
		partida.map_variante = "%d:%d" % [int(cfg.get("plantas", 4)), int(cfg.get("semilla", 0)) if int(cfg.get("semilla", 0)) > 0 else randi() % 1000000 + 1]
		if cfg.has("contrato"):
			partida.map_variante += ":%d" % int(cfg.contrato)
	else:
		partida.map_script = preload("res://systems/map/cual.gd").de(str(cfg.mapa))
		partida.map_estilo = "mapa"
		partida.map_id = str(cfg.mapa)
		partida.map_variante = str(cfg.variante)
		partida.map_tam = str(cfg.tam)
	if not cfg.is_empty():
		partida.modo = str(cfg.modo)
		partida.modo_n = int(cfg.n)
		partida.reglas = cfg.get("reglas", {})
	partida.por_partes = true
	partida.medir = bool(cfg.get("medir", false))
	add_child(partida)
	if not partida.armada:
		await partida.lista
	partida.match_over.connect(_fin_partida)
	carga.listo(partida)
	if partida.medir:
		var m = load("res://systems/core/medir.gd").new()
		m.juego = partida
		partida.add_child(m)
		m.fin.connect(func(): _fin_partida({"result": "menu"}))

func _fin_partida(r: Dictionary) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Sfx.stop_ambient()
	var torre := str(_cfg.get("modo", "")) == "incursion"
	if str(_cfg.get("modo", "")) == "campania":
		PrestadoS.sacar()
	if Online.en_incursion():                                  # salió por el menú con la incursión empezada
		Profile.recover_raid()
		PrestadoS.sacar()
		Online.retomar()
		Profile.recovered = {}
	if str(r.get("result", "")) == "otra" and not torre:
		start_partida(_cfg)
		return
	partida.queue_free()
	partida = null
	if str(r.get("result", "")) == "otra":                    # otra extracción: primero se prepara el equipo
		_prep = _cfg.duplicate()
		_prep.erase("prestado")
		_loadout()
		return
	show_menu("", ("torre" if torre else "elegir") if str(r.get("result", "")) == "elegir" else "")

## Movimiento parejo: la física corre a 120 Hz (90 si la pantalla es de 90 Hz) y se apaga la interpolación de la física. La interpolación
## se confundía con todo lo que se mueve cuadro a cuadro (esqueleto, brazos con IK, arma, mira): el arma y las animaciones «vibraban».
## Con más pasos de física por cuadro no hace falta interpolar.
func _smooth_motion() -> void:
	var hz := DisplayServer.screen_get_refresh_rate()
	var ticks := 120
	if hz > 70.0 and hz < 100.0:
		ticks = 90
	Engine.physics_ticks_per_second = ticks
	Engine.max_physics_steps_per_frame = 8
	get_tree().root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _armory() -> void:
	_free_stage()
	var a := Armory.new()
	ui.add_child(a)
	a.closed.connect(func():
		a.queue_free()
		show_menu("", _de_menu))

func _loadout() -> void:
	_free_stage()
	if menu:                                                   # viene de una partida («otra») o de la tienda: el menú vuelve al cerrar
		menu.queue_free()
		menu = null
	var m := StashScreen.new()
	m.contrato = _prep
	var kit := Progression.emergency_kit()                     # nunca quedás sin poder salir
	ui.add_child(m)
	if kit != "":
		m._decir(kit)
	m.closed.connect(func():
		m.queue_free()
		show_menu("", "torre"))
	m.listo.connect(func():
		m.queue_free()
		start_partida(_prep))
	m.tienda.connect(func():
		m.queue_free()
		_de_menu = "preparar"
		_market())
	m.armeria.connect(func():
		m.queue_free()
		_de_menu = "preparar"
		_armory())

func _ranking() -> void:
	_free_stage()
	var r := RankingScreen.new()
	ui.add_child(r)
	r.closed.connect(func():
		r.queue_free()
		show_menu())

func _market() -> void:
	_free_stage()
	var m := Market.new()
	m.mundo = "rapidas" if _de_menu in ["equipo", "elegir"] else ("extraccion" if _de_menu in ["torre", "preparar"] else Market.ult_mundo)
	ui.add_child(m)
	m.closed.connect(func():
		m.queue_free()
		show_menu("", _de_menu))
	m.armeria.connect(func():
		m.queue_free()
		_armory())

func _settings() -> void:
	var sm := SettingsMenu.new()
	ui.add_child(sm)
	sm.closed.connect(sm.queue_free)
	sm.medir.connect(func():
		sm.queue_free()
		start_partida(load("res://systems/core/medir.gd").CFG))
