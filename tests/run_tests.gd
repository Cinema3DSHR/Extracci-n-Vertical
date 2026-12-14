extends Node
## Pruebas automáticas (headless). Uso: tools/run_tests.sh [filtro]
## Cada prueba arma lo que necesita, mide con física real y devuelve "" si pasa o el motivo si falla.

var results := []
var g: Game

func _ready() -> void:
	AnatomyBody.use_version()          # la única anatomía del juego es la v3
	var filt := ""
	var a := OS.get_cmdline_user_args()
	if a.size() >= 2 and a[0] == "--filter":
		filt = a[1]
	var tests := ["scripts", "mapa", "alfa_full", "alfa_full_horneado", "c90", "velocidad", "settings", "inventario", "municion", "abismo", "juego"]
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

func t_abismo() -> String:
	var d := AbismoVertical.data()
	var gr := MapGraph.from_data(d)
	var r := gr.check_reachability()
	if not r.unreachable.is_empty():
		return "sectores inaccesibles: %s" % str(r.unreachable)
	if not r.extraction_ok:
		return "alguna extracción no se alcanza"
	if gr.key_rooms.size() < 3:
		return "faltan llaves (hay %d)" % gr.key_rooms.size()
	var types := {}
	for f in d.floors:
		for w in f.walls:
			types[str(w[1]).get_slice(":", 0)] = true
	for need in ["door", "duct", "locked", "shutter"]:
		if not types.has(need):
			return "falta el tipo de pared %s" % need
	# todas las armas y objetos colocados existen
	for f in d.floors:
		for pk in f.pickups:
			if Inventory.def(str(pk[1])).is_empty():
				return "objeto inexistente %s" % str(pk[1])
		for e in f.enemies:
			if not Firearm.all_stats().has(str(e[2])):
				return "arma enemiga inexistente %s" % str(e[2])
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

func t_mapa() -> String:
	var gr := MapGraph.from_data(TorreAlfa.data())
	var r := gr.check_reachability()
	if not r.unreachable.is_empty():
		return "sectores inaccesibles: %s" % str(r.unreachable)
	if not r.extraction_ok:
		return "alguna extracción no se alcanza"
	if not r.key_found:
		return "la tarjeta del laboratorio no se alcanza"
	var types := {}
	for e in gr.edges:
		types[e.type] = true
	for need in ["escalera de mano", "escalera", "ascensor", "caída", "door", "duct", "locked"]:
		if not types.has(need):
			return "falta conexión de tipo %s" % need
	return ""

## Alfa Full es la MISMA Torre Alfa con otra imagen: mismas colisiones (posición, giro, tipo y medida de cada forma),
## mismas capas, mismos enemigos y cajas; el detalle realista no agrega ninguna colisión.
func t_alfa_full() -> String:
	var a := TowerBuilder.new()
	add_child(a)
	a.build(TorreAlfa.data())
	var b = load("res://systems/map/alfa_full_builder.gd").new()
	add_child(b)
	b.build(AlfaFull.data())
	var sa := _collision_signature(a)
	var sb := _collision_signature(b)
	var err := ""
	if sa.size() != sb.size():
		err = "cantidad de colisiones distinta: Torre %d · Alfa Full %d" % [sa.size(), sb.size()]
	else:
		for k in sa.size():
			if sa[k] != sb[k]:
				err = "colisión distinta: %s ≠ %s" % [sa[k], sb[k]]
				break
	if err == "" and a.enemies.size() != b.enemies.size():
		err = "enemigos distintos"
	if err == "" and b.lights.is_empty():
		err = "Alfa Full sin luces reales"
	if err == "" and b.stats.tris_static <= a.stats.tris_static:
		err = "Alfa Full no tiene más detalle que la Torre"
	a.queue_free()
	b.queue_free()
	return err

## Alfa Full PRERENDERIZADO: mismas colisiones que la Torre, y ninguna malla estática (sólo lo vivo se dibuja).
func t_alfa_full_horneado() -> String:
	var a := TowerBuilder.new()
	add_child(a)
	a.build(TorreAlfa.data())
	var b = load("res://systems/map/alfa_full_builder.gd").new()
	b.baked = true
	add_child(b)
	b.build(AlfaFull.data())
	var sa := _collision_signature(a)
	var sb := _collision_signature(b)
	var err := ""
	if sa != sb:
		err = "colisiones del mapa horneado distintas: %d vs %d" % [sa.size(), sb.size()]
	if err == "":
		for n in b.find_children("*", "GeometryInstance3D", true, false):
			if b.is_static_visual(n):
				err = "queda una malla estática: %s" % n.get_path()
				break
	if err == "" and b.enemies.size() != a.enemies.size():
		err = "enemigos distintos"
	a.queue_free()
	b.queue_free()
	return err

## C90 (casa CQB cenital): el mapa levanta colisiones de su descripción, un operador cenital dispara y mata a un NPC, la cámara mira recto hacia abajo.
func t_c90() -> String:
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	for i in 12:
		await get_tree().physics_frame
	var err := ""
	if g.map.solids < 100:
		err = "pocas colisiones: %d" % g.map.solids
	if err == "" and g.npcs.size() != g.map.npcs.size():
		err = "NPC: %d de %d" % [g.npcs.size(), g.map.npcs.size()]
	if err == "":
		var fwd: Vector3 = -g.camera.global_basis.z
		var want := sin(deg_to_rad(clampf(load("res://systems/map/c90_options.gd").tilt, 55.0, 90.0))) if g.map.baked else 1.0
		if fwd.dot(Vector3.DOWN) < want - 0.01:
			err = "la cámara no mira hacia abajo con la inclinación pedida: %s" % str(fwd)
	if err == "":
		g.controller.set_physics_process(false)
		var npc = g.npcs[0]
		g.player.global_position = npc.global_position + Vector3(0, 0, 5.0)
		g.player.aim_dir = Vector2(0, 1)
		for i in 240:
			await get_tree().physics_frame
			g.player.inp.fire = true
			if npc.is_dead():
				break
		if not npc.is_dead():
			err = "el disparo desde arriba no mató al NPC"
	# botones del operador (TENDERSE / HOMBRO / MOCHILA): el estado cambia y vuelve (la cámara de muerte deja el tiempo lento un rato:
	# se espera por cuadros con margen y se corta apenas cambia)
	if err == "":
		g.player.inp.fire = false
		if g._btn_prone == null or g._btn_sh == null or not g.player.with_pack:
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
		if not g.player.shoulder_left or g._btn_sh.text != "HOMBRO I":
			err = "HOMBRO no cambió la preferencia"
		g._toggle_shoulder()
	if err == "":
		g.player.backpack()
		if str(g.player._proc.get("id", "")) != "mochila":
			err = "MOCHILA no empezó la acción"
	g.queue_free()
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
	g = Game.new()
	add_child(g)
	await _wait_phys(20)
	g.controller.set_physics_process(false)
	for e in g.tower.enemies:
		for c in e.get_children():
			if c is BotBrain:
				c.set_physics_process(false)
	var p := g.player
	p.max_health = 1000.0
	p.health = 1000.0
	for t in ["apuntado", "apuntado_fino", "escalera", "escalera_elevada", "consumibles", "carga", "deposito", "mochila", "dos_largas", "acomodo", "curacion", "flujo", "red", "malla", "ascensor", "balistica", "destruccion", "granada", "lesiones", "cuerpo_muerto", "desmembrar", "anatomia", "captador", "mecanicas", "practica_armas", "cierre", "bots", "relleno", "economia", "rapida", "campana"]:
		if filt != "" and not t.contains(filt):
			continue
		p.inp = ActorInput.new()
		p.state = Actor.State.GROUND
		p._cap.disabled = false
		p.velocity = Vector3.ZERO
		p._action_anim = ""
		p._task = Callable()
		p.stunned = 0.0
		g.bullet_time.skip()
		TimeFx.end_slowmo()
		Engine.time_scale = 1.0
		await _wait_phys(2)
		p._thrown = false
		p._bad_fall = false
		p.health = 1000.0
		p.injuries = Injuries.new()
		var err: String = await call("g_" + t, p)
		_report(t, err)

