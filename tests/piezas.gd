extends Node
## PIEZAS DE ARMAS (números): cada pieza en cada arma que la admite se arma, cambia lo que dice, se saca sin dejar rastro, viaja en el objeto y se guarda al montarla.
const PZ := preload("res://systems/actor/piezas.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
var mal := 0
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1
func _ready() -> void:
	seed(2)
	preload("res://tests/alijo.gd").perfil()
	var armas: Array = Firearm.all_stats().keys()
	var sin := armas.filter(func(a): return PZ.montaje(a).is_empty())
	ok(sin.is_empty(), "%d armas con sus medidas%s" % [armas.size(), "" if sin.is_empty() else ": faltan " + str(sin)])
	var mal: Array = PZ.ids().filter(func(i): return EQUIPO.icono("pz_" + i) == null or int(PZ.ficha(i).get("precio", 0)) <= 0 or not Inventory.defs().has("pz_" + i))
	ok(mal.is_empty(), "%d piezas con ícono, precio y objeto%s" % [PZ.ids().size(), "" if mal.is_empty() else ": faltan " + str(mal)])
	var solas := PZ.ids().filter(func(i): return not armas.any(func(a): return PZ.admite(a, i)))
	ok(solas.is_empty(), "todas entran en alguna arma %s" % [solas])
	var n := 0
	var rotas := []
	var iguales := []
	for a in armas:
		var w := Firearm.create(a)
		add_child(w)
		var base: Dictionary = w.stats.duplicate()
		for l in PZ.lugares(a):
			for i in PZ.para(a, l):
				n += 1
				var solo := {l: i}
				if l == "mira2":                                  # va siempre con una mira: arriba de una con aumento, o detrás de un punto rojo
					solo["mira"] = "mira_prisma" if str(PZ.ficha(i).va) == "lente" else "mira_holo"
				PZ.poner(w, solo)
				if PZ.de(w) != solo or w.mag > w.mag_cap():
					rotas.append([a, i])
				if range(1).all(func(_q): return base.keys().all(func(k): return base[k] == w.stats.get(k)) and w.stats.size() <= base.size() + 1):
					iguales.append(i)
				var r := PZ.armar(a, solo, false)
				if r.n.find_children("*", "MeshInstance3D", true, false).is_empty() and l != "carg":
					rotas.append([a, i, "sin dibujo"])
				r.n.free()
		PZ.poner(w, {})
		if w.stats.damage != base.damage or w.mag_cap() != int(base.mag) or not PZ.de(w).is_empty():
			rotas.append([a, "no volvió a la de fábrica"])
		w.free()
	ok(rotas.is_empty(), "%d combinaciones armadas y sacadas %s" % [n, rotas.slice(0, 6)])
	ok(iguales.is_empty(), "todas cambian algo del arma %s" % [iguales.slice(0, 6)])
	var id := PZ.id_arma("ak47", {"mira": "mira_holo", "boca": "silenciador"})
	ok(PZ.de_id(id) == {"mira": "mira_holo", "boca": "silenciador"} and Inventory.defs().has(id) and int(Inventory.def(id).value) > int(Inventory.def("w_ak47").value), "viaja en el objeto: " + id)
	var tam := 0
	for _k in 200:
		tam += PZ.al_azar("m4a1", 0.0).size()
	var tam2 := 0
	for _k in 200:
		tam2 += PZ.al_azar("m4a1", 1.0).size()
	ok(tam < tam2 * 0.4 and tam > 0, "las encontradas traen más piezas cuanto más difícil (%.1f → %.1f por arma)" % [tam / 200.0, tam2 / 200.0])
	# las miras (25/12/2026): pantalla completa sólo en los de precisión; las otras con aumento, por la lente y sin repetir retículo
	var prec := armas.filter(func(x): return str(Firearm.all_stats()[x].get("class", "")) in ["sniper", "dmr"])
	ok(armas.all(func(x): return PZ.admite(x, "mira_larga") == (x in prec)), "la larga (pantalla completa) entra sólo en los %d de precisión" % prec.size())
	ok(prec.all(func(x): return ["mira_holo", "mira_corta", "mira_punto", "mira_doble"].all(func(i): return PZ.admite(x, i))), "los de precisión también admiten holográfica, puntos rojos y doble")
	var ret := {}
	var con := PZ.ids().filter(func(i): return str(PZ.ficha(i).s) == "mira" and str(PZ.ficha(i).ret) != "")
	for i in con: ret[str(PZ.ficha(i).ret)] = i
	ok(PZ.ids().filter(func(i): return str(PZ.ficha(i).s) == "mira" and float(PZ.ficha(i).z1) > 2.0).all(func(i): return PZ.ficha(i).has("lente") or bool(PZ.ficha(i).get("grande", false))), "todas las de aumento muestran el zoom en la lente")
	ok(con.size() - ret.size() <= 1, "%d miras con retículo, %d retículos distintos" % [con.size(), ret.size()])
	# el láser: uno por tipo de arma, nunca en los de precisión ni en los revólveres; con su aparato, y el rayo nace en su vidrio (nunca en la boca del caño)
	var mal_l := []
	var cuantas := 0
	for x in armas:
		var cl := str(Firearm.all_stats()[x].get("class", ""))
		var op := PZ.para(x, "laser")
		var toca: Array = [] if cl in ["sniper", "dmr"] or x.begins_with("revolver") else [PZ.LASER.get(cl)]
		if op != toca:
			mal_l.append([x, cl, op])
		var w := Firearm.create(x)
		add_child(w)
		PZ.poner(w, {})
		if w.has_meta("laser") or w.stats.has("pz_laser"):
			mal_l.append([x, "trae láser sin haberlo puesto"])
		for i in op:
			cuantas += 1
			for otras in [{}, {"mira": "mira_holo"}, {"lado": "linterna_p" if cl == "pistol" else "linterna"}]:
				var pz := PZ.limpias(x, {"laser": i}.merged(otras))
				PZ.poner(w, pz)
				var p = w.get_meta("laser", null)
				if p == null or not pz.has("laser") or (p as Vector3).distance_to(w.muzzle) < 0.012 or p.z < w.muzzle.z - 0.03 or not w.stats.has("pz_laser"):
					mal_l.append([x, p, pz])
		w.free()
	ok(mal_l.is_empty(), "%d armas admiten láser, cada una el suyo %s" % [cuantas, mal_l.slice(0, 4)])
	ok(PZ.limpias("mp7", {"lado": "laser_v"}) == {"laser": "laser_s"} and PZ.limpias("ak47", {"lado": "laser_v"}) == {"laser": "laser_v"} and PZ.limpias("sniper_1", {"lado": "laser_v"}).is_empty(), "los láser de antes pasan a su lugar nuevo")
	var sel0: Dictionary = Profile.selected.duplicate(true)
	var alijo: int = Profile._stash_have("pz_laser_v")
	Profile.selected["pz:sniper_1"] = {"lado": "laser_v", "boca": "silenciador"}
	var tq: Dictionary = preload("res://systems/inventory/tienda.gd").piezas("sniper_1")
	ok(tq == {"boca": "silenciador"} and Profile._stash_have("pz_laser_v") == alijo + 1, "el que estaba en un fusil de precisión vuelve al alijo")
	Profile._stash_take("pz_laser_v", 1)
	Profile.selected = sel0
	await _rayo()
	Profile.selected = sel0.duplicate(true)
	# una pieza que ya no entra en su arma vuelve al alijo
	Profile.selected["pz:ak47"] = {"mira": "mira_larga", "boca": "silenciador"}
	Profile.supplies["w_m4a1+mira_larga"] = 1
	var antes := int(Profile.supplies.get("pz_mira_larga", 0))
	preload("res://systems/inventory/rejilla.gd").al_dia()
	ok(TIENDA.sin_carg(TIENDA.piezas("ak47")) == {"boca": "silenciador"} and not Profile.supplies.has("w_m4a1+mira_larga") and int(Profile.supplies.get("w_m4a1", 0)) >= 1 and int(Profile.supplies.get("pz_mira_larga", 0)) == antes + 2, "la larga que estaba en un fusil vuelve suelta al alijo")
	print("PIEZAS %d fallas" % self.mal)
	get_tree().quit()

## El color del rayo lo elige el jugador, arma por arma: tocando el botón del banco cambia el rayo que sale en la partida.
func _rayo() -> void:
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	for i in 30: await get_tree().physics_frame
	g.controller.set_physics_process(false)
	Settings.laser = true
	var p = g.player
	var r := {}
	for x in ["m4a1", "mp7", "pistol_1", "shotgun_1"]:
		var cl := str(Firearm.all_stats()[x]["class"])
		if not Profile.owned.has(x): Profile.owned.append(x)
		Profile.selected["pz:" + x] = {"laser": PZ.LASER[cl]}
		Profile.selected.erase("rayo:" + x)
		var ran := "secondary" if cl == "pistol" else "primary"
		p.give_weapon(ran, x)
		p.equip_now(ran)
		PZ.poner(p.weapon(), Profile.selected["pz:" + x])
		var c := []
		for q in ["", "rojo", "verde", "rojo"]:
			if q != "":
				var b = load("res://systems/ui/banco_armas.gd").new()
				b.arma = x
				b.lugar = "laser"
				add_child(b)
				b.refrescar()
				var bt := b.find_child("rayo_" + q, true, false) as Button
				if bt != null: bt.pressed.emit()
				b.queue_free()
			for i in 6:
				p._update_laser(p.weapon(), true)
				await get_tree().physics_frame
			var k: Color = (p.laser.material_override as StandardMaterial3D).albedo_color
			c.append("verde" if k.g > k.r else "rojo")
		r[x] = c
	ok(r.values().all(func(c): return c.slice(1) == ["rojo", "verde", "rojo"]) and r.m4a1[0] == "verde" and r.mp7[0] == "rojo", "el rayo sale del color elegido en el banco: %s" % r)
	g.queue_free()
	for i in 4: await get_tree().process_frame
