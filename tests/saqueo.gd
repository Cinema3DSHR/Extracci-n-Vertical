extends Node
## LO QUE SE LE SACA A UN CAÍDO, LAS HERIDAS DEL CUELLO Y LA CLASE NEGRA (dueño 27/12/2026): lo agarrado deja de verse, los cargadores son los de cada arma,
## el cuello sólo lo cierra el kit quirúrgico y nada NEGRO se compra.   godot --headless --path . --fixed-fps 60 tests/saqueo.tscn      Termina con «SAQUEO n fallas».
const GameS := preload("res://systems/core/c90_game.gd")
const EQ := preload("res://systems/ai/equipado.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const CURAR := preload("res://systems/actor/curar.gd")
const FICHA := preload("res://systems/ui/ficha_objeto.gd")
var mal := 0
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1

func _ready() -> void:
	seed(11)
	preload("res://tests/alijo.gd").perfil()
	# la clase NEGRA existe, y no está en ningún mostrador
	var negras: Array = Gear.data().keys().filter(func(i): return not str(i).begins_with("_") and int(Gear.def(str(i)).get("lvl", 0)) == 6)
	ok(negras.size() >= 4, "piezas negras: %s" % [negras])
	ok(negras.all(func(i): return not i in EQUIPO.en_venta(str(Gear.def(i).kind))), "ninguna se vende")
	# cada cargador va sólo en lo suyo
	var fal: String = CARG.id_de("ak47", "std")
	ok(CARG.va_con(fal, "ak47") and not CARG.va_con(fal, "m4a1") and "AK-47" in CARG.armas_de(fal), "el cargador del AK va en: %s" % ", ".join(CARG.armas_de(fal)))
	ok("AK-47" in str(FICHA.datos({"t": "supply", "id": fal, "n": 30})), "y su ficha lo dice")
	var g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "8:4"
	g.modo = "incursion"
	g.modo_n = 1
	add_child(g)
	var m = g.partida
	g.controller.set_physics_process(false)
	for q in m.gente:
		q.a.max_health = 1e6
		q.a.health = 1e6
	for i in 20: await get_tree().physics_frame
	# rivales vestidos: con lo nuevo, y algo negro muy de vez en cuando
	var vis := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var b = m.gente.filter(func(q): return q != m.yo and q.vivo)[0]      # algunos entran más tarde
	var de: int = b.grado
	var con_negro := 0
	for i in 1500:
		b.grado = i % 5
		EQ.vestir(b, 0.8, rng)
		var e: Dictionary = b.get_meta("equipo")
		var hay := false
		for p in [e.pack, e.belt, e.helmet, e.vest] + e.extra:
			if p != null:
				vis[str(p.id)] = true
				hay = hay or int(Gear.def(str(p.id)).lvl) == 6
		con_negro += int(hay)
	ok(["helmet_5", "helmet_6", "helmet_7", "cuello_2", "pack_5", "pack_6", "pack_7", "ojos_2", "oidos_2"].all(func(i): return vis.has(i)), "los rivales usan lo nuevo (%d piezas distintas)" % vis.size())
	ok(con_negro > 0 and con_negro < 60, "algo NEGRO en %d de 1500" % con_negro)
	# un caído con todo puesto
	b.grado = 4
	EQ.vestir(b, 0.8, rng)
	b.set_meta("equipo", {"pack": Gear.piece("pack_7"), "belt": Gear.piece("belt_3"), "helmet": Gear.piece("helmet_6"), "vest": Gear.piece("vest_3"), "extra": [Gear.piece("cuello_2")]})
	b.grado = de
	EQUIPO.vestir(b.a, EQUIPO.de_piezas([Gear.piece("helmet_6"), Gear.piece("vest_3"), Gear.piece("pack_7"), Gear.piece("cuello_2")]), "")
	ok("ca_mandibula" in b.a.get_meta("mallas", []), "se le ve el casco puesto")
	b.arma = "ak47"
	b.piezas = {}
	b.a.max_health = 100.0
	b.a.health = 2.0
	for i in 60:                                                 # el chaleco aguanta alguno
		if b.vivo:
			b.a.take_damage({"zone": "leg", "bone": "mixamorig_LeftLeg", "point": b.a.global_position + Vector3.UP * 1.2, "dir": Vector3.FORWARD, "damage": 900.0, "type": "bullet", "shooter": m.yo.a})
	for i in 90: await get_tree().physics_frame
	var c = null
	for q in m.botin.sueltos:
		if q.t == "cuerpo" and q.get("de") != null and q.de.get_ref() == b:
			c = q
	ok(not b.vivo and c != null, "quedó un cuerpo para revisar")
	if c != null:
		print("  lleva: ", c.items.map(func(q): return str(q[0]) + "×" + str(q[1])))
		ok(c.items.any(func(q): return CARG.es(str(q[0])) and CARG.va_con(str(q[0]), "ak47")), "con cargadores de su arma")
		ok(c.items.any(func(q): return str(q[0]) == "eq_cuello_2" or str(q[0]).begins_with("eq_cuello_2@")), "y su protector de cuello")
		var yo = m.yo.a
		yo.global_position = b.pos() + Vector3(0.6, 0, 0)
		var antes: int = c.items.size()
		for k in range(c.items.size() - 1, -1, -1):
			if k < c.items.size() and str(c.items[k][0]).begins_with("eq_helmet"):
				print("  casco: ", m.tomar(c, k))
		ok(c.items.all(func(q): return not str(q[0]).begins_with("eq_helmet_6")), "el casco ya no está en la lista")
		ok(b.a.has_meta("equipo_visto") and str(b.a.get_meta("equipo_visto").piezas.get("helmet", {"id": ""}).id) != "helmet_6", "ni puesto en el cuerpo")
		ok(not "ca_mandibula" in b.a.get_meta("mallas", []), "la malla del casco se fue del cuerpo")
		var ar = b.a.get("_arma_caida")
		for k in range(c.items.size() - 1, -1, -1):
			if str(c.items[k][0]).begins_with("w_ak47"):
				print("  arma: ", m.tomar(c, k, "cambiar"))
				break
		await get_tree().process_frame
		await get_tree().process_frame
		ok(not c.items.any(func(q): return str(q[0]).begins_with("w_ak47")), "el AK ya no está en la lista")
		ok(ar == null or not is_instance_valid(ar) or str(c.get("arma", "")) != "w_ak47", "ni tirado al lado (queda: «%s»)" % c.get("arma", ""))
		print("  quedan %d de %d cosas" % [c.items.size(), antes])
	# el cuello
	var h = m.yo.a.injuries
	h.cerrar_todo()
	h._herir(m.yo.a, {"zone": "neck", "bone": "mixamorig_Neck", "damage": 25.0, "point": m.yo.a.global_position + Vector3.UP * 1.5, "dir": Vector3.FORWARD})
	ok(h.cuello(), "un tiro en el cuello siempre sangra")
	h.cerrar_todo(false)
	ok(h.cuello(), "una venda no lo cierra")
	m.yo.a.health = 100.0
	m.yo.a.max_health = 100.0
	var v0: float = m.yo.a.health
	for i in 300: await get_tree().physics_frame
	ok(m.yo.a.health < v0 - 3.0, "y baja la vida: %.0f → %.0f en 5 s" % [v0, m.yo.a.health])
	h.cerrar_todo()
	ok(not h.cuello(), "el kit quirúrgico sí")
	print("SAQUEO %d fallas" % mal)
	get_tree().quit(mal)
