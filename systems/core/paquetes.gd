extends Node
## MAPAS QUE SE BAJAN APARTE, desde el menú. El lanzador (boot/boot.gd, dentro de la APK) sólo baja lo imprescindible («required»); los demás
## mapas vienen en el manifiesto con required = false y se bajan de a uno cuando el dueño los elige. Mismo sistema que el lanzador: partes de
## 16 MB con Range (se retoma donde quedó), SHA-256 al final, y queda en user://content/<nombre>.pck, que el lanzador monta solo la próxima vez.
## MERIDIANO viaja comprimido (.pckz, tools/comprimir_pck.py): se verifica, se abre de a tramos en otro hilo y queda como .pck común. Es el único mapa: en cuanto
## hay lista y falta o quedó viejo, se empieza a bajar solo. Las arenas (mer_*) vienen con él: todo lo que se pregunta por una se contesta por MERIDIANO.
## Sin class_name (paquete de código).

signal cambio(id: String)                      ## cambió el estado o el avance de ese mapa
signal listo(id: String)

const DIR := "user://content"
const INSTALADO := DIR + "/instalado.json"
const COPIA := DIR + "/manifiesto.json"        ## última lista vista (para saber tamaños y versiones sin conexión)
const PARTE := 16 * 1048576
const REINTENTOS := 6

var packs := {}                                ## id de mapa → entrada del manifiesto
var cola: Array = []                           ## ids esperando
var actual := ""                               ## id que se está bajando
var error := {}                                ## id → texto del último problema
var con_lista := false
var instalando := -1.0                         ## 0…1 mientras se verifica y se abre lo que ya se bajó; −1 = nada
var ocupado := Callable()                      ## hay una partida en marcha: lo nuevo no se monta hasta volver al menú (scenes/main.gd)
var _http: HTTPRequest
var _p := {}
var _k := 0
var _int := 0
var _quieto := 0.0
var _antes := -1
var _montados := {}

static func nombre_pack(id: String) -> String:
	return "mapa_" + id

## El paquete que trae ese mapa.
static func de(id: String) -> String:
	return "nightfall" if id.begins_with("mer_") else id

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.use_threads = true
	add_child(_http)
	_tomar(_json(COPIA))
	pedir_lista()

static func _json(r: String) -> Dictionary:
	if not FileAccess.file_exists(r):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(r))
	return d if d is Dictionary else {}

func _tomar(m: Dictionary) -> void:
	for p in m.get("packs", []):
		if str(p.name).begins_with("mapa_") and not str(p.name) == "mapa_torre_alfa":
			packs[str(p.name).substr(5)] = p
	con_lista = con_lista or not packs.is_empty()

func pedir_lista() -> void:
	var url := str(_json("res://boot/update_config.json").get("manifest_url", ""))
	if OS.get_environment("EV_MANIFEST_URL") != "":
		url = OS.get_environment("EV_MANIFEST_URL")
	if url == "":
		return
	var h := HTTPRequest.new()
	h.timeout = 20.0
	add_child(h)
	h.request_completed.connect(func(r: int, c: int, _h: PackedStringArray, b: PackedByteArray):
		h.queue_free()
		if r != HTTPRequest.RESULT_SUCCESS or c != 200:
			return
		var d = JSON.parse_string(b.get_string_from_utf8())
		if d is Dictionary:
			DirAccess.make_dir_recursive_absolute(DIR)
			var f := FileAccess.open(COPIA, FileAccess.WRITE)
			if f:
				f.store_string(JSON.stringify(d))
			_tomar(d)
			_retirar(d)
			for id in packs:
				cambio.emit(id)
			if estado("nightfall") in ["falta", "nuevo"]:
				bajar("nightfall"))
	if h.request(url) != OK:
		h.queue_free()

# ------------------------------------------------------------------------------------------------ estado

## "listo" · "nuevo" (está, pero hay una versión más nueva) · "falta" · "bajando" · "espera" · "error"
func estado(id: String) -> String:
	if de(id) != id:
		var e := estado(de(id))
		return "falta" if e == "listo" and not esta(id) else e
	if id == actual:
		return "bajando"
	if id in cola:
		return "espera"
	if esta(id):
		return "nuevo" if vieja(id) else "listo"
	return "error" if error.has(id) else "falta"

static func esta(id: String) -> bool:
	if id.begins_with("mer_"):                    # una arena de MERIDIANO: viene con él (systems/torre/arena_map.gd)
		return FileAccess.file_exists("res://assets/mapas/nightfall/%s/juego.json" % id)
	if id == "nightfall":                         # el edificio de antes de MERIDIANO (hasta la 0.99.9) no sirve: le faltan casi todos los módulos
		return FileAccess.file_exists("res://assets/mapas/nightfall/h/indice.json") and FileAccess.file_exists("res://assets/mapas/nightfall/mer_galeria/juego.json")
	return id == "laboratorio" or FileAccess.file_exists("res://assets/mapas/%s/h/indice.json" % id)

