class_name OnlineClient
extends Node
## Cuenta en línea (autoload «Online»): inicio de sesión con CORREO Y CONTRASEÑA (Supabase Auth), perfil con ID de jugador, logros, partida
## guardada en la nube, jugadores en línea, salas de partida y ranking. Todo es opcional: sin cuenta o sin red el juego funciona igual.
## La configuración está en data/online.json (URL y clave PÚBLICA «anon»; la seguridad está en las políticas RLS: supabase/schema*.sql).

signal signed_in
signal signed_out
signal save_synced(direction: String)

const SESSION_PATH := "user://online_session.json"
const CONFIG_PATH := "res://data/online.json"
const PUSH_QUIET := 15.0            ## segundos sin guardar antes de subir la partida a la nube
const PING_EVERY := 60.0
const RETRY_AFTER := 60.0           ## segundos hasta reintentar algo que falló por falta de red
const OUTBOX_PATH := "user://online_pendiente.json"

var cfg := {}
var api: SupabaseApi
var socket: PhoenixSocket
var user_id := ""
var email := ""
var player_name := ""
var player_no := 0
var access_token := ""
var refresh_token := ""
var expires_at := 0
var signed := false
var online_count := 0
var _busy := false
var _push_t := -1.0
var _ping_t := 0.0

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
	Profile.saved.connect(func(): if signed: _push_t = PUSH_QUIET)       # sube la partida cuando pasa un rato sin cambios

func _process(delta: float) -> void:
	if not signed or _busy:
		return
	if Time.get_unix_time_from_system() > expires_at - 300:                # renueva la sesión antes de que venza
		_busy = true
		var ok: bool = await _refresh()
		_busy = false
		if not ok:
			sign_out(false)
		return
	_ping_t -= delta
	if _ping_t <= 0.0:
		_ping_t = PING_EVERY
		if bool(server_cfg.get("show_count", false)) or bool(server_cfg.get("realtime", false)):
			api.call_fn("ping_online")           # (sólo hace falta si se muestra el número de jugadores o hay humanos en tiempo real)
	if _push_t > 0.0:
		_push_t -= delta
		if _push_t <= 0.0:
			_push_t = -1.0
			await push_save()
			flush_outbox()

# ---------------------------------------------------------------- cuenta
static func friendly_error(res: Dictionary) -> String:
	var d = res.get("data")
	var msg := ""
	if d is Dictionary:
		msg = str(d.get("msg", d.get("message", d.get("error_description", d.get("error", "")))))
	if int(res.get("code", 0)) == 0:
		return "Sin conexión con el servidor."
	var m := msg.to_lower()
	if "already" in m and "registered" in m:
		return "Ese correo ya tiene una cuenta."
	if "invalid login" in m or "invalid_credentials" in m:
		return "Correo o contraseña incorrectos."
	if "password" in m and ("least" in m or "short" in m or "weak" in m):
		return "La contraseña es muy corta (mínimo 8 caracteres)."
	if "valid email" in m or "invalid email" in m or "email address" in m:
		return "Ese correo no es válido."
	if "nombre en uso" in m or "unique" in m or "duplicate" in m:
		return "Ese nombre ya está en uso."
	if "nombre no permitido" in m:
		return "Ese nombre no está permitido: elegí otro."
	if "nombre inválido" in m:
		return "Nombre inválido (3 a 20 letras, números, espacios, _ . -)."
	if "email rate limit" in m or "over_email_send_rate_limit" in m:
		return "Se mandaron muchos correos: probá de nuevo en una hora."
	if "rate" in m or "too many" in m:
		return "Demasiados intentos: esperá unos minutos."
	return msg if msg != "" else "No se pudo completar (código %d)." % int(res.get("code", 0))

