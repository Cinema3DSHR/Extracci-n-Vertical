class_name OnlineClient
extends Node
## Sesión en línea (autoload «Online»): usuario anónimo de Supabase Auth, perfil, ranking y el socket de tiempo real. Todo es opcional:
## sin red o con el modo en línea apagado el juego sigue igual (los métodos devuelven resultados vacíos).
## La configuración está en data/online.json (URL y clave PÚBLICA «anon»; la seguridad está en las políticas RLS: supabase/schema.sql).

signal signed_in
signal sign_in_failed(reason: String)

const SESSION_PATH := "user://online_session.json"
const CONFIG_PATH := "res://data/online.json"

var cfg := {}
var api: SupabaseApi
var socket: PhoenixSocket
var user_id := ""
var player_name := ""
var access_token := ""
var refresh_token := ""
var expires_at := 0
var signed := false
var _signing := false

static func load_config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	return d if d is Dictionary else {}

func available() -> bool:
	return str(cfg.get("url", "")) != "" and str(cfg.get("anon_key", "")) != ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cfg = load_config()
	api = SupabaseApi.new()
	api.base_url = str(cfg.get("url", ""))
	api.anon_key = str(cfg.get("anon_key", ""))
	add_child(api)
	socket = PhoenixSocket.new()
	socket.base_url = api.base_url
	socket.apikey = api.anon_key
	add_child(socket)

func _process(_d: float) -> void:
	# renueva la sesión unos minutos antes de que venza (y avisa al socket)
	if signed and not _signing and Time.get_unix_time_from_system() > expires_at - 300:
		_signing = true
		var ok: bool = await _refresh()
		_signing = false
		if not ok:
			signed = false

## Inicia sesión (retoma la anterior o crea un usuario anónimo) y se asegura el perfil. true si quedó listo.
func start(wanted_name := "") -> bool:
	if signed:
		return true
	if not available() or _signing:
		return false
	_signing = true
	var ok := false
	if FileAccess.file_exists(SESSION_PATH):
		var s = JSON.parse_string(FileAccess.get_file_as_string(SESSION_PATH))
		if s is Dictionary:
			refresh_token = str(s.get("refresh", ""))
			user_id = str(s.get("uid", ""))
			ok = await _refresh()
	if not ok:
		var r: Dictionary = await api.sign_in_anonymous()
		if r.ok and r.data is Dictionary:
			_take_session(r.data)
			ok = true
	if ok:
		var p: Dictionary = await api.call_fn("ensure_profile", {"p_name": wanted_name if wanted_name != "" else "Operador"})
		if p.ok and p.data is Dictionary:
			player_name = str(p.data.get("name", ""))
			signed = true
			signed_in.emit()
		else:
			ok = false
	_signing = false
	if not ok:
		sign_in_failed.emit("sin conexión o sesión rechazada")
	return ok

func _refresh() -> bool:
	if refresh_token == "":
		return false
	var r: Dictionary = await api.refresh(refresh_token)
	if r.ok and r.data is Dictionary and (r.data as Dictionary).has("access_token"):
		_take_session(r.data)
		return true
	return false

func _take_session(d: Dictionary) -> void:
	access_token = str(d.get("access_token", ""))
	refresh_token = str(d.get("refresh_token", refresh_token))
	expires_at = int(d.get("expires_at", int(Time.get_unix_time_from_system()) + int(d.get("expires_in", 3600))))
	var u = d.get("user", {})
	if u is Dictionary and (u as Dictionary).has("id"):
		user_id = str(u.id)
	api.token = access_token
	socket.set_token(access_token)
	var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"refresh": refresh_token, "uid": user_id}))

## Manda el resultado de una partida (el servidor limita valores y frecuencia). Devuelve la fila de ranking o {}.
func submit_match(map_id: String, result: String, kills: int, loot: int, secs: int) -> Dictionary:
	if not signed:
		return {}
	var r: Dictionary = await api.call_fn("submit_result", {"p_map": map_id, "p_result": result, "p_kills": kills, "p_loot": loot, "p_secs": secs, "p_season": int(cfg.get("season", 1))})
	return r.data if r.ok and r.data is Dictionary else {}

func top_players(n := 50) -> Array:
	if not signed:
		return []
	var r: Dictionary = await api.call_fn("top_players", {"p_limit": n, "p_season": int(cfg.get("season", 1))})
	return r.data if r.ok and r.data is Array else []

func my_rank() -> Dictionary:
	if not signed:
		return {}
	var r: Dictionary = await api.call_fn("my_rank", {"p_season": int(cfg.get("season", 1))})
	if r.ok and r.data is Array and not (r.data as Array).is_empty():
		return (r.data as Array)[0]
	return {}

func rename_player(new_name: String) -> bool:
	if not signed:
		return false
	var r: Dictionary = await api.call_fn("set_name", {"p_name": new_name})
	if r.ok and r.data is Dictionary:
		player_name = str(r.data.get("name", player_name))
		return true
	return false
