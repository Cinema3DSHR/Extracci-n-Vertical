extends Node
## EL MISMO DUELO, CON CUERPO Y CON CUENTAS: dos rivales se encuentran a la vista uno del otro y juegan con su cabeza entera (se cubren, recargan, se retiran). Una tanda con cuerpos y
## balas de verdad, otra como cuando nadie los ve. Sirve para que la pelea simulada (bot_humano._tirotea_lejos) dé lo mismo que la real: quién gana, en cuánto y cuántas veces nadie cae.
##   godot --headless --path . --fixed-fps 60 tests/duelo.tscn -- <caso 0-6> <duelos> <semilla> [cuerpo|cuentas]
const GameS := preload("res://systems/core/c90_game.gd")
const ESC := preload("res://systems/ai/escuadra.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
## nombre, arma, mano y grado de cada uno, a cuántos metros
const CASOS := [["iguales, a 9 m", "m4a1", 5, 2, "m4a1", 5, 2, 9.0], ["iguales, a 4 m", "m4a1", 5, 2, "m4a1", 5, 2, 4.0], ["iguales, a 16 m", "m4a1", 5, 2, "m4a1", 5, 2, 16.0],
	["puntería 9 contra 2", "m4a1", 9, 2, "m4a1", 2, 2, 9.0], ["fusil contra pistola", "m4a1", 5, 2, "m1911", 5, 2, 9.0], ["chaleco bueno contra nada", "m4a1", 5, 4, "m4a1", 5, 0, 9.0],
	["escopeta contra subfusil a 4 m", "shotgun_1", 5, 2, "smg_1", 5, 2, 4.0]]
const DURA := 45.0
var g
var p
var x
var y

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var c: Array = CASOS[int(a[0])]
	var n := int(a[1])
	var sem := int(a[2])
	seed(sem)
	g = GameS.new()
	g.map_estilo = "mapa"
	g.map_script = preload("res://systems/torre/mundo_map.gd")
	g.map_id = "nightfall"
	g.map_variante = "29:%d:3" % sem
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	p.sin_premio = true
	g.controller.set_physics_process(false)
	for i in 30:
		await get_tree().process_frame
	p.set_process(false)
	p.set_physics_process(false)
	var l: Array = p.gente.filter(func(b): return b != p.yo)
	for b in l:
		p._afuera(b)
	x = l[0]
	y = l[1]
	p.gente = [x, y]
	for k in 2:
		var b = l[k]
		b.esc = ESC.new(p, "solo")
		b.esc.l = [b]
		b.eq = 90 + k
		b.a.team = b.eq
		x.a.remove_collision_exception_with(y.a)
		y.a.remove_collision_exception_with(x.a)
	y.a.mej = x.a.mej                                               # la misma especialidad y las mismas habilidades: que no decida eso
	var clases: Array = Firearm.all_stats().keys()
	for k in [1, 4]:
		if not c[k] in clases:
			c = c.duplicate()
			c[k] = clases.filter(func(i): return str(Firearm.all_stats()[i].get("class", "")) == str(c[k]).get_slice("_", 0))[0]
	for modo in ([a[3]] if a.size() > 3 else ["cuerpo", "cuentas"]):
		seed(sem)
		p._rng.seed = sem
		var gana := [0, 0]
		var tt := []
		var nadie := 0
		var no := 0                                                # ni se vieron: no cuenta
		for i in n:
			_armado(x, c[1], c[2], c[3])
			_armado(y, c[4], c[5], c[6])
			var s := _sitio(c[7])
			if s.is_empty():
				continue
			if randf() < 0.5:
				s.reverse()
			var t: float = await _duelo(s, modo == "cuerpo")
			if x.vivo and y.vivo and x.perdido_t > 90.0 and y.perdido_t > 90.0:
				no += 1
			elif x.vivo and y.vivo:
				nadie += 1
			else:
				tt.append(t)
				gana[0] += int(x.vivo)
				gana[1] += int(y.vivo)
		tt.sort()
		print("DUELO %-32s %-8s gana el primero %3d %% de los que terminan · nadie cae %3d %% · la mitad termina antes de %.1f s (de 100, 80 antes de %.1f)" % [c[0], modo, roundi(100.0 * gana[0] / maxi(gana[0] + gana[1], 1)), roundi(100.0 * nadie / maxi(n - no, 1)),
			tt[tt.size() / 2] if tt.size() > 0 else 0.0, tt[int(tt.size() * 0.8)] if tt.size() > 0 else 0.0])
	get_tree().quit()

## Dos lugares a `d` metros, a la vista uno del otro, en los sectores que están armados y sin el jugador en el medio.
func _sitio(d: float) -> Array:
	var o: Vector3 = p.yo.pos()
	for i in 400:
		var u: Vector3 = p.nav.azar_cerca(o, 16.0)
		var v: Vector3 = p.nav.azar_cerca(u, d * 1.15)
		if absf(u.distance_to(v) - d) > 1.2 or absf(u.y - v.y) > 0.4 or not p.torre.listo_en(u) or not p.torre.listo_en(v):
			continue
		if Geometry3D.get_closest_point_to_segment(o, u, v).distance_to(o) < 2.0 or not p.torre.linea(u + Vector3(0, 1.3, 0), v + Vector3(0, 1.3, 0)):
			continue
		return [u, v]
	return []

func _armado(b, arma: String, mano: int, grado: int) -> void:
	b.grado = grado
	b.perso = "tactico"
	for k in b.q:
		b.q[k] = p.RIV.PERSO.tactico[k]
	b.destreza(mano)
	p.EQ.vestir(b, 0.5, p._rng)
	b.arma = arma
	b.piezas = {}
	b.bala = "std"
	b.gran = 0
	b.humo = 0
	b.aturd = 0
	b.meds = 0
	b.a.give_weapon("primary", arma)
	b.a.equip_now("primary")
	b.a.armor.clear()
	var q: Dictionary = b.get_meta("equipo")
	for k in [q.helmet, q.vest] + q.extra:
		if k != null and PROTE.frena(k):
			b.a.armor[str(Gear.def(str(k.id)).kind)] = k

func _duelo(s: Array, cuerpo: bool) -> float:
	for k in 2:
		var b = [x, y][k]
		b.a.revivir(s[k])
		b.a.protegido = 0.0
		p._poner(b, s[k])
		b.a.process_mode = Node.PROCESS_MODE_INHERIT if cuerpo else Node.PROCESS_MODE_DISABLED
		b.activo = cuerpo
		b.a.visible = cuerpo
		b.a.max_health = 100.0
		b.a.health = 100.0
		b.a.weapon().mag = b.a.weapon().mag_cap()
		b.a.weapon().reserve = 180
		b.meta = 999999
		var o: Vector3 = s[1 - k] - s[k]
		b.a.aim_dir = Vector2(o.x, -o.z).normalized()
		b.a._yaw = atan2(b.a.aim_dir.x, -b.a.aim_dir.y)
		b.plan = {"t": "acecho", "pos": s[k], "hasta": p.transcurrido + 60.0, "mira": s[1 - k]}
	var t := 0.0
	if cuerpo:
		for i in 3:
			await get_tree().physics_frame
	else:
		for b in [x, y]:
			p.director.simula(b)
	while t < DURA and x.vivo and y.vivo:
		var dt := 1.0 / 60.0 if cuerpo else 1.0 / 30.0
		t += dt
		p.transcurrido += dt
		if cuerpo:
			await get_tree().physics_frame
			for b in ([x, y] if Engine.get_physics_frames() % 2 else [y, x]):
				if b.vivo:
					b.tick(dt)
		else:
			p.director.simular(dt)
		if x.vivo and y.vivo and not x.ve and not y.ve and minf(x.perdido_t, y.perdido_t) > 9.0 and t > 12.0:      # se separaron
			break
	if OS.has_environment("VER"):
		print("   %s %.1f s · vida %d/%d · balas %d/%d · lo vio hace %.1f/%.1f · %s/%s · a %.1f m · %s" % ["cuerpo" if cuerpo else "cuentas", t, x.a.health, y.a.health, x.a.weapon().mag, y.a.weapon().mag, x.perdido_t, y.perdido_t, x.plan.get("t", "-"), y.plan.get("t", "-"), x.pos().distance_to(y.pos()), str(p.cuenta)])
		p.cuenta = {}
	p.botin.sueltos.clear()
	return t
