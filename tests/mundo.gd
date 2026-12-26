extends Node3D
## MERIDIANO sin dibujar: que todos los pasos del plano unan de verdad los sectores construidos, que se llegue caminando a cualquier lado, que caminando no se arme de
## más y cuánto tarda cada cosa. Termina con «MUNDO n fallas».   godot --headless --path . tests/mundo.tscn
var fallas := 0
func ok(c: bool, q: String) -> void:
	if not c:
		fallas += 1
	print(("  ok   " if c else "  FALLA ") + q)

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var t = load("res://systems/torre/mundo_map.gd").new()
	t.variante = "29:77"
	add_child(t)
	t.build()
	var PASOS := load("res://systems/audio/c90_pasos.gd")
	PASOS.multinivel = true
	PASOS.torre = t
	print("armado: %d ms · %d sectores · %d módulos · %d cruces · %d escaleras · bloques %d" % [Time.get_ticks_msec() - t0, t.insts.size(), t.MOD._todos.size(), t.cruces.size(), t.enlaces.size(), t._bloques.size()])
	print("entradas: ", t.entradas().size(), " · arranca en ", t.nombre_piso(t.start), " ", t.start)
	var mal := 0
	for p in t.plan.pasos:
		if not t._por.has(p[0]) or not t._por.has(p[1]):
			continue
		var a = t._por[p[0]]
		var b = t._por[p[1]]
		var k: int = maxi(t._nivel(p[0]), t._nivel(p[1])) + 3
		if not t.cruces.any(func(c): return absf(c.w.y - k * 3.6) < 0.3 and c.l.any(func(o): return o[0] == a) and c.l.any(func(o): return o[0] == b) and Vector2(c.w.x - p[2], c.w.z - p[3]).length() < (12.0 if float(p[5]) > 6.0 else 1.4)):
			mal += 1
			print("     sin unir: ", p)
	ok(mal == 0, "cada paso del plano une sus dos sectores (%d sin unir)" % mal)
	for e in t.enlaces.filter(func(x): return x.k < 7):
		print("     escalera ", e.a.mod.id, " «", e.a.mod.ambientes[e.aa][6] if e.aa >= 0 else "?", "» → ", e.b.mod.id, " «", e.b.mod.ambientes[e.ba][6] if e.ba >= 0 else "?", "» ", e.p.snapped(Vector3(0.1, 0.1, 0.1)))
	ok(t.enlaces.all(func(e): return e.aa >= 0 and e.ba >= 0), "las escaleras saben de qué ambiente a cuál van")
	# de cada sector a cada sector de la base, y 300 al azar
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var malos := 0
	var peor := 0.0
	var alto := 0.0
	var n := 0
	var lento := 0.0
	var tt := 0.0
	var base: Array = t.insts.filter(func(s): return s.piso < 6)
	var pares := []
	for a in base:
		for b in base:
			if a != b:
				pares.append([a, b])
	for _i in 300:
		pares.append([t.insts[rng.randi() % t.insts.size()], t.insts[rng.randi() % t.insts.size()]])
	for q in pares:
		var pa: Vector3 = t.nav.punto(q[0].i * 4096 + rng.randi() % q[0].mod.nav.p.size())
		var pb: Vector3 = t.nav.punto(q[1].i * 4096 + rng.randi() % q[1].mod.nav.p.size())
		var u := Time.get_ticks_usec()
		var c: PackedVector3Array = t.nav.camino(pa, pb)
		var ms := (Time.get_ticks_usec() - u) / 1000.0
		tt += ms
		lento = maxf(lento, ms)
		n += 1
		if c.is_empty() or c[-1].distance_to(pb) > 1.2 or c[0].distance_to(pa) > 1.2:      # en la punta de una escalera se queda a un escalón: vale
			malos += 1
			if malos < 9:
				print("     no llega: ", q[0].mod.id, pa, " → ", q[1].mod.id, pb, " ", c.size(), "" if c.is_empty() else " queda a %.2f y %.2f" % [c[0].distance_to(pa), c[-1].distance_to(pb)])
		for i in range(1, c.size()):
			var e := c[i].distance_to(c[i - 1])
			if e > peor:
				peor = e
				if e > 2.6:
					print("     salto ", c[i - 1], " → ", c[i])
			alto = maxf(alto, absf(t.altura(c[i].x, c[i].z, c[i].y) - c[i].y))
	print("%d caminos: %.2f ms de media, el peor %.1f ms" % [n, tt / n, lento])
	ok(malos == 0, "todos los caminos llegan (%d no)" % malos)
	ok(peor < 2.6, "sin saltos (máx %.2f m)" % peor)
	ok(alto < 0.4, "los puntos están sobre el piso (máx %.2f m)" % alto)
	# caminar de punta a punta: cuánto queda armado y que donde estás haya piso
	var ruta: PackedVector3Array = t.nav.camino(t.nav.punto(t._por.subte.i * 4096), t.nav.punto(t._por.azotea.i * 4096))
	var most := 0
	var suma := 0
	var sin := 0
	for w in ruta:
		t.set_focus(w)
		while not t._cola.is_empty():
			t._avanzar()
		most = maxi(most, t._montados.size())
		suma += t._montados.size()
		sin += int(not t.listo_en(w))
	print("subte → azotea: %d puntos, %.0f m · armados a la vez: %d de máximo, %.1f de media" % [ruta.size(), t.nav._largo(ruta), most, float(suma) / ruta.size()])
	ok(sin == 0, "siempre armado donde se pisa (%d no)" % sin)
	for q in [["galería", Vector3(0, 10.8, 25)], ["subte", Vector3(0, 0, 25)], ["estacionamiento", Vector3(0, 7.2, 25)], ["hall", Vector3(0, 10.8, 6)]]:
		t._focus = q[1]
		t.enfocar(t.piso_de(q[1].y), true)
		print("     en %s: %d armados · %s" % [q[0], t._montados.size(), ", ".join(t._orden.map(func(s): return s.mod.id))])
	t0 = Time.get_ticks_msec()
	for k in t.ascensores[0].stops.size():
		pass
	t.ascensores[0].preparar_menu()
	ok(t.ascensores[0].stops.size() == 29 and t.ascensores[0].stops[0] == 2, "el ascensor para en %d pisos, del %s para arriba" % [t.ascensores[0].stops.size(), t.ascensores[0].stop_names[0]])
	print("MUNDO %d fallas" % fallas)
	get_tree().quit()
