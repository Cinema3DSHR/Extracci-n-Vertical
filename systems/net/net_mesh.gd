class_name NetMesh
extends Node
## Malla de tiempo real por cuadrantes (ver InterestGrid): maneja los canales, manda el latido global y la posición rápida sólo cuando
## hay alguien cerca, y crea/borra los RemoteGhost de los jugadores cercanos. El jugador local se pasa en `actor`.

signal peer_joined(id: String)
signal peer_left(id: String)
signal room_ready(room: int, peers: int)

var online: OnlineClient
var sock: PhoenixSocket
var actor: Actor
var ghost_parent: Node
var map_id := "hacienda"
var floor_h := 4.5
var cols := 5
var floors := 5
var room := 1
var max_room := 4
var max_players := 20
var my_id := ""
var peers := {}                      ## id → {pos, vel, flags, facing, cell, t, name}
var ghosts := {}                     ## id → RemoteGhost
var stats := {"hb": 0, "pos": 0, "noise": 0, "hello": 0}      ## mensajes mandados por tipo (para medir el gasto)
var _my_cell := Vector2i(-1, -1)
var _listening := {}                 ## nombre de canal de celda (c: rápido, h: latidos) → [tipo, celda]
var _hb_t := 0.0
var _pos_t := 0.0
var _glob_t := 0.0
var _last_pos := Vector3.INF
var _moving := false
var _noise_t := 0.0
var _reply_t := -1.0
var _last_flags := 0
var _last_dir := 0.0
var _state := "idle"                 ## idle · joining · running
var _census_t := 0.0

func start(on: OnlineClient, a: Actor, parent: Node, map: String, fh: float, width: float, nfloors: int, room_id := 1) -> void:
	online = on
	sock = on.socket
	actor = a
	ghost_parent = parent
	map_id = map
	floor_h = fh
	floors = nfloors
	cols = maxi(int(ceil(width / InterestGrid.CELL_W)), 1)
	my_id = on.user_id.left(8)
	max_players = int(on.cfg.get("max_players_room", 20))
	sock.joined.connect(_on_joined)
	sock.join_failed.connect(_on_join_failed)
	sock.broadcast_received.connect(_on_broadcast)
	NoiseBus.heard.connect(_on_noise)
	sock.open_socket()
	_join_room(room_id)

func stop() -> void:
	if sock == null:
		return
	if sock.is_open() and _state == "running":
		sock.send_broadcast(InterestGrid.channel_global(map_id, room), "bye", {"i": my_id})
	for name in sock.joined_topics():
		sock.leave(name)
	_listening.clear()
	if sock.joined.is_connected(_on_joined):
		sock.joined.disconnect(_on_joined)
		sock.join_failed.disconnect(_on_join_failed)
		sock.broadcast_received.disconnect(_on_broadcast)
	if NoiseBus.heard.is_connected(_on_noise):
		NoiseBus.heard.disconnect(_on_noise)
	for id in ghosts.keys():
		_drop_ghost(str(id))
	peers.clear()
	_state = "idle"

# ---------------------------------------------------------------- sala
func _join_room(r: int) -> void:
	room = r
	_state = "joining"
	_census_t = 0.0
	peers.clear()
	sock.join(InterestGrid.channel_global(map_id, room))

func _on_joined(topic: String) -> void:
	if topic == InterestGrid.channel_global(map_id, room) and _state == "joining":
		sock.send_broadcast(topic, "hello", InterestGrid.pack_named(my_id, online.player_name, actor.global_position, 0.0, 0, actor.facing))              # los que ya están contestan enseguida con su posición
		stats.hello += 1

func _on_join_failed(topic: String, _reason: String) -> void:
	if _state == "joining" and topic == InterestGrid.channel_global(map_id, room):
		_state = "idle"

func _finish_census() -> void:
	_state = "running"
	room_ready.emit(room, peers.size())

# ---------------------------------------------------------------- ciclo
func _process(delta: float) -> void:
	if sock == null or actor == null or not is_instance_valid(actor):
		return
	if _state == "joining":
		_census_t += delta
		if _census_t >= 0.6 and sock.joined_topics().has(InterestGrid.channel_global(map_id, room)):
			_finish_census()
		return
	if _state != "running":
		return
	_track_motion(delta)
	_update_cells()
	_publish(delta)
	_age_peers()

func _track_motion(delta: float) -> void:
	var p := actor.global_position
	_moving = _last_pos == Vector3.INF or absf(p.x - _last_pos.x) + absf(p.y - _last_pos.y) > InterestGrid.MOVE_EPS
	_noise_t = maxf(_noise_t - delta, 0.0)

func _flags() -> int:
	var f := 0
	if actor.crouching:
		f |= 1
	if not actor.is_on_floor():
		f |= 2
	if actor.state == Actor.State.LADDER:
		f |= 4
	return f

func _publish(delta: float) -> void:
	var gtopic := InterestGrid.channel_global(map_id, room)
	if _reply_t >= 0.0:
		_reply_t -= delta
		if _reply_t < 0.0:
			_send_hb(gtopic)
	_hb_t += delta
	if _hb_t >= InterestGrid.heartbeat_period(_moving):          # latido de celda: lo oyen los de hasta 2 celdas
		_hb_t = 0.0
		sock.send_broadcast(InterestGrid.channel_beat(map_id, room, _my_cell), "hb", InterestGrid.pack(my_id, actor.global_position, actor.velocity.x, _flags(), actor.facing))
		stats.hb += 1
		_last_pos = actor.global_position
	_glob_t += delta
	if _glob_t >= InterestGrid.global_period(_moving):           # latido global lento: sólo para saber quién hay en la sala
		_glob_t = 0.0
		_send_hb(gtopic)
	_pos_t += delta
	var near := InterestGrid.near_count(_my_cell, _peer_cells())
	var f := _flags()
	var turned := _pos_t >= 0.15 and (f != _last_flags or signf(actor.velocity.x) != _last_dir)       # cambio de postura o de sentido: se manda enseguida
	if (_pos_t >= InterestGrid.pos_period(_moving, near) or turned) and near > 0:
		_last_flags = f
		_last_dir = signf(actor.velocity.x)
		_pos_t = 0.0
		var p := actor.global_position
		sock.send_broadcast(InterestGrid.channel_cell(map_id, room, _my_cell), "p", InterestGrid.pack(my_id, p, actor.velocity.x, _flags(), actor.facing))
		stats.pos += 1
		_last_pos = p

