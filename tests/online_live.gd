extends Node
## Prueba EN VIVO contra el proyecto de Supabase de data/online.json (necesita red): cuenta con correo y contraseña, ID de jugador, progreso en la
## nube, logros, jugadores en línea, búsqueda de partida con salas de 10 y ranking; y, si el entorno deja abrir WebSockets, el tiempo real por
## canales privados (mensajes entre dos clientes, latencia). Termina con «OK …», «FALLA …» o «REST OK … TIEMPO REAL NO PROBADO».
##   godot --headless --path . tests/online_live.tscn
func _fail(msg: String) -> void:
	print("FALLA ", msg)
	get_tree().quit(1)

func _client() -> Array:
	var api := SupabaseApi.new()
	api.base_url = str(Online.cfg.url)
	api.anon_key = str(Online.cfg.anon_key)
	add_child(api)
	var sock := PhoenixSocket.new()
	sock.base_url = api.base_url
	sock.apikey = api.anon_key
	add_child(sock)
	return [api, sock]

func _ready() -> void:
	if not Online.available():
		_fail("no hay data/online.json")
		return
	var tag := randi() % 900000 + 100000
	var mail := "evlive%d@example.com" % tag
	# 1) cuenta del juego (el autoload Online): crear, ID, progreso en la nube, logros, en línea, sala
	Profile.cloud_rev = 0                                                    # instalación nueva
	var bad_name: String = await Online.sign_up("evbad%d@example.com" % tag, "Prueba1234!", "Mierda")
	if bad_name == "" or Online.signed:
		_fail("un nombre prohibido debía rechazarse al crear la cuenta («%s»)" % bad_name)
		return
	var bad_login: String = await Online.sign_in("evbad%d@example.com" % tag, "Prueba1234!")
	if bad_login == "":
		_fail("al rechazarse el nombre no debía quedar una cuenta creada")
		return
	var err: String = await Online.sign_up(mail, "Prueba1234!", "Live%d" % tag)
	if err != "" or not Online.signed or Online.player_no < 10001:
		_fail("crear cuenta: «%s» (ID %d)" % [err, Online.player_no])
		return
	var rev0 := Profile.cloud_rev                                           # (al crear la cuenta ya se subió la partida local: revisión 1)
	Profile.credits = 4321
	if rev0 != 1 or not await Online.push_save() or Profile.cloud_rev != 2:
		_fail("subir la partida a la nube (revisión inicial %d, ahora %d)" % [rev0, Profile.cloud_rev])
		return
	Profile.credits = 1
	Profile.cloud_rev = 1                                                # «otro dispositivo» desactualizado: la nube tiene una revisión más nueva
	await Online.sync_save()
	if Profile.credits != 4321 or Profile.cloud_rev != 2:
		_fail("bajar la partida de la nube (créditos %d, rev %d)" % [Profile.credits, Profile.cloud_rev])
		return
	var keys: Array = await Online.unlock_achievements(["primera_extraccion", "cazador"])
	var again: Array = await Online.unlock_achievements(["primera_extraccion"])
	if keys.size() != 2 or not again.is_empty() or (await Online.my_achievements()).size() != 2:
		_fail("logros: %s / %s" % [str(keys), str(again)])
		return
	var shown: int = await Online.refresh_count()
	if bool(Online.server_cfg.get("show_count", true)) or bool(Online.server_cfg.get("realtime", true)) or shown > 5:
		_fail("por defecto el número en línea y el tiempo real deben estar apagados (cfg %s, número %d)" % [str(Online.server_cfg), shown])
		return
	var m1: Dictionary = await Online.find_match("extraccion")
	var m2: Dictionary = await Online.find_match("extraccion")             # el mismo usuario: se mueve a la misma sala (sin duplicarse)
	if m1.is_empty() or int(m1.capacity) != 10 or int(m2.room_id) != int(m1.room_id) or int(m2.humans) != 1:
		_fail("buscar partida: %s / %s" % [str(m1), str(m2)])
		return
	if not (await Online.find_match("deathmatch")).is_empty():
		_fail("un modo sin habilitar no debía devolver sala")
		return
	var sub: Dictionary = await Online.submit_match(str(m1.map), "extraido", 3, 4500, 300, "live-uid-1")
	if sub.is_empty():
		_fail("ranking")
		return
	var sub2: Dictionary = await Online.submit_match(str(m1.map), "extraido", 3, 4500, 300, "live-uid-1")      # el mismo parte reenviado
	if sub2.is_empty() or int(sub2.matches) != int(sub.matches) or int(sub2.points) != int(sub.points):
		_fail("el mismo parte se contó dos veces: %s vs %s" % [str(sub), str(sub2)])
		return
	var rank: Dictionary = await Online.my_rank()
	var top: Array = await Online.top_players(5)
	await Online.leave_room(int(m1.room_id))
	# 2) cerrar sesión e iniciar de nuevo con correo y contraseña (y con una mala)
	Online.sign_out()
	var bad: String = await Online.sign_in(mail, "equivocada")
	var good: String = await Online.sign_in(mail, "Prueba1234!")
	if bad == "" or good != "" or not Online.signed:
		_fail("iniciar sesión: mala «%s», buena «%s»" % [bad, good])
		return
	var line := "cuenta ID %d · nube ✔ · logros ✔ · en línea %d · sala %d (%s) · puesto %d con %d pts" % [Online.player_no, shown, int(m1.room_id), str(m1.map), int(rank.get("rank", 0)), int(rank.get("points", 0))]
	# 3) tiempo real (si el entorno deja abrir WebSockets)
	var c1 := _client()
	var c2 := _client()
	for c in [c1, c2]:
		(c[1] as PhoenixSocket).token = Online.access_token
	var room := "g:live:%d" % (randi() % 100000)
	var cellc := "c:live:1:0_1"
	var beat := "h:live:1:0_1"
	var got := {"hb": 0, "p": 0, "h": 0, "lat": []}
	(c2[1] as PhoenixSocket).broadcast_received.connect(func(t, e, p):
		if e == "hb" and t == room:
			got.hb += 1
			got.lat.append(Time.get_ticks_msec() - int(p.get("t", 0)))
		elif e == "p" and t == cellc:
			got.p += 1
		elif e == "hb" and t == beat:
			got.h += 1)
	var joined := {}
	var denied := [false]
	for c in [c1, c2]:
		(c[1] as PhoenixSocket).joined.connect(func(t): joined[t] = int(joined.get(t, 0)) + 1)
		(c[1] as PhoenixSocket).open_socket()
		for tp in [room, cellc, beat]:
			(c[1] as PhoenixSocket).join(tp)
	(c1[1] as PhoenixSocket).join_failed.connect(func(t, _r): if t == "x:cualquiera:1": denied[0] = true)
	(c1[1] as PhoenixSocket).join("x:cualquiera:1")
	var t0 := Time.get_ticks_msec()
	while (int(joined.get(room, 0)) < 2 or int(joined.get(cellc, 0)) < 2 or int(joined.get(beat, 0)) < 2) and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
	if int(joined.get(room, 0)) < 2:
		print("REST OK (", line, ") · TIEMPO REAL NO PROBADO: no se pudo abrir el WebSocket desde este entorno")
		get_tree().quit(2)
		return
	for i in 10:
		(c1[1] as PhoenixSocket).send_broadcast(room, "hb", {"i": "live", "t": Time.get_ticks_msec()})
		(c1[1] as PhoenixSocket).send_broadcast(cellc, "p", InterestGrid.pack("live", Vector3(5.0 + i, 1.0, 0), 2.0, 0, 1.0))
		(c1[1] as PhoenixSocket).send_broadcast(beat, "hb", InterestGrid.pack("live", Vector3(5.0 + i, 1.0, 0), 0.0, 0, 1.0))
		await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(1.5).timeout
	var lat: Array = got.lat
	lat.sort()
	# 4) borrar la cuenta: ya no se puede entrar
	var del_err: String = await Online.delete_account()
	var after: String = await Online.sign_in(mail, "Prueba1234!")
	if del_err != "" or after == "" or Online.signed:
		_fail("borrar la cuenta («%s») y volver a entrar («%s»)" % [del_err, after])
		return
	line += " · cuenta borrada ✔"
	var ok: bool = got.hb >= 8 and got.p >= 8 and got.h >= 8 and denied[0]
	print(("OK " if ok else "FALLA ") + line + " · tiempo real: global %d/10, rápido %d/10, latidos %d/10, canal ajeno denegado: %s, latencia mediana %d ms" % [got.hb, got.p, got.h, str(denied[0]), int(lat[lat.size() / 2]) if not lat.is_empty() else -1])
	get_tree().quit(0 if ok else 1)
