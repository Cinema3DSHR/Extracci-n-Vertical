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
	_encimadas(largas)
	_livianas()
	_tienda()
	await _partida()
	await _pantallas()
	print("RIELES %d fallas" % mal)
	get_tree().quit()

# ------------------------------------------------------------------------------------------------ que nada se encime y que la luz salga del vidrio

var _nubes := {}                         ## modelo → [vértices, caja]
func _nube(o: Node3D) -> Array:
	var k: String = o.get_meta("modelo", "")
	var vs := PackedVector3Array()
	for mi: MeshInstance3D in ([o] if o is MeshInstance3D else []) + o.find_children("*", "MeshInstance3D", true, false):
		var x := Transform3D()
		var q: Node = mi
		while q != o:
			x = (q as Node3D).transform * x
			q = q.get_parent()
		k += str(mi.mesh.get_rid().get_id())
		if _nubes.has(k): return _nubes[k]
		for c in mi.mesh.get_surface_count():
			vs.append_array(x * (mi.mesh.surface_get_arrays(c)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	var b := AABB(vs[0], Vector3.ZERO)
	for v in vs: b = b.expand(v)
	_nubes[k] = [vs, b]
	return _nubes[k]
## Cuánto se mete una pieza adentro de la caja de la otra (m).
func _adentro(a: Node3D, b: Node3D) -> float:
	var na := _nube(a)
	var nb := _nube(b)
	var x := b.transform.affine_inverse() * a.transform
	if not (nb[1] as AABB).intersects(x * (na[1] as AABB)): return 0.0
	var peor := 0.0
	var c: AABB = nb[1]
	for v in na[0]:
		var q: Vector3 = x * v
		if c.has_point(q):
			var d := minf(minf(minf(q.x - c.position.x, c.end.x - q.x), minf(q.y - c.position.y, c.end.y - q.y)), minf(q.z - c.position.z, c.end.z - q.z))
			peor = maxf(peor, d)
	return peor
## Las piezas de riel pasaron por la retopología de todas (tools/armas): malla rehecha, versiones para lejos y la lámina compartida.
func _livianas() -> void:
	const EQ := preload("res://systems/actor/equipo.gd")
	const DET := preload("res://systems/render/detalle.gd")
	var lam := []
	for id in ["tramo", "mont45"]:
		var o: MeshInstance3D = EQ.objeto(id)
		var v: Array = DET.de("o_%s/%s" % [id, id], (load("res://assets/piezas/o_%s.glb" % id) as PackedScene).instantiate().find_children("*", "MeshInstance3D", true, false)[0].mesh)
		var t: int = (o.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
		ok(v.size() == 1 and v[0].size() >= 4 and t <= 420, "%s: %d triángulos y %d versiones" % [id, t, v[0].size() if v else 0])
		lam.append((o.material_override as ShaderMaterial).get_shader_parameter("tex_c"))
		o.free()
	ok(lam[0] != null and lam[0] == lam[1], "el tramo y la placa usan la misma lámina")

func _de_arriba(o: Node3D) -> bool:
	var m: MeshInstance3D = o if o is MeshInstance3D else o.find_children("*", "MeshInstance3D", true, false)[0]
	var t := str(m.mesh.resource_path) + str(o.name)
	return "mira" in t or "mont45" in t or "riel_sup" in t
func _encimadas(largas: Array) -> void:
	var mal2 := []
	var lejos := []
	var n := 0
	for a in largas:
		var lz: String = PZ.LASER.get(str(Firearm.all_stats()[a]["class"]), "")
		for c in [["mira_holo", "dd", "der", "aba"], ["mira_prisma", "di", "izq", "der"], ["mira_prisma", "enc", "aba", "izq"]]:
			var pz: Dictionary = PZ.limpias(a, {"mira": c[0]})
			for q in [["mira_resp", c[1]], [lz, c[2]], ["linterna", c[3]]]:
				if q[0] != "" and pz.has("mira"):
					var r: Dictionary = RI.poner(a, pz, q[0], q[1])
					if r.no == "": pz = r.pz
			var arm: Dictionary = PZ.armar(a, pz, true)
			var l: Array = arm.n.get_children().filter(func(o): return o is Node3D and o.name != "Cargador")
			var apar := []
			for o in l: apar.append(o)
			for i in apar.size():
				for j in apar.size():
					if i != j and not (_de_arriba(apar[i]) and _de_arriba(apar[j])):      # la mira, su riel, la placa y la chica encajan una en otra: eso se mira en las fotos
						n += 1
						var d := _adentro(apar[i], apar[j])
						if d > 0.0065: mal2.append([a, pz.get("rieles", ""), i, j, snappedf(d * 1000.0, 0.1)])
			for q in ["laser", "luz"]:
				var p = arm.get(q)
				if p == null: continue
				var d := INF
				for o in apar:
					if (o.transform * (_nube(o)[1] as AABB)).grow(0.02).has_point(p):
						for v in _nube(o)[0]: d = minf(d, (o.transform * v).distance_to(p))
				if d > 0.013: lejos.append([a, pz.get("rieles", ""), q, snappedf(d * 1000.0, 0.1)])
			arm.n.free()
	ok(mal2.is_empty(), "%d pares de piezas: ninguna metida adentro de otra %s (%d)" % [n, mal2.slice(0, 10), mal2.size()])
	ok(lejos.is_empty(), "el rayo y la luz nacen en su aparato %s (%d)" % [lejos.slice(0, 8), lejos.size()])

# ------------------------------------------------------------------------------------------------ comprar, mover y guardar

const T := preload("res://systems/inventory/tienda.gd")
func _tienda() -> void:
	var a := "ak47"
	if not Profile.owned.has(a): Profile.owned.append(a)
	Profile.selected.erase("pz:" + a)
	Profile.selected["pzt:" + a] = []
	Profile.xp = 9999999
	Profile.credits = 50000
	var pz: Dictionary = RI.poner(a, RI.poner(a, {"mira": "mira_prisma"}, "laser_s", "enc").pz, "linterna", "izq").pz
	var v := 0
	for i in PZ.puestas(pz): v += T.cuesta(a, i)
	ok(T.comprar_piezas(a, pz) and Profile.credits == 50000 - v and T.piezas(a) == pz, "se compra el conjunto entero y queda cada cosa en su riel: %s" % [pz])
	ok(T.dejar(a, RI.mover(a, T.piezas(a), "lado", -1).pz) and RI.puesto(T.piezas(a)).lado[1] == -1 and Profile.credits == 50000 - v, "correrla no cuesta")
	ok(not T.dejar(a, RI.poner(a, T.piezas(a), "mira_holo", "arr").pz), "lo que no es del arma no se puede dejar puesto gratis")
	ok(not "rieles" in str(T.propias(a)) and T.propias(a).size() == 3 and "laser_s" in T.propias(a), "de esta arma: %s" % [T.propias(a)])
	T.desmontar(a, "mira")
	ok(not T.piezas(a).has("laser") and "laser_s" in T.propias(a), "sin la mira larga, el láser chico queda guardado con el arma")
	T.montar(a, "mira_prisma")
	ok(T.montar(a, "laser_s") and RI.donde(a, T.piezas(a), "laser") == "enc", "y vuelve a su riel")
	Profile.selected["pz:" + a] = {"mira": "mira_holo", "laser": "laser_v", "lado": "linterna", "rieles": "cualquier.cosa,lado.xx.9,laser.der.999"}
	var q: Dictionary = T.piezas(a)
	ok(q.has("lado") and q.has("laser") and RI.donde(a, q, "laser") != RI.donde(a, q, "lado"), "un dato roto se acomoda solo: %s" % [q])
	Profile.selected.erase("pz:" + a)

func _partida() -> void:
	var g = preload("res://systems/core/c90_game.gd").new()
	g.map_script = preload("res://systems/map/laboratorio_map.gd")
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(0.6).timeout
	var p = g.player
	var L = preload("res://systems/torre/llevar.gd")
	p.dar_arma("primary", "m4a1", {"mira": "mira_prisma", "mira2": "mira_resp"})
	p.equip_now("primary")
	var w = p.weapons.primary
	p.inventory.items = {"pz_mira_holo": 1, "pz_laser_v": 1, "pz_linterna": 1, "pz_laser_s": 1}
	var t: String = L.montar(p, "primary", "mira_holo")
	ok(PZ.de(w).get("mira", "") == "mira_holo" and RI.donde("m4a1", PZ.de(w), "mira2") == "dd" and "mira_prisma" in L.guardadas(w), "en la partida, cambiar la larga por una holográfica pasa la chica a 45° («%s»)" % t)
	ok(L.montar(p, "primary", "laser_s").begins_with("Hace falta una mira larga"), "el láser chico pide la mira larga")
	L.montar(p, "primary", "linterna")
	L.montar(p, "primary", "laser_v")
	ok(PZ.de(w).has("lado") and PZ.de(w).has("laser") and RI.donde("m4a1", PZ.de(w), "lado") != RI.donde("m4a1", PZ.de(w), "laser"), "láser y linterna, cada uno en su costado")
	L.montar(p, "primary", "mira_prisma")
	var antes: int = p.inventory.items.values().reduce(func(x, y): return x + y, 0) + L.guardadas(w).size() + PZ.puestas(PZ.de(w)).size()
	L.desmontar(p, "primary", "mira")
	var ahora: int = p.inventory.items.values().reduce(func(x, y): return x + y, 0) + L.guardadas(w).size() + PZ.puestas(PZ.de(w)).size()
	ok(antes == ahora and not PZ.de(w).has("mira2"), "sacar la mira de arriba suelta también la segunda y no se pierde nada (%d piezas)" % ahora)
	await _inclinado(g, p)
	g.queue_free()
	await get_tree().process_frame

## Dueño 29/12/2026: «si activo la segunda mira… me deja inclinarme pero se cambia». Con la de 45° en uso se inclina para los dos lados sin perderla.
func _inclinado(g, p) -> void:
	var opt = preload("res://systems/map/c90_options.gd")
	var vista: int = opt.vista
	opt.vista = 1
	g.controller.set_physics_process(false)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	g.npcs.clear()
	var ve := func() -> bool: return PZ.con_segunda(PZ.mira_de(p.weapon()), g.camera._lejos)
	var espera := func() -> void: for k in 75: await get_tree().physics_frame
	p.global_position = Vector3(37, 0, 15)
	p.aim_dir = Vector2(-1, 0)
	for q in [["dd", false], ["di", true]]:
		p.dar_arma("primary", "m4a1", RI.poner("m4a1", {"mira": "mira_prisma"}, "mira_resp", q[0]).pz)
		p.equip_now("primary")
		p.shoulder_left = false
		g._ads = true
		await espera.call()
		if not ve.call(): g._boton("mira2")
		var mal := []
		for l in [0.0, -1.0, 1.0, -1.0, 0.0]:
			g._lean_val = l
			await espera.call()
			if not ve.call() or p._sh_left != q[1] or absf(p._lean - l) > 0.01: mal.append([l, ve.call(), p._sh_left, p._lean])
		ok(mal.is_empty(), "%s: apuntando por la segunda se inclina a los dos lados sin cambiar de mira ni de hombro %s" % [RI.NOMBRE[q[0]], mal])
		g._boton("mira2")                                            # la principal: vuelve a mandar la inclinación
		g._lean_val = -1.0
		await espera.call()
		ok(not ve.call() and p._sh_left, "%s: con la principal, a la izquierda pasa al hombro izquierdo como siempre" % RI.NOMBRE[q[0]])
		g._lean_val = -1.0 if q[0] == "dd" else 1.0                   # inclinado para el lado contrario y recién ahí pide la segunda
		await espera.call()
		g._boton("mira2")
		await espera.call()
		ok(ve.call() and p._sh_left == q[1], "%s: ya inclinado, el botón la trae" % RI.NOMBRE[q[0]])
		g._lean_val = 0.0
		g._boton("shoulder")
		await espera.call()
		ok(not ve.call() and p._sh_left != q[1], "%s: HOMBRO la suelta y cambia de lado" % RI.NOMBRE[q[0]])
		g._ads = false
		await espera.call()
		ok(p.lado_mira == 0.0, "%s: al soltar queda libre" % RI.NOMBRE[q[0]])
	# en el hombro izquierdo el arma no se refleja: láser a la izquierda y linterna a la derecha de la pantalla desde los dos hombros
	p.dar_arma("primary", "m4a1", {"mira": "mira_prisma", "laser": "laser_v", "lado": "linterna"})
	p.equip_now("primary")
	for izq in [false, true]:
		p.shoulder_left = izq
		await espera.call()
		var b = g.brazos
		var cam: Node3D = g.camera
		var lx: float = (cam.global_transform.affine_inverse() * b.sale_laser()).x - (cam.global_transform.affine_inverse() * b.boca()).x
		var gira: float = b._a.n.global_basis.determinant()
		ok(b._lado == (-1.0 if izq else 1.0) and gira > 0.0 and lx < 0.0, "hombro %s: el arma se ve derecha y el láser sigue a su izquierda (%.1f cm)" % ["izquierdo" if izq else "derecho", lx * 100.0])
	# 3.ª persona: sólo la mira principal
	opt.vista = 3
	p.shoulder_left = false
	for q in ["dd", "di"]:
		p.dar_arma("primary", "m4a1", RI.poner("m4a1", {"mira": "mira_prisma"}, "mira_resp", q).pz)
		p.equip_now("primary")
		g.camera.orden_mira = 1                                      # venía usando la segunda en 1.ª
		g._ads = true
		var mal := []
		for l in [0.0, -1.0, 1.0, -1.0]:
			g._lean_val = l
			await espera.call()
			g._boton("mira2")
			await espera.call()
			if ve.call() or p.canto != 0.0 or p.lado_mira != 0.0 or g.hud.buttons["mira2"].get_meta("sirve", false) or (l != 0.0 and p._sh_left != (l < 0.0)): mal.append([l, ve.call(), p.canto, p.lado_mira, p._sh_left])
		ok(mal.is_empty(), "%s en 3.ª persona: ni botón ni segunda mira, y al inclinarse cambia de hombro %s" % [RI.NOMBRE[q], mal])
		g._lean_val = 0.0
		g._ads = false
		await espera.call()
	opt.vista = vista

func _pantallas() -> void:
	for a in ["m4a1", "mp7", "sniper_1", "m1911"]:
		if not Firearm.all_stats().has(a): continue
		if not Profile.owned.has(a): Profile.owned.append(a)
		Profile.selected["pzt:" + a] = ["mira_prisma", "mira_resp", "linterna", PZ.LASER.get(str(Firearm.all_stats()[a]["class"]), "laser_v")]
		Profile.selected.erase("pz:" + a)
		var ar := Armory.new()
		add_child(ar)
		ar._select(a)
		await get_tree().process_frame
		var l: Array = ar._lugares.get_children().map(func(c): return str(c.name))
		ok(l.any(func(n): return n == "Lugar_arr") == RI.tiene(a), "%s: ARMERÍA muestra %s" % [a, "los rieles" if RI.tiene(a) else "las partes de siempre"])
		if a == "m4a1":
			var t0 := Time.get_ticks_usec()
			for q in ["arr", "dd", "di", "izq", "der", "aba"]: ar.ver_lugar(q)
			print("     redibujar un riel: %.1f ms acá" % ((Time.get_ticks_usec() - t0) / 6000.0))
			ar.ver_lugar("arr")
			ar.elegir_pieza("mira_prisma")
			ar.ver_lugar("der")
			ar.elegir_pieza("linterna")
			for k in 40: ar.correr(1)
			ok(RI.donde(a, T.piezas(a), "lado") == "der" and ar._dice.contains("mano"), "ATRÁS hasta el tope dice por qué: «%s»" % ar._dice)
			for k in 40: ar.correr(-1)
			ok(ar._dice != "" and RI.puesto(T.piezas(a)).lado[1] < 0, "ADELANTE hasta el tope: «%s»" % ar._dice)
			ar._correr_a(0)
			ok(int(RI.puesto(T.piezas(a)).get("lado", ["", 0])[1]) == 0, "tocar la regla la lleva ahí")
			ar.elegir_pieza("linterna")
			ok(not T.piezas(a).has("lado"), "tocar la que está puesta la saca")
			var cr: int = Profile.credits
			ar.ver_lugar("arr")
			ar.elegir_pieza("mira_holo")
			ok(T.piezas(a).mira == "mira_prisma" and ar._ver().mira == "mira_holo" and Profile.credits == cr, "la que no es tuya se prueba sin cobrar")
			ar.elegir_pieza("mira_holo")
			ok(ar._carro.is_empty() and ar._ver().mira == "mira_prisma", "y al tocarla de nuevo vuelve la tuya")
		ar.queue_free()
		await get_tree().process_frame
