extends RefCounted
## CARGADORES de la extracción (dueño 25/12/2026: «que yo cargue los cargadores y lleve 5, 6, 7 cargaditos… en el cinturón o en el chaleco anda con el botón de cargar;
## en la mochila no»; «cargadores para 9 milímetros, para 5.56 y para cada tipo de armamento»).
##   Un cargador es UNA PIEZA (dueño 29/12/2026: «al vaciarlo desaparece… puedo llevar uno de 60 con 40… no es un número ficticio»): ocupa una casilla, es de UN arma —el de la AK no
##   entra en una M4— y tiene su tamaño (data/cargadores.json › tam). Vaciarlo no lo borra; agrandarlo es comprar otro más grande.
##   id «carg:<calibre>:<cargador>:<bala>[:<tamaño>]»: carg:556:m4:ap = el común de 30 · …:a ampliado · …:t tambor · …:r con tirador (se cambia más rápido). n = balas que tiene (0 = vacío).
##   El que está PUESTO se ve en el arma: su tamaño es la pieza «carg» (systems/actor/piezas.gd). Cartuchera de escopeta «e» y revólver «r»: no hay cargador, se carga de a uno.
##   CHALECO Y CINTURÓN = A MANO: es la reserva del arma, la que usa RECARGAR. MOCHILA Y CAJA = LEJOS: primero hay que pasarlo.
##   RECARGAR cambia el puesto por el más lleno que haya a mano, del tamaño que sea: el de antes vuelve al bolsillo con lo que le quedaba y el vacío va a la bolsa.
##   Las balas sueltas («ammo:556_ap») van en la bolsa o la mochila y se meten a mano en los cargadores vacíos o a medias (arrastrando, o con CARGAR BALAS).
## Durante la partida la rejilla (Actor.layout) dice qué cargadores hay. En casa, los del alijo y los puestos los lleva systems/inventory/mis_cargadores.gd. Sin class_name (paquete de código).

const PZ := preload("res://systems/actor/piezas.gd")
const A_MANO := ["vest", "belt"]
const CLASE := {"pistol": "p", "smg": "s", "shotgun": "e", "sniper": "m"}
static var _d := {}
const CARTUCHERA := 12                      ## cartuchos por casilla: la escopeta se carga de a uno
const ORDEN_TIPO := ["std", "tr", "hp", "fl", "in", "ap"]
const PIEZA := {"a": "carg_amp", "t": "carg_tambor", "r": "carg_tiron"}      ## tamaño → la pieza que se ve en el arma
const LETRAS := ["", "r", "a", "t"]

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
static func id_de(arma: String, tipo: String, tam := "") -> String:
	return con_letra("carg:%s:%s" % [familia(arma), tipo], tam)
## El mismo cargador con otro tamaño, o sin decir el tamaño (lo que importa para la reserva del arma: qué bala es).
static func con_letra(id: String, tam: String) -> String:
	return base(id) + (":" + tam if tam != "" else "")
static func base(id: String) -> String:
	return ":".join(id.split(":").slice(0, 4))
static func letra(id: String) -> String:
	return id.get_slice(":", 4) if id.get_slice_count(":") > 4 else ""
static func con_tipo(id: String, t: String) -> String:
	return con_letra("carg:%s:%s" % [fam(id), t], letra(id))
## El tamaño del que tiene puesto, y el cargador puesto entero.
static func letra_pz(pz: Dictionary) -> String:
	return str(PIEZA.find_key(str(pz.get("carg", "")))) if pz.has("carg") else ""
static func puesto(w) -> String:
	return id_de(w.id, w.ammo_type, letra_pz(PZ.de(w)))
## Los tamaños que existen para esa arma.
static func tamanos(arma: String) -> Array:
	return LETRAS.filter(func(l): return l == "" or PZ.admite(arma, PIEZA[l])) if fisico(id_de(arma, "std")) else []
static func fam(id: String) -> String:
	return id.get_slice(":", 1) + ":" + id.get_slice(":", 2)
static func tipo(id: String) -> String:
	return id.get_slice(":", 3)
## Las balas que tiene adentro: «ammo:556_ap».
static func bala(id: String) -> String:
	return "ammo:%s_%s" % [id.get_slice(":", 1), tipo(id)]
static func va_con(id: String, arma: String) -> bool:
	return arma != "" and fam(id) == familia(arma)

