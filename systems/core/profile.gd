extends Node
## Perfil del jugador (autoload «Profile»): créditos, armas compradas y equipadas, munición por tipo y tipo elegido por arma. Se guarda en
## user://perfil.json. Es una capa local: más adelante `ProfileStore` puede sincronizarla con un servidor (sin credenciales inventadas).
## Reglas: la munición sólo se compra para un arma que ya se tiene; las armas y la munición se pagan con créditos (una sola moneda).

signal changed

const PATH := "user://perfil.json"
const START_CREDITS := 6000

var credits := START_CREDITS
var owned: Array = ["m1911", "m4a1"]
var equipped := {"primary": "m4a1", "secondary": "m1911"}
var ammo := {}                    ## "<calibre>_<tipo>" → cartuchos en el depósito
var selected := {}                ## arma → tipo de munición elegido
## ---- Depósito y equipo (estilo extracción): el depósito tiene celdas limitadas; el operador viste casco, chaleco, cinturón y
## mochila, y cada uno de esos (menos el casco) guarda objetos en sus espacios.
var stash_cap := 30
var gear: Array = []              ## piezas de equipo en el depósito (sin vestir): [{id, dur}]
var worn := {}                    ## tipo → pieza vestida {id, dur}
var contents := {"vest": [], "belt": [], "pack": []}   ## tipo → espacios (null o {id, n}); «ammo:<calibre>_<tipo>» es munición
var mag_lvl := {}                 ## arma → nivel de cargador (0–3): +20 % de capacidad por nivel
var supplies := {}                ## id de consumible/granada guardado en el depósito → cantidad
## Mercado: consumibles e inyecciones que se compran con los créditos de las extracciones. [id, categoría, precio]
const SHOP := [
	["inj_life", "Inyecciones", 120], ["inj_adrenaline", "Inyecciones", 90],
	["bandage", "Consumibles", 30], ["medkit", "Consumibles", 120], ["surgical_kit", "Consumibles", 280],
	["g_frag", "Granadas", 80], ["g_smoke", "Granadas", 50], ["g_stun", "Granadas", 60], ["g_incendiary", "Granadas", 90]]

func supply_price(id: String) -> int:
	for e in SHOP:
		if e[0] == id:
			return int(e[2])
	return 1 << 30
const MAG_PRICE := [0, 300, 700, 1400]
const STASH_STEP := 6
const STASH_UPGRADE_PRICE := 1200
const STASH_MAX := 54

func slots_of(kind: String) -> int:
	return Gear.slots_of(worn.get(kind))

func slots_total() -> int:
	return slots_of("vest") + slots_of("belt") + slots_of("pack")

func _fit_contents() -> void:
	for k in ["vest", "belt", "pack"]:
		var arr: Array = contents.get(k, [])
		arr.resize(slots_of(k))
		contents[k] = arr

## Celdas del depósito ocupadas: armas sin equipar, equipo sin vestir, apilados de consumibles y de munición.
func stash_used() -> int:
	var n := gear.size()
	for id in owned:
		if equipped.get("primary") != id and equipped.get("secondary") != id:
			n += 1
	for id in supplies:
		n += ceili(float(supplies[id]) / maxf(Carry.stack_of(str(id)), 1))
	for k in ammo:
		n += ceili(float(ammo[k]) / Carry.AMMO_STACK)
	return n

func stash_free() -> int:
	return stash_cap - stash_used()

## ¿Los contenedores (chaleco, cinturón, mochila) están vacíos? Se avisa antes de salir sin munición extra.
func carry_empty() -> bool:
	for k in ["vest", "belt", "pack"]:
		for e in contents.get(k, []):
			if e is Dictionary:
				return false
	return true

func buy_stash_space() -> bool:
	if stash_cap >= STASH_MAX or credits < STASH_UPGRADE_PRICE:
		return false
	credits -= STASH_UPGRADE_PRICE
	stash_cap += STASH_STEP
	save()
	changed.emit()
	return true

## Compra una pieza de equipo (va al depósito).
## Pide el nivel de jugador del equipo (Progression.gear_min_level) y paga el precio del día (con oferta si la tiene).
func can_buy_gear(id: String) -> bool:
	return Gear.is_gear(id) and Progression.level() >= Progression.gear_min_level(id) and credits >= Progression.gear_price(id) and stash_free() > 0