## Crea una cuenta con correo y contraseña y su perfil (con el nombre elegido; recibe un ID de jugador). Devuelve "" si salió bien o el error.
func sign_up(mail: String, password: String, username: String) -> String:
	if not available():
		return "El modo en línea no está configurado."
	var r: Dictionary = await api.request(HTTPClient.METHOD_POST, "/auth/v1/signup", {"email": mail.strip_edges(), "password": password}, false)
	if not r.ok:
		return friendly_error(r)
	if not (r.data is Dictionary) or not (r.data as Dictionary).has("access_token"):
		return "Falta confirmar el correo (revisá tu bandeja)."
	_take_session(r.data)
	var p: Dictionary = await api.call_fn("ensure_profile", {"p_name": username})
	if not p.ok:
		await api.call_fn("delete_my_account")                  # no dejar un usuario sin perfil (p. ej. nombre no permitido): se empieza de cero
		api.token = ""
		access_token = ""
		return friendly_error(p)
	await _finish_sign_in()
	return ""

## Recuperar la contraseña, paso 1: Supabase manda un correo con el código (o un enlace, según la plantilla). Devuelve "" o el error.
func request_recovery(mail: String) -> String:
	if not available():
		return "El modo en línea no está configurado."
	var r: Dictionary = await api.request(HTTPClient.METHOD_POST, "/auth/v1/recover", {"email": mail.strip_edges()}, false)
	return "" if r.ok else friendly_error(r)

## Paso 2: con el código del correo se fija la contraseña nueva y se inicia sesión. Devuelve "" o el error.
func reset_password(mail: String, code: String, new_password: String) -> String:
	if not available():
		return "El modo en línea no está configurado."
	if new_password.length() < 8:
		return "La contraseña es muy corta (mínimo 8 caracteres)."
	var v: Dictionary = await api.request(HTTPClient.METHOD_POST, "/auth/v1/verify", {"type": "recovery", "email": mail.strip_edges(), "token": code.strip_edges()}, false)
	if not v.ok or not (v.data is Dictionary) or not (v.data as Dictionary).has("access_token"):
		return "El código no es válido o venció."
	api.token = str(v.data.access_token)
	var u: Dictionary = await api.request(HTTPClient.METHOD_PUT, "/auth/v1/user", {"password": new_password})
	api.token = ""
	if not u.ok:
		return friendly_error(u)
	return await sign_in(mail, new_password)

## Borra la cuenta y todo lo que tiene en el servidor (perfil, ranking, partidas, logros, progreso en la nube). Sin vuelta atrás.
## El progreso guardado en este teléfono se queda (se puede seguir jugando sin conexión). Devuelve "" o el error.
func delete_account() -> String:
	if not signed:
		return "No hay una sesión iniciada."
	var r: Dictionary = await api.call_fn("delete_my_account")
	if not r.ok:
		return friendly_error(r)
	sign_out(true)
	if FileAccess.file_exists(OUTBOX_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OUTBOX_PATH))
	Profile.cloud_rev = 0
	Profile.save()
	player_name = ""
	player_no = 0
	return ""

func sign_in(mail: String, password: String) -> String:
	if not available():
		return "El modo en línea no está configurado."
	var r: Dictionary = await api.request(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=password", {"email": mail.strip_edges(), "password": password}, false)
	if not r.ok:
		return friendly_error(r)
	_take_session(r.data)
	var ok: bool = await _finish_sign_in()
	return "" if ok else "Tu cuenta no tiene perfil todavía: creala con «Crear cuenta»."

## Retoma la sesión guardada (al abrir el juego o el menú). true si quedó iniciada.
func restore() -> bool:
	if signed:
		return true
	if not available() or _busy or not FileAccess.file_exists(SESSION_PATH):
		return false
	var s = JSON.parse_string(FileAccess.get_file_as_string(SESSION_PATH))
	if not (s is Dictionary):
		return false
	_busy = true
	refresh_token = str(s.get("refresh", ""))
	var ok: bool = await _refresh()
	if ok:
		ok = await _finish_sign_in()
	_busy = false
	return ok

func sign_out(forget := true) -> void:
	signed = false
	access_token = ""
	if forget:
		refresh_token = ""
		if FileAccess.file_exists(SESSION_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_PATH))
	api.token = ""
	socket.close_socket()
	signed_out.emit()

