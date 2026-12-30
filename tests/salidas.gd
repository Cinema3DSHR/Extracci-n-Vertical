extends Node
## LAS OTRAS SALIDAS de MERIDIANO (systems/torre/salida.gd): tren, portón de los muelles, persiana de la entrada, tirolesa, la llave general de la luz y qué elige cada rival.
##   godot --headless --path . --fixed-fps 30 tests/salidas.tscn -- <tren|camion|entrada|tirolesa|luz|rivales> [semilla] [carpeta de fotos: con xvfb y opengl3]
## Termina con «SALIDAS <cuál> n fallas».
const GameS := preload("res://systems/core/c90_game.gd")
var fallas := 0
var g
var p
var sal
var yo
var carpeta := ""
var fin := {}
func ok(c: bool, q: String) -> void:
	if not c:
		fallas += 1
	print(("  ok   " if c else "  FALLA ") + q)

func foto(n: String) -> void:
	if carpeta == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [carpeta, n], 0.92)

func esperar(s: float, hasta := Callable()) -> void:
	var t: float = p.transcurrido
	while p.transcurrido < t + s and not p.fin and (not hasta.is_valid() or not hasta.call()):
		await get_tree().process_frame

func ir(w: Vector3, mira: Vector3) -> void:
	yo.global_position = w
	yo.velocity = Vector3.ZERO
	yo.reset_physics_interpolation()
	var d := mira - w
	yo.aim_dir = Vector2(d.x, -d.z).normalized()

## Un rival solo, puesto a irse, cerca de la salida e.
func un_rival(e, lejos_m := 9.0):
	var l: Array = p.gente.filter(func(q): return q != p.yo and q.vivo and not q.afuera and q.esc.vivos() == 1)
	if l.is_empty():
		l = p.gente.filter(func(q): return q != p.yo and q.vivo and not q.afuera)
	var b = l[0]
	for _i in 20:                                           # cerca caminando: del andén de enfrente hay que cruzar por el puente y el tren se va antes
		b.a.global_position = p.nav.azar_cerca(e.punto, lejos_m)
		var r: PackedVector3Array = p.nav.camino(b.pos(), e.para(b))
		var largo := 0.0
		for k in range(1, r.size()):
			largo += r[k].distance_to(r[k - 1])
		if largo < lejos_m * 1.1:
			break
	b.a.max_health = 1e6
	b.a.health = 1e6
	b.meta = 0
	b.quiere = 0.0
	b.plan = {"t": "salida", "e": e, "pos": e.para(b)}
	yo.collision_layer = 0                                  # que el jugador no lo distraiga
	return b

