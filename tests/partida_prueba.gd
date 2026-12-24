extends Node
## Juega sola una partida completa (el operador del jugador también lo maneja la cabeza de bot) y cuenta qué pasó: bajas, puntos, trabados, caídas
## fuera del mapa, costo por cuadro. Con carpeta, saca fotos cada tanto.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 30 tests/partida_prueba.tscn -- \
##       <mapa> <modo> <segundos> [carpeta|-] [por equipo] [tamaño|-] [variante]
const GameS := preload("res://systems/core/c90_game.gd")
const MapaS := preload("res://systems/map/mapa_horneado.gd")
var g
var trab := {}
var quieto := {}
var antes := {}
var peor := 0.0
var fuera := 0
var bajas := 0
var suma := 0.0
var n := 0
var activos := 0.0
var fin := {}
var viendo := 0.0                                            # segundos-bot con un rival a la vista, vivos, y balas gastadas
var vivos := 0.0
var balas := 0
var cargador := {}

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var seg := float(a[2])
	var out: String = a[3] if a.size() > 3 and a[3] != "-" else ""
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	seed(7)
	await preload("res://systems/ui/cargando.gd").calentar()        # como en el juego: los sonidos entran en la pantalla de carga
	g = GameS.new()
	if a[0] == "lab":
		g.map_script = preload("res://systems/map/laboratorio_map.gd")
	else:
		g.map_script = MapaS
		g.map_id = a[0]
	g.modo = a[1]
	g.modo_n = int(a[4]) if a.size() > 4 else 5
	g.map_tam = a[5] if a.size() > 5 and a[5] != "-" else ""
	g.map_variante = a[6] if a.size() > 6 else ""
	g.map_estilo = "laboratorio" if a[0] == "lab" else "mapa"
	add_child(g)
	g.partida.baja.connect(func(q, v, _c):
		bajas += 1
		if out == "" and OS.has_environment("DETALLE"): print("%.0f  %s → %s" % [g.partida.transcurrido, q.nombre if q else "?", v.nombre]))
	g.partida.aviso.connect(func(t, _c): print("%5.0f s  %s" % [g.partida.transcurrido, t]))
	g.partida.termino.connect(func(r): fin = r)
	g.partida.sin_premio = true
	g.partida.yo.destreza(6)
	g.controller.set_physics_process(false)
	var t := 0.0
	var foto := 4.0
	var k := 0
	while t < seg and fin.is_empty():
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if t > 2.0:
			suma += ms
			n += 1
			peor = maxf(peor, ms)
			if ms > 45.0 and OS.has_environment("PICOS"):
				print("PICO %.0f ms a los %.1f s · guion %.0f · física %.0f · bajas %d · vivos %d · en pie %d" % [ms, t, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
					Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, bajas, g.partida.gente.filter(func(b): return b.vivo).size(), g.partida.gente.filter(func(b): return is_instance_valid(b.a) and b.activo).size()])
		_mirar(dt)
		if out != "" and t > foto:
			foto += maxf(seg / 12.0, 4.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s_%02d.png" % [out, a[0], a[1], k])
			k += 1
	if out != "":
		for i in 20:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s_fin.png" % [out, a[0], a[1]])
	var p = g.partida
	print("RESULTADO %s %s%s · %.0f s de juego · bajas %d · puntos %d-%d · trabados %d · fuera del mapa %d · activos %.1f · cuadro %.1f ms (peor %.0f) · guion %.1f ms · física %.1f ms" % [a[0], a[1], g.map_tam, p.transcurrido, bajas,
		p.puntos[1], p.puntos[2], trab.size(), fuera, activos / maxf(n, 1), suma / maxf(n, 1), peor, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	print("   viendo rival %.0f %% del tiempo · balas %d · bajas/min %.1f" % [100.0 * viendo / maxf(vivos, 1.0), balas, bajas * 60.0 / maxf(p.transcurrido, 1.0)])
	for q in trab:
		print("   trabado: ", q, " ", trab[q])
	for b in p.tabla():
		print("   %-8s eq %2d  bajas %2d  caídas %2d  puntos %d" % [b.nombre, b.eq, b.bajas, b.muertes, b.puntos])
	if not fin.is_empty():
		print("   FIN ", fin)
	get_tree().quit()

func _physics_process(dt: float) -> void:
	if g == null or g.partida == null or g.player == null or not fin.is_empty():
		return
	var y = g.partida.yo
	if not y.vivo or not is_instance_valid(g.player):
		return
	y.tick(dt)
	var pl = g.player
	if pl.inp.aim.length() > 0.1:
		pl.aim_dir = Vector2.from_angle(rotate_toward(pl.aim_dir.angle(), pl.inp.aim.angle(), dt * 3.0))
	pl.inp.aim = Vector2.ZERO
	var mv: Vector2 = pl.inp.move
	pl.inp.move = mv.rotated(pl.cam_yaw)

func _mirar(dt: float) -> void:
	var ac := 0
	for b in g.partida.gente:
		if not b.vivo or not is_instance_valid(b.a):
			continue
		if b.activo:
			ac += 1
		vivos += dt
		if b.ve:
			viendo += dt
		var ar = b.a.weapon()
		if ar != null:
			if int(cargador.get(b, 0)) > ar.mag:
				balas += int(cargador[b]) - ar.mag
				if b.blanco != null and OS.has_environment("PUNTERIA"):
					var bo: Vector3 = b.a.muzzle_world() if b.a.has_method("muzzle_world") else b.ojo()
					var di: Vector3 = b.blanco.pecho() - bo
					var fd: Vector3 = b.a.fire_dir()
					print("PUNT %s d=%.1f lat=%.2f alt=%.2f visto=%.1f vel=%.1f %s" % [b.nombre, di.length(), Vector2(di.x, di.z).normalized().angle_to(Vector2(fd.x, fd.z).normalized()) * di.length(), (fd.y / maxf(Vector2(fd.x, fd.z).length(), 0.01) - di.y / maxf(Vector2(di.x, di.z).length(), 0.01)) * di.length(), b.visto_t, b.a.velocity.length(), ar.id])
			cargador[b] = ar.mag
		var q: Vector3 = b.pos()
		if q.y < -9.0 or q.length() > 90.0:
			fuera += 1
			print("   FUERA ", b.nombre, " ", q)
			b.vivo = false
			b.reaparece_t = 0.1
		# trabado: quiere ir a algún lado, no pelea y no se mueve en 5 s
		var quiere: bool = b.ri < b.ruta.size() and not b.ve and b._cubre_t <= 0.0
		if quiere and q.distance_to(antes.get(b, Vector3.INF)) < 0.5:
			quieto[b] = quieto.get(b, 0.0) + dt
			if quieto[b] > 5.0 and quieto[b] - dt <= 5.0:
				trab["%s t%.0f" % [b.nombre, g.partida.transcurrido]] = [q.snapped(Vector3.ONE * 0.1), "va a", b._destino.snapped(Vector3.ONE * 0.1), "act" if b.activo else "sim"]
			if quieto[b] > 2.0 and fmod(quieto[b], 1.0) < dt and OS.has_environment("TRABAS"):
				print("TRABA %s t%.0f %s vel %.2f move %s tr %.2f agacha %s ruta %d/%d sig %s estado %s heridas %s hp %.0f pie %s" % [b.nombre, g.partida.transcurrido, q.snapped(Vector3.ONE * 0.01), b.a.velocity.length(), b.a.inp.move, b._trabado, b._agacha, b.ri, b.ruta.size(), b.ruta[b.ri].snapped(Vector3.ONE * 0.01), b.a.state, b.a.get("pierna_rota"), b.a.health, "act" if b.activo else "sim"])
		else:
			quieto[b] = 0.0
			antes[b] = q
	activos += ac
	if OS.has_environment("POSICIONES") and int(g.partida.transcurrido / 6.0) != int((g.partida.transcurrido - dt) / 6.0):
		var l := "%3.0f " % g.partida.transcurrido
		for b in g.partida.gente:
			l += "%s%d(%.0f,%.0f,%.0f%s)→%.0f,%.0f " % [str(b.nombre).left(3), b.eq, b.pos().x, b.pos().y, b.pos().z, "" if b.activo else "s", b._destino.x, b._destino.z] if b.vivo else str(b.nombre).left(3) + "✝ "
		print(l)