func buy_gear(id: String) -> bool:
	if not can_buy_gear(id):
		return false
	credits -= Progression.gear_price(id)
	gear.append(Gear.piece(id))
	save()
	changed.emit()
	return true

## Viste la pieza `idx` del depósito; la que llevaba vuelve al depósito junto con lo que guardaba. false si no entra.
func wear(idx: int) -> bool:
	if idx < 0 or idx >= gear.size():
		return false
	var p: Dictionary = gear[idx]
	var kind := str(Gear.def(str(p.id)).kind)
	var old = worn.get(kind)
	if kind != "helmet" and not _contents_to_stash(kind, true):
		return false
	gear.remove_at(idx)
	if old is Dictionary:
		gear.append(old)
	worn[kind] = p
	if kind != "helmet":
		_contents_to_stash(kind, false)
	_fit_contents()
	save()
	changed.emit()
	return true

## Se quita la pieza vestida de ese tipo y la deja en el depósito (con lo que guardaba).
func unwear(kind: String) -> bool:
	if not (worn.get(kind) is Dictionary) or stash_free() < 1:
		return false
	if kind != "helmet" and not _contents_to_stash(kind, true):
		return false
	gear.append(worn[kind])
	worn.erase(kind)
	if kind != "helmet":
		_contents_to_stash(kind, false)
	_fit_contents()
	save()
	changed.emit()
	return true

## Devuelve lo que guarda un contenedor al depósito (dry = sólo comprobar que entra; el depósito puede quedar justo).
func _contents_to_stash(kind: String, dry: bool) -> bool:
	var arr: Array = contents.get(kind, [])
	var need := 0
	for e in arr:
		if e is Dictionary:
			need += 1
	if dry:
		return need == 0 or stash_free() + 1 >= need           # +1: la pieza que se mueve libera o consume una celda
	for i in arr.size():
		if arr[i] is Dictionary:
			_stash_add(str(arr[i].id), int(arr[i].n))
			arr[i] = null
	return true

func _stash_add(id: String, n: int) -> void:
	if id.begins_with("ammo:"):
		var key := id.substr(5)
		ammo[key] = int(ammo.get(key, 0)) + n
	else:
		supplies[id] = int(supplies.get(id, 0)) + n

func _stash_have(id: String) -> int:
	return int(ammo.get(id.substr(5), 0)) if id.begins_with("ammo:") else int(supplies.get(id, 0))

func _stash_take(id: String, n: int) -> void:
	if id.begins_with("ammo:"):
		var key := id.substr(5)
		ammo[key] = int(ammo.get(key, 0)) - n
		if int(ammo[key]) <= 0:
			ammo.erase(key)
	else:
		supplies[id] = int(supplies.get(id, 0)) - n
		if int(supplies[id]) <= 0:
			supplies.erase(id)

static func stack_limit(id: String) -> int:
	return Carry.AMMO_STACK if id.begins_with("ammo:") else Carry.stack_of(id)

## Pasa del depósito a un espacio de un contenedor hasta `n` unidades (se limita al apilado). Devuelve cuántas pasaron.
func put(kind: String, slot: int, id: String, n: int) -> int:
	var arr: Array = contents.get(kind, [])
	if slot < 0 or slot >= arr.size():
		return 0
	var lim := stack_limit(id)
	var cur: Dictionary = arr[slot] if arr[slot] is Dictionary else {}
	if not cur.is_empty() and str(cur.id) != id:
		return 0
	var room := lim - int(cur.get("n", 0))
	var k := mini(mini(n, room), _stash_have(id))
	if k <= 0:
		return 0
	_stash_take(id, k)
	arr[slot] = {"id": id, "n": int(cur.get("n", 0)) + k}
	save()
	changed.emit()
	return k

## Reparte `n` unidades en espacios libres o a medio llenar de los contenedores, en el orden dado. Devuelve cuántas entraron.
func put_auto(id: String, n: int, order: Array) -> int:
	var done := 0
	for kind in order:
		var arr: Array = contents.get(kind, [])
		for pass_ in 2:                                   # primero completar apilados, después espacios vacíos
			for i in arr.size():
				var e = arr[i]
				if (pass_ == 0 and e is Dictionary and str(e.id) == id) or (pass_ == 1 and e == null):
					done += put(str(kind), i, id, n - done)
					if done >= n:
						return done
	return done

