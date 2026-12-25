extends Node
## IMPACTOS: tira balas de verdad contra paredes, muebles, pisos y cuerpos y mira qué suena. El material esperado se busca aparte, por la posición del impacto en la descripción del mapa.
## También: disparos por calibre con y sin silenciador, y las balas que pasan cerca.   godot --headless --path . --fixed-fps 60 tests/impactos.tscn -- [mapa …]   (de fábrica: laboratorio hospital barco nightfall)
## (`IMP._n = 0`: el juego deja sonar tres perdigones por tiro y cuadro; acá cada bala es un tiro aparte.)
const IMP := preload("res://systems/audio/impactos.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
const SON := preload("res://systems/audio/c90_sonidos.gd")
const PZ := preload("res://systems/actor/piezas.gd")
var g
var fallas := 0
func ok(c: bool, q: String) -> void:
	print(("  bien  " if c else "  FALLA  ") + q)
	if not c: fallas += 1

func _abrir(m: String) -> void:
	g = load("res://systems/core/c90_game.gd").new()
	if m == "nightfall":
		g.map_script = load("res://systems/torre/torre_map.gd")
		g.map_estilo = "mapa"
		g.map_id = "nightfall"
		g.map_variante = "4:3"
		g.modo = "incursion"
		g.modo_n = 0
	elif m != "laboratorio":
		g.map_script = load("res://systems/map/mapa_horneado.gd")
		g.map_estilo = "mapa"
		g.map_id = m
	add_child(g)
	for i in 40: await get_tree().physics_frame
	g.controller.set_physics_process(false)

## Partes sólidas del mapa: [caja en el mundo (transformación al centro), medio tamaño, letra]
func _partes(m: String) -> Array:
	var r := []
	if m == "nightfall":
		for piso in range(0, 3):
			for s in g.map.planta(piso):
				if s.choques == null: continue
				var t: String = IMP.tabla(s.mod.id)
				for i in s.mod.d.choques.size():
					var p: Array = s.mod.d.choques[i]
					if int(p[8]) == 1: continue
					r.append([s.xf * Transform3D(Basis(Vector3.UP, -deg_to_rad(float(p[6]))), Vector3(float(p[0]), float(p[2]) + float(p[4]) * 0.5, float(p[1]))), Vector3(float(p[3]), float(p[4]), float(p[5])) * 0.5, t[i]])
		return r
	var tt: String = IMP.tabla(m)
	var k := -1
	for p in g.map.d.partes:
		if not bool(p.get("solid", false)) or str(p.s) == "seg" or (m == "laboratorio" and str(p.get("tag", "")) in ["losa", "descanso", "techo_losa"]): continue
		k += 1
		if bool(p.get("solo_jugador", false)): continue
		r.append([Transform3D(Basis(Vector3.UP, -deg_to_rad(float(p.get("rot", 0.0)))), Vector3(float(p.c[0]), float(p.y0) + float(p.t[1]) * 0.5, float(p.c[1]))), Vector3(float(p.t[0]), float(p.t[1]), float(p.t[2])) * 0.5, tt[k]])
	return r

func _mapa(m: String) -> void:
	await _abrir(m)
	var P := _partes(m)
	var sp: PhysicsDirectSpaceState3D = g.player.get_world_3d().direct_space_state
	var bien := {}
	var mal := {}
	seed(5)
	var tiros := 0
	for v in 900:
		var q: Array = P[randi() % P.size()]
		var x: Transform3D = q[0]
		var e := randi() % 4
		var n: Vector3 = [x.basis.x, -x.basis.x, x.basis.z, -x.basis.z][e]
		var de: Vector3 = x.origin + Vector3(0, randf_range(-0.6, 0.6) * q[1].y, 0) + n * ((q[1].x if e < 2 else q[1].z) + 0.8)
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(de, de - n * 3.0, SHOTS.MASK))
		if h.is_empty() or h.collider is Area3D or h.collider.has_meta("piso") or not h.collider.has_meta("mat"): continue
		var esp := {}
		for o in P:
			var l: Vector3 = (o[0] as Transform3D).affine_inverse() * (h.position as Vector3)
			if absf(l.x) < maxf(o[1].x, 0.05) + 0.02 and absf(l.y) < o[1].y + 0.02 and absf(l.z) < maxf(o[1].z, 0.05) + 0.02: esp["imp_" + IMP.LETRA[o[2]]] = true
		IMP.ultimo = ""; IMP._n = 0
		SHOTS.fire(get_tree(), de, -n, 20.0, g.player, [], {})
		tiros += 1
		if esp.has(IMP.ultimo): bien[IMP.ultimo] = int(bien.get(IMP.ultimo, 0)) + 1
		else: mal["%s en vez de %s" % [IMP.ultimo, esp.keys()]] = int(mal.get("%s en vez de %s" % [IMP.ultimo, esp.keys()], 0)) + 1
		if tiros % 12 == 0: await get_tree().physics_frame
	var hay := {}                                               # materiales que frenan balas en este mapa (barandas y ventanas de sólo jugador no cuentan: la bala las cruza)
	for o in P: hay[o[2]] = true
	ok(mal.is_empty() and bien.size() >= mini(5, hay.size()) and tiros > 200, "%s: %d tiros, %s %s" % [m, tiros, bien, "" if mal.is_empty() else "· MAL " + str(mal)])
	var pisos := {}
	for i in 60:
		var a: Vector3 = g.player.global_position + Vector3(randf_range(-9, 9), 1.2, randf_range(-9, 9))
		IMP.ultimo = ""; IMP._n = 0
		SHOTS.fire(get_tree(), a, Vector3.DOWN, 20.0, g.player, g.player.hitbox_rids(), {})
		pisos[IMP.ultimo] = int(pisos.get(IMP.ultimo, 0)) + 1
		if i % 8 == 0: await get_tree().physics_frame
	print("        piso: ", pisos)
	if m == "laboratorio":
		await _cuerpos()
		await _cerca()
	for t in get_tree().get_processed_tweens(): t.kill()
	g.queue_free()
	for i in 4: await get_tree().process_frame

