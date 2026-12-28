class_name Carry
extends RefCounted
## Cuántas unidades de cada cosa entran en UN apilado: 100 cartuchos por tipo · 3 vendas · 2 inyecciones · 1 botiquín o kit quirúrgico · 2 granadas
## · 5 componentes · 500 monedas · 1 objeto especial. Llaves y tarjetas no ocupan. (Dónde va cada cosa: systems/inventory/rejilla.gd.)

const AMMO_STACK := 100
const MEDICAL_STACK := {"inj_life": 2, "inj_adrenaline": 2, "bandage": 3, "medkit": 1, "surgical_kit": 1}
const TYPE_STACK := {"municion": AMMO_STACK, "explosivo": 2, "componente": 5, "moneda": 500, "especial": 1, "arma": 1, "llave": 0}

static func stack_of(id: String) -> int:
	var t := str(Inventory.def(id).get("type", ""))
	return int(MEDICAL_STACK.get(id, 1)) if t == "medico" else int(TYPE_STACK.get(t, 1))