## Saca un espacio de un contenedor y lo devuelve al depósito.
func take(kind: String, slot: int) -> bool:
	var arr: Array = contents.get(kind, [])
	if slot < 0 or slot >= arr.size() or not (arr[slot] is Dictionary):
		return false
	_stash_add(str(arr[slot].id), int(arr[slot].n))
	arr[slot] = null
	save()
	changed.emit()
	return true

## Mueve (o une) el contenido de un espacio a otro espacio de contenedor.
func move_slot(ka: String, ia: int, kb: String, ib: int) -> bool:
	var A: Array = contents.get(ka, [])
	var B: Array = contents.get(kb, [])
	if ia < 0 or ia >= A.size() or ib < 0 or ib >= B.size() or (ka == kb and ia == ib) or not (A[ia] is Dictionary):
		return false
	var a: Dictionary = A[ia]
	if B[ib] is Dictionary and str(B[ib].id) == str(a.id):
		var lim := stack_limit(str(a.id))
		var k := mini(int(a.n), lim - int(B[ib].n))
		if k <= 0:
			return false
		B[ib].n = int(B[ib].n) + k
		a.n = int(a.n) - k
		if int(a.n) <= 0:
			A[ia] = null
	else:
		var tmp = B[ib]
		B[ib] = a
		A[ia] = tmp
	save()
	changed.emit()
	return true

## Llena los contenedores con lo razonable: 5 cargadores del tipo elegido de cada arma, vendas, botiquín, inyecciones y granadas.
func auto_fill() -> void:
	for slot in ["primary", "secondary"]:
		var wid := str(equipped.get(slot, ""))
		if wid == "":
			continue
		var t := ammo_type(wid)
		var key := Ammo.item_id(wid, t)
		var want := int(Firearm.all_stats()[wid].mag * (1.0 + 0.2 * mag_level(wid))) * (8 if Ammo.is_shotgun(wid) else 5)
		put_auto("ammo:" + key, mini(want, int(ammo.get(key, 0))), ["vest", "pack", "belt"])
	for id in ["inj_life", "bandage", "medkit", "inj_adrenaline", "surgical_kit"]:
		put_auto(id, mini(int(supplies.get(id, 0)), 2 if id != "bandage" else 3), ["belt", "vest", "pack"])
	for id in ["g_frag", "g_smoke", "g_stun", "g_incendiary"]:
		put_auto(id, mini(int(supplies.get(id, 0)), 2), ["belt", "vest", "pack"])

## Al empezar la partida lo que hay en los contenedores sale con el operador (munición al arma que corresponde).
var _carry_ammo := {}
func deploy(actor: Actor) -> void:
	_carry_ammo.clear()
	for kind in ["vest", "belt", "pack"]:
		var arr: Array = contents.get(kind, [])
		for i in arr.size():
			if not (arr[i] is Dictionary):
				continue
			var id := str(arr[i].id)
			var n := int(arr[i].n)
			if id.begins_with("ammo:"):
				_carry_ammo[id.substr(5)] = int(_carry_ammo.get(id.substr(5), 0)) + n
			else:
				Inventory.apply_pickup(actor, id, n)
			arr[i] = null
	for k in ["helmet", "vest"]:
		if worn.get(k) is Dictionary:
			actor.armor[k] = worn[k]            # la misma pieza: su vida útil baja con los golpes
	save()

## Fin de partida: lo que sobró vuelve al depósito (munición de las armas, consumibles, granadas y lo que quedó sin cargar).
func undeploy(actor: Actor) -> void:
	for k in _carry_ammo:
		ammo[k] = int(ammo.get(k, 0)) + int(_carry_ammo[k])
	_carry_ammo.clear()
	for e in SHOP:
		var id := str(e[0])
		if str(Inventory.def(id).get("type", "")) == "explosivo":
			var g := str(Inventory.def(id).grenade)
			var left := int(actor.grenades.get(g, 0))
			if left > 0:
				supplies[id] = int(supplies.get(id, 0)) + left
				actor.grenades[g] = 0
		else:
			var n := actor.inventory.count(id)
			if actor.charge.has(id) and n > 0:
				n -= 1                           # la unidad empezada (venda o botiquín a medio usar) no vuelve entera al depósito: se da por gastada
			if n > 0:
				supplies[id] = int(supplies.get(id, 0)) + n
				actor.inventory.remove(id, n)
	save()

