extends RefCounted
## MIS CARGADORES (dueño 29/12/2026): los que tenés en casa, cada uno una pieza con su tamaño y sus balas.
##   Profile.selected["cargs"]          los del alijo: [{id, n}] (una casilla cada uno; vacíos o a medias también)
##   Profile.selected["carg:" + arma]   el que tiene puesto cada arma: {id, n}, o {} si se lo sacaste. En las de a un cartucho (escopeta, revólver), los que tiene adentro.
## Los del chaleco, el cinturón y la mochila son casillas de Profile.contents, como todo. Reglas y tamaños: systems/inventory/cargadores.gd. Sin class_name (paquete de código).

const CARG := preload("res://systems/inventory/cargadores.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const VERSION := 1
const TIPOS := CARG.ORDEN_TIPO

static func _rej() -> GDScript:
	return load("res://systems/inventory/rejilla.gd")

# ------------------------------------------------------------------------------------------------ el alijo

static func lista() -> Array:
	if not Profile.selected.get("cargs") is Array:
		Profile.selected["cargs"] = []
	return Profile.selected["cargs"]
static func sumar(id: String, n: int, cuantos := 1) -> void:
	for _i in cuantos:
		lista().append({"id": id, "n": n})
## Los que tenés de ese tamaño, en todos lados (con cualquier bala, llenos o vacíos): alijo, equipo y el puesto.
static func tengo(arma: String, tam: String) -> int:
	var n := 0
	for e in lista() + Profile.contents.values().reduce(func(o, l): return o + (l if l is Array else []), []):
		if e is Dictionary and CARG.va_con(str(e.id), arma) and CARG.letra(str(e.id)) == tam:
			n += 1
	var p := puesto(arma)
	return n + (1 if not p.is_empty() and CARG.letra(str(p.id)) == tam and Profile.owned.has(arma) else 0)
static func tengo_id(id: String) -> int:
	for w in Profile.owned:
		if Firearm.all_stats().has(str(w)) and CARG.va_con(id, str(w)):
			return tengo(str(w), CARG.letra(id))
	return lista().filter(func(e): return CARG.fam(str(e.id)) == CARG.fam(id) and CARG.letra(str(e.id)) == CARG.letra(id)).size()
static func de_fam(f: String) -> int:
	return lista().filter(func(e): return CARG.fam(str(e.id)) == f).size()

# ------------------------------------------------------------------------------------------------ el puesto

static func fisica(arma: String) -> bool:
	return arma != "" and CARG.fisico(CARG.id_de(arma, "std"))
static func puesto(arma: String) -> Dictionary:
	if arma == "" or not Firearm.all_stats().has(arma):
		return {}
	var e = Profile.selected.get("carg:" + arma)
	if e is Dictionary:
		return e if e.is_empty() else {"id": str(e.id), "n": int(e.n)}
	var id := CARG.id_de(arma, "std")                          # nunca se tocó: el de fábrica, lleno
	return {"id": id, "n": CARG.cabe_en(arma)}
static func fijar(arma: String, e: Dictionary) -> void:
	Profile.selected["carg:" + arma] = {} if e.is_empty() else {"id": str(e.id), "n": int(e.n)}
static func olvidar(arma: String) -> void:
	Profile.selected.erase("carg:" + arma)
## Las piezas de esa arma con la forma del cargador que tiene puesto.
static func con_puesto(arma: String, pz: Dictionary) -> Dictionary:
	pz = pz.duplicate()
	pz.erase("carg")
	var l := CARG.letra(str(puesto(arma).get("id", "")))
	if l != "" and PZ.admite(arma, CARG.PIEZA[l]):
		pz["carg"] = CARG.PIEZA[l]
	return pz

## Un arma recién conseguida: con el cargador puesto y lleno y, si no tenías, dos vacíos de repuesto (uno la pistola).
static func estrenar(arma: String, tam := "") -> void:
	var id := CARG.id_de(arma, "std", tam if tam in CARG.tamanos(arma) else "")
	fijar(arma, {"id": id, "n": CARG.cabe(id) if fisica(arma) else CARG.cabe_en(arma)})
	if fisica(arma) and de_fam(CARG.familia(arma)) < 2:
		sumar(CARG.id_de(arma, "std"), 0, 1 if PZ.es_pistola(arma) else 2)

# ------------------------------------------------------------------------------------------------ mover, llenar y vaciar
#
# `l` = dónde está un cargador: ["arma", arma] · ["alijo", índice] · ["belt" | "vest" | "bolsa" | "pack" | "caja", casilla]

static func en(l: Array) -> Dictionary:
	if l.is_empty():
		return {}
	match str(l[0]):
		"arma": return puesto(str(l[1]))
		"alijo": return lista()[l[1]] if int(l[1]) < lista().size() else {}
	var arr: Array = Profile.contents.get(l[0], [])
	return arr[l[1]] if int(l[1]) < arr.size() and arr[l[1]] is Dictionary and CARG.es(str(arr[l[1]].id)) else {}
static func _dejar(l: Array, e: Dictionary) -> void:
	match str(l[0]):
		"arma": fijar(str(l[1]), e)
		"alijo":
			if e.is_empty():
				lista().remove_at(l[1])
			else:
				lista()[l[1]] = {"id": str(e.id), "n": int(e.n)}
		_: Profile.contents[l[0]][l[1]] = null if e.is_empty() else {"id": str(e.id), "n": int(e.n), "r": 0}
static func cabe(l: Array) -> int:
	return CARG.cabe_en(str(l[1])) if str(l[0]) == "arma" and not fisica(str(l[1])) else CARG.cabe(str(en(l).get("id", "")))
static func listo() -> void:
	Profile.save()
	Profile.changed.emit()

## Las balas vuelven al alijo; el cargador queda donde estaba. Devuelve cuántas.
static func vaciar(l: Array, cuantas := -1) -> int:
	var e := en(l).duplicate()
	if e.is_empty() or int(e.n) <= 0:
		return 0
	var q: int = int(e.n) if cuantas < 0 else mini(cuantas, int(e.n))
	Profile._stash_add(CARG.bala(str(e.id)), q)
	if not CARG.fisico(str(e.id)) and str(l[0]) != "arma" and q >= int(e.n):
		_dejar(l, {})                                       # una cartuchera sin cartuchos no es nada
	else:
		e.n = int(e.n) - q
		_dejar(l, e)
	return q
## Le mete balas de ese tipo, sacadas del alijo (`cuantas` < 0 = hasta llenarlo). Si tenía de otra, primero se le sacan: un cargador lleva una sola clase. Devuelve cuántas entraron.
static func meter(l: Array, tipo: String, cuantas := -1) -> int:
	var e := en(l)
	if e.is_empty():
		return 0
	var id := CARG.con_tipo(str(e.id), tipo)
	var otra: bool = CARG.tipo(str(e.id)) != tipo
	var hay := Profile._stash_have(CARG.bala(id))
	var q := mini(hay, cabe(l) - (0 if otra else int(e.n)))
	if cuantas >= 0:
		q = mini(q, cuantas)
	if q <= 0:
		return 0
	if otra and int(e.n) > 0:
		Profile._stash_add(CARG.bala(str(e.id)), int(e.n))
	Profile._stash_take(CARG.bala(id), q)
	_dejar(l, {"id": id, "n": q + (0 if otra else int(e.n))})
	return q

## Llenar esos lugares con esa bala: cuántas faltan, cuántas hay sueltas y qué cuesta comprar las que no están (por cajas enteras).
static func cuenta(arma: String, ls: Array, tipo: String) -> Dictionary:
	var T: GDScript = load("res://systems/inventory/tienda.gd")
	var id := "ammo:" + Ammo.item_id(arma, tipo)
	var faltan := 0
	for l in ls:
		var e := en(l)
		if not e.is_empty():
			faltan += cabe(l) - (int(e.n) if CARG.tipo(str(e.id)) == tipo else 0)
	var hay := Profile._stash_have(id)
	var caja: int = T.caja_de(id)
	var cajas := ceili(maxf(faltan - hay, 0.0) / caja)
	var niv: int = T.nivel_pide(id)
	return {"id": id, "faltan": faltan, "hay": hay, "caja": caja, "cajas": cajas, "precio": cajas * int(T.precio(id)), "nivel": niv, "cerrado": Progression.level() < niv}
## Compra esas cajas sin mirar el lugar del alijo: van derecho a los cargadores y sobra, a lo sumo, una caja empezada.
static func comprar_balas(id: String, cajas: int) -> bool:
	var T: GDScript = load("res://systems/inventory/tienda.gd")
	var cr: int = cajas * int(T.precio(id))
	if cajas < 1 or cr <= 0 or Profile.credits < cr or Progression.level() < int(T.nivel_pide(id)):
		return false
	Profile.credits -= cr
	Profile._stash_add(id, cajas * int(T.caja_de(id)))
	return true
static func comprar_y_llenar(arma: String, ls: Array, tipo: String) -> bool:
	var c := cuenta(arma, ls, tipo)
	if not comprar_balas(str(c.id), int(c.cajas)):
		return false
	for l in ls:
		meter(l, tipo)
	return true
## Compra cargadores vacíos y los lleva puestos: al chaleco o el cinturón, si no a la mochila; el que no entra queda en el alijo.
static func comprar_y_llevar(id: String, n: int, mochila := true) -> bool:
	var T: GDScript = load("res://systems/inventory/tienda.gd")
	var cr: int = n * int(T.precio(id))
	if n < 1 or cr <= 0 or Profile.credits < cr or Progression.level() < int(T.nivel_pide(id)):
		return false
	Profile.credits -= cr
	for _i in n:
		sumar(id, 0)
		var l := ["alijo", lista().size() - 1]
		if not llevar(l, "mano") and mochila:
			llevar(l, "lejos")
	return true

## Lo lleva a otro lado: "arma" (cambia por el que tenía), "alijo", o un contenedor (con casilla, o donde entre). Falso si no hay lugar.
static func llevar(l: Array, a: String, arma := "", casilla := -1) -> bool:
	var e := en(l).duplicate()
	if e.is_empty() or not CARG.fisico(str(e.id)):
		return false
	var REJ = _rej()
	if a == "arma":
		if not CARG.va_con(str(e.id), arma) or l == ["arma", arma] or not CARG.letra(str(e.id)) in CARG.tamanos(arma):
			return false
		var viejo := puesto(arma)
		_dejar(l, viejo)                                    # el que sale ocupa el lugar del que entra
		fijar(arma, e)
		return true
	if a == "alijo":
		if str(l[0]) == "alijo" or (str(l[0]) != "arma" and REJ.alijo_libre() < 1):      # al fusil se le saca siempre, aunque el alijo esté lleno
			return false
		_dejar(l, {})
		sumar(str(e.id), int(e.n))
		return true
	for k in [a] if not a in ["mano", "lejos"] else (CARG.A_MANO if a == "mano" else ["pack", "bolsa"]):
		var arr: Array = Profile.contents.get(k, [])
		var i := casilla
		if i < 0:
			var s: Array = REJ.buscar(arr, k, str(e.id))
			i = s[0] if not s.is_empty() else -1
		if i < 0 or i >= arr.size() or (str(l[0]) == k and int(l[1]) == i) or not REJ._entra(arr, REJ.ancho(k), i, Vector2i.ONE, 0):
			continue
		_dejar(l, {})
		arr[i] = {"id": str(e.id), "n": int(e.n), "r": 0}
		return true
	return false

## Todos los de esa arma: [[lugar…], …] en el orden puesto → chaleco y cinturón → bolsa y mochila → caja → alijo.
static func todos(arma: String, donde := ["arma", "vest", "belt", "bolsa", "pack", "caja", "alijo"]) -> Array:
	var o := []
	for k in donde:
		if k == "arma":
			if not puesto(arma).is_empty():
				o.append(["arma", arma])
		elif k == "alijo":
			for i in lista().size():
				if CARG.va_con(str(lista()[i].id), arma):
					o.append(["alijo", i])
		else:
			var arr: Array = Profile.contents.get(k, [])
			for i in arr.size():
				if arr[i] is Dictionary and CARG.va_con(str(arr[i].id), arma):
					o.append([k, i])
	return o

## Deja esa arma lista para salir: el puesto lleno y `n` cargadores llenos en `donde`, con la bala elegida y, si no alcanza, la que haya. No inventa cargadores: usa los que tenés.
static func preparar(arma: String, n: int, donde: Array) -> void:
	if arma == "":
		return
	var tipos: Array = [Profile.ammo_type(arma)] + TIPOS
	var llena := func(l: Array) -> void:
		var e := en(l)
		if int(e.n) > 0:
			meter(l, CARG.tipo(str(e.id)))
			return
		for t in tipos:
			if meter(l, str(t)) > 0:
				return
	if puesto(arma).is_empty():
		var c := todos(arma, ["alijo", "bolsa", "pack"])
		if not c.is_empty():
			c.sort_custom(func(x, y): return [int(en(x).n), CARG.cabe(str(en(x).id))] > [int(en(y).n), CARG.cabe(str(en(y).id))])
			llevar(c[0], "arma", arma)
	if not puesto(arma).is_empty():
		llena.call(["arma", arma])
	if not fisica(arma):                                         # escopeta y revólver: cartucheras con los cartuchos sueltos
		var mano := donde.filter(func(k): return k in CARG.A_MANO)
		for t in tipos:
			var id: String = CARG.id_de(arma, str(t))
			var faltan: int = n - int(CARG.cuenta(Profile.contents, arma).mano)
			if faltan > 0 and not mano.is_empty():
				_rej()._pasar(Profile.contents, id, faltan * CARG.cabe(id), mano)
		return
	for l in todos(arma, donde):                                # los que ya están ahí
		llena.call(l)
	while int(CARG.cuenta(Profile.contents, arma).mano) < n:
		var c := todos(arma, ["alijo", "bolsa", "pack"].filter(func(k): return not k in donde)).filter(func(l): return int(en(l).n) > 0 or tipos.any(func(t): return Profile._stash_have(CARG.bala(CARG.id_de(arma, str(t)))) > 0))
		if c.is_empty():
			return
		c.sort_custom(func(x, y): return [int(en(x).n), CARG.cabe(str(en(x).id))] > [int(en(y).n), CARG.cabe(str(en(y).id))])      # los ya cargados y, si no, los más grandes
		llena.call(c[0])
		if not donde.any(func(k): return llevar(c[0], k)):
			return

# ------------------------------------------------------------------------------------------------ puesta al día

## Cada vez que el perfil se pone al día: lo comprado o encontrado sin cargador anotado se estrena, y lo que tiene de más vuelve al alijo.
static func al_dia() -> void:
	if int(Profile.selected.get("cargs_v", 0)) < VERSION:
		_migrar()
	for w in Profile.owned:
		if Firearm.all_stats().has(str(w)) and not Profile.selected.has("carg:" + str(w)):
			estrenar(str(w))
	for l in Profile.owned.map(func(w): return ["arma", str(w)]) + range(lista().size()).map(func(i): return ["alijo", i]):
		var e := en(l)
		if not e.is_empty() and int(e.n) > cabe(l):
			vaciar(l, int(e.n) - cabe(l))

## LO DE ANTES (hasta la 0.99.28 el tamaño era del arma): la pieza «cargador ampliado / tambor / de tirón», las sueltas y los «reforzados» pasan a ser cargadores de verdad. Nada comprado se
## pierde: cada pieza vale por tres cargadores de ese tamaño; cada nivel de reforzados, por dos ampliados; y si el arma no los admite, se devuelve la plata.
const POR_PIEZA := 3
static func _migrar() -> void:
	Profile.selected["cargs_v"] = VERSION
	lista()
	var mias: Array = []
	for w in [str(Profile.equipped.get("primary", "")), str(Profile.equipped.get("secondary", ""))] + Profile.owned:
		if w != "" and Firearm.all_stats().has(str(w)) and not str(w) in mias:
			mias.append(str(w))
	var cr := 0
	var tocadas := {}
	for w in mias:
		var pz: Dictionary = Profile.selected.get("pz:" + w, {})
		var pzt: Array = Profile.selected.get("pzt:" + w, [])
		var l := CARG.letra_pz(pz) if pz.has("carg") and fisica(w) and PZ.admite(w, str(pz.carg)) else ""
		var nivel := int(Profile.mag_lvl.get(w, 0))
		for i in [str(pz.get("carg", ""))] + pzt.filter(func(q): return str(q) != str(pz.get("carg", ""))):
			if str(i) in CARG.PIEZA.values():
				if fisica(w) and PZ.admite(w, str(i)):
					sumar(CARG.id_de(w, "std", str(CARG.PIEZA.find_key(str(i)))), 0, POR_PIEZA)
				else:
					cr += int(PZ.ficha(str(i)).precio)
		if pz.has("carg"):
			pz.erase("carg")
			if pz.is_empty():
				Profile.selected.erase("pz:" + w)
		pzt = pzt.filter(func(q): return not str(q) in CARG.PIEZA.values())
		if pzt.is_empty():
			Profile.selected.erase("pzt:" + w)
		else:
			Profile.selected["pzt:" + w] = pzt
		if nivel > 0:
			if "a" in CARG.tamanos(w):
				sumar(CARG.id_de(w, "std", "a"), 0, nivel * 2)
				l = "a" if l == "" else l
			else:
				for i in nivel:
					cr += int(Profile.MAG_PRICE[i + 1])
			Profile.mag_lvl.erase(w)
		if not fisica(w):
			continue
		var f := CARG.familia(w)
		var id := CARG.id_de(w, Profile.ammo_type(w), l)
		fijar(w, {"id": id, "n": CARG.cabe(id)})
		if not tocadas.has(f):                                  # los que llevaba preparados eran del tamaño del arma
			tocadas[f] = true
			var hay := 0
			for k in Profile.contents:
				for e in (Profile.contents[k] if Profile.contents[k] is Array else []):
					if e is Dictionary and CARG.fisico(str(e.id)) and CARG.fam(str(e.id)) == f:
						e.id = CARG.con_letra(str(e.id), l)
						e.n = int(e.n)
						hay += 1
			var pide := 2 if PZ.es_pistola(w) else 5 if w == str(Profile.equipped.get("primary", "")) else 3
			sumar(CARG.id_de(w, "std"), 0, maxi(pide - hay - de_fam(f), 0))
	var sueltas := {}
	for id in Profile.supplies.keys():
		if str(id).trim_prefix("pz_") in CARG.PIEZA.values():
			sueltas[str(id)] = int(sueltas.get(str(id), 0)) + int(Profile.supplies[id])
			Profile.supplies.erase(id)
	for k in Profile.contents:
		var arr: Array = Profile.contents[k] if Profile.contents[k] is Array else []
		for i in arr.size():
			if arr[i] is Dictionary and str(arr[i].id).trim_prefix("pz_") in CARG.PIEZA.values():
				sueltas[str(arr[i].id)] = int(sueltas.get(str(arr[i].id), 0)) + int(arr[i].n)
				arr[i] = null
	for id in sueltas:
		var w := para_mi(str(CARG.PIEZA.find_key(str(id).trim_prefix("pz_"))))
		if w != "":
			sumar(CARG.id_de(w, "std", str(CARG.PIEZA.find_key(str(id).trim_prefix("pz_")))), 0, POR_PIEZA * int(sueltas[id]))
		else:
			cr += int(PZ.ficha(str(id).trim_prefix("pz_")).precio) * int(sueltas[id])
	Profile.stash_cap += ceili(float(lista().size()) / _rej().ALIJO_AN) * int(_rej().ALIJO_AN)      # los que te da la actualización no te comen lugar
	if not mias.is_empty() and Profile.xp > 0:                  # al que recién empieza no hay nada que explicarle
		Profile.selected["cargs_aviso"] = 1
	if cr > 0:
		Profile.credits += cr
		Profile.selected["devuelto"] = int(Profile.selected.get("devuelto", 0)) + cr
## De tus armas, la primera que usa ese tamaño (la que llevás, antes).
static func para_mi(tam: String) -> String:
	for w in [str(Profile.equipped.get("primary", "")), str(Profile.equipped.get("secondary", ""))] + Profile.owned:
		if str(w) != "" and Firearm.all_stats().has(str(w)) and tam in CARG.tamanos(str(w)):
			return str(w)
	return ""