func _finish_sign_in() -> bool:
	var r: Dictionary = await api.request(HTTPClient.METHOD_GET, "/rest/v1/profiles?select=name,player_no", null)
	if not r.ok or not (r.data is Array) or (r.data as Array).is_empty():
		return false
	player_name = str(r.data[0].name)
	player_no = int(r.data[0].player_no)
	signed = true
	_ping_t = 0.0
	signed_in.emit()
	await sync_save()
	await refresh_config()
	flush_outbox()
	refresh_count()
	return true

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
	if u is Dictionary:
		if (u as Dictionary).has("id"):
			user_id = str(u.id)
		email = str(u.get("email", email))
	api.token = access_token
	socket.set_token(access_token)
	var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"refresh": refresh_token, "uid": user_id}))

# ---------------------------------------------------------------- progreso en la nube
## Al iniciar sesión: gana la partida más nueva (la nube si otro dispositivo se adelantó; si no, se sube la de acá).
func sync_save() -> void:
	var r: Dictionary = await api.call_fn("get_save")
	if not r.ok or not (r.data is Array) or (r.data as Array).is_empty():
		return
	var row: Dictionary = (r.data as Array)[0]
	var rev := int(row.get("rev", 0))
	if rev > Profile.cloud_rev and row.get("save") is Dictionary and not (row.save as Dictionary).is_empty():
		Profile.from_dict(row.save)
		Profile.cloud_rev = rev
		Profile.save()
		save_synced.emit("bajada")
	elif Profile.cloud_rev >= rev:
		await push_save()

func push_save() -> bool:
	if not signed:
		return false
	var rev := Profile.cloud_rev + 1
	var r: Dictionary = await api.call_fn("put_save", {"p_rev": rev, "p_save": Profile.to_dict()})
	if r.ok:
		Profile.cloud_rev = rev
		var d := Profile.to_dict()                                         # (guarda la nueva revisión sin volver a programar otra subida)
		d["cloud_rev"] = rev
		Profile.write_file(d)
		save_synced.emit("subida")
		return true
	if int(r.get("code", 0)) == 0 or int(r.get("code", 0)) >= 500:         # sin red: se reintenta solo en un minuto
		_push_t = RETRY_AFTER
	return false

# ---------------------------------------------------------------- en línea, logros, ranking
func refresh_count() -> int:
	if not signed:
		return online_count
	var r: Dictionary = await api.call_fn("online_stats")
	if r.ok and (r.data is float or r.data is int):
		online_count = int(r.data)
	return online_count

func unlock_achievements(keys: Array) -> Array:
	if not signed or keys.is_empty():
		return []
	var r: Dictionary = await api.call_fn("unlock_achievements", {"p_keys": keys})
	return r.data if r.ok and r.data is Array else []

func my_achievements() -> Array:
	if not signed:
		return []
	var r: Dictionary = await api.request(HTTPClient.METHOD_GET, "/rest/v1/achievements?select=key,unlocked_at&order=unlocked_at.desc", null)
	return r.data if r.ok and r.data is Array else []

func submit_match(map_id: String, result: String, kills: int, loot: int, secs: int, uid := "") -> Dictionary:
	if not signed:
		return {}
	var args := {"p_map": map_id, "p_result": result, "p_kills": kills, "p_loot": loot, "p_secs": secs, "p_season": int(cfg.get("season", 1))}
	if uid != "":
		args["p_uid"] = uid
	var r: Dictionary = await api.call_fn("submit_result", args)
	return r.data if r.ok and r.data is Dictionary else {}

## Parte de fin de partida con cola de reintentos: se anota en disco ANTES de enviarlo, el servidor lo cuenta una sola vez (uid) y,
## si no hay red, queda pendiente y sale solo cuando vuelve (también si se cierra el juego). Devuelve los logros nuevos.
func submit_report(rep: Dictionary) -> Array:
	var q := _outbox()
	if str(rep.get("uid", "")) == "":
		rep["uid"] = "%d-%d" % [Time.get_unix_time_from_system(), randi() % 100000]
	for e in q:
		if str(e.get("uid", "")) == str(rep.uid):
			return []                                                       # el mismo parte no se anota dos veces
	q.append(rep)
	_save_outbox(q)
	return await flush_outbox()

