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

## Los objetos que se ven en la barra de uso rápido (chaleco + cinturón): consumibles, granadas y minas. [{id, n}]
static func quick_items(a: Actor) -> Array:
	var out: Array = []
	for id in ["inj_life", "inj_adrenaline", "bandage", "medkit", "surgical_kit"]:
		var n := a.inventory.count(id)
		var s := stack_of(id)
		for i in ceili(float(n) / s):
			out.append({"id": id, "n": mini(s, n - i * s)})
	for g in a.grenades:
		var n := int(a.grenades[g])
		for i in ceili(float(n) / 2.0):
			out.append({"id": "g_" + str(g), "n": mini(2, n - i * 2)})
	return out
