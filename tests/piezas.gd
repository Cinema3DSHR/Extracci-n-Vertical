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
	print("PIEZAS %d fallas" % mal)
	get_tree().quit()
