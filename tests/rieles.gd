extends Node
## RIELES (números): en las 71 armas, todo lo que se ofrece en cada riel se puede poner, queda donde se dijo, cumple las reglas del dueño (29/12/2026) y viaja y vuelve igual.
const PZ := preload("res://systems/actor/piezas.gd")
const RI := preload("res://systems/actor/rieles.gd")
var mal := 0
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1

## Lo que nunca puede pasar, con lo que sea que se haya puesto.
func _reglas(a: String, pz: Dictionary) -> String:
	for s in ["mira", "mira2"]:
		if RI.donde(a, pz, s) in ["izq", "der", "aba"]: return "una mira al costado o abajo"
	if pz.get("lado", "") == "linterna" and not RI.donde(a, pz, "lado") in ["izq", "der", "aba"]: return "la linterna arriba"
	if pz.has("lado") and pz.has("laser") and not PZ.es_pistola(a) and RI.donde(a, pz, "lado") == RI.donde(a, pz, "laser"): return "láser y linterna en el mismo riel"
	var r := PZ.armar(a, pz, true)
	var o := ""
	var w := Firearm.create(a)
	for q in ["luz", "laser"]:
		var p = r.get(q)
		if p == null: continue
		var s: String = "lado" if q == "luz" else "laser"
		if not RI.puesto(pz).has(s): continue
		if p.z > w.support.z - 0.045 and not pz.has("abajo") and not pz.has("kit") and RI.donde(a, pz, s) != "enc": o = "%s detrás de la mano (%.3f, mano %.3f)" % [q, p.z, w.support.z]
		if RI.donde(a, pz, s) == "der" and p.x < 0.01 or RI.donde(a, pz, s) == "izq" and p.x > -0.01: o = q + " del lado equivocado"
		if RI.donde(a, pz, s) == "aba" and p.y > w.muzzle.y - 0.01: o = q + " abajo pero arriba del caño"
	if pz.has("mira") and pz.has("mira2") and r.mira2 != null and (r.mira2 as Vector3).distance_to(r.mira) < 0.02: o = "las dos miras en el mismo lugar"
	w.free()
	r.n.free()
	return o