## Lo encontrado en la partida que se conserva: armas (en la mano, en la espalda o pistolas de repuesto de la mochila) pasan al depósito si
## hay lugar; si no hay, las armas se venden. Se llama al extraer, antes de contar el botín.
## Las armas que ya se tenían no se pierden: se cobran como «arma usada» (economy.json → found_weapon.duplicate_rate). Las armas con las que
## salió el jugador (las equipadas) no cuentan como encontradas. Devuelve {kept: [ids al depósito], sold: [ids cobrados], cr: créditos}.
func keep_found_weapons(actor: Actor) -> Dictionary:
	var rep := {"kept": [], "sold": [], "cr": 0}
	var found: Array = []
	var mine := {}
	for slot in ["primary", "secondary"]:
		var e := str(equipped.get(slot, ""))
		if e != "":
			mine[e] = int(mine.get(e, 0)) + 1
	for slot in actor.weapons:
		var wid := (actor.weapons[slot] as Firearm).id
		if int(mine.get(wid, 0)) > 0:
			mine[wid] = int(mine[wid]) - 1          # la que trajo de casa
			continue
		found.append(wid)
	for id in actor.inventory.items.keys():
		if str(id).begins_with("w_") and str(Inventory.def(str(id)).get("type", "")) == "arma":
			for i in actor.inventory.count(str(id)):
				found.append(str(Inventory.def(str(id)).weapon))
			actor.inventory.remove(str(id), actor.inventory.count(str(id)))     # se resuelve abajo (depósito o cobro); antes, sin lugar, se cobraba dos veces
	for wid in found:
		if not Firearm.all_stats().has(wid):
			continue
		var v := 0
		if owned.has(wid):
			v = int(weapon_price(wid) * float(Progression.cfg("found_weapon").get("duplicate_rate", 0.25)))
		elif stash_free() >= 1:
			owned.append(wid)
			rep.kept.append(wid)
			continue
		else:
			v = int(weapon_price(wid) * 0.4)
		credits += v
		rep.cr = int(rep.cr) + v
		rep.sold.append(wid)
	save()
	return rep

## Valor de venta de algo del depósito ({t, id, n, idx}): armas y equipo 40 %, consumibles y munición 50 %.
func sell_value(e: Dictionary) -> int:
	match str(e.t):
		"weapon":
			return int(weapon_price(str(e.id)) * 0.4)
		"gear":
			return int(float(Gear.def(str(e.id)).price) * 0.4)
		"supply":
			var id := str(e.id)
			if id.begins_with("ammo:"):
				var it: Dictionary = Ammo.data().items.get(id.substr(5), {})
				return int(float(it.get("price", 0)) / maxf(float(it.get("box", 1)), 1.0) * 0.5 * float(e.n))
			return int(float(supply_price(id)) * 0.5 * float(e.n))
	return 0

func sell(e: Dictionary) -> int:
	var v := sell_value(e)
	match str(e.t):
		"weapon":
			var id := str(e.id)
			if id == str(equipped.get("primary")) or id == str(equipped.get("secondary")):
				return -1                              # lo equipado no se vende (se desequipa antes)
			owned.erase(id)
		"gear":
			var idx := int(e.idx)
			if idx < 0 or idx >= gear.size():
				return -1
			gear.remove_at(idx)
		"supply":
			var sid := str(e.id)
			if _stash_have(sid) < int(e.n):
				return -1
			_stash_take(sid, int(e.n))
		_:
			return -1
	credits += v
	save()
	changed.emit()
	return v

func mag_level(weapon_id: String) -> int:
	return int(mag_lvl.get(weapon_id, 0))