func _cuerpos() -> void:
	var b = g.npcs[0]
	b.max_health = 1e6
	b.health = 1e6
	b.armor = {}
	b.protegido = 0.0
	b.process_mode = Node.PROCESS_MODE_DISABLED
	var r := {}
	for a in b.find_children("*", "Area3D", true, false):
		if not a.has_meta("zone"): continue
		var c: Vector3 = a.global_position
		for n in a.get_children():
			if n is CollisionShape3D: c = n.global_position
		IMP.ultimo = ""; IMP._n = 0
		SHOTS.fire(get_tree(), c + Vector3(0.02, 0.9, 0.0) if str(a.get_meta("zone")) == "head" else c + b.global_basis.z * 0.9, (Vector3.DOWN if str(a.get_meta("zone")) == "head" else -b.global_basis.z), 1.0, g.player, [], {})
		r[IMP.ultimo] = int(r.get(IMP.ultimo, 0)) + 1
		await get_tree().physics_frame
	ok(r.has("imp_cabeza") and r.has("imp_cuerpo") and r.has("imp_miembro"), "cuerpo por zona: %s" % r)

func _cerca() -> void:
	var b = g.npcs[0]
	var n := 0
	IMP._n = 0
	for i in 8:
		IMP.ultimo = ""
		IMP.pega("chapa", Vector3.ZERO, Vector3.UP, Vector3.DOWN, b)
		n += int(IMP.ultimo != "")
	ok(n == IMP.POR_TIRO, "un escopetazo de 8 perdigones suena %d veces" % n)
	var cab: Vector3 = g.player.global_position + Vector3(0, 1.55, 0)
	for q in [["m4a1", 0.6, "pasa_super"], ["m4a1", 4.0, "pasa_super"], ["m4a1", 9.0, ""], ["m1911", 0.6, "pasa_sub"], ["m4supp", 0.6, "pasa_super"]]:
		b.give_weapon("primary", q[0])
		b.equip_now("primary")
		await get_tree().physics_frame
		IMP.ultimo = ""; IMP._n = 0
		# por arriba, de punta a punta: en el laboratorio hay paredes; lo que se mira es el sonido de paso, no el del golpe
		IMP.pasa(cab + Vector3.UP * float(q[1]), float(q[1]), b)
		ok(IMP.ultimo == q[2], "%s a %.1f m: «%s»" % [q[0], q[1], IMP.ultimo])

func _disparos() -> void:
	var por := {}
	var mal := []
	var piezas := 0
	for id in Firearm.all_stats():
		if id.begins_with("_"): continue
		var w := Firearm.create(id)
		var f: String = SON.familia(w)
		por[f] = (por.get(f, []) as Array) + [id]
		if (SON._lista.get(f, []) as Array).size() < 3: mal.append("%s → %s sin sonido" % [id, f])
		w.stats["suppressed"] = true
		var s: String = SON.familia(w)
		if not s.begins_with("sil_") or (SON._lista.get(s, []) as Array).size() < 3: mal.append("%s con silenciador → %s" % [id, s])
		piezas += 1
		w.free()
	for f in por: print("        %-14s %2d  %s" % [f, por[f].size(), " ".join(por[f])])
	ok(mal.is_empty(), "%d armas, %d disparos distintos; con silenciador todas cambian %s" % [piezas, por.size(), mal])
	for n in ["hormigon", "yeso", "madera", "chapa", "acero", "piso", "tierra", "tela", "vidrio", "cuerpo", "miembro", "cabeza", "chaleco"]:
		if (SON._lista.get("imp_" + n, []) as Array).size() < 3: ok(false, "falta imp_" + n)

func _ready() -> void:
	SON.cargar()
	_disparos()
	var a := OS.get_cmdline_user_args()
	for m in (a if a.size() > 0 else PackedStringArray(["laboratorio", "hospital", "barco", "nightfall"])):
		await _mapa(m)
	print("IMPACTOS: %d fallas" % fallas)
	get_tree().quit(1 if fallas else 0)
