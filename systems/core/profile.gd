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
## Equipo de carga: niveles de mochila (1–4), chaleco (1–3) y cinturón (1–3). Cada uno suma espacios (ver Carry).
var pack_lvl := 1
var vest_lvl := 1
var belt_lvl := 1
var mag_lvl := {}                 ## arma → nivel de cargador (0–3): +20 % de capacidad por nivel
var plan := {}                    ## id → cantidad que se lleva a la partida (si falta, se lleva todo lo que entre)
const PACK_SLOTS := [0, 6, 9, 12, 16]
const VEST_SLOTS := [0, 3, 5, 7]
const BELT_SLOTS := [0, 2, 3, 4]
## Mejoras de equipo en el Mercado: id → [precio]. Se compran en orden (nivel anterior primero).
const GEAR := {"pack_2": 600, "pack_3": 1500, "pack_4": 3500, "vest_2": 500, "vest_3": 1400, "belt_2": 400, "belt_3": 1100}
const MAG_PRICE := [0, 300, 700, 1400]

func slots_total() -> int:
	return int(PACK_SLOTS[pack_lvl]) + int(VEST_SLOTS[vest_lvl]) + int(BELT_SLOTS[belt_lvl])

func gear_level(kind: String) -> int:
	return {"pack": pack_lvl, "vest": vest_lvl, "belt": belt_lvl}[kind]

func can_buy_gear(id: String) -> bool:
	var kind := id.get_slice("_", 0)
	return GEAR.has(id) and gear_level(kind) == int(id.get_slice("_", 1)) - 1 and credits >= int(GEAR[id])

func buy_gear(id: String) -> bool:
	if not can_buy_gear(id):
		return false
	credits -= int(GEAR[id])
	match id.get_slice("_", 0):
		"pack": pack_lvl += 1
		"vest": vest_lvl += 1
		"belt": belt_lvl += 1
	save()
	changed.emit()
	return true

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

## ¿Cuántas unidades de `id` hay para llevar? (el plan elegido en EQUIPO o, sin plan, todo)
func planned(id: String) -> int:
	var have := int(supplies.get(id, 0))
	return mini(int(plan.get(id, have)), have)

var supplies := {}                ## id de consumible/granada comprado en el Mercado → cantidad en el depósito

## Mercado: lo que se compra con los créditos que se sacan en las extracciones. [id, categoría, precio]
const SHOP := [
	["inj_life", "Inyecciones", 120], ["inj_adrenaline", "Inyecciones", 90],
	["bandage", "Consumibles", 30], ["medkit", "Consumibles", 120], ["surgical_kit", "Consumibles", 280],
	["g_frag", "Granadas", 80], ["g_smoke", "Granadas", 50], ["g_stun", "Granadas", 60], ["g_incendiary", "Granadas", 90]]
const START_GRENADES := {"frag": 2, "smoke": 1}

func supply_price(id: String) -> int:
	for e in SHOP:
		if e[0] == id:
			return int(e[2])
	return 1 << 30

func buy_supply(id: String) -> bool:
	var pr := supply_price(id)
	if credits < pr:
		return false
	credits -= pr
	supplies[id] = int(supplies.get(id, 0)) + 1
	save()
	changed.emit()
	return true

## Al empezar la partida: lo elegido en EQUIPO pasa al operador (consumibles, granadas) mientras haya espacios;
## lo que no entra o no se elige queda en el depósito.
func take_supplies(actor: Actor) -> void:
	for e in SHOP:
		var id := str(e[0])
		var n := planned(id)
		if n <= 0:
			continue
		Inventory.apply_pickup(actor, id, n)
		supplies[id] = int(supplies.get(id, 0)) - (n - Inventory.last_left)
		if int(supplies[id]) <= 0:
			supplies.erase(id)
	plan.clear()
	save()