func se_va(b, e, s: float) -> void:
	var t: float = p.transcurrido
	while p.transcurrido < t + s and b.vivo and not b.extrajo and not p.fin:
		await get_tree().process_frame
		b._ciego_t = 2.0
		b.blanco = null
		b.ve = false
		b.alerta = 0.0
		b._huye_t = 0.0
		if str(b.plan.get("t", "")) in ["", "sale", "ver", "caza", "acecho"]:
			b.plan = {"t": "salida", "e": e, "pos": e.para(b)}
	ok(b.extrajo, "un rival se va por ahí en %.0f s (estaba a %.1f m%s)" % [p.transcurrido - t, b.pos().distance_to(e.punto), "" if b.extrajo else ", hacía «%s», vivo %s, fin %s" % [b.plan.get("t", ""), b.vivo, p.fin]])

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var cual: String = a[0] if a.size() > 0 else "tren"
	var sem := int(a[1]) if a.size() > 1 else 7
	carpeta = a[2] if a.size() > 2 else ""
	seed(sem)
	g = GameS.new()
	g.map_script = load("res://systems/torre/mundo_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "29:%d" % sem
	g.modo = "incursion"
	add_child(g)
	p = g.partida
	p.sin_premio = true
	yo = p.yo.a
	yo.max_health = 1e6
	yo.health = 1e6
	g.controller.set_physics_process(false)
	sal = p.salidas
	p.termino.connect(func(r): fin.merge(r))
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok(sal.puntos.size() == 4, "%d salidas: %s" % [sal.puntos.size(), ", ".join(sal.puntos.map(func(e): return "%s (piso %d)" % [e.nombre(), e.piso()]))])
	ok(sal.lista().size() in [5, 6], "la lista muestra %d" % sal.lista().size())
	var e = sal.por_id(cual)
	match cual:
		"tren": await _tren(e)
		"camion": await _camion(e)
		"entrada": await _entrada(e)
		"tirolesa": await _tirolesa(e)
		"luz": await _luz()
		"rivales": await _rivales()
	print("SALIDAS %s %d fallas" % [cual, fallas])
	get_tree().quit(1 if fallas > 0 else 0)

func _tren(e) -> void:
	ir(e._pisable(e.mando), e.mando)
	await esperar(1.2)
	ok(p.mano.que == "mando" and "paso" in p.mano.prompt_for(yo), "en la sala de señales dice «%s»" % p.mano.prompt_for(yo))
	await foto("tren_1_mando")
	p.mano.use(yo)
	ok(e.estado == "viene", "el tren viene")
	var b = un_rival(e)
	var anden: Vector3 = e.s.xf * Vector3(float(e.q.para) + 3.6, 0.0, float(e.q.via) + 4.4)
	ir(e._pisable(anden), anden + Vector3(-6, 0, -4.0))
	await esperar(17.5)
	ok(e.tren.visible and e.tren.position.x < float(e.q.para) - 8.0, "entra por la vía (x %.0f)" % e.tren.position.x)
	await foto("tren_2_entra")
	await esperar(10.0, func(): return e.estado == "abierta")
	ok(e.estado == "abierta" and absf(e.tren.position.x - float(e.q.para)) < 0.1, "para en el andén")
	await esperar(1.6)
	await foto("tren_3_anden")
	b = un_rival(e)                                          # en los 27 s de espera se fue a otro lado: vuelve a empezar desde el andén
	await se_va(b, e, 14.0)
	# subo por la puerta 3 y me quedo adentro
	var pta: float = float(e.q.para) + 3.6
	var esp: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var bs := CapsuleShape3D.new()
	bs.radius = 0.28
	bs.height = 1.7
	var libre := true
	for z in [4.0, 3.4, 2.8, 2.4, 2.0, 1.6, 1.0, 0.4]:
		var c := PhysicsShapeQueryParameters3D.new()
		c.shape = bs
		c.transform = Transform3D(Basis(), e.s.xf * Vector3(pta, 0.95, float(e.q.via) + z))
		c.collision_mask = 1
		c.exclude = [yo.get_rid()]
		var h := esp.intersect_shape(c, 1)
		if not h.is_empty():
			libre = false
			print("       z %.1f choca con %s" % [z, h[0].collider.name])
	ok(libre, "se entra caminando por la puerta")
	var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(e.s.xf * Vector3(pta, 1.0, float(e.q.via)), e.s.xf * Vector3(pta, -1.0, float(e.q.via)), 1))
	ok(not r.is_empty() and absf(r.position.y - e.s.xf.origin.y) < 0.05, "el piso del coche está a la altura del andén")
	ir(e.s.xf * Vector3(pta, 0.05, float(e.q.via)), e.s.xf * Vector3(pta - 8.0, 0, float(e.q.via) + 0.4))
	await esperar(0.8)
	ok(yo.global_position.y > e.s.xf.origin.y - 0.1, "parado adentro (y %.2f)" % yo.global_position.y)
	ok(not sal.progreso(p.yo).is_empty(), "dice «%s»" % str(sal.progreso(p.yo)))
	await foto("tren_4_adentro")
	await esperar(30.0, func(): return sal.viaja != null)
	ok(sal.viaja == e, "se cierran las puertas con vos adentro")
	await esperar(3.4)
	await foto("tren_5_se_va")
	await esperar(4.0)
	ok(str(fin.get("res", "")) == "extraido" and str(fin.get("salida", "")) == "EN EL TREN", "extraído %s" % str(fin.get("salida", "")))

func _camion(e) -> void:
	ir(e._pisable(e.mando), e.mando)
	await esperar(1.2)
	ok(p.mano.que == "mando" and "Abrir" in p.mano.prompt_for(yo), "la botonera dice «%s»" % p.mano.prompt_for(yo))
	await foto("camion_1")
	p.torre.cortar_luz(30.0)
	await esperar(0.2)
	ok("sin corriente" in p.mano.prompt_for(yo), "sin luz dice «%s»" % p.mano.prompt_for(yo))
	p.mano.use(yo)
	ok(e.estado == "cerrada", "sin corriente no abre")
	p.torre._volvio_la_luz()
	p.mano.use(yo)
	ok(e.estado == "viene", "con corriente abre")
	await esperar(5.0)
	await foto("camion_2_abriendo")
	var b = un_rival(e)
	await esperar(8.0, func(): return e.estado == "abierta")
	ok(e.estado == "abierta", "abierto")
	ir(e.punto + Vector3(-3.5, 0, 0), e.punto)
	await se_va(b, e, 20.0)
	ir(e._pisable(e.punto) + Vector3(-1.2, 0, 0.2), e.punto + Vector3(2, 0, 1.2))
	await esperar(0.9)
	await foto("camion_3_abierto")
	ok(not sal.progreso(p.yo).is_empty(), "dice «%s»" % str(sal.progreso(p.yo)))
	await esperar(6.0)
	ok(str(fin.get("res", "")) == "extraido" and "MUELLES" in str(fin.get("salida", "")), "extraído %s" % str(fin.get("salida", "")))

