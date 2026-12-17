extends Node
## PRUEBA DE LA HACIENDA CON OPERADORES: carga el mapa con un estilo de render, pone 4 operadores apilados contra una puerta cerrada,
## el primero la empuja caminando (la hoja tiene que abrirse alejándose de él), otro patea una segunda puerta (rebote contra el tope),
## y compara la red de luz bajo una lámpara y en un pasillo oscuro. Saca fotos de cada paso y escribe las comprobaciones.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tests/hacienda_prueba.tscn -- <carpeta> [estilo]
const GameS := preload("res://systems/core/c90_game.gd")
const HMap := preload("res://systems/map/hacienda_map.gd")
const Luz := preload("res://systems/map/hacienda_luz.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
const Opt := preload("res://systems/map/c90_options.gd")

var out := "/tmp/hacienda"
var g
var fallas := 0

const MODOS_OK := ["negro", "penumbra", "frio", "linterna", "periferica"]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	var estilo: String = a[1] if a.size() > 1 else "luna"
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	Opt.altura = 11.0
	Opt.haces = 1                              # los haces están apagados por defecto: la prueba los enciende
	g = GameS.new()
	if estilo != "c90":                      # «c90» = el mapa C90 en emergencia roja (c90_game lo arma solo si están los assets)
		g.map_script = HMap
		g.map_estilo = estilo
		g.style_script = Luz
		g.style_always = true
	else:
		Opt.ambiente = 1
	add_child(g)
	await _w(30)
	g.controller.set_physics_process(false)
	var m = g.map
	print("HACIENDA estilo=", estilo, " colisiones=", m.solids, " puertas=", m.doors.size(), " luz_ok=", m.get("luz_ok"))
	_check(m.doors.size() > (30 if estilo != "c90" else 8), "hay puertas vivas")
	if estilo == "c90":
		_check(m.luz_ok and m.dir_h == m.DIR_R, "C90 cargó la emergencia roja con su red de luz")
	await _shot("1_base_A")

	# --- 4 operadores apilados contra una puerta cerrada interior; el primero la empuja caminando
	var door = _pick_door(m, false)
	var n: Vector3 = door.hinge.global_basis.z.normalized()
	var along: Vector3 = door.hinge.global_basis.x.normalized()
	var mid: Vector3 = door.hinge.global_position + along * door.width * 0.5
	var squad: Array = [g.player]
	for i in 3:
		var op = ActorS.new()
		op.name = "Op%d" % (i + 2)
		op.character_id = g.player.character_id
		op.team = 0
		g.add_child(op)
		var w = op.give_weapon("primary", "m4a1")
		w.mag = w.mag_cap()
		op.equip("primary")
		squad.append(op)
		g.npcs.append(op)                          # así c90_game les aplica la red de luz
	for i in squad.size():
		var op = squad[i]
		op.global_position = Vector3(mid.x, 0, mid.z) + n * (0.7 + 0.62 * i) + along * 0.1 * float(i % 2)
		op.velocity = Vector3.ZERO
		var f := -n
		op.aim_dir = Vector2(f.x, -f.z)
	g._restyle()                                    # red de luz ya (c90_game la repasa cada 1 s)
	var con := 0
	var mats := {}
	for mi in g.player.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("hacienda_luz"):
			con += 1
		elif mi.mesh:
			for i in mi.mesh.get_surface_count():
				var sm = mi.get_active_material(i)
				mats[str(sm.shader.resource_path) if sm is ShaderMaterial and sm.shader else str(sm)] = true
	print("RED DE LUZ en el operador: ", con, " mallas · otros materiales: ", mats.keys().slice(0, 6))
	g.camera.target = squad[0]
	g.camera._p = mid + Vector3(0, Opt.altura, 0)
	await _w(25)
	await _shot("2_fila_en_la_puerta_" + estilo)
	var lead = squad[0]
	for i in 70:
		lead.inp.move = Vector2(-n.x, n.z) * 0.6                    # caminar hacia la hoja (inp.move.y = −z)
		await get_tree().physics_frame
	lead.inp.move = Vector2.ZERO
	await _w(20)
	var tip: Vector3 = door.leaf.global_transform * Vector3(door.width, 0, 0)
	var lado_hoja: float = signf((tip - mid).dot(n))
	print("EMPUJE ángulo=%.1f  punta del lado %s  (el operador entró desde +n)" % [door.angle, "opuesto" if lado_hoja < 0 else "PROPIO"])
	_check(absf(door.angle) > 30.0, "la puerta se abre al empujarla caminando")
	_check(lado_hoja < 0.0, "la hoja se aleja de quien empuja")
	await _shot("3_empujada_" + estilo)
	# el resto de la fila entra
	for i in 420:
		for op in squad:
			op.inp.move = Vector2(-n.x, n.z) * 0.55
		await get_tree().physics_frame
	for op in squad:
		op.inp.move = Vector2.ZERO
	await _w(15)
	var dentro := 0
	for op in squad:
		if (op.global_position - mid).dot(n) < -0.2:
			dentro += 1
	print("FILA dentro=", dentro, "/4")
	for op in squad:
		print("  op ", op.name, " pos=", op.global_position, " lado(n)=%.2f" % (op.global_position - mid).dot(n), " along=%.2f" % (op.global_position - mid).dot(along))
	print("  puerta ángulo=%.1f ancho=%.2f" % [door.angle, door.width])
	await _shot("4_fila_adentro_" + estilo)

	# --- patada a otra puerta cerrada: se abre de golpe, rebota contra el tope y queda entornada
	var d2 = _pick_door(m, true, door)
	var n2: Vector3 = d2.hinge.global_basis.z.normalized()
	var mid2: Vector3 = d2.hinge.global_position + d2.hinge.global_basis.x.normalized() * d2.width * 0.5
	var kicker = squad[1]
	kicker.global_position = Vector3(mid2.x, 0, mid2.z) + n2 * 0.7
	g.camera.target = kicker
	g.camera._p = mid2 + Vector3(0, Opt.altura, 0)
	await _w(10)
	d2.swing(kicker, true)
	var maxa := 0.0
	for i in 90:
		maxa = maxf(maxa, absf(d2.angle))
		await get_tree().physics_frame
	print("PATADA máximo=%.0f° final=%.0f° (tope %.0f°)" % [maxa, d2.angle, d2.STOP])
	_check(maxa >= d2.STOP - 0.5 and absf(d2.angle) < d2.STOP - 5.0, "la patada llega al tope y rebota")
	await _shot("5_patada_" + estilo)
	# cerrar con la mano: vuelve al marco y se traba
	d2._rotate_to(0.0, 0.5)
	await _w(80)
	print("CERRAR ángulo=%.1f" % d2.angle)
	_check(absf(d2.angle) < 0.5, "al cerrar se traba en el marco")

	# --- red de luz: un operador bajo la lámpara más fuerte que quede y otro en lo más oscuro de un pasillo
	var img: Image = Luz.tex.get_image() if Luz.tex else null
	if img and img.get_width() > 4:
		var best := [-1.0, Vector3.ZERO]
		var worst := [9.0, Vector3.ZERO]
		for l in m.d.get("luces", []):
			var c: Array = l.c
			var p := Vector3(float(c[0]), 0, float(c[1]))
			var v := _lum(img, m.rect, p)
			if v > best[0]:
				best = [v, p]
		if m.d.get("luces", []).is_empty():                      # C90: no trae luces[]; el más claro es el píxel máximo dentro de un ambiente
			for f in m.d.pisos:
				if not f.has("n"):
					continue
				var xx := float(f.x) + 0.6
				while xx < float(f.x) + float(f.w) - 0.6:
					var zz := float(f.z) + 0.6
					while zz < float(f.z) + float(f.d) - 0.6:
						var pp := Vector3(xx, 0, zz)
						var vv := _lum(img, m.rect, pp)
						if vv > best[0]:
							best = [vv, pp]
						zz += 0.5
					xx += 0.5
		for f in m.d.pisos:
			if float(f.w) < 2.0 or float(f.d) < 2.0 or (estilo == "c90" and not f.has("n")):
				continue
			var p := Vector3(float(f.x) + float(f.w) * 0.5, 0, float(f.z) + float(f.d) * 0.5)
			var v := _lum(img, m.rect, p)
			if v < worst[0]:
				worst = [v, p]
		print("RED DE LUZ: más claro %.3f en %s · más oscuro %.3f en %s" % [best[0], best[1], worst[0], worst[1]])
		squad[2].global_position = best[1] + Vector3(0.6, 0, 0)
		squad[3].global_position = best[1] + Vector3(-0.6, 0, 0.4)
		g.camera.target = squad[2]
		g.camera._p = best[1] + Vector3(0, Opt.altura * 0.8, 0)
		await _w(20)
		await _shot("6_bajo_la_luz_" + estilo)
		squad[2].global_position = worst[1]
		squad[3].global_position = worst[1] + Vector3(0.8, 0, 0)
		g.camera.target = squad[2]
		g.camera._p = worst[1] + Vector3(0, Opt.altura * 0.8, 0)
		await _w(20)
		await _shot("7_en_lo_oscuro_" + estilo)
	if estilo == "c90":
		# --- haces de luz: abro una puerta del Salón y paro un operador en el haz
		var hn = g.haces_node
		_check(hn != null and hn.haces.size() >= 10, "hay haces de luz")
		var op = squad[2]
		op.global_position = Vector3(10.0, 0, 6.0)
		g.camera.target = op
		g.camera._p = Vector3(10.0, Opt.altura * 0.7, 6.0 + 7.0)
		await _w(25)
		await _shot("9_haces_c90")
		hn.activo = false
		await _w(10)
		await _shot("9b_sin_haces_c90")
		hn.activo = true
	if estilo == "c90":
		# --- prueba de haces: abrir una puerta hacia un cuarto SIN baliza (Estudio) y una puerta exterior; con y sin haces
		var marca := Node3D.new()
		add_child(marca)
		for esc in [["A_estudio", Vector2(5.75, 5.0), 100.0], ["B_exterior", Vector2(10.0, 14.0), 100.0], ["C_estudio_cerrada", Vector2(5.75, 5.0), 0.0], ["D_exterior_cerrada", Vector2(10.0, 14.0), 0.0]]:
			var best = null
			for dd in m.doors:
				if best == null or Vector2(dd.hinge.global_position.x, dd.hinge.global_position.z).distance_to(esc[1]) < Vector2(best.hinge.global_position.x, best.hinge.global_position.z).distance_to(esc[1]):
					best = dd
			best.vel = 0.0
			best._set_angle(esc[2])
			for o in squad:
				o.global_position = Vector3(-20, 0, -20)
			squad[0].global_position = Vector3(esc[1].x + 6.5, 0, esc[1].y - 1.0)       # el jugador (foco de carga del mapa) queda a un costado, fuera de cuadro
			g.player.visible = false
			marca.global_position = Vector3(esc[1].x, 0, esc[1].y)
			g.camera.set_process(false)
			var hh: float = Opt.altura * 0.62
			var cp := Vector3(esc[1].x, hh, esc[1].y + hh / tan(deg_to_rad(Opt.tilt)))
			g.camera.global_transform = Transform3D(Basis.looking_at(Vector3(esc[1].x, 0, esc[1].y) - cp, Vector3.UP), cp)
			for hcon in [true, false]:
				g.haces_node.activo = hcon
				await _w(25)
				await _shot("H_%s_%s" % [esc[0], "con" if hcon else "sin"])
		g.haces_node.activo = true
	if estilo == "c90":
		# --- opciones de visión: el mismo cuadro con cada variante (nodo del juego, c90_niebla.gd)
		var nb = g.niebla
		g.haces_node.activo = false
		g.player.visible = true
		g.camera.set_process(true)
		g.camera.target = g.player
		for o in squad.slice(1):
			o.global_position = Vector3(-20, 0, -20)
		g.player.global_position = Vector3(3.5, 0, 12.2)
		g.player.aim_dir = Vector2(0.0, 1.0)
		g.player._yaw = atan2(0.0, 1.0)
		var rivales: Array = []
		for nn in g.npcs:
			if nn.team != 0:
				rivales.append(nn)
		var spots := [Vector3(3.4, 0, 7.6), Vector3(5.5, 0, 12.4), Vector3(9.6, 0, 9.7), Vector3(3.6, 0, 3.0), Vector3(2.0, 0, 7.0)]
		for i in rivales.size():
			rivales[i].global_position = spots[i % spots.size()] if i < spots.size() else Vector3(-20, 0, -20)
		for mo in ["ninguno", "rivales", "negro", "penumbra", "frio", "linterna", "periferica", "adrenalina", "humana", "negro_sin_marcos"]:
			nb.activo = mo != "ninguno"
			Opt.vision = mo != "ninguno"
			nb.marcos = mo != "negro_sin_marcos"
			if mo != "ninguno":
				nb.modo = "negro" if mo == "negro_sin_marcos" else mo
			await _w(30)
			await _shot("V_" + mo)
		# linterna con un rival DENTRO del haz: debe verse limpio (sin capa negra encima)
		var rv = rivales[0]
		rv.global_position = Vector3(3.5, 0, 10.0)
		g.player.global_position = Vector3(3.5, 0, 12.6)
		g.player.aim_dir = Vector2(0.0, 1.0)
		nb.modo = "linterna"
		await _w(30)
		await _shot("V_linterna_rival")
		nb.modo = "humana"
		rv.global_position = Vector3(5.8, 0, 12.0)
		g.player.aim_dir = Vector2(0.0, 1.0)
		await _w(30)
		await _shot("V_humana_rival_costado")
		# memoria: recorro el living hacia el estudio y vuelvo; con y sin memoria
		nb.modo = "penumbra"
		nb.memoria = true
		for z in [12.2, 11.0, 9.8, 8.6, 7.4]:
			g.player.global_position = Vector3(3.5, 0, z)
			await _w(8)
		g.player.global_position = Vector3(3.5, 0, 12.2)
		g.player.aim_dir = Vector2(1.0, 0.0)
		await _w(30)
		await _shot("V_memoria_con")
		nb.memoria = false
		await _w(10)
		await _shot("V_memoria_sin")
		nb.modo = "rivales"
		nb.marcos = true
	if estilo == "c90":
		# --- fogonazo: ¿sale en la boca del arma? (queja del dueño: las ráfagas salían en otro lado)
		g.niebla.modo = "rivales"
		g.player.global_position = Vector3(3.5, 0, 12.2)
		g.camera.set_process(true)
		g.camera.target = g.player
		await _w(20)
		var w = g.player.weapon()
		for yaw_dir in [Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]:
			g.player.aim_dir = yaw_dir
			await _w(12)
			var mz0: Vector3 = w.muzzle_world()
			g.player._shoot(w)
			await _w(2)
			var mz1: Vector3 = w.muzzle_world()
			print("FOGONAZO dir=", yaw_dir, " boca al disparar=", mz0, " boca 2 cuadros después=", mz1, " dist=", mz0.distance_to(mz1))
			for pp in Fx._pools["muzzle"]:
				if pp.emitting:
					print("   emisor muzzle en ", pp.global_position, " a ", pp.global_position.distance_to(mz0), " m de la boca")
			await _shot("F_%d_%d" % [int(yaw_dir.x), int(yaw_dir.y)])
	if estilo == "c90":
		# --- panel de opciones: con scroll, botones −/+ y «restaurar»
		var alt0: float = Opt.altura
		g._toggle_panel()
		await _w(10)
		await _shot("P_panel")
		Opt.altura = 5.0
		Opt.vmodo = "adrenalina"
		g._restaurar_opciones()
		_check(is_equal_approx(Opt.altura, 13.0) and Opt.vmodo == "rivales" and g.niebla.modo == "rivales", "restaurar valores por defecto")
		await _w(5)
		g._toggle_panel()
		Opt.altura = 11.0
	if estilo == "c90":
		# --- cámara que gira: apuntando al ESTE el este queda arriba de la pantalla y «stick arriba» camina hacia el este
		g.niebla.activo = false
		g.camera.set_process(true)
		g.camera.target = g.player
		g.player.global_position = Vector3(8.4, 0, 11.6)
		g.player.aim_dir = Vector2(1.0, 0.0)
		g.player._yaw = 0.0
		g.camera.rotar = true
		await _w(90)
		await _shot("R_rotada_este")
		var p0: Vector3 = g.player.global_position
		for t in 45:
			await get_tree().physics_frame
			g.player.inp.move = Vector2(0.0, 0.6)
		var dp: Vector3 = g.player.global_position - p0
		print("CAMROT yaw=", rad_to_deg(g.camera.yaw_actual()), " desplazamiento con stick arriba=", dp)
		_check(dp.x > 0.2 and absf(dp.z) < 0.25, "stick arriba camina hacia donde mira la cámara (este)")
		g.player.inp.move = Vector2.ZERO
		g.camera.rotar = false
		await _w(90)
		await _shot("R_fija")
	# --- impactos en pared + sangre: un rival frente a una pared recibe disparos; las marcas deben quedar en la cara real de la pared (no al pie)
	if estilo == "c90":
		var ShotsS = load("res://systems/map/c90_shots.gd")
		var sp: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
		var org: Vector3 = squad[2].global_position
		var bestf := 0.0
		for f in m.d.pisos:
			if f.has("n") and float(f.w) * float(f.d) > bestf:
				bestf = float(f.w) * float(f.d)
				org = Vector3(float(f.x) + float(f.w) * 0.5, 0, float(f.z) + float(f.d) * 0.5)
		var wall_hit := {}
		for dv in [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
			var q := PhysicsRayQueryParameters3D.create(org + Vector3(0, 1.2, 0), org + Vector3(0, 1.2, 0) + dv * 12.0, 1)
			var h: Dictionary = sp.intersect_ray(q)
			if not h.is_empty() and absf((h.normal as Vector3).y) < 0.2 and (wall_hit.is_empty() or h.position.distance_to(org + Vector3(0, 1.2, 0)) < wall_hit.position.distance_to(org + Vector3(0, 1.2, 0))):
				wall_hit = h
		print("PARED buscada ", wall_hit.get("position"))
		_check(not wall_hit.is_empty(), "hay pared a la vista para los disparos")
		if not wall_hit.is_empty():
			var nrm: Vector3 = wall_hit.normal
			var tgt: Vector3 = wall_hit.position
			var rival = g.npcs[0] if g.npcs[0].team != 0 else null
			for nn in g.npcs:
				if nn.team != 0:
					rival = nn
					break
			rival.global_position = Vector3(tgt.x, 0, tgt.z) + nrm * 0.8
			var shooter_pos: Vector3 = Vector3(tgt.x, 0, tgt.z) + nrm * 3.0
			squad[1].global_position = shooter_pos
			g.camera.target = rival
			g.camera._p = tgt + nrm * 3.0 + Vector3(0, 3.0, 0)
			await _w(10)
			for k in 3:
				ShotsS.fire(get_tree(), shooter_pos + Vector3(0, 1.3, 0), (rival.global_position + Vector3(0, 1.1 + 0.1 * k, 0.05 * k) - shooter_pos - Vector3(0, 1.3, 0)), 40.0, squad[1], [squad[1]])
			for k in 4:
				ShotsS.fire(get_tree(), shooter_pos + Vector3(0, 1.3, 0), Vector3(-nrm.x, 0.0, -nrm.z) + Vector3(0.15 * (k - 1.5), 0.02 * k, 0.15 * (k - 1.5)), 40.0, squad[1], [squad[1], rival])
			g.camera.start_kill(Vector3(tgt.x, 0, tgt.z) + nrm * 0.6)
			await _w(70)
			print("PARED inclinado=", ShotsS.inclinado, " punto del impacto y=", tgt.y)
			await _shot("8_impactos_pared_c90")
			if is_instance_valid(rival):
				g._on_npc_died(rival, {}, {"shooter": g.player})
	print("HACIENDA fallas=", fallas, " dibujos=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()

## Una puerta de una hoja, cerrada, interior y con lugar libre de los dos lados (para que la fila quepa).
func _pick_door(m, kick: bool, skip = null):
	var space := get_viewport().world_3d.direct_space_state
	for dr in m.doors:
		if dr == skip or absf(dr.angle) > 1.0 or dr.width < 0.9:
			continue
		var n: Vector3 = dr.hinge.global_basis.z.normalized()
		var mid: Vector3 = dr.hinge.global_position + dr.hinge.global_basis.x.normalized() * dr.width * 0.5
		var ok := true
		for s in [1.0, -1.0]:
			var rq := PhysicsRayQueryParameters3D.create(mid + n * s * 0.3 + Vector3(0, 0.9, 0), mid + n * s * (0.7 + 0.62 * (3 if not kick else 1) + 0.35) + Vector3(0, 0.9, 0))
			if not space.intersect_ray(rq).is_empty():          # hay una pared en el camino: no cabe la fila de ese lado
				ok = false
			for k in (4 if not kick else 2):
				var q := PhysicsShapeQueryParameters3D.new()
				var sh := SphereShape3D.new()
				sh.radius = 0.32
				q.shape = sh
				q.transform = Transform3D(Basis.IDENTITY, mid + n * s * (0.7 + 0.62 * k) + Vector3(0, 0.9, 0))
				if not space.intersect_shape(q, 1).is_empty():
					ok = false
		if ok:
			return dr
	return m.doors[0]

static func _lum(img: Image, r: Rect2, p: Vector3) -> float:
	var x := clampi(int((p.x - r.position.x) / r.size.x * img.get_width()), 0, img.get_width() - 1)
	var y := clampi(int((p.z - r.position.y) / r.size.y * img.get_height()), 0, img.get_height() - 1)
	var c := img.get_pixel(x, y)
	return maxf(c.r, maxf(c.g, c.b))

func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  FALLA  ") + what)
	if not ok:
		fallas += 1

func _shot(nombre: String) -> void:
	await _w(3)
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))

func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