## Balas que entran en ese cargador. Es del cargador, no del arma que lo lleve.
static func cabe(id: String) -> int:
	var k := id.get_slice(":", 2)
	if k == "e":
		return CARTUCHERA
	var t: Array = datos().tam.get(k, [])
	if not t.is_empty():
		return int(t[{"a": 1, "t": 2}.get(letra(id), 0)])
	for w in Firearm.all_stats():
		if not str(w).begins_with("_") and va_con(id, str(w)):
			return int(Firearm.all_stats()[w].mag)
	return 30
static func cabe_en(arma: String, tam := "") -> int:
	return cabe(id_de(arma, "std", tam)) if fisico(id_de(arma, "std")) else int(Firearm.all_stats()[arma].mag)

## Lo que tiene, corto: «30» lleno, «12/30» a medias, «0/60» vacío.
static func dice(id: String, n: int) -> String:
	return str(n) if n >= cabe(id) else "%d/%d" % [n, cabe(id)]
static func nombre(id: String) -> String:
	var c := str(Ammo.data().calibers.get(id.get_slice(":", 1), {}).get("name", ""))
	var k := id.get_slice(":", 2)
	if k == "e":
		return "Cartuchera %s" % c
	if k == "r":
		return "Tambor rápido %s" % c
	return "%s %s · %d" % [{"": "Cargador", "a": "Cargador ampliado", "t": "Tambor", "r": "Cargador con tirador"}[letra(id)], str(datos().tipos[k][0]) if datos().tipos.has(k) else c, cabe(id)]
static func calibre(id: String) -> String:
	return str(Ammo.data().calibers.get(id.get_slice(":", 1), {}).get("name", ""))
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
static func usa(a, id: String) -> bool:
	return armas(a).any(func(w): return familia(w.id) == fam(id))
## Los cartuchos de a mano según las armas (escopeta y revólver): {id: cartuchos}. Los cargadores no están acá: los dice la rejilla.
static func en_armas(a) -> Dictionary:
	var t := {}
	for w in armas(a):
		if fisico(id_de(w.id, "std")):
			continue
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
				var cerca: bool = k in A_MANO and usa(a, str(e.id))
				var d := mano if cerca else lejos
				var id := base(str(e.id)) if cerca else str(e.id)
				d[id] = int(d.get(id, 0)) + int(e.n)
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
## Lo mismo con lo que le entra a cada uno, para dibujarlos: [[balas, le entran], …].
static func a_mano_de(a, w) -> Array:
	var l := []
	for k in A_MANO:
		for e in a.layout.get(k, []):
			if e is Dictionary and va_con(str(e.id), w.id) and int(e.n) > 0:
				l.append([int(e.n), cabe(str(e.id))])
	l.sort_custom(func(x, y): return x > y)
	return l
## El que entraría al recargar: el más lleno que haya a mano con la bala que está usando, si tiene más que el puesto. [lugar, casilla] o [].
static func proximo(a, w, mas_que := -1) -> Array:
	var id := id_de(w.id, w.ammo_type)
	var q := []
	var n: int = w.mag if mas_que < 0 else mas_que
	for k in A_MANO:
		var arr: Array = a.layout.get(k, [])
		for i in arr.size():
			if arr[i] is Dictionary and base(str(arr[i].id)) == id and int(arr[i].n) > n:
				q = [k, i]
				n = int(arr[i].n)
	return q
static func sirve_recargar(a, w) -> bool:
	return not fisico(id_de(w.id, w.ammo_type)) or not proximo(a, w).is_empty()
## Le pone al arma la forma de ese tamaño de cargador (y sus cifras). No toca las balas.
static func con_forma(w, tam: String) -> void:
	var pz: Dictionary = PZ.de(w).duplicate()
	if letra_pz(pz) == tam:
		return
	pz.erase("carg")
	if tam != "":
		pz["carg"] = PIEZA[tam]
	var n: int = w.mag
	PZ.poner(w, pz)
	w.mag = n
## A mitad de la recarga, con el viejo ya afuera: en la mano viene el nuevo, con su tamaño. Si la recarga se corta, vuelve el de antes (`corta`).
static func en_la_mano(a, w) -> void:
	var q := proximo(a, w)
	if q.is_empty() or w.has_meta("carg_antes"):
		return
	w.set_meta("carg_antes", letra_pz(PZ.de(w)))
	con_forma(w, letra(str(a.layout[q[0]][q[1]].id)))
static func corta(w) -> void:
	if w.has_meta("carg_antes"):
		var l := str(w.get_meta("carg_antes"))
		w.remove_meta("carg_antes")
		con_forma(w, l)