func buy_mag(weapon_id: String) -> bool:
	var lv := mag_level(weapon_id)
	if not has_weapon(weapon_id) or lv >= 3 or credits < int(MAG_PRICE[lv + 1]):
		return false
	credits -= int(MAG_PRICE[lv + 1])
	mag_lvl[weapon_id] = lv + 1
	save()
	changed.emit()
	return true

func buy_supply(id: String) -> bool:
	var pr := Progression.supply_price(id)          # precio del día (oferta)
	var st := Carry.stack_of(id)
	var needs_cell := int(supplies.get(id, 0)) % maxi(st, 1) == 0
	if credits < pr or (needs_cell and stash_free() < 1):
		return false
	credits -= pr
	supplies[id] = int(supplies.get(id, 0)) + 1
	save()
	changed.emit()
	return true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_profile()

func reset() -> void:
	credits = START_CREDITS
	owned = ["m1911", "m4a1"]
	equipped = {"primary": "m4a1", "secondary": "m1911"}
	ammo = {"45acp_std": 96, "556_std": 180}
	selected = {}
	supplies = {}
	stash_cap = 30
	gear = []
	worn = {"vest": Gear.piece("vest_1"), "belt": Gear.piece("belt_1"), "pack": Gear.piece("pack_1")}
	contents = {"vest": [], "belt": [], "pack": []}
	_fit_contents()
	mag_lvl = {}
	supplies = {"bandage": 3, "inj_life": 1}
	raids = 0
	extractions = 0
	raid = {}
	xp = 0
	history = []
	contracts = {}
	kit_t = 0
	premium = []
	auto_fill()                                  # la primera partida sale con munición y vendas en los contenedores
	save()
	changed.emit()

func has_weapon(id: String) -> bool:
	return owned.has(id)

func weapon_price(id: String) -> int:
	return int(Firearm.all_stats()[id].get("price", 0))

func can_buy_weapon(id: String) -> bool:
	return not has_weapon(id) and credits >= weapon_price(id) and stash_free() > 0

func buy_weapon(id: String) -> bool:
	if not can_buy_weapon(id):
		return false
	credits -= weapon_price(id)
	owned.append(id)
	save()
	changed.emit()
	return true

func slot_for(id: String) -> String:
	return "secondary" if str(Firearm.all_stats()[id].get("hold", "rifle")) == "pistol" else "primary"

## Deja libre el puesto de arma (el arma vuelve al depósito si hay lugar).
func unequip(slot: String) -> bool:
	if str(equipped.get(slot, "")) == "" or stash_free() < 1:
		return false
	equipped[slot] = ""
	save()
	changed.emit()
	return true

func equip(id: String) -> void:
	if not has_weapon(id):
		return
	equipped[slot_for(id)] = id
	save()
	changed.emit()

func ammo_type(weapon_id: String) -> String:
	return str(selected.get(weapon_id, "std"))

func select_ammo(weapon_id: String, type: String) -> void:
	selected[weapon_id] = type
	save()
	changed.emit()

func rounds(weapon_id: String, type: String) -> int:
	return int(ammo.get(Ammo.item_id(weapon_id, type), 0))

## ¿Se puede comprar esa munición para esa arma? (hay que tener el arma y alcanzar los créditos)
func can_buy_ammo(weapon_id: String, type: String) -> bool:
	if not has_weapon(weapon_id) or credits < int(Ammo.item(weapon_id, type).get("price", 1 << 30)):
		return false
	# la caja ocupa celdas del depósito (100 cartuchos por celda)
	var it := Ammo.item(weapon_id, type)
	var cur := int(ammo.get(Ammo.item_id(weapon_id, type), 0))
	var extra := ceili(float(cur + int(it.get("box", 0))) / Carry.AMMO_STACK) - ceili(float(cur) / Carry.AMMO_STACK)
	return extra <= stash_free()

func buy_ammo(weapon_id: String, type: String) -> bool:
	if not can_buy_ammo(weapon_id, type):
		return false
	var it := Ammo.item(weapon_id, type)
	credits -= int(it.price)
	var key := Ammo.item_id(weapon_id, type)
	ammo[key] = int(ammo.get(key, 0)) + int(it.box)
	save()
	changed.emit()
	return true

