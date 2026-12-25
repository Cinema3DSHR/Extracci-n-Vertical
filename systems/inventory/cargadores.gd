extends RefCounted
## CARGADORES de la extracción (dueño 25/12/2026: «que yo cargue los cargadores y lleve 5, 6, 7 cargaditos… en el cinturón o en el chaleco anda con el botón de cargar;
## en la mochila no»; «cargadores para 9 milímetros, para 5.56 y para cada tipo de armamento»).
##   Un cargador ocupa una casilla y es de un calibre y una clase de arma: el de 5.56 no entra en una 9 mm, y el de 9 mm de pistola no es el de subfusil.
##   id «carg:<calibre>:<clase>:<bala>» (carg:556:f:ap), n = balas que tiene. Clases: p pistola o revólver · s subfusil · f fusil · m francotirador · e escopeta (cartuchera).
##   CHALECO Y CINTURÓN = A MANO: es la reserva del arma, la que usa RECARGAR. MOCHILA Y CAJA = LEJOS: primero hay que pasarlo.
##   Las balas sueltas («ammo:556_ap») van sólo en la mochila; al levantarlas se cargan solas en los cargadores que tengas a mano con lugar.
## En el alijo no hay cargadores: hay balas. Los cargadores vienen con el arma; se cargan al prepararse (systems/ui/cargadores_ui.gd). Sin class_name (paquete de código).

const PZ := preload("res://systems/actor/piezas.gd")
const A_MANO := ["vest", "belt"]
const CLASE := {"pistol": "p", "smg": "s", "shotgun": "e", "sniper": "m"}
const DE := {"p": "pistola", "s": "subfusil", "f": "fusil", "m": "francotirador", "e": "escopeta"}
const CARTUCHERA := 12                      ## cartuchos por casilla: la escopeta se carga de a uno
const ORDEN_TIPO := ["std", "tr", "hp", "fl", "in", "ap"]
static var _cap := {}                       ## familia → balas por cargador durante la partida (con las piezas del arma que lleva)

static func es(id: String) -> bool:
	return id.begins_with("carg:")
## Con qué cargador anda un arma: «556:f».
static func familia(arma: String) -> String:
	return "%s:%s" % [Ammo.caliber_key(arma), CLASE.get(str(Firearm.all_stats()[arma].get("class", "")), "f")]
static func id_de(arma: String, tipo: String) -> String:
	return "carg:%s:%s" % [familia(arma), tipo]
static func fam(id: String) -> String:
	return id.get_slice(":", 1) + ":" + id.get_slice(":", 2)
static func tipo(id: String) -> String:
	return id.get_slice(":", 3)
## Las balas que tiene adentro: «ammo:556_ap».
static func bala(id: String) -> String:
	return "ammo:%s_%s" % [id.get_slice(":", 1), tipo(id)]
static func va_con(id: String, arma: String) -> bool:
	return arma != "" and fam(id) == familia(arma)

## Balas por cargador de esa familia: la del arma que lleva (con su cargador ampliado o tambor); si no lleva ninguna, la de fábrica.
static func cabe(f: String) -> int:
	if f.ends_with(":e"):
		return CARTUCHERA
	if _cap.has(f):
		return _cap[f]
	for w in [str(Profile.equipped.get("primary", "")), str(Profile.equipped.get("secondary", ""))]:
		if w != "" and familia(w) == f:
			return de_arma(w)
	for w in Profile.owned + Firearm.all_stats().keys():
		if familia(str(w)) == f:
			return int(Firearm.all_stats()[w].mag)
	return 30
static func de_arma(arma: String) -> int:
	return roundi(float(PZ.cifras(arma, PZ.limpias(arma, Profile.selected.get("pz:" + arma, {}))).mag) * (1.0 + 0.2 * Profile.mag_level(arma)))

static func nombre(id: String) -> String:
	var c := str(Ammo.data().calibers.get(id.get_slice(":", 1), {}).get("name", ""))
	var k := id.get_slice(":", 2)
	return "Cartuchera %s" % c if k == "e" else "Cargador %s%s" % [c, "" if k in ["f", "m"] else " (%s)" % DE[k]]
static func def(id: String) -> Dictionary:
	return {"name": nombre(id), "type": "cargador", "value": 0}

