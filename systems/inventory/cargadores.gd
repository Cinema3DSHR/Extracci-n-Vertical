extends RefCounted
## CARGADORES de la extracción (dueño 25/12/2026: «que yo cargue los cargadores y lleve 5, 6, 7 cargaditos… en el cinturón o en el chaleco anda con el botón de cargar;
## en la mochila no»; «cargadores para 9 milímetros, para 5.56 y para cada tipo de armamento»).
##   Un cargador ocupa una casilla y es de UN arma (dueño 27/12/2026: «debe haber el de cada arma»): el de la AK no entra en una M4 (data/cargadores.json).
##   id «carg:<calibre>:<cargador>:<bala>» (carg:556:m4:ap), n = balas que tiene, y puede estar VACÍO (n = 0). Cartuchera de escopeta «e» y revólver «r»: se carga de a uno.
##   CHALECO Y CINTURÓN = A MANO: es la reserva del arma, la que usa RECARGAR. MOCHILA Y CAJA = LEJOS: primero hay que pasarlo.
##   RECARGAR cambia el cargador puesto por el más lleno que haya a mano: el de antes vuelve al bolsillo con lo que le quedaba y el vacío va a la bolsa.
##   Las balas sueltas («ammo:556_ap») van en la bolsa o la mochila y se meten a mano en los cargadores vacíos o a medias (arrastrando, o con CARGAR BALAS).
## En el alijo no hay cargadores: hay balas. Los cargadores vienen con el arma; se cargan al prepararse (systems/ui/cargadores_ui.gd). Sin class_name (paquete de código).

const PZ := preload("res://systems/actor/piezas.gd")
const A_MANO := ["vest", "belt"]
const CLASE := {"pistol": "p", "smg": "s", "shotgun": "e", "sniper": "m"}
static var _d := {}
const CARTUCHERA := 12                      ## cartuchos por casilla: la escopeta se carga de a uno
const ORDEN_TIPO := ["std", "tr", "hp", "fl", "in", "ap"]
static var _cap := {}                       ## familia → balas por cargador durante la partida (con las piezas del arma que lleva)

static func es(id: String) -> bool:
	return id.begins_with("carg:")
## Con qué cargador anda un arma: «556:f».
static func familia(arma: String) -> String:
	return "%s:%s" % [Ammo.caliber_key(arma), datos().armas.get(arma, CLASE.get(str(Firearm.all_stats()[arma].get("class", "")), "f"))]
static func datos() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string("res://data/cargadores.json"))
	return _d
## Los que son un objeto (se cambian enteros); en la escopeta y el revólver se cuentan cartuchos.
static func fisico(id: String) -> bool:
	return es(id) and not id.get_slice(":", 2) in ["e", "r"]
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
static func de_fabrica(arma: String) -> int:
	return int(Firearm.all_stats()[arma].mag)
static func de_arma(arma: String) -> int:
	return roundi(float(PZ.cifras(arma, PZ.limpias(arma, Profile.selected.get("pz:" + arma, {}))).mag) * (1.0 + 0.2 * Profile.mag_level(arma)))

static func nombre(id: String) -> String:
	var c := str(Ammo.data().calibers.get(id.get_slice(":", 1), {}).get("name", ""))
	var k := id.get_slice(":", 2)
	if k == "e":
		return "Cartuchera %s" % c
	if k == "r":
		return "Tambor rápido %s" % c
	return "Cargador %s · %s" % [str(datos().tipos[k][0]) if datos().tipos.has(k) else {"p": "de pistola", "m": "de tirador"}.get(k, ""), c]
## Las armas que lo usan, para la ficha.
static func armas_de(id: String) -> Array:
	return Firearm.all_stats().keys().filter(func(w): return not str(w).begins_with("_") and va_con(id, str(w))).map(func(w): return str(Firearm.all_stats()[w].name).trim_prefix("Fusil ").trim_prefix("Subfusil ").trim_prefix("Pistola "))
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
		if int(lejos[id]) > 0:
			a.inventory.items[id] = lejos[id]

# ------------------------------------------------------------------------------------------------ cambiarlos, llenarlos y ponerlos

## Lo que tiene cada cargador a mano de esa arma, del más lleno al más vacío (sin los vacíos).
static func a_mano(a, w) -> Array:
	var l := []
	for k in A_MANO:
		for e in a.layout.get(k, []):
			if e is Dictionary and va_con(str(e.id), w.id) and int(e.n) > 0:
				l.append(int(e.n))
	l.sort()
	l.reverse()
	return l
## ¿Hay uno a mano, con la bala que está usando, más lleno que el puesto?
static func sirve_recargar(a, w) -> bool:
	if not fisico(id_de(w.id, w.ammo_type)):
		return true
	var id := id_de(w.id, w.ammo_type)
	for k in A_MANO:
		for e in a.layout.get(k, []):
			if e is Dictionary and str(e.id) == id and int(e.n) > w.mag:
				return true
	return false

## Terminó de recargar: el arma llenó con la cuenta de siempre y acá se pone como es, un cargador por otro. No se pierde ni aparece ninguna bala.
static func recargo(a, w) -> void:
	var id := id_de(w.id, w.ammo_type)
	if not fisico(id):
		return
	var hay := 0
	var mk := ""
	var mi := -1
	for k in A_MANO:
		var arr: Array = a.layout.get(k, [])
		for i in arr.size():
			if arr[i] is Dictionary and str(arr[i].id) == id:
				hay += int(arr[i].n)
				if mi < 0 or int(arr[i].n) > int(a.layout[mk][mi].n):
					mk = k
					mi = i
	if mi < 0 or int(a.layout[mk][mi].n) <= 0:
		return
	var total: int = w.mag + w.reserve
	var e: Dictionary = a.layout[mk][mi]
	var pone := mini(int(e.n), w.mag_cap())
	var viejo := maxi(total - hay, 0) + int(e.n) - pone
	w.mag = pone
	if viejo == 0 and w.has_meta("sin_carg"):
		a.layout[mk][mi] = null
	else:
		e.n = viejo
		if viejo == 0 and _a_la_bolsa(a, e):
			a.layout[mk][mi] = null
	if w.has_meta("sin_carg"):
		w.remove_meta("sin_carg")
	asentar(a)

