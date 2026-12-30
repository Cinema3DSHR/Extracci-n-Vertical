extends Node
## ENCARGOS, REFUGIO, EQUIPO PRESTADO e INFORME DE MUERTE: datos sanos, cada objeto escondido tiene dónde, lo tuyo vuelve entero después de un préstamo, y los pagos.
##   godot --headless --fixed-fps 60 --path . tests/encargos.tscn            · con carpeta: fotos de las pantallas (xvfb, 1600x720)
const E := preload("res://systems/modes/encargos.gd")
const R := preload("res://systems/modes/refugio.gd")
const PR := preload("res://systems/modes/prestado.gd")
const T := preload("res://systems/inventory/tienda.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
var mal := 0
var out := ""
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1
func _w(n: int) -> void:
	for i in n: await get_tree().process_frame
func _foto(n: String) -> void:
	if out == "":
		return
	await _w(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _nuevo() -> void:
	Profile.reset()
	Profile.stash_cap = 200
	Profile.credits = 40000
	REJ.al_dia()

func _partida(prestado := false):
	if prestado:
		PR.poner()
	var g = load("res://systems/core/c90_game.gd").new()
	g.map_script = load("res://systems/torre/mundo_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "29:%d:0" % 4321
	g.modo = "incursion"
	g.modo_n = 3
	add_child(g)
	if not g.armada:
		await g.lista
	for b in g.partida.gente:
		if b != g.partida.yo:
			b.a.process_mode = Node.PROCESS_MODE_DISABLED
	return g

## Uno que ya esté en el edificio: algunos entran más tarde.
func _rival(p):
	return p.gente.filter(func(q): return q != p.yo and q.a.global_position.y > -100.0)[0]

func _fin(g) -> void:
	g.queue_free()
	await _w(3)

var solo := ""                       ## una parte sola: datos · prestamo · jugar · muerte
func _ready() -> void:
	seed(5)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("solo:"):
			solo = a.substr(5)
		else:
			out = a
	Profile.set_process(false)
	if solo in ["", "datos"]:
		_datos()
		_refugio()
		await _pantallas()
	if solo in ["", "prestamo"]:
		await _prestamo()
	if solo in ["", "jugar"]:
		await _jugar()
	if solo in ["", "muerte"]:
		await _muerte()
	print("  tardó %d s" % (Time.get_ticks_msec() / 1000))
	print("ENCARGOS %d fallas" % mal)
	get_tree().quit(mal)

func _datos() -> void:
	_nuevo()
	var d := E.datos()
	var raro := []
	for e in d.lista:
		if E.persona(e.q).is_empty() or e.pide.is_empty():
			raro.append(e.id)
		for i in e.da.items:
			if not (Inventory.defs().has(i) or i.begins_with("eq_") and Gear.is_gear(i.substr(3))):
				raro.append(i)
		for q in e.pide:
			if q.k == "traer" and not Inventory.defs().has(q.id):
				raro.append(q.id)
	ok(raro.is_empty() and d.lista.size() >= 25, "%d encargos con todo lo que nombran %s" % [d.lista.size(), raro])
	ok(d.gente.all(func(p): return K_icono(p.ico)), "cada persona tiene su signo")
	var sin := []
	for id in Inventory.defs():
		var f: Dictionary = Inventory.defs()[id]
		if f is Dictionary and str(f.get("type", "")) in ["componente", "especial"] and int(f.value) > 0:
			var hay: bool = R.datos().any(func(c): return c.niveles.any(func(n): return n.pide.has(id))) or d.lista.any(func(e): return e.pide.any(func(q): return q.get("id", "") == id)) \
				or FileAccess.get_file_as_string("res://data/trueques.json").contains('"%s"' % id)
			if not hay:
				sin.append(id)
	print("  sólo para vender: ", sin)
	ok(sin.all(func(i): return i in ["oro_lingote", "oro_monedas", "maletin", "diamante_negro", "moneda_negra"]), "todo objeto sirve para algo, menos el dinero y los de colección")
	ok(E.activos().size() == 1 and E.seguido().id == "c1", "de entrada, sólo el CONTACTO")
	Profile.selected["encargos"] = {"hechos": ["c1", "c2", "c3"], "va": {}, "sigue": ""}
	ok(E.activos().size() == 3 and E.conocido("armero") and not E.conocido("contrabandista"), "con tres del CONTACTO, aparecen el MÉDICO y el ARMERO")
	ok("ARMERO" in E.usos("herramienta") and "TALLER" in E.usos("herramienta") and "MÉDICO" in E.usos("comida"), "la ficha dice quién lo pide: %s" % E.usos("herramienta"))
func K_icono(n: String) -> bool:
	return ResourceLoader.exists("res://systems/ui/iconos/%s.svg" % n)

func _refugio() -> void:
	_nuevo()
	ok(R.falta("taller") != "" and not R.mejorar("taller"), "sin los objetos no se mejora")
	var antes := Profile.stash_cap
	for c in R.datos():
		for n in c.niveles:
			for i in n.pide:
				Profile._stash_add(i, int(n.pide[i]))
			Profile.credits = int(n.cr)
			ok(R.mejorar(c.id) and Profile.credits == 0, "%s · %s" % [c.n, n.n])
	ok(R.nivel("taller") == 3 and Profile.stash_cap == antes + 80, "los tres completos; el alijo creció 80 casillas")
	ok(Profile.supplies.keys().all(func(i): return REJ.clase({"t": "supply", "id": i}) != "valor"), "se gastó lo que pedían y nada más")
	Profile.worn["vest"] = Gear.piece("vest_3")
	Profile.worn.vest.dur = 0.0
	Profile.worn.vest["df"] = 0.0
	Profile.worn.vest["dt"] = 90.0
	ok(absf(T.costo_reparar(Profile.worn.vest) - ceil(2600 * 0.35 * 0.4)) < 2.0, "reparar cuesta 60 %% menos (%d)" % T.costo_reparar(Profile.worn.vest))
	R.arreglar_al_volver()
	ok(Profile.worn.vest.df == 70.0 and Profile.worn.vest.dt == 90.0, "al volver, la placa rota sube al 70 % y la sana queda igual")
	var h := int(Profile.supplies.get("surgical_kit", 0))
	ok(not R.retirar().is_empty() and int(Profile.supplies.surgical_kit) == h + 1 and R.retirar().is_empty(), "la enfermería da una vez por día")
	Profile.supplies["reloj"] = 1
	ok(T.vale({"t": "supply", "id": "reloj", "n": 1}) == int(int(Inventory.def("reloj").value) * 1.15), "lo valioso se vende 15 % mejor")
	_nuevo()
	Profile.supplies["screws"] = 20
	ok(T.valioso()[0].n == 11, "«vender todo» aparta los tornillos que piden las mejoras (4 + 5)")

func _prestamo() -> void:
	_nuevo()
	Profile.owned.append("ak47")
	Profile.equipped = {"primary": "ak47", "secondary": "m1911"}
	Profile.worn["helmet"] = Gear.piece("helmet_3")
	Profile.supplies["medkit"] = 2
	Profile.ammo["762x39_std"] = 200
	REJ.llenar()
	var foto := JSON.stringify([Profile.equipped, Profile.worn, Profile.contents, Profile.ammo, Profile.supplies, Profile.gear, Profile.owned])
	PR.poner()
	var q := PR.equipo()
	ok(Profile.equipped.primary == q.arma and str(Profile.worn.helmet.id) == q.puesto[0] and REJ.CARG.cuenta(Profile.contents, q.arma).mano >= 2 and REJ._hay(Profile.contents, "bandage") == 3,
		"te presta «%s» completo: %d cargadores a mano y curación" % [q.n, REJ.CARG.cuenta(Profile.contents, q.arma).mano])
	Profile.from_dict(JSON.parse_string(JSON.stringify(Profile.to_dict())))        # se cerró el juego en el medio
	PR.sacar()
	var f2 = JSON.parse_string(JSON.stringify([Profile.equipped, Profile.worn, Profile.contents, Profile.ammo, Profile.supplies, Profile.gear, Profile.owned]))
	ok(JSON.stringify(f2) == JSON.stringify(JSON.parse_string(foto)) and not PR.activo(), "se cierra el juego en el medio y lo tuyo vuelve igual")
	foto = JSON.stringify(f2)
	for e in PR.EQUIPOS + PR.BUENOS:                              # todos, no sólo el del día: la MP5 prestada entraba sin cargadores y dejaba 150 balas en el alijo
		PR.fijo = e
		PR.poner()
		var con: int = REJ.CARG.cuenta(Profile.contents, e.arma).mano
		REJ.al_dia()                                              # lo primero que hace la partida al arrancar
		var quedan: int = REJ.CARG.cuenta(Profile.contents, e.arma).mano
		PR.sacar()
		var f3 := JSON.stringify(JSON.parse_string(JSON.stringify([Profile.equipped, Profile.worn, Profile.contents, Profile.ammo, Profile.supplies, Profile.gear, Profile.owned])))
		ok(con >= 2 and quedan == con and f3 == foto, "«%s»: entra con sus %d cargadores y lo tuyo queda igual" % [e.n, con])
	PR.fijo = PR.EQUIPOS[0]                                       # un arma que no es tuya
	for sale in [true, false]:
		var cr := Profile.credits
		var g = await _partida(true)
		var p = g.partida
		p.encargos.l.clear()
		p.yo.a.inventory.add("reloj", 2)
		p.yo.a.inventory.add("cash", 4)
		var res := []
		p.termino.connect(func(r): res.append(r))
		if sale:
			p._extraer(p.yo)
		else:
			p.yo.a.take_damage({"damage": 900.0, "type": "bullet", "zone": "torso", "bone": "mixamorig_Spine2", "dir": Vector3.BACK, "point": p.yo.a.global_position + Vector3.UP * 1.3, "shooter": _rival(p).a})
			p._fin_inc("muerto", _rival(p))
		await _w(2)
		var r: Dictionary = res[0]
		if not sale:
			print("    el que te bajó: vivo %s, vida %s, a %s" % [_rival(p).vivo, _rival(p).a.health, _rival(p).a.global_position])
		var ahora := JSON.stringify(JSON.parse_string(JSON.stringify([Profile.equipped, Profile.worn, Profile.contents, Profile.ammo, Profile.supplies, Profile.gear, Profile.owned])))
		ok(ahora == foto and not PR.activo(), "%s con lo prestado: lo tuyo, igual que antes" % ("salís" if sale else "caés"))
		ok(int(r.cobro) == (720 if sale else 0) and Profile.credits - cr >= int(r.cobro), "y %s ($ %d)" % ["te quedás con la mitad de lo juntado" if sale else "no perdés nada", int(r.cobro)])
		if not sale:
			await _w(3)
			await _foto("prestado_muerte")
		await _fin(g)

func _jugar() -> void:
	_nuevo()
	var tut := ["c1", "c2", "c3", "c4", "c5"]
	Profile.selected["encargos"] = {"hechos": tut + ["m1", "a1", "k1", "i1"], "va": {}, "sigue": "k2"}
	var g = await _partida()
	var p = g.partida
	var sinlugar := []                                          # cada objeto escondido, en su sector
	for e in E.datos().lista:
		for q in e.pide:
			if q.has("en") and q.k == "traer":
				if not p.botin.tarjetas.has(q.id):
					p.botin._esconder(q.id, func(s): return str(s.mod.id) in q.en)
				var c = p.botin.tarjetas.get(q.id)
				if c == null or not str(c.inst.mod.id) in q.en:
					sinlugar.append(q.id)
				else:
					print("    %s → %s" % [q.id, p._donde(c)])
			elif q.k == "lugar" and not p.torre.insts.any(func(s): return str(s.mod.id) in q.en or str(s.tipo) in q.en):
				sinlugar.append(str(q.en))
	ok(sinlugar.is_empty(), "todos los objetos y lugares existen %s" % [sinlugar])
	var c: Dictionary = p.botin.tarjetas.enc_disco
	p.yo.a.global_position = p.botin.frente(c) + Vector3(0, 0.1, 0)
	await _w(20)
	ok(p.encargos.faltan().size() == 1 and p.encargos.faltan()[0][3] == c, "la pantalla pide el disco y sabe en qué mueble está")
	await _foto("hud_encargo")
	c.hecho = true
	p.gente.filter(func(q): return q != p.yo)[0]._guardar_de(c)
	ok(p.encargos.faltan()[0][3] == c, "lo revisó un rival: el disco sigue ahí y marcado")
	for k in c.items.size():
		if c.items[k][0] == "enc_disco":
			p.tomar(c, k)
			break
	ok(p.yo.a.inventory.count("enc_disco") == 1, "se agarra y va a la mochila")
	ok(p.encargos.faltan().is_empty(), "al sacarlo, la marca se va")
	p.yo.a.inventory.add("enc_historia", 1)
	p.yo.a.inventory.add("cobre", 2)
	REJ.acomodar(p.yo.a)
	await _w(40)
	ok(p.encargos.faltan().is_empty(), "con el disco encima: «ahora salí»")
	var cr := Profile.credits
	var res := []
	p.termino.connect(func(r): res.append(r))
	p._extraer(p.yo)
	await _w(4)
	var r: Dictionary = res[0]
	ok(r.encargos.size() == 2 and r.encargos.all(func(q): return q.listo) and E.hecho("k2") and E.hecho("m2"), "dos cumplidos: %s" % [r.encargos.map(func(q): return q.n)])
	ok(int(r.cr) >= 5000 and Profile.credits - cr == int(r.cr) and int(Profile.supplies.get("enc_disco", 0)) == 0 and int(Profile.supplies.get("g_smoke", 0)) >= 3, "pagaron y se llevaron lo suyo (+%d)" % int(r.cr))
	ok(int(Profile.supplies.get("cobre", 0)) == 2, "el cobre queda en el alijo: el ARMERO todavía no lo pidió")
	await _foto("final_cumplidos")
	await _fin(g)

func _muerte() -> void:
	_nuevo()
	Profile.selected["encargos"] = {"hechos": ["c1"], "va": {}, "sigue": ""}
	Profile.worn["vest"] = Gear.piece("vest_2")
	var g = await _partida()
	var p = g.partida
	var a = p.yo.a
	var m = _rival(p)
	m.a.global_position = a.global_position - a.aim_world() * 14.0
	var PAD = p.director.PAD                                        # ya se conocían (padron.gd): el informe lo tiene que decir
	PAD.ficha(m.id).merge({"te": 2, "lo": 1, "x": 5200}, true)
	var fin := {}
	p.termino.connect(func(r): fin.merge(r))
	for q in [["torso", "mixamorig_Spine2", 34.0], ["torso", "mixamorig_Spine2", 34.0], ["leg", "mixamorig_LeftLeg", 30.0], ["head", "mixamorig_Head", 60.0]]:
		a.take_damage({"damage": q[2], "type": "bullet", "zone": q[0], "bone": q[1], "dir": a.aim_world(), "point": a.global_position + Vector3.UP * (1.3 if q[0] != "head" else 1.62), "shooter": m.a, "ammo_fx": {"type": "ap"}})
		p.transcurrido += 0.7
		await _w(2)
	if not a.is_dead():
		a.take_damage({"damage": 900.0, "type": "bullet", "zone": "head", "bone": "mixamorig_Head", "dir": a.aim_world(), "point": a.global_position + Vector3.UP * 1.62, "shooter": m.a, "ammo_fx": {"type": "ap"}})
	await _w(3)
	var i: Dictionary = p.informe
	print("  ", i)
	ok(i.lado == "por la espalda" and absi(int(i.d) - 14) <= 1 and i.bala == "perforante" and i.golpes.size() >= 2 and i.golpes[-1].mortal and i.consejo != "", "el informe dice de dónde, con qué y qué hacer")
	p._fin_inc("muerto", m)
	await _w(4)
	await _foto("informe")
	ok(fin.get("rival", {}).get("te", 0) == 3 and int(fin.rival.lo) == 1 and int(fin.rival.nivel) > 1 and fin.rival.n == PAD.ficha(m.id).n, "y quién fue: te bajó 3 veces, vos a él 1, nivel %d" % int(fin.get("rival", {}).get("nivel", 0)))
	await _fin(g)

func _pantallas() -> void:
	_nuevo()
	Profile.credits = 8000
	Profile.selected["encargos"] = {"hechos": ["c1", "c2", "c3", "m1"], "va": {"m2": [0], "a1": [1, 4]}, "sigue": "a1"}
	Profile.selected["refugio"] = {"taller": 1, "enfermeria": 1}
	Profile.supplies.merge({"herramienta": 2, "cobre": 4, "battery": 1, "comida": 6, "whisky": 1, "screws": 7}, true)
	load("res://systems/net/en_linea.gd").poner(Online)
	Online.jugar_local()                                          # ya eligió cómo jugar
	var m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _w(20)
	await _foto("portada")
	m.menu.torre()
	await _w(20)
	await _foto("extraccion")
	ok(m.menu.find_children("Prestado", "Button", true, false).size() == 1, "botón de equipo prestado")
	m.menu.find_children("Prestado", "Button", true, false)[0].pressed.emit()
	await _w(5)
	ok(m.menu.find_children("*", "Control", true, false).any(func(h): return h.has_signal("si")), "tocarlo muestra qué te dan")
	await _foto("prestado")
	m._abrir("encargos")
	await _w(5)
	await _foto("encargos")
	m.ui.get_children()[-1].cerrar.emit()
	await _w(5)
	ok(m.menu != null and m.menu._en == "torre", "encargos vuelve a donde estaba")
	m._abrir("refugio")
	await _w(5)
	await _foto("refugio")
	m.queue_free()
	await _w(3)