func _send_hb(gtopic: String) -> void:
	var p := actor.global_position
	sock.send_broadcast(gtopic, "hb", InterestGrid.pack_named(my_id, online.player_name, p, actor.velocity.x, _flags(), actor.facing))
	stats.hb += 1
	_last_pos = p

func _peer_cells() -> Array:
	var out: Array = []
	for id in peers:
		out.append(peers[id].cell)
	return out

## Canales de celdas: rápido (c:) en la propia y las vecinas, latidos (h:) hasta 2 celdas; suelta los que quedaron atrás.
func _update_cells() -> void:
	var c := InterestGrid.cell_of(actor.global_position, floor_h, cols, floors)
	if c == _my_cell:
		return
	_my_cell = c
	var want := {}
	for cell in InterestGrid.listen_cells(c, cols, floors, InterestGrid.SUBSCRIBE_RING):
		want[InterestGrid.channel_cell(map_id, room, cell)] = cell
	for cell in InterestGrid.listen_cells(c, cols, floors, InterestGrid.HB_RING):
		want[InterestGrid.channel_beat(map_id, room, cell)] = cell
	for name in want:
		if not _listening.has(name):
			_listening[name] = true
			sock.join(name)
	for name in _listening.keys():
		if not want.has(name):
			_listening.erase(name)
			sock.leave(name)

# ---------------------------------------------------------------- recepción
func _on_broadcast(topic: String, event: String, payload: Dictionary) -> void:
	match event:
		"hello":
			if str(payload.get("i", "")) != my_id:
				_reply_t = randf_range(0.05, 0.6)               # contesta con su posición (escalonado para no juntar mensajes)
				var hd := InterestGrid.unpack(payload)
				if hd.id != "":
					_update_peer(hd, false)
		"hb", "p":
			var d := InterestGrid.unpack(payload)
			if d.id == my_id or d.id == "":
				return
			_update_peer(d, event == "p")
		"noise":
			var q := InterestGrid.unpack(payload)
			if q.id == my_id:
				return
			var radius := float(payload.get("r", 0))
			var pos := Vector3(float(payload.get("x", 0)) / 20.0, float(payload.get("y", 0)) / 20.0, 0.0)
			if actor and pos.distance_to(actor.global_position) <= radius * 1.2:
				RemoteGhost.play_remote_noise(pos, radius)
		"bye":
			_remove_peer(str(payload.get("i", "")))

func _update_peer(d: Dictionary, fast: bool) -> void:
	var id: String = d.id
	var cell := InterestGrid.cell_of(d.pos, floor_h, cols, floors)
	var is_new := not peers.has(id)
	var known_name := str(d.name) if str(d.name) != "" else str(peers.get(id, {}).get("name", ""))
	peers[id] = {"name": known_name, "pos": d.pos, "vel": d.vel, "flags": d.flags, "facing": d.facing, "cell": cell, "t": Time.get_ticks_msec() / 1000.0, "fast": fast}
	if is_new:
		peer_joined.emit(id)
	var tier := InterestGrid.tier_of(_my_cell, cell) if _my_cell.x >= 0 else InterestGrid.Tier.FAR
	if tier == InterestGrid.Tier.FAR:
		_drop_ghost(id)
		return
	var g: RemoteGhost = ghosts.get(id)
	if g == null:
		g = RemoteGhost.new()
		g.peer_id = id
		g.display_name = known_name if known_name != "" else "Operador"
		g.target = d.pos
		ghost_parent.add_child(g)
		ghosts[id] = g
	if known_name != "":
		g.set_display_name(known_name)
	g.update_from(d.pos, d.vel, d.flags, d.facing)

func _age_peers() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for id in peers.keys():
		var p: Dictionary = peers[id]
		var limit := InterestGrid.STALE_SECONDS if ghosts.has(id) else InterestGrid.FAR_STALE_SECONDS
		if now - float(p.t) > limit:
			_remove_peer(str(id))

## Humanos en la sala según lo que se ve en la red (vos + los que mandaron algo hace poco).
func humans_seen() -> int:
	return 1 + peers.size()

func _remove_peer(id: String) -> void:
	if peers.erase(id):
		peer_left.emit(id)
	_drop_ghost(id)

func _drop_ghost(id: String) -> void:
	var g = ghosts.get(id)
	if g and is_instance_valid(g):
		(g as Node).queue_free()
	ghosts.erase(id)

## Ruidos fuertes del jugador local (disparos, explosiones) → un evento por el canal global.
func _on_noise(pos: Vector3, loudness: float, source: Node) -> void:
	if source != actor or loudness < InterestGrid.NOISE_EVENT_MIN or _state != "running" or _noise_t > 0.0:
		return
	_noise_t = 0.25
	sock.send_broadcast(InterestGrid.channel_global(map_id, room), "noise", InterestGrid.pack_noise(my_id, pos, loudness))
	stats.noise += 1
