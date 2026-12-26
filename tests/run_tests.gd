extends Node
## Pruebas automáticas (headless). Uso: tools/run_tests.sh [filtro]
## Cada prueba arma lo que necesita, mide con física real y devuelve "" si pasa o el motivo si falla.

var results := []
var g
var bal: Ballistics           ## balística de plano z = 0 (de los mapas de costado): se prueba aparte porque C90 usa c90_shots

func _ready() -> void:
	AnatomyBody.use_version()          # la única anatomía del juego es la v3
	var filt := ""
	var a := OS.get_cmdline_user_args()
	if a.size() >= 2 and a[0] == "--filter":
		filt = a[1]
	var tests := ["scripts", "mapa", "velocidad", "settings", "opciones", "muertes", "inventario", "municion", "laboratorio", "mirar", "tactil", "reaparecer", "sonido", "vista", "asoma", "datos", "fichas", "juego"]
	for t in tests:
		if filt != "" and not t.contains(filt) and t != "juego":
			continue
		if t == "juego":
			await _game_tests(filt)
		else:
			_report(t, await call("t_" + t))
	var bad := results.filter(func(r): return r[1] != "")
	print("\n==== %d pruebas, %d fallas ====" % [results.size(), bad.size()])
	get_tree().quit(1 if not bad.is_empty() else 0)

func _report(name_: String, err: String) -> void:
	results.append([name_, err])
	print(("OK    " if err == "" else "FALLA ") + name_ + ("" if err == "" else ": " + err))

func _wait_phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

# ---------------------------------------------------------------- sin mundo

## Partidas rápidas: juego*.json (lo que viaja en el paquete) tiene que salir del mapa vigente, y lo que se ve desde cada lugar (ve*.bin) tiene que nombrar piezas que existen.
func t_datos() -> String:
	var l := [["res://data/maps/laboratorio.json", "res://data/maps/laboratorio_juego.json"]]
	for id in ["contenedores", "represa", "petrolera", "tren", "barco", "hospital"]:
		for v in (["_5", "_7", "_9", "_11"] if id == "tren" else [""]):
			l.append(["res://assets/mapas/%s/mapa%s.json" % [id, v], "res://assets/mapas/%s/juego%s.json" % [id, v]])
	for q in l:
		var j = JSON.parse_string(FileAccess.get_file_as_string(q[1]))
		if not (j is Dictionary) or str(j.get("fuente", "")) != FileAccess.get_file_as_string(q[0]).sha1_text():
			return "%s quedó viejo: python3 tools/mapas/juego_rapidas.py" % q[1]
	for id in ["contenedores", "represa", "barco", "tren"]:
		var m = load("res://systems/map/mapa_horneado.gd").new()
		m.id_mapa = id
		m.variante = "_5" if id == "tren" else ""
		m.todo_alta = false
		add_child(m)
		await m.build()
		var ok: bool = m.ver != null and not m.ver.piezas.has(null)
		m.queue_free()
		if not ok:
			return "%s: lo que se ve desde cada lugar no coincide con las piezas (tools/mapas/ver_rapidas.py %s celdas)" % [id, id]
	return ""

## Fichas y modos de las partidas rápidas (docs/REGLAMENTO_MAPAS.md): lo que se ofrece está medido, y lo que se ofrece existe. El menú muestra sólo lo APROBADO, así que un
## modo sin ningún mapa aprobado no aparece; que no quede ninguno sí es una falla.
func t_fichas() -> String:
	var f: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fichas.json"))
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/modos.json"))
	var menu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mapas.json"))
	if f.has("semilla"):
		return "data/fichas.json sigue siendo la semilla: python3 tools/mapas/ficha.py juntar … y escribir"
	for k in m.orden:
		if not m.modos.has(k):
			return "el modo %s está en el orden y no existe" % k
	for k in m.modos:
		var q: Dictionary = m.modos[k]
		for v in ["n", "corto", "icono", "desc"]:
			if str(q.get(v, "")) == "":
				return "al modo %s le falta %s" % [k, v]
		var claves := []
		for r in q.get("reglas", []):
			if str(r.k) in claves or not r.ops.any(func(o): return str(o[0]) == str(r.def)):
				return "%s: la regla %s está repetida o su valor de fábrica no se puede elegir" % [k, r.k]
			claves.append(str(r.k))
			if q.has(r.k) and str(q[r.k]) != str(r.def):
				return "%s: %s vale %s en el modo y %s en la regla" % [k, r.k, q[r.k], r.def]
	var con := {}
	for id in f.mapas:
		var x: Dictionary = f.mapas[id]
		if x.rasgos.size() < 3 or x.tipos.is_empty() or int(x.jugadores.rec) < int(x.jugadores.min) or int(x.jugadores.rec) > int(x.jugadores.max):
			return "%s: a la ficha le faltan rasgos, tipos o jugadores" % id
		for k in x.modos:
			var q: Dictionary = x.modos[k]
			var ops: Array = q.get("opciones", [])
			if not str(q.estado) in ["APROBADA", "CONDICIONAL", "NO", "PENDIENTE"]:
				return "%s · %s: estado «%s»" % [id, k, q.estado]
			if q.estado != "APROBADA":
				if not ops.is_empty() or str(q.nota) == "":
					return "%s · %s no está aprobado: no lleva opciones y tiene que decir por qué" % [id, k]
				continue
			if ops.is_empty() or ops.any(func(o): return o.n.is_empty()):
				return "%s · %s está aprobado sin ninguna cantidad de jugadores" % [id, k]
			if k != "practica" and int(q.get("partidas", 0)) < 3 and not q.get("sin_medir", false):          # sin_medir: mapas de antes, se ofrece hasta que se retiren
				return "%s · %s está aprobado con %d partidas" % [id, k, int(q.get("partidas", 0))]
			for o in ops:
				var tm = menu.mapas.get(id, {}).get("tamanos", {})
				if str(o.tam) != "" and not (tm is Dictionary and tm.has(o.tam)):
					return "%s · %s: no existe el tamaño %s" % [id, k, o.tam]
				if m.modos[k].has("cupo") and o.n.any(func(n): return not int(n) in m.modos[k].cupo.map(func(c): return int(c))):
					return "%s · %s: %s por equipo no es de este modo" % [id, k, o.n]
			con[k] = true
	if con.keys().filter(func(k): return k != "practica").is_empty():
		return "no quedó ningún modo con un mapa aprobado"
	print("      modos con algún mapa aprobado: ", con.keys())
	return ""

func t_municion() -> String:
	# cada tipo debe dar un daño distinto y el precio debe crecer con el poder
	var base := Ammo.apply(Firearm.all_stats()["m4a1"], "m4a1", "std")
	var prev_price := 0
	for ty in ["std", "hp", "ap", "in", "fl"]:
		var it := Ammo.item("m4a1", ty)
		if it.is_empty():
			return "falta el ítem de munición %s" % ty
		if ty != "std" and Ammo.apply(Firearm.all_stats()["m4a1"], "m4a1", ty).damage == base.damage and ty != "ap":
			return "el tipo %s no cambia el daño" % ty
	if Ammo.apply(Firearm.all_stats()["m4a1"], "m4a1", "fl").damage <= Ammo.apply(Firearm.all_stats()["m4a1"], "m4a1", "hp").damage:
		return "punta de flor debería pegar más que punta hueca"
	if int(Ammo.item("m4a1", "fl").price) <= int(Ammo.item("m4a1", "std").price):
		return "la munición más potente debe costar más"
	if Ammo.fx("m4a1", "in").organ <= Ammo.fx("m4a1", "std").organ or not Ammo.fx("m4a1", "in").burst:
		return "la incendiaria debe reventar órganos"
	# compra: sólo con el arma en propiedad
	var pr = get_node("/root/Profile")
	pr.reset()
	if pr.can_buy_ammo("scar", "hp"):
		return "se pudo comprar munición de un arma que no se tiene"
	pr.add_credits(100000)
	if not pr.buy_weapon("scar"):
		return "no se pudo comprar el arma con créditos suficientes"
	if not pr.can_buy_ammo("scar", "hp"):
		return "con el arma comprada debería poder comprar su munición"
	var before: int = pr.rounds("scar", "hp")
	if not pr.buy_ammo("scar", "hp") or pr.rounds("scar", "hp") <= before:
		return "la compra no sumó balas"
	# pistolas del mismo calibre comparten munición
	if Ammo.item("m1911", "std").get("id", "a") != Ammo.item("m1911_b", "std").get("id", "b") if Firearm.all_stats().has("m1911_b") else false:
		return "pistolas del mismo calibre deben compartir munición"
	pr.reset()
	return ""

