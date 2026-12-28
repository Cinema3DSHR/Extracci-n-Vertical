extends Control
## Lanzador (cliente liviano). La APK trae el motor y el código; los personajes, armas, sonidos y cada mapa
## (assets) viajan en paquetes .pck que se descargan al abrir el juego, se verifican (SHA-256) y se montan encima.
##
## Flujo: lee el manifiesto (boot/update_config.json → manifest_url) → por cada paquete obligatorio compara su versión con la
## instalada (user://content/instalado.json) → descarga sólo lo que falta o cambió → monta todos → abre el menú.
## Sin internet: sigue con lo que ya tenga descargado (si falta algo, avisa y deja reintentar).
## Si el contenido ya está dentro del proyecto (editor, PC, compilaciones completas), no descarga nada.
##
## La firma de la APK es siempre la misma: instalar una APK nueva encima conserva los datos del juego (ajustes, etc.).

const CONTENT_DIR := "user://content"
const INSTALLED := "user://content/instalado.json"
const NEXT_SCENE := "res://scenes/main.tscn"
const PROBE := "res://assets/lined/characters/oliver.scn"
const PCKZ := preload("res://boot/pckz.gd")
const CODE_PACK := "codigo"                       ## paquete de CÓDIGO (systems/ scenes/ data/): parcha la APK sin reinstalar
const PENDING := "user://content/arranque_pendiente"
const BAD_CODE := "user://content/codigo_malo.json"

var _label: Label
var _sub: Label
var _bar: ProgressBar
var _retry: Button
var _skip: Button
var _bajarla: Button
var _http: HTTPRequest
var _manifest := {}
var _installed := {}
var _queue: Array = []
var _cur: Dictionary = {}
var _total_bytes := 0
var _done_bytes := 0
var _apk := 0

func _ready() -> void:
	_build_ui()
	# contenido ya presente (editor / PC / compilación completa): nada que descargar
	if ResourceLoader.exists(PROBE) and not OS.has_feature("android") and OS.get_environment("EV_FORZAR_DESCARGA") == "":
		_go()
		return
	_apk = int(_read_json("res://boot/local_version.json").get("apk", 0))
	_installed = _read_json(INSTALLED)
	DirAccess.make_dir_recursive_absolute(CONTENT_DIR)
	_check()