## Al extraer: lo que no se usó vuelve al depósito (si se muere, se pierde).
func return_supplies(actor: Actor) -> void:
	for e in SHOP:
		var id := str(e[0])
		var d := Inventory.def(id)
		if str(d.get("type", "")) == "explosivo":
			var g := str(d.grenade)
			var extra := int(actor.grenades.get(g, 0)) - int(START_GRENADES.get(g, 0))
			if extra > 0:
				supplies[id] = int(supplies.get(id, 0)) + extra
				actor.grenades[g] = int(START_GRENADES.get(g, 0))
		else:
			var n := actor.inventory.count(id)
			if n > 0:
				supplies[id] = int(supplies.get(id, 0)) + n
				actor.inventory.remove(id, n)
	save()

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
	pack_lvl = 1
	vest_lvl = 1
	belt_lvl = 1
	mag_lvl = {}
	plan = {}
	save()
	changed.emit()

func has_weapon(id: String) -> bool:
	return owned.has(id)

func weapon_price(id: String) -> int:
	return int(Firearm.all_stats()[id].get("price", 0))

func can_buy_weapon(id: String) -> bool:
	return not has_weapon(id) and credits >= weapon_price(id)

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
	return has_weapon(weapon_id) and credits >= int(Ammo.item(weapon_id, type).get("price", 1 << 30))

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

func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"credits": credits, "owned": owned, "equipped": equipped, "ammo": ammo, "selected": selected, "specialty": specialty, "supplies": supplies, "pack": pack_lvl, "vest": vest_lvl, "belt": belt_lvl, "mag": mag_lvl, "plan": plan}, "\t"))

func load_profile() -> void:
	if not FileAccess.file_exists(PATH):
		reset()
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if d is Dictionary:
		credits = int(d.get("credits", START_CREDITS))
		owned = (d.get("owned", ["m1911", "m4a1"]) as Array).filter(func(x): return Firearm.all_stats().has(str(x)))
		equipped = d.get("equipped", equipped)
		ammo = d.get("ammo", {})
		selected = d.get("selected", {})
		supplies = d.get("supplies", {})
		pack_lvl = clampi(int(d.get("pack", 1)), 1, 4)
		vest_lvl = clampi(int(d.get("vest", 1)), 1, 3)
		belt_lvl = clampi(int(d.get("belt", 1)), 1, 3)
		mag_lvl = d.get("mag", {})
		plan = d.get("plan", {})
		specialty = str(d.get("specialty", "radar"))
		if not Specialty.DEFS.has(specialty):
			specialty = "radar"
		for slot in ["primary", "secondary"]:
			if not Firearm.all_stats().has(str(equipped.get(slot, ""))) or not owned.has(equipped.get(slot, "")):
				equipped[slot] = "m4a1" if slot == "primary" else "m1911"
		if not owned.has("m1911"):
			owned.append("m1911")
		if not owned.has("m4a1"):
			owned.append("m4a1")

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
	w.ammo_type = "std"
	var first := ""
	var slots_left := Carry.free_slots(actor) if actor != null else 99
	for t in Ammo.TYPE_ORDER:
		var carry := mini(rounds(id, t), per_mag * (8 if Ammo.is_shotgun(id) else 5))
		carry = mini(carry, slots_left * Carry.AMMO_STACK)      # la munición ocupa espacios (100 por apilado)
		slots_left -= ceili(float(carry) / Carry.AMMO_STACK)
		if carry > 0:
			w.reserves[t] = carry
			add_rounds(id, t, -carry)
			if first == "":
				first = t
	var want := ammo_type(id)
	w.set_ammo(want if w.reserves.has(want) else (first if first != "" else "std"))
	save()

## Al extraer, lo que sobró vuelve al depósito (si se muere, se pierde).
func store_weapon(w: Firearm) -> void:
	if w == null:
		return
	w.reserves[w.ammo_type] = w.reserve + w.mag
	for t in w.reserves:
		add_rounds(w.id, str(t), int(w.reserves[t]))
	w.reserves.clear()
	save()
