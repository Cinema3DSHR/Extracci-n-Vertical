extends RefCounted
## LO QUE LLEVÁS ENCIMA durante la incursión, con las reglas de la rejilla (systems/inventory/rejilla.gd): entrar con lo preparado, levantar, tirar, cambiar armas y
## equipo, montar piezas, y qué pasa con cada cosa al extraer o al caer. Lo real vive en el operador (inventario, granadas, reservas de cada arma); `a.layout` dice
## en qué casilla está. Las balas sin arma propia van en el inventario como «ammo:<calibre>_<tipo>»; un arma con piezas, «w_ak47+mira_holo»; el equipo guardado,
## «eq_vest_3@52» (52 = vida útil que le queda). Sin class_name (paquete de código).

const REJ := preload("res://systems/inventory/rejilla.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const PZ := preload("res://systems/actor/piezas.gd")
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

## Todas las balas de un calibre las comparte lo que tengas en la mano: se pasan solas a la reserva del arma que las usa.
static func repartir(a) -> void:
	var tot := {}
	for id in a.inventory.items.keys():
		if str(id).begins_with("ammo:"):
			tot[str(id).substr(5)] = int(a.inventory.items[id])
	var ws := []
	for s in a.weapons:
		var w: Firearm = a.weapons[s]
		ws.append([0 if s == a.current else (1 if s == "primary" else (2 if s == "back" else 3)), w])
		w.reserves[w.ammo_type] = w.reserve
		for t in w.reserves.keys():
			if int(w.reserves[t]) > 0:
				var k := Ammo.item_id(w.id, str(t))
				tot[k] = int(tot.get(k, 0)) + int(w.reserves[t])
			w.reserves.erase(t)
		w.reserve = 0
	ws.sort_custom(func(x, y): return x[0] < y[0])
	for q in ws:
		var w: Firearm = q[1]
		var cal := Ammo.item_id(w.id, "std").trim_suffix("_std")
		for t in Ammo.TYPE_ORDER:
			var k := "%s_%s" % [cal, t]
			if int(tot.get(k, 0)) > 0:
				w.reserves[t] = tot[k]
				tot.erase(k)
		w.reserve = int(w.reserves.get(w.ammo_type, 0))
	for id in a.inventory.items.keys():
		if str(id).begins_with("ammo:"):
			a.inventory.items.erase(id)
	for k in tot:
		if int(tot[k]) > 0:
			a.inventory.items["ammo:" + str(k)] = int(tot[k])

static func sacar_balas(a, clave: String, n: int) -> void:
	var id := "ammo:" + clave
	var q := mini(n, a.inventory.count(id))
	if q > 0:
		a.inventory.remove(id, q)
	Carry._remove_ammo(a, clave, n - q)

# ------------------------------------------------------------------------------------------------ poner y sacar

static func _sumar(a, id: String, n: int) -> void:
	var d := REJ.def(id)
	match tipo(id):
		"explosivo": a.grenades[str(d.grenade)] = int(a.grenades.get(str(d.grenade), 0)) + n
		"mina": a.mines += n
		_: a.inventory.add(id, n)
static func _restar(a, id: String, n: int) -> void:
	if id.begins_with("ammo:"):
		sacar_balas(a, id.substr(5), n)
		return
	var d := REJ.def(id)
	match tipo(id):
		"explosivo": a.grenades[str(d.grenade)] = maxi(int(a.grenades.get(str(d.grenade), 0)) - n, 0)
		"mina": a.mines = maxi(a.mines - n, 0)
		_: a.inventory.remove(id, mini(n, a.inventory.count(id)))

## Levanta algo que no se viste ni se empuña. Devuelve cuántas unidades NO entraron.
static func guardar(a, id: String, n: int) -> int:
	var por := 1
	if id.begins_with("ammo_"):
		var b := balas_de(id)
		id = b[0]
		por = b[1]
	var q := REJ.entran(a, id, n * por)
	if q <= 0:
		return n
	_sumar(a, id, q)
	if id.begins_with("ammo:"):
		repartir(a)
	REJ.acomodar(a)
	return ceili(float(n * por - q) / por)

## Las que descargaste al soltarlas: si las volvés a levantar vienen vacías (las encontradas traen el cargador puesto).
static var _vacias := {}

## Un arma con piezas para empuñar en `lugar`; devuelve el id de la que estaba («» si no había).
static func empunar(a, lugar: String, id: String) -> String:
	var vieja := soltar(a, lugar)
	var wid := id.substr(2).get_slice("+", 0)
	var w: Firearm = a.give_weapon(lugar, wid)
	PZ.poner(w, PZ.de_id(id))
	w.mag_mult = 1.0
	w.mag = w.mag_cap()
	if int(_vacias.get(id, 0)) > 0:
		_vacias[id] = int(_vacias[id]) - 1
		w.mag = 0
	w.reserves.clear()
	w.reserve = 0
	repartir(a)
	if w.reserve <= 0:                                         # carga el tipo de bala que haya
		for t in ["ap", "in", "tr", "std", "fl", "hp"]:
			if int(w.reserves.get(t, 0)) > 0:
				w.set_ammo(t)
				PZ.al_dia(w)
				break
	a.equip(lugar)
	return vieja

## Deja de llevar el arma de ese lugar (sus balas, también las del cargador, quedan con vos). Devuelve su id con piezas.
static func soltar(a, lugar: String) -> String:
	if not a.weapons.has(lugar):
		return ""
	var w: Firearm = a.weapons[lugar]
	var id := PZ.id_arma(w.id, PZ.de(w))
	w.reserves[w.ammo_type] = w.reserve
	for t in w.reserves:                                       # las balas quedan con vos
		if int(w.reserves[t]) > 0:
			a.inventory.add("ammo:" + Ammo.item_id(w.id, str(t)), int(w.reserves[t]))
	var carga := [Ammo.item_id(w.id, w.ammo_type), w.mag]
	a.weapons.erase(lugar)
	w.queue_free()
	if a.current == lugar:
		a.current = "fists"
		for s in ["primary", "back", "secondary"]:
			if a.weapons.has(s):
				a.equip(s)
				break
	repartir(a)
	REJ.acomodar(a)
	var q := REJ.entran(a, "ammo:" + str(carga[0]), int(carga[1]))
	if q > 0:
		a.inventory.add("ammo:" + str(carga[0]), q)
		repartir(a)
		REJ.acomodar(a)
	_vacias[id] = int(_vacias.get(id, 0)) + 1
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

static func id_equipo(g: String, dur: float) -> String:
	var id := "eq_%s@%d" % [g, int(dur)]
	if not Inventory.defs().has(id):
		var df: Dictionary = Inventory.defs()["eq_" + g].duplicate()
		df.value = TIENDA.vale({"t": "gear", "id": g, "dur": dur})
		Inventory.defs()[id] = df
	return id
## [pieza de equipo, vida útil] de «eq_vest_3@52» o de una entrada [«eq_vest_3», 1, 52].
static func pieza_de(id: String, dur := -1.0) -> Dictionary:
	var g := id.substr(3).get_slice("@", 0)
	var p := Gear.piece(g)
	if "@" in id:
		p.dur = float(id.get_slice("@", 1))
	elif dur >= 0.0:
		p.dur = dur
	return p

## Se pone la pieza; devuelve la que tenía (o null) y, en `fuera`, lo que ya no entra {id: n}.
static func vestir(a, p: Dictionary, fuera: Dictionary) -> Variant:
	var k := str(Gear.def(str(p.id)).kind)
	var vieja = Profile.worn.get(k)
	Profile.worn[k] = p
	if not k in ["pack", "belt"]:
		a.armor[k] = p
	if k in REJ.KINDS:                                         # contenedor nuevo: se reacomoda todo lo suyo
		var arr := []
		arr.resize(REJ.casillas(k))
		a.layout[k] = arr
	var f := REJ.acomodar(a)
	for id in f:
		fuera[id] = f[id]
		_restar(a, str(id), int(f[id]))
	EQUIPO.vestir(a, EQUIPO.de_perfil())
	return vieja

## ¿Entraría todo si se cambia ese contenedor por otro?
static func entra_todo_con(a, p: Dictionary) -> bool:
	var k := str(Gear.def(str(p.id)).kind)
	if not k in REJ.KINDS:
		return true
	var v = Profile.worn.get(k)
	var lay: Dictionary = a.layout.duplicate(true)
	Profile.worn[k] = p
	var arr := []
	arr.resize(REJ.casillas(k))
	a.layout[k] = arr
	var ok := REJ.acomodar(a).is_empty()
	if v == null:
		Profile.worn.erase(k)
	else:
		Profile.worn[k] = v
	a.layout = lay
	return ok

# ------------------------------------------------------------------------------------------------ entrar

## Sale con lo que estaba en los contenedores, en las mismas casillas, y con sus armas y piezas.
static func desplegar(a) -> void:
	_vacias.clear()
	REJ.al_dia()
	var lay := {}
	for k in REJ.KINDS:
		lay[k] = (Profile.contents[k] as Array).duplicate(true)
		for i in lay[k].size():
			Profile.contents[k][i] = null
	a.layout = lay
	a.inventory.items.clear()
	a.grenades.clear()
	a.mines = 0
	for s in a.weapons:
		(a.weapons[s] as Firearm).reserves.clear()
		(a.weapons[s] as Firearm).reserve = 0
	for k in lay:
		for e in lay[k]:
			if e is Dictionary:
				_sumar(a, str(e.id), int(e.n))
	for s in a.weapons:
		var w: Firearm = a.weapons[s]
		w.mag_mult = 1.0 + 0.2 * Profile.mag_level(w.id)
		w.set_ammo("std")
	repartir(a)
	for s in a.weapons:
		var w: Firearm = a.weapons[s]
		var q := Profile.ammo_type(w.id)
		for t in [q, "std", "tr", "hp", "fl", "in", "ap"]:
			if int(w.reserves.get(t, 0)) > 0:
				w.set_ammo(t)
				break
		PZ.al_dia(w)
		w.mag = w.mag_cap()
		if w.reserve <= 0:                                     # sin balas compradas: dos cargadores de cortesía
			w.reserves["std"] = w.mag_cap() * 2
			w.reserve = w.mag_cap() * 2
	for k in PROTE.KINDS:
		if Profile.worn.get(k) is Dictionary:
			a.armor[k] = Profile.worn[k]
	REJ.acomodar(a)
	Profile.save()

# ------------------------------------------------------------------------------------------------ volver

## Un arma traída: tuya si no la tenías (con sus piezas); si ya la tenías, se cobra y las piezas que te faltaban quedan para la tuya (las repetidas también se cobran).
static func _arma_a_casa(id: String, r: Dictionary) -> void:
	var wid := id.substr(2).get_slice("+", 0)
	var pz := PZ.de_id(id)
	if not Profile.owned.has(wid):
		Profile.owned.append(wid)
		TIENDA._fijar(wid, pz)
		r.armas.append(str(Firearm.all_stats()[wid].name))
		return
	var v := int(Profile.weapon_price(wid) * 0.4)
	for l in pz:
		if not TIENDA.es_de(wid, str(pz[l])):
			v += int(int(PZ.ficha(str(pz[l])).precio) * 0.4)
	r.cobro += v
	r.vendidas.append(str(Firearm.all_stats()[wid].name))

static func _al_alijo(id: String, n: int, r: Dictionary) -> void:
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
			for i in guardadas(w):
				TIENDA.es_de(w.id, str(i))
		else:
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
	for s in ["primary", "secondary"]:
		var e := str(Profile.equipped.get(s, ""))
		if e != "":
			_perder_arma(e, r)
		Profile.equipped[s] = ""
	for k in PROTE.KINDS + ["pack"]:
		var q = Profile.worn.get(k)
		if q is Dictionary:
			if int(Gear.def(str(q.id)).lvl) > 1 or not k in ["vest", "pack"]:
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
			if tipo(str(e.id)) in ["municion", "medico", "explosivo", "mina"] and i < (Profile.contents[k] as Array).size():
				Profile.contents[k][i] = {"id": str(e.id), "n": int(e.n), "r": int(e.get("r", 0))}
			else:
				_al_alijo(str(e.id), int(e.n), r)
	Profile.credits += int(r.cobro)

const BASICAS := ["m4a1", "m1911"]
static func _perder_arma(e: String, r: Dictionary) -> void:
	if not e in BASICAS:
		Profile.owned.erase(e)
	var puestas: Array = TIENDA.piezas(e).values()
	if not e in BASICAS or not puestas.is_empty():
		r.perdido.append(str(Firearm.all_stats()[e].name))
	TIENDA.perder(e, puestas)

## Siempre se puede volver a entrar: dos armas, chaleco, mochila y cinturón básicos.
static func _minimo() -> void:
	for q in [["primary", "m4a1"], ["secondary", "m1911"]]:
		if str(Profile.equipped.get(q[0], "")) == "" or not Profile.owned.has(Profile.equipped[q[0]]):
			Profile.equipped[q[0]] = q[1]
		if not Profile.owned.has(q[1]):
			Profile.owned.append(q[1])
	for k in ["vest", "pack", "belt"]:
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
	if w == null or (not suya and a.inventory.count(id) < 1) or not PZ.admite(w.id, pieza):
		return "Esa pieza no va en esta arma"
	var pz := PZ.de(w).duplicate()
	var l := str(PZ.ficha(pieza).s)
	if suya:
		w.set_meta("guardadas", guardadas(w).filter(func(i): return i != pieza))
	else:
		a.inventory.remove(id, 1)
	if pz.has(l) and str(pz[l]) != pieza:
		_guardar_en(w, str(pz[l]))
	pz[l] = pieza
	_con_piezas(a, w, pz)
	return "%s: %s" % [str(w.stats.get("name", w.id)), PZ.nombre(pieza)]
static func desmontar(a, lugar: String, l: String) -> String:
	var w: Firearm = a.weapons.get(lugar)
	if w == null or not PZ.de(w).has(l):
		return ""
	var pz := PZ.de(w).duplicate()
	var id := str(pz[l])
	pz.erase(l)
	_guardar_en(w, id)
	_con_piezas(a, w, pz)
	return "Sacaste: %s (queda con el arma)" % PZ.nombre(id)
static func _con_piezas(a, w: Firearm, pz: Dictionary) -> void:
	var sobra := PZ.poner(w, pz)
	if sobra > 0:
		w.reserve += sobra
		w.reserves[w.ammo_type] = w.reserve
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
