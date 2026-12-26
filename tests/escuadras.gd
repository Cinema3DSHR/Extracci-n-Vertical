extends Node
## ESCUADRAS de Nightfall: un grupo de tres entra a un cuarto como dicen los manuales (se apila al costado, el primero corta el pastel, entran cruzados y uno cuida
## la espalda); un grupo a saco entra sin esperar; una emboscada no tira hasta que el otro está encima; y la cuenta del riesgo da lo que tiene que dar.
##   godot --headless --path . --fixed-fps 30 tests/escuadras.tscn [-- <semilla> <carpeta para fotos desde arriba>]
## Termina con «ESCUADRAS n fallas».
const GameS := preload("res://systems/core/c90_game.gd")
const SALAS := preload("res://systems/ai/salas.gd")
const RIESGO := preload("res://systems/ai/riesgo.gd")
const ESC := preload("res://systems/ai/escuadra.gd")
var fallas := 0
var g
var p
var cam: Camera3D
var fotos := ""

## Los rivales deciden al azar y con lo que oyen (uno puede quedarse revisando un cajón): cada escena se juega en el MISMO cuarto hasta que salga bien dos veces de
## tres. Antes la segunda oportunidad era en otro cuarto y tapaba los lugares donde fallaba siempre.
func _dos(que: Callable, a) -> void:
	var antes := fallas
	var mal := 0
	var bien := 0
	while bien < 2 and mal < 2:
		var f := fallas
		await que.call(a)
		bien += 1 if fallas == f else 0
		mal += 1 if fallas > f else 0
	if mal < 2:
		fallas = antes

func ok(c: bool, q: String) -> void:
	if not c:
		fallas += 1
	print(("  ok   " if c else "  FALLA ") + q)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var sem := int(a[0]) if a.size() > 0 else 7
	fotos = a[1] if a.size() > 1 else ""
	seed(sem)
	g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "4:%d" % sem
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	p = g.partida
	p.sin_premio = true
	g.controller.set_physics_process(false)
	p.yo.a.max_health = 1e6
	p.yo.a.health = 1e6
	while p.gente.size() < 6 or p._eq_max < 11:
		await get_tree().process_frame
	for _i in 30:
		await get_tree().process_frame
	p._relevo_t = 1e9
	for b in p.gente:
		if b != p.yo:
			b.entra_t = 0.0
			p._afuera(b)
	_riesgo()
	# un cuarto con puerta angosta en el piso 1, con lugar afuera para rodearla
	var l := []
	for k in [1, 2, 3]:
		for s in p.torre.planta(k).slice(1):                          # las alas: en el núcleo todo es paso
			for i in s.mod.ambientes.size():
				if not SALAS.sirve(p.torre, s, i, false):
					continue
				var r: Array = s.mod.ambientes[i]
				if (r[2] - r[0]) * (r[3] - r[1]) < 18.0:
					continue
				for e in SALAS.entradas(s, i):
					var v: Dictionary = SALAS.puerta_cerca(s, i, e, 0.5)
					if v.is_empty() or v.w >= 1.5:
						continue
					var af: Vector3 = v.p + v.n * 1.5 + v.n.cross(Vector3.UP) * 1.2
					if p.nav.pisable(af) and SALAS.arco(p.nav, v, af).size() >= 7 and p.torre.ambiente(af)[1] >= 0:
						l.append([s, i, v, af])
	print("cuartos con puerta angosta y lugar para cortar el pastel: ", l.size())
	ok(l.size() >= 1, "hay dónde (%d)" % l.size())
	if OS.has_environment("BARRIDO"):                                 # todos los cuartos, tres veces cada uno, sin segunda oportunidad: BARRIDO=saco PARTE=0/3
		var pt := OS.get_environment("PARTE").split("/")
		for i in range(int(pt[0]), l.size(), int(pt[1])):
			var f0 := fallas
			for _k in 3:
				await _entrada(l[i], OS.get_environment("BARRIDO"))
			print("CUARTO %d %s, piso %d: %d fallas" % [i, l[i][0].mod.ambientes[l[i][1]][6], l[i][0].piso, fallas - f0])
		get_tree().quit()
		return
	for i in [0, l.size() / 2]:
		await _dos(func(x): await _entrada(x, "tactico"), l[i])
	await _dos(func(x): await _entrada(x, "saco"), l[l.size() / 3])
	await _dos(_emboscada, l[l.size() / 2])
	print("HICIERON: ", p.cuenta)
	print("ESCUADRAS %d fallas" % fallas)
	get_tree().quit(1 if fallas else 0)