func add_rounds(weapon_id: String, type: String, n: int) -> void:
	var key := Ammo.item_id(weapon_id, type)
	ammo[key] = maxi(int(ammo.get(key, 0)) + n, 0)

func add_credits(n: int) -> void:
	credits = maxi(credits + n, 0)
	save()
	changed.emit()

var specialty := "radar"            ## especialidad elegida (ver Specialty)

var cloud_rev := 0                ## última revisión de la partida guardada en la nube que este dispositivo conoce
signal saved                       ## cada vez que se guarda en disco (el cliente en línea programa la subida)

## Todo lo que se guarda (disco y nube).
func to_dict() -> Dictionary:
	return {"credits": credits, "owned": owned, "equipped": equipped, "ammo": ammo, "selected": selected, "specialty": specialty,
		"supplies": supplies, "stash_cap": stash_cap, "gear": gear, "worn": worn, "contents": contents, "mag": mag_lvl,
		"raids": raids, "extractions": extractions, "raid": raid, "xp": xp, "history": history, "contracts": contracts, "kit_t": kit_t,
		"premium": premium}

## Estadísticas para el nivel de los rivales (ver BotLevel) y registro de la partida en curso.
var xp := 0                        ## experiencia (nivel: Progression.level_info)
var history: Array = []            ## últimas partidas para la destreza: [{m, r, k, ok}]
var contracts := {}                ## contratos del día {day, list}
var kit_t := 0                     ## última vez que se dio el kit de reposición (unix)
var premium: Array = []            ## compras con dinero real (cosméticos / campaña); hoy vacío: falta la facturación
var raids := 0                     ## partidas terminadas (cualquier resultado)
var extractions := 0               ## extracciones logradas
var raid := {}                     ## partida abierta: {id, t, map}. Si al abrir el juego sigue acá, la partida se cortó (ver recover_raid)
var recovered := {}                ## aviso para el menú: la partida anterior se cortó {map, t}
var _batch := 0
var _dirty := false

## Agrupa varios cambios en UN solo guardado (si el juego se cierra en el medio no queda a medias).
func begin_batch() -> void:
	_batch += 1

func end_batch() -> void:
	_batch = maxi(_batch - 1, 0)
	if _batch == 0 and _dirty:
		save()

func save() -> void:
	if _batch > 0:
		_dirty = true
		return
	_dirty = false
	var d := to_dict()
	d["cloud_rev"] = cloud_rev
	write_file(d)
	saved.emit()

## Escritura atómica: se escribe un archivo temporal completo y recién después reemplaza al bueno (queda una copia .bak).
## Si el juego se cierra o se corta la luz a mitad de escritura, el perfil anterior sigue intacto.
func write_file(d: Dictionary) -> void:
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d, "\t"))
	f.flush()
	f.close()
	if FileAccess.file_exists(PATH):
		DirAccess.copy_absolute(PATH, PATH + ".bak")
	DirAccess.rename_absolute(tmp, PATH)

## Abre una partida (al salir al mapa): queda anotada en disco ANTES de que el jugador toque nada.
func begin_raid(map_id: String) -> void:
	raid = {"id": "%d-%d" % [Time.get_unix_time_from_system(), randi() % 100000], "t": int(Time.get_unix_time_from_system()), "map": map_id}
	save()

## Cierra la partida abierta (se llama UNA vez por partida, con cualquier resultado). Devuelve el id (para el parte al servidor).
func end_raid(result: String) -> String:
	var id := str(raid.get("id", ""))
	if raid.is_empty():
		return id
	raid = {}
	raids += 1
	if result == "extraido":
		extractions += 1
	save()
	return id

## Al abrir el juego: si quedó una partida abierta es que se cortó (cierre, batería, llamada, caída). Lo que se llevaba ya salió del
## depósito al empezar, así que se pierde igual que si hubieran matado al jugador: no se devuelve nada (si se devolviera, cerrar el juego
## al morir sería una trampa para no perder el equipo). Cuenta como abandono.
func recover_raid() -> Dictionary:
	if raid.is_empty():
		return {}
	var r := raid.duplicate()
	raid = {}
	raids += 1
	recovered = r
	save()
	return r