func _entrada(e) -> void:
	ok(e.estado == "cerrada" and e.falta() > 30.0, "cerrada; abre en %.0f s" % e.falta())
	ir(e._pisable(e.punto), e.punto + Vector3(0, 0, 2))
	await esperar(4.0)
	ok(sal.progreso(p.yo).is_empty() and not p.fin, "cerrada no deja salir")
	await foto("entrada_1_cerrada")
	e.hora = p.transcurrido + 0.5
	ir(e.punto + Vector3(0.6, 0, -4.4), e.punto)
	await esperar(3.4)
	ok(e.estado == "viene", "se abre sola")
	await foto("entrada_2_abriendo")
	await esperar(4.0, func(): return e.estado == "abierta")
	var b = un_rival(e)
	await se_va(b, e, 25.0)
	await foto("entrada_3_abierta")
	ir(e._pisable(e.punto), e.punto + Vector3(0, 0, 2))
	await esperar(6.0)
	ok(str(fin.get("res", "")) == "extraido" and "ENTRADA" in str(fin.get("salida", "")), "extraído %s" % str(fin.get("salida", "")))

func _tirolesa(e) -> void:
	ir(e.punto + Vector3(0, 0, -4.6), e.punto)
	await esperar(1.4)
	await foto("tirolesa_1")
	var b = un_rival(e)
	await se_va(b, e, 25.0)
	ir(e.punto, e.punto + Vector3(0, 0, 4))
	await esperar(0.9)
	ok(p.mano.que == "mando" and "tirolesa" in p.mano.prompt_for(yo), "dice «%s»" % p.mano.prompt_for(yo))
	p.mano.use(yo)
	await esperar(1.0)
	ok(sal.yendo.has(p.yo) and "ENGANCH" in str(sal.progreso(p.yo)), "se engancha")
	await foto("tirolesa_2_engancha")
	await esperar(6.0, func(): return sal.viaja != null)
	ok(sal.viaja == e, "se tira")
	await esperar(1.6)
	await foto("tirolesa_3_vuela")
	await esperar(4.0)
	ok(str(fin.get("res", "")) == "extraido" and "TIROLESA" in str(fin.get("salida", "")), "extraído %s" % str(fin.get("salida", "")))

func _luz() -> void:
	ok(sal.general != null, "hay llave general")
	var s = p.torre.insts.filter(func(q): return q.mod.d.has("general"))[0]
	ir(s.xf * (s.mod.nav.p as PackedVector3Array)[s.mod.cerca(s.inv * (sal.general + Vector3(0, 0, 0.9)))], sal.general)
	await esperar(1.0)
	ok(p.mano.que == "mando" and "Cortar" in p.mano.prompt_for(yo), "dice «%s»" % p.mano.prompt_for(yo))
	await foto("luz_1")
	p.mano.use(yo)
	await esperar(0.5)
	ok(p.torre.apagon > 100.0, "todo el edificio sin luz")
	ok("Devolver" in p.mano.prompt_for(yo), "dice «%s»" % p.mano.prompt_for(yo))
	await foto("luz_2")
	p.mano.use(yo)
	await esperar(0.5)
	ok(p.torre.apagon <= 0.0, "volvió")

## Con la partida entera andando: qué salida elige cada rival según dónde está.
func _rivales() -> void:
	var elige := {}
	for k in range(0, 30, 3):
		for i in 12:
			var b = p.gente[1 + (k + i) % (p.gente.size() - 1)]
			var antes: Vector3 = b.a.global_position
			b.a.global_position = p.nav.azar_cerca(Vector3([-20, 20, 0, -40, 40][i % 5], k * p.torre.ALTO, [0, 20, 5][i % 3]), 12.0)
			var e = sal.mejor(b)
			var n: String = "azotea" if e == null else str(e.id)
			elige[k] = elige.get(k, {})
			elige[k][n] = int(elige[k].get(n, 0)) + 1
			b.a.global_position = antes
	for k in elige:
		print("       piso %2d → %s" % [k, str(elige[k])])
	var todas := {}
	for k in elige:
		for n in elige[k]:
			todas[n] = true
	ok(todas.size() >= 4, "eligen %d salidas distintas" % todas.size())
	ok(elige[27].has("azotea"), "de los pisos altos van a la azotea")