## La familia que usa esa bala con las armas del perfil (la principal primero), o "".
static func del_perfil(bala_id: String) -> String:
	for s in ["primary", "secondary"]:
		var w := str(Profile.equipped.get(s, ""))
		if w != "" and bala_id.begins_with("ammo:" + Ammo.caliber_key(w) + "_"):
			return id_de(w, bala_id.get_slice("_", bala_id.get_slice_count("_") - 1))
	return ""

# ------------------------------------------------------------------------------------------------ con las armas en la mano

## Las armas que lleva, primero la que tiene en la mano.
static func armas(a) -> Array:
	var o := []
	for s in [a.current, "primary", "back", "secondary"]:
		if a.weapons.has(s) and not a.weapons[s] in o:
			o.append(a.weapons[s])
	return o
## Cuánto entra en cada cargador, con lo que lleva ahora (nunca se achica en plena partida: el que ya tiene 60 sigue siendo de 60).
static func medir(a) -> void:
	for w in armas(a):
		var f := familia(w.id)
		_cap[f] = maxi(int(_cap.get(f, 0)), w.mag_cap())
static func olvidar() -> void:
	_cap.clear()

static func usa(a, id: String) -> bool:
	return armas(a).any(func(w): return familia(w.id) == fam(id))
## Lo que hay a mano según las armas: {id de cargador: balas}.
static func en_armas(a) -> Dictionary:
	var t := {}
	for w in armas(a):
		var r: Dictionary = w.reserves.duplicate()
		r[w.ammo_type] = w.reserve
		for k in r:
			if int(r[k]) > 0:
				var id := id_de(w.id, str(k))
				t[id] = int(t.get(id, 0)) + int(r[k])
	return t
## El arma que lleva y puede usar esas balas sueltas → id de su cargador, o "".
static func para(a, bala_id: String) -> String:
	for w in armas(a):
		if bala_id.begins_with("ammo:" + Ammo.caliber_key(w.id) + "_"):
			return id_de(w.id, bala_id.get_slice("_", bala_id.get_slice_count("_") - 1))
	return ""
## La rejilla manda: lo del chaleco y el cinturón pasa a ser la reserva de las armas; lo de la mochila y la caja, equipaje.
static func asentar(a) -> void:
	var mano := {}
	var lejos := {}
	for k in a.layout:
		for e in a.layout[k]:
			if e is Dictionary and (es(str(e.id)) or str(e.id).begins_with("ammo:")):
				var d := mano if k in A_MANO and usa(a, str(e.id)) else lejos
				d[str(e.id)] = int(d.get(str(e.id), 0)) + int(e.n)
	for w in armas(a):
		w.reserves.clear()
		for t in ORDEN_TIPO:
			var id := id_de(w.id, t)
			if int(mano.get(id, 0)) > 0:
				w.reserves[t] = mano[id]
				mano.erase(id)                             # dos armas iguales: los usa la que tenés en la mano
		w.reserve = int(w.reserves.get(w.ammo_type, 0))
	for id in a.inventory.items.keys():
		if es(str(id)) or str(id).begins_with("ammo:"):
			a.inventory.items.erase(id)
	for id in lejos:
		a.inventory.items[id] = lejos[id]

## Cargadores (o balas sueltas) para el arma `w` que están lejos: [cuántos cargadores, balas sueltas].
static func lejos_de(a, w) -> Array:
	var c := 0
	var s := 0
	var f := familia(w.id)
	var cal := "ammo:" + Ammo.caliber_key(w.id) + "_"
	for id in a.inventory.items:
		if es(str(id)) and fam(str(id)) == f:
			c += ceili(float(a.inventory.items[id]) / cabe(f))
		elif str(id).begins_with(cal):
			s += int(a.inventory.items[id])
	return [c, s]

# ------------------------------------------------------------------------------------------------ en los contenedores del perfil

## Cuántos cargadores para esa arma hay en un perfil ({mano, lejos, balas_mano, balas_lejos}).
static func cuenta(lay: Dictionary, arma: String) -> Dictionary:
	var r := {"mano": 0, "lejos": 0, "balas_mano": 0, "balas_lejos": 0}
	if arma == "":
		return r
	for k in lay:
		for e in lay[k]:
			if e is Dictionary and va_con(str(e.id), arma):
				var q := "mano" if k in A_MANO else "lejos"
				r[q] += 1
				r["balas_" + q] += int(e.n)
	return r