func _place(p: Actor, pos: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	await _wait_phys(6)

## Plan maestro §16: joystick (no mouse) — llega a cada dirección sin pasarse, mantiene el apuntado corriendo al revés,
## al soltar NO deriva, y cambiar de arma no lo pierde.
func g_apuntado_fino(p: Actor) -> String:
	await _place(p, Vector3(5, 0.05, 0))
	p.inp.aim_snap = false
	var checks := [["horizontal", Vector2(1, 0)], ["arriba", Vector2(0.2, 1)], ["abajo", Vector2(0.3, -1)], ["diagonal", Vector2(1, 1)],
		["atrás", Vector2(-1, 0.1)]]
	for c in checks:
		var tgt: Vector2 = (c[1] as Vector2).normalized()
		for i in 240:
			p.inp.aim = tgt
			p.inp.aim_snap = false
			await get_tree().physics_frame
		var err := rad_to_deg(absf(angle_difference(p.aim_dir.angle(), tgt.angle())))
		if err > 2.0:
			return "no llega a apuntar %s (queda a %.1f°)" % [c[0], err]
	# corriendo hacia la derecha mientras apunta a la izquierda
	var keep := p.aim_dir
	for i in 60:
		p.inp.aim = Vector2.ZERO
		p.inp.move = Vector2(1, 0)
		await get_tree().physics_frame
	p.inp.move = Vector2.ZERO
	if rad_to_deg(absf(angle_difference(p.aim_dir.angle(), keep.angle()))) > 0.5:
		return "el movimiento cambió el apuntado"
	# soltar el joystick: 2 s sin tocar y la dirección queda igual (sin deriva)
	for i in 120:
		p.inp.aim = Vector2.ZERO
		await get_tree().physics_frame
	if rad_to_deg(absf(angle_difference(p.aim_dir.angle(), keep.angle()))) > 0.1:
		return "el apuntado deriva solo al soltar"
	p.inp.switch_to = "next"
	await _wait_phys(40)
	if rad_to_deg(absf(angle_difference(p.aim_dir.angle(), keep.angle()))) > 0.1:
		return "cambiar de arma perdió el apuntado"
	# toque chico (apuntado lejano): mueve poco
	var a0 := p.aim_dir.angle()
	for i in 6:
		p.inp.aim = Vector2.from_angle(a0 + 1.2) * 0.35
		await get_tree().physics_frame
	p.inp.aim = Vector2.ZERO
	var moved := rad_to_deg(absf(angle_difference(p.aim_dir.angle(), a0)))
	if moved > 3.0:
		return "un toque suave mueve demasiado la mira (%.1f°)" % moved
	return ""

func g_apuntado(p: Actor) -> String:
	await _place(p, Vector3(5, 0.05, 0))
	p.aim_dir = Vector2(1, 0.3).normalized()
	var keep := p.aim_dir
	p.inp.move = Vector2(-0.7, 0)
	await _wait_phys(60)
	p.inp.move = Vector2.ZERO
	if p.aim_dir.distance_to(keep) > 0.001:
		return "el movimiento cambió el apuntado"
	if p.facing != 1.0:
		return "el cuerpo no mira hacia donde apunta"
	if p.global_position.x > 4.5:
		return "no retrocedió"
	return ""

func g_escalera(p: Actor) -> String:
	await _place(p, Vector3(8.0, 0.05, 0))
	p.inp.move = Vector2(0, 1)
	await _wait_phys(30)
	if p.state != Actor.State.LADDER:
		return "no tomó la escalera"
	await _wait_phys(260)
	p.inp.move = Vector2.ZERO
	if p.state != Actor.State.GROUND or p.global_position.y < 4.4:
		return "no llegó arriba (estado %s, y=%.2f)" % [Actor.State.keys()[p.state], p.global_position.y]
	return ""

func g_ascensor(p: Actor) -> String:
	var e := g.tower.elevator
	await _place(p, Vector3(e.global_position.x, 0.1, 0))
	e.go_to(1)
	var t := 0
	while e.moving and t < 600:
		await get_tree().physics_frame
		t += 1
	await _wait_phys(10)
	if e.current != 1:
		return "no llegó a la parada"
	if absf(p.global_position.y - 4.5) > 0.2:
		return "no llevó al jugador (y=%.2f)" % p.global_position.y
	e.go_to(0)
	while e.moving:
		await get_tree().physics_frame
	return ""

func g_balistica(p: Actor) -> String:
	var b := g.ballistics
	var pred := b.predict(Vector3(2, 1.5, 0), Vector3(30, 0, 0), 0.0, [], 3.0)
	if pred.is_empty():
		return "la predicción no encontró la pared"
	if (pred.point as Vector3).y >= 1.5:
		return "sin caída por gravedad"
	var e: Actor = g.tower.enemies[0]
	var h0 := e.health
	await _place(p, Vector3(50, 0.05, 0))
	e.global_position = Vector3(56, 0.05, 0)
	e.velocity = Vector3.ZERO
	await _wait_phys(6)
	var chest := p.global_position + Vector3(0, 1.4, 0)
	var tgt := e.global_position + Vector3(0, 1.3, 0)
	p.aim_dir = Vector2(tgt.x - chest.x, tgt.y - chest.y).normalized()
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
	var idx := b.fire(org, dir, 120.0, 10.0, p, [], {"range": 5.0})
	var idx2 := b.fire(org, dir, 120.0, 10.0, p, [], {})          # sin alcance: sólo la vida máxima
	await _wait_phys(30)                                                                    # 0,5 s = 60 m a 120 m/s
	if int(b.stats.hits) != hits0:
		return "prueba de alcance mal planteada: la bala chocó con algo"
	if b.is_alive(idx):
		return "la bala con alcance 5 m siguió viva pasados 10 m"
	if not b.is_alive(idx2):
		return "la bala sin alcance declarado murió antes de tiempo"
	return ""

## El cuerpo muerto sigue recibiendo disparos (heridas y huesos rotos) mientras se muestra el rayos X.
func g_cuerpo_muerto(p: Actor) -> String:
	var e: Actor = null
	for c in g.tower.enemies:
		if is_instance_valid(c) and not (c as Actor).is_dead():
			e = c
			break
	if e == null:
		return "no quedan enemigos vivos para la prueba"
	await _place(p, Vector3(50, 0.05, 0))
	e.global_position = Vector3(56, 0.05, 0)
	e.velocity = Vector3.ZERO
	await _wait_phys(6)
	e.take_damage({"damage": 9999.0, "type": "bullet", "zone": "head", "bone": "mixamorig_Head", "point": e.global_position + Vector3(0, 1.6, 0),
		"dir": Vector3(1, 0, 0), "shooter": p})
	if not e.is_dead():
		return "el enemigo no murió"
	await _wait_phys(30)
	var hits := [0]
	e.damaged.connect(func(_i): hits[0] += 1)
	for k in 5:
		# se apunta a una zona de impacto real del cuerpo (tendido en el piso o no)
		var hb: Area3D = e.hitboxes[mini(2, e.hitboxes.size() - 1)]
		var tgt := hb.global_position
		var from := Vector3(50, tgt.y, 0)
		Ballistics.instance.fire(from, (tgt - from).normalized(), 400.0, 20.0, p, [],
			{"penetration": 1.0, "drag": 0.0, "ricochet": 0.0, "kind": "bullet"})
		await _wait_phys(6)
	await _wait_phys(20)
	if hits[0] < 3:
		return "el cuerpo muerto dejó de recibir impactos (%d de 5)" % hits[0]
	return ""

## Desmembramiento: sólo en cuerpos muertos (o que mueren con el tiro); el miembro suelto existe y el muñón se achica.
func g_desmembrar(p: Actor) -> String:
	var e: Actor = null
	for c in g.tower.enemies:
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

func g_destruccion(_p: Actor) -> String:
	var d: Destructible = null
	for n in get_tree().get_nodes_in_group("destructibles"):
		if (n as Destructible).kind == "crate_wood" and (n as Destructible).loot:
			d = n
			break
	if d == null:
		return "no hay caja de madera con botín"
	var part: float = float(Destructible.DEFS.crate_wood.hp) * 0.67
	d.apply_damage(part, d.global_position, Vector3.RIGHT, "bullet")
	if d.phase != Destructible.Phase.DAMAGED:
		return "no pasó a DAÑADO"
	var before := get_tree().get_nodes_in_group("interactables").size()
	d.apply_damage(part, d.global_position, Vector3.RIGHT, "bullet")
	await _wait_phys(2)
	if d.phase != Destructible.Phase.BROKEN:
		return "no se rompió"
	if get_tree().get_nodes_in_group("interactables").size() <= before - 1:
		return "no soltó botín"
	return ""

## Puertas que se patean, vidrio que suena al romper, mina que explota, escudo que absorbe y especialidades con recarga.
func g_mecanicas(p: Actor) -> String:
	var tw := g.tower
	var y := 0.05
	# puerta de oficina: se patea y se rompe haciendo ruido
	var door := Destructible.new()
	door.kind = "door"
	g.add_child(door)
	door.setup("door", Vector3(0.12, 2.5, 1.85), "")
	door.global_position = Vector3(5.0, y, -0.2)
	var kick := TowerBuilder.DoorKick.new()
	kick.door = door
	door.add_child(kick)
	await _place(p, Vector3(3.6, y, 0))
	var heard := [0]
	var cb := func(_pos, _l, _src): heard[0] += 1
	NoiseBus.heard.connect(cb)
	p.kick_at(door)
	await _wait_phys(70)
	NoiseBus.heard.disconnect(cb)
	if door.phase != Destructible.Phase.BROKEN:
		return "la puerta no se rompió con la patada"
	if heard[0] == 0:
		return "romper la puerta no hizo ruido"
	# vidrio: un disparo lo rompe
	var gl := Destructible.new()
	gl.kind = "glass"
	g.add_child(gl)
	gl.setup("glass", Vector3(0.1, 2.5, 1.85), "")
	gl.global_position = Vector3(9.0, y, -0.2)
	gl.apply_damage(30.0, gl.global_position, Vector3.RIGHT, "bullet")
	gl.apply_damage(30.0, gl.global_position, Vector3.RIGHT, "bullet")
	if gl.phase != Destructible.Phase.BROKEN:
		return "el vidrio no se rompió"
	# tabique fino: aguanta un tiro, cede a varios
	var dw := Destructible.new()
	dw.kind = "drywall"
	g.add_child(dw)
	dw.setup("drywall", Vector3(0.2, 2.5, 1.85), "")
	dw.global_position = Vector3(12.0, y, -0.2)
	dw.apply_damage(30.0, dw.global_position, Vector3.RIGHT, "bullet")
	if dw.phase == Destructible.Phase.BROKEN:
		return "el tabique cedió con un solo tiro"
	for i in 12:
		dw.apply_damage(30.0, dw.global_position, Vector3.RIGHT, "bullet")
	if dw.phase != Destructible.Phase.BROKEN:
		return "el tabique no cedió con muchos tiros"
	# mina: explota cuando pasa un enemigo (equipo distinto)
	var e: Actor = tw.enemies[0]
	await _place(p, Vector3(20.0, y, 0))
	p.mines = 1
	p.facing = 1.0
	if not p.plant_mine().begins_with("Mina"):
		return "no pudo plantar la mina"
	await _wait_phys(100)
	var h0 := e.health
	e.global_position = Vector3(20.9, y, 0)
	await _wait_phys(40)
	if e.health >= h0 and not e.is_dead():
		return "la mina no dañó al enemigo"
	# escudo: absorbe un impacto sin dañar
	p.specialty = "shield"
	p.spec_cd = 0.0
	Specialty.activate(p)
	var hp := p.health
	p.take_damage({"damage": 40.0, "type": "bullet", "zone": "torso", "point": p.global_position + Vector3.UP, "dir": Vector3.LEFT})
	if absf(p.health - hp) > 0.01:
		return "el escudo no absorbió el impacto"
	if p.spec_cd <= 0.0 or not Specialty.activate(p).contains("lista en"):
		return "la especialidad no tiene recarga"
	# radar y velocista
	p.spec_cd = 0.0
	p.specialty = "radar"
	Specialty.activate(p)
	if p.radar_t < 9.0:
		return "el radar no se activó"
	p.shield_hp = 0.0
	return ""

## Práctica: elegir cada arma desde el menú (como en el teléfono) no debe fallar ni dejar la munición vacía.
func g_practica_armas(_p: Actor) -> String:
	var pg := PracticeGame.new()
	add_child(pg)
	await _wait_phys(10)
	var obs := pg.panel.find_children("*", "OptionButton", true, false)
	var arma: OptionButton = obs[0]
	var amm: OptionButton = obs[1]
	var n := arma.item_count
	for idx in range(0, n, 3):
		arma.select(idx)
		arma.item_selected.emit(idx)
		await _wait_phys(2)
		if pg.weapon_id != pg.WEAPONS[idx]:
			pg.queue_free()
			return "no cambió el arma %d" % idx
		if amm.item_count < 6 or pg.player.weapon() == null:
			pg.queue_free()
			return "arma %s sin munición o sin arma en mano" % pg.weapon_id
	pg.queue_free()
	await _wait_phys(2)
	return ""

func g_granada(p: Actor) -> String:
	var e: Actor = g.tower.enemies[1]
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

func g_lesiones(p: Actor) -> String:
	var t := 0
	# la fractura por caída es probabilística (como en la realidad): hasta 4 caídas, alguna tiene que romper la pierna
	for intento in 4:
		seed(11 + intento)
		p.injuries = Injuries.new()
		p.health = p.max_health
		await _place(p, Vector3(39.6, 13.55, 0))
		p.inp.move = Vector2(0.5, 0)
		await _wait_phys(30)
		p.inp.move = Vector2.ZERO
		t = 0
		while not (p.state == Actor.State.GROUND and p.global_position.y < 9.0) and t < 400:
			await get_tree().physics_frame
			t += 1
		await _wait_phys(120)
		if p.injuries.leg_broken:
			break
	if not p.injuries.leg_broken:
		return "la caída de %.1f m no fracturó la pierna (estado %s, pos %s, vida %.0f, lesiones %s)" % [13.55 - p.global_position.y, Actor.State.keys()[p.state], p.global_position, p.health, p.injuries.log]
	p.state = Actor.State.GROUND
	p.inp.move = Vector2(1.0, 0)
	await _wait_phys(40)
	p.inp.move = Vector2.ZERO
	if absf(p.velocity.x) > 1.2:
		return "con la pierna rota corre (%.1f m/s)" % p.velocity.x
	p.inventory.add("bandage", 1)
	p.injuries.bleeds.clear()              # la caída puede dejar varias hemorragias: una venda trata las 3 más graves; acá se prueba el entablillado
	t = 0
	while (p.busy() or not p.is_on_floor()) and t < 300:
		await get_tree().physics_frame
		t += 1
	if not p.use_medical("bandage"):
		return "no pudo usar la venda (estado %s, acción «%s»)" % [Actor.State.keys()[p.state], p._action_anim]
	await _wait_phys(200)
	if p.injuries.leg_broken:
		return "la venda no entablilló la pierna"
	return ""

## Anatomía ajustada: existe para todos los personajes; un tiro a la cabeza rompe el cráneo y mata; uno al pecho
## perfora órganos y deja hemorragia; un puñetazo sólo quita vida.
func g_anatomia(p: Actor) -> String:
	for c in CharacterModel.all():
		if not ResourceLoader.exists(AnatomyBody.fit_dir + "%s.scn" % c.id):
			return "falta la anatomía ajustada de %s" % c.id
	# un enemigo VIVO y de pie (otras pruebas matan a los primeros: depender de un índice fijo hacía fallar esta según el orden)
	var e: Actor = null
	for c in g.tower.enemies:
		if is_instance_valid(c) and not (c as Actor).is_dead():
			e = c
	if e == null:
		return "no quedan enemigos vivos para la prueba"
	await _place(p, Vector3(50, 0.05, 0))
	e.global_position = Vector3(52, 0.05, 0)
	await _wait_phys(6)
	var hb := e.skel.find_bone("mixamorig_Head")
	var head := e.skel.global_transform * e.skel.get_bone_global_pose(hb).origin + Vector3(0, 0.07, 0)
	# la bala puede desviarse en el hueso (azar): hasta 8 intentos con un maniquí nuevo; alguno tiene que matar
	var r: Dictionary = {}
	for k in 8:
		e.injuries = Injuries.new()
		r = e.injuries.process(e, {"type": "bullet", "zone": "head", "bone": "mixamorig_Head", "point": head - Vector3(0.12, 0, 0), "dir": Vector3.RIGHT})
		if r.death and str(r.texts).contains("cráneo"):
			break
	if not r.death or not str(r.texts).contains("cráneo"):
		var an := AnatomyBody.for_actor(e)
		var sk_n := an.find_group("cráneo")
		var sk_c := an.bind_to_world(sk_n, an.groups[sk_n].center) if sk_n != "" else Vector3.ZERO
		return "tiro a la cabeza: %s (anatomía %s con %d grupos; cráneo en %s, cabeza del tiro %s, maniquí en %s, personaje %s, trazo por el centro del cráneo: %s; estado %s, muerto %s, vida %.0f, animación «%s», agachado %s)" % [str(r.texts), an.available, an.groups.size(), sk_c, head, e.global_position,
			e.character_id, str(an.trace(sk_c - Vector3(0.3, 0, 0), Vector3.RIGHT, 0.7).map(func(h): return str(h.label))), Actor.State.keys()[e.state], e.is_dead(), e.health,
			(e.get_node_or_null("Body/AnimationPlayer") as AnimationPlayer).current_animation if e.get_node_or_null("Body/AnimationPlayer") else "?", e.inp.crouch]
	var sb := e.skel.find_bone("mixamorig_Spine2")
	var chest := e.skel.global_transform * e.skel.get_bone_global_pose(sb).origin
	# el tiro entra a una profundidad al azar dentro del pecho (a veces sólo roza costillas): hasta 12 intentos con un maniquí nuevo
	var r2: Dictionary = {}
	for k in 12:
		e.injuries = Injuries.new()
		r2 = e.injuries.process(e, {"type": "bullet", "zone": "torso", "bone": "mixamorig_Spine2", "point": chest - Vector3(0.2, 0, 0), "dir": Vector3.RIGHT, "penetration": 6.0})
		if not r2.nodes.is_empty() and e.injuries.bleeding > 0.0:
			break
	if r2.nodes.is_empty() or e.injuries.bleeding <= 0.0:
		return "tiro al pecho sin órganos ni hemorragia en 12 intentos: %s" % str(r2.texts)
	e.injuries = Injuries.new()
	var r3 := e.injuries.process(e, {"type": "punch", "zone": "torso", "point": chest, "dir": Vector3.RIGHT})
	if not r3.nodes.is_empty():
		return "un puñetazo rompió algo"
	return ""

func g_captador(_p: Actor) -> String:
	g.probe.quick = true
	g.probe.frames_per_sample = 3
	g.probe.warmup_frames = 1
	await g.probe.run()
	var r := g.probe.report_text
	if not r.contains("QUÉ PESA MÁS") or g.probe.results.size() != PerfProbe.CATEGORIES.size():
		return "informe incompleto"
	if not FileAccess.file_exists("user://informe_rendimiento.txt"):
		return "no guardó el informe"
	# todo vuelve a quedar visible
	for c in PerfProbe.CATEGORIES:
		if str(c[1]).begins_with("perf_"):
			for n in get_tree().get_nodes_in_group(c[1]):
				if n.has_meta("probe_vis") and bool(n.get_meta("probe_vis")) and not (n as Node3D).visible:
					return "quedó oculto: %s" % n.name
	return ""

func g_escalera_elevada(p: Actor) -> String:
	# Caminando por el piso se pasa por debajo de la escalera diagonal (x 12–18,6); saltando desde el arranque se sube a ella
	await _place(p, Vector3(14.4, 0.05, 0))
	p.inp.move = Vector2(1, 0)
	await _wait_phys(90)
	p.inp.move = Vector2.ZERO
	if p.global_position.x < 17.0 or p.global_position.y > 0.3:
		return "caminando no pasó por debajo (x=%.2f y=%.2f)" % [p.global_position.x, p.global_position.y]
	# …y saltando desde el pie se sube a la escalera (arranque a 0,9 m)
	await _place(p, Vector3(11.0, 0.05, 0))
	p.inp.move = Vector2(1, 0)
	var maxy := 0.0
	var maxx := 0.0
	for i in 150:
		p.inp.jump = i % 20 == 3
		await _wait_phys(1)
		maxy = maxf(maxy, p.global_position.y)
		maxx = maxf(maxx, p.global_position.x)
	p.inp.jump = false
	p.inp.move = Vector2.ZERO
	print("   escalera_elevada: maxy=%.2f maxx=%.2f" % [maxy, maxx])
	if maxy < 1.0:
		return "no subió saltando (maxy %.2f)" % maxy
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
	if Profile.stash_cap != 30 or Profile.slots_total() != 11:
		return "estado inicial: celdas %d espacios %d (esperaba 30 y 11)" % [Profile.stash_cap, Profile.slots_total()]
	Profile.credits = 99999
	Profile.xp = 100000                     # el equipo de nivel alto pide nivel de jugador (Progression.gear_min_level)
	if not Profile.buy_gear("vest_2") or Profile.gear.size() != 1:
		return "no se compró el chaleco"
	var base := Profile.stash_used()
	if not Profile.wear(0):
		return "no se vistió el chaleco nuevo"
	if Profile.slots_of("vest") != 5 or Profile.gear.size() != 1 or str(Profile.gear[0].id) != "vest_1":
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
	Profile.gear.append(Gear.piece("helmet_2"))
	if not Profile.wear(Profile.gear.size() - 1):
		return "no se vistió el casco"
	p.armor = {"helmet": Profile.worn["helmet"], "vest": Profile.worn["vest"]}
	var before := float(Profile.worn["helmet"].dur)
	var blocked := p._armor_absorb("head", 40.0, {})
	if absf(blocked - 12.0) > 0.01 or float(Profile.worn["helmet"].dur) >= before:
		return "el casco nivel 2 debía frenar 12 de 40 y gastarse (frenó %.1f)" % blocked
	Profile.worn["helmet"].dur = 0.0
	if p._armor_absorb("head", 40.0, {}) != 0.0:
		return "un casco destruido no debe proteger"
	var ap := p._armor_absorb("torso", 40.0, {"ammo_fx": {"type": "ap"}})
	if absf(ap - 40.0 * 0.45 * 0.5) > 0.01:
		return "la munición perforante debía ignorar la mitad (%.1f)" % ap
	Profile.reset()
	return ""

func g_mochila(p: Actor) -> String:
	# la mochila liviana y el arma larga colgada de su costado (sólo cuando no está en la mano)
	p.give_weapon("primary", "m4a1")
	p.give_weapon("secondary", "m1911")
	p.pack_id = "pack_3"
	p.equip("primary")
	var root := p.skel.get_node_or_null("BackGear")
	if root == null or root.get_node_or_null("Pack") == null:
		return "no apareció la mochila"
	var tris := 0
	for mi in root.get_node("Pack").find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			tris += int(m.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3)
	if tris > 700:
		return "la mochila pesa %d triángulos (debe ser liviana)" % tris
	var hp := root.get_node_or_null("Hang_primary") as Node3D
	if (hp != null and hp.visible) or root.get_node_or_null("Hang_secondary") != null:
		return "con el fusil en la mano no debe colgar nada (la pistola no se cuelga)"
	p.equip("secondary")
	hp = root.get_node_or_null("Hang_primary") as Node3D
	if hp == null or not hp.visible:
		return "con la pistola en la mano debe colgar el fusil"
	p.pack_id = ""
	BackGear.update(p)
	await _wait_phys(2)
	if p.skel.get_node_or_null("BackGear") != null and not p.skel.get_node("BackGear").is_queued_for_deletion():
		return "sin mochila no debe quedar nada colgado"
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

func g_curacion(p: Actor) -> String:
	await _place(p, Vector3(4.0, 0.05, 0))
	p.max_health = 3000.0
	p.health = 2500.0                                     # las hemorragias de la prueba son enormes: que no muera a mitad
	p.inventory.items.clear()
	p.injuries = Injuries.new()
	p.injuries.bleeds = [
		{"rate": 4.0, "treat": "medkit", "text": "aorta", "src": null}, {"rate": 1.0, "treat": "bandage", "text": "muslo", "src": null},
		{"rate": 0.6, "treat": "bandage", "text": "antebrazo", "src": null}, {"rate": 0.5, "treat": "bandage", "text": "pantorrilla", "src": null},
		{"rate": 2.0, "treat": "surgical", "text": "hígado", "src": null}, {"rate": 1.5, "treat": "surgical", "text": "pulmón", "src": null}, {"rate": 1.0, "treat": "surgical", "text": "riñón", "src": null}]
	var ws := p.injuries.wounds()
	if str(ws[0].label) != "aorta" or Injuries.severity_name(float(ws[0].sev)) != "GRAVE":
		return "la herida más grave debía ser la aorta (%s)" % str(ws[0].label)
	# venda: 1,5 puntos de lo más grave que cubre (el muslo entero y parte del antebrazo); no toca la aorta ni los órganos
	p.inventory.add("bandage", 2)
	if not p.use_medical("bandage"):
		return "no pudo usar la venda"
	await _wait_phys(30)
	var mid := p.injuries.bleeding                       # a mitad de camino ya bajó algo (se cura de a poco)
	await _wait_phys(260)
	var texts: Array = p.injuries.bleeds.map(func(b): return str(b.text))
	if "muslo" in texts or not ("aorta" in texts and "hígado" in texts):
		return "la venda debía quitar el muslo y dejar aorta y órganos: %s" % str(texts)
	if mid <= p.injuries.bleeding:
		return "la curación debía ser gradual (%.2f → %.2f)" % [mid, p.injuries.bleeding]
	# botiquín: 3,5 puntos en la aorta: queda reducida, no curada; hace falta otro
	p.inventory.add("medkit", 2)
	p.use_medical("medkit")
	await _wait_phys(300)
	var aorta := 0.0
	for b in p.injuries.bleeds:
		if str(b.text) == "aorta":
			aorta = float(b.rate)
	if absf(aorta - 0.5) > 0.05:
		return "tras un botiquín la aorta debía quedar en 0,5 (%.2f)" % aorta
	if p.inventory.count("medkit") != 1 or p.charge.has("medkit"):
		return "el primer botiquín debía gastarse entero (cuenta %d, carga %s)" % [p.inventory.count("medkit"), str(p.charge.get("medkit"))]
	p.use_medical("medkit")
	await _wait_phys(300)
	for b in p.injuries.bleeds:
		if str(b.text) == "aorta":
			return "con el segundo botiquín la aorta debía curarse (rate %s, charge %s, cuenta %d, estado %s)" % [str(b.rate), str(p.charge), p.inventory.count("medkit"), Actor.State.keys()[p.state]]
	# la herida chica sólo gasta lo que necesita: al botiquín le quedan 3,0 de 3,5 puntos y sigue en el inventario
	if p.inventory.count("medkit") != 1 or float(p.charge.get("medkit", 9.0)) >= 3.5 or float(p.charge.get("medkit", 0.0)) <= 0.5:
		return "al botiquín le debía quedar una parte (%s) y 1 unidad (%d)" % [str(p.charge.get("medkit")), p.inventory.count("medkit")]
	if absf(p.charge_fraction("medkit") - float(p.charge["medkit"]) / 3.5) > 0.01:
		return "fracción del botiquín mal calculada"
	# kit quirúrgico: 3,0 puntos en como mucho 2 órganos (los más graves): hígado 2,0 y pulmón 1,0 de 1,5; el riñón no se toca
	p.inventory.add("surgical_kit", 1)
	p.use_medical("surgical_kit")
	await _wait_phys(420)
	var kid := 0.0
	var lung := 0.0
	for b in p.injuries.bleeds:
		if str(b.text) == "riñón":
			kid = float(b.rate)
		if str(b.text) == "pulmón":
			lung = float(b.rate)
	if absf(kid - 1.0) > 0.01 or absf(lung - 0.5) > 0.05:
		return "el kit debía curar el hígado, achicar el pulmón a 0,5 y no tocar el riñón (%.2f / %.2f)" % [lung, kid]
	# interrumpir la curación a la mitad: lo aplicado se mantiene y el consumible conserva lo que no se gastó
	p.injuries.bleeds = [{"rate": 1.2, "treat": "bandage", "text": "muslo", "src": null}, {"rate": 0.9, "treat": "bandage", "text": "hombro", "src": null}]
	p.charge.clear()
	p.inventory.items.clear()
	p.inventory.add("bandage", 1)
	var tot0 := p.injuries.bleeding
	p.use_medical("bandage")
	await _wait_phys(55)
	p.inp.move = Vector2(1, 0)                           # se va: la curación se corta
	await _wait_phys(30)
	p.inp.move = Vector2.ZERO
	var tot1 := p.injuries.bleeding
	var left := float(p.charge.get("bandage", 0.0))
	if tot1 >= tot0 - 0.05 or tot1 <= 0.05:
		return "al interrumpirse debía quedar curado a medias (%.2f → %.2f)" % [tot0, tot1]
	if left <= 0.05 or left >= 1.5 or p.inventory.count("bandage") != 1:
		return "la venda debía quedar usada a medias (%.2f puntos, %d unidades)" % [left, p.inventory.count("bandage")]
	# se retoma con lo que queda
	await _wait_phys(40)
	p.use_medical("bandage")
	await _wait_phys(250)
	if p.injuries.bleeding > 0.05 and p.inventory.count("bandage") > 0 and not p.charge.has("bandage"):
		return "la venda retomada debía seguir curando"
	# sin el elemento no se puede
	p.charge.clear()
	p.inventory.items.clear()
	if p.heal_wound(p.injuries.wounds()[0]) == "":
		return "sin consumible no debía poder curar"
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

## Tiempo real por cuadrantes: celdas, vecinos, quién manda qué y a qué ritmo, mensajes compactos y el protocolo Phoenix (sin red).
func g_red(_p: Actor) -> String:
	var g := InterestGrid
	var a := g.cell_of(Vector3(13.0, 0.5, 0), 4.5, 5, 5)
	if a != Vector2i(0, 1):
		return "celda de (13, 0,5) debía ser piso 0, columna 1 (%s)" % str(a)
	if g.cell_of(Vector3(13.0, 9.2, 0), 4.5, 5, 5) != Vector2i(2, 1):
		return "el piso se calcula por altura"
	if g.cell_of(Vector3(500.0, -3.0, 0), 4.5, 5, 5) != Vector2i(0, 4):
		return "fuera del mapa debe quedar en el borde"
	var nb := g.listen_cells(Vector2i(1, 2), 5, 5)
	if nb.size() != 5 or not (Vector2i(1, 1) in nb and Vector2i(1, 3) in nb and Vector2i(0, 2) in nb and Vector2i(2, 2) in nb):
		return "vecinas mal: %s" % str(nb)
	if g.listen_cells(Vector2i(0, 0), 5, 5).size() != 3:
		return "en la esquina sólo hay 3 celdas (propia, derecha y arriba)"
	if g.listen_cells(Vector2i(1, 2), 5, 5, g.HB_RING).size() != 7 or g.channel_beat("torre", 1, Vector2i(1, 2)) != "h:torre:1:1_2":
		return "los latidos se escuchan a 2 columnas (7 celdas con los pisos vecinos)"
	if g.tier_of(Vector2i(1, 2), Vector2i(1, 3)) != g.Tier.NEAR or g.tier_of(Vector2i(1, 2), Vector2i(1, 4)) != g.Tier.APPROACH or g.tier_of(Vector2i(0, 0), Vector2i(0, 3)) != g.Tier.FAR:
		return "los niveles de cercanía no coinciden"
	if g.tier_of(Vector2i(0, 2), Vector2i(2, 2)) != g.Tier.FAR:
		return "dos pisos de diferencia cuentan como lejos"
	if g.publish_fast(Vector2i(1, 1), [Vector2i(1, 4)]) or not g.publish_fast(Vector2i(1, 1), [Vector2i(1, 3)]):
		return "sólo se manda posición rápida si hay alguien a 2 celdas o menos"
	if g.heartbeat_period(true) >= g.heartbeat_period(false) or g.pos_period(true) >= g.pos_period(false) or g.global_period(true) <= g.heartbeat_period(false):
		return "quieto debe mandar menos seguido que en movimiento"
	# ritmo adaptativo: con más gente cerca se manda menos seguido (entre 1 y 5 por s); quieto, un aviso cada 3 s
	if absf(g.pos_period(true, 1) - 0.2) > 0.001 or g.pos_period(true, 3) <= g.pos_period(true, 1) or absf(g.pos_period(true, 9) - 1.0) > 0.001 or g.pos_period(false, 1) != 3.0:
		return "ritmo adaptativo: 1 cerca %.2f s, 3 cerca %.2f s, 9 cerca %.2f s, quieto %.2f s" % [g.pos_period(true, 1), g.pos_period(true, 3), g.pos_period(true, 9), g.pos_period(false, 1)]
	if g.near_count(Vector2i(1, 1), [Vector2i(1, 3), Vector2i(1, 4), Vector2i(1, 1)]) != 2:
		return "near_count debía contar los de 2 celdas o menos"
	# mensajes compactos: ida y vuelta con 5 cm de precisión y pocos bytes
	var m := g.pack("abcdef0123456", Vector3(12.34, 4.56, 0.0), -3.7, 5, -1.0)
	var u := g.unpack(m)
	if absf(u.pos.x - 12.35) > 0.06 or absf(u.pos.y - 4.55) > 0.06 or absf(u.vel + 3.7) > 0.06 or u.flags != 5 or u.facing != -1.0 or u.id != "abcdef01":
		return "ida y vuelta de la posición: %s" % str(u)
	if JSON.stringify(m).length() > 70:
		return "el mensaje de posición pesa %d bytes (debe ser compacto)" % JSON.stringify(m).length()
	if g.shot_sound(12.0) != "bv_pistol_shot" or g.shot_sound(60.0) != "bv_dmr_shot" or g.shot_sound(90.0) != "bv_sniper_shot":
		return "sonido de disparo por radio"
	if g.channel_cell("torre", 2, Vector2i(1, 3)) != "c:torre:2:1_3" or g.channel_global("torre", 2) != "g:torre:2":
		return "nombres de canal (los usan las políticas RLS: g:% y c:%)"
	# protocolo Phoenix: un join aceptado y un broadcast recibido
	var s := PhoenixSocket.new()
	var log := []
	s.joined.connect(func(t): log.append("joined:" + t))
	s.broadcast_received.connect(func(t, e, p): log.append("%s|%s|%s" % [t, e, str(p.get("i", ""))]))
	s._open = true
	s.join("g:torre:1")
	var ref := str(s._join_ref["g:torre:1"])
	s.handle_message({"topic": "realtime:g:torre:1", "event": "phx_reply", "ref": ref, "payload": {"status": "ok", "response": {}}})
	s.handle_message({"topic": "realtime:g:torre:1", "event": "broadcast", "payload": {"type": "broadcast", "event": "hb", "payload": {"i": "zz"}}})
	if log != ["joined:g:torre:1", "g:torre:1|hb|zz"]:
		return "protocolo Phoenix: %s" % str(log)
	s.free()
	return ""

## La malla de cuadrantes con un socket simulado: sala, canales de celdas, quién manda posición rápida, fantasmas cercanos y ruido.
func g_malla(p: Actor) -> String:
	await _place(p, Vector3(13.0, 0.05, 0))
	var sock := PhoenixSocket.new()
	sock.capture_mode = true
	sock.base_url = "https://x.supabase.co"
	var onl := OnlineClient.new()
	add_child(sock)
	add_child(onl)                                      # (su _ready crea su propio socket: se reemplaza después)
	onl.cfg = {"max_players_room": 20}
	onl.socket = sock
	onl.user_id = "aaaaaaaa-1111"
	var mesh := NetMesh.new()
	add_child(mesh)
	mesh.start(onl, p, self, "torre", 4.5, 60.0, 6)
	var ack := func():                                  # el servidor acepta todos los joins pendientes
		for name in sock._join_ref.keys():
			if sock._topics.get(name, "") == "pending":
				sock.handle_message({"topic": "realtime:" + name, "event": "phx_reply", "ref": sock._join_ref[name], "payload": {"status": "ok", "response": {}}})
	ack.call()
	await get_tree().create_timer(1.8).timeout
	ack.call()
	await get_tree().create_timer(0.3).timeout
	ack.call()
	var joins: Array = sock.captured.filter(func(m): return m.event == "phx_join").map(func(m): return str(m.topic))
	var err := ""
	if mesh._state != "running":
		err = "la malla debía quedar corriendo (%s, censo %.2f, unidos %s, joins %s)" % [mesh._state, mesh._census_t, str(sock.joined_topics()), str(joins)]
	elif not ("realtime:g:torre:1" in joins and "realtime:c:torre:1:0_1" in joins and "realtime:c:torre:1:0_2" in joins and "realtime:c:torre:1:1_1" in joins and "realtime:h:torre:1:0_3" in joins and "realtime:h:torre:1:0_0" in joins):
		err = "debía unirse al global y a su celda y vecinas: %s" % str(joins)
	elif sock.captured.filter(func(m): return m.event == "broadcast" and m.payload.event == "hello").size() != 1:
		err = "debía saludar una sola vez"
	elif sock.captured.any(func(m): return m.event == "broadcast" and m.payload.event == "p"):
		err = "solo en su sala no debe mandar posición rápida"
	if err == "":
		# un jugador lejano (columna 4): sólo se registra, sin fantasma ni mensajes rápidos
		sock.handle_message({"topic": "realtime:g:torre:1", "event": "broadcast", "payload": {"type": "broadcast", "event": "hb", "payload": InterestGrid.pack("bbbbbbbb", Vector3(52.0, 0.0, 0), 0.0, 0, 1.0)}})
		await get_tree().create_timer(0.4).timeout
		if mesh.peers.size() != 1 or mesh.ghosts.size() != 0 or sock.captured.any(func(m): return m.event == "broadcast" and m.payload.event == "p"):
			err = "lejos: debía registrarlo sin fantasma ni posición rápida (peers %d, fantasmas %d)" % [mesh.peers.size(), mesh.ghosts.size()]
	if err == "":
		# se acerca (celda vecina): aparece su fantasma y empieza la posición rápida por el canal de su celda
		sock.handle_message({"topic": "realtime:c:torre:1:0_2", "event": "broadcast", "payload": {"type": "broadcast", "event": "p", "payload": InterestGrid.pack("bbbbbbbb", Vector3(26.0, 0.0, 0), -2.0, 0, -1.0)}})
		await get_tree().create_timer(0.5).timeout
		if mesh.ghosts.size() != 1:
			err = "cerca: debía aparecer su fantasma"
		elif not sock.captured.any(func(m): return m.event == "broadcast" and m.payload.event == "p" and str(m.topic) == "realtime:c:torre:1:0_1"):
			err = "con alguien cerca debía mandar su posición por el canal de su celda"
	if err == "":
		# un disparo propio se manda como evento de ruido por el canal global; los pasos no
		NoiseBus.emit_noise(p.global_position, 12.0, p)
		NoiseBus.emit_noise(p.global_position, 45.0, p)
		var noises: Array = sock.captured.filter(func(m): return m.event == "broadcast" and m.payload.event == "noise")
		if noises.size() != 1 or int(noises[0].payload.payload.r) != 45:
			err = "sólo el ruido fuerte (45 m) debía mandarse como evento (%d)" % noises.size()
	mesh.stop()
	if err == "" and not sock.captured.any(func(m): return m.event == "broadcast" and m.payload.event == "bye"):
		err = "al salir debía avisar"
	mesh.queue_free()
	onl.queue_free()
	sock.queue_free()
	return err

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

## IA de los rivales: nivel progresivo, saqueo de cajas y cambio de piso por escalera.
func g_bots(p: Actor) -> String:
	var prev := -1.0
	for lv in range(1, BotLevel.MAX + 1):
		var pr := BotLevel.params(lv)
		if float(pr.reaction) >= prev and prev >= 0.0:
			return "el nivel %d no reacciona más rápido que el anterior" % lv
		prev = float(pr.reaction)
	if BotLevel.level_for(0, 0) != 1 or BotLevel.level_for(30, 30) != BotLevel.MAX or BotLevel.level_for(3, 1) != 3:
		return "el nivel debe empezar en 1, subir con las extracciones y partidas y topar en %d" % BotLevel.MAX
	var boxes: Array = []
	for n in get_tree().get_nodes_in_group("interactables"):
		if n is LootContainer and not (n as LootContainer).is_open:
			boxes.append(n)
	if boxes.size() < 3:
		return "el mapa debía tener cajas"
	# un enemigo de nivel 8 cerca de una caja: la saquea solo
	var box: LootContainer = boxes[0]
	var e: Actor = null
	for c in g.tower.enemies:
		if is_instance_valid(c) and not c.is_dead():
			e = c
			break
	var brain: BotBrain = null
	for c in e.get_children():
		if c is BotBrain:
			brain = c
	BotLevel.apply_one(e, 8)
	if brain.level != 8 or brain.reaction > 0.45:
		return "el nivel no llegó al cerebro del enemigo"
	await _place(p, Vector3(float(g.tower.data.width) - 2.0, 0.1, 0))   # el jugador, lejos y en el mismo piso (los pisos lejanos se apagan)
	e.global_position = Vector3(box.global_position.x - 3.0, box.global_position.y + 0.1, 0)
	e.velocity = Vector3.ZERO
	brain.state = BotBrain.S.PATROL
	brain.greed = 1.0
	for o in boxes:
		if o != box:
			(o as LootContainer).is_open = true               # que sólo quede esa caja
	brain.set_physics_process(true)
	var t := 0
	while not box.is_open and t < 1500:
		brain._idle_t = 5.0
		await get_tree().physics_frame
		t += 1
	brain.set_physics_process(false)
	if not box.is_open:
		return "el rival no saqueó la caja en %d cuadros (estado %d, meta %s)" % [t, brain.state, str(brain._goal)]
	# sin cajas en el piso: busca una escalera de mano y cambia de piso
	var lad: Ladder = null
	for n in get_tree().get_nodes_in_group("ladders"):
		if absf((n as Ladder).bottom_y) < 0.5:
			lad = n
			break
	if lad == null:
		return ""                                                  # (mapa sin escalera de mano en planta baja)
	for o in boxes:
		(o as LootContainer).is_open = true
	e.global_position = Vector3(lad.global_position.x - 2.5, lad.bottom_y + 0.1, 0)
	e.velocity = Vector3.ZERO
	brain.state = BotBrain.S.PATROL
	brain._ignore.clear()
	brain.set_physics_process(true)
	t = 0
	while e.global_position.y < lad.bottom_y + 2.5 and t < 3000:
		brain._idle_t = 5.0
		await get_tree().physics_frame
		t += 1
	brain.set_physics_process(false)
	if e.global_position.y < lad.bottom_y + 2.5:
		return "el rival no subió por la escalera (y=%.2f, estado %d, meta %s, x %.1f vs %.1f)" % [e.global_position.y, brain.state, str(brain._goal), e.global_position.x, lad.global_position.x]
	return ""

func g_relleno(p: Actor) -> String:
	var r1 := RandomNumberGenerator.new()
	r1.seed = 777
	var r2 := RandomNumberGenerator.new()
	r2.seed = 777
	var a := NameGen.batch(r1, 20)
	var a2 := NameGen.batch(r2, 20)
	if a != a2 or a.size() != 20:
		return "los apodos con la misma semilla deben ser iguales y 20 distintos (%d)" % a.size()
	for n in a:
		if str(n).length() < 3 or str(n).length() > 20 or not RegEx.create_from_string("^[A-Za-z0-9_ .-]+$").search(str(n)):
			return "apodo inválido: %s" % str(n)
	var keys := Achievements.evaluate({"result": "extraido", "kills": 0, "loot": 21000, "secs": 700})
	for want in ["primera_extraccion", "botin_5000", "botin_20000", "fantasma", "maraton"]:
		if not (want in keys):
			return "faltó el logro %s (%s)" % [want, str(keys)]
	if "cazador" in Achievements.evaluate({"result": "muerto", "kills": 4, "loot": 0, "secs": 100}) or not ("cazador" in Achievements.evaluate({"result": "muerto", "kills": 5, "loot": 0, "secs": 100})):
		return "cazador exige 5 bajas"
	for k in Achievements.defs():
		if not RegEx.create_from_string("^[a-z0-9_]{3,40}$").search(str(k)):
			return "la clave del logro %s no cumple lo que acepta el servidor" % str(k)
	var t := g.tower
	var total := 0
	for e in t.enemies:
		if is_instance_valid(e) and not e.is_dead():
			total += 1                                   # los muertos de pruebas anteriores no se reemplazan
	if total < 3:
		return "el mapa debía tener enemigos para tomar su lugar"
	var rb := OperatorBots.new()
	add_child(rb)
	rb.setup(t, p, 4242, 10, 1, true)
	var made := rb.bots.size()
	if made != mini(9, total) or t.enemies.size() < total:
		return "el relleno debía tomar el lugar de enemigos (rellenos %d de %d, enemigos %d → %d)" % [made, mini(9, total), total, t.enemies.size()]
	var nm := {}
	for bot in rb.bots:
		var lbl := str(bot.get_meta("display_name", ""))
		if lbl == "" or nm.has(lbl):
			return "cada relleno debe tener su apodo distinto"
		nm[lbl] = true
	rb.set_humans(1 + made - 2)                      # entran humanos: se van saliendo rellenos
	if rb.alive_count() != 2 + (9 - made) and rb.alive_count() != 2:
		return "con %d humanos debían quedar %d rellenos (%d)" % [1 + made - 2, 10 - (1 + made - 2), rb.alive_count()]
	rb.set_humans(10)
	if rb.alive_count() != 0:
		return "con la sala llena de humanos no debe quedar ningún relleno"
	rb.enabled = false
	rb.set_humans(1)
	if rb.alive_count() != 0:
		return "con los rellenos desactivados no debe haber ninguno"
	rb.queue_free()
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
	Profile.worn["vest"].dur = 10.0
	var rc := Progression.repair_cost("vest")
	cr = Profile.credits
	if rc <= 0 or not Progression.repair("vest") or Profile.credits != cr - rc or float(Profile.worn["vest"].dur) != float(Gear.def("vest_1").dur):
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

## PARTIDA RÁPIDA: sale con equipo prestado (el depósito no se toca), si mueren todos los rivales gana, cobra el premio y no guarda botín.
func g_rapida(_p: Actor) -> String:
	Profile.reset()
	var snap := JSON.stringify([Profile.supplies, Profile.ammo, Profile.contents, Profile.owned])
	var cr := Profile.credits
	var q := Game.new()
	q.mode = "rapida"
	var got := {}
	q.match_over.connect(func(r): got.merge(r))
	add_child(q)
	await _wait_phys(20)
	if not Profile.raid.is_empty():
		q.queue_free()
		return "la partida rápida no debe abrir una partida con riesgo"
	var pr: Firearm = q.player.weapons.get("primary")
	if pr == null or pr.reserve <= 0 or q.player.inventory.count("bandage") <= 0:
		q.queue_free()
		return "el equipo prestado no llegó (arma %s)" % str(pr)
	if JSON.stringify([Profile.supplies, Profile.ammo, Profile.contents, Profile.owned]) != snap:
		q.queue_free()
		return "la partida rápida sacó cosas del depósito"
	q.player.inventory.add("hard_drive", 3)               # lo encontrado no se cobra
	for e in q.tower.enemies:
		if is_instance_valid(e) and not e.is_dead():
			e.take_damage({"damage": 9999.0, "type": "bullet", "zone": "head", "shooter": q.player})
	for i in 30:
		await _wait_phys(2)
		if not got.is_empty():
			break
	q.queue_free()
	if got.is_empty() or not bool(got.get("win", false)):
		return "eliminar a todos debía ganar la partida rápida (%s)" % str(got)
	var qc := Progression.cfg("quick")
	var expect := int(qc.cr_play) + int(qc.cr_win) + int(qc.cr_kill) * int(got.kills)
	var paid := Profile.credits - cr - int(got.progress.contract_cr) - int(got.progress.level_cr)
	if paid != expect:
		return "premio de la partida rápida: %d, esperado %d" % [paid, expect]
	if JSON.stringify([Profile.supplies, Profile.ammo, Profile.contents, Profile.owned]) != snap:
		return "la partida rápida cambió el depósito al terminar"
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

func _aim_at(cg: CampaignGame, p: Vector3) -> void:
	cg.camera.aim = p
	await get_tree().process_frame
	await get_tree().process_frame

func _wait_ready(cg: CampaignGame) -> void:
	for i in 2000:
		if cg.sniper.can_fire():
			return
		await get_tree().process_frame

func _wait_cine(cg: CampaignGame, skip := true) -> void:
	var until := Time.get_ticks_msec() + 20000        # por tiempo real, no por cuadros: en CI los cuadros van más rápido que 60/s
	while Time.get_ticks_msec() < until:
		if not cg.sniper.flying and cg.bullet_time.phase == "":
			return
		if skip and cg.bullet_time.phase != "":
			cg.bullet_time.skip()
		await get_tree().process_frame

func g_campana(_p: Actor) -> String:
	var cg := CampaignGame.new()
	var got := {}
	cg.match_over.connect(func(r): got.merge(r))
	add_child(cg)
	await _wait_phys(15)
	cg.radio.muted = true
	cg.camera.steady = true
	if cg.stage != "intro" or not cg.hud.letterbox:
		cg.queue_free()
		return "la misión debía empezar con la apertura de película (etapa %s)" % cg.stage
	cg.skip_intro()
	await _wait_phys(5)
	if cg.stage != "exterior" or cg.camera.override_active:
		cg.queue_free()
		return "saltar la apertura no devolvió la mira (etapa %s)" % cg.stage
	var err := await _campana_checks(cg)
	cg.queue_free()
	Engine.time_scale = 1.0
	await _wait_phys(5)
	if err != "":
		return err
	# Lobo muere: misión fallida
	var c2 := CampaignGame.new()
	add_child(c2)
	await _wait_phys(10)
	c2.lobo.take_damage({"damage": 9999.0, "type": "bullet", "zone": "head"})
	await _wait_phys(5)
	var failed := c2.over and c2.radio._last.has("condor/mission_fail")
	c2.queue_free()
	Engine.time_scale = 1.0
	await _wait_phys(5)
	if not failed:
		return "la muerte de Lobo debía terminar la misión como fallida"
	return ""

func _campana_checks(cg: CampaignGame) -> String:
	if cg.guards.size() != Chapter1.guards().size() or cg.lobo.global_position.x > -30.0:
		return "nivel mal armado: %d guardias, Lobo en %s" % [cg.guards.size(), str(cg.lobo.global_position)]
	for gid in cg.guards:
		if OperatorBrain._brain(cg.guards[gid]).route.is_empty():
			return "el guardia %s no tiene rutina" % gid
	# órdenes: marcar NO mueve; avanzar recorre los puntos en orden y se detiene en el último
	var x0 := cg.lobo.global_position.x
	cg.mark(Vector3(-34.0, 2.0, 0))
	cg.mark(Vector3(-31.0, 0.8, 0))
	await _wait_phys(40)
	if absf(cg.lobo.global_position.x - x0) > 0.3:
		return "marcar puntos movió a Lobo (de %.2f a %.2f)" % [x0, cg.lobo.global_position.x]
	if absf((cg.brain.points[0] as Vector3).y) > 0.01:
		return "el punto marcado no se apoyó en el suelo: %s" % str(cg.brain.points[0])
	cg.order("avanzar")
	for i in 600:
		await _wait_phys(2)
		if not cg.brain.moving:
			break
	if absf(cg.lobo.global_position.x + 31.0) > 0.7 or not cg.brain.points.is_empty():
		return "AVANZAR no llevó a Lobo al último punto (x = %.2f, quedan %d)" % [cg.lobo.global_position.x, cg.brain.points.size()]
	# escalera: un punto en el P1 lo hace ir a la escalera de mano y subir solo (guardias quietos para la prueba)
	for gid in cg.guards:
		cg.guards[gid].process_mode = Node.PROCESS_MODE_DISABLED
	cg.lobo.global_position = Vector3(29.0, 0.05, 0)
	cg.lobo.velocity = Vector3.ZERO
	await _wait_phys(10)
	cg.mark(Vector3(24.0, 5.5, 0))
	cg.order("avanzar")
	for i in 900:
		await _wait_phys(2)
		if not cg.brain.moving:
			break
	if cg.lobo_floor() != 1 or absf(cg.lobo.global_position.x - 24.0) > 0.8:
		return "Lobo no subió por la escalera al punto del P1 (piso %d, x %.2f)" % [cg.lobo_floor(), cg.lobo.global_position.x]
	for gid in cg.guards:
		cg.guards[gid].process_mode = Node.PROCESS_MODE_INHERIT
	cg.lobo.global_position = Vector3(-44.0, 0.05, 0)
	await _wait_phys(5)
	# balística: a 300 m la bala cae y el viento la corre; aim_for compensa (lo que hace el jugador con las marcas)
	var rng := cg.camera.origin.distance_to(Vector3(-20.0, 1.5, 0))
	if rng < 280.0 or rng > 330.0:
		return "la mira debía estar a ~300 m (%.0f m)" % rng
	var straight := cg.sniper.impact_on_plane(Vector3(-20.0, 1.5, 0))
	if straight.y > 1.5 - 0.25 or straight.y < 1.5 - 1.2:
		return "a 300 m con cero a 100 m la bala debía caer 0,3–1,2 m (pega en y = %.2f)" % straight.y
	cg.sniper.elevation_mil = cg.sniper.dial_for(rng)
	var dialed := cg.sniper.impact_on_plane(Vector3(-20.0, 1.5, 0))
	cg.sniper.elevation_mil = 0.0
	if absf(dialed.y - 1.5) > 0.08:
		return "la torreta ajustada a la distancia no compensó la caída (y = %.2f)" % dialed.y
	if absf(straight.x + 20.0) < 0.05:
		return "el viento no corrió la bala (x = %.2f)" % straight.x
	# disparo errado (a la pared): la bala vuela en vivo y no hay cámara lenta
	await _aim_at(cg, Vector3(30.0, 11.5, 0))
	var landed := {}
	var on_land := func(sm: Dictionary): landed.merge(sm, true)
	cg.sniper.landed.connect(on_land)
	cg.sniper.fire()
	var slow := false
	for i in 120:
		await _wait_phys(1)
		slow = slow or TimeFx.active or cg.sniper.flying or cg.bullet_time.phase != ""
		if not cg.sniper.in_air:
			break
	if slow or landed.is_empty() or int(landed.bodies) != 0:
		return "un disparo errado no debe tener cámara lenta (lenta %s, terminó %s)" % [slow, str(landed)]
	# impacto: toma de la bala en vuelo (al entrar en el último tramo) y después la toma por dentro del cuerpo
	var tgt: Actor = cg.guards["p1_centinela"]
	OperatorBrain._brain(tgt).process_mode = Node.PROCESS_MODE_DISABLED     # quieto (desactivar el Actor lo saca de la física)
	await _wait_ready(cg)
	await _aim_at(cg, cg.sniper.aim_for(_zone_pos(tgt, "torso")))
	var pv := cg.sniper.preview()
	if str(pv.kind) != "hit" or pv.actor != tgt:
		return "la mira (compensada) sobre el centinela no le pegaría: %s en %s (%s) · blanco %s" % [str(pv.get("kind")), str(pv.get("point")), str(pv.get("body")), str(_zone_pos(tgt, "torso"))]
	cg.sniper.fire()
	var saw_fly := false
	for i in 120:
		await _wait_phys(1)
		if cg.sniper.flying:
			saw_fly = true
			break
	if not saw_fly:
		return "un impacto debía mostrar la bala en vuelo"
	var saw_kill := false
	var until_kill := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until_kill:
		await get_tree().process_frame
		if cg.bullet_time.phase == "kill":
			saw_kill = true
			break
	if not saw_kill or tgt.last_hit_info.is_empty():
		return "después del vuelo no hubo toma del impacto (fase %s)" % cg.bullet_time.phase
	await _wait_cine(cg)
	OperatorBrain._brain(tgt).process_mode = Node.PROCESS_MODE_INHERIT
	# impacto que NO mata: también tiene su toma
	var hurt: Actor = cg.guards["p2_fondo"]
	hurt.take_damage({"damage": 5.0, "type": "bullet", "zone": "arm", "point": _zone_pos(hurt, "arm"), "dir": Vector3(-0.86, 0, -0.5), "sniper": true})
	await get_tree().process_frame
	if hurt.is_dead() or cg.bullet_time.phase != "kill":
		return "un impacto que no mata también debía tener toma (fase %s)" % cg.bullet_time.phase
	await _wait_cine(cg)
	# dos de un tiro: la pareja del P0 en carriles distintos, uno detrás del otro; la bala atraviesa al de adelante
	var a: Actor = cg.guards["p0_a"]
	var b: Actor = cg.guards["p0_b"]
	for g in [a, b]:
		OperatorBrain._brain(g).process_mode = Node.PROCESS_MODE_DISABLED
		(g as Actor).inp = ActorInput.new()                  # de pie y quietos (sin lo último que pedía el cerebro)
		(g as Actor).facing = 1.0
		(g as Actor).velocity = Vector3.ZERO
		(g as Actor).crouching = false
	b.global_position = a.global_position
	await _wait_phys(40)                                   # que se acomoden (pose quieta) antes de medir
	for g in [a, b]:
		(g as Actor).velocity = Vector3.ZERO
	b.global_position = a.global_position                  # por si se corrió al pararse
	await _wait_phys(6)
	for g in [a, b]:
		for ap in (g as Actor).find_children("*", "AnimationPlayer", true, false):
			(ap as AnimationPlayer).pause()                # pose congelada: la respiración del reposo no mueve la cabeza
	b.global_position.x += _zone_pos(a, "head").x - _zone_pos(b, "head").x     # cabezas una detrás de la otra (cada pose inclina distinto)
	await _wait_phys(3)
	cg.sniper.skip_flight = true
	await _wait_ready(cg)
	await _aim_at(cg, cg.sniper.aim_for(_zone_pos(a, "head")))
	pv = cg.sniper.preview()
	if str(pv.kind) != "hit" or pv.actor != a or pv.get("behind") != b:
		return "la pareja en carriles no quedó alineada para la mira (%s en %s %s, detrás %s, cabeza %s)" % [str(pv.get("kind")), str(pv.get("point")), str(pv.get("body")), str(pv.get("behind")), str([_zone_pos(a, "head"), _zone_pos(b, "head"), pv.get("actor") == a])]
	var chain := []
	var on_imp := func(ri: Dictionary):
		if str(ri.kind) == "hit":
			chain.append([ri.actor, int(ri.chain), bool(ri.deformed), float(ri.speed)])
	cg.sniper.impact.connect(on_imp)
	cg.sniper.fire()
	await _wait_cine(cg)
	await _wait_phys(4)
	await _wait_cine(cg)
	cg.sniper.impact.disconnect(on_imp)
	# lo que pasa adentro es física (desvíos al azar en el hueso): se comprueba el mecanismo, no un resultado fijo
	var ex: Dictionary = a.last_hit_info.get("bullet_exit", {})
	var info_s := "cadena %s · a: %s %s · b: %s" % [str(chain), str(a.last_hit_info.get("injuries", [])), str(ex), str(b.last_hit_info.get("injuries", []))]
	if not a.is_dead():
		return "el tiro a la cabeza no mató al primero: " + info_s
	if ex.is_empty():
		if chain.size() > 1:
			return "la bala quedó adentro del primero pero siguió: " + info_s
	else:
		if chain.size() > 1:
			if chain[1][0] != b or int(chain[1][1]) != 1 or float(chain[1][3]) >= float(chain[0][3]) * 0.8:
				return "lo que salió del primero debía pegarle al segundo, más lento: " + info_s
			if bool(chain[1][2]) != (bool(ex.bone) or int(ex.deflected) > 0):
				return "la bala que tocó hueso debía llegar deformada al segundo (y entera si no): " + info_s
	if b.is_dead() != (cg.doubles == 1) or (b.is_dead() and not cg.radio._last.has("lobo/double")):
		return "dos de un tiro mal contado (b muerto %s, dobles %d): %s" % [b.is_dead(), cg.doubles, info_s]
	print("  dos de un tiro: ", "b muerto" if b.is_dead() else "b vivo", " · ", info_s)
	# trampa: el reflector cae sobre el guardia del patio
	var pat: Actor = cg.guards["patio"]
	var tr: CampaignTrap = cg.traps[0]
	pat.process_mode = Node.PROCESS_MODE_DISABLED
	pat.global_position = Vector3(tr.global_position.x + 0.3, 0.05, 0)
	await _wait_ready(cg)
	await _aim_at(cg, cg.sniper.aim_for(tr.target.global_position))
	pv = cg.sniper.preview()
	if str(pv.kind) != "trap":
		return "la mira en la cadena del reflector no la alcanzaría: %s" % str(pv.kind)
	cg.sniper.fire()
	pat.process_mode = Node.PROCESS_MODE_INHERIT
	for i in 300:
		await _wait_phys(1)
		if pat.is_dead():
			break
	await _wait_cine(cg)
	if not pat.is_dead() or not cg.radio._last.has("lobo/trap"):
		return "el reflector no aplastó al guardia (muerto %s)" % pat.is_dead()
	# cuerpo descubierto: un guardia que patrulla y ve un cuerpo va a mirar
	var dead: Actor = cg.guards["p3_lampara"]
	var w: Actor = cg.guards["p3_boveda"]
	dead.take_damage({"damage": 9999.0, "type": "bullet", "zone": "head"})
	await _wait_cine(cg)
	dead.global_position = Vector3(w.global_position.x - 3.0, dead.global_position.y, 0)
	w.facing = -1.0
	await _wait_phys(40)
	if OperatorBrain._brain(w).state == BotBrain.S.PATROL:
		return "el guardia de la bóveda no reaccionó al cuerpo"
	# caja fuerte, helicóptero y final
	for e in cg.tower.enemies:
		if is_instance_valid(e) and not e.is_dead():
			e.take_damage({"damage": 9999.0, "type": "bullet", "zone": "head"})
	await _wait_cine(cg)
	cg.stage = "edificio"
	cg.lobo.global_position = Vector3(Chapter1.VAULT_X + 0.5, Chapter1.FH * 3.0 + 0.05, 0)
	for i in 900:
		await _wait_phys(2)
		if cg.stage == "escape":
			break
	if cg.stage != "escape" or not cg.radio._last.has("lobo/package"):
		return "la caja fuerte no se abrió (etapa %s)" % cg.stage
	cg.heli_t = 0.05
	cg.lobo.global_position = Vector3(Chapter1.HELI_X + 0.5, Chapter1.FH * 4.0 + 0.05, 0)
	for i in 200:
		await _wait_phys(2)
		if cg.over:
			break
	if not cg.over or cg.heli == null or not cg.radio._last.has("condor/mission_ok"):
		return "el helicóptero no extrajo a Lobo (fin %s, heli %s)" % [cg.over, str(cg.heli)]
	return ""