var _flushing := false

func flush_outbox() -> Array:
	var fresh := []
	if not signed or _flushing:
		return fresh
	_flushing = true
	var q := _outbox()
	var keep := []
	for e in q:
		var r: Dictionary = await api.call_fn("submit_result", {"p_map": str(e.get("map", "?")), "p_result": str(e.result), "p_kills": int(e.kills),
			"p_loot": int(e.loot), "p_secs": int(e.secs), "p_season": int(cfg.get("season", 1)), "p_uid": str(e.uid)})
		var code := int(r.get("code", 0))
		if r.ok or (code >= 400 and code < 500 and not ("demasiado" in str(r.get("data", "")))):
			var ks: Array = e.get("keys", [])
			if not ks.is_empty():
				var u: Dictionary = await api.call_fn("unlock_achievements", {"p_keys": ks})
				if u.ok and u.data is Array:
					fresh.append_array(u.data)
			continue                                                        # enviado (o rechazado para siempre): sale de la cola
		keep.append(e)
		if code == 0 or code >= 500:
			_push_t = maxf(_push_t, RETRY_AFTER)
			keep.append_array(q.slice(q.find(e) + 1))                       # sin red: se corta y quedan todos los siguientes
			break
		await get_tree().create_timer(21.0).timeout                         # «demasiado seguido»: el servidor pide esperar entre partes
	_save_outbox(keep)
	_flushing = false
	return fresh

func _outbox() -> Array:
	if not FileAccess.file_exists(OUTBOX_PATH):
		return []
	var d = JSON.parse_string(FileAccess.get_file_as_string(OUTBOX_PATH))
	return d if d is Array else []

func _save_outbox(q: Array) -> void:
	var tmp := OUTBOX_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(q))
		f.close()
		DirAccess.rename_absolute(tmp, OUTBOX_PATH)

## Una partida que se cortó cuenta como abandono en el ranking (una sola vez: el uid es el id de la partida abierta).
func report_interrupted(r: Dictionary) -> void:
	if str(r.get("id", "")) == "":
		return
	submit_report({"uid": str(r.id), "map": str(r.get("map", "?")), "result": "abandono", "kills": 0, "loot": 0, "secs": 15, "keys": []})

## Configuración que decide el dueño en el servidor (tiempo real con humanos, número en línea, relleno).
var server_cfg := {"realtime": false, "show_count": false, "bots": true}

func refresh_config() -> void:
	var r: Dictionary = await api.call_fn("client_config")
	if r.ok and r.data is Dictionary:
		for k in r.data:
			server_cfg[k] = r.data[k]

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

func rename_player(new_name: String) -> String:
	if not signed:
		return "Iniciá sesión primero."
	var r: Dictionary = await api.call_fn("set_name", {"p_name": new_name})
	if r.ok and r.data is Dictionary:
		player_name = str(r.data.get("name", player_name))
		return ""
	return friendly_error(r)

# ---------------------------------------------------------------- salas de partida
## Buscar partida: devuelve {room_id, mode, map, seed, capacity, humans} o {} si falla.
func find_match(mode: String, map_id := "") -> Dictionary:
	if not signed:
		return {}
	var args := {"p_mode": mode}
	if map_id != "":
		args["p_map"] = map_id
	var r: Dictionary = await api.call_fn("find_match", args)
	if r.ok and r.data is Array and not (r.data as Array).is_empty():
		return (r.data as Array)[0]
	return {}

func room_ping(room_id: int) -> int:
	var r: Dictionary = await api.call_fn("room_ping", {"p_room": room_id})
	return int(r.data) if r.ok and (r.data is float or r.data is int) else -1

func leave_room(room_id: int) -> void:
	if signed:
		await api.call_fn("leave_room", {"p_room": room_id})

func bots_enabled() -> bool:
	var r: Dictionary = await api.call_fn("bots_enabled")
	return bool(r.data) if r.ok else true