## Todos los scripts del juego compilan (un error de sintaxis en una pantalla que ninguna prueba abre dejaría la APK en negro).
func t_scripts() -> String:
	var bad: Array[String] = []
	var stack: Array[String] = ["res://systems", "res://scenes", "res://boot"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			stack.append(dir + "/" + sub)
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var sc = load(dir + "/" + f)
				if sc == null:
					bad.append(dir + "/" + f)
	return "" if bad.is_empty() else "no compilan: " + ", ".join(bad)

## C90 (casa CQB cenital): el mapa levanta colisiones de su descripción, un operador cenital dispara y mata a un NPC, la cámara mira recto hacia abajo.
## LAB-02: zonas, grafo, carga por cercanía y por campo visual, altura de piso en escaleras.
func t_laboratorio() -> String:
	var M = load("res://systems/map/laboratorio_map.gd").new()
	add_child(M)
	var t0 := Time.get_ticks_msec()
	M.build()
	print("  LAB-02: mapa armado en %d ms (89 mallados + atlas en baja)" % (Time.get_ticks_msec() - t0))
	M.set_process(false)                 # la prueba maneja foco y cámara a mano
	M.todo_alta = false                  # primero el modo «alta sólo cerca y delante»; el modo «todo en alta» se prueba al final
	var err := ""
	if M.zonas.size() != 89:
		err = "zonas: %d (se esperaban 89)" % M.zonas.size()
	for id in M.zonas:
		if err == "" and (M.zonas[id].mi == null or M.zonas[id].baja == null):
			err = "la zona %s no quedó armada en baja" % id
	# conectividad: todas las zonas se alcanzan desde la del inicio, sin tope de saltos
	var z0: String = M.zona_de_punto(M.start)
	if err == "" and z0 == "":
		err = "el inicio no cae en ninguna zona"
	if err == "":
		var vis := {z0: true}
		var cola := [z0]
		while not cola.is_empty():
			var a: String = cola.pop_back()
			for b in M.zonas[a].vecinos:
				if not vis.has(b):
					vis[b] = true
					cola.append(b)
		if vis.size() != M.zonas.size():
			var falta := []
			for id in M.zonas:
				if not vis.has(id):
					falta.append(id + ":" + str(M.zonas[id].amb))
			err = "zonas sin camino desde el inicio (%d): %s" % [falta.size(), str(falta.slice(0, 6))]
	if err == "":
		# lo que se ve (0.99.9): apagado se dibuja todo; con la cámara en el puente, algo, pero no todo
		var n_ve := func() -> int: return M.zonas.values().filter(func(z): return z.mi != null and z.mi.visible).size()
		M.por_vista = false
		M._ver_celda()
		var sin_cam: int = n_ve.call()
		M.por_vista = true
		var cam := Camera3D.new()
		add_child(cam)
		cam.global_position = Vector3(37, 6.2, 5.5)
		cam.make_current()
		M._ver_celda()
		var con_cam: int = n_ve.call()
		cam.free()
		if M.ver == null or sin_cam != M.zonas.size() or con_cam < 3 or con_cam > M.zonas.size() / 2:
			err = "lo que se ve: %d piezas con el recorte apagado y %d desde el puente, de %d" % [sin_cam, con_cam, M.zonas.size()]
	if err == "":
		# cercanía (sin la lista de lo que se ve): radio 14, mismo nivel; sin cámara sólo cercanía
		M.por_vista = false
		M.radius = 14.0
		M.set_focus(Vector3(37, 4.6, 5.5))                     # puente (P1)
		M._cam_fwd = Vector3.ZERO
		M._actualizar(true)
		var a_n: int = M.cargadas
		var otro := false
		for id in M.zonas:
			if M.zonas[id].alta and M.zonas[id].nivel == "S":
				otro = true
		if M.dibujadas <= a_n:
			err = "no se dibuja nada en baja más allá de lo cargado en alta (%d dibujadas, %d en alta)" % [M.dibujadas, a_n]
		elif a_n < 2 or a_n > M.max_alta:
			err = "cercanía: %d zonas cargadas" % a_n
		elif otro:
			err = "cercanía: cargó zonas del subsuelo estando en el puente"
		else:
			# campo visual: mirando al oeste (−x) se suman zonas lejanas en esa dirección y no las de atrás
			M._cam_fwd = Vector3(-1, 0, 0)
			M._cam_fov = 70.0
			M._actualizar(true)
			var b_n: int = M.cargadas
			var oeste := 0
			var este := 0
			for id in M.zonas:
				if M.zonas[id].alta:
					if (M.zonas[id].centro as Vector2).x < 20.0:
						oeste += 1
					if (M.zonas[id].centro as Vector2).x > 54.0:
						este += 1
			if b_n <= a_n or oeste == 0:
				err = "campo visual: no cargó nada nuevo al mirar al oeste (%d → %d)" % [a_n, b_n]
			elif este > 0:
				err = "campo visual: cargó %d zonas detrás de la cámara" % este
			elif b_n > M.max_alta:
				err = "campo visual: %d zonas (tope %d)" % [b_n, M.max_alta]
			if err == "":
				# al girar 180° las del oeste se sueltan (pasada la vida mínima) y aparecen las del este
				OS.delay_msec(int((M.VIDA_MIN + 0.3) * 1000.0))        # reloj real (con --fixed-fps los temporizadores del motor no sirven)
				M._cam_fwd = Vector3(1, 0, 0)
				M._actualizar(true)
				for id in M.zonas:
					if M.zonas[id].alta and (M.zonas[id].centro as Vector2).x < 8.0:
						err = "campo visual: no soltó la zona %s al girar (pr %.1f, edad %.1f, foco %s)" % [id, M.prioridad(id, M._focus, M.saltos_desde(M.zona_actual), true, M._cam_fwd, 70.0), Time.get_ticks_msec() * 0.001 - float(M.zonas[id].t), str(M._focus)]
	if err == "":
		M.por_vista = true
		# TODO EN ALTA: al armar se cargan ya las más urgentes; el resto llega por el hilo y no se suelta ninguna al girar
		M.todo_alta = true
		M._actualizar(true)
		if M.cargadas < M.ARRANQUE_ALTA:
			err = "todo en alta: al armar sólo %d zonas en alta (se esperaban ≥ %d)" % [M.cargadas, M.ARRANQUE_ALTA]
		var t1 := Time.get_ticks_msec()
		while err == "" and M.cargadas < M.zonas.size() and Time.get_ticks_msec() - t1 < 60000:
			M._actualizar(false)
			M._un_pedido_listo()
			OS.delay_msec(5)
		if err == "" and M.cargadas < M.zonas.size():
			err = "todo en alta: a los 60 s sólo %d de %d zonas en alta" % [M.cargadas, M.zonas.size()]
		if err == "":
			print("  LAB-02 todo en alta: 89 zonas en %d ms (contenedor)" % (Time.get_ticks_msec() - t1))
			OS.delay_msec(int((M.VIDA_MIN + 0.3) * 1000.0))
			M._cam_fwd = Vector3(-1, 0, 0)
			M.set_focus(Vector3(5, 0, 15))
			M._actualizar(false)
			if M.cargadas != M.zonas.size():
				err = "todo en alta: soltó zonas al moverse/girar (%d de %d)" % [M.cargadas, M.zonas.size()]
	if err == "":
		var P = load("res://systems/audio/c90_pasos.gd")
		P.set_mapa(M.d)
		var r: Dictionary = M.d.rampas[0]
		var q: Array = r.rect
		var xm: float = (float(q[0]) + float(q[2])) * 0.5
		var zm: float = (float(r.desde[0]) + float(r.hasta[0])) * 0.5
		var ym: float = P.altura(xm, zm, (float(r.desde[1]) + float(r.hasta[1])) * 0.5)
		if absf(ym - (float(r.desde[1]) + float(r.hasta[1])) * 0.5) > 0.15:
			err = "altura en mitad de escalera: %.2f" % ym
		elif absf(P.altura(37.0, 15.0, 0.0)) > 0.01 or absf(P.altura(37.0, 5.5, 4.6) - 4.6) > 0.01 or absf(P.altura(30.0, 25.0, -4.6) + 4.6) > 0.01:
			err = "alturas de PB / puente / túnel"
		if err == "" and (P.escalera(1.3, 14.0, -3.45, -2.0) != 1 or P.escalera(1.3, 14.0, -3.45, 2.0) != -1 or P.escalera(37.0, 15.0, 0.0, -2.0) != 0):
			err = "detección de escalera (subiendo / bajando / fuera)"
		P.set_mapa({})
	M.queue_free()
	return err

## Mirar libre táctil: arrastrar en la mitad derecha gira la vista; el botón de disparo (mismo dedo) dispara y gira.
## Entrega el evento como el motor: primero lo ve el nodo de mirar libre y, si no lo tomó, el Hud (el orden real depende del árbol; los dos son independientes).
func _toque(g, ev: InputEvent) -> void:
	g.mirar._input(ev)
	g.hud._input(ev)

func t_mirar() -> String:
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	for i in 6:
		await get_tree().physics_frame
	g.hud.touch_mode = true
	for i in 6:
		await get_tree().physics_frame
	var err := ""
	var s: Vector2 = g.hud.get_viewport_rect().size
	if g.hud.right_stick.size != Vector2.ZERO:
		err = "el joystick derecho sigue activo en 3.ª persona"
	var a0: float = g.player.aim_dir.angle()
	# 1) dedo libre en la derecha: gira
	var t := InputEventScreenTouch.new()
	t.index = 3
	t.pressed = true
	t.position = Vector2(s.x * 0.75, s.y * 0.35)
	_toque(g, t)
	await get_tree().physics_frame
	var a_mid: float = g.player.aim_dir.angle()
	var dr := InputEventScreenDrag.new()
	dr.index = 3
	dr.position = t.position + Vector2(100, 0)
	dr.relative = Vector2(100, 0)
	_toque(g, dr)
	await get_tree().physics_frame
	var a1: float = g.player.aim_dir.angle()
	if err == "" and absf(angle_difference(a0, a1)) < 0.05:
		err = "arrastrar a la derecha no giró la vista"
	if err == "" and angle_difference(a0, a1) > 0.0:
		err = "arrastrar a la derecha giró hacia la izquierda (%.3f → %.3f → %.3f, sens %.2f)" % [a0, a_mid, a1, Settings.aim_sens_h]
	# arrastrar hacia ARRIBA: apunta arriba (cámara y disparo)
	var dr3 := InputEventScreenDrag.new()
	dr3.index = 3
	dr3.position = t.position + Vector2(0, -120)
	dr3.relative = Vector2(0, -120)
	_toque(g, dr3)
	for i in 30:
		await get_tree().process_frame
	if err == "" and g.player.pitch < deg_to_rad(10.0):
		err = "arrastrar hacia arriba no levantó la mira (pitch %.2f)" % g.player.pitch
	if err == "" and g.player.fire_dir().y < 0.15:
		err = "el disparo no sale hacia arriba: %s" % str(g.player.fire_dir())
	if err == "" and (-g.camera.global_basis.z).y < 0.05:
		err = "la cámara no mira hacia arriba: %s" % str(-g.camera.global_basis.z)
	t.pressed = false
	_toque(g, t)
	await get_tree().physics_frame
	# 2) botón de disparo + arrastre del mismo dedo: dispara y gira
	if err == "":
		var fp: Vector2 = g.hud.ctl_pos("fire") * s
		var t2 := InputEventScreenTouch.new()
		t2.index = 4
		t2.pressed = true
		t2.position = fp
		_toque(g, t2)
		await get_tree().physics_frame
		if not g.hud.hold.fire:
			err = "el botón de disparo no disparó"
		var dr2 := InputEventScreenDrag.new()
		dr2.index = 4
		dr2.position = fp + Vector2(-80, 0)
		dr2.relative = Vector2(-80, 0)
		_toque(g, dr2)
		await get_tree().physics_frame
		if err == "" and absf(angle_difference(a1, g.player.aim_dir.angle())) < 0.05:
			err = "disparando y arrastrando no giró la vista"
		if err == "" and not g.hud.hold.fire:
			err = "al arrastrar dejó de disparar"
		t2.pressed = false
		_toque(g, t2)
		await get_tree().physics_frame
		if err == "" and g.hud.hold.fire:
			err = "soltar el botón no dejó de disparar"
	g.queue_free()
	return err

## Tramo libre de `largo` m desde el inicio del mapa (16 rumbos): [origen en el piso, dirección horizontal] o [] si no hay.
func _linea_libre(g, largo := 7.0) -> Array:
	var o: Vector3 = g.map.start + Vector3(0, 1.3, 0)
	for k in 16:
		var d := Vector3(cos(k * TAU / 16.0), 0.0, sin(k * TAU / 16.0))
		var q := PhysicsRayQueryParameters3D.create(o, o + d * largo, 1)
		if g.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return [g.map.start, d]
	return []

## La partida en el laboratorio (único mapa): colisiones, NPC, cámara táctica, un tiro que mata (sin cámara lenta) y los botones del operador.
func t_mapa() -> String:
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	for i in 12:
		await get_tree().physics_frame
	var err := ""
	if g.map.solids < 100:
		err = "pocas colisiones: %d" % g.map.solids
	if err == "" and g.npcs.size() != g.map.npcs.size():
		err = "NPC: %d de %d" % [g.npcs.size(), g.map.npcs.size()]
	var tramo := _linea_libre(g)
	if err == "" and tramo.is_empty():
		err = "no hay un tramo libre de 7 m desde el inicio"
	if err == "":
		g.controller.set_physics_process(false)
		var npc = g.npcs[0]
		var dl: Vector3 = tramo[1]
		g.player.global_position = tramo[0]
		npc.global_position = tramo[0] + dl * 5.0
		npc.velocity = Vector3.ZERO
		g.player.aim_dir = Vector2(dl.x, -dl.z)
		g.player.pitch = 0.0
		for i in 240:
			await get_tree().physics_frame
			# apunta la boca del arma al pecho, como hace el láser en la partida (el arma va al hombro, 17 cm al costado del cuerpo)
			var al: Vector3 = npc.global_position + Vector3(0, 1.2, 0) - g.player.weapon().muzzle_world()
			g.player.aim_dir = Vector2(al.x, -al.z).normalized()
			g.player.pitch = atan2(al.y, Vector2(al.x, al.z).length())
			g.player.inp.fire = true
			if npc.is_dead():
				break
		if not npc.is_dead():
			err = "el disparo no mató al NPC"
		# muerte de trapo SIN cámara lenta (dueño 22 y 23/12/2026): el juego sigue a velocidad normal, el cuerpo tarda en caer y termina en el piso
		if err == "":
			for i in 10:
				await get_tree().physics_frame
			if Engine.time_scale < 0.99:
				err = "al abatir el juego entró en cámara lenta (time_scale %.2f)" % Engine.time_scale
			elif npc.trapo == null or not npc.trapo.activo:
				err = "al morir no se activó la muerte"
			elif not preload("res://systems/actor/c90_anim_set.gd").DEATHS.any(func(m): return m[0] == npc.ap.assigned_animation):
				err = "al morir no arrancó una animación de muerte (%s)" % npc.ap.assigned_animation
		if err == "":
			for i in 300:
				await get_tree().physics_frame
				await get_tree().process_frame
				if npc.trapo.en_piso_t > 0.5:
					break
			if npc.trapo.en_piso_t <= 0.5:
				err = "el cuerpo no terminó en el piso (cadera a %.2f m)" % (npc.trapo.x[0].y - npc.global_position.y)
	# relevo (dueño 22/12/2026: «algunos vuelven»): el enemigo nuevo entra sólo lejos del jugador y fuera de su vista
	if err == "":
		var cuantos: int = g.npcs.size()
		var sitio: Array = g.map.npcs[0].c
		g.player.global_position = Vector3(float(sitio[0]), float(g.map.npcs[0].get("y", 0.0)), float(sitio[1]) + 2.0)
		g._relevo(g.map.npcs[0])
		if g.npcs.size() != cuantos:
			err = "el relevo apareció al lado del jugador"
	# cámara táctica: al apuntar se acerca al hombro y cierra el campo visual
	if err == "":
		g.player.inp.fire = false
		var f0: float = g.camera.fov
		g._boton("ads")
		for i in 40:
			await get_tree().process_frame
		if g.camera.aim_k < 0.95 or g.camera.fov > f0 - 8.0:
			err = "APUNTAR no puso la cámara en modo apuntar (k %.2f, %.0f° → %.0f°)" % [g.camera.aim_k, f0, g.camera.fov]
		g._boton("ads")
	# botones del operador (TENDERSE / HOMBRO / MOCHILA): el estado cambia y vuelve
	if err == "":
		g.player.inp.fire = false
		if not g.hud.buttons.has("prone") or not g.hud.buttons.has("shoulder") or not g.player.with_pack:
			err = "faltan los botones del operador o la mochila"
	if err == "":
		g._toggle_prone()
		for i in 900:
			await get_tree().physics_frame
			if g.player.posture == "prone":
				break
		if g.player.posture != "prone":
			err = "TENDERSE no llevó al operador a tierra (postura %s)" % g.player.posture
	if err == "":
		g._toggle_prone()
		for i in 900:
			await get_tree().physics_frame
			if g.player.posture == "stand":
				break
		if g.player.posture != "stand":
			err = "PARARSE no lo levantó (postura %s)" % g.player.posture
	if err == "":
		g._toggle_shoulder()
		if not g.player.shoulder_left:
			err = "HOMBRO no cambió la preferencia"
		if err == "":
			err = await _manos_cambiadas(g.player)
		g._toggle_shoulder()
	if err == "":
		g.player.backpack()
		if str(g.player._proc.get("id", "")) != "mochila":
			err = "MOCHILA no empezó la acción"
	g.queue_free()
	return err

## En el hombro izquierdo se tira de zurdo: la mano izquierda en la empuñadura y la derecha en el apoyo, también mientras recarga.
func _manos_cambiadas(p) -> String:
	var d := [0.0, 0.0]
	var mide := func() -> void:
		var e: Vector3 = p.xik.last_weapon_skel * p.xik.weapon_grip_local
		for i in 2:
			d[i] = p.skel.get_bone_global_pose(p.skel.find_bone("mixamorig_" + ["LeftHand", "RightHand"][i])).origin.distance_to(e)
	p.skel.skeleton_updated.connect(mide)
	var err := ""
	for i in 150: await get_tree().physics_frame
	if d[0] > 0.13 or d[1] < 0.16:
		err = "en el hombro izquierdo las manos no cambiaron (a la empuñadura: izquierda %.0f cm, derecha %.0f cm)" % [d[0] * 100.0, d[1] * 100.0]
	var w: Firearm = p.weapon()
	w.mag = 1
	w.reserve = 60
	w.start_reload()
	for i in 30: await get_tree().physics_frame
	if err == "" and (not w.reloading or d[0] > 0.13):
		err = "recargando en el hombro izquierdo, la izquierda soltó la empuñadura (%.0f cm)" % (d[0] * 100.0)
	while w.reloading: await get_tree().physics_frame
	p.skel.skeleton_updated.disconnect(mide)
	return err

func _collision_signature(root: Node) -> Array:
	var out := []
	for n in root.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		var co := cs.get_parent() as CollisionObject3D
		var t := cs.global_transform
		var sh := cs.shape
		var dims := ""
		if sh is BoxShape3D:
			dims = str((sh as BoxShape3D).size.snapped(Vector3.ONE * 0.001))
		elif sh is ConcavePolygonShape3D:
			dims = "faces%d" % (sh as ConcavePolygonShape3D).get_faces().size()
		elif sh is CapsuleShape3D:
			dims = "cap%.3f/%.3f" % [(sh as CapsuleShape3D).radius, (sh as CapsuleShape3D).height]
		elif sh is SphereShape3D:
			dims = "sph%.3f" % (sh as SphereShape3D).radius
		elif sh is CylinderShape3D:
			dims = "cyl%.3f/%.3f" % [(sh as CylinderShape3D).radius, (sh as CylinderShape3D).height]
		out.append("%s %s %s %s L%d M%d" % [sh.get_class(), str(t.origin.snapped(Vector3.ONE * 0.001)),
			str(t.basis.get_euler().snapped(Vector3.ONE * 0.001)), dims, co.collision_layer if co else -1, co.collision_mask if co else -1])
	out.sort()
	return out

## Un rival tapado a medias se dibuja (cabeza por encima de una pared baja, un costado en la esquina); tapado del todo, no; y de cerca siempre.
func t_asoma() -> String:
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	for i in 8:
		await get_tree().physics_frame
	g.set_process(false)
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.global_position = Vector3(0, 81.6, 0)                      # lejos de todo: sólo cuenta la pared de la prueba
	cam.current = true
	var npc = g.npcs[0]
	npc.process_mode = Node.PROCESS_MODE_DISABLED
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	sb.add_child(cs)
	g.add_child(sb)
	var err := ""
	# [qué, distancia del rival, centro de la pared (x, y sobre los pies), tamaño, ¿se dibuja?]
	for c in [["sin pared", 14.0, Vector2(0, 20), Vector2(1, 1), true], ["tapado del todo", 14.0, Vector2(0, 1), Vector2(6, 6), false],
			["pared baja: asoma la cabeza", 14.0, Vector2(0, 0.7), Vector2(6, 1.6), true], ["esquina: asoma el costado izquierdo", 14.0, Vector2(2.85, 1), Vector2(6, 6), true],
			["esquina: asoma el costado derecho", 14.0, Vector2(-2.85, 1), Vector2(6, 6), true], ["pasada la esquina", 14.0, Vector2(2.0, 1), Vector2(6, 6), false],
			["tapado pero al lado", 5.0, Vector2(0, 1), Vector2(6, 6), true]]:
		npc.global_position = Vector3(0, 80, -c[1])
		npc.aim_dir = Vector2(0, 1)
		(cs.shape as BoxShape3D).size = Vector3(c[3].x, c[3].y, 0.2)
		sb.global_position = Vector3(c[2].x, 80.0 + c[2].y, -c[1] + 1.2)
		npc.set_meta("vis_t", -9999)
		npc.visible = false
		for i in 3:
			await get_tree().physics_frame
		g._update_vision()
		if npc.visible != c[4] and err == "":
			err = "%s: %s" % [c[0], "se dibuja" if npc.visible else "no se dibuja"]
	g.queue_free()
	for i in 3:
		await get_tree().process_frame
	return err

## Toques de verdad (por Input, como en el teléfono): tirar y girar con el mismo dedo, con los dos botones de disparo; el segundo se puede mover en el editor; la mira
## con el botón de disparo; la sensibilidad con la mira; el láser; y hacia dónde rota la vista al inclinarse, en las dos vistas.
func _dedo(i: int, p: Vector2, on: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = i
	t.position = get_viewport().get_final_transform() * p
	t.pressed = on
	Input.parse_input_event(t)
	Input.flush_buffered_events()
func _arrastre(i: int, p: Vector2, rel: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = i
	var x := get_viewport().get_final_transform()
	d.position = x * p
	d.relative = x.basis_xform(rel)
	Input.parse_input_event(d)
	Input.flush_buffered_events()
func t_tactil() -> String:
	var opt := preload("res://systems/map/c90_options.gd")
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	var guard := [opt.vista, opt.fire2, opt.fire_mira, opt.sens_mira, Settings.ctl_pos.duplicate(), Settings.laser]
	opt.vista = 1
	opt.fire2 = true
	opt.fire_mira = false
	g.hud.touch_mode = true
	g.hud._layout()
	for n in g.npcs:
		n.queue_free()
	g.npcs.clear()
	for i in 90:
		await get_tree().physics_frame
	var err := ""
	var w: Firearm = g.player.weapon()
	for n in ["fire", "fire2"]:
		var c: Vector2 = g.hud.buttons[n].centro()
		var a0: float = g.player.aim_dir.angle()
		var balas := w.mag
		_dedo(5, c, true)
		for i in 12:
			_arrastre(5, c + Vector2(8 * i, 0), Vector2(8, 0))
			await get_tree().physics_frame
			await get_tree().process_frame
		var giro := rad_to_deg(angle_difference(a0, g.player.aim_dir.angle()))
		if err == "" and w.mag >= balas:
			err = "%s: apretado no dispara (hold %s, balas %d, dueño %s)" % [n, g.hud.hold.fire, w.mag, g.hud._touch_owner]
		if err == "" and giro > -12.0:
			err = "%s: arrastrando el dedo que dispara la vista giró %.1f°" % [n, giro]
		_dedo(5, c, false)
		for i in 20:
			await get_tree().physics_frame
		balas = w.mag
		for i in 20:
			await get_tree().physics_frame
		if err == "" and w.mag != balas:
			err = "%s: sigue tirando después de soltarlo" % n
	# el segundo botón se mueve en el editor y queda donde se lo deja
	var ed := ControlsEditor.new()
	g.hud_layer.add_child(ed)
	await get_tree().process_frame
	ed._elegir("fire2")
	ed._mover(ed.size * Vector2(0.62, 0.40))
	g.hud._layout()
	var qued: Vector2 = g.hud.buttons.fire2.centro() / g.hud.get_viewport_rect().size
	if err == "" and qued.distance_to(Vector2(0.62, 0.40)) > 0.01:
		err = "el segundo botón de disparo no se movió con el editor (%s)" % qued
	opt.fire2 = false
	if err == "" and "fire2" in ed._nombres():
		err = "el editor muestra el segundo botón aunque esté apagado"
	ed.free()
	# mira con el botón de disparo
	opt.fire_mira = true
	var cf: Vector2 = g.hud.buttons.fire.centro()
	_dedo(6, cf, true)
	for i in 25:
		await get_tree().process_frame
	if err == "" and g.camera.aim_k < 0.9:
		err = "con la opción puesta, disparar no levantó la mira (%.2f)" % g.camera.aim_k
	_dedo(6, cf, false)
	for i in 70:
		await get_tree().process_frame
	if err == "" and g.camera.aim_k > 0.1:
		err = "la mira no bajó al soltar el disparo"
	opt.fire_mira = false
	# sensibilidad con la mira
	g._ads = true
	for i in 30:
		await get_tree().process_frame
	var gs := []
	for k in [1.0, 0.5]:
		opt.sens_mira = k
		var a1: float = g.player.aim_dir.angle()
		g.mirar._giro(Vector2(100, 0))
		gs.append(absf(angle_difference(a1, g.player.aim_dir.angle())))
	if err == "" and absf(gs[1] / gs[0] - 0.5) > 0.02:
		err = "la sensibilidad con la mira no hace nada (%s)" % [gs]
	g._ads = false
	var l0: bool = Settings.laser
	g._boton("laser")
	if err == "" and Settings.laser == l0:
		err = "el botón LÁSER no hace nada"
	Settings.laser = l0
	# al inclinarse a un lado la cabeza (y la imagen) cae para ESE lado: el «arriba» de la cámara apunta hacia ahí
	for v in [1, 3]:
		opt.vista = v
		for lado in [-1.0, 1.0]:
			g._lean_val = lado
			for i in 90:
				await get_tree().process_frame
			var der: Vector3 = g.player.aim_world().cross(Vector3.UP).normalized()
			var cae: float = g.camera.global_basis.y.dot(der)
			if err == "" and cae * lado < 0.03:
				err = "vista %d: inclinado a la %s la imagen rota para el otro lado (%.3f)" % [v, "izquierda" if lado < 0.0 else "derecha", cae]
	# 1.ª persona: al enderezarse el arma vuelve al hombro derecho
	opt.vista = 1
	g._lean_val = -1.0
	for i in 60:
		await get_tree().process_frame
	g._lean_val = 0.0
	for i in 60:
		await get_tree().process_frame
	if err == "" and g.player._izq:
		err = "1.ª persona: enderezado, el arma quedó en el hombro izquierdo"
	opt.vista = guard[0]; opt.fire2 = guard[1]; opt.fire_mira = guard[2]; opt.sens_mira = guard[3]
	Settings.ctl_pos = guard[4]; Settings.laser = guard[5]
	Settings.save_settings()
	opt.save()
	g.queue_free()
	for i in 3:
		await get_tree().process_frame
	return err

## Todos contra todos: con el jugador quieto, el mismo rival cae y vuelve muchas veces. Nunca en el mismo lugar, nunca a la vista, nunca al lado; y recién aparecido no recibe daño.
func t_reaparecer() -> String:
	var g = load("res://systems/core/c90_game.gd").new()
	g.map_script = preload("res://systems/map/mapa_horneado.gd")
	g.map_id = "contenedores"
	g.map_estilo = "mapa"
	g.modo = "todos"
	g.modo_n = 3
	add_child(g)
	for i in 8:
		await get_tree().physics_frame
	var p = g.partida
	p.set_process(false)
	p.set_physics_process(false)
	p._rng.seed = int(OS.get_environment("SEMILLA")) if OS.has_environment("SEMILLA") else 7
	seed(p._rng.seed)
	var err := ""
	var b = p.gente[1]
	var ant: Array = []
	var vistos := 0
	var cerca := 0
	for i in 24:
		p.transcurrido += 4.0
		p.ap.cayo(b, b.pos())
		for o in p.gente:                                      # los demás no son estatuas: en lo que dura la vuelta caminan unos metros
			var c: PackedVector3Array = p.nav.camino(o.pos(), p.ap.sitios[randi() % p.ap.sitios.size()].p)
			if o != b and not c.is_empty():
				o.a.global_position = c[mini(18, c.size() - 1)]
		b.vivo = false
		b.reaparece_t = 3.0
		var pasos := 0
		while not b.vivo and pasos < 300:                      # igual que jugando: cuadro a cuadro, con el lugar pensado antes y esperando un ratito si todo está a la vista
			pasos += 1
			p.transcurrido += 1.0 / 30.0
			p.ap.tic(1.0 / 30.0)
			p._volver_los_que_tocan(1.0 / 30.0)
		var q: Vector3 = b.pos()
		if err == "" and pasos > 190:
			err = "tardó %.1f s en volver y tenía que tardar 3 (6 como mucho)" % (pasos / 30.0)
		for u in ant.slice(-2):
			if err == "" and u.distance_to(q) < 5.0:
				err = "volvió a %.1f m de donde había aparecido recién (vuelta %d)" % [u.distance_to(q), i]
		ant.append(q)
		if p.ap._lo_ven(b, q + Vector3(0, 1.3, 0)) > 0.0:
			vistos += 1
			if OS.has_environment("SEMILLA"):
				print("      visto en ", q, " por ", p.rivales(b).filter(func(o): return o.a and p.espacio().intersect_ray(PhysicsRayQueryParameters3D.create(o.pos() + Vector3(0, 1.55, 0), q + Vector3(0, 1.3, 0), 1 | 16)).is_empty()).map(func(o): return "%s a %.0f m" % [o.nombre, o.pos().distance_to(q)]))
		cerca += 1 if q.distance_to(p.yo.pos()) < 8.0 else 0
		b.a.global_position = q
	var difs := {}
	for q in ant:
		difs[Vector2i(roundi(q.x / 5.0), roundi(q.z / 5.0))] = true
	print("      24 vueltas: %d lugares distintos, %d a la vista de alguien, %d a menos de 8 m" % [difs.size(), vistos, cerca])
	if err == "" and (difs.size() < 6 or vistos > 2 or cerca > 2):          # (con el reparto de la 0.96: 1 solo lugar, 22 a la vista)
		err = "reaparece mal repartido"
	var info := {"type": "bullet", "damage": 40.0, "zone": "torso", "dir": Vector3.FORWARD, "point": b.a.global_position + Vector3.UP, "shooter": g.player}
	b.a.revivir(ant[-1])
	b.a.take_damage(info.duplicate())
	if err == "" and b.a.health < b.a.max_health:
		err = "recién aparecido recibió daño"
	b.a.protegido = 0.0
	b.a.take_damage(info.duplicate())
	if err == "" and b.a.health >= b.a.max_health:
		err = "pasada la protección no recibe daño"
	g.queue_free()
	for i in 3:
		await get_tree().process_frame
	return err

## Ráfagas largas con el tiroteo de todos encima: cada bala suena y nadie corta los tiros del jugador. Todas las armas tienen su sonido.
func t_sonido() -> String:
	var son := preload("res://systems/audio/c90_sonidos.gd")
	if not son.hay():
		return "falta el paquete de sonidos"
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	for i in 60:
		await get_tree().physics_frame
	var err := ""
	for id in Firearm.all_stats():
		var w := Firearm.create(id)
		if (son._lista.get(son.familia(w), []) as Array).size() < 2:
			err = "%s no tiene disparo propio (%s)" % [id, son.familia(w)]
		w.free()
	for n in ["casing", "impact_concrete", "rec_saca", "rec_p_mete", "paso_ceramica_corre_0", "bv_dry_fire", "amb_mar", "explosion"]:
		if err == "" and not str((Sfx._variants(n)[0] as AudioStream).resource_path).begins_with(son.DIR):
			err = "«%s» sigue siendo el sonido viejo" % n
	var antes: int = Sfx._i3
	for i in 60:
		son.disparo(g.player, g.player.weapon(), g.player.global_position, true)
		for n in g.npcs:
			son.disparo(n, n.weapon() if n.weapon() else g.player.weapon(), n.global_position)
		await get_tree().process_frame
	if err == "" and Sfx._i3 != antes:
		err = "los disparos siguen pasando por la rueda común"
	var propia: AudioStreamPlayer = null
	for c in son.yo.get_children():
		if c is AudioStreamPlayer:
			propia = c
	if err == "" and (propia == null or propia.max_polyphony < 8 or not propia.playing):
		err = "la voz del arma propia no suena"
	g.queue_free()
	for i in 3:
		await get_tree().process_frame
	return err

## Las dos vistas (1.ª persona con brazos propios, 3.ª con el cuerpo entero), la muerte vista desde afuera, el reaparecer, y la postura en espejo: al inclinarse a
## la izquierda pasa adelante el otro pie y el fusil cambia de hombro; al enderezarse vuelve.
func t_vista() -> String:
	var opt := preload("res://systems/map/c90_options.gd")
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	var antes: int = opt.vista                         # (la partida lee las opciones guardadas al empezar)
	opt.vista = 1
	for i in 12:
		await get_tree().process_frame
	g.controller.set_physics_process(false)
	for n in g.npcs:
		n.queue_free()
	g.npcs.clear()
	var err := ""
	var cuerpo := func() -> bool: return g.player.model.is_visible_in_tree()
	if not g.brazos.activo or not g.brazos.visible or cuerpo.call():
		err = "1.ª persona: brazos %s, cuerpo %s" % [g.brazos.visible, cuerpo.call()]
	if err == "" and g.camera.global_position.distance_to(g.player.global_position + Vector3.UP * 1.62) > 0.15:
		err = "1.ª persona: la cámara no está en los ojos (%s)" % (g.camera.global_position - g.player.global_position)
	if err == "":
		var w: Firearm = g.player.weapon()
		var balas := w.mag
		for i in 150:                                  # (recién aparecido, primero levanta el arma)
			g.player.inp.fire = i % 6 < 3
			await get_tree().physics_frame
			if w.mag < balas:
				break
		g.player.inp.fire = false
		if w.mag >= balas:
			err = "1.ª persona: no dispara (%d balas, seguro %s)" % [w.mag, w.get("safety")]
	if err == "":
		g._boton("vista")
		for i in 60:                                   # (la cámara sale de los ojos de a poco: mientras está pegada, el cuerpo no se dibuja)
			await get_tree().process_frame
		if g.brazos.visible or not cuerpo.call():
			err = "3.ª persona: brazos %s, cuerpo %s" % [g.brazos.visible, cuerpo.call()]
	# postura en espejo
	if err == "":
		var pie := func() -> float:                    # cuánto está el pie derecho más adelante que el izquierdo
			var sk: Skeleton3D = g.player.skel
			return pies_en[0].dot(g.player.aim_world()) - pies_en[1].dot(g.player.aim_world()) if sk else 0.0
		g.player.skel.skeleton_updated.connect(func() -> void:
			var sk: Skeleton3D = g.player.skel
			for i in 2:
				pies_en[i] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(["mixamorig_RightFoot", "mixamorig_LeftFoot"][i])).origin)
		for i in 60:
			await get_tree().physics_frame
		var recto: float = pie.call()
		g._lean_val = -1.0
		for i in 60:
			await get_tree().physics_frame
		var izq: float = pie.call()
		var hombro: float = g.player._sh
		g._lean_val = 0.0
		for i in 60:
			await get_tree().physics_frame
		if recto > -0.12 or absf(izq + recto) > 0.03 or hombro < 0.95 or absf(float(pie.call()) - recto) > 0.03 or g.player._sh > 0.05:
			err = "postura en espejo: pie derecho %.2f m recto, %.2f a la izquierda, %.2f al volver; hombro %.2f" % [recto, izq, pie.call(), hombro]
	# morir en 1.ª persona se ve desde afuera; al reaparecer vuelven los brazos
	if err == "":
		opt.vista = 1
		for i in 4:
			await get_tree().process_frame
		g.player.take_damage({"type": "bullet", "kind": "bullet", "zone": "head", "bone": "mixamorig_Head", "damage": 9999.0, "dir": Vector3.RIGHT, "point": g.player.global_position + Vector3.UP * 1.6, "penetration": 2.0, "normal": Vector3.LEFT})
		for i in 10:
			await get_tree().process_frame
		if not g.player.is_dead() or g.brazos.visible or not cuerpo.call():
			err = "al morir: muerto %s, brazos %s, cuerpo %s" % [g.player.is_dead(), g.brazos.visible, cuerpo.call()]
	if err == "":
		g._respawn_player()
		for i in 10:
			await get_tree().process_frame
		if g.player.is_dead() or not g.brazos.visible or cuerpo.call():
			err = "al reaparecer: brazos %s, cuerpo %s" % [g.brazos.visible, cuerpo.call()]
	opt.vista = antes
	opt.save()                                    # el botón VISTA la guarda: se deja como estaba
	g.queue_free()
	for i in 3:
		await get_tree().process_frame
	return err
var pies_en: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

func t_velocidad() -> String:
	if Actor.speed_for(0.08) != 0.0:
		return "zona muerta"
	var prev := 0.0
	for i in range(2, 21):
		var v := Actor.speed_for(i / 20.0)
		if v < prev:
			return "no es progresiva en %.2f" % (i / 20.0)
		prev = v
	if Actor.speed_for(0.3) > 1.3:
		return "inclinación chica no es sigilo"
	if Actor.speed_for(1.0) < 5.0:
		return "inclinación máxima no llega a velocidad máxima"
	return ""

func t_settings() -> String:
	var keep := Settings.quality_preset
	Settings.preset(0)
	if Settings.particles != 0 or Settings.shadows != 0 or Settings.lights != 0 or Settings.xray != 1:
		return "preset BAJA no baja todo"
	Settings.set_value("particles", 2)
	if Settings.quality_preset != 3:
		return "un cambio suelto no pasa a Personalizada"
	Settings.preset(2)
	if Settings.quality_preset != 2:
		return "preset ALTA"
	Settings.preset(clampi(keep, 0, 2))
	return ""

## Lo que se elige y lo que no: de fábrica viene encendido lo que ayuda, una configuración vieja se pone al día una sola vez y lo que apague el jugador queda apagado.
func t_opciones() -> String:
	var o = load("res://systems/map/c90_options.gd")
	var antes := FileAccess.get_file_as_bytes(o.PATH) if FileAccess.file_exists(o.PATH) else PackedByteArray()
	var err := ""
	o.reset()
	if not o.fire2 or not o.fire_mira or not o.leyendas:
		err = "de fábrica tienen que venir encendidos el segundo disparo, la mira al disparar y los nombres"
	var cf := ConfigFile.new()                      # configuración de la 0.97: todo apagado y la cámara movida
	var viejo := {"ver": 2, "fire2": false, "fire_mira": false, "dist_3p": 4.4, "vel": 3.5, "estilo": 0, "fov_1p": 70.0}
	for k in viejo:
		cf.set_value("c90", k, viejo[k])
	cf.save(o.PATH)
	Settings.camera_shake = 0.0
	o._loaded = false
	o.load_opts()
	if err == "" and not (o.fire2 and o.fire_mira):
		err = "la configuración vieja no encendió las ayudas"
	if err == "" and (o.dist_3p != 2.4 or o.vel != 1.7 or o.estilo != 1 or Settings.camera_shake != 1.0):
		err = "un valor que ya no se elige quedó como lo había dejado la versión vieja"
	if err == "" and o.fov_1p != 70.0:
		err = "se perdió el campo visual que eligió el jugador"
	o.fire2 = false                                 # y si después lo apaga, queda apagado
	o.save()
	o.fire2 = true
	o._loaded = false
	o.load_opts()
	if err == "" and o.fire2:
		err = "el jugador apagó el segundo disparo y volvió solo"
	o.reset()
	if antes.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(o.PATH))
	else:
		FileAccess.open(o.PATH, FileAccess.WRITE).store_buffer(antes)
	return err

## La muerte que corresponde al tiro, y que todas existan en la biblioteca.
func t_muertes() -> String:
	var SET = load("res://systems/actor/c90_anim_set.gd")
	var lib: AnimationLibrary = load("res://assets/anims/player_anims.res")
	for m in SET.DEATHS:
		if not lib.has_animation(m[0]):
			return "falta el clip %s" % m[0]
		if float(m[5]) <= float(m[4]) or float(m[5]) >= lib.get_animation(m[0]).length:
			return "tiempos mal en %s" % m[0]
	for c in [[180.0, "pie", "", 100.0, 181.0, "de frente cae para atrás"], [0.0, "pie", "", 0.0, 80.0, "de atrás cae para adelante"], [90.0, "pie", "", 20.0, 170.0, "de izquierda cae a la derecha"],
			[-90.0, "pie", "", -170.0, -20.0, "de derecha cae a la izquierda"]]:
		var vistas := {}
		for k in 60:
			var m: Array = SET.pick_death(c[0], c[1], c[2])
			vistas[m[0]] = true
			var g2 := absf(float(m[1])) if c[0] in [0.0, 180.0] else float(m[1])
			if g2 < c[3] or g2 > c[4]:
				return "%s: salió %s (%d°)" % [c[5], m[0], m[1]]
		if vistas.size() < 2:
			return "%s: siempre la misma" % c[5]
	for c in ["vientre", "cabeza", "explosion"]:
		for p in ["pie", "agachado", "tendido", "corre"]:
			var m: Array = SET.pick_death(180.0, p, c)
			var tg: Array = m[2]
			if not (tg.has(p) or tg.has(p + "_v")):
				return "%s %s: salió %s" % [p, c, m[0]]
			if p == "pie" and not tg.has(c):
				return "%s: salió %s, que no es de %s" % [c, m[0], c]
	return ""

func t_inventario() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var items := Inventory.roll("crate_metal", 0, rng)
	if items.size() != 3:
		return "tiradas de botín"
	for it in items:
		if Inventory.def(it[0]).is_empty():
			return "objeto sin definición: %s" % it[0]
	var inv := Inventory.new()
	inv.add("cash", 2)
	if inv.total_value() != 2 * int(Inventory.def("cash").value):
		return "valor del inventario"
	return ""

# ---------------------------------------------------------------- con partida

func _game_tests(filt: String) -> void:
	g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	bal = Ballistics.new()
	add_child(bal)
	await _wait_phys(20)
	g.controller.set_physics_process(false)
	for e in g.npcs:
		for c in e.get_children():
			if c is BotBrain:
				c.set_physics_process(false)
	var p = g.player
	p.max_health = 1000.0
	p.health = 1000.0
	for t in ["apuntado", "consumibles", "carga", "deposito", "dos_largas", "acomodo", "flujo", "balistica", "granada", "desmembrar", "cierre", "economia"]:
		if filt != "" and not t.contains(filt):
			continue
		p.inp = ActorInput.new()
		p.state = Actor.State.GROUND
		p._cap.disabled = false
		p.velocity = Vector3.ZERO
		p._action_anim = ""
		p._proc = {}
		p._task = Callable()
		p.stunned = 0.0
		if g.get("bullet_time") != null:
			g.bullet_time.skip()
		TimeFx.end_slowmo()
		Engine.time_scale = 1.0
		await _wait_phys(2)
		p._thrown = false
		p._bad_fall = false
		p.health = 1000.0
		p.injuries = p.HERIDAS.new()
		var err: String = await call("g_" + t, p)
		_report(t, err)

func _place(p: Actor, pos: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	await _wait_phys(6)

func g_apuntado(p: Actor) -> String:
	await _place(p, Vector3(5, 0.05, 0))
	p.aim_dir = Vector2(1, 0.3).normalized()
	var keep := p.aim_dir
	var x0 := p.global_position.x
	p.inp.move = Vector2(-0.7, 0)
	await _wait_phys(60)
	p.inp.move = Vector2.ZERO
	if p.aim_dir.distance_to(keep) > 0.001:
		return "el movimiento cambió el apuntado"
	if p.facing != 1.0:
		return "el cuerpo no mira hacia donde apunta"
	var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]       # el pecho y las manos, para el lado del fusil (nunca los brazos para atrás)
	var i := sk.find_bone("mixamorig_Spine2")
	var giro := (sk.global_transform * sk.get_bone_global_pose(i)).basis.orthonormalized() * (sk.global_basis * sk.get_bone_global_rest(i).basis).orthonormalized().inverse()
	var hombros := sk.get_bone_global_rest(sk.find_bone("mixamorig_LeftArm")).origin - sk.get_bone_global_rest(sk.find_bone("mixamorig_RightArm")).origin
	var pecho := giro * (sk.global_basis * hombros).cross(Vector3.UP).normalized()
	if pecho.x < 0.25:
		return "el pecho no mira hacia donde apunta (%.2f)" % pecho.x
	for m in ["RightHand", "LeftHand"]:
		var d := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_" + m)).origin - sk.global_transform * sk.get_bone_global_pose(i).origin
		if d.dot(pecho) < 0.05:
			return "los brazos van para atrás (%s a %.2f m del pecho)" % [m, d.dot(pecho)]
	if x0 - p.global_position.x < 0.35:                         # contra lo que se movió: el lugar de partida cambia unos centímetros (la pared lo acomoda)
		return "no retrocedió (%.2f m)" % (x0 - p.global_position.x)
	return ""

func g_balistica(p: Actor) -> String:
	var b = bal
	var pred = b.predict(Vector3(2, 1.5, 0), Vector3(30, 0, 0), 0.0, [], 3.0)
	if pred.is_empty():
		return "la predicción no encontró la pared"
	if (pred.point as Vector3).y >= 1.5:
		return "sin caída por gravedad"
	var e: Actor = g.npcs[0]
	var h0 := e.health
	var tramo := _linea_libre(g)
	if tramo.is_empty():
		return "no hay un tramo libre de 7 m desde el inicio"
	var dl: Vector3 = tramo[1]
	await _place(p, tramo[0])
	e.global_position = tramo[0] + dl * 6.0
	e.velocity = Vector3.ZERO
	await _wait_phys(6)
	p.aim_dir = Vector2(dl.x, -dl.z)
	p.pitch = -0.04                     # al pecho: parejo, a 6 m, pasa por el cuello
	Settings.bullet_time = 0
	await _wait_phys(10)
	for _try in 4:                      # la dispersión del arma puede hacer fallar un disparo suelto: hasta 4 intentos
		p.inp.fire = true
		await _wait_phys(3)
		p.inp.fire = false
		await _wait_phys(30)
		if e.health < h0:
			break
	Settings.bullet_time = 1
	if e.health >= h0:
		return "el disparo no hizo daño (4 intentos)"
	if not e.last_hit_info.has("injuries"):
		return "sin lesiones calculadas"
	# alcance máximo: la bala desaparece a 2× el alcance del arma (sin chocar con nada)
	var hits0 := int(b.stats.hits)
	var org := Vector3.INF
	var dir := Vector3.RIGHT
	for cx in [10.0, 30.0, 50.0, 70.0, 90.0]:
		for cy in [1.6, 6.5, 11.5]:
			for dd in [Vector3.RIGHT, Vector3.LEFT]:
				if org == Vector3.INF and b.predict(Vector3(cx, cy, 0), dd * 120.0, 0.0, [], 0.5).is_empty():
					org = Vector3(cx, cy, 0)
					dir = dd
	if org == Vector3.INF:
		return "no hay un tramo libre de 60 m para probar el alcance"
	var idx = b.fire(org, dir, 120.0, 10.0, p, [], {"range": 5.0})
	var idx2 = b.fire(org, dir, 120.0, 10.0, p, [], {})          # sin alcance: sólo la vida máxima
	await _wait_phys(30)                                                                    # 0,5 s = 60 m a 120 m/s
	if int(b.stats.hits) != hits0:
		return "prueba de alcance mal planteada: la bala chocó con algo"
	if b.is_alive(idx):
		return "la bala con alcance 5 m siguió viva pasados 10 m"
	if not b.is_alive(idx2):
		return "la bala sin alcance declarado murió antes de tiempo"
	return ""

## Desmembramiento: sólo en cuerpos muertos (o que mueren con el tiro); el miembro suelto existe y el muñón se achica.
func g_desmembrar(p: Actor) -> String:
	var e: Actor = null
	for c in g.npcs:
		if is_instance_valid(c) and not (c as Actor).is_dead():
			e = c
			break
	if e == null:
		return "no quedan enemigos vivos para la prueba"
	await _place(p, Vector3(50, 0.05, 0))
	e.global_position = Vector3(56, 0.05, 0)
	e.velocity = Vector3.ZERO
	await _wait_phys(6)
	# vivo: un tiro al antebrazo NO arranca nada
	e.max_health = 5000.0
	e.health = 5000.0
	for k in 4:
		e.take_damage({"damage": 30.0, "type": "bullet", "zone": "arm", "bone": "mixamorig_LeftForeArm", "point": e.global_position + Vector3(0, 1.2, 0), "dir": Vector3(1, 0, 0), "shooter": p})
	if not e.severed.is_empty():
		return "se desmembró un cuerpo que seguía vivo"
	e.health = 1.0
	e.take_damage({"damage": 90.0, "type": "bullet", "zone": "head", "bone": "mixamorig_Head", "point": e.global_position + Vector3(0, 1.6, 0), "dir": Vector3(1, 0, 0), "shooter": p})
	if not e.is_dead():
		return "el enemigo no murió"
	for k in 3:
		e.take_damage({"damage": 40.0, "type": "bullet", "zone": "arm", "bone": "mixamorig_LeftForeArm", "point": e.global_position + Vector3(0, 0.3, 0), "dir": Vector3(1, 0, 0), "shooter": p})
	await _wait_phys(10)
	if e.severed.is_empty():
		return "el cuerpo muerto no perdió el antebrazo"
	var limbs := 0
	for n in e.get_parent().get_children():
		if n is Limb:
			limbs += 1
	if limbs == 0:
		return "no apareció el miembro suelto"
	return ""

func g_granada(p: Actor) -> String:
	var e: Actor = g.npcs[1]
	await _place(p, Vector3(44, 0.05, 0))
	e.global_position = Vector3(53, 0.05, 0)
	await _wait_phys(4)
	var h0 := e.health
	var gr := Grenade.spawn(g, "frag", Vector3(52.6, 0.4, 0), Vector3(0, 0, 0), p)
	gr.fuse = 0.4
	await _wait_phys(60)
	if e.health >= h0 and not e.is_dead():
		return "la explosión no dañó"
	return ""

func g_consumibles(p: Actor) -> String:
	await _place(p, Vector3(4.0, 0.05, 0))
	p.inventory.items.clear()
	p.injuries.bleeds = [{"rate": 1.0, "treat": "surgical", "text": "hígado", "src": null}, {"rate": 0.5, "treat": "bandage", "text": "músculos", "src": null}]
	p.inventory.add("medkit")
	p.inventory.add("surgical_kit")
	p.inventory.add("inj_life")
	p.inventory.add("inj_adrenaline")
	p.health = 40.0
	# botiquín: corta lo común, no el órgano
	p.injuries.treat("medkit")
	if p.injuries.bleeds.size() != 1 or str(p.injuries.bleeds[0].treat) != "surgical":
		return "el botiquín debía dejar sólo la hemorragia del órgano"
	if p.injuries.zones().is_empty() or p.injuries.zones()[0].item != "surgical_kit":
		return "la zona del órgano debía pedir kit quirúrgico"
	p.injuries.treat("surgical")
	if not p.injuries.bleeds.is_empty():
		return "el kit quirúrgico no detuvo el órgano"
	if not p.use_medical("inj_life"):
		return "no se pudo usar la inyección de vida"
	await _wait_phys(120)
	if p.health < 85.0:
		return "la inyección de vida no curó (%.0f)" % p.health
	if not p.use_medical("inj_adrenaline"):
		return "no se pudo usar la adrenalina"
	await _wait_phys(90)
	if p.boost_t < 5.0:
		return "la adrenalina no dio velocidad (%.1f)" % p.boost_t
	return ""

func g_carga(p: Actor) -> String:
	# Espacios = suma de lo que dan chaleco, cinturón y mochila vestidos; munición 100 por espacio; vendas 3 por espacio
	var cap := Profile.slots_total()
	if cap != Profile.slots_of("vest") + Profile.slots_of("belt") + Profile.slots_of("pack") or cap < 1:
		return "capacidad mal sumada (%d)" % cap
	p.inventory.items.clear()
	var base := Carry.used(p)
	if Carry.stack_of("bandage") != 3 or Carry.stack_of("inj_life") != 2 or Carry.stack_of("medkit") != 1:
		return "tamaño de apilado incorrecto"
	p.inventory.add("bandage", 4)                 # 2 espacios (3 + 1)
	if Carry.used(p) != base + 2:
		return "4 vendas debían ocupar 2 espacios (%d)" % (Carry.used(p) - base)
	var left := Carry.free_slots(p)
	var fit := Carry.room_for(p, "medkit", 99)
	if fit != left:
		return "cupo de botiquines %d, esperaba %d" % [fit, left]
	var msg := Inventory.apply_pickup(p, "medkit", left + 3)
	if Inventory.last_left != 3 or Carry.free_slots(p) != 0:
		return "sobrante %d (esperaba 3) libres %d: %s" % [Inventory.last_left, Carry.free_slots(p), msg]
	p.inventory.items.clear()
	return ""

func g_deposito(p: Actor) -> String:
	Profile.reset()
	# reglas: depósito limitado, equipar/desequipar, espacios de contenedor, ida y vuelta, protección
	if Profile.stash_cap != 30 or Profile.slots_total() != 26:
		return "estado inicial: celdas %d espacios %d (esperaba 30 y 26)" % [Profile.stash_cap, Profile.slots_total()]
	Profile.credits = 99999
	Profile.xp = 100000                     # el equipo de nivel alto pide nivel de jugador (Progression.gear_min_level)
	if not Profile.buy_gear("vest_2") or Profile.gear.size() != 1:
		return "no se compró el chaleco"
	var base := Profile.stash_used()
	if not Profile.wear(0):
		return "no se vistió el chaleco nuevo"
	if Profile.slots_of("vest") != 8 or Profile.gear.size() != 1 or str(Profile.gear[0].id) != "vest_1":
		return "el chaleco anterior debía volver al depósito"
	# munición y consumibles del depósito → contenedor y de vuelta
	Profile.supplies["medkit"] = 2
	var cells0 := Profile.stash_used()
	if Profile.put("vest", 0, "medkit", 2) != 1:       # un botiquín por espacio
		return "un espacio guarda 1 botiquín"
	if Profile.put("vest", 1, "medkit", 1) != 1 or Profile.supplies.has("medkit"):
		return "el segundo botiquín no pasó al otro espacio"
	if Profile.put("vest", 2, "ammo:45acp_std", 50) != 50 or int(Profile.ammo["45acp_std"]) != 46:
		return "munición mal movida (%s)" % str(Profile.ammo.get("45acp_std"))
	if not Profile.take("vest", 0) or int(Profile.supplies.get("medkit", 0)) != 1:
		return "sacar un espacio debía devolverlo al depósito"
	# al cambiar el chaleco, lo guardado vuelve al depósito
	Profile.gear.append(Gear.piece("vest_3"))
	if not Profile.wear(Profile.gear.size() - 1):
		return "no se cambió de chaleco"
	if Profile.contents["vest"].any(func(e): return e is Dictionary):
		return "el chaleco nuevo debía estar vacío"
	if int(Profile.ammo["45acp_std"]) != 96 or int(Profile.supplies.get("medkit", 0)) != 2:
		return "lo guardado no volvió al depósito (%s / %s)" % [str(Profile.ammo.get("45acp_std")), str(Profile.supplies.get("medkit"))]
	# depósito lleno no admite compras
	Profile.stash_cap = Profile.stash_used()
	if Profile.can_buy_gear("helmet_1"):
		return "con el depósito lleno no se debía poder comprar"
	Profile.stash_cap = 30
	# protección: casco frena el daño a la cabeza y gasta vida útil
	Profile.gear.append(Gear.piece("helmet_1"))
	if not Profile.wear(Profile.gear.size() - 1):
		return "no se vistió el casco"
	p.armor = {"helmet": Profile.worn["helmet"], "vest": Profile.worn["vest"]}
	var before := float(Profile.worn["helmet"].dur)
	var blocked := p._armor_absorb("head", 40.0, {})
	if blocked < 20.0 or float(Profile.worn["helmet"].dur) >= before:
		return "el casco nivel 2 debía frenar el tiro y gastarse (frenó %.1f de 40)" % blocked
	Profile.worn["helmet"].dur = 0.0
	if p._armor_absorb("head", 40.0, {}) > 0.0:
		return "un casco destruido no debe proteger"
	var std := p._armor_absorb("torso", 40.0, {"damage": 40.0, "shooter": p})
	var ap := p._armor_absorb("torso", 40.0, {"damage": 40.0, "shooter": p, "penetration": 2.6, "ammo_fx": {"type": "ap", "pen": 2.6}})
	if ap >= std * 0.5:
		return "la munición perforante debía pasar mucho más que la común (frenó %.1f y %.1f)" % [ap, std]
	Profile.reset()
	return ""

func g_acomodo(p: Actor) -> String:
	Profile.reset()
	p.inventory.items.clear()
	p.layout = {}
	p.grenades = {"frag": 2}
	p.mines = 0
	p.inventory.add("inj_life", 2)
	p.inventory.add("bandage", 3)
	p.inventory.add("hard_drive", 1)
	Carry.sync_layout(p)
	var q := Carry.quick_slots(p)
	var ids: Array = q.filter(func(e): return e is Dictionary).map(func(e): return str(e.id))
	if not ("inj_life" in ids and "bandage" in ids and "g_frag" in ids):
		return "los consumibles debían ir al cinturón/chaleco: %s" % str(ids)
	var in_pack := false
	for e in p.layout["pack"]:
		if e is Dictionary and str(e.id) == "hard_drive":
			in_pack = true
	if not in_pack:
		return "el botín debía ir a la mochila"
	# mover un espacio de la mochila al cinturón y tirarlo
	var idx := -1
	for i in p.layout["pack"].size():
		if p.layout["pack"][i] is Dictionary:
			idx = i
	var tgt := -1
	for i in p.layout["belt"].size():
		if p.layout["belt"][i] == null:
			tgt = i
	if tgt >= 0 and not Carry.layout_move(p, "pack", idx, "belt", tgt):
		return "no se pudo mover entre contenedores"
	var before := p.inventory.count("inj_life")
	var kind := "belt"
	var slot := -1
	for k in ["belt", "vest", "pack"]:
		for i in p.layout[k].size():
			var e = p.layout[k][i]
			if e is Dictionary and str(e.id) == "inj_life":
				kind = k
				slot = i
	if Carry.discard(p, kind, slot) == "" or p.inventory.count("inj_life") != before - 2:
		return "tirar el espacio debía sacar las 2 inyecciones (quedan %d)" % p.inventory.count("inj_life")
	Carry.sync_layout(p)
	for k in ["belt", "vest", "pack"]:
		for e in p.layout[k]:
			if e is Dictionary and str(e.id) == "inj_life":
				return "lo tirado seguía en el acomodo"
	p.inventory.items.clear()
	p.grenades = {"frag": 2, "smoke": 1}
	Profile.reset()
	return ""

func g_dos_largas(p: Actor) -> String:
	# segunda arma larga: va a la espalda (otro costado de la mochila); con las dos ocupadas, la nueva reemplaza a la que no está en la mano
	p.give_weapon("primary", "m4a1")
	p.pack_id = "pack_2"
	p.equip("primary")
	Inventory.apply_pickup(p, "w_shotgun_1", 1)
	if not p.weapons.has("back") or (p.weapons["back"] as Firearm).id != "shotgun_1":
		return "la segunda arma larga debía ir a la espalda (%s)" % str(p.weapons.keys())
	p.equip("primary")
	var root := p.skel.get_node_or_null("BackGear")
	var hb := root.get_node_or_null("Hang_back") as Node3D
	if hb == null or not hb.visible or (root.get_node_or_null("Hang_primary") != null and (root.get_node("Hang_primary") as Node3D).visible):
		return "con el fusil en la mano debía colgar sólo la escopeta (del otro costado)"
	p.equip("fists")
	if not (root.get_node("Hang_primary") as Node3D).visible or not (root.get_node("Hang_back") as Node3D).visible:
		return "con las manos libres deben colgar las dos armas largas, una de cada lado"
	# cambiar de arma larga con el botón de la raid recorre principal → espalda → pistola
	p.give_weapon("secondary", "m1911")
	p.equip("primary")
	p.cycle_weapon()
	if p.current != "back":
		return "cambiar de arma debía pasar a la escopeta de la espalda (%s)" % p.current
	# las armas largas NO van a la mochila: con los dos costados ocupados no se puede levantar otra
	var msg := Inventory.apply_pickup(p, "w_shotgun_2", 1)
	if Inventory.last_left != 1 or (p.weapons["primary"] as Firearm).id != "m4a1" or p.inventory.count("w_shotgun_2") != 0 or p.inventory.count("w_m4a1") != 0:
		return "con las dos largas ocupadas no debía levantar otra ni guardarla en la mochila (%s)" % msg
	# una pistola de repuesto sí va a la mochila, y se puede cambiar por la que tiene
	Inventory.apply_pickup(p, "w_pistol_1", 1)
	if p.inventory.count("w_pistol_1") != 1 or (p.weapons["secondary"] as Firearm).id != "m1911":
		return "la pistola de repuesto debía quedar en la mochila (%d)" % p.inventory.count("w_pistol_1")
	# soltar un arma la deja en el piso y libera el costado
	Carry.drop_weapon(p, "back")
	if p.weapons.has("back"):
		return "soltar el arma de la espalda debía liberar el puesto"
	Inventory.apply_pickup(p, "w_shotgun_2", 1)
	if not p.weapons.has("back") or (p.weapons["back"] as Firearm).id != "shotgun_2":
		return "con el puesto libre la nueva arma larga debía ir a la espalda"
	p.inventory.items.clear()
	return ""

func g_flujo(p: Actor) -> String:
	# Recorrido completo del depósito a la partida y vuelta: nada se pierde ni se inventa
	Profile.reset()
	Profile.contents = {"vest": [], "belt": [], "pack": []}     # (reset ya carga los contenedores: se vacían para medir desde cero)
	Profile._fit_contents()
	Profile.credits = 10000
	Profile.supplies = {"bandage": 4, "medkit": 2, "inj_life": 2, "g_frag": 3}
	Profile.ammo = {"556_std": 150, "45acp_std": 40}
	Profile.auto_fill()
	var before_supplies := {}
	var carried_ammo := 0
	for k in ["vest", "belt", "pack"]:
		for e in Profile.contents[k]:
			if e is Dictionary:
				if str(e.id).begins_with("ammo:"):
					carried_ammo += int(e.n)
				else:
					before_supplies[str(e.id)] = int(before_supplies.get(str(e.id), 0)) + int(e.n)
	if carried_ammo <= 0 or before_supplies.is_empty():
		return "el equipo automático no cargó nada"
	var stash_ammo := int(Profile.ammo.get("556_std", 0)) + int(Profile.ammo.get("45acp_std", 0))
	p.inventory.items.clear()
	for g in p.grenades:
		p.grenades[g] = 0
	p.mines = 0
	for slot in p.weapons.keys():
		(p.weapons[slot] as Node).queue_free()
	p.weapons.clear()
	Profile.deploy(p)
	for slot in ["primary", "secondary"]:
		Profile.load_weapon(p.give_weapon(slot, str(Profile.equipped[slot])), p)
	if p.inventory.count("bandage") + p.inventory.count("medkit") + p.inventory.count("inj_life") <= 0:
		return "lo guardado en los contenedores no pasó al operador"
	var rounds := 0
	for slot in p.weapons:
		rounds += (p.weapons[slot] as Firearm).reserve
	if rounds != carried_ammo:
		return "la munición llevada (%d) no coincide con la guardada (%d) · libres %d de %d · carry %s · armas %s" % [rounds, carried_ammo, Carry.free_slots(p), Carry.capacity(), str(Profile._carry_ammo), str(p.weapons.keys())]
	if Profile.contents["pack"].any(func(e): return e is Dictionary) or Profile.contents["vest"].any(func(e): return e is Dictionary):
		return "los contenedores debían quedar vacíos al salir"
	# se usa un poco y se extrae con un arma encontrada
	p.inventory.remove("bandage", 1)
	(p.weapons["primary"] as Firearm).reserve -= 10
	Inventory.apply_pickup(p, "w_shotgun_1", 1)
	Profile.keep_found_weapons(p)
	if not Profile.owned.has("shotgun_1"):
		return "el arma encontrada debía pasar al depósito"
	for slot in p.weapons:
		Profile.store_weapon(p.weapons[slot] as Firearm)
	Profile.undeploy(p)
	var back_ammo := int(Profile.ammo.get("556_std", 0)) + int(Profile.ammo.get("45acp_std", 0))
	if back_ammo != stash_ammo + carried_ammo - 10:
		return "munición: antes %d, después %d (se gastaron 10)" % [stash_ammo + carried_ammo, back_ammo]
	var meds_back := int(Profile.supplies.get("medkit", 0)) + int(Profile.supplies.get("inj_life", 0)) + int(Profile.supplies.get("bandage", 0)) + int(Profile.supplies.get("g_frag", 0))
	var meds_total := 0
	for id in before_supplies:
		meds_total += int(before_supplies[id])
	if meds_back < meds_total - 1:
		return "los consumibles no volvieron al depósito (%d de %d)" % [meds_back, meds_total]
	# vender libera celdas y paga
	var used := Profile.stash_used()
	var cr := Profile.credits
	var wid_cell := {"t": "weapon", "id": "shotgun_1", "n": 1}
	if Profile.sell(wid_cell) <= 0 or Profile.owned.has("shotgun_1") or Profile.stash_used() != used - 1 or Profile.credits <= cr:
		return "vender el arma debía pagar y liberar una celda"
	# comprar munición ocupa celdas del depósito
	Profile.stash_cap = Profile.stash_used()
	if Profile.can_buy_ammo("m4a1", "std") and int(Profile.ammo.get("556_std", 0)) % Carry.AMMO_STACK == 0:
		return "con el depósito lleno no se debía poder comprar munición"
	Profile.stash_cap = 30
	Profile.reset()
	return ""

## Cuentas y salas: apodos, logros y el relleno de la sala (toma el lugar de enemigos, se va a medida que entran humanos).
## Cierre del juego, corte de conexión y partes repetidos: nada se duplica ni se pierde a medias.
func g_cierre(p: Actor) -> String:
	Profile.reset()
	Profile.supplies = {"bandage": 6, "medkit": 2}
	Profile.auto_fill()
	var total_before := 0
	for id in ["bandage", "medkit"]:
		total_before += int(Profile.supplies.get(id, 0))
	for k in ["vest", "belt", "pack"]:
		for e in Profile.contents[k]:
			if e is Dictionary and str(e.id) in ["bandage", "medkit"]:
				total_before += int(e.n)
	p.inventory.items.clear()
	Profile.begin_batch()
	Profile.begin_raid("torre")
	Profile.deploy(p)
	Profile.end_batch()
	var on_disk = JSON.parse_string(FileAccess.get_file_as_string(Profile.PATH))
	if not (on_disk is Dictionary) or (on_disk.get("raid", {}) as Dictionary).is_empty():
		return "la partida abierta debía quedar anotada en el disco antes de jugar"
	var carried := p.inventory.count("bandage") + p.inventory.count("medkit")
	if carried <= 0:
		return "no salió ningún consumible a la partida"
	# el juego se cierra a mitad de partida: al abrirlo de nuevo se lee el disco
	Profile.load_profile()
	var rec := Profile.recover_raid()
	if rec.is_empty():
		return "al reabrir debía detectarse la partida cortada"
	if not Profile.recover_raid().is_empty():
		return "la partida cortada se informó dos veces"
	var stash_after := int(Profile.supplies.get("bandage", 0)) + int(Profile.supplies.get("medkit", 0))
	if stash_after > total_before - carried:
		return "cerrar el juego devolvió consumibles de más (depósito %d, antes %d, llevaba %d)" % [stash_after, total_before, carried]
	if Profile.end_raid("muerto") != "" or Profile.raids != 1:
		return "una partida cortada debe contarse una sola vez (raids=%d)" % Profile.raids
	# una unidad a medio usar no vuelve entera al depósito (si no, usar la mitad de un botiquín y salir lo duplicaría)
	Profile.reset()
	Profile.supplies = {}
	p.inventory.items.clear()
	p.inventory.add("medkit", 2)
	p.charge["medkit"] = 5.0
	Profile.undeploy(p)
	p.charge.clear()
	if int(Profile.supplies.get("medkit", 0)) != 1:
		return "con un botiquín a medio usar debía volver 1 unidad al depósito (volvieron %d)" % int(Profile.supplies.get("medkit", 0))
	# extracción: lo que volvió + lo que se perdió = lo de antes (nada de más)
	Profile.reset()
	Profile.supplies = {"bandage": 5}
	Profile.begin_raid("torre")
	var id1 := Profile.end_raid("extraido")
	if id1 == "" or Profile.end_raid("extraido") != "" or Profile.extractions != 1:
		return "cerrar dos veces la misma partida no debe contar dos veces (extracciones %d)" % Profile.extractions
	# disco corrupto (se cortó la luz escribiendo): se usa la copia anterior
	Profile.credits = 4242
	Profile.save()
	Profile.credits = 4243
	Profile.save()
	var f := FileAccess.open(Profile.PATH, FileAccess.WRITE)
	f.store_string("{\"credits\": 99, ")
	f.close()
	Profile.load_profile()
	if Profile.credits != 4242:
		return "con el perfil dañado debía volver la copia anterior (créditos %d)" % Profile.credits
	Profile.reset()
	# parte al ranking: un mismo uid no se anota dos veces; sin red queda pendiente
	if FileAccess.file_exists(Online.OUTBOX_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Online.OUTBOX_PATH))
	var sig := Online.signed
	Online.signed = false
	await Online.submit_report({"uid": "t-1", "map": "torre", "result": "muerto", "kills": 1, "loot": 0, "secs": 40, "keys": []})
	await Online.submit_report({"uid": "t-1", "map": "torre", "result": "muerto", "kills": 1, "loot": 0, "secs": 40, "keys": []})
	var q := Online._outbox()
	Online.signed = sig
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Online.OUTBOX_PATH))
	if q.size() != 1:
		return "el mismo parte quedó %d veces en la cola" % q.size()
	return ""

