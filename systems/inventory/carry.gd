class_name Carry
extends RefCounted
## Espacios de carga. El operador lleva su equipo en tres contenedores (chaleco, cinturón y mochila) y cada uno suma ESPACIOS
## según su nivel (`Profile`). Cada espacio guarda un apilado de UN solo tipo de objeto:
##   munición 100 cartuchos por tipo (cada 100 ocupan otro espacio) · inyecciones 2 · vendas 3 · botiquín y kit quirúrgico 1 ·
##   granadas y minas 2 · componentes 5 · billetes 500 monedas · objetos especiales 1 · llaves y tarjetas no ocupan.
## Las armas equipadas van en sus puestos (principal y secundaria) y no ocupan espacios.

const AMMO_STACK := 100
const MEDICAL_STACK := {"inj_life": 2, "inj_adrenaline": 2, "bandage": 3, "medkit": 1, "surgical_kit": 1}
const TYPE_STACK := {"municion": AMMO_STACK, "explosivo": 2, "mina": 2, "componente": 5, "moneda": 500, "especial": 1, "arma": 1, "llave": 0}

static func stack_of(id: String) -> int:
	var d := Inventory.def(id)
	var t := str(d.get("type", ""))
	if t == "medico":
		return int(MEDICAL_STACK.get(id, 1))
	return int(TYPE_STACK.get(t, 1))

static func capacity() -> int:
	return Profile.slots_total()

static func _ammo_by_type(w: Firearm) -> Dictionary:
	var out := {}
	for t in w.reserves:
		out[t] = int(w.reserves[t])
	out[w.ammo_type] = w.reserve
	return out

static func ammo_slots(w: Firearm) -> int:
	var n := 0
	for t in _ammo_by_type(w):
		n += ceili(float(_ammo_by_type(w)[t]) / AMMO_STACK)
	return n

## Espacios ocupados ahora por el operador.
static func used(a: Actor) -> int:
	var n := 0
	for id in a.inventory.items:
		var s := stack_of(str(id))
		if s > 0:
			n += ceili(float(a.inventory.items[id]) / s)
	for g in a.grenades:
		n += ceili(float(a.grenades[g]) / 2.0)
	n += ceili(float(a.mines) / 2.0)
	for slot in a.weapons:
		n += ammo_slots(a.weapons[slot] as Firearm)
	return n

static func free_slots(a: Actor) -> int:
	return maxi(capacity() - used(a), 0)

## Cuántas unidades de `id` (o cartuchos para el arma `w`) caben todavía.
static func room_for(a: Actor, id: String, n: int, w: Firearm = null) -> int:
	var s := stack_of(id)
	if s <= 0:
		return n
	var cur := 0
	if w != null:
		cur = int(_ammo_by_type(w).get(w.ammo_type, 0))
	elif str(Inventory.def(id).get("type", "")) == "explosivo":
		cur = int(a.grenades.get(str(Inventory.def(id).grenade), 0))
	elif str(Inventory.def(id).get("type", "")) == "mina":
		cur = a.mines
	else:
		cur = a.inventory.count(id)
	var partial := ceili(float(cur) / s) * s - cur      # lo que falta para llenar el apilado a medio llenar
	return mini(n, partial + free_slots(a) * s)

# ---------------------------------------------------------------- distribución en los contenedores (durante la partida)
## Lo que lleva el operador (inventario, granadas, minas y la munición de sus armas) se reparte en los espacios de chaleco, cinturón y
## mochila: `Actor.layout`. El contenido real manda; `sync_layout` mantiene el acomodo que eligió el jugador y ubica lo nuevo.

const KINDS := ["belt", "vest", "pack"]

## Todo lo que lleva, como {id: cantidad}. La munición se llama «ammo:<calibre>_<tipo>».
static func totals(a: Actor) -> Dictionary:
	var t := {}
	for id in a.inventory.items:
		if stack_of(str(id)) > 0:
			t[str(id)] = int(a.inventory.items[id])
	for g in a.grenades:
		if int(a.grenades[g]) > 0:
			t["g_" + str(g)] = int(a.grenades[g])
	if a.mines > 0:
		t["mine"] = a.mines
	for slot in a.weapons:
		var w: Firearm = a.weapons[slot]
		for ty in _ammo_by_type(w):
			var n := int(_ammo_by_type(w)[ty])
			if n > 0:
				var key := "ammo:" + Ammo.item_id(w.id, str(ty))
				t[key] = int(t.get(key, 0)) + n
	return t

static func limit_of(id: String) -> int:
	if id.begins_with("ammo:"):
		return AMMO_STACK
	if id == "mine":
		return 2
	return maxi(stack_of(id), 1)

static func _order_for(id: String) -> Array:
	var t := str(Inventory.def(id).get("type", ""))
	if id.begins_with("ammo:"):
		return ["vest", "pack", "belt"]
	if t in ["medico", "explosivo", "mina"]:
		return ["belt", "vest", "pack"]
	return ["pack", "vest", "belt"]

