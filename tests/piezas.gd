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
	ok(PZ.ids().all(func(i): return EQUIPO.icono("pz_" + i) != null and int(PZ.ficha(i).get("precio", 0)) > 0 and Inventory.defs().has("pz_" + i)), "%d piezas con ícono, precio y objeto" % PZ.ids().size())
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
				PZ.poner(w, {l: i})
				if PZ.de(w) != {l: i} or w.mag > w.mag_cap():
					rotas.append([a, i])
				if range(1).all(func(_q): return base.keys().all(func(k): return base[k] == w.stats.get(k)) and w.stats.size() <= base.size() + 1):
					iguales.append(i)
				var r := PZ.armar(a, {l: i}, false)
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
	var con := PZ.ids().filter(func(i): return i.begins_with("mira_") and str(PZ.ficha(i).ret) != "")
	for i in con: ret[str(PZ.ficha(i).ret)] = i
	ok(PZ.ids().filter(func(i): return i.begins_with("mira_") and float(PZ.ficha(i).z1) > 2.0).all(func(i): return PZ.ficha(i).has("lente") or bool(PZ.ficha(i).get("grande", false))), "todas las de aumento muestran el zoom en la lente")
	ok(con.size() - ret.size() <= 1, "%d miras con retículo, %d retículos distintos" % [con.size(), ret.size()])
	# el láser de fábrica: en todas las armas, con su aparato, y el rayo nace en su vidrio (adelante de la mano y nunca en la boca del caño)
	var mal_l := []
	for x in armas:
		var w := Firearm.create(x)
		PZ.con_laser(w)
		var p = w.get_meta("laser", null)
		var hay: bool = w.has_meta("n_piezas") and not (w.get_meta("n_piezas") as Node).find_children("*", "MeshInstance3D", true, false).is_empty()
		if p == null or not hay or (p as Vector3).distance_to(w.muzzle) < 0.012 or p.z < w.muzzle.z - 0.03:
			mal_l.append([x, p, hay])
		PZ.poner(w, {"mira": "mira_holo"} if PZ.admite(x, "mira_holo") else {})
		if not w.has_meta("laser"):
			mal_l.append([x, "se perdió al cambiar la mira"])
		w.free()
	ok(mal_l.is_empty(), "%d armas con su láser %s" % [armas.size(), mal_l.slice(0, 4)])
	# una pieza que ya no entra en su arma vuelve al alijo
	Profile.selected["pz:ak47"] = {"mira": "mira_larga", "boca": "silenciador"}
	Profile.supplies["w_m4a1+mira_larga"] = 1
	var antes := int(Profile.supplies.get("pz_mira_larga", 0))
	preload("res://systems/inventory/rejilla.gd").al_dia()
	ok(TIENDA.piezas("ak47") == {"boca": "silenciador"} and not Profile.supplies.has("w_m4a1+mira_larga") and int(Profile.supplies.get("w_m4a1", 0)) >= 1 and int(Profile.supplies.get("pz_mira_larga", 0)) == antes + 2, "la larga que estaba en un fusil vuelve suelta al alijo")
	print("PIEZAS %d fallas" % mal)
	get_tree().quit()