## Progresión y economía (0.37): nivel y premio, destreza que mueve a los rivales, contratos que pagan una sola vez, armas repetidas que
## se cobran (y las propias no), sin doble cobro con el depósito lleno, reparación, kit contra la bancarrota, ofertas, nivel del equipo, paquetes.
func g_economia(p: Actor) -> String:
	Profile.reset()
	if Progression.level_info(0).level != 1 or Progression.level_info(Progression.xp_need(1)).level != 2:
		return "curva de nivel mal armada"
	var cr := Profile.credits
	var up := Progression.add_xp(Progression.xp_need(1))
	if up != [2] or Profile.credits != cr + Progression.level_reward(2):
		return "subir de nivel debía pagar el premio una vez (%s, %d)" % [str(up), Profile.credits - cr]
	# destreza: perder seguido baja a los rivales, ganar seguido los sube
	Profile.xp = 4000
	var base := Progression.bot_level()
	Profile.history = []
	for i in 10:
		Profile.history.append({"m": "extraccion", "r": "muerto", "k": 0, "ok": false})
	var low := Progression.bot_level()
	Profile.history = []
	for i in 10:
		Profile.history.append({"m": "extraccion", "r": "extraido", "k": 4, "ok": true})
	var high := Progression.bot_level()
	if not (low < base and high > base):
		return "la destreza no mueve a los rivales (bajo %d, base %d, alto %d)" % [low, base, high]
	# contratos: iguales en el mismo día y se cobran una sola vez
	Profile.contracts = {}
	var a := JSON.stringify(Progression.contracts())
	Profile.contracts = {}
	if JSON.stringify(Progression.contracts()) != a or Progression.contracts().size() != 3:
		return "los contratos del día no son fijos"
	var kc: Dictionary = {}
	for c in Progression.contracts():
		if str(c.kind) == "kills":
			kc = c
	if kc.is_empty():
		Profile.contracts.list[0] = {"kind": "kills", "goal": 5, "cr": 350, "xp": 140, "text": "Abatí %d rivales", "prog": 0, "done": false}
		kc = Profile.contracts.list[0]
	cr = Profile.credits
	var rep := Progression.record({"mode": "extraccion", "result": "muerto", "kills": 50, "map": "torre"})
	if not bool(kc.done) or int(rep.contract_cr) < int(kc.cr):
		return "el contrato de bajas no se cobró"
	var rep2 := Progression.record({"mode": "extraccion", "result": "muerto", "kills": 50, "map": "torre"})
	for d in rep2.contracts:
		if str(d.text) == Progression.contract_text(kc):
			return "un contrato se cobró dos veces"
	# armas encontradas: la propia no cuenta, la repetida se cobra al 25 %, la nueva va al depósito
	Profile.reset()
	Profile.equipped = {"primary": "m4a1", "secondary": "m1911"}
	for slot in p.weapons.keys():
		(p.weapons[slot] as Node).queue_free()
	p.weapons.clear()
	p.inventory.items.clear()
	p.give_weapon("primary", "m4a1")
	p.give_weapon("secondary", "m1911")
	p.give_weapon("back", "m4a1")                          # otra M4A1 encontrada
	p.inventory.add("w_deagle", 1)                       # pistola de repuesto en la mochila
	cr = Profile.credits
	var f := Profile.keep_found_weapons(p)
	var dup := int(Profile.weapon_price("m4a1") * float(Progression.cfg("found_weapon").duplicate_rate))
	if f.kept != ["deagle"] or f.sold != ["m4a1"] or int(f.cr) != dup or Profile.credits != cr + dup:
		return "armas encontradas mal resueltas: %s (repetida %d)" % [str(f), dup]
	# con el depósito lleno se cobra UNA vez (antes se contaba también en el botín)
	Profile.stash_cap = Profile.stash_used()
	p.inventory.items.clear()
	p.inventory.add("w_revolver_3", 1)
	(p.weapons["back"] as Node).queue_free()
	p.weapons.erase("back")
	cr = Profile.credits
	f = Profile.keep_found_weapons(p)
	var loot_after := p.inventory.total_value()
	if Profile.credits != cr + int(Profile.weapon_price("revolver_3") * 0.4) or loot_after != 0:
		return "arma sin lugar: se cobró %d y quedó %d en el botín" % [Profile.credits - cr, loot_after]
	Profile.stash_cap = 30
	# reparación
	Profile.worn["vest"] = Gear.piece("vest_2")
	Profile.worn["vest"].dur = 10.0
	var rc := Progression.repair_cost("vest")
	cr = Profile.credits
	if rc <= 0 or not Progression.repair("vest") or Profile.credits != cr - rc or float(Profile.worn["vest"].dur) != float(Gear.def("vest_2").dur):
		return "la reparación no cobró o no reparó"
	if Progression.repair_cost("vest") != 0:
		return "una pieza nueva no debe costar reparación"
	# kit de reposición: sólo en bancarrota y una vez por período
	Profile.credits = 0
	Profile.ammo = {}
	Profile.contents = {"vest": [], "belt": [], "pack": []}
	Profile._fit_contents()
	Profile.kit_t = 0
	if Progression.emergency_kit() == "" or Profile.rounds("m4a1", "std") <= 0:
		return "sin créditos ni munición debía llegar el kit de reposición"
	Profile.ammo = {}
	if Progression.emergency_kit() != "":
		return "el kit de reposición se dio dos veces seguidas"
	# ofertas: fijas en el día y cobradas con descuento
	if JSON.stringify(Progression.deals()) != JSON.stringify(Progression.deals()) or Progression.deals().size() != 3:
		return "las ofertas del día no son fijas"
	Profile.credits = 100000
	for d in Progression.deals():
		if str(d.t) == "supply":
			cr = Profile.credits
			Profile.buy_supply(str(d.id))
			if Profile.credits != cr - Progression.supply_price(str(d.id)) or Progression.supply_price(str(d.id)) >= Profile.supply_price(str(d.id)):
				return "la oferta no se cobró con descuento"
	# equipo por nivel
	Profile.xp = 0
	if Profile.can_buy_gear("helmet_3"):
		return "el casco táctico pide nivel %d" % Progression.gear_min_level("helmet_3")
	Profile.xp = 100000
	if not Profile.can_buy_gear("helmet_3"):
		return "con nivel alto debía poder comprarse el casco táctico"
	# paquete
	var b: Dictionary = Progression.bundles()[0]
	var before := int(Profile.supplies.get("bandage", 0))
	cr = Profile.credits
	if not Progression.buy_bundle(b) or Profile.credits != cr - Progression.bundle_price(b) or int(Profile.supplies.get("bandage", 0)) != before + int(b.items.get("bandage", 0)):
		return "el paquete no entregó lo que dice"
	Profile.reset()
	return ""

## HISTORIA cap. 1: arma el nivel (exterior, guardias con rutina, trampas), órdenes a Lobo (marcar no mueve, avanzar recorre la ruta y
## sube escaleras solo), disparo del francotirador (toma de la bala en cada impacto, nada al errar, dos de un tiro), trampa, cuerpo
## descubierto, caja fuerte, helicóptero y final; la muerte de Lobo hace fallar la misión.
func _zone_pos(a: Actor, zone: String) -> Vector3:
	for c in a.find_children("*", "Area3D", true, false):
		if str(c.get_meta("zone", "")) == zone:
			return (c as Area3D).global_position
	return a.global_position + Vector3.UP * 1.6

