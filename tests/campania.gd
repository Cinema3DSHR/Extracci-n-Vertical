extends Node
## Prueba la CAMPAÑA sola: arma el capítulo, mira que los puestos y los objetivos se puedan pisar y que se llegue de uno al otro, y después lleva al jugador de punto a punto.
##   godot --headless --path . --fixed-fps 60 tests/campania.tscn -- [recorrido|callado|ritmo|anda|juega|sigilo|menu] [segundos] [semilla] [desde qué paso]
## Termina con «CAMPANIA n fallas».
const GameS := preload("res://systems/core/c90_game.gd")
const PR := preload("res://systems/modes/prestado.gd")
const MIS := preload("res://systems/campania/mision.gd")
var fallas := 0
var g
var p
func ok(c: bool, q: String) -> void:
	if not c:
		fallas += 1
	print(("  ok   " if c else "  FALLA ") + q)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var modo: String = a[0] if a.size() > 0 else "recorrido"
	if modo == "menu":
		await _menu()
		return
	seed(int(a[2]) if a.size() > 2 else 5)
	MIS.anotar_en({"paso": int(a[3]), "cap": 1} if a.size() > 3 else {})
	PR.fijo = MIS.KIT
	PR.poner()
	var t0 := Time.get_ticks_msec()
	g = GameS.new()
	g.map_script = load("res://systems/campania/mapa_mision.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "29:7:4:c1"
	g.modo = "campania"
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	print("armada en %d ms · %d cuerpos" % [Time.get_ticks_msec() - t0, g.npcs.size()])
	g.controller.set_physics_process(false)
	p.voces.subtitulo.connect(func(q, t, _s): print("%6.1f  %-10s %s" % [p.transcurrido, q, t]))
	p.baja.connect(func(q, v, _c): print("%6.1f  — %s bajó a %s" % [p.transcurrido, q.nombre if q else "? (%d sangrados)" % v.a.injuries.bleeds.size(), v.nombre]))
	_plano()
	if modo == "recorrido":
		await _recorrido()
	elif modo == "callado":
		await _callado()
	elif modo == "ritmo":
		await _ritmo()
	elif modo == "alex":
		await _alex()
	elif modo == "anda":
		await _anda(float(a[1]) if a.size() > 1 else 170.0, int(a[4]) if a.size() > 4 else 99)
	elif modo == "sigilo":
		await _sigilo(float(a[1]) if a.size() > 1 else 200.0, int(a[4]) if a.size() > 4 else 99)
	elif modo == "juega":
		await _juega(float(a[1]) if a.size() > 1 else 200.0)
	PR.sacar()
	PR.fijo = {}
	MIS.anotar_en({})
	print("CAMPANIA %d fallas" % fallas)
	get_tree().quit(0 if fallas == 0 else 1)

func _plano() -> void:
	var c = MIS.CAP
	var nav = p.nav
	var antes: Vector3 = p._piso(c.PUNTOS[0].p)
	for i in c.PASOS.size():
		var o: Vector3 = p._piso(c.PASOS[i].p)
		ok(o.distance_to(c.PASOS[i].p) < 1.6, "paso %s: se puede pisar (%.1f m)" % [c.PASOS[i].id, o.distance_to(c.PASOS[i].p)])
		var r = nav.camino(antes, o)
		var l := 0.0
		for k in range(1, r.size()):
			l += r[k].distance_to(r[k - 1])
		ok(r.size() > 0 and r[r.size() - 1].distance_to(o) < 1.5, "se llega al paso %s: %d m" % [c.PASOS[i].id, int(l)])
		antes = o
		var q: Vector3 = p._piso(c.PUNTOS[i].p)
		ok(q.distance_to(c.PUNTOS[i].p) < 1.6, "punto de control %d (%.1f m)" % [i, q.distance_to(c.PUNTOS[i].p)])
	for t in c.GENTE:
		for u in c.GENTE[t]:
			for r in u.g:
				for w in r:
					var x: Vector3 = p._piso(w[0])
					if x.distance_to(w[0]) > 2.0:
						ok(false, "tramo %d %s: %s cae a %.1f m" % [t, u.id, w[0], x.distance_to(w[0])])
					elif nav.camino(antes, x).is_empty():
						ok(false, "tramo %d %s: no se llega a %s" % [t, u.id, w[0]])

func _fr(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## Lleva al jugador, invencible y sin que lo vean, de objetivo en objetivo.
func _recorrido() -> void:
	await _fr(60)
	p.intocable = true
	ok(p.paso == 0, "arranca en el primer paso")
	for i in p.pasos.size():
		var r = p.nav.camino(p.yo.pos(), p._piso(p.pasos[i].p))
		var n := 0
		for w in r:
			p.yo.a.global_position = w + Vector3.UP * 0.05
			n += 1
			await _fr(4)
			if n % 5 == 0:
				var v: int = p._mercs.filter(func(b): return b.vivo and not b.afuera).size()
				if v > 15: ok(false, "hay %d" % v)
			if p.paso != i or i == 5 and n > r.size() / 2:
				break
		if p.paso == i and str(p.pasos[i].id) == "estacion":
			for y in 20:
				p.yo.a.global_position = p._piso(Vector3(24.2, 7.2, 34.0))
				await _fr(4)
		await _fr(60)
		if str(p.pasos[i].id) == "tablero":
			ok(p.usables.size() == 1, "el tablero está a mano")
			p.yo.a.global_position = p._piso(p.usables[0].p)
			await _fr(20)
			ok(p.mano.que == "mision", "se ofrece cortar la luz (%s)" % p.mano.que)
			p.mano.use(p.yo.a)
			await _fr(30)
			ok(p.torre.apagon > 0.0, "se cortó la luz")
		if str(p.pasos[i].id) == "tarjeta":
			g.player.inventory.add("tarjeta_boveda", 1) if g.player.inventory.has_method("add") else null
			await _fr(30)
		await _fr(150)
		print("paso %d → %d · en el piso: %d mercenarios, %d activos, Alex a %.1f m" % [i, p.paso, p._mercs.filter(func(b): return b.vivo and not b.afuera).size(),
			p._mercs.filter(func(b): return b.activo).size(), p.alex.pos().distance_to(p.yo.pos())])
		if i < p.pasos.size() - 1:
			ok(p.paso == i + 1, "pasó al siguiente")
			ok(p.alex.pos().distance_to(p.yo.pos()) < 24.0, "Alex lo sigue")
	# ---- Alex cae y lo levanta el jugador
	p.alex.a.armor.clear()
	p.alex.a.take_damage({"type": "bullet", "zone": "head", "damage": 900.0, "dir": Vector3.RIGHT, "point": p.alex.ojo(), "shooter": null})
	await _fr(10)
	ok(p.alex.caido and p.alex.vivo, "Alex cae herido, no muere")
	p.yo.a.global_position = p._piso(p.nav.al_lado(p.alex.pos(), 0.8))
	await _fr(20)
	p.yo.a.revive(p.alex.a)
	for i in 14:
		await _fr(30)
		if not p.alex.caido: break
	ok(not p.alex.caido and p.alex.a.health > 40.0, "el jugador lo levanta (vida %d)" % p.alex.a.health)
	# ---- los cuerpos se revisan
	var m0: int = p.botin.sueltos.size()
	for b in p._mercs:
		if b.vivo and not b.afuera:
			_bajar(b)
			break
	await _fr(10)
	ok(p.botin.sueltos.size() > m0 and not p.botin.sueltos.back().items.is_empty(), "el caído deja lo suyo: %s" % [p.botin.sueltos.back().items if p.botin.sueltos.size() > m0 else []])
	# ---- caer y volver
	p.intocable = false
	for b in p._mercs:                                           # acá se mira sólo cómo se levantan uno al otro
		if not b.afuera: p._afuera(b)
	var paso: int = p.paso
	p.alex.caido = false
	p.yo.a.protegido = 0.0
	p.yo.a.take_damage({"type": "bullet", "zone": "head", "damage": 900.0, "dir": Vector3.RIGHT, "point": p.yo.ojo(), "shooter": null})
	await _fr(5)
	ok(p.estado_oliver == "caido" and p.yo.vivo, "con Alex en pie, cae herido y no muere")
	for i in 40:
		await _fr(30)
		if p.estado_oliver == "": break
	ok(p.estado_oliver == "" and p.yo.vivo, "Alex lo levanta (a %.1f m, alarma %s, levanta %.1f, caido %s, estado %d)" % [p.alex.pos().distance_to(p.yo.pos()), p.en_alarma(), p._levanta, p.alex.caido, p.yo.a.state])
	p.yo.a.protegido = 0.0
	p._ayudas = 0
	p.yo.a.armor.clear()
	p.yo.a.take_damage({"type": "bullet", "zone": "head", "damage": 900.0, "dir": Vector3.RIGHT, "point": p.yo.ojo(), "shooter": null})
	await _fr(140)
	ok(not p.yo.vivo, "la segunda vez se termina el intento")
	ok(g.hud_p._cartel != null, "aparece el cartel de reintentar")
	p.reintentar()
	await _fr(120)
	ok(p.yo.vivo and p.paso == paso and p.yo.pos().distance_to(p._lugar_punto()) < 3.0, "vuelve al punto de control")
	ok(int(MIS.leer().get("paso", -1)) == paso, "el punto de control queda guardado")

## El jugador lo maneja una cabeza de bot que va hacia el objetivo: para ver que la gente reaccione sin errores.
func _juega(seg: float) -> void:
	for h in g.get_children():
		if h.get_script() != null and str(h.get_script().resource_path).ends_with("c90_camrot.gd"):
			h.queue_free()
	await _fr(40)
	var y = p.yo
	y.destreza(7)                                                    # la vida, la de siempre: cuántas veces cae dice cuán difícil es entrando a lo bruto
	var caidas := [0]
	p.cayo_oliver.connect(func(): caidas[0] += 1)
	var t := 0.0
	var ult := 0.0
	p.cayo_oliver.connect(func(): print("%6.1f  *** cayó en el paso %d" % [p.transcurrido, p.paso]); get_tree().create_timer(1.0).timeout.connect(p.reintentar))
	while t < seg and not p.fin:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if y.vivo and p.estado_oliver == "":
			if y.ve or y.perdido_t < 2.5:
				y.tick(1.0 / 60.0)
				ult = -99.0
			else:
				if t - ult > 8.0:
					ult = t
					y._ir(p._piso(MIS.CAP.PUNTOS[1].p if p.paso == 0 else p.pasos[p.paso].p))
				y._pensar(1.0 / 60.0) if int(t * 60.0) % 10 == 0 else null
				y.a.inp.fire = false
				y.a.inp.move = Vector2.ZERO
				y._atajo_t = 9.0
				y._andar(1.0 / 60.0, y.a.inp)
				if y.a.inp.move.length() > 0.1:
					y.a.inp.aim = y.a.inp.move.normalized()
					y.a.aim_dir = y.a.inp.aim
				y._puertas()
			_al_mando()
			if p.paso == 2 and not p.usables.is_empty() and y.pos().distance_to(p.usables[0].p) < 2.0:
				p.usables[0].fn.call()
			if p.paso == 4 and y.pos().distance_to(p.pasos[4].p) < 2.5:
				y.a.inventory.add("tarjeta_boveda", 1)
		if int(t * 60.0) % 900 == 0:
			print("%6.1f  paso %d en %s · vida %d · alarma %.0f · %d en pie, %d activos · Alex %.1f m%s" % [p.transcurrido, p.paso, y.pos().round(), y.a.health, p._busca,
				p._mercs.filter(func(b): return b.vivo and not b.afuera).size(), p._mercs.filter(func(b): return b.activo).size(), p.alex.pos().distance_to(y.pos()), " (caído)" if p.alex.caido else ""])
	print("    llegó al paso %d%s en %.0f s; cayó %d veces" % [p.paso, " y terminó" if p.fin else "", t, caidas[0]])

## ¿Se puede sin que se entere nadie? Un jugador paciente: agachado, se queda quieto si ve a uno, y tira sólo si nadie más lo ve caer o si Alex ya tiene al otro.
var _exp := {"n": 0, "alex": 0, "yo": 0, "par": 0, "cruces": 0}
func _sigilo(seg: float, hasta := 99) -> void:
	for h in g.get_children():
		if h.get_script() != null and str(h.get_script().resource_path).ends_with("c90_camrot.gd"):
			h.queue_free()
	await _fr(40)
	var y = p.yo
	var t := 0.0
	var ult := -99.0
	var alarmas := 0
	var antes := false
	var caidas := [0]
	var bajas := 0
	var espera := 0.0
	var apunta := 0.0
	var paso := -1
	p.cayo_oliver.connect(func(): caidas[0] += 1; get_tree().create_timer(1.0).timeout.connect(p.reintentar))
	while t < seg and not p.fin and p.paso < hasta:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if p.paso != paso:
			paso = p.paso
			print("%6.1f  *** paso %d" % [t, paso])
			ult = -99.0
		if p.en_alarma() and not antes:
			alarmas += 1
			print("%6.1f  !!! alarma en %s" % [t, y.pos().round()])
		antes = p.en_alarma()
		if int(t * 60.0) % 12 == 0 and not antes and not p.sabe(p.alex.pos(), 20.0).is_empty():      # ¿cuánto lo dejan a la vista, a él y al jugador?
			var alto := 0.95 if p.alex.a.posture != "stand" else 1.5
			_exp.n += 1
			_exp.alex += int(p.alex.expuesto(p.alex.pos(), alto) >= 0.9)
			_exp.yo += int(p.alex.expuesto(y.pos(), 0.95) >= 0.9)
			_exp.par += int(p.alex.par)
			_exp.cruces += int(not p.alex.cruce.is_empty())
		if not y.vivo or p.estado_oliver != "":
			continue
		_al_mando()
		y.a.inp.fire = false
		y.a.inp.move = Vector2.ZERO
		y.a.inp.crouch = true
		var b = null
		for o in p._mercs:
			if o.vivo and not o.afuera and o != p.alex.tiro and o.pos().distance_to(y.pos()) < 22.0 and p.torre.linea(y.ojo(), o.pecho()) and (b == null or o.sos > b.sos + 0.1 or o.pos().distance_to(y.pos()) < b.pos().distance_to(y.pos())):
				b = o
		if b != null and (espera < 25.0 or p.en_alarma()):
			_apuntar(b)
			espera += 1.0 / 60.0
			apunta += 1.0 / 60.0
			var te: Array = p._testigos(b, true)
			if apunta > 0.7 and (p.en_alarma() or te.is_empty() or te.size() == 1 and te[0] == p.alex.tiro and p.alex.listo_para_tirar()):
				apunta = 0.0
				espera = 0.0
				bajas += 1
				_bajar(b)
			continue
		apunta = 0.0
		if b == null:
			espera = maxf(espera - 1.0 / 60.0, 0.0)
		if t - ult > 8.0:
			ult = t
			y._ir(p._piso(MIS.CAP.PUNTOS[1].p if p.paso == 0 else p.pasos[p.paso].p))
		y._atajo_t = 9.0
		y._andar(1.0 / 60.0, y.a.inp)
		if y.a.inp.move.length() > 0.1:
			y.a.inp.aim = y.a.inp.move.normalized()
			y.a.aim_dir = y.a.inp.aim
		y._puertas()
		if p.paso == 2 and not p.usables.is_empty() and y.pos().distance_to(p.usables[0].p) < 2.0:
			p.usables[0].fn.call()
		if p.paso == 4 and y.pos().distance_to(p.pasos[4].p) < 2.5 and y.a.inventory.count("tarjeta_boveda") == 0:
			y.a.inventory.add("tarjeta_boveda", 1)
	print("    paciente: paso %d%s en %.0f s · %d bajas · %d alarmas · cayó %d veces" % [p.paso, " y terminó" if p.fin else "", t, bajas, alarmas, caidas[0]])
	print("    con gente cerca (%d muestras): Alex a la vista %d%%, el jugador %d%% · a la par %d%% · pidiendo cruzar %d%%" % [_exp.n, _exp.alex * 100 / maxi(_exp.n, 1), _exp.yo * 100 / maxi(_exp.n, 1), _exp.par * 100 / maxi(_exp.n, 1), _exp.cruces * 100 / maxi(_exp.n, 1)])
	ok(p.fin or p.paso >= hasta, "con paciencia se pasa")

## ¿El compañero lleva el paso del jugador? Mismo recorrido a distintos ritmos; después, las puertas.
func _ritmo() -> void:
	await _fr(40)
	var y = p.yo
	p.intocable = true
	for h in g.get_children():
		if h.get_script() != null and str(h.get_script().resource_path).ends_with("c90_camrot.gd"):
			h.queue_free()
	var ida: Vector3 = y.pos()
	var lejos: Vector3 = p._piso(MIS.CAP.PUNTOS[1].p)
	for r in [["corre", 1.0, false], ["camina", 0.75, false], ["callado", 0.36, false], ["agachado", 0.7, true], ["corre otra vez", 1.0, false]]:
		var t := 0.0
		var u := {"v": 0.0, "va": 0.0, "d": 0.0, "dm": 0.0, "n": 0, "bajo": 0, "gait": {}, "adel": 0, "atras": 0, "inc": 0.0}
		y._ir(lejos if y.pos().distance_to(lejos) > y.pos().distance_to(ida) else ida)
		y.a.inp.crouch = r[2]
		while t < 10.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if int(t * 60.0) % 60 == 0:
				for b in p._mercs:
					if not b.afuera: p._afuera(b)
			y.a.inp.move = Vector2.ZERO
			y._atajo_t = 9.0
			y._andar(1.0 / 60.0, y.a.inp)
			y.a.inp.move = y.a.inp.move.normalized() * r[1]
			if y.a.inp.move.length() > 0.1:
				y.a.inp.aim = y.a.inp.move.normalized()
				y.a.aim_dir = y.a.inp.aim
			_al_mando()
			y._puertas()
			if t > 2.0 and not u.has("sale"): u.sale = t
			u.par = int(u.get("par", 0)) + int(p.alex.par)
			u.giro = maxf(float(u.get("giro", 0.0)), absf(angle_difference(float(u.get("g0", p.alex.a.aim_dir.angle())), p.alex.a.aim_dir.angle())) * 60.0)
			u.g0 = p.alex.a.aim_dir.angle()
			u.lejos = maxf(float(u.get("lejos", 0.0)), p.alex.pos().distance_to(y.pos()))
			if t > (4.0 if r[0] == "camina" else 1.0) and u.has("sale") and y.ri < y.ruta.size():
				u.n += 1
				u.v += y.a.velocity.length()
				u.va += p.alex.a.velocity.length()
				var d: float = p.alex.pos().distance_to(y.pos())
				u.d += d
				u.dm = maxf(u.dm, d)
				u.bajo += int(p.alex.a.posture != "stand")
				u.gait[p.alex.a.gait] = int(u.gait.get(p.alex.a.gait, 0)) + 1
				if (p.alex.pos() - y.pos()).dot(y.a.aim_world()) < -0.5: u.paso = true      # al dar la vuelta, primero lo pasa
				u.adel += int(u.has("paso") and (p.alex.pos() - y.pos()).dot(y.a.aim_world()) > 0.6)
				u.atras += int(p.alex.a.aim_world().dot(y.a.aim_world()) < -0.3)
				u.inc = maxf(u.inc, absf(p.alex.a._lean))
		var n: float = maxf(u.n, 1)
		print("%-14s jugador %.2f m/s · Alex %.2f m/s · a %.1f m (máx %.1f) · agachado %d%% · adelante %d%% · mira atrás %d%% · inclina %.1f · %s" % [r[0], u.v / n, u.va / n, u.d / n, u.dm, u.bajo * 100 / n, u.adel * 100 / n, u.atras * 100 / n, u.inc, u.gait])
		print("               a la par %d%% del tiempo, lo más lejos que quedó %.1f m, giro más rápido %d°/s" % [u.get("par", 0) * 100 / (t * 60.0), u.lejos, rad_to_deg(u.giro)])
		ok(u.lejos < 8.0, "%s: sale con él" % r[0])
		ok(u.n > 100 and (absf(u.va / u.v - 1.0) < 0.25 or absf(u.va - u.v) / n < 0.4), "%s: misma velocidad" % r[0])
		ok(u.d / n < 5.0 and u.dm < 7.5, "%s: no se queda" % r[0])
		ok(u.bajo / n > 0.8 if r[2] else u.bajo / n < 0.05, "%s: la misma postura" % r[0])
	y.a.inp.crouch = false
	y.a.inp.move = Vector2.ZERO
	# ---- parado: no baila en el lugar
	for i in 150:
		if i % 30 == 0:
			for b in p._mercs:
				if not b.afuera: p._afuera(b)
		await get_tree().physics_frame
	var q: Vector3 = p.alex.pos()
	var baila := 0.0
	for i in 480:
		if i % 60 == 0:                                          # sin nadie cerca: con gente cerca, acomodarse mejor tapado es lo que tiene que hacer
			for b in p._mercs:
				if not b.afuera: p._afuera(b)
		await get_tree().physics_frame
		baila += p.alex.a.velocity.length() / 60.0
	ok(baila < 1.5, "parado, Alex se queda quieto (caminó %.1f m en 8 s)" % baila)
	# ---- puertas
	var ps := []
	for s in p.torre._pisos[p.torre.piso_en(y.pos())]:
		for v in s.vivas:
			if not v.abierta and not v.rota and not v.has("llave") and p.torre.nodo_puerta(v) != null: ps.append(v)
	print("puertas cerradas acá: %d" % ps.size())
	var hechas := 0
	for v in ps:
		if hechas >= 4: break
		var e := 2 if str(v.ori) == "h" else 0
		var de: Vector3 = v.p
		de[e] += 1.3
		var al: Vector3 = v.p
		al[e] -= 2.6
		if not p.nav.pisable(de) or not p.nav.pisable(al) or p._piso(de).distance_to(de) > 1.0: continue
		hechas += 1
		y.a.global_position = p._piso(de)
		p.alex.a.global_position = p._piso(p.nav.al_lado(de + (de - v.p) * 1.4, 0.4))
		p.alex._huella.clear()
		var dd: Vector3 = v.p - de
		y.a.aim_dir = Vector2(dd.x, -dd.z).normalized()
		y.a.inp.aim = y.a.aim_dir
		for i in 50:
			_al_mando()
			await get_tree().physics_frame
		var en_medio: float = Vector2(p.alex.pos().x - v.p.x, p.alex.pos().z - v.p.z).length()
		y.a.door_open(p.torre.nodo_puerta(v))
		await _fr(50)
		var c := 0.0
		var freno := 0.0
		var antes := false
		y._ir(p._piso(al))
		while c < 6.0 and y.ri < y.ruta.size():
			await get_tree().physics_frame
			c += 1.0 / 60.0
			y.a.inp.move = Vector2.ZERO
			y._andar(1.0 / 60.0, y.a.inp)
			_al_mando()
			freno += float(c > 0.4 and y.a.inp.move.length() > 0.2 and y.a.velocity.length() < 0.25) / 60.0
			antes = antes or (p.alex.pos()[e] - v.p[e]) * (al[e] - v.p[e]) > 0.0 and (y.pos()[e] - v.p[e]) * (al[e] - v.p[e]) <= 0.0
		y.a.inp.move = Vector2.ZERO
		var s := 0.0
		while s < 6.0 and (p.alex.pos()[e] - v.p[e]) * (al[e] - v.p[e]) <= 0.3:
			await get_tree().physics_frame
			s += 1.0 / 60.0
		print("puerta %s: abierta %s · Alex a %.1f m del marco al abrir · frenado %.1f s · Alex entró %.1f s después · queda a %.1f m del marco" % [v.p.round(), v.abierta, en_medio, freno, s, await _del_marco(v)])
		ok(v.abierta and freno < 0.4 and not antes, "abre, pasa primero y nadie lo frena")
		ok(s < 3.0, "Alex entra atrás")
	ok(hechas > 0, "se probaron %d puertas" % hechas)

## A los tres segundos de parado, a cuánto del marco quedó.
func _del_marco(v: Dictionary) -> float:
	await _fr(180)
	var d := Vector2(p.alex.pos().x - v.p.x, p.alex.pos().z - v.p.z).length()
	ok(d > 0.95, "no se queda parado en la puerta")
	return d

## La misión entera caminando de verdad (puertas, escaleras, Alex detrás), sin nadie que moleste: tiene que terminar sola.
func _anda(seg: float, hasta := 99) -> void:
	await _fr(40)
	var y = p.yo
	for h in g.get_children():
		if h.get_script() != null and str(h.get_script().resource_path).ends_with("c90_camrot.gd"):
			h.queue_free()
	var t := 0.0
	var ult := -99.0
	var lejos := 0.0
	var paso := -1
	var sin_andar := 0.0
	var antes: Vector3 = y.pos()
	ok(p.alex.pos().distance_to(y.pos()) > 0.8, "Alex arranca al lado, no encima (%.1f m)" % p.alex.pos().distance_to(y.pos()))
	while t < seg and not p.fin and p.paso < hasta:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if int(t * 60.0) % 30 == 0:
			for b in p._mercs:
				if not b.afuera: p._afuera(b)
			sin_andar = 0.0 if y.pos().distance_to(antes) > 0.4 else sin_andar + 0.5
			antes = y.pos()
			lejos = maxf(lejos, p.alex.pos().distance_to(y.pos()))
			if sin_andar >= 12.0 and fmod(sin_andar, 12.0) == 0.0:
				var ch := []
				for i in y.a.get_slide_collision_count():
					var c = y.a.get_slide_collision(i)
					ch.append("%s n%s en %s" % [c.get_collider().get_path().get_concatenated_names().right(60) if c.get_collider() is Node else "?", c.get_normal().snapped(Vector3.ONE * 0.1), c.get_position().snapped(Vector3.ONE * 0.1)])
				print("%6.1f  quieto %d s en %s, paso %d, ruta %d/%d → %s · mueve %s vel %s · Alex %s · %s" % [t, sin_andar, y.pos(), p.paso, y.ri, y.ruta.size(), y.ruta[mini(y.ri, y.ruta.size() - 1)] if not y.ruta.is_empty() else Vector3.INF, y.a.inp.move, y.a.velocity, p.alex.pos(), ch])
		if p.paso != paso:
			paso = p.paso
			print("%6.1f  *** paso %d en %s · Alex a %.1f m en %s" % [t, paso, y.pos().round(), p.alex.pos().distance_to(y.pos()), p.alex.pos().round()])
			ult = -99.0
		if t - ult > 8.0:
			ult = t
			y._ir(p._piso(MIS.CAP.PUNTOS[1].p if p.paso == 0 else p.pasos[p.paso].p))     # la estación termina arriba de la escalera
		y.a.inp.move = Vector2.ZERO
		y._atajo_t = 9.0                                            # por donde va la red, sin cortar camino
		y._andar(1.0 / 60.0, y.a.inp)
		if y.a.inp.move.length() > 0.1:
			y.a.inp.aim = y.a.inp.move.normalized()
			y.a.aim_dir = y.a.inp.aim
		_al_mando()
		y._puertas()
		if p.paso == 2 and not p.usables.is_empty() and y.pos().distance_to(p.usables[0].p) < 2.0:
			p.usables[0].fn.call()
		if p.paso == 4 and y.pos().distance_to(p.pasos[4].p) < 2.5 and y.a.inventory.count("tarjeta_boveda") == 0:
			y.a.inventory.add("tarjeta_boveda", 1)
	ok(p.fin or p.paso >= hasta, "la misión termina caminando (%.0f s, paso %d, en %s)" % [t, p.paso, y.pos()])
	ok(lejos < 30.0, "Alex no se queda atrás (a lo sumo %.0f m)" % lejos)

## El que piensa da el movimiento en coordenadas del mundo, y el jugador lo recibe relativo a la cámara: sin esto camina para cualquier lado.
func _al_mando() -> void:
	p.yo.a.cam_yaw = 0.0
	p.yo.a.vista_persona = false

func _apuntar(b) -> void:
	var d: Vector3 = b.ojo() - p.yo.ojo()
	p.yo.a.aim_dir = Vector2(d.x, -d.z).normalized()
	p.yo.a.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func _bajar(b) -> void:
	b.a.armor.clear()
	b.a.take_damage({"type": "bullet", "zone": "head", "bone": "mixamorig_Head", "damage": 900.0, "dir": p.yo.a.aim_world(), "point": b.ojo(), "shooter": p.yo.a})

func _grupo(id: String) -> Array:
	return p._mercs.filter(func(b): return b.vivo and not b.afuera and str(b.get_meta("grupo", "")) == id)

## Un lugar desde donde se ve a todos los de `l`, a unos `r` metros.
func _desde(l: Array, r: float) -> Vector3:
	var mejor: Vector3 = l[0].pos()
	var mv := -1e9
	for i in 900:
		var w: Vector3 = p._piso(l[0].pos() + Vector3(randf_range(-r, r), 0, randf_range(-r, r)))
		if absf(w.y - l[0].pos().y) > 0.5 or not l.all(func(b): return p.torre.linea(w + Vector3(0, 1.0, 0), b.pecho()) and p.torre.linea(w + Vector3(0, 0.95, 0), b.ojo())):
			continue
		var v: float = -absf(w.distance_to(l[0].pos()) - r + 1.5)
		for b in l:
			v -= maxf((w - b.pos()).normalized().dot(b.a.aim_world()) - 0.2, 0.0) * 8.0
		for b in p._mercs:                                            # que no lo esté mirando otro
			if not l.has(b) and b.vivo and not b.afuera and (w - b.pos()).normalized().dot(b.a.aim_world()) > 0.4 and p.torre.linea(b.ojo(), w + Vector3(0, 1.0, 0)):
				v -= 9.0
		if v > mv:
			mv = v
			mejor = w
	return mejor

## Lo táctico: que Alex frene, elija al otro y tire a la vez; que el de la columna caiga con el tren; que un cuerpo a la vista dé la alarma.
func _callado() -> void:
	await _fr(60 * 4)
	p.voces.calla()
	var y = p.yo
	y.a.inp.crouch = true
	# ---- el de la columna y el tren
	var otros := _grupo("fondo") + _grupo("norte") + _grupo("seguridad")
	var donde := {}
	for b in otros:                                              # los demás, a un costado: acá se mira sólo a estos dos
		donde[b] = b.pos()
		p._afuera(b)
	var c = _grupo("columna")[0]
	c.ronda = [c.ronda[0]]
	c.ri_r = 0
	await _fr(60 * 6)
	y.a.global_position = _desde([c], 12.0)
	print("columna en %s, yo en %s a %.1f, linea %s" % [c.pos(), y.pos(), y.pos().distance_to(c.pos()), p.torre.linea(y.pos() + Vector3(0, 1.1, 0), c.pecho())])
	for i in 60 * 24:
		_apuntar(c)
		await get_tree().physics_frame
		if p._dichos.has("u_tren_ahora"): break
	print("tren %s · ojo %s · linea %s · alarma %s · postura %s · frenado %.1f · apunta %s" % [p.tren, y.ojo(), p.torre.linea(y.ojo(), c.pecho()), p.en_alarma(), y.a.posture, p._frenado, p._mira_a == c])
	ok(p._dichos.has("u_anden") and p._dichos.has("u_tren_ahora"), "Alex avisa del tren y después da la orden (tapa %.2f)" % p.tapa())
	_bajar(c)
	await _fr(60)
	ok(not p.en_alarma(), "cae con el tren y no se entera nadie")
	await _fr(60 * 8)
	# ---- los dos que charlan
	var l := _grupo("charla")
	p.caidos.clear()
	ok(l.size() == 2, "los que charlan están")
	y.a.global_position = _desde(l, 10.0)
	p.alex.a.global_position = p._piso(p.nav.al_lado(y.pos(), 1.8))
	p.alex.ancla = Vector3.INF
	var dijo := false
	print("antes: %s %s · sos %.2f %.2f · vivo %s" % [l[0].est, l[1].est, l[0].sos, l[1].sos, y.vivo])
	for i in 60 * 25:
		_apuntar(l[0])
		await get_tree().physics_frame
		if p.alex.tiro == l[1] and p.alex.listo_para_tirar() and (p.voces.hace("alex.yo_der") < 3.0 or p.voces.hace("alex.yo_izq") < 3.0 or p.voces.hace("alex.lo_tengo") < 3.0 or p.voces.hace("alex.ahora_ya") < 2.0):
			dijo = true
			break
	print("tiro %s · listo %s · apunta %s · testigos %d · mudo %s · ver %s" % [p.alex.tiro, p.alex.listo_para_tirar(), p._mira_a == l[0], p._testigos(l[0], true).size(), p.PZ.ef(y.a.weapon(), "pz_fogonazo"), p.torre.linea(y.ojo(), l[0].pecho())])
	print("  mira %.4f" % (l[0].pecho() - y.ojo()).normalized().dot(y.a.fire_dir()))
	ok(dijo, "Alex elige al otro y lo dice (a %.0f m; sospechan %.2f y %.2f)" % [y.pos().distance_to(l[0].pos()), l[0].sos, l[1].sos])
	_bajar(l[0])
	await _fr(40)
	ok(not l[1].vivo, "tiran a la vez: cae el segundo")
	await _fr(60 * 3)
	ok(not p.en_alarma(), "sin alarma")
	# ---- descubiertos
	var f := otros
	for b in otros:
		p._levantar_a(b)
		b.puesto([[donde[b], Vector3.INF]])
		p._poner(b, donde[b])
	await _fr(30)
	if not f.is_empty():
		y.a.inp.crouch = false
		for i in 60 * 14:
			var de: Vector3 = p._piso(f[0].pos() + f[0].a.aim_world() * 6.0)
			if i % 60 == 0 and p.torre.linea(de + Vector3(0, 1.2, 0), f[0].ojo()):
				y.a.global_position = de
			await get_tree().physics_frame
			if p.en_alarma(): break
		ok(p.en_alarma(), "a siete metros y de frente, lo descubren (sos %.2f, %s)" % [f[0].sos, f[0].est])
		y.a.global_position = p._lugar_punto()
		p.intocable = true
		for i in 100:
			await _fr(60)
			if not p.en_alarma(): break
		ok(not p.en_alarma(), "sin verlo, al rato desisten")

## Desde el menú de verdad: la apertura, la carga, la misión y volver con lo tuyo intacto.
func _menu() -> void:
	MIS.anotar_en({})
	load("res://systems/net/en_linea.gd").poner(Online)
	Online.jugar_local()
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _fr(20)
	PR.REJ.al_dia()
	var eq := [Profile.equipped, Profile.worn, Profile.contents, Profile.ammo, Profile.supplies, Profile.selected].duplicate(true)
	m.start_partida({"mapa": "nightfall", "modo": "campania", "n": 0, "tam": "", "variante": "", "mundo": true, "nombre": "LA ESTACIÓN", "capitulo": "c1", "fotos": ["estacion"]})
	var vio := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 45000:
		await get_tree().physics_frame
		for h in m.get_children():
			if h.get_script() != null and str(h.get_script().resource_path).ends_with("cine_avion.gd"):
				vio = true
		if m.partida != null and m.partida.armada and m.partida.partida.andando: break
	ok(vio, "se ve la apertura")
	ok(m.partida != null and m.partida.partida.andando, "arranca la misión")
	ok(PR.activo() and str(Profile.equipped.primary) == "m4a1", "con el equipo de la misión")
	ok(m.partida.player.weapons.primary.stats.has("pz_laser"), "el fusil lleva láser y silenciador")
	await _fr(120)
	m.partida.match_over.emit({"result": "menu"})
	await _fr(30)
	ok(not PR.activo() and m.menu != null, "vuelve al menú")
	var des := [Profile.equipped, Profile.worn, Profile.contents, Profile.ammo, Profile.supplies, Profile.selected]
	for i in 6:
		for k in des[i].keys() + eq[i].keys():
			if JSON.stringify(des[i].get(k)) != JSON.stringify(eq[i].get(k)):
				ok(false, "cambió %d %s: %s → %s" % [i, k, str(eq[i].get(k)).left(90), str(des[i].get(k)).left(90)])
	MIS.anotar_en({})
	print("CAMPANIA %d fallas" % fallas)
	get_tree().quit(0 if fallas == 0 else 1)


## Alex como un operador más: sólo informa lo que ve, cruza cuando lo cubren, dispara igual si el jugador erró, pregunta en las puertas con gente; y al que cae se le corta la voz.
func _alex() -> void:
	await _fr(60 * 5)
	p.voces.calla()
	p.dureza = 0.0                                              # que no lo descubran: acá se mira a Alex
	p._faltan.clear()
	var y = p.yo
	var x = p.alex
	y.a.inp.crouch = true
	# ---- la charla se corta cuando uno cae
	var l := _grupo("charla")
	for b in p._mercs:
		if not b.afuera and not b in l: p._afuera(b)
	p._faltan.clear()
	y.a.global_position = _desde(l, 10.0)
	x.a.global_position = p._piso(p.nav.al_lado(y.pos(), 2.2))
	x.ancla = Vector3.INF
	# ---- no habla de lo que no vio
	var mintio := false
	var canto := false
	for i in 60 * 12:
		await get_tree().physics_frame
		for k in ["alex.veo_uno", "alex.detecto", "alex.veo_dos", "alex.veo_tres"]:
			if p.voces.datos.has(k) and p.voces.hace(k) < 0.03:
				canto = true
				var n := 0
				for b in l: n += int(p.torre.linea(x.ojo(), b.pecho()) or p.torre.linea(x.ojo(), b.ojo()))
				if n < (1 if k in ["alex.veo_uno", "alex.detecto"] else 2): mintio = true
		if i % 30 == 0: y.a.aim_dir = Vector2((l[0].pos() - y.pos()).x, -(l[0].pos() - y.pos()).z).normalized()
	ok(canto and not mintio, "Alex informa y sólo lo que tiene a la vista")
	p._dichos.erase("charla")
	p._charla = {}
	p._oidas.clear()
	var h := false
	for i in 60 * 40:
		p._dichos["charla"] = -99.0
		await get_tree().physics_frame
		if not p._charla.is_empty() and int(p._charla.i) == 2 and p.voces.habla_de(p._charla.g.values()[1]):
			h = true
			break
	ok(h, "los dos charlan por turnos (%s)" % [p._oidas.keys()])
	var quien = p._charla.g.values()[1] if h else l[1]
	var otro = l[0] if quien == l[1] else l[1]
	# ---- el jugador le tira al otro y erra: Alex baja igual al suyo y al que hablaba se le corta la palabra
	for i in 60 * 12:
		_apuntar(otro)
		await get_tree().physics_frame
		if x.tiro == quien and x.listo_para_tirar(): break
	ok(x.tiro == quien, "Alex toma al que el jugador no eligió")
	p._mira_a = otro
	y.a.shot_fired.emit(1, y.a.weapon())
	for i in 60 * 3:
		await get_tree().physics_frame
		if not quien.vivo: break
	ok(not quien.vivo and otro.vivo, "el jugador erró y Alex baja al suyo")
	await _fr(14)
	ok(not p.voces.habla_de(quien), "al que cae se le corta la voz")
	if otro.vivo: _bajar(otro)
	await _fr(60)
	p._busca = 0.0
	for b in p._mercs: if not b.afuera: p._afuera(b)
	# ---- lejos y con uno que lo vería: pide que lo cubran, espera, y cruza cuando el jugador mira para allá
	var c = p._mercs[0]
	p._levantar_a(c)
	c.puesto([[p._piso(Vector3(5, 0, 28.5)), Vector3(-4, 0, 28)]])
	p._poner(c, p._piso(Vector3(5, 0, 28.5)))
	y.a.global_position = p._piso(Vector3(-6, 0, 27))
	x.a.global_position = p._piso(Vector3(-14.5, 0, 27))
	x.ancla = Vector3.INF
	await _fr(20)
	p.voces._cuando.erase("alex.cubrime")
	p.voces.calla()
	x._pedir_cruce()
	ok(not x.cruce.is_empty() and p.voces.hace("alex.cubrime") < 1.0, "pide que lo cubran")
	var donde: Vector3 = x.pos()
	y.a.inp.move = Vector2.ZERO
	y.a.inp.aim = Vector2(-1, 0)
	y.a.aim_dir = Vector2(-1, 0)
	for i in 60 * 2:
		y.a.aim_dir = Vector2(-1, 0)
		await get_tree().physics_frame
	ok(x.pos().distance_to(donde) < 1.0, "sin que lo cubran, espera tapado")
	for i in 60 * 9:
		_apuntar(c)
		await get_tree().physics_frame
		if x.pos().distance_to(y.pos()) < 4.5: break
	ok(x.pos().distance_to(y.pos()) < 4.5, "lo cubren y cruza (quedó a %.1f m)" % x.pos().distance_to(y.pos()))
	ok(p.voces.hace("oliver.te_cubro") < 9.0, "Oliver le contesta que lo cubre")
	p._afuera(c)
	# ---- una puerta con dos hablando detrás
	var pu = null
	for s in p.torre._pisos[p.torre.piso_en(y.pos())]:
		for v in s.vivas:
			if v.abierta or v.rota or v.has("llave") or p.torre.nodo_puerta(v) == null: continue
			var e := 2 if str(v.ori) == "h" else 0
			var de: Vector3 = v.p
			de[e] += 3.0
			var al: Vector3 = v.p
			al[e] -= 2.6
			if pu == null and p.nav.pisable(de) and p.nav.pisable(al) and p.torre.linea(de + Vector3(0, 1.3, 0), v.p + Vector3(0, 1.3, 0) + (de - v.p) * 0.2): pu = [v, de, al]
	p._levantar_a(c)
	c.puesto([[p._piso(pu[2]), Vector3.INF]])
	p._poner(c, p._piso(pu[2]))
	x.vistos.clear()
	x.puerta = null
	y.a.global_position = p._piso(pu[1])
	x.a.global_position = p._piso(p.nav.al_lado(pu[1], 1.4))
	x.ancla = Vector3.INF
	var dd: Vector3 = pu[0].p - pu[1]
	for i in 60 * 9:
		y.a.inp.aim = Vector2(dd.x, -dd.z).normalized()
		y.a.aim_dir = y.a.inp.aim
		c.sos = 0.0
		await get_tree().physics_frame
		if not p._duda_p.is_empty(): break
	ok(not p._duda_p.is_empty() and p.voces.hace("alex.hay_alguien") < 2.0, "avisa que hay alguien detrás y pregunta (%s)" % pu[0].p)
	await _fr(60 * 3)
	y.a.global_position = p._piso(pu[1] - dd.normalized() * 2.4)
	await _fr(60 * 4)
	ok(p.voces.hace("oliver.lo_dejamos") < 5.0, "el jugador se aleja: lo dejan")
	# ---- la escena de las cocheras: el brasileño y el argentino, junto al archivo
	for b in p._mercs: if not b.afuera: p._afuera(b)
	y.a.global_position = p._piso(Vector3(24.2, 7.2, 34.0))
	x.a.global_position = p._piso(Vector3(25.2, 7.2, 34.0))
	p._duda_p = {}
	p._faltan.clear()
	p._tramo = 2
	for f in load("res://systems/campania/capitulo1.gd").GENTE[2]:
		if f.id == "archivo_p": p._faltan.append({"g": f, "t": 2})
	for i in 60 * 12:
		await get_tree().physics_frame
		if p._faltan.is_empty(): break
	var dos := _grupo("archivo_p")
	ok(dos.size() == 2 and dos.map(func(b): return b.letra).has("r") and dos.map(func(b): return b.letra).has("c"), "junto al archivo están el brasileño y el argentino")
	y.a.global_position = p._piso(Vector3(-20, 7.2, 30.0))
	x.a.global_position = p._piso(Vector3(-21, 7.2, 31.0))
	x.ancla = Vector3.INF
	var lei := 0
	for i in 60 * 45:
		await get_tree().physics_frame
		p._faltan.clear()
		for b in p._mercs: if not b.afuera and not b in dos: p._afuera(b)
		if p._oidas.has("escena") and not p._charla.is_empty(): lei = maxi(lei, int(p._charla.i))
		if lei >= 7 and p._charla.is_empty(): break
	ok(lei >= 7, "la escena se oye entera (%d de 8)" % lei)
