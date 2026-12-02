class_name PhoenixSocket
extends Node
## Cliente mínimo del protocolo Phoenix (v1, JSON) que usa Supabase Realtime: conectar, unirse a canales (privados, con el token del
## usuario), mandar y recibir mensajes «broadcast», latido y reconexión. Todo por un único WebSocket.

signal connected
signal disconnected
signal joined(topic: String)
signal join_failed(topic: String, reason: String)
signal broadcast_received(topic: String, event: String, payload: Dictionary)

const HEARTBEAT := 25.0
const RECONNECT_WAIT := 3.0

var base_url := ""             ## https://<proyecto>.supabase.co
var apikey := ""
var token := ""                ## JWT del usuario (Auth)
var _ws := WebSocketPeer.new()
var _open := false
var _ref := 0
var _hb_t := 0.0
var _want := false
var _retry_t := 0.0
var _topics := {}              ## nombre → "pending" | "joined"
var _join_ref := {}            ## nombre → ref del join
var capture_mode := false      ## pruebas: no abre red; los mensajes se guardan en `captured`
var captured: Array = []
var sent_count := 0            ## mensajes mandados (para medir el gasto)
var recv_count := 0

func ws_url() -> String:
	return base_url.replace("https://", "wss://").replace("http://", "ws://") + "/realtime/v1/websocket?apikey=%s&vsn=1.0.0" % apikey

func open_socket() -> void:
	_want = true
	if capture_mode:
		_open = true
		return
	_connect()

func close_socket() -> void:
	_want = false
	_topics.clear()
	_join_ref.clear()
	if _open or _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close(1000)

func _connect() -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 17
	if _ws.connect_to_url(ws_url()) != OK:
		_retry_t = RECONNECT_WAIT

func is_open() -> bool:
	return _open

func joined_topics() -> Array:
	return _topics.keys().filter(func(t): return _topics[t] == "joined")

func _next_ref() -> String:
	_ref += 1
	return str(_ref)

func _send(msg: Dictionary) -> void:
	if capture_mode:
		captured.append(msg)
		sent_count += 1
		return
	if not _open:
		return
	_ws.send_text(JSON.stringify(msg))
	sent_count += 1

## Se une a un canal privado. Se rehace solo si el socket se reconecta.
func join(name: String) -> void:
	_topics[name] = "pending"
	if _open:
		_push_join(name)

func _push_join(name: String) -> void:
	var r := _next_ref()
	_join_ref[name] = r
	_send({"topic": "realtime:" + name, "event": "phx_join", "ref": r, "join_ref": r, "payload": {
		"config": {"broadcast": {"ack": false, "self": false}, "presence": {"key": ""}, "postgres_changes": [], "private": true}, "access_token": token}})

func leave(name: String) -> void:
	if _topics.has(name):
		_topics.erase(name)
		_send({"topic": "realtime:" + name, "event": "phx_leave", "ref": _next_ref(), "payload": {}})
		_join_ref.erase(name)

func send_broadcast(name: String, event: String, payload: Dictionary) -> void:
	if _topics.get(name, "") != "joined":
		return
	_send({"topic": "realtime:" + name, "event": "broadcast", "ref": _next_ref(), "join_ref": _join_ref.get(name, ""),
		"payload": {"type": "broadcast", "event": event, "payload": payload}})

## Cambia el token (Auth lo renueva cada hora) y se lo avisa a los canales.
func set_token(t: String) -> void:
	token = t
	for name in _topics:
		_send({"topic": "realtime:" + name, "event": "access_token", "ref": _next_ref(), "payload": {"access_token": t}})

func _process(delta: float) -> void:
	if not _want or capture_mode:
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _open:
			_open = true
			_hb_t = 0.0
			connected.emit()
			for name in _topics:
				_topics[name] = "pending"
				_push_join(name)
		while _ws.get_available_packet_count() > 0:
			_on_text(_ws.get_packet().get_string_from_utf8())
		_hb_t += delta
		if _hb_t >= HEARTBEAT:
			_hb_t = 0.0
			_send({"topic": "phoenix", "event": "heartbeat", "payload": {}, "ref": _next_ref()})
	elif st == WebSocketPeer.STATE_CLOSED:
		if _open:
			_open = false
			for name in _topics:
				_topics[name] = "pending"
			disconnected.emit()
		_retry_t -= delta
		if _retry_t <= 0.0:
			_retry_t = RECONNECT_WAIT
			_connect()

func _on_text(text: String) -> void:
	recv_count += 1
	handle_message(JSON.parse_string(text))

## Procesa un mensaje ya decodificado (separado para poder probarlo sin red).
func handle_message(m) -> void:
	if not (m is Dictionary):
		return
	var topic := str(m.get("topic", ""))
	var event := str(m.get("event", ""))
	var payload = m.get("payload", {})
	if not (payload is Dictionary):
		payload = {}
	var name := topic.trim_prefix("realtime:")
	match event:
		"phx_reply":
			if _topics.has(name) and str(m.get("ref", "")) == str(_join_ref.get(name, "")):
				if str(payload.get("status", "")) == "ok":
					_topics[name] = "joined"
					joined.emit(name)
				else:
					_topics.erase(name)
					join_failed.emit(name, str((payload.get("response", {}) as Dictionary).get("reason", payload)) if payload.get("response") is Dictionary else str(payload))
		"broadcast":
			broadcast_received.emit(name, str(payload.get("event", "")), payload.get("payload", {}) if payload.get("payload") is Dictionary else {})
		"phx_close", "phx_error":
			if _topics.has(name):
				_topics[name] = "pending"
				if _open:
					_push_join(name)