## Terminó de recargar: el arma llenó con la cuenta de siempre y acá se pone como es, un cargador por otro. No se pierde ni aparece ninguna bala.
static func recargo(a, w) -> void:
	var id := id_de(w.id, w.ammo_type)
	if not fisico(id):
		return
	var hay := 0
	for k in A_MANO:
		for e in a.layout.get(k, []):
			if e is Dictionary and base(str(e.id)) == id:
				hay += int(e.n)
	var q := proximo(a, w, 0)
	if q.is_empty():
		corta(w)
		return
	var era := str(w.get_meta("carg_antes")) if w.has_meta("carg_antes") else letra_pz(PZ.de(w))
	if w.has_meta("carg_antes"):
		w.remove_meta("carg_antes")
	var e: Dictionary = a.layout[q[0]][q[1]]
	var viejo := maxi(w.mag + w.reserve - hay, 0)
	con_forma(w, letra(str(e.id)))
	w.mag = int(e.n)
	if w.has_meta("sin_carg"):
		a.layout[q[0]][q[1]] = null
		w.remove_meta("sin_carg")
	else:
		e.id = con_letra(id, era)
		e.n = viejo
		if viejo == 0 and _a_la_bolsa(a, e):
			a.layout[q[0]][q[1]] = null
	sueltos(a)
	asentar(a)

## Los cartuchos que ya se tiraron de la escopeta o el revólver salen de sus cartucheras: si no, al asentar volvían a aparecer.
static func sueltos(a) -> void:
	var hay := en_armas(a)
	for k in A_MANO:
		var arr: Array = a.layout.get(k, [])
		for i in arr.size():
			if arr[i] is Dictionary and es(str(arr[i].id)) and not fisico(str(arr[i].id)) and usa(a, str(arr[i].id)):
				var id := base(str(arr[i].id))
				var q := mini(int(arr[i].n), int(hay.get(id, 0)))
				hay[id] = int(hay.get(id, 0)) - q
				arr[i].n = q
				if q <= 0:
					arr[i] = null
	for id in hay:
		if int(hay[id]) > 0:
			load("res://systems/inventory/rejilla.gd").meter(a.layout, str(id), int(hay[id]), A_MANO)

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
	for k in (["vest", "belt"] if n > 0 and usa(a, id) else []) + ["bolsa", "pack", "vest", "belt"]:
		var s: Array = REJ.buscar(a.layout.get(k, []), k, id)
		if not s.is_empty():
			a.layout[k][s[0]] = {"id": id, "n": n, "r": 0}
			asentar(a)
			return true
	return false

## ¿Esas balas sueltas (o las de otro cargador igual) entran en ese cargador?
static func recibe(e: Dictionary, bala_id: String) -> bool:
	if not es(str(e.id)) or int(e.n) >= cabe(str(e.id)):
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
		e.id = con_tipo(str(e.id), t)
	var q := mini(n, cabe(str(e.id)) - int(e.n))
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
	w.cancel_reload()
	corta(w)
	var sale := [] if w.has_meta("sin_carg") else [puesto(w), w.mag]
	if tipo(id) != w.ammo_type:
		w.set_ammo(tipo(id))
		PZ.al_dia(w)
	con_forma(w, letra(id))
	w.mag = mini(n, cabe(id))
	if w.has_meta("sin_carg"):
		w.remove_meta("sin_carg")
	asentar(a)
	return sale
## Saca el cargador puesto: queda el arma sin nada (y se ve sin nada).
static func quitar(_a, w) -> Array:
	w.cancel_reload()
	corta(w)
	if w.has_meta("sin_carg") or not fisico(puesto(w)):
		return []
	var sale := [puesto(w), w.mag]
	con_forma(w, "")
	w.mag = 0
	w.set_meta("sin_carg", true)
	return sale
## Las balas del cargador (de esa casilla, o del arma si `k` es "") quedan sueltas en la bolsa o la mochila; el cargador no se va a ningún lado. Devuelve cuántas sacó.
static func vaciar(a, k: String, i: int, w = null) -> int:
	var REJ = load("res://systems/inventory/rejilla.gd")
	var id: String = puesto(w) if w != null else str(a.layout[k][i].id)
	var n: int = w.mag if w != null else int(a.layout[k][i].n)
	if w != null:
		w.cancel_reload()
		corta(w)
	var q: int = n - REJ.meter(a.layout, bala(id), n, ["bolsa", "pack"])
	if w != null:
		w.mag -= q
	else:
		a.layout[k][i].n = n - q
	asentar(a)
	return q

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