static func _a_la_bolsa(a, e: Dictionary) -> bool:
	var REJ = load("res://systems/inventory/rejilla.gd")
	for k in ["bolsa", "pack"]:
		var s: Array = REJ.buscar(a.layout.get(k, []), k, str(e.id))
		if not s.is_empty():
			a.layout[k][s[0]] = {"id": str(e.id), "n": int(e.n), "r": 0}
			return true
	return false

## Guarda un cargador entero, tal como está. Falso si no hay lugar.
static func guardar(a, id: String, n: int) -> bool:
	var REJ = load("res://systems/inventory/rejilla.gd")
	for k in (["vest", "belt"] if n > 0 and usa(a, id) else []) + ["bolsa", "pack"]:
		var s: Array = REJ.buscar(a.layout.get(k, []), k, id)
		if not s.is_empty():
			a.layout[k][s[0]] = {"id": id, "n": n, "r": 0}
			asentar(a)
			return true
	return false

## ¿Esas balas sueltas (o las de otro cargador igual) entran en ese cargador?
static func recibe(e: Dictionary, bala_id: String) -> bool:
	if not es(str(e.id)) or int(e.n) >= cabe(fam(str(e.id))):
		return false
	if es(bala_id):
		return fam(bala_id) == fam(str(e.id)) and (int(e.n) == 0 or tipo(bala_id) == tipo(str(e.id)))
	return bala_id.begins_with("ammo:%s_" % str(e.id).get_slice(":", 1)) and (int(e.n) == 0 or bala(str(e.id)) == bala_id)
## Mete hasta `n` balas de ese tipo; devuelve cuántas entraron.
static func llenar(e: Dictionary, bala_id: String, n: int) -> int:
	if n <= 0 or not recibe(e, bala_id):
		return 0
	var t := tipo(bala_id) if es(bala_id) else bala_id.get_slice("_", bala_id.get_slice_count("_") - 1)
	if int(e.n) == 0:
		e.id = "carg:%s:%s" % [fam(str(e.id)), t]
	var q := mini(n, cabe(fam(str(e.id))) - int(e.n))
	e.n = int(e.n) + q
	return q

## Todas las balas sueltas que sirvan, a los cargadores que haya: primero los del chaleco. Devuelve cuántas cargó.
static func cargar_sueltas(a) -> int:
	var hechas := 0
	for kb in ["bolsa", "pack", "caja"]:
		var arr: Array = a.layout.get(kb, [])
		for i in arr.size():
			if not (arr[i] is Dictionary and str(arr[i].id).begins_with("ammo:")):
				continue
			for vacios in [false, true]:                         # termina los empezados y después sigue con los vacíos
				for k in ["vest", "belt", "bolsa", "pack"]:
					for e in a.layout.get(k, []):
						if arr[i] is Dictionary and e is Dictionary and es(str(e.id)) and (int(e.n) == 0) == vacios:
							var q := llenar(e, str(arr[i].id), int(arr[i].n))
							hechas += q
							arr[i].n = int(arr[i].n) - q
							if int(arr[i].n) <= 0:
								arr[i] = null
	asentar(a)
	return hechas

## Cuántas entrarían (sin tocar nada).
static func por_cargar(a) -> int:
	var lay: Dictionary = a.layout.duplicate(true)
	var n := cargar_sueltas(a)
	a.layout = lay
	asentar(a)
	return n

## Pone ese cargador en el arma. Devuelve el que salió ([id, balas]) o [] si no tenía.
static func poner(a, w, id: String, n: int) -> Array:
	var sale := [] if w.has_meta("sin_carg") else [id_de(w.id, w.ammo_type), w.mag]
	w.cancel_reload()
	if tipo(id) != w.ammo_type:
		w.set_ammo(tipo(id))
		PZ.al_dia(w)
	w.mag = mini(n, w.mag_cap())
	if w.has_meta("sin_carg"):
		w.remove_meta("sin_carg")
	asentar(a)
	return sale
## Saca el cargador puesto: queda el arma sin nada.
static func quitar(a, w) -> Array:
	if w.has_meta("sin_carg"):
		return []
	var sale := [id_de(w.id, w.ammo_type), w.mag]
	w.cancel_reload()
	w.mag = 0
	w.set_meta("sin_carg", true)
	return sale

## Cargadores (o balas sueltas) para el arma `w` que están lejos: [cuántos cargadores, balas sueltas].
static func lejos_de(a, w) -> Array:
	var c := 0
	var s := 0
	var f := familia(w.id)
	var cal := "ammo:" + Ammo.caliber_key(w.id) + "_"
	for k in ["bolsa", "pack", "caja"]:
		for e in a.layout.get(k, []):
			if e is Dictionary and int(e.n) > 0 and es(str(e.id)) and fam(str(e.id)) == f:
				c += 1
	for id in a.inventory.items:
		if str(id).begins_with(cal):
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
			if e is Dictionary and va_con(str(e.id), arma) and int(e.n) > 0:
				var q := "mano" if k in A_MANO else "lejos"
				r[q] += 1
				r["balas_" + q] += int(e.n)
	return r
