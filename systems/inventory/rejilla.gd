extends RefCounted
## REJILLA (dueño 25/12/2026: «un arma ocupa 6 slots», mochila, cinturón médico, cajita de seguridad, alijo): cada objeto tiene tamaño y se acomoda en casillas.
## Trabaja sobre los mismos arreglos de siempre (Profile.contents y Actor.layout): el arreglo tiene una entrada por casilla y el objeto vive en la de arriba a la
## izquierda como {id, n, r} (r = 1: girado). Qué va en cada lugar:
##   cinturón  lo que se usa rápido: cargadores, vendas, torniquete, botiquín, inyecciones y granadas · se salva si te bajan
##   chaleco   cargadores, curación, granadas y piezas chicas
##   Los cargadores del chaleco y el cinturón son los que usa RECARGAR; los de la mochila hay que pasarlos antes (systems/inventory/cargadores.gd).
##   mochila   todo, también armas (fusil 3×2)
##   bolsa     la que cuelga del cinturón, para lo que se junta y los cargadores usados: todo menos armas y equipo · el Morral y el Porte (cubre ingle) le suman lugares
##   caja      la caja de seguridad: 2×2, cualquier cosa menos armas y equipo · no se pierde nunca
## Sin class_name (paquete de código).

const PZ := preload("res://systems/actor/piezas.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const KINDS := ["belt", "vest", "bolsa", "pack", "caja"]
const NOMBRE := {"belt": "CINTURÓN", "vest": "CHALECO", "bolsa": "BOLSA", "pack": "MOCHILA", "caja": "CAJA DE SEGURIDAD"}
const ANCHO := {"bolsa": 4, "vest": 4, "belt": 6, "pack": 6, "caja": 2}
const ALIJO_AN := 10
## Lo que no es de 1×1.
const TAM := {"medkit": Vector2i(2, 1), "surgical_kit": Vector2i(2, 1), "oro_lingote": Vector2i(2, 1), "cuadro": Vector2i(3, 1), "notebook": Vector2i(2, 2),
	"placa_video": Vector2i(2, 1), "prototipo": Vector2i(2, 2), "whisky": Vector2i(1, 2), "herramienta": Vector2i(2, 1),
	"placa_rep": Vector2i(2, 1), "servidor_nucleo": Vector2i(2, 2), "maletin": Vector2i(3, 2), "muestra": Vector2i(2, 1), "camara": Vector2i(2, 1)}
const TAM_EQUIPO := {"helmet": Vector2i(2, 2), "vest": Vector2i(3, 3), "pack": Vector2i(3, 3), "belt": Vector2i(2, 1), "bolsa": Vector2i(2, 2), "ingle": Vector2i(2, 1), "guilli": Vector2i(2, 2), "cuello": Vector2i(2, 1)}

static func def(id: String) -> Dictionary:
	if CARG.es(id):
		return CARG.def(id)
	if "+" in id:
		PZ.registrar(id)
	return Inventory.def("ammo_" + id.substr(5) if id.begins_with("ammo:") else id)

static func tam(id: String) -> Vector2i:
	if id.begins_with("ammo:") or CARG.es(id):
		return Vector2i.ONE
	if TAM.has(id):
		return TAM[id]
	var d := def(id)
	match str(d.get("type", "")):
		"arma":
			var st: Dictionary = Firearm.all_stats().get(str(d.weapon), {})
			if PZ.es_pistola(str(d.weapon)):
				return Vector2i(2, 1)
			return Vector2i(2, 2) if str(st.get("class", "")) == "smg" else Vector2i(3, 2)
		"equipo": return TAM_EQUIPO.get(str(Gear.def(str(d.gear)).kind), Vector2i.ONE)
		"pieza": return Vector2i(2, 1) if str(d.pieza) in ["silenciador", "canon_largo", "canon_pesado", "canon_vent", "silenciador_q", "culata_tubo", "mira_larga", "mira_lpvo", "mira_term", "carg_tambor", "culata_pleg"] else Vector2i.ONE
	return Vector2i.ONE

static func gira(t: Vector2i, r: int) -> Vector2i:
	return Vector2i(t.y, t.x) if r == 1 else t

## Cuántos entran en una casilla (apilado).
static func apila(id: String) -> int:
	if id.begins_with("ammo:"):
		return Carry.AMMO_STACK
	if CARG.es(id):
		return CARG.cabe(CARG.fam(id))
	match id:
		"torniquete", "analgesico": return 2
		"placa_rep": return 1
	var d := def(id)
	return 1 if str(d.get("type", "")) == "pieza" or str(d.get("type", "")) == "arma" else maxi(Carry.stack_of(id), 1)

static func va_en(kind: String, id: String) -> bool:
	if kind == "pack":
		return true
	var t := "municion" if id.begins_with("ammo:") else str(def(id).get("type", ""))
	match kind:
		"belt": return t in ["cargador", "medico", "explosivo", "mina"]
		"vest": return t in ["cargador", "medico", "explosivo", "mina", "pieza", "llave"]
		"caja", "bolsa": return not t in ["arma", "equipo"]
	return false

# ------------------------------------------------------------------------------------------------ medidas de cada lugar

static func casillas(kind: String) -> int:
	if kind == "caja":
		return caja_lado().x * caja_lado().y
	if kind == "bolsa":
		return Gear.slots_of(Profile.worn.get("bolsa")) + Gear.slots_of(Profile.worn.get("ingle")) + ESP.de_mas()
	return Gear.slots_of(Profile.worn.get(kind))
static func ancho(kind: String) -> int:
	if kind == "caja":
		return caja_lado().x
	if kind == "bolsa":
		var n := casillas(kind)
		return n if n <= 6 else mini((n + 1) / 2, 6)
	var p = Profile.worn.get(kind)
	return int(Gear.def(str(p.id)).get("an", ANCHO[kind])) if p is Dictionary else int(ANCHO[kind])
## La caja se agranda: 2×2 de entrada, 3×2 y 3×3.
static func caja_lado() -> Vector2i:
	return [Vector2i(2, 2), Vector2i(3, 2), Vector2i(3, 3)][clampi(int(Profile.selected.get("caja", 0)), 0, 2)]
const CAJA_PRECIO := [0, 9000, 24000]

## Una pieza que dejó de entrar en su arma (25/12/2026: la mira larga en los fusiles) no se pierde: vuelve suelta al alijo.
static func _sueltas(arma: String, pz, n: int) -> void:
	if pz is Dictionary:
		var q := PZ.limpias(arma, pz)
		for l in pz:
			if not q.has(l) and not PZ.ficha(str(pz[l])).is_empty():
				Profile.supplies["pz_" + str(pz[l])] = int(Profile.supplies.get("pz_" + str(pz[l]), 0)) + n
static func _sin_lo_que_no_va(id: String, n: int) -> String:
	var a := id.substr(2).get_slice("+", 0)
	var pz := PZ.de_id(id)
	_sueltas(a, pz, n)
	return PZ.id_arma(a, PZ.limpias(a, pz))
## Las piezas que ya no existen (data/gear.json › viejo) se cambian por la que las reemplaza y se devuelve la diferencia; y chaleco, cinturón y bolsa de entrada, siempre.
const TELA_VIEJA := {"ladrillo": "nogal", "azulejo": "vertice", "hormigon": "asfalto"}      ## los camuflajes que se fueron en la 0.99.12 → el que los reemplaza (lo comprado sigue comprado)
static func _telas() -> void:
	for t in TELA_VIEJA:
		if Profile.selected.has("tela_" + t):
			Profile.selected.erase("tela_" + t)
			Profile.selected["tela_" + TELA_VIEJA[t]] = "1"
	for q in ["tela", "traje"]:
		if TELA_VIEJA.has(str(Profile.selected.get(q, ""))):
			Profile.selected[q] = TELA_VIEJA[Profile.selected[q]]
	for p in Profile.worn.values() + Profile.gear:
		if p is Dictionary and TELA_VIEJA.has(str(p.get("col", ""))):
			p.col = TELA_VIEJA[p.col]
static func _retiradas() -> void:
	_telas()
	var cr := 0
	for k in Profile.worn.keys():
		var p = Profile.worn[k]
		var d := Gear.def(str(p.id)) if p is Dictionary else {}
		if d.has("viejo") or (p is Dictionary and d.is_empty()):
			cr += int(d.viejo[1]) if d.has("viejo") else 0
			if d.has("viejo") and str(d.viejo[0]) != "":
				Profile.worn[k] = Gear.piece(str(d.viejo[0]))
			else:
				Profile.worn.erase(k)
	var l := []
	for p in Profile.gear:
		var d := Gear.def(str(p.id))
		if d.has("viejo"):
			cr += int(d.viejo[1])
			if str(d.viejo[0]) != "":
				l.append(Gear.piece(str(d.viejo[0])))
		elif not bool(d.get("fijo", false)):
			l.append(p)
	Profile.gear = l
	for k in EQUIPO.FIJAS:
		if not Profile.worn.get(k) is Dictionary:
			Profile.worn[k] = Gear.piece(EQUIPO.FIJAS[k])
		elif EQUIPO.es_fija(str(Profile.worn[k].id)):
			Profile.worn[k].dur = float(Gear.def(EQUIPO.FIJAS[k]).dur)          # el de entrada te lo dan sano cada vez
	for k in ["oidos", "noche", "bolsa"]:
		if Profile.worn.get(k) is Dictionary and EQUIPO.choca(k, str(Profile.worn[k].id), Profile.worn) != "":
			Profile.gear.append(Profile.worn[k])
			Profile.worn.erase(k)
			if k == "bolsa":
				Profile.worn[k] = Gear.piece("bolsa_1")
	if cr > 0:
		Profile.credits += cr
		Profile.selected["devuelto"] = int(Profile.selected.get("devuelto", 0)) + cr

## El perfil al día: lugares del largo que corresponde, la caja, y el alijo contado en casillas (antes eran 30 lugares).
static func al_dia() -> void:
	_retiradas()
	if Profile.stash_cap < 100:
		Profile.stash_cap = Profile.stash_cap * 4
	for k in KINDS:
		var arr: Array = Profile.contents.get(k, []) if Profile.contents.get(k, []) is Array else []
		arr.resize(casillas(k))
		Profile.contents[k] = arr
	for id in Profile.supplies.keys():
		if "+" in str(id):
			PZ.registrar(str(id))
			var otra := _sin_lo_que_no_va(str(id), int(Profile.supplies[id]))
			if otra != str(id):
				Profile.supplies[otra] = int(Profile.supplies.get(otra, 0)) + int(Profile.supplies[id])
				Profile.supplies.erase(id)
	for k in KINDS:
		for e in Profile.contents[k]:
			if e is Dictionary and "+" in str(e.id):
				e.id = _sin_lo_que_no_va(str(e.id), int(e.n))
	for k in Profile.selected.keys():
		if str(k).begins_with("pz:"):
			var a := str(k).substr(3)
			var t = Profile.selected[k]
			_sueltas(a, t, 1)
			Profile.selected[k] = PZ.limpias(a, t)
			if Profile.selected[k].is_empty():
				Profile.selected.erase(k)
	CARG.olvidar()
	_a_cargadores()
	for k in KINDS:                                            # lo guardado con el sistema viejo (o tras cambiar de mochila) se reacomoda; lo que no entra vuelve al alijo
		var v: Array = Profile.contents[k]
		var l := []
		var mal := false
		var visto := PackedInt32Array()
		visto.resize(v.size())
		for i in v.size():
			if v[i] is Dictionary:
				v[i].n = int(v[i].n)
				l.append(v[i])
				if not va_en(k, str(v[i].id)) or not _entra(v, ancho(k), i, tam(str(v[i].id)), int(v[i].get("r", 0)), i):
					mal = true
		if mal:
			for i in v.size():
				v[i] = null
			for e in l:
				var s: Array = buscar(v, k, str(e.id)) if va_en(k, str(e.id)) else []
				if s.is_empty():
					al_alijo(str(e.id), int(e.n))
				else:
					e.r = s[1]
					v[s[0]] = e

## Antes (hasta la 0.99.6) las balas iban sueltas en el chaleco: pasan a cargadores. Los de un arma que ya no llevás se vacían en el alijo, y los que
## quedaron con más balas de las que entran (sacaste el tambor) se reparten.
static func _a_cargadores() -> void:
	var lay: Dictionary = Profile.contents
	for k in KINDS:
		var arr: Array = lay[k]
		for i in arr.size():
			if not (arr[i] is Dictionary):
				continue
			var id := str(arr[i].id)
			var n := int(arr[i].n)
			if CARG.es(id) and id.get_slice(":", 2) in ["f", "s", "p", "m"]:      # hasta la 0.99.11 era uno por clase de arma: pasa a ser el de la tuya
				for w in [str(Profile.equipped.get("primary", "")), str(Profile.equipped.get("secondary", ""))] + Profile.owned:
					if w != "" and Ammo.caliber_key(str(w)) == id.get_slice(":", 1) and str(CARG.CLASE.get(str(Firearm.all_stats()[w].get("class", "")), "f")) == id.get_slice(":", 2):
						id = CARG.id_de(str(w), CARG.tipo(id))
						arr[i].id = id
						break
			if CARG.fisico(id) and n <= 0:
				arr[i] = null
				continue
			if id.begins_with("ammo:") and k in CARG.A_MANO:
				var c := CARG.del_perfil(id)
				arr[i] = null
				n = meter(lay, c, n, ["vest", "belt", "bolsa", "pack"]) if c != "" else n
				if n > 0:
					al_alijo(id, n)
			elif CARG.es(id):
				var tuya: bool = (Profile.owned + Profile.equipped.values()).any(func(w): return str(w) != "" and CARG.va_con(id, str(w)))      # también la prestada
				if not tuya:
					arr[i] = null
					al_alijo(id, n)
				elif n > apila(id):
					arr[i].n = apila(id)
					n = meter(lay, id, n - apila(id), ["vest", "belt", "bolsa", "pack"])
					if n > 0:
						al_alijo(id, n)

## En el alijo no hay cargadores: lo que se guarda y lo que se saca son sus balas.
static func al_alijo(id: String, n: int) -> void:
	Profile._stash_add(CARG.bala(id) if CARG.es(id) else id, n)
static func en_alijo(id: String) -> int:
	return Profile._stash_have(CARG.bala(id) if CARG.es(id) else id)
static func del_alijo_saca(id: String, n: int) -> void:
	Profile._stash_take(CARG.bala(id) if CARG.es(id) else id, n)

# ------------------------------------------------------------------------------------------------ geometría

## Qué objeto tapa cada casilla (índice de su esquina, o −1).
static func tapadas(arr: Array, w: int, sin := -1) -> PackedInt32Array:
	var m := PackedInt32Array()
	m.resize(arr.size())
	m.fill(-1)
	for i in arr.size():
		if arr[i] is Dictionary and i != sin:
			var t := gira(tam(str(arr[i].id)), int(arr[i].get("r", 0)))
			for y in t.y:
				for x in t.x:
					var j := i + y * w + x
					if j < m.size() and (i % w) + x < w:
						m[j] = i
	return m

static func _entra(arr: Array, w: int, i: int, t: Vector2i, r: int, sin := -1) -> bool:
	t = gira(t, r)
	if w <= 0 or i < 0 or (i % w) + t.x > w or i + (t.y - 1) * w + t.x > arr.size():
		return false
	var m := tapadas(arr, w, sin)
	for y in t.y:
		for x in t.x:
			if m[i + y * w + x] >= 0:
				return false
	return true

## Primer lugar libre para el objeto: [casilla, girado] o [].
static func buscar(arr: Array, kind: String, id: String, w := 0) -> Array:
	if w == 0:
		w = ancho(kind)
	var t := tam(id)
	for r in (2 if t.x != t.y else 1):
		var g := gira(t, r)
		var m := tapadas(arr, w)
		for i in arr.size():
			if (i % w) + g.x > w or i + (g.y - 1) * w + g.x > arr.size():
				continue
			var ok := true
			for y in g.y:
				for x in g.x:
					if m[i + y * w + x] >= 0:
						ok = false
			if ok:
				return [i, r]
	return []

static func libres(arr: Array, w: int) -> int:
	var n := 0
	for q in tapadas(arr, w):
		n += 1 if q < 0 else 0
	return n

## Mete `n` unidades: primero completa apilados, después usa lugares libres. Devuelve cuántas quedaron afuera.
static func meter(lay: Dictionary, id: String, n: int, orden: Array) -> int:
	var lim := apila(id)
	if lim <= 0:
		return 0
	for k in orden:
		if not va_en(k, id):
			continue
		for e in lay.get(k, []):
			if n > 0 and e is Dictionary and str(e.id) == id and int(e.n) < lim:
				var q := mini(lim - int(e.n), n)
				e.n = int(e.n) + q
				n -= q
	for k in orden:
		if not va_en(k, id):
			continue
		while n > 0:
			var arr: Array = lay.get(k, [])
			var s := buscar(arr, k, id)
			if s.is_empty():
				break
			var q := mini(lim, n)
			arr[s[0]] = {"id": id, "n": q, "r": s[1]}
			n -= q
	return n

static func orden_de(id: String) -> Array:
	var t := "municion" if id.begins_with("ammo:") else str(def(id).get("type", ""))
	match t:
		"cargador": return ["vest", "belt", "bolsa", "pack"]
		"municion": return ["bolsa", "pack"]
		"medico", "explosivo", "mina": return ["belt", "vest", "bolsa", "pack"]
	return ["bolsa", "pack", "vest"]

## Lleva o une lo de una casilla a otra (de cualquier lugar a cualquier lugar). `ib` es la casilla donde cae la esquina. Si no entra derecho, prueba girado.
static func mover(lay: Dictionary, ka: String, ia: int, kb: String, ib: int) -> bool:
	var A: Array = lay.get(ka, [])
	var B: Array = lay.get(kb, [])
	if ia < 0 or ia >= A.size() or ib < 0 or ib >= B.size() or not (A[ia] is Dictionary):
		return false
	var e: Dictionary = A[ia]
	var id := str(e.id)
	if not va_en(kb, id) or (ka == kb and ia == ib):
		return false
	var w := ancho(kb)
	var sobre: int = tapadas(B, w, ia if ka == kb else -1)[ib]
	if sobre >= 0 and CARG.fisico(str(B[sobre].id)):             # balas adentro de un cargador: las sueltas, o las de otro igual (que queda vacío)
		var m: int = CARG.llenar(B[sobre], id, int(e.n))
		e.n = int(e.n) - m
		if int(e.n) <= 0 and not CARG.fisico(id):
			A[ia] = null
		return m > 0
	if sobre >= 0 and str(B[sobre].id) == id and int(B[sobre].n) < apila(id):
		var q := mini(int(e.n), apila(id) - int(B[sobre].n))
		B[sobre].n = int(B[sobre].n) + q
		e.n = int(e.n) - q
		if int(e.n) <= 0:
			A[ia] = null
		return true
	for r in [int(e.get("r", 0)), 1 - int(e.get("r", 0))]:
		if _entra(B, w, ib, tam(id), r, ia if ka == kb else -1):
			A[ia] = null
			e.r = r
			B[ib] = e
			return true
	return false

static func girar(lay: Dictionary, k: String, i: int) -> bool:
	var arr: Array = lay[k]
	var e = arr[i]
	if e is Dictionary and _entra(arr, ancho(k), i, tam(str(e.id)), 1 - int(e.get("r", 0)), i):
		e.r = 1 - int(e.get("r", 0))
		return true
	return false

# ------------------------------------------------------------------------------------------------ durante la partida

## Lo que lleva el operador manda; esto lo mantiene acomodado: saca lo que se gastó y ubica lo nuevo. Devuelve lo que no entra {id: n}.
## Los cargadores llevan dos cuentas: los de a mano son la reserva de las armas y sólo están en el chaleco y el cinturón; los de la mochila no se mueven solos.
static func acomodar(a) -> Dictionary:
	CARG.medir(a)
	var lay: Dictionary = a.layout
	for k in KINDS:
		var arr: Array = lay.get(k, [])
		arr.resize(casillas(k))
		lay[k] = arr
	var mano := CARG.en_armas(a)
	var resto := _lo_demas(a)
	for k in KINDS:
		var arr: Array = lay[k]
		for i in arr.size():
			var e = arr[i]
			if e is Dictionary:
				var id := str(e.id)
				if CARG.fisico(id) and int(e.n) <= 0:                      # un cargador vacío sigue siendo un cargador
					continue
				var de := mano if k in CARG.A_MANO and CARG.es(id) and CARG.usa(a, id) else resto
				var hay := int(de.get(id, 0))
				var q := mini(mini(int(e.n), hay), apila(id))
				if q <= 0:
					arr[i] = null
					if CARG.fisico(id):
						arr[i] = {"id": id, "n": 0, "r": 0}
				else:
					e.n = q
					de[id] = hay - q
	for id in mano:                                            # balas a mano sin casilla (se cambió de bala, se sacó el tambor): al chaleco, y si no entran a la mochila
		if int(mano[id]) > 0:
			var n := meter(lay, str(id), int(mano[id]), CARG.A_MANO)
			if n > 0:
				resto[id] = int(resto.get(id, 0)) + n
	var fuera := {}
	var l := resto.keys().filter(func(i): return int(resto[i]) > 0)
	l.sort_custom(func(x, y): return tam(str(x)).x * tam(str(x)).y > tam(str(y)).x * tam(str(y)).y)      # lo grande primero
	for id in l:
		var n := _ubicar(lay, a, str(id), int(resto[id]))
		if n > 0:
			fuera[str(id)] = n
	a.layout = lay
	CARG.asentar(a)
	for id in fuera:                                           # lo que no entró sigue contado hasta que alguien decida
		if CARG.es(id) or id.begins_with("ammo:"):
			a.inventory.items[id] = int(a.inventory.items.get(id, 0)) + int(fuera[id])
	return fuera

## Algo nuevo. Los cartuchos de escopeta y de revólver van solos a la cartuchera; las demás balas quedan sueltas hasta que se metan en un cargador. Devuelve lo que no entra.
static func _ubicar(lay: Dictionary, a, id: String, n: int) -> int:
	if id.begins_with("ammo:"):
		var c := CARG.para(a, id)
		if c != "" and not CARG.fisico(c):
			n = meter(lay, c, n, CARG.A_MANO)
	return meter(lay, id, n, orden_de(id)) if n > 0 else 0

## Lo que no está a mano en las armas: inventario, granadas y minas.
static func _lo_demas(a) -> Dictionary:
	var t := {}
	for id in a.inventory.items:
		if CARG.es(str(id)) or str(id).begins_with("ammo:") or str(def(str(id)).get("type", "")) != "llave":
			t[str(id)] = int(a.inventory.items[id])
	for g in a.grenades:
		if int(a.grenades[g]) > 0:
			t["g_" + str(g)] = int(a.grenades[g])
	if a.mines > 0:
		t["mine"] = a.mines
	return t

## Todo lo que ocupa lugar, {id: cantidad} (cargadores: «carg:…», sus balas).
static func llevado(a) -> Dictionary:
	var t := _lo_demas(a)
	var m := CARG.en_armas(a)
	for id in m:
		t[id] = int(t.get(id, 0)) + int(m[id])
	return t

## Cuántas unidades de `id` entran ahora (sin tocar nada).
static func entran(a, id: String, n: int) -> int:
	if not CARG.es(id) and not id.begins_with("ammo:") and str(def(id).get("type", "")) == "llave":
		return n
	acomodar(a)
	var lay := {}
	for k in KINDS:
		lay[k] = (a.layout[k] as Array).duplicate(true)
	return n - _ubicar(lay, a, id, n)

## Pasa al chaleco o al cinturón el cargador de esa casilla. Falso si no hay lugar.
static func a_mano(lay: Dictionary, k: String, i: int) -> bool:
	var e = lay[k][i]
	if not (e is Dictionary) or k in CARG.A_MANO:
		return false
	for q in CARG.A_MANO:
		var s := buscar(lay[q], q, str(e.id))
		if not s.is_empty():
			lay[k][i] = null
			lay[q][s[0]] = e
			return true
	return false
static func a_la_mochila(lay: Dictionary, k: String, i: int) -> bool:
	var e = lay[k][i]
	var s := buscar(lay.pack, "pack", str(e.id)) if e is Dictionary else []
	if s.is_empty():
		return false
	lay[k][i] = null
	lay.pack[s[0]] = e
	return true
## Todos los que se pueda. Devuelve cuántos pasó.
static func todos_a_mano(lay: Dictionary, sirve: Callable) -> int:
	var n := 0
	for k in ["bolsa", "pack", "caja"]:
		for i in lay[k].size():
			if lay[k][i] is Dictionary and CARG.es(str(lay[k][i].id)) and int(lay[k][i].n) > 0 and sirve.call(str(lay[k][i].id)) and a_mano(lay, k, i):
				n += 1
	return n

static func usadas(a) -> Array:
	var u := 0
	var t := 0
	for k in ["belt", "vest", "bolsa", "pack"]:
		var arr: Array = a.layout.get(k, [])
		t += arr.size()
		u += arr.size() - libres(arr, ancho(k)) if arr.size() > 0 else 0
	return [u, t]

# ------------------------------------------------------------------------------------------------ alijo

## Lo guardado en el alijo, en orden: armas, equipo, piezas, curación, munición y lo que se vende. [{t, id, n, idx?, dur?}]
const FILTROS := [["TODO", ""], ["ARMAS", "arma"], ["EQUIPO", "equipo"], ["PIEZAS", "pieza"], ["BALAS", "municion"], ["CURACIÓN", "medico"], ["VALIOSO", "valor"]]
static func clase(e: Dictionary) -> String:
	if str(e.t) == "weapon": return "arma"
	if str(e.t) == "gear": return "equipo"
	if str(e.id).begins_with("ammo:"): return "municion"
	match str(def(str(e.id)).get("type", "")):
		"arma": return "arma"
		"pieza": return "pieza"
		"medico", "explosivo", "mina": return "medico"
	return "valor"

static func del_alijo(filtro := "") -> Array:
	var out := []
	for id in Profile.owned:
		if str(Profile.equipped.get("primary", "")) != id and str(Profile.equipped.get("secondary", "")) != id:
			out.append({"t": "weapon", "id": str(id), "n": 1})
	for i in Profile.gear.size():
		out.append({"t": "gear", "idx": i, "id": str(Profile.gear[i].id), "dur": float(Profile.gear[i].dur), "col": str(Profile.gear[i].get("col", "")), "n": 1})
	var pon := func(id: String, n: int):
		var lim := maxi(apila(id), 1)
		while n > 0:
			out.append({"t": "supply", "id": id, "n": mini(n, lim)})
			n -= lim
	for id in Profile.supplies:
		pon.call(str(id), int(Profile.supplies[id]))
	for k in Profile.ammo:
		pon.call("ammo:" + str(k), int(Profile.ammo[k]))
	var ord := ["arma", "equipo", "pieza", "medico", "municion", "valor"]
	out = out.filter(func(e): return filtro == "" or clase(e) == filtro)
	for i in out.size():
		out[i]["_k"] = [ord.find(clase(out[i])), -area(out[i]), str(out[i].id), i]
	out.sort_custom(func(x, y): return x._k < y._k)
	return out

static func tam_de(e: Dictionary) -> Vector2i:
	if str(e.t) == "weapon": return tam("w_" + str(e.id))
	if str(e.t) == "gear": return tam("eq_" + str(e.id))
	return tam(str(e.id))
static func area(e: Dictionary) -> int:
	return tam_de(e).x * tam_de(e).y

static func alijo_usado() -> int:
	var n := 0
	for e in del_alijo():
		n += area(e)
	return n
static func alijo_libre() -> int:
	return Profile.stash_cap - alijo_usado()

const AMPLIAR_CR := 1500
const AMPLIAR_N := 20
const ALIJO_MAX := 400
static func ampliar() -> bool:
	var pr := precio_ampliar()
	if Profile.stash_cap >= ALIJO_MAX or Profile.credits < pr:
		return false
	Profile.credits -= pr
	Profile.stash_cap += AMPLIAR_N
	Profile.save()
	Profile.changed.emit()
	return true
static func precio_ampliar() -> int:
	return AMPLIAR_CR + maxi(Profile.stash_cap - 120, 0) / 20 * 350

## Lo acomoda por filas en una rejilla de `w` de ancho. Devuelve [[e, x, y, tamaño]…, filas].
static func empacar(l: Array, w: int) -> Array:
	var m := []
	var r := []
	for e in l:
		var t := tam_de(e)
		if t.x > w:
			t = Vector2i(t.y, t.x)
		var y := 0
		var puesto := false
		while not puesto:
			while m.size() < y + t.y:
				var f := PackedByteArray()
				f.resize(w)
				m.append(f)
			for x in w - t.x + 1:
				var ok := true
				for j in t.y:
					for i in t.x:
						if m[y + j][x + i] == 1:
							ok = false
				if ok:
					for j in t.y:
						for i in t.x:
							m[y + j][x + i] = 1
					r.append([e, x, y, t])
					puesto = true
					break
			y += 1
	return [r, m.size()]

## Carga lo razonable para salir: cargadores en el chaleco y el cinturón, curación y granadas.
const LLEVA := {"primary": 5, "secondary": 2}
static func llenar() -> void:
	al_dia()
	var lay: Dictionary = Profile.contents
	var p := str(Profile.equipped.get("primary", ""))
	var s := str(Profile.equipped.get("secondary", ""))
	for q in [["torniquete", 1], ["bandage", 3], ["inj_life", 1]]:                      # lo que corta la sangre, en el cinturón
		_pasar(lay, q[0], int(q[1]) - _hay(lay, q[0]), ["belt"])
	if p != "":
		cargar_varios(p, LLEVA.primary, ["vest"])
	if s != "":
		cargar_varios(s, LLEVA.secondary, ["vest", "belt"])
	if p != "":
		cargar_varios(p, LLEVA.primary, ["belt"])
	for q in [["torniquete", 1], ["bandage", 3], ["medkit", 1], ["inj_life", 1], ["analgesico", 1], ["surgical_kit", 1], ["inj_adrenaline", 1], ["inj_stamina", 1], ["g_frag", 2], ["g_smoke", 1], ["g_stun", 1], ["g_incendiary", 1], ["placa_rep", 1]]:
		_pasar(lay, q[0], int(q[1]) - _hay(lay, q[0]), ["belt", "vest", "bolsa", "pack"])
	Profile.save()
	Profile.changed.emit()

## Carga un cargador con balas del alijo y lo pone en el primer lugar libre de `donde`. Devuelve cuántas balas tomó (0 = sin balas o sin lugar).
static func cargar_uno(arma: String, tipo: String, donde: Array) -> int:
	var id := CARG.id_de(arma, tipo)
	var n := mini(CARG.cabe(CARG.fam(id)), en_alijo(id))
	if n <= 0:
		return 0
	for k in donde:
		var arr: Array = Profile.contents[k]
		var s := buscar(arr, k, id) if va_en(k, id) else []
		if not s.is_empty():
			arr[s[0]] = {"id": id, "n": n, "r": 0}
			del_alijo_saca(id, n)
			return n
	return 0
## Hasta tener `n` a mano: primero la bala elegida para esa arma y, si no alcanza, la que haya.
static func cargar_varios(arma: String, n: int, donde: Array) -> void:
	var tipos := [Profile.ammo_type(arma)] + CARG.ORDEN_TIPO
	for t in tipos:
		while int(CARG.cuenta(Profile.contents, arma).mano) < n and cargar_uno(arma, str(t), donde) > 0:
			pass

static func _hay(lay: Dictionary, id: String) -> int:
	var n := 0
	for k in KINDS:
		for e in lay.get(k, []):
			if e is Dictionary and str(e.id) == id:
				n += int(e.n)
	return n

static func _pasar(lay: Dictionary, id: String, n: int, orden: Array) -> int:
	n = mini(n, en_alijo(id))
	if n <= 0:
		return 0
	var queda := meter(lay, id, n, orden)
	if n > queda:
		del_alijo_saca(id, n - queda)
	return n - queda

## Del alijo a un lugar (soltado sobre una casilla, o donde entre). Devuelve cuántas pasaron.
static func guardar(id: String, n: int, kind := "", casilla := -1) -> int:
	var lay: Dictionary = Profile.contents
	n = mini(n, en_alijo(id))
	var p := 0
	if kind != "" and casilla >= 0:
		if n <= 0 or not va_en(kind, id):
			return 0
		var arr: Array = lay[kind]
		var w := ancho(kind)
		var sobre: int = tapadas(arr, w)[casilla]
		if sobre >= 0:
			if str(arr[sobre].id) == id and int(arr[sobre].n) < apila(id):
				p = mini(n, apila(id) - int(arr[sobre].n))
				arr[sobre].n = int(arr[sobre].n) + p
		else:
			for r in 2:
				if p == 0 and _entra(arr, w, casilla, tam(id), r):
					p = mini(n, apila(id))
					arr[casilla] = {"id": id, "n": p, "r": r}
		if p > 0:
			del_alijo_saca(id, p)
	else:
		p = _pasar(lay, id, n, orden_de(id) if kind == "" else [kind])
	if p > 0:
		Profile.save()
		Profile.changed.emit()
	return p

static func sacar(kind: String, i: int) -> bool:
	var arr: Array = Profile.contents[kind]
	if i < 0 or i >= arr.size() or not (arr[i] is Dictionary):
		return false
	al_alijo(str(arr[i].id), int(arr[i].n))
	arr[i] = null
	Profile.save()
	Profile.changed.emit()
	return true

# ------------------------------------------------------------------------------------------------ equipo puesto

## Cambia una pieza del cuerpo por la `idx` del alijo; lo que guardaba la vieja pasa a la nueva y lo que no entra, al alijo.
## Lo que no va junto (casco reglamentario y auriculares, bolsa grande y cinturón común…) no se pone: `por_que` lo dice.
static func por_que(idx: int) -> String:
	var p: Dictionary = Profile.gear[idx]
	return EQUIPO.choca(str(Gear.def(str(p.id)).kind), str(p.id), Profile.worn)
static func vestir(idx: int) -> bool:
	if idx < 0 or idx >= Profile.gear.size() or por_que(idx) != "":
		return false
	var p: Dictionary = Profile.gear[idx]
	var k := str(Gear.def(str(p.id)).kind)
	Profile.gear.remove_at(idx)
	if Profile.worn.get(k) is Dictionary and not EQUIPO.es_fija(str(Profile.worn[k].id)):
		Profile.gear.append(Profile.worn[k])
	Profile.worn[k] = p
	_reacomodar("bolsa" if k == "ingle" else k)
	return true
## Chaleco, cinturón y bolsa no se sacan: al quitarse uno mejor vuelve el de entrada.
static func desvestir(k: String) -> bool:
	if not (Profile.worn.get(k) is Dictionary) or EQUIPO.es_fija(str(Profile.worn[k].id)):
		return false
	if k == "belt" and EQUIPO.choca("belt", EQUIPO.FIJAS.belt, Profile.worn) != "":
		return false
	Profile.gear.append(Profile.worn[k])
	Profile.worn.erase(k)
	if EQUIPO.FIJAS.has(k):
		Profile.worn[k] = Gear.piece(EQUIPO.FIJAS[k])
	_reacomodar("bolsa" if k == "ingle" else k)
	return true
static func _reacomodar(k: String) -> void:
	if k in KINDS:
		var viejo := []
		for e in Profile.contents.get(k, []):
			if e is Dictionary:
				viejo.append(e)
		var arr := []
		arr.resize(casillas(k))
		Profile.contents[k] = arr
		viejo.sort_custom(func(x, y): return tam(str(x.id)).x * tam(str(x.id)).y > tam(str(y.id)).x * tam(str(y.id)).y)
		for e in viejo:
			var q := meter(Profile.contents, str(e.id), int(e.n), [k])
			if q > 0:
				al_alijo(str(e.id), q)
	Profile.save()
	Profile.changed.emit()