func vieja(id: String) -> bool:
	id = de(id)
	if not packs.has(id) or not FileAccess.file_exists("%s/%s.pck" % [DIR, nombre_pack(id)]):
		return false                           # viene en el proyecto (pruebas) o no hay lista: nada que comparar
	return str(_json(INSTALADO).get(nombre_pack(id), {}).get("version", "")) != str(packs[id].version)

func mb(id: String) -> float:
	id = de(id)
	return float(packs[id].get("size", 0)) / 1048576.0 if packs.has(id) else 0.0

func avance() -> float:
	if actual == "":
		return 0.0
	if instalando >= 0.0:
		return instalando
	return clampf((_k * float(PARTE) + maxf(_http.get_downloaded_bytes(), 0)) / maxf(float(_p.get("size", 1)), 1.0), 0.0, 1.0)

# ------------------------------------------------------------------------------------------------ descarga

func bajar(id: String) -> void:
	id = de(id)
	if id == actual or id in cola:
		return
	if not packs.has(id):
		error[id] = "Sin conexión: no se pudo leer la lista de mapas"
		pedir_lista()
		cambio.emit(id)
		return
	error.erase(id)
	cola.append(id)
	cambio.emit(id)
	if actual == "":
		_siguiente()

func cancelar(id: String) -> void:
	id = de(id)
	if id == actual and instalando >= 0.0:         # ya está todo bajado: falta un momento
		return
	cola.erase(id)
	if id == actual:
		_http.cancel_request()
		_soltar()
		actual = ""
		_siguiente()
	cambio.emit(id)

func _siguiente() -> void:
	if cola.is_empty():
		return
	actual = cola.pop_front()
	_p = packs[actual]
	_k = 0
	_int = 0
	DirAccess.make_dir_recursive_absolute(DIR)
	while _k < _partes() and _parte_ok(_k):
		_k += 1                                  # lo que ya se había bajado antes no se baja de nuevo
	_pedir()

func _partes() -> int:
	return maxi(1, ceili(float(_p.get("size", PARTE)) / PARTE))

func _largo(k: int) -> int:
	return mini(PARTE, int(_p.get("size", 0)) - k * PARTE)

func _ruta(k: int) -> String:
	return "%s/%s.seg%03d" % [DIR, _p.name, k]

func _parte_ok(k: int) -> bool:
	var tag := "%s/%s.ver" % [DIR, _p.name]
	if not FileAccess.file_exists(_ruta(k)) or not FileAccess.file_exists(tag) or FileAccess.get_file_as_string(tag) != str(_p.get("sha256", "")):
		return false
	var f := FileAccess.open(_ruta(k), FileAccess.READ)
	return f != null and int(f.get_length()) == _largo(k)

func _soltar() -> void:
	if _http.request_completed.is_connected(_vino):
		_http.request_completed.disconnect(_vino)

func _pedir() -> void:
	if _k >= _partes():
		_unir()
		return
	var tag := FileAccess.open("%s/%s.ver" % [DIR, _p.name], FileAccess.WRITE)
	tag.store_string(str(_p.get("sha256", "")))
	tag.close()
	var a := _k * PARTE
	_soltar()
	_http.cancel_request()
	_http.download_file = _ruta(_k)
	_quieto = 0.0
	_antes = -1
	_http.request_completed.connect(_vino, CONNECT_ONE_SHOT)
	if _http.request(str(_p.url), ["Range: bytes=%d-%d" % [a, a + _largo(_k) - 1]]) != OK:
		_soltar()
		_otra("no se pudo iniciar")
	cambio.emit(actual)

func _process(dt: float) -> void:
	if actual == "" or instalando >= 0.0 or _http.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		return
	var n := _http.get_downloaded_bytes()
	if n == _antes:
		_quieto += dt
		if _quieto > 30.0:
			_soltar()
			_http.cancel_request()
			_otra("sin datos")
	else:
		_quieto = 0.0
		_antes = n