## Aplica un diccionario guardado (disco o nube), validando lo que cambió entre versiones del juego.
func from_dict(d: Dictionary) -> void:
	credits = int(d.get("credits", START_CREDITS))
	owned = (d.get("owned", ["m1911", "m4a1"]) as Array).filter(func(x): return Firearm.all_stats().has(str(x)))
	equipped = d.get("equipped", equipped)
	ammo = d.get("ammo", {})
	selected = d.get("selected", {})
	supplies = d.get("supplies", {})
	stash_cap = int(d.get("stash_cap", 30))
	gear = (d.get("gear", []) as Array).filter(func(x): return x is Dictionary and Gear.is_gear(str(x.get("id", ""))))
	worn = d.get("worn", {})
	if worn.is_empty():      # perfiles anteriores: equipo básico
		worn = {"vest": Gear.piece("vest_1"), "belt": Gear.piece("belt_1"), "pack": Gear.piece("pack_1")}
	contents = d.get("contents", {"vest": [], "belt": [], "pack": []})
	mag_lvl = d.get("mag", {})
	raids = int(d.get("raids", 0))
	extractions = int(d.get("extractions", 0))
	raid = d.get("raid", {}) if d.get("raid", {}) is Dictionary else {}
	xp = int(d.get("xp", 0))
	history = d.get("history", []) if d.get("history", []) is Array else []
	contracts = d.get("contracts", {}) if d.get("contracts", {}) is Dictionary else {}
	kit_t = int(d.get("kit_t", 0))
	premium = d.get("premium", []) if d.get("premium", []) is Array else []
	_fit_contents()
	specialty = str(d.get("specialty", "radar"))
	if not Specialty.DEFS.has(specialty):
		specialty = "radar"
	for slot in ["primary", "secondary"]:
		if str(equipped.get(slot, "x")) == "":
			continue
		if not Firearm.all_stats().has(str(equipped.get(slot, ""))) or not owned.has(equipped.get(slot, "")):
			equipped[slot] = "m4a1" if slot == "primary" else "m1911"
	if not owned.has("m1911"):
		owned.append("m1911")
	if not owned.has("m4a1"):
		owned.append("m4a1")

func load_profile() -> void:
	for path in [PATH, PATH + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary:
			from_dict(d)
			cloud_rev = int(d.get("cloud_rev", 0))
			return
	reset()

## Carga un arma de la partida con lo que hay en el depósito: hasta 5 cargadores por tipo salen con el jugador.
func load_weapon(w: Firearm, actor: Actor = null) -> void:
	if w == null:
		return
	w.mag_mult = 1.0 + 0.2 * mag_level(w.id)
	w.mag = w.mag_cap()
	var id := w.id
	var per_mag := w.mag_cap()
	w.reserves.clear()
	w.reserve = 0
	w.ammo_type = "__ninguno"                 # (set_ammo guarda lo anterior en reserves[ammo_type]: con «std» pisaba lo recién cargado con 0)
	var first := ""
	var slots_left := Carry.free_slots(actor) if actor != null else 99
	for t in Ammo.TYPE_ORDER:
		var carry: int = mini(int(_carry_ammo.get(Ammo.item_id(id, t), 0)), per_mag * (8 if Ammo.is_shotgun(id) else 5))
		carry = mini(carry, slots_left * Carry.AMMO_STACK)      # la munición ocupa espacios (100 por apilado)
		slots_left -= ceili(float(carry) / Carry.AMMO_STACK)
		if carry > 0:
			w.reserves[t] = carry
			_carry_ammo[Ammo.item_id(id, t)] = int(_carry_ammo.get(Ammo.item_id(id, t), 0)) - carry
			if first == "":
				first = t
	var want := ammo_type(id)
	w.set_ammo(want if w.reserves.has(want) else (first if first != "" else "std"))
	w.reserves.erase("__ninguno")
	save()

## Al extraer, lo que sobró vuelve al depósito (si se muere, se pierde).
func store_weapon(w: Firearm) -> void:
	if w == null:
		return
	w.reserves[w.ammo_type] = w.reserve              # (el cargador que sale puesto es gratis: no vuelve al depósito, si no se fabricaría munición)
	for t in w.reserves:
		add_rounds(w.id, str(t), int(w.reserves[t]))
	w.reserves.clear()
	save()