## La misma torre y el mismo letrero de la portada, en el mismo lugar: al terminar de bajar, el menú aparece encima sin que cambie la imagen. Todo esto va adentro del APK.
const FOTOS := "res://systems/ui/fotos/"
const AMBAR := Color(1.0, 0.66, 0.2)
func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.047, 0.062)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var pic := TextureRect.new()
	pic.texture = load(FOTOS + "nightfall_portada.webp")
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(pic)
	var logo := TextureRect.new()
	logo.texture = load(FOTOS + "logo.webp")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.position = Vector2(58, 12)
	logo.size = Vector2(364, 116)
	add_child(logo)
	var band := ColorRect.new()
	band.color = Color(0.035, 0.047, 0.062, 0.86)
	band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_top = -156
	add_child(band)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	v.offset_top = -138
	v.offset_left = 58
	v.offset_right = -58
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	_label = Label.new()
	_label.add_theme_font_override("font", load("res://systems/ui/fuentes/barlow_700.woff2"))
	_label.add_theme_font_size_override("font_size", 28)
	_label.add_theme_color_override("font_color", Color(0.93, 0.95, 0.97))
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(_label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(600, 10)
	_bar.show_percentage = false
	_bar.add_theme_stylebox_override("background", _caja(Color(1, 1, 1, 0.16)))
	_bar.add_theme_stylebox_override("fill", _caja(AMBAR))
	_bar.visible = false
	v.add_child(_bar)
	_sub = Label.new()
	_sub.add_theme_font_override("font", load("res://systems/ui/fuentes/barlow_500.woff2"))
	_sub.add_theme_font_size_override("font_size", 21)
	_sub.add_theme_color_override("font_color", Color(0.62, 0.68, 0.75))
	v.add_child(_sub)
	var fila := HBoxContainer.new()                        # a la derecha, sobre la banda: no empujan al texto fuera de la pantalla
	fila.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fila.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	fila.offset_top = -72
	fila.offset_bottom = -16
	fila.offset_right = -58
	fila.add_theme_constant_override("separation", 12)
	add_child(fila)
	_skip = _boton("CONTINUAR CON LO QUE TENGO", Color(0.16, 0.2, 0.25), Color(0.93, 0.95, 0.97))
	_skip.pressed.connect(_go)
	fila.add_child(_skip)
	_retry = _boton("REINTENTAR", AMBAR, Color(0.06, 0.07, 0.09))
	_retry.pressed.connect(func():
		_retry.visible = false
		_check())
	fila.add_child(_retry)
	_bajarla = _boton("BAJARLA", AMBAR, Color(0.06, 0.07, 0.09))
	_bajarla.pressed.connect(func(): OS.shell_open(str(_read_json("res://boot/update_config.json").get("apk_url", ""))))
	fila.add_child(_bajarla)
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.timeout = 30.0
	add_child(_http)

func _caja(c: Color, m := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(4)
	s.content_margin_left = m
	s.content_margin_right = m
	return s

func _boton(t: String, fondo: Color, letra: Color) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_override("font", load("res://systems/ui/fuentes/barlow_700.woff2"))
	b.add_theme_font_size_override("font_size", 22)
	for q in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(q, _caja(fondo if q != "pressed" else fondo.darkened(0.2), 26))
	for q in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(q, letra)
	b.visible = false
	return b

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

func _say(t: String, sub := "") -> void:
	_label.text = t
	_sub.text = sub

# ---------------------------------------------------------------- manifiesto

func _check() -> void:
	_say("Buscando novedades…")
	var url := str(_read_json("res://boot/update_config.json").get("manifest_url", ""))
	if OS.get_environment("EV_MANIFEST_URL") != "":
		url = OS.get_environment("EV_MANIFEST_URL")      # (pruebas) servidor local
	if url == "":
		_finish_offline()
		return
	_http.download_file = ""
	_http.timeout = 30.0
	_http.request_completed.connect(_on_manifest, CONNECT_ONE_SHOT)
	if _http.request(url) != OK:
		_http.request_completed.disconnect(_on_manifest)
		_finish_offline()

func _on_manifest(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_finish_offline()
		return
	var d = JSON.parse_string(body.get_string_from_utf8())
	if not d is Dictionary:
		_finish_offline()
		return
	_manifest = d
	if int(_manifest.get("min_apk", 0)) > _apk:
		# el contenido nuevo necesita código nuevo: no se baja (podría no funcionar con esta APK)
		_say("Hay una versión nueva del juego", "Se instala encima y no perdés nada de lo que tenés. Tocá BAJARLA o entrá a:\n" + str(_read_json("res://boot/update_config.json").get("apk_url", "")))
		_skip.visible = true
		_bajarla.visible = true
		return
	_queue.clear()
	_total_bytes = 0
	_done_bytes = 0
	var bad := str(_read_json(BAD_CODE).get("version", ""))
	for p in _manifest.get("packs", []):
		if str(p.name) == CODE_PACK and str(p.version) == bad:
			continue                      # esa versión del código ya falló en este teléfono: no se vuelve a bajar
		var inst: Dictionary = _installed.get(str(p.name), {})
		var have := FileAccess.file_exists("%s/%s.pck" % [CONTENT_DIR, p.name]) and str(inst.get("version", "")) == str(p.version)
		if not have and bool(p.get("required", true)):
			_queue.append(p)
			_total_bytes += int(p.get("size", 0))
	_next()

func _finish_offline() -> void:
	# sin conexión: se usa lo ya descargado; si falta algo imprescindible se avisa
	for name_ in ["personajes", "texturas_armas"]:
		if not FileAccess.file_exists("%s/%s.pck" % [CONTENT_DIR, name_]):
			_say("Falta descargar el contenido del juego", "Conectate a internet (mejor con Wi-Fi) y tocá Reintentar.")
			_retry.text = "REINTENTAR"
			_retry.visible = true
			return
	_go()

# ---------------------------------------------------------------- descarga

## Los paquetes se bajan por PARTES de 16 MB (pedido con Range): cada parte se guarda aparte, se reintenta sola si se
## corta o se traba, y al volver a abrir el juego se sigue desde la última parte completa. Sin límite de tiempo total.
const SEG := 16 * 1048576
const MAX_TRIES := 6
var _seg := 0
var _tries := 0
var _stall_t := 0.0
var _last_bytes := -1

func _seg_path(k: int) -> String:
	return "%s/%s.seg%03d" % [CONTENT_DIR, _cur.name, k]

func _segs() -> int:
	return maxi(1, ceili(float(_cur.get("size", SEG)) / SEG))

func _next() -> void:
	if _queue.is_empty():
		_go()
		return
	_cur = _queue.pop_front()
	_seg = 0
	_tries = 0
	# partes ya bajadas en una vez anterior (del mismo archivo): se saltean
	while _seg < _segs() and FileAccess.file_exists(_seg_path(_seg)) and _seg_ok(_seg):
		_seg += 1
	_say("Descargando %s" % str(_cur.get("desc", _cur.name)), "%.0f MB · una sola vez; después sólo se baja lo que cambie" % (float(_cur.get("size", 0)) / 1048576.0))
	_bar.visible = true
	_bar.max_value = 1.0
	_request_seg()

func _seg_len(k: int) -> int:
	return mini(SEG, int(_cur.get("size", 0)) - k * SEG)

func _seg_ok(k: int) -> bool:
	var f := FileAccess.open(_seg_path(k), FileAccess.READ)
	if f == null:
		return false
	var ok := int(f.get_length()) == _seg_len(k)
	f.close()
	var tag := "%s/%s.ver" % [CONTENT_DIR, _cur.name]
	return ok and FileAccess.file_exists(tag) and FileAccess.get_file_as_string(tag) == str(_cur.get("sha256", ""))

func _request_seg() -> void:
	if _seg >= _segs():
		_assemble()
		return
	var tag := FileAccess.open("%s/%s.ver" % [CONTENT_DIR, _cur.name], FileAccess.WRITE)
	tag.store_string(str(_cur.get("sha256", "")))
	tag.close()
	var a := _seg * SEG
	var b := a + _seg_len(_seg) - 1
	_http.cancel_request()
	_http.timeout = 0.0                         # sin límite: lo controla el vigilante de traba (_process)
	_http.download_file = _seg_path(_seg)
	_stall_t = 0.0
	_last_bytes = -1
	_http.request_completed.connect(_on_seg, CONNECT_ONE_SHOT)
	if _http.request(str(_cur.url), ["Range: bytes=%d-%d" % [a, b]]) != OK:
		_http.request_completed.disconnect(_on_seg)
		_retry_seg("no se pudo iniciar")

func _process(d: float) -> void:
	if _bar.visible and _cur.size() > 0:
		var got := _http.get_downloaded_bytes()
		var total := float(maxi(_total_bytes, 1))
		var now := _done_bytes + _seg * SEG + got
		_bar.value = clampf(now / total, 0.0, 1.0)
		_sub.text = "%.1f / %.1f MB%s" % [now / 1048576.0, total / 1048576.0, ("  · reintento %d" % _tries) if _tries > 0 else ""]
		# vigilante: si no llega nada en 30 s, se corta y se reintenta esa parte
		if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
			if got == _last_bytes:
				_stall_t += d
				if _stall_t > 30.0:
					_http.cancel_request()
					if _http.request_completed.is_connected(_on_seg):
						_http.request_completed.disconnect(_on_seg)
					_retry_seg("sin datos 30 s")
			else:
				_stall_t = 0.0
				_last_bytes = got

func _on_seg(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or not (code == 206 or code == 200):
		_retry_seg("error %d/%d" % [result, code])
		return
	if code == 200:
		# el servidor ignoró el Range y mandó el archivo entero: listo de una vez
		var final_part := "%s/%s.pck.part" % [CONTENT_DIR, _cur.name]
		DirAccess.rename_absolute(_seg_path(_seg), final_part)
		_verify_and_install(final_part)
		return
	_tries = 0
	_seg += 1
	_request_seg()

func _retry_seg(why: String) -> void:
	_tries += 1
	if _tries > MAX_TRIES:
		_fail("La descarga se cortó (%s)" % why)
		return
	await get_tree().create_timer(minf(2.0 * _tries, 10.0)).timeout
	_request_seg()

## Une las partes en el .pck, lo verifica y lo instala.
func _assemble() -> void:
	_say("Uniendo y verificando…")
	await get_tree().process_frame
	var part := "%s/%s.pck.part" % [CONTENT_DIR, _cur.name]
	var out := FileAccess.open(part, FileAccess.WRITE)
	for k in _segs():
		var f := FileAccess.open(_seg_path(k), FileAccess.READ)
		if f == null:
			out.close()
			_fail("Falta una parte de la descarga")
			return
		while f.get_position() < f.get_length():
			out.store_buffer(f.get_buffer(4 * 1048576))
		f.close()
	out.close()
	_verify_and_install(part)

func _verify_and_install(part: String) -> void:
	for k in _segs():
		DirAccess.remove_absolute(_seg_path(k))
	var ficha := _cur
	var mal := [""]
	var id := WorkerThreadPool.add_task(func(): mal[0] = PCKZ.abrir(part, ficha, func(v: float): _say("Instalando… %d %%" % int(v * 100.0))))
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	if mal[0] != "":
		DirAccess.remove_absolute(part)
		_fail(mal[0])
		return
	var final := "%s/%s.pck" % [CONTENT_DIR, _cur.name]
	if FileAccess.file_exists(final):
		DirAccess.remove_absolute(final)
	DirAccess.rename_absolute(part, final)
	_installed[str(_cur.name)] = {"version": str(_cur.version), "sha256": str(_cur.get("sha256", ""))}
	var f := FileAccess.open(INSTALLED, FileAccess.WRITE)
	f.store_string(JSON.stringify(_installed))
	f.close()
	_done_bytes += int(_cur.get("size", 0))
	_next()

func _fail(msg: String) -> void:
	_bar.visible = false
	_say(msg, "Revisá la conexión y tocá Reintentar: sigue desde la última parte completa.")
	_retry.text = "REINTENTAR"
	_retry.visible = true

# ---------------------------------------------------------------- montar y arrancar

func _go() -> void:
	# Modo seguro: si el arranque anterior con paquete de código nunca llegó a «todo bien» (cierre, cuelgue), ese código se descarta.
	if FileAccess.file_exists(PENDING):
		_discard_code("el arranque anterior no terminó")
	var dir := DirAccess.open(CONTENT_DIR)
	var code_path := ""
	if dir:
		for f in dir.get_files():
			if not f.ends_with(".pck"):
				continue
			if f == CODE_PACK + ".pck":
				code_path = "%s/%s" % [CONTENT_DIR, f]       # el código se monta ÚLTIMO y pisa los scripts de la APK
			else:
				ProjectSettings.load_resource_pack("%s/%s" % [CONTENT_DIR, f], false)   # false: no pisa el índice propio de la APK
	if code_path != "":
		var fl := FileAccess.open(PENDING, FileAccess.WRITE)
		fl.store_string("1")
		fl.close()
		ProjectSettings.load_resource_pack(code_path, true)
		get_tree().root.add_child(_Guard.new())
	_say("Listo")
	get_tree().change_scene_to_file.call_deferred(NEXT_SCENE)

## Descarta el paquete de código instalado y recuerda su versión para no volver a bajarlo.
func _discard_code(why: String) -> void:
	var ver := str(_read_json(INSTALLED).get(CODE_PACK, {}).get("version", ""))
	push_warning("Modo seguro: se descarta el código descargado (%s)" % why)
	DirAccess.remove_absolute("%s/%s.pck" % [CONTENT_DIR, CODE_PACK])
	DirAccess.remove_absolute(PENDING)
	var inst := _read_json(INSTALLED)
	inst.erase(CODE_PACK)
	var f := FileAccess.open(INSTALLED, FileAccess.WRITE)
	f.store_string(JSON.stringify(inst))
	f.close()
	var b := FileAccess.open(BAD_CODE, FileAccess.WRITE)
	b.store_string(JSON.stringify({"version": ver, "motivo": why}))
	b.close()

## Vigilante del arranque con código nuevo (sobrevive al lanzador). A los 4 s la escena del menú debe estar viva; a los 15 s sin
## novedades se da por bueno y se borra la marca. Si no, la marca queda y el próximo arranque entra en modo seguro.
class _Guard extends Node:
	var t := 0.0
	func _menu_ok() -> bool:
		var cs := get_tree().current_scene
		if cs == null or cs.scene_file_path != "res://scenes/main.tscn":
			return false
		var sc: Script = cs.get_script()
		return sc != null and sc.can_instantiate()          # el script del menú compiló bien
	func _process(d: float) -> void:
		t += d
		if t > 4.0 and not _menu_ok():
			var b := FileAccess.open("user://content/codigo_malo.json", FileAccess.WRITE)
			b.store_string(JSON.stringify({"version": str(JSON.parse_string(FileAccess.get_file_as_string("user://content/instalado.json")).get("codigo", {}).get("version", "")), "motivo": "no abrió el menú"}))
			b.close()
			DirAccess.remove_absolute("user://content/codigo.pck")
			DirAccess.remove_absolute("user://content/arranque_pendiente")
			get_tree().quit(1)                  # al volver a abrir, arranca con el código de la APK
		elif t > 15.0:
			DirAccess.remove_absolute("user://content/arranque_pendiente")
			queue_free()
