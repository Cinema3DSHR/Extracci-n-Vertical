extends Node
## Prueba EN VIVO contra el proyecto de Supabase de data/online.json (necesita red). Dos usuarios anónimos: perfil, ranking, y tiempo real por
## canales privados (el global y el de una celda): se mandan mensajes entre sí y se mide la latencia. Termina con «OK …» o «FALLA …».
##   godot --headless --path . tests/online_live.tscn
var cfg := {}

func _client() -> Array:
	var api := SupabaseApi.new()
	api.base_url = str(cfg.url)
	api.anon_key = str(cfg.anon_key)
	add_child(api)
	var sock := PhoenixSocket.new()
	sock.base_url = api.base_url
	sock.apikey = api.anon_key
	add_child(sock)
	return [api, sock]

func _fail(msg: String) -> void:
	print("FALLA ", msg)
	get_tree().quit(1)

func _ready() -> void:
	cfg = OnlineClient.load_config()
	if cfg.is_empty():
		_fail("no hay data/online.json")
		return
	var c1 := _client()
	var c2 := _client()
	var names := ["Live" + str(randi() % 9000 + 1000), "Live" + str(randi() % 9000 + 1000)]
	var ids := []
	for i in 2:
		var cl: Array = c1 if i == 0 else c2
		var r: Dictionary = await (cl[0] as SupabaseApi).sign_in_anonymous()
		if not r.ok:
			_fail("registro anónimo %d: %s" % [i, str(r)])
			return
		(cl[0] as SupabaseApi).token = str(r.data.access_token)
		(cl[1] as PhoenixSocket).token = str(r.data.access_token)
		var p: Dictionary = await (cl[0] as SupabaseApi).call_fn("ensure_profile", {"p_name": names[i]})
		if not p.ok:
			_fail("perfil %d: %s" % [i, str(p)])
			return
		ids.append(str(p.data.id).left(8))
	# ranking
	var s1: Dictionary = await (c1[0] as SupabaseApi).call_fn("submit_result", {"p_map": "torre", "p_result": "extraido", "p_kills": 2, "p_loot": 900, "p_secs": 200})
	var top: Dictionary = await (c2[0] as SupabaseApi).call_fn("top_players", {"p_limit": 10})
	if not s1.ok or not top.ok or (top.data as Array).is_empty():
		_fail("ranking: %s / %s" % [str(s1), str(top)])
		return
	# tiempo real
	var got := {"hb": 0, "p": 0, "lat": []}
	var room := "g:live:%d" % (randi() % 100000)
	var cell := "c:live:1:0_1"
	(c2[1] as PhoenixSocket).broadcast_received.connect(func(t, e, p):
		if e == "hb":
			got.hb += 1
			got.lat.append(Time.get_ticks_msec() - int(p.get("t", 0)))
		elif e == "p":
			got.p += 1)
	var joined := {}
	for cl in [c1, c2]:
		(cl[1] as PhoenixSocket).joined.connect(func(t): joined[t] = int(joined.get(t, 0)) + 1)
		(cl[1] as PhoenixSocket).join_failed.connect(func(t, r): print("join_failed ", t, " ", r))
		(cl[1] as PhoenixSocket).open_socket()
		(cl[1] as PhoenixSocket).join(room)
		(cl[1] as PhoenixSocket).join(cell)
	var t0 := Time.get_ticks_msec()
	while (int(joined.get(room, 0)) < 2 or int(joined.get(cell, 0)) < 2) and Time.get_ticks_msec() - t0 < 12000:
		await get_tree().process_frame
	if int(joined.get(room, 0)) < 2 or int(joined.get(cell, 0)) < 2:
		print("REST OK (registro anónimo, perfil, ranking) · TIEMPO REAL NO PROBADO: no se pudo abrir el WebSocket desde este entorno (%s)" % str(joined))
		get_tree().quit(2)
		return
	var join_ms := Time.get_ticks_msec() - t0
	for i in 10:
		(c1[1] as PhoenixSocket).send_broadcast(room, "hb", {"i": ids[0], "x": 100 + i, "y": 0, "t": Time.get_ticks_msec()})
		(c1[1] as PhoenixSocket).send_broadcast(cell, "p", InterestGrid.pack(ids[0], Vector3(5.0 + i, 1.0, 0), 2.0, 0, 1.0))
		await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(1.5).timeout
	var lat: Array = got.lat
	lat.sort()
	var med := int(lat[lat.size() / 2]) if not lat.is_empty() else -1
	# lo que no es de un jugador no debe pasar: un canal con otro nombre está denegado por las políticas
	var bad := "x:cualquiera:1"
	var jf := [false]
	(c1[1] as PhoenixSocket).join_failed.connect(func(t, r): if t == bad: jf[0] = true)
	(c1[1] as PhoenixSocket).join(bad)
	await get_tree().create_timer(2.0).timeout
	var denied: bool = jf[0] or not (c1[1] as PhoenixSocket).joined_topics().has(bad)
	for cl in [c1, c2]:
		(cl[1] as PhoenixSocket).close_socket()
	if got.hb < 8 or got.p < 8:
		_fail("mensajes recibidos: latidos %d, posiciones %d de 10" % [got.hb, got.p])
		return
	if not denied:
		_fail("un canal fuera de g:/c: no debía poder unirse")
		return
	print("OK unión a canales %d ms · latidos %d/10 · posiciones %d/10 · latencia mediana %d ms · ranking: %s primero con %s pts" % [join_ms, got.hb, got.p, med, str((top.data as Array)[0].name), str((top.data as Array)[0].points)])
	get_tree().quit(0)
