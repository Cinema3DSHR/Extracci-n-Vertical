extends Node3D
## Prueba de la torre Nightfall sin dibujar: plano, caminos de punta a punta, alturas, armado de pisos y ascensor. Termina con «TORRE n fallas».
var fallas := 0
func ok(c: bool, q: String) -> void:
	if not c:
		fallas += 1
	print(("  ok   " if c else "  FALLA ") + q)

func _ready() -> void:
	var T := load("res://systems/torre/torre_map.gd")
	var PASOS := load("res://systems/audio/c90_pasos.gd")
	var t0 := Time.get_ticks_msec()
	var t = T.new()
	t.variante = "30:77"
	add_child(t)
	t.build()
	print("armado de 30 plantas: %d ms · %d instancias · %d módulos" % [Time.get_ticks_msec() - t0, t.insts.size(), t.MOD._todos.size()])
	PASOS.multinivel = true
	PASOS.torre = t
	for k in [0, 1, 2, 15, 30, 31]:
		print("   ", t.plano[k].n, " ", t.plano[k].mods)
	var mal := 0
	for k in range(1, 31):
		var a: Array = t.plano[k].mods
		if a[1][0] == a[2][0] or (k > 1 and (a[1][0] in [t.plano[k - 1].mods[1][0], t.plano[k - 1].mods[2][0]] if k > 1 else false)):
			mal += 1
	ok(mal == 0, "alas sin repetir en el piso ni en el de al lado (%d)" % mal)
	# caminos: del estacionamiento a la azotea y entre puntos al azar
	var de := Vector3(-30.5, 0, -13)
	var heli := Vector3(18.5, 31 * 3.6, 0)
	t0 = Time.get_ticks_usec()
	var r: PackedVector3Array = t.nav.camino(de, heli)
	print("camino estacionamiento → helipuerto: %d puntos en %.1f ms" % [r.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	ok(r.size() > 200 and r[-1].distance_to(heli) < 1.0, "llega al helipuerto (%.2f m)" % (r[-1].distance_to(heli) if r.size() else -1.0))
	var salto := 0.0
	var alto := 0.0
	for i in range(1, r.size()):
		salto = maxf(salto, r[i].distance_to(r[i - 1]))
		alto = maxf(alto, absf(t.altura(r[i].x, r[i].z, r[i].y) - r[i].y))
	ok(salto < 2.5, "sin saltos en el camino (máx %.2f m)" % salto)
	ok(alto < 0.35, "los puntos están sobre el piso (máx %.2f m)" % alto)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := 0
	var peor := 0.0
	var malos := 0
	t0 = Time.get_ticks_usec()
	for _i in 300:
		var a = t.insts[rng.randi() % t.insts.size()]
		var b = t.insts[rng.randi() % t.insts.size()]
		var pa: Vector3 = t.nav.punto(a.i * 4096 + rng.randi() % a.mod.nav.p.size())
		var pb: Vector3 = t.nav.punto(b.i * 4096 + rng.randi() % b.mod.nav.p.size())
		var c: PackedVector3Array = t.nav.camino(pa, pb)
		n += 1
		if c.is_empty() or c[-1].distance_to(pb) > 0.6:
			malos += 1
			if malos < 6:
				print("     no llega: ", a.mod.id, pa, " → ", b.mod.id, pb, " ", c.size(), " queda a ", c[-1].distance_to(pb) if c.size() else -1.0)
		for i in range(1, c.size()):
			peor = maxf(peor, c[i].distance_to(c[i - 1]))
	print("300 caminos al azar: %.2f ms cada uno" % ((Time.get_ticks_usec() - t0) / 300000.0))
	ok(malos == 0, "300 caminos al azar llegan (%d no)" % malos)
	ok(peor < 2.5, "sin saltos (máx %.2f m)" % peor)
	# subir pisos: qué cuesta
	var maxi_ := 0
	for k in [1, 2, 3, 14, 15, 31, 0]:
		t0 = Time.get_ticks_usec()
		t.enfocar(k, true)
		maxi_ = maxi(maxi_, Time.get_ticks_usec() - t0)
		print("   piso %d entero de golpe: %.1f ms · %d puertas" % [k, (Time.get_ticks_usec() - t0) / 1000.0, t.doors.size()])
		await get_tree().process_frame
	t.enfocar(5)
	var cuadros := 0
	while not t._cola.is_empty() and cuadros < 400:
		cuadros += 1
		await get_tree().process_frame
	print("   repartido: %d cuadros" % cuadros)
	# choques en el piso 5: el piso frena una bala y la pared también
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sp := get_world_3d().direct_space_state
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 5 * 3.6 + 1.5, -5), Vector3(0, 5 * 3.6 - 1.0, -5), 1 | 16))
	ok(not h.is_empty() and absf(h.position.y - 18.0) < 0.05, "piso macizo")
	h = sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 19.5, -5), Vector3(-9, 19.5, -8.5), 1 | 16))
	ok(not h.is_empty(), "paredes macizas")
	# ascensor
	var asc = t.ascensores[0]
	t.enfocar(0, true)
	var yo := CharacterBody3D.new()
	yo.set_script(null)
	yo.add_to_group("actors")
	add_child(yo)
	yo.global_position = asc.cabina_en(0)
	asc.pedir(12)
	var s := 0.0
	while asc.piso != 12 and s < 60.0:
		s += 1.0 / 60.0
		asc._process(1.0 / 60.0)
	ok(asc.piso == 12 and absf(yo.global_position.y - 43.2) < 0.01, "el ascensor lleva al piso 12 (%.0f s)" % s)
	print("TORRE %d fallas" % fallas)
	get_tree().quit(1 if fallas else 0)
