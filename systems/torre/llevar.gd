extends RefCounted
## LO QUE LLEVÁS ENCIMA durante la incursión, con las reglas de la rejilla (systems/inventory/rejilla.gd): entrar con lo preparado, levantar, tirar, cambiar armas y
## equipo, montar piezas, y qué pasa con cada cosa al extraer o al caer. Lo real vive en el operador (inventario, granadas, reservas de cada arma); `a.layout` dice
## en qué casilla está. Los cargadores del chaleco y el cinturón son la reserva de las armas; los de la mochila («carg:556:m4:ap») y las balas sueltas
## («ammo:556_ap») van en el inventario (systems/inventory/cargadores.gd). Un arma con piezas, «w_ak47+mira_holo»; el equipo guardado,
## «eq_vest_3@52@bosque» (52 = vida útil que le queda; bosque, su color). En las cajas y los cuerpos, [«eq_vest_3», 1, 52, «bosque»]. Sin class_name (paquete de código).

const REJ := preload("res://systems/inventory/rejilla.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const RI := preload("res://systems/actor/rieles.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")

static func tipo(id: String) -> String:
	return "municion" if id.begins_with("ammo") else str(REJ.def(id).get("type", ""))

## «ammo_556_ap» (caja del botín) → [«ammo:556_ap», balas por caja]
static func balas_de(id: String) -> Array:
	return ["ammo:" + id.substr(5), int(REJ.def(id).get("amount", 20))]

static func es_pistola(wid: String) -> bool:
	return str(Firearm.all_stats()[wid].get("hold", "rifle")) == "pistol"

# ------------------------------------------------------------------------------------------------ balas

## Al cambiar de arma: si dos usan el mismo cargador, los tiene la que está en la mano.
static func repartir(a) -> void:
	REJ.acomodar(a)

# ------------------------------------------------------------------------------------------------ poner y sacar

static func _sumar(a, id: String, n: int) -> void:
	var d := REJ.def(id)
	match tipo(id):
		"explosivo": a.grenades[str(d.grenade)] = int(a.grenades.get(str(d.grenade), 0)) + n
		_: a.inventory.add(id, n)
## Saca `n` unidades. De los cargadores, enteros, primero los que están lejos.
static func _restar(a, id: String, n: int) -> void:
	if CARG.fisico(id):
		for k in ["pack", "bolsa", "caja", "belt", "vest"]:
			var arr: Array = a.layout.get(k, [])
			for i in arr.size():
				if n > 0 and arr[i] is Dictionary and str(arr[i].id) == id:
					n -= maxi(int(arr[i].n), 1)
					arr[i] = null
		CARG.asentar(a)
		return
	if CARG.es(id) or id.begins_with("ammo:"):
		var q := mini(n, a.inventory.count(id))
		if q > 0:
			a.inventory.remove(id, q)
		for w in CARG.armas(a):
			for t in CARG.ORDEN_TIPO:
				if q < n and CARG.id_de(w.id, t) == id:
					var hay: int = w.reserve if t == w.ammo_type else int(w.reserves.get(t, 0))
					var m := mini(hay, n - q)
					w.reserves[t] = hay - m
					if t == w.ammo_type:
						w.reserve = hay - m
					q += m
		return
	var d := REJ.def(id)
	match tipo(id):
		"explosivo": a.grenades[str(d.grenade)] = maxi(int(a.grenades.get(str(d.grenade), 0)) - n, 0)
		_: a.inventory.remove(id, mini(n, a.inventory.count(id)))
## Vacía una casilla (tirar, dejar en un mueble): ese cargador y no otro.
static func sacar_casilla(a, k: String, i: int) -> Array:
	var e = a.layout[k][i]
	if not (e is Dictionary):
		return []
	a.layout[k][i] = null
	if CARG.es(str(e.id)) or str(e.id).begins_with("ammo:"):
		CARG.asentar(a)
	else:
		_restar(a, str(e.id), int(e.n))
	return [str(e.id), int(e.n)]

## Levanta algo que no se viste ni se empuña. Devuelve cuántas unidades NO entraron.
static func guardar(a, id: String, n: int) -> int:
	if CARG.fisico(id):
		return 0 if CARG.guardar(a, id, n) else maxi(n, 1)
	var por := 1
	if id.begins_with("ammo_"):
		var b := balas_de(id)
		id = b[0]
		por = b[1]
	var q := REJ.entran(a, id, n * por)
	if q <= 0:
		return n
	_sumar(a, id, q)
	REJ.acomodar(a)
	return ceili(float(n * por - q) / por)

## Con qué cargador quedó cada arma que soltaste ({id del arma: [{} sin cargador | {id, n}, …]}): al volver a levantarla viene igual. Las encontradas traen el suyo, lleno.
static var _dejadas := {}
static func _dejo(id: String, e: Dictionary) -> void:
	_dejadas[id] = _dejadas.get(id, []) + [e]
static func mira_carg(id: String) -> Dictionary:
	var e := _trae(id)
	_dejo(id, e)
	return e
static func _trae(id: String) -> Dictionary:
	var l: Array = _dejadas.get(id, [])
	if not l.is_empty():
		return l.pop_back()
	var wid := id.substr(2).get_slice("+", 0)
	var c := CARG.id_de(wid, "std", CARG.letra_pz(PZ.de_id(id)))
	return {"id": c, "n": CARG.cabe(c) if CARG.fisico(c) else CARG.cabe_en(wid)}

## Un arma con piezas para empuñar en `lugar`; devuelve el id de la que estaba («» si no había).
static func empunar(a, lugar: String, id: String) -> String:
	var vieja := soltar(a, lugar)
	var wid := id.substr(2).get_slice("+", 0)
	REJ.acomodar(a)
	var w: Firearm = a.give_weapon(lugar, wid)
	PZ.poner(w, PZ.de_id(id))
	w.reserves.clear()
	w.reserve = 0
	con(w, _trae(id))
	CARG.asentar(a)                                            # los cargadores que ya tenías a mano para ésta
	if w.mag <= 0 and w.reserve <= 0:                                         # carga el tipo de bala que haya
		for t in ["ap", "in", "tr", "std", "fl", "hp"]:
			if int(w.reserves.get(t, 0)) > 0:
				w.set_ammo(t)
				PZ.al_dia(w)
				break
	a.equip(lugar)
	return vieja

## Le pone al arma ese cargador ({id, n}); {} = sin cargador.
static func con(w: Firearm, e: Dictionary) -> void:
	w.mag_mult = 1.0
	if w.has_meta("sin_carg"):
		w.remove_meta("sin_carg")
	if e.is_empty():
		CARG.con_forma(w, "")
		w.mag = 0
		if CARG.fisico(CARG.id_de(w.id, "std")):
			w.set_meta("sin_carg", true)
		return
	w.set_ammo(CARG.tipo(str(e.id)))
	PZ.al_dia(w)
	if CARG.fisico(str(e.id)):
		CARG.con_forma(w, CARG.letra(str(e.id)))
	w.mag = mini(int(e.n), w.mag_cap())
## Con qué cargador está: {id, n} o {}.
static func de(w: Firearm) -> Dictionary:
	CARG.corta(w)
	return {} if w.has_meta("sin_carg") else {"id": CARG.puesto(w), "n": w.mag}

## Todos los cargadores que sirvan, de la mochila a mano. Devuelve el texto para el aviso.
static func todo_a_mano(a) -> String:
	REJ.acomodar(a)
	var n := REJ.todos_a_mano(a.layout, func(id): return CARG.usa(a, id))
	CARG.asentar(a)
	return "No queda lugar en el chaleco ni en el cinturón" if n == 0 else "%d a mano" % n

## Deja de llevar el arma de ese lugar (sus cargadores, también el que tenía puesto, quedan con vos). Devuelve su id con piezas.
static func soltar(a, lugar: String) -> String:
	if not a.weapons.has(lugar):
		return ""
	var w: Firearm = a.weapons[lugar]
	REJ.acomodar(a)
	var carga := de(w)
	var fis: bool = CARG.fisico(CARG.id_de(w.id, "std"))
	var pz := PZ.de(w)
	a.weapons.erase(lugar)
	if a.current == lugar:
		a.current = "fists"
		for s in ["primary", "back", "secondary"]:
			if a.weapons.has(s):
				a.equip(s)
				break
	CARG.asentar(a)
	if fis:
		if carga.is_empty() or CARG.guardar(a, str(carga.id), int(carga.n)):      # te lo quedás; si no hay lugar, se va con el arma
			carga = {}
			pz = TIENDA.sin_carg(pz)
	else:
		var q := REJ.entran(a, str(carga.id), int(carga.n))
		if q > 0:
			a.inventory.add(str(carga.id), q)
			REJ.acomodar(a)
		carga.n = int(carga.n) - q
	var id := PZ.id_arma(w.id, pz)
	w.queue_free()
	_dejo(id, carga)
	return id

## Dónde iría un arma: un lugar libre, o "" si hay que cambiarla.
static func lugar_libre(a, wid: String) -> String:
	if es_pistola(wid):
		return "" if a.weapons.has("secondary") else "secondary"
	for s in ["primary", "back"]:
		if not a.weapons.has(s):
			return s
	return ""
static func lugar_a_cambiar(a, wid: String) -> String:
	return "secondary" if es_pistola(wid) else ("back" if a.current == "back" else "primary")

# ------------------------------------------------------------------------------------------------ equipo

static func id_equipo(g: String, dur: float, col := "") -> String:
	var id := "eq_%s@%d" % [g, int(dur)] + ("@" + col if col != "" else "")
	if not Inventory.defs().has(id):
		var df: Dictionary = Inventory.defs()["eq_" + g].duplicate()
		df.value = TIENDA.vale({"t": "gear", "id": g, "dur": dur})
		Inventory.defs()[id] = df
	return id
static func id_de(p: Dictionary) -> String:
	return id_equipo(str(p.id), float(p.get("dur", 0.0)), str(p.get("col", "")))
## Una pieza como queda en una caja, y de vuelta.
static func suelta(p: Dictionary) -> Array:
	return ["eq_" + str(p.id), 1, float(p.get("dur", 0.0)), str(p.get("col", ""))]
static func de_suelta(it: Array) -> Dictionary:
	var p := pieza_de(str(it[0]), float(it[2]) if it.size() > 2 else -1.0)
	if it.size() > 3 and str(it[3]) != "":
		p["col"] = str(it[3])
	return p
static func pieza_de(id: String, dur := -1.0) -> Dictionary:
	var g := id.substr(3).get_slice("@", 0)
	var p := Gear.piece(g)
	if "@" in id:
		p.dur = float(id.get_slice("@", 1))
		if id.get_slice_count("@") > 2:
			p["col"] = id.get_slice("@", 2)
	elif dur >= 0.0:
		p.dur = dur
	return p

## Se pone la pieza; devuelve la que tenía (o null; la de entrada no se devuelve: no vale nada) y, en `fuera`, lo que ya no entra [[id, n], …].
static func vestir(a, p: Dictionary, fuera: Array) -> Variant:
	var k := str(Gear.def(str(p.id)).kind)
	var vieja = Profile.worn.get(k)
	Profile.worn[k] = p
	if k in PROTE.KINDS:
		if PROTE.frena(p):
			a.armor[k] = p
		else:
			a.armor.erase(k)
	var co := "bolsa" if k == "ingle" else k                   # el Morral y el Porte agrandan la bolsa
	if co in REJ.KINDS:                                        # contenedor nuevo: se reacomoda todo lo suyo
		fuera.append_array(_cambia(a, co))
	var f := REJ.acomodar(a)
	for id in f:
		fuera.append([str(id), int(f[id])])
		_restar(a, str(id), int(f[id]))
	EQUIPO.vestir(a, EQUIPO.de_perfil())
	return null if vieja is Dictionary and EQUIPO.es_fija(str(vieja.id)) else vieja

## Contenedor nuevo y vacío: los cargadores pasan primero, cada uno entero (lo demás lo acomoda la rejilla). Devuelve los que no entran en ningún lado.
static func _cambia(a, co: String) -> Array:
	var van: Array = a.layout.get(co, []).filter(func(e): return e is Dictionary and CARG.fisico(str(e.id)))
	var arr := []
	arr.resize(REJ.casillas(co))
	a.layout[co] = arr
	van.sort_custom(func(x, y): return int(x.n) > int(y.n))
	return van.filter(func(e): return not REJ.poner_uno(a.layout, str(e.id), int(e.n), [co, "vest", "belt", "bolsa", "pack"])).map(func(e): return [str(e.id), int(e.n)])

## ¿Entraría todo si se cambia ese contenedor por otro?
static func entra_todo_con(a, p: Dictionary) -> bool:
	var k := str(Gear.def(str(p.id)).kind)
	var co := "bolsa" if k == "ingle" else k
	if not co in REJ.KINDS:
		return true
	REJ.acomodar(a)
	var v = Profile.worn.get(k)
	var lay: Dictionary = a.layout.duplicate(true)
	Profile.worn[k] = p
	var ok := _cambia(a, co).is_empty()
	ok = REJ.acomodar(a).is_empty() and ok
	if v == null:
		Profile.worn.erase(k)
	else:
		Profile.worn[k] = v
	a.layout = lay
	CARG.asentar(a)
	return ok

# ------------------------------------------------------------------------------------------------ entrar

## Sale con lo que estaba en los contenedores, en las mismas casillas, y con sus armas y piezas.
static func desplegar(a) -> void:
	_dejadas.clear()
	REJ.al_dia()
	var lay := {}
	for k in REJ.KINDS:
		lay[k] = (Profile.contents[k] as Array).duplicate(true)
		for i in lay[k].size():
			Profile.contents[k][i] = null
	a.layout = lay
	a.inventory.items.clear()
	a.grenades.clear()
	for s in a.weapons:
		(a.weapons[s] as Firearm).reserves.clear()
		(a.weapons[s] as Firearm).reserve = 0
	for k in lay:
		for e in lay[k]:
			if e is Dictionary and not CARG.es(str(e.id)) and not str(e.id).begins_with("ammo:"):
				_sumar(a, str(e.id), int(e.n))
	for s in a.weapons:                                        # cada una con el cargador que tenía puesto, como estaba
		con(a.weapons[s], MC.puesto(a.weapons[s].id))
	CARG.asentar(a)
	a.set_meta("cansa", true)                                  # correr cansa, según lo que cargues (sólo en la extracción)
	a.set_meta("cargadores", true)                             # el HUD los dibuja y avisa si quedaron en la mochila
	for s in a.weapons:
		var w: Firearm = a.weapons[s]
		if w.mag > 0:
			continue
		var lejos := {}
		for id in a.inventory.items:
			if CARG.es(str(id)) and CARG.va_con(str(id), w.id) and int(a.inventory.items[id]) > 0:
				lejos[CARG.tipo(str(id))] = true
		for t in [Profile.ammo_type(w.id), "std", "tr", "hp", "fl", "in", "ap"]:      # vacía: con la elegida, si trajo; si no, con la que haya
			if int(w.reserves.get(t, 0)) > 0 or (lejos.has(t) and w.reserves.is_empty()):
				w.set_ammo(t)
				break
		PZ.al_dia(w)
		if w.reserve <= 0 and lejos.is_empty() and not CARG.ORDEN_TIPO.map(func(q): return CARG.bala(CARG.id_de(w.id, q))).any(func(q): return Profile._stash_have(q) > 0):      # sin una bala en ningún lado (ni en el alijo): el armero te da un cargador
			con(w, {"id": CARG.id_de(w.id, "std"), "n": CARG.cabe_en(w.id)})
	for k in PROTE.KINDS:
		if PROTE.frena(Profile.worn.get(k)):
			a.armor[k] = Profile.worn[k]
	REJ.acomodar(a)
	Profile.save()

# ------------------------------------------------------------------------------------------------ volver

## Un arma traída: tuya si no la tenías (con sus piezas); si ya la tenías, se cobra y las piezas que te faltaban quedan para la tuya (las repetidas también se cobran).
static func _arma_a_casa(id: String, r: Dictionary) -> void:
	var wid := id.substr(2).get_slice("+", 0)
	var pz := TIENDA.sin_carg(PZ.de_id(id))
	var c := _trae(id)
	if not Profile.owned.has(wid):
		Profile.owned.append(wid)
		TIENDA._fijar(wid, pz)
		MC.fijar(wid, c)
		r.armas.append(str(Firearm.all_stats()[wid].name))
		return
	if MC.fisica(wid) and not c.is_empty():                    # su cargador, para la que ya tenías
		_al_alijo(str(c.id), int(c.n), r)
	var v := int(Profile.weapon_price(wid) * 0.4)
	var negra := false
	for i in PZ.puestas(pz):
		if not TIENDA.es_de(wid, str(i)):
			v += int(int(PZ.ficha(str(i)).precio) * 0.4)
		elif str(i) == PZ.NEGRA:                            # la que tenías pasa a ser NEGRA
			TIENDA._fijar(wid, TIENDA.piezas(wid).merged({"edicion": PZ.NEGRA}, true))
			r.armas.append(str(Firearm.all_stats()[wid].name) + " NEGRA")
			negra = true
	if negra:                                                   # no se vende: reemplaza a la común (sus piezas ya quedaron con el arma)
		return
	r.cobro += v
	r.vendidas.append(str(Firearm.all_stats()[wid].name))

static func _al_alijo(id: String, n: int, r: Dictionary) -> void:
	if CARG.fisico(id):
		if REJ.alijo_libre() >= 1:
			MC.sumar(id, n)
			r.alijo.append([id, n, 0])
			return
		var vc := TIENDA.vale({"t": "carg", "id": id, "n": n})      # sin lugar: se vende
		r.cobro += vc
		r.lleno = true
		r.botin.append([id, n, vc])
		return
	if CARG.es(id):
		id = CARG.bala(id)
	var v := TIENDA.vale({"t": "supply", "id": id, "n": n}) if not id.begins_with("eq_") else int(REJ.def(id).get("value", 0)) * n
	if id in TIENDA.SE_COBRA:
		r.cobro += v
		r.botin.append([id, n, v])
		return
	if id.begins_with("w_"):
		for _i in n:
			_arma_a_casa(id, r)
		return
	var t := REJ.tam(id)
	if REJ.alijo_libre() < t.x * t.y * ceili(float(n) / maxi(REJ.apila(id), 1)):        # sin lugar: se vende
		r.cobro += v
		r.lleno = true
		r.botin.append([id, n, v])
		return
	if id.begins_with("eq_"):
		Profile.gear.append(pieza_de(id))
	else:
		Profile._stash_add(id, n)
	r.alijo.append([id, n, v])

## Vuelve entero: armas, equipo y contenedores quedan listos para la próxima; lo de valor va al alijo o se cobra.
static func volver(a, r: Dictionary, iniciales: Array) -> void:
	REJ.acomodar(a)
	for s in a.weapons:
		var w: Firearm = a.weapons[s]
		if w.id in iniciales and Profile.owned.has(w.id):
			TIENDA._fijar(w.id, PZ.de(w))
			MC.fijar(w.id, de(w))                                      # el cargador vuelve como quedó: con las balas que tenga, o sin él
			for i in guardadas(w):
				TIENDA.es_de(w.id, str(i))
		else:
			var c := de(w)
			_dejo(PZ.id_arma(w.id, PZ.de(w)), c)
			_arma_a_casa(PZ.id_arma(w.id, PZ.de(w)), r)
	var llevo: Array = a.weapons.values().map(func(w): return w.id)
	for s in ["primary", "secondary"]:                         # el arma con la que entró y no volvió, se perdió
		var e := str(Profile.equipped.get(s, ""))
		if e != "" and not e in llevo and not a.inventory.items.keys().any(func(i): return str(i).get_slice("+", 0) == "w_" + e):
			_perder_arma(e, r)
		if not e in llevo:
			Profile.equipped[s] = ""
			for w in llevo:
				if Profile.owned.has(w) and Profile.slot_for(w) == s:
					Profile.equipped[s] = w
					break
	_descargar(a, r, REJ.KINDS)
	_minimo()

## No volvió: se pierde lo puesto y lo de encima, menos el cinturón y la caja de seguridad.
static func caer(a, r: Dictionary) -> void:
	REJ.acomodar(a)
	for k in ["belt", "caja"]:
		for e in a.layout.get(k, []):
			if e is Dictionary:
				r.salvado.append([str(e.id), int(e.n)])
	_descargar(a, r, ["belt", "caja"])
	_pierde(r)

## Se fue en el medio con la cuenta: lo mismo que caer, sin nada que salvar (lo de los bolsillos ya había salido al entrar).
static func abandonar() -> void:
	Profile.begin_batch()
	_pierde({"perdido": []})
	Profile.save()
	Profile.end_batch()
	Profile.changed.emit()

static func _pierde(r: Dictionary) -> void:
	for s in ["primary", "secondary"]:
		var e := str(Profile.equipped.get(s, ""))
		if e != "":
			_perder_arma(e, r)
		Profile.equipped[s] = ""
	for k in EQUIPO.LUGARES:
		var q = Profile.worn.get(k)
		if q is Dictionary and k != "belt":
			if not EQUIPO.es_fija(str(q.id)) and str(q.id) != "pack_1":
				r.perdido.append(str(Gear.def(str(q.id)).name))
			Profile.worn.erase(k)
	_minimo()

## Lo que queda en los contenedores al terminar: balas, curación y granadas siguen en su casilla; lo demás, al alijo.
static func _descargar(a, r: Dictionary, cuales: Array) -> void:
	for k in REJ.KINDS:
		var arr: Array = Profile.contents[k]
		for i in arr.size():
			arr[i] = null
	for k in cuales:
		var lay: Array = a.layout.get(k, [])
		for i in lay.size():
			var e = lay[i]
			if not (e is Dictionary):
				continue
			if tipo(str(e.id)) in ["cargador", "municion", "medico", "explosivo"] and i < (Profile.contents[k] as Array).size():
				Profile.contents[k][i] = {"id": str(e.id), "n": int(e.n), "r": int(e.get("r", 0))}
			else:
				_al_alijo(str(e.id), int(e.n), r)
	Profile.credits += int(r.cobro)

const BASICAS := ["m4a1", "m1911"]
static func _perder_arma(e: String, r: Dictionary) -> void:
	if not e in BASICAS:
		Profile.owned.erase(e)
	var puestas: Array = PZ.puestas(TIENDA.sin_carg(TIENDA.piezas(e)))
	if not e in BASICAS or not puestas.is_empty():
		r.perdido.append(str(Firearm.all_stats()[e].name))
	TIENDA.perder(e, puestas)

## Siempre se puede volver a entrar: dos armas, mochila chica y chaleco, cinturón y bolsa de entrada.
static func _minimo() -> void:
	for q in [["primary", "m4a1"], ["secondary", "m1911"]]:
		if str(Profile.equipped.get(q[0], "")) == "" or not Profile.owned.has(Profile.equipped[q[0]]):
			Profile.equipped[q[0]] = q[1]
		if not Profile.owned.has(q[1]):
			Profile.owned.append(q[1])
	for k in ["vest", "pack", "belt", "bolsa"]:
		if not (Profile.worn.get(k) is Dictionary):
			Profile.worn[k] = Gear.piece(k + "_1")
	REJ.al_dia()

# ------------------------------------------------------------------------------------------------ piezas en plena partida

## Monta una pieza de la mochila en un arma que lleva: queda de esa arma. La que estaba se guarda con el arma (no pasa a otra: cada arma lleva las suyas).
static func guardadas(w) -> Array:
	return w.get_meta("guardadas") if w != null and w.has_meta("guardadas") else []
static func _guardar_en(w, pieza: String) -> void:
	w.set_meta("guardadas", guardadas(w).filter(func(i): return i != pieza) + [pieza])
static func montar(a, lugar: String, pieza: String) -> String:
	var w: Firearm = a.weapons.get(lugar)
	var id := "pz_" + pieza
	var suya: bool = pieza in guardadas(w)
	if w == null or (not suya and a.inventory.count(id) < 1) or not PZ.le_va(w.id, pieza):
		return "Esa pieza no va en esta arma"
	var antes := PZ.de(w)
	var r := RI.natural(w.id, antes, pieza)                       # cada cosa a su riel (systems/actor/rieles.gd); si algo se tuvo que correr, lo dice
	if str(r.no) != "":
		return str(r.no)
	if suya:
		w.set_meta("guardadas", guardadas(w).filter(func(i): return i != pieza))
	else:
		a.inventory.remove(id, 1)
	var pz: Dictionary = r.pz
	if antes.has(str(PZ.ficha(pieza).s)):
		_guardar_en(w, str(antes[str(PZ.ficha(pieza).s)]))
	_sobran(a, w, antes, pz, str(antes.get(str(PZ.ficha(pieza).s), "")))
	_con_piezas(a, w, pz)
	return "%s: %s%s" % [str(w.stats.get("name", w.id)), PZ.nombre(pieza), ". " + str(r.aviso) if str(r.aviso) != "" else ""]
static func desmontar(a, lugar: String, l: String) -> String:
	var w: Firearm = a.weapons.get(lugar)
	if l == "carg":
		return ""                                                 # el cargador no es una pieza: incursion.gd › sacar_cargador
	if w == null or not PZ.de(w).has(l):
		return ""
	var antes := PZ.de(w)
	var id := str(antes[l])
	var pz := antes.duplicate()
	pz.erase(l)
	pz = PZ.limpias(w.id, pz)
	var suelta: bool = guardar(a, "pz_" + id, 1) == 0              # suelta en la mochila, para usarla en cualquier otra; si no entra, sigue con el arma
	if not suelta:
		_guardar_en(w, id)
	_sobran(a, w, antes, pz, id)
	_con_piezas(a, w, pz)
	return "Sacaste: %s%s" % [PZ.nombre(id), "" if suelta else " (queda con el arma: no hay lugar)"]
## Lo que con ese cambio ya no va (la segunda mira sin la de arriba, el láser chico sin su riel): queda suelto en la mochila o, si no entra, con el arma. `menos` = de la que ya se ocupó otro.
static func _sobran(a, w: Firearm, antes: Dictionary, pz: Dictionary, menos: String) -> void:
	for i in PZ.puestas(antes):
		if str(i) != menos and not i in PZ.puestas(pz) and guardar(a, "pz_" + str(i), 1) != 0:
			_guardar_en(w, str(i))
static func _con_piezas(a, w: Firearm, pz: Dictionary) -> void:
	PZ.poner(w, pz)
	REJ.acomodar(a)

static func valor(a, iniciales: Array) -> int:
	var v := 0
	for id in a.inventory.items:
		if tipo(str(id)) in ["componente", "especial", "moneda", "pieza", "equipo"]:
			v += int(REJ.def(str(id)).get("value", 0)) * int(a.inventory.items[id])
		elif str(id).begins_with("w_"):
			v += valor_arma(str(id)) * int(a.inventory.items[id])
	for s in a.weapons:
		if not (a.weapons[s] as Firearm).id in iniciales:
			v += valor_arma(PZ.id_arma(a.weapons[s].id, PZ.de(a.weapons[s])))
	return v
static func valor_arma(id: String) -> int:
	return int(float(Firearm.all_stats().get(id.substr(2).get_slice("+", 0), {}).get("price", 0)) * 0.4) + 60 + int(PZ.valor(PZ.de_id(id)) * 0.4)