func _grupo(n: int, estilo: String, donde: Vector3) -> Array:
	var gr: Array = p.gente.filter(func(b): return b != p.yo).slice(0, n)
	for b in p.gente:
		if b != p.yo:
			p._afuera(b)
	for b in gr:
		if b.esc:
			b.esc.l = b.esc.l.filter(func(o): return o != b)
	p._eq_max += 1
	p._escuadra(gr, {"estilo": estilo, "gente": gr.map(func(_b): return {"tactico": "tactico", "saco": "agresivo", "emboscada": "oculto"}[estilo])})
	for b in gr:
		b.a.team = b.eq
		p._juntos(b)
		p._poner(b, donde if b == gr[0] else p.nav.al_lado(donde, 1.6))
		b.a.health = b.a.max_health
		b.grado = 3                                                  # los nuevos entran sin técnica: acá se prueba a los que saben
		b.gran = 0
		b.aturd = 0
	return gr

## El jugador, quieto y del mismo bando, cerca: para que los cuerpos sean de verdad.
func _mira_yo(donde: Vector3, eq: int) -> void:
	p.yo.eq = eq
	p.yo.a.team = eq
	p.yo.a.global_position = donde
	p.yo.a.velocity = Vector3.ZERO

func _entrada(x: Array, estilo: String) -> void:
	var s = x[0]
	var v: Dictionary = x[2]
	print("— %s · %s, piso %d" % [estilo, s.mod.ambientes[x[1]][6], s.piso])
	_mira_yo(p.nav.azar_cerca(v.p + v.n * 5.0, 1.5), 999)
	for _i in 40:
		await get_tree().process_frame
	var gr := _grupo(3, estilo, x[3])
	_mira_yo(p.yo.pos(), gr[0].eq)
	for _i in 8:
		await get_tree().process_frame
	var j = gr[0]
	j.q.sigilo = 0.7 if estilo == "tactico" else 0.1
	j._vistas = {}
	j.plan = j._ir_a_sala(s, x[1], 1)
	j.alerta = 6.0
	var t0: float = p.transcurrido
	var angs := []
	var apunta := 0
	var np := 0
	var apilados := false
	var dentro := {}
	var fin_t := 0.0
	var entro := false
	var foto := 0
	while p.transcurrido - t0 < 16.0:
		await get_tree().process_frame
		j.alerta = maxf(j.alerta, 1.0)
		if OS.has_environment("TRAZA") and Engine.get_process_frames() % 12 == 0:
			print("   · %.1f fase %s a %s · " % [p.transcurrido - t0, j.esc.asalto.get("fase", "-"), j.esc.asalto.get("a", "")], " | ".join(gr.map(func(b): return "%s %s%s en %d v %.1f%s" % [b.pos().snapped(Vector3.ONE * 0.1), b.plan.get("t", "-"), str(b.plan.get("a", "")), p.torre.ambiente(b.pos())[1], b.a.velocity.length(), " ve" if b.ve else ""] + (" → " + str(j.esc.asalto.puesto[b].pos.snapped(Vector3.ONE * 0.1)) if j.esc.asalto.get("puesto", {}).has(b) else ""))))
		if j.plan.has("corta"):
			var d: Vector3 = j.pos() - v.p
			angs.append(rad_to_deg(v.n.signed_angle_to(Vector3(d.x, 0, d.z).normalized(), Vector3.UP)))
			np += 1
			if np < 15:                                              # el medio segundo que tarda en darse vuelta
				apunta += 1
			elif j.a.aim_world().dot(Vector3(-d.x, 0, -d.z).normalized()) > 0.9:
				apunta += 1
			if OS.has_environment("DBG") and np % 8 == 1:
				print("     %.1f ang %.0f d %.2f ri %d/%d v %.2f prisa %.2f trab %.2f destino %s" % [p.transcurrido - t0, angs[-1], d.length(), j.ri, j.ruta.size(), j.a.velocity.length(), j._prisa(), j._trabado, j._destino.distance_to(v.p)])
			if np % 14 == 1:
				await _foto("%s_%d_pastel%d" % [estilo, s.piso, foto], v)
				foto += 1
		if entro and (j.esc.asalto.is_empty() or j.esc.asalto.a != x[1]):      # terminaron con este cuarto antes de sacar la cuenta: vale lo último que se vio
			fin_t = p.transcurrido - t0
			break
		if not j.esc.asalto.is_empty():
			if j.esc.asalto.fase == "apila" and j.esc.listos() and p.transcurrido - j.esc.asalto.t < 3.1:
				apilados = true
			if j.esc.asalto.fase == "entra" and j.esc.asalto.a == x[1]:
				entro = true
				for b in gr:
					dentro[b] = p.torre.ambiente(b.pos())[1] == x[1] and p.torre.ambiente(b.pos())[0] == s
			if j.esc.asalto.fase == "entra" and j.esc.asalto.a == x[1] and (p.transcurrido - j.esc.asalto.t > 3.9 or (p.transcurrido - j.esc.asalto.t > 1.2 and j.pos().distance_to(j.plan.get("pos", j.pos())) < 1.2 and j.esc.asalto.puesto.keys().all(func(c): return c.pos().distance_to(j.esc.asalto.puesto[c].pos) < 0.8))):
				fin_t = p.transcurrido - t0
				for b in gr:
					dentro[b] = p.torre.ambiente(b.pos())[1] == x[1] and p.torre.ambiente(b.pos())[0] == s
				if OS.has_environment("DBG"):
					for b in gr:
						print("     ", b.pos().snapped(Vector3.ONE * 0.1), " ", b.plan.get("t"), " → ", b.plan.get("pos"), " puesto ", j.esc.asalto.puesto.get(b, {}))
				await _foto("%s_%d_adentro" % [estilo, s.piso], v)
				break
	if fin_t == 0.0 and OS.has_environment("DBG"):
		for b in gr:
			print("     ", b.pos().snapped(Vector3.ONE * 0.1), " puerta ", v.p, " plan ", b.plan, " ruta ", b.ri, "/", b.ruta.size(), " activo ", b.activo, " ve ", b.ve, " ocup ", b._ocup)
	if estilo == "tactico":                                    # los que van a saco entran sin esperarse
		ok(apilados, "se juntaron en la puerta")
	ok(fin_t > 0.0, "entraron todos (a los %.1f s)" % fin_t)
	if estilo == "tactico":
		ok(angs.size() > 10 and angs.max() - angs.min() > 62.0, "cortó el pastel: rodeó el marco %.0f°" % (angs.max() - angs.min() if angs.size() else 0.0))
		ok(np > 0 and apunta > np * 0.75, "siempre apuntando por el hueco (%d %%)" % (100 * apunta / maxi(np, 1)))
		ok(dentro.values().count(true) == 2, "dos adentro y uno cuida la puerta (%d adentro)" % dentro.values().count(true))
	else:
		ok(angs.is_empty(), "sin mirar: no corta nada")
		ok(dentro.values().count(true) >= 2, "todos adentro (%d)" % dentro.values().count(true))
		ok(fin_t < 9.0, "rápido (%.1f s)" % fin_t)
	if dentro.values().count(true) >= 2:
		var d := []
		for b in gr:
			if dentro[b]:
				d.append(b.pos())
		ok(d[0].distance_to(d[1]) > 0.9, "cada uno a su esquina (a %.1f m)" % d[0].distance_to(d[1]))

