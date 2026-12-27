extends Node
## LOS AUTOS PARA ESCAPAR de MERIDIANO: dónde caen, la llave, el arranque, la fuga por la rampa (que nada la tape) y un rival que se va en uno.
##   godot --headless --path . --fixed-fps 30 tests/autos.tscn -- [semilla] [carpeta de fotos: con xvfb y opengl3]      Termina con «AUTOS n fallas».
const GameS := preload("res://systems/core/c90_game.gd")
var fallas := 0
var g
var p
var carpeta := ""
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

## Recorre la salida entera; dónde toca algo ("" = nada).
func _roza(q) -> String:
	var sh := BoxShape3D.new()
	sh.size = Vector3(float(q.ficha.largo) - 0.3, 0.5, float(q.ficha.ancho) - 0.1)
	var c := PhysicsShapeQueryParameters3D.new()
	c.shape = sh
	c.collision_mask = 1
	c.exclude = [q._choque.get_rid()]
	var d := float(q.ficha.ejes[1]) - float(q.ficha.ejes[0]) + 0.3
	while d < q.largo_salida():
		c.transform = q._pose(d) * Transform3D(Basis(), Vector3(0, 0.95, 0))
		if not g.get_world_3d().direct_space_state.intersect_shape(c, 1).is_empty():
			return str((c.transform.origin as Vector3).snapped(Vector3.ONE * 0.5))
		d += 0.25
	return ""

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var sem := int(a[0]) if a.size() > 0 else 7
	carpeta = a[1] if a.size() > 1 else ""
	var cuantos := {}
	var usadas := {}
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
	p.yo.a.max_health = 1e6
	p.yo.a.health = 1e6
	g.controller.set_physics_process(false)
	var sal = p.salidas
	for i in 60:                                           # el sorteo, con otras semillas
		var r := RandomNumberGenerator.new()
		r.seed = i
		cuantos[r.randi_range(1, 3)] = true
	ok(cuantos.size() == 3, "salen 1, 2 o 3 autos")
	ok(sal.autos.size() in [1, 2, 3], "%d autos: %s" % [sal.autos.size(), ", ".join(sal.autos.map(func(q): return "%s en %s" % [q.ficha.nombre, q.plaza]))])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var esp: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	# todas las plazas con todos los autos: el camino de salida, libre
	p.yo.a.global_position = sal.al_lado(sal.autos[0])
	await esperar(1.0)                                     # los choques se arman alrededor del jugador
	var peor := ""
	var pr = load("res://systems/torre/auto_escape.gd")
	var n := 0
	for s in p.torre.insts:
		for pl in s.mod.d.get("plazas", []):
			usadas[pl.n] = true
			if sal.autos.any(func(q): return q.plaza == pl.n):
				continue
			for id in ["patagon", "rugido"]:                   # el más largo y el más ancho
				var q = pr.new()
				q.poner(p.torre, id, s, pl)
				p.torre.add_child(q)
				n += 1
				ok(q._tapados.size() > 0, "%s · %s: tapa %d puntos del camino" % [pl.n, id, q._tapados.size()]) if q._tapados.is_empty() else null
				var L: float = q.largo_salida()
				if L < 20.0:
					ok(false, "%s: salida de %.1f m" % [pl.n, L])
				q._elegir_curva()
				var roza := _roza(q)
				if roza != "":
					ok(false, "%s · %s roza algo al salir, en %s" % [pl.n, id, roza])
				q.free()
	ok(usadas.size() == 8, "%d plazas · %d salidas trazadas" % [usadas.size(), n])
	await get_tree().physics_frame
	var a0 = sal.autos[0]
	var id: String = a0.id
	for q in sal.autos:
		var c = p.botin.tarjetas.get("llave_" + q.id)
		ok(c != null and not c.inst.mod.d.has("plazas"), "la llave del %s está en %s, piso %s (%s)" % [q.ficha.nombre, c.inst.nombre if "nombre" in c.inst else c.inst.mod.id, c.inst.piso, c.t] if c != null else "llave de %s sin lugar" % q.id)
	# ---- sin la llave
	var yo = p.yo.a
	yo.global_position = sal.al_lado(a0)
	yo.reset_physics_interpolation()
	yo.aim_dir = Vector2(a0.global_position.x - yo.global_position.x, -(a0.global_position.z - yo.global_position.z)).normalized()
	await esperar(1.2)
	ok(p.mano.que == "auto" and "Forzar" in p.mano.prompt_for(yo), "sin llave dice «%s»" % p.mano.prompt_for(yo))
	a0.alarma = true
	await foto("1_cerrado")
	p.mano.use(yo)
	ok(a0.estado == "quieto", "sin llave no arranca")
	ok(sal.llave(p.yo) == "", "sin llave no hay botón")
	await esperar(12.0, func(): return a0.forzado and a0.suena > 0.0)
	ok(a0.forzado and a0.suena > 0.0, "forzado: salta la alarma")
	ok("Cerrado" in p.mano.prompt_for(yo), "ya forzado dice «%s»" % p.mano.prompt_for(yo))
	await foto("1b_alarma")
	a0.callar()
	await esperar(0.5)
	# ---- con la llave
	yo.inventory.add("llave_" + id, 1)
	ok("Subir" in p.mano.prompt_for(yo), "con la llave dice «%s»" % p.mano.prompt_for(yo))
	ok("CONTESTÓ" in sal.llave(p.yo), "la llave: el auto contesta")
	await esperar(0.12)
	await foto("2_contesta")
	p.mano.use(yo)
	ok(a0.estado == "arranca", "arranca")
	await esperar(2.0)
	var pg: Array = sal.progreso(p.yo)
	ok(not pg.is_empty() and pg[1] > 0.15 and pg[1] < 0.4, "se ve el progreso")
	await foto("3_arrancando")
	var vuelve: Vector3 = yo.global_position
	yo.global_position += a0.global_transform.basis.x * 7.0
	await esperar(0.5)
	ok(a0.estado == "quieto", "si te alejás se apaga")
	yo.global_position = vuelve
	await esperar(0.5)
	# ---- un rival con llave
	if sal.autos.size() > 1 and carpeta == "":
		var b = null
		for q in p.gente:
			if q != p.yo and q.vivo and not q.afuera and q.esc.vivos() == 1:
				b = q
		if b == null:
			b = p.gente.filter(func(q): return q != p.yo and q.vivo and not q.afuera)[0]
		var a1 = sal.autos[1]
		b.bolsa.append(["llave_" + a1.id, 1])
		b.meta = 0
		b.quiere = 0.0
		b.plan = {}
		var t: float = p.transcurrido
		var ult := ""
		while p.transcurrido < t + 420.0 and b.vivo and not b.extrajo:
			await get_tree().process_frame
			b._decide_t = 0.0 if str(b.plan.get("t", "")) == "" else b._decide_t
			if str(b.plan.get("t", "")) != ult:
				ult = str(b.plan.get("t", ""))
				if ult == "auto":
					print("       %s va al %s desde el piso %d (%.0f s)" % [b.nombre, a1.ficha.nombre, b.piso(), p.transcurrido - t])
		ok(b.extrajo or not b.vivo, "el rival %s en %.0f s" % ["se fue en el auto" if b.extrajo and a1.estado in ["sale", "fuera"] else ("se fue por otro lado" if b.extrajo else "cayó"), p.transcurrido - t])
		if b.extrajo:
			ok(a1.estado in ["sale", "fuera"], "se fue en el %s" % a1.ficha.nombre)
	# ---- la fuga
	yo.global_position = vuelve
	await esperar(0.3)
	p.mano.use(yo)
	var fin := {}
	p.termino.connect(func(r): fin.merge(r))
	await esperar(10.0, func(): return sal.fuga != null)
	ok(sal.fuga == a0, "arrancó y salió")
	var choca := {}
	var i := 0
	var t0: float = p.transcurrido
	var sh := BoxShape3D.new()
	sh.size = Vector3(float(a0.ficha.largo) - 0.3, 0.5, float(a0.ficha.ancho) - 0.1)
	while sal.fuga != null and fin.is_empty() and p.transcurrido < t0 + 15.0:
		await get_tree().process_frame
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sh
		q.transform = a0.global_transform * Transform3D(Basis(), Vector3(0, 0.95, 0))
		q.collision_mask = 1
		for h in esp.intersect_shape(q, 4):
			var forma: Node3D = h.collider.shape_owner_get_owner(h.collider.shape_find_owner(h.shape))
			choca["%s %s con el auto en %s" % [h.collider.name, forma.global_position.snapped(Vector3.ONE * 0.1), a0.global_position.snapped(Vector3.ONE * 0.5)]] = true
		if p.transcurrido - t0 > i * 0.8:
			await foto("4_fuga_%d" % i)
			i += 1
	ok(choca.is_empty(), "nada en el camino %s" % str(choca.keys().slice(0, 5)))
	ok(str(fin.get("res", "")) == "extraido", "extraído en %.1f s, a %s" % [p.transcurrido - t0, a0.global_position.snapped(Vector3.ONE * 0.1)])
	await foto("5_fin")
	print("AUTOS %d fallas" % fallas)
	get_tree().quit(1 if fallas > 0 else 0)