func _ready() -> void:
	seed(5)
	preload("res://tests/alijo.gd").perfil()
	var armas: Array = Firearm.all_stats().keys()
	var largas := armas.filter(func(a): return RI.tiene(a))
	ok(largas.size() == 54 and armas.all(func(a): return RI.tiene(a) != (PZ.es_pistola(a) or a.begins_with("revolver"))), "%d armas largas con rieles; pistolas y revólveres, sin" % largas.size())
	var rotas := []
	var n := 0
	var sin_uso := []
	for a in largas:
		for r in RI.rieles(a):
			var puestas := 0
			for i in RI.catalogo(a, r):
				for base in [{}, {"mira": "mira_holo"}, {"mira": "mira_prisma" if PZ.admite(a, "mira_prisma") else "mira_hierro", "lado": "linterna"}, {"abajo": "grip_v", "laser": "laser_v"}]:
					var pz0: Dictionary = PZ.limpias(a, base)
					var q: Dictionary = RI.poner(a, pz0, i, r)
					n += 1
					var s := str(PZ.ficha(i).s)
					if q.no != "":
						if q.pz != pz0: rotas.append([a, r, i, "dijo que no y cambió algo"])
						continue
					puestas += 1
					if q.pz.get(s, "") != i or RI.donde(a, q.pz, s) != r: rotas.append([a, r, i, "no quedó ahí", q.pz])
					if PZ.limpias(a, q.pz) != q.pz: rotas.append([a, r, i, "no es estable", q.pz, PZ.limpias(a, q.pz)])
					if PZ.de_id(PZ.id_arma(a, q.pz)) != q.pz: rotas.append([a, r, i, "no vuelve igual del objeto"])
					var t := _reglas(a, q.pz)
					if t != "": rotas.append([a, r, i, t, q.pz])
			if puestas == 0: sin_uso.append([a, r])
	ok(rotas.is_empty(), "%d pruebas de poner en un riel: %d mal %s" % [n, rotas.size(), rotas.slice(0, 8)])
	ok(sin_uso.is_empty(), "todo riel que se ofrece sirve para algo %s" % [sin_uso])
	# correr para adelante y para atrás hasta los topes
	var topes := []
	var pasos := 0
	for a in largas:
		for c in [["mira_holo", "arr"], ["linterna", "der"], ["linterna", "aba"], [PZ.LASER.get(str(Firearm.all_stats()[a]["class"]), "laser_v"), "izq"], ["mira_resp", "dd"]]:
			if not c[0] in RI.catalogo(a, c[1]): continue
			var b: Dictionary = RI.poner(a, PZ.limpias(a, {"mira": "mira_holo"}), c[0], c[1])
			if b.no != "": continue
			var s := str(PZ.ficha(c[0]).s)
			for dir in [-1, 1]:
				var pz: Dictionary = b.pz
				for k in 80:
					var m: Dictionary = RI.mover(a, pz, s, dir)
					if m.no != "":
						if k == 0 and dir == -1 and s == "mira": pass
						break
					pasos += 1
					var t := _reglas(a, m.pz)
					if m.pz == pz or RI.donde(a, m.pz, s) != c[1] or t != "" or k > 75: topes.append([a, c, dir, k, t, m.pz])
					pz = m.pz
				if RI.mover(a, pz, s, dir).no == "": topes.append([a, c, dir, "sin tope"])
	ok(topes.is_empty() and pasos > 1000, "%d pasos de un centímetro, con su tope y su porqué %s" % [pasos, topes.slice(0, 6)])
	# las reglas del dueño, una por una
	var m4 := "m4a1"
	ok(RI.porque(m4, {}, "mira_holo", "aba") != "" and RI.porque(m4, {}, "mira_holo", "der") != "" and RI.porque(m4, {}, "linterna", "arr") != "", "ninguna mira abajo ni al costado; ninguna linterna arriba: «%s»" % RI.porque(m4, {}, "linterna", "arr"))
	var q: Dictionary = RI.poner(m4, PZ.limpias(m4, {"laser": "laser_v"}), "linterna", "izq")
	ok(RI.donde(m4, q.pz, "lado") == "izq" and RI.donde(m4, q.pz, "laser") == "der" and q.aviso != "", "linterna donde estaba el láser: el láser pasa al otro costado («%s»)" % q.aviso)
	q = RI.poner(m4, q.pz, "linterna", "aba")
	ok(q.no == "" and RI.donde(m4, q.pz, "lado") == "aba" and RI.donde(m4, q.pz, "laser") == "der", "linterna abajo y láser al costado")
	ok(RI.porque(m4, {}, "mira_resp", "dd") != "" and RI.poner(m4, {"mira": "mira_holo"}, "mira_resp", "dd").no == "" and RI.porque(m4, {"mira": "mira_holo"}, "mira_resp", "enc") != "", "la segunda pide una primera; sobre una holográfica no, a 45° sí")
	q = RI.poner(m4, {"mira": "mira_lpvo"}, "laser_s", "enc")
	ok(q.no == "" and RI.donde(m4, q.pz, "laser") == "enc" and RI.poner(m4, q.pz, "mira_resp", "di").no == "", "sobre una larga: láser chico; y además la chica a 45°")
	var sn := largas.filter(func(a): return PZ.admite(a, "mira_larga"))
	ok(sn.all(func(a): return RI.poner(a, {"mira": "mira_larga"}, "laser_s", "enc").no == "" and RI.poner(a, {"mira": "mira_larga"}, "mira_resp", "enc").no == ""), "en los %d de precisión, la larga lleva encima láser chico o mira chica" % sn.size())
	var con_dd := largas.filter(func(a): return RI.poner(a, {"mira": "mira_holo"}, "mira_resp", "dd").no == "")
	var con_dd2 := largas.filter(func(a): return RI.poner(a, {"mira": "mira_prisma"}, "mira_resp", "dd").no == "")
	print("     placa a 45° con holográfica: %d de %d · con prismática: %d · faltan %s" % [con_dd.size(), largas.size(), con_dd2.size(), largas.filter(func(a): return not a in con_dd)])
	var ab := largas.filter(func(a): return PZ.admite(a, "linterna") and RI.poner(a, {}, "linterna", "aba").no == "")
	var ab2 := largas.filter(func(a): return PZ.admite(a, "linterna") and PZ.admite(a, "grip_v") and RI.poner(a, {"abajo": "grip_v"}, "linterna", "aba").no == "")
	print("     linterna abajo: %d armas; con empuñadura además: %d · no entra en %s" % [ab.size(), ab2.size(), largas.filter(func(a): return PZ.admite(a, "linterna") and not a in ab)])
	# con cuál se apunta
	var w := Firearm.create(m4)
	add_child(w)
	PZ.poner(w, RI.poner(m4, {"mira": "mira_prisma"}, "mira_resp", "dd").pz)
	ok(PZ.canto(w) == 1.0 and PZ.con_segunda(PZ.mira_de(w), PZ.elige(w, 6.0, -1, 1.0)) and not PZ.con_segunda(PZ.mira_de(w), PZ.elige(w, 40.0, -1, 1.0)), "con aumento y la chica a 45°: de cerca elige sola la chica")
	ok(not PZ.con_segunda(PZ.mira_de(w), PZ.elige(w, 6.0, 1, -1.0)) and PZ.con_segunda(PZ.mira_de(w), PZ.elige(w, 40.0, 1, 1.0)), "la de la derecha no se usa desde el hombro izquierdo; con el botón, a cualquier distancia")
	ok(PZ.aumento(w, true, PZ.elige(w, 6.0, 0, 1.0)) == 4.0 and PZ.aumento(w, true, PZ.elige(w, 40.0, 1, 1.0)) < 1.5, "el aumento es el de la mira que se usa")
	PZ.poner(w, RI.poner(m4, {"mira": "mira_lpvo"}, "mira_resp", "enc").pz)
	ok(PZ.aumento(w, true, PZ.elige(w, 6.0, 0)) == 1.5 and PZ.aumento(w, true, PZ.elige(w, 60.0)) == 6.0, "la variable elegida de cerca abre a 1,5×")
	PZ.poner(w, RI.poner(m4, {"mira": "mira_holo"}, "mira_resp", "di").pz)
	ok(PZ.canto(w) == -1.0 and not PZ.con_segunda(PZ.mira_de(w), PZ.elige(w, 5.0, -1, -1.0)) and PZ.con_segunda(PZ.mira_de(w), PZ.elige(w, 5.0, 1, -1.0)), "dos puntos rojos: la segunda, sólo si se la pide")
	w.free()
	print("RIELES %d fallas" % mal)
	get_tree().quit()