func _emboscada(x: Array) -> void:
	var s = x[0]
	var v: Dictionary = x[2]
	print("— emboscada · %s, piso %d" % [s.mod.ambientes[x[1]][6], s.piso])
	var c := SALAS.centro(s, x[1])
	var gr := _grupo(2, "emboscada", c)
	for _i in 6:
		await get_tree().process_frame
	_mira_yo(x[3], gr[0].eq)                                   # del mismo bando hasta que entra
	var hay: bool = gr[0].esc.emboscar(gr[0], v.p + v.n * 3.0, 40.0)
	ok(hay, "encontraron desde dónde")
	if not hay:
		return
	var tiros := [0]
	for b in gr:
		b.a.shot_fired.connect(func(_a = null, _b = null, _c = null): tiros[0] += 1)
	for i in 540:                                              # hasta que los dos estén en su rincón
		await get_tree().process_frame
		if i > 150 and gr.all(func(b): return b.pos().distance_to(b.plan.get("pos", b.pos())) < 0.9):
			break
	var pos := gr.map(func(b): return b.pos())
	ok(pos[0].distance_to(pos[1]) > 1.0, "en lugares distintos (a %.1f m)" % pos[0].distance_to(pos[1]))
	var m: Vector3 = gr[0].plan.get("mira", v.p)
	print("   esperan mirando a ", m.snapped(Vector3.ONE * 0.1), " · ", gr.map(func(b): return [b.pos().snapped(Vector3.ONE * 0.1), b.plan.get("t"), b.a.posture]))
	if OS.has_environment("DBG"):
		print("   planes ", gr.map(func(b): return [b.plan, b.ri, b.ruta.size(), b.ve, b.activo, b._trabado]), " cuarto ", p.torre.ambiente(pos[0]), p.torre.ambiente(pos[1]), " mira en ", p.torre.ambiente(m))
	await _foto("emboscada_%d" % s.piso, {"p": m, "n": v.n})
	# el jugador entra caminando por esa puerta, de espaldas a ellos
	var lejos_ := 0
	_mira_yo(m, 999)
	c = m.lerp((pos[0] + pos[1]) * 0.5, 0.7)                    # por la puerta que cuidan, hacia adentro de ESE cuarto (el rincón puede estar en el de al lado)
	var de := m + (m - c).normalized() * 2.5
	for i in 270:
		var w := de.lerp(c, minf(i / 110.0, 1.0))
		p.yo.a.global_position = Vector3(w.x, p.torre.altura(w.x, w.z, w.y), w.z)
		p.yo.a.aim_dir = Vector2(w.x - c.x, -(w.z - c.z)).normalized()
		await get_tree().process_frame
		if OS.has_environment("DBG") and i % 30 == 5:
			print("     ", i, " yo ", p.yo.pos().snapped(Vector3.ONE * 0.1), " ", p.torre.ambiente(p.yo.pos()), " ", gr.map(func(b): return [b.pos().snapped(Vector3.ONE * 0.1), b.plan.get("t"), b.ve, snappedf(b.alerta, 0.1), p.torre.linea(b.pos() + Vector3(0, 1.4, 0), p.yo.pos() + Vector3(0, 1.4, 0)), b.a.aim_dir]))
		if tiros[0] > 0:
			break
		lejos_ = i
	ok(tiros[0] > 0, "le tiran cuando ya está adentro (%d tiros; el primero a los %d cuadros de entrar)" % [tiros[0], lejos_])
	ok(lejos_ > 12, "aguantaron el tiro")