## Ajusta `a.layout` al contenido real: quita lo que ya no está, achica lo que bajó y ubica lo nuevo en espacios libres.
static func sync_layout(a: Actor) -> void:
	var lay: Dictionary = a.layout
	for k in KINDS:
		var arr: Array = lay.get(k, [])
		arr.resize(Profile.slots_of(k))
		lay[k] = arr
	var rest := totals(a)
	for k in KINDS:                                   # lo que ya estaba acomodado, hasta lo que realmente queda
		var arr2: Array = lay[k]
		for i in arr2.size():
			var e = arr2[i]
			if not (e is Dictionary):
				continue
			var have := int(rest.get(str(e.id), 0))
			var take := mini(int(e.n), have)
			if take <= 0:
				arr2[i] = null
			else:
				e.n = take
				rest[str(e.id)] = have - take
	for id in rest:                                   # lo nuevo: primero completa apilados, después usa espacios vacíos
		var left := int(rest[id])
		if left <= 0:
			continue
		var lim := limit_of(str(id))
		var order := _order_for(str(id))
		for k in KINDS:
			if not order.has(k):
				order.append(k)
		for pass_ in 2:
			for k in order:
				var arr3: Array = lay[k]
				for i in arr3.size():
					if left <= 0:
						break
					var e2 = arr3[i]
					if pass_ == 0 and e2 is Dictionary and str(e2.id) == id and int(e2.n) < lim:
						var add := mini(lim - int(e2.n), left)
						e2.n = int(e2.n) + add
						left -= add
					elif pass_ == 1 and e2 == null:
						var add2 := mini(lim, left)
						arr3[i] = {"id": id, "n": add2}
						left -= add2
	a.layout = lay

## Mueve / une un espacio con otro (o intercambia). Devuelve true si cambió algo.
static func layout_move(a: Actor, ka: String, ia: int, kb: String, ib: int) -> bool:
	var A: Array = a.layout.get(ka, [])
	var B: Array = a.layout.get(kb, [])
	if ia < 0 or ia >= A.size() or ib < 0 or ib >= B.size() or (ka == kb and ia == ib) or not (A[ia] is Dictionary):
		return false
	var x: Dictionary = A[ia]
	if B[ib] is Dictionary and str(B[ib].id) == str(x.id):
		var k := mini(int(x.n), limit_of(str(x.id)) - int(B[ib].n))
		if k <= 0:
			return false
		B[ib].n = int(B[ib].n) + k
		x.n = int(x.n) - k
		if int(x.n) <= 0:
			A[ia] = null
	else:
		var tmp = B[ib]
		B[ib] = x
		A[ia] = tmp
	return true

## Tira un espacio entero: lo saca del operador (y lo deja en el piso si es un objeto, no munición). Devuelve el texto del aviso.
static func discard(a: Actor, kind: String, slot: int) -> String:
	var arr: Array = a.layout.get(kind, [])
	if slot < 0 or slot >= arr.size() or not (arr[slot] is Dictionary):
		return ""
	var id := str(arr[slot].id)
	var n := int(arr[slot].n)
	arr[slot] = null
	var name := id
	if id.begins_with("ammo:"):
		_remove_ammo(a, id.substr(5), n)
		name = "Munición " + id.substr(5)
	elif id == "mine":
		a.mines = maxi(a.mines - n, 0)
		name = "Mina"
	elif id.begins_with("g_") and Inventory.def(id).has("grenade"):
		var g := str(Inventory.def(id).grenade)
		a.grenades[g] = maxi(int(a.grenades.get(g, 0)) - n, 0)
		name = str(Inventory.def(id).name)
	else:
		a.inventory.remove(id, n)
		name = str(Inventory.def(id).get("name", id))
	if not id.begins_with("ammo:") and a.is_inside_tree():
		var pk := WorldInteractables.Pickup.new()
		pk.item_id = id
		pk.amount = n
		a.get_parent().add_child(pk)
		pk.global_position = a.global_position + Vector3(-a.facing * 0.5, 0.05, 0.0)
	return "Tiraste %s ×%d" % [name, n]

## Suelta un arma de su puesto (principal, espalda o pistola): queda en el piso como objeto. Su munición de reserva se pierde.
static func drop_weapon(a: Actor, slot: String) -> String:
	if not a.weapons.has(slot):
		return ""
	var w: Firearm = a.weapons[slot]
	var wid := w.id
	a.weapons.erase(slot)
	w.queue_free()
	if a.current == slot:
		a.equip("fists")
	BackGear.update(a)
	if a.is_inside_tree() and Inventory.defs().has("w_" + wid):
		var pk := WorldInteractables.Pickup.new()
		pk.item_id = "w_" + wid
		pk.amount = 1
		a.get_parent().add_child(pk)
		pk.global_position = a.global_position + Vector3(-a.facing * 0.6, 0.05, 0.0)
	return "Soltaste %s" % str(Firearm.all_stats()[wid].name)

static func _remove_ammo(a: Actor, key: String, n: int) -> void:
	var left := n
	for slot in a.weapons:
		var w: Firearm = a.weapons[slot]
		for ty in _ammo_by_type(w):
			if left <= 0:
				return
			if Ammo.item_id(w.id, str(ty)) != key:
				continue
			var have := int(_ammo_by_type(w)[ty])
			var take := mini(have, left)
			if str(ty) == w.ammo_type:
				w.reserve -= take
			else:
				w.reserves[ty] = have - take
			left -= take

## Espacios del chaleco y el cinturón en orden (los de uso rápido): [{id, n} o null]; primero el cinturón.
static func quick_slots(a: Actor) -> Array:
	var out: Array = []
	for k in ["belt", "vest"]:
		for e in a.layout.get(k, []):
			out.append(e)
	return out