func _vino(r: int, c: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if r != HTTPRequest.RESULT_SUCCESS or not c in [200, 206]:
		_otra("error %d/%d" % [r, c])
		return
	if c == 200 and _partes() > 1:               # el servidor mandó el archivo entero
		var f := "%s/%s.pck.part" % [DIR, _p.name]
		DirAccess.rename_absolute(_ruta(_k), f)
		_instalar(f)
		return
	_int = 0
	_k += 1
	_pedir()

func _otra(por: String) -> void:
	_int += 1
	var id := actual
	if _int > REINTENTOS:
		_falla("La descarga se cortó (%s). Tocá para seguir desde donde quedó." % por)
		return
	await get_tree().create_timer(minf(2.0 * _int, 10.0)).timeout
	if actual == id:
		_pedir()

func _falla(t: String) -> void:
	var id := actual
	error[id] = t
	actual = ""
	cambio.emit(id)
	_siguiente()

func _unir() -> void:
	cambio.emit(actual)
	await get_tree().process_frame
	var ruta := "%s/%s.pck.part" % [DIR, _p.name]
	var o := FileAccess.open(ruta, FileAccess.WRITE)
	if o == null:
		_falla("No hay lugar en el teléfono")
		return
	for k in _partes():
		var f := FileAccess.open(_ruta(k), FileAccess.READ)
		if f == null:
			o.close()
			_falla("Falta una parte de la descarga")
			return
		while f.get_position() < f.get_length():
			o.store_buffer(f.get_buffer(4 * 1048576))
			if o.get_error() != OK:
				_falla("No hay lugar en el teléfono")
				return
		f.close()
		await get_tree().process_frame
	o.close()
	_instalar(ruta)

func _instalar(ruta: String) -> void:
	for k in _partes():
		DirAccess.remove_absolute(_ruta(k))
	instalando = 0.0
	cambio.emit(actual)
	var hilo := Thread.new()
	hilo.start(_abrir.bind(ruta, _p.duplicate(true)))
	while hilo.is_alive():
		await get_tree().process_frame
	var mal := str(hilo.wait_to_finish())
	while mal == "" and ocupado.is_valid() and bool(ocupado.call()):
		await get_tree().create_timer(1.0).timeout
	instalando = -1.0
	if mal != "":
		DirAccess.remove_absolute(ruta)
		_falla(mal)
		return
	var sha := str(_p.get("sha256", ""))
	var id := actual
	var habia := FileAccess.file_exists("res://assets/mapas/%s/h/indice.json" % id)
	var fin := "%s/%s.pck" % [DIR, _p.name]
	if FileAccess.file_exists(fin):
		DirAccess.remove_absolute(fin)
	DirAccess.rename_absolute(ruta, fin)
	var inst := _json(INSTALADO)
	inst[str(_p.name)] = {"version": str(_p.version), "sha256": sha}
	var f := FileAccess.open(INSTALADO, FileAccess.WRITE)
	f.store_string(JSON.stringify(inst))
	f.close()
	var ok := ProjectSettings.load_resource_pack(fin, habia)      # si ya había una versión montada, la nueva la reemplaza
	actual = ""
	if ok and esta(id):
		listo.emit(id)
	else:
		error[id] = "Se bajó, pero hay que cerrar y volver a abrir el juego"
	cambio.emit(id)
	_siguiente()

## En otro hilo: verifica lo bajado y, si vino comprimido, lo abre en su lugar. Devuelve el problema, o "".
func _abrir(ruta: String, p: Dictionary) -> String:
	if str(p.get("sha256", "")) != "" and FileAccess.get_sha256(ruta) != str(p.sha256):
		return "El archivo llegó mal y se descartó. Tocá para bajarlo otra vez."
	if not p.has("abierto"):
		return ""
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "EVZ1":
		return "El archivo llegó mal y se descartó. Tocá para bajarlo otra vez."
	var o := FileAccess.open(ruta + "2", FileAccess.WRITE)
	if o == null:
		return "No hay lugar en el teléfono"
	var t := PackedInt64Array()
	for i in f.get_32() * 2:
		t.append(f.get_32())
	for i in t.size() / 2:
		o.store_buffer(f.get_buffer(t[i * 2 + 1]).decompress(t[i * 2], FileAccess.COMPRESSION_ZSTD))
		if o.get_error() != OK:
			o.close()
			DirAccess.remove_absolute(ruta + "2")
			return "No hay lugar en el teléfono"
		set_deferred("instalando", float(i + 1) / (t.size() / 2))
	f.close()
	o.close()
	if FileAccess.get_sha256(ruta + "2") != str(p.abierto.sha256):
		DirAccess.remove_absolute(ruta + "2")
		return "El archivo llegó mal y se descartó. Tocá para bajarlo otra vez."
	DirAccess.remove_absolute(ruta)
	DirAccess.rename_absolute(ruta + "2", ruta)
	return ""

## Los mapas que ya no se publican dejan de ocupar lugar en el teléfono: los siete de antes de MERIDIANO (unos 80 MB). Sólo con la lista recién leída y completa.
func _retirar(m: Dictionary) -> void:
	var hay: Array = m.get("packs", []).map(func(p): return str(p.name))
	if not nombre_pack("nightfall") in hay:
		return
	var inst := _json(INSTALADO)
	var saco := false
	for f in DirAccess.get_files_at(DIR):
		var n := f.get_slice(".", 0)
		if (n.begins_with("mapa_") or n == "laboratorio_prerender") and not n in hay:
			DirAccess.remove_absolute(DIR + "/" + f)
			saco = inst.erase(n) or saco
	if saco:
		var o := FileAccess.open(INSTALADO, FileAccess.WRITE)
		if o:
			o.store_string(JSON.stringify(inst))

## Borra el mapa del teléfono (el lugar se libera al cerrar el juego).
func borrar(id: String) -> void:
	DirAccess.remove_absolute("%s/%s.pck" % [DIR, nombre_pack(id)])
	var inst := _json(INSTALADO)
	inst.erase(nombre_pack(id))
	var f := FileAccess.open(INSTALADO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(inst))
	cambio.emit(id)