func _riesgo() -> void:
	var gr := _grupo(2, "tactico", p.torre.boca(1, 0))
	var a = gr[0]
	var b = gr[1]
	a.esc = ESC.new(p)
	a.esc.l = [a]
	b.esc = ESC.new(p)
	b.esc.l = [b]
	b.eq = 7777
	for x in gr:
		x.arma = "m4a1"
		x.piezas = {}
		x.bala = "std"
		x.a.armor = {}
		x.a.weapon().mag = 30
	b.a.global_position = a.pos() + Vector3(6, 0, 0)
	a.a.aim_dir = Vector2(1, 0)
	b.a.aim_dir = Vector2(-1, 0)
	a.ve = true
	var igual: float = RIESGO.chance(a, b)
	b.a.armor = {"vest": Gear.piece("vest_4"), "helmet": Gear.piece("helmet_4")}
	var chapa: float = RIESGO.chance(a, b)
	b.a.armor = {}
	b.a.aim_dir = Vector2(1, 0)
	var sorpresa: float = RIESGO.chance(a, b)
	b.a.aim_dir = Vector2(-1, 0)
	a.a.health = 35.0
	var herido: float = RIESGO.chance(a, b)
	a.a.health = 100.0
	a.arma = "shotgun_2"
	var cerca: float = RIESGO.chance(a, b)
	b.a.global_position = a.pos() + Vector3(25, 0, 0)
	var lejos_: float = RIESGO.chance(a, b)
	print("riesgo: parejos %.2f · él con placas %.2f · de espaldas %.2f · yo herido %.2f · escopeta a 6 m %.2f, a 25 m %.2f" % [igual, chapa, sorpresa, herido, cerca, lejos_])
	ok(absf(igual - 0.5) < 0.06, "parejos: mitad y mitad")
	ok(chapa < 0.32 and sorpresa > 0.6 and herido < 0.3, "las placas, la sorpresa y las heridas pesan")
	ok(cerca > lejos_ + 0.3, "la escopeta sirve de cerca y no de lejos")

func _foto(nom: String, v: Dictionary) -> void:
	if fotos == "" or DisplayServer.get_name() == "headless":
		return
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 60.0
		add_child(cam)
	cam.global_position = v.p + Vector3(0, 2.75, 0) + (v.n as Vector3) * 2.3
	cam.look_at(v.p - (v.n as Vector3) * 0.8 + Vector3(0, 0.6, 0), Vector3.UP)
	cam.current = true
	for _i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_webp(fotos.path_join(nom + ".webp"), true, 0.85)
