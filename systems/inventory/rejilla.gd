extends RefCounted
## REJILLA (dueño 25/12/2026: «un arma ocupa 6 slots», mochila, cinturón médico, cajita de seguridad, alijo): cada objeto tiene tamaño y se acomoda en casillas.
## Trabaja sobre los mismos arreglos de siempre (Profile.contents y Actor.layout): el arreglo tiene una entrada por casilla y el objeto vive en la de arriba a la
## izquierda como {id, n, r} (r = 1: girado). Qué va en cada lugar:
##   cinturón  lo que se usa rápido: vendas, torniquete, botiquín, inyecciones y granadas · se salva si te bajan
##   chaleco   cargadores, curación, granadas y piezas chicas
##   mochila   todo, también armas (fusil 3×2)
##   caja      la caja de seguridad: 2×2, cualquier cosa menos armas y equipo · no se pierde nunca
## Sin class_name (paquete de código).

const PZ := preload("res://systems/actor/piezas.gd")
const KINDS := ["belt", "vest", "pack", "caja"]
const NOMBRE := {"belt": "CINTURÓN", "vest": "CHALECO", "pack": "MOCHILA", "caja": "CAJA DE SEGURIDAD"}
const ANCHO := {"vest": 4, "belt": 6, "pack": 6, "caja": 2}
const ALIJO_AN := 10
## Lo que no es de 1×1.
const TAM := {"medkit": Vector2i(2, 1), "surgical_kit": Vector2i(2, 1), "oro_lingote": Vector2i(2, 1), "cuadro": Vector2i(3, 1), "notebook": Vector2i(2, 2),
	"placa_video": Vector2i(2, 1), "prototipo": Vector2i(2, 2), "whisky": Vector2i(1, 2), "herramienta": Vector2i(2, 1),
	"placa_rep": Vector2i(2, 1), "servidor_nucleo": Vector2i(2, 2), "maletin": Vector2i(3, 2), "muestra": Vector2i(2, 1), "camara": Vector2i(2, 1)}
const TAM_EQUIPO := {"helmet": Vector2i(2, 2), "vest": Vector2i(3, 3), "pack": Vector2i(3, 3), "belt": Vector2i(2, 1), "lateral": Vector2i(2, 1), "cuello": Vector2i(2, 1),
	"hombros": Vector2i(2, 1), "ingle": Vector2i(2, 1)}

static func def(id: String) -> Dictionary:
	if "+" in id:
		PZ.registrar(id)
	return Inventory.def("ammo_" + id.substr(5) if id.begins_with("ammo:") else id)

static func tam(id: String) -> Vector2i:
	if id.begins_with("ammo:"):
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
		"pieza": return Vector2i(2, 1) if str(d.pieza) in ["silenciador", "canon_largo", "canon_pesado", "mira_larga", "mira_lpvo", "mira_term", "carg_tambor", "culata_pleg"] else Vector2i.ONE
	return Vector2i.ONE

static func gira(t: Vector2i, r: int) -> Vector2i:
	return Vector2i(t.y, t.x) if r == 1 else t

## Cuántos entran en una casilla (apilado).
static func apila(id: String) -> int:
	if id.begins_with("ammo:"):
		return Carry.AMMO_STACK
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
		"belt": return t in ["medico", "explosivo", "mina"]
		"vest": return t in ["municion", "medico", "explosivo", "mina", "pieza", "llave"]
		"caja": return not t in ["arma", "equipo"]
	return false

# ------------------------------------------------------------------------------------------------ medidas de cada lugar

static func casillas(kind: String) -> int:
	if kind == "caja":
		return caja_lado().x * caja_lado().y
	return Gear.slots_of(Profile.worn.get(kind))
static func ancho(kind: String) -> int:
	if kind == "caja":
		return caja_lado().x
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
## El perfil al día: lugares del largo que corresponde, la caja, y el alijo contado en casillas (antes eran 30 lugares).
static func al_dia() -> void:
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
					Profile._stash_add(str(e.id), int(e.n))
				else:
					e.r = s[1]
					v[s[0]] = e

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
		"municion": return ["vest", "pack"]
		"medico", "explosivo", "mina": return ["belt", "vest", "pack"]
	return ["pack", "vest"]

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
static func acomodar(a) -> Dictionary:
	var lay: Dictionary = a.layout
	for k in KINDS:
		var arr: Array = lay.get(k, [])
		arr.resize(casillas(k))
		lay[k] = arr
	var resto := llevado(a)
	for k in KINDS:
		var arr: Array = lay[k]
		for i in arr.size():
			var e = arr[i]
			if e is Dictionary:
				var hay := int(resto.get(str(e.id), 0))
				var q := mini(int(e.n), hay)
				if q <= 0:
					arr[i] = null
				else:
					e.n = q
					resto[str(e.id)] = hay - q
	var fuera := {}
	var l := resto.keys().filter(func(i): return int(resto[i]) > 0)
	l.sort_custom(func(x, y): return tam(str(x)).x * tam(str(x)).y > tam(str(y)).x * tam(str(y)).y)      # lo grande primero
	for id in l:
		var n := meter(lay, str(id), int(resto[id]), orden_de(str(id)))
		if n > 0:
			fuera[str(id)] = n
	a.layout = lay
	return fuera

## Todo lo que ocupa lugar, {id: cantidad} (la munición, «ammo:<calibre>_<tipo>»).
static func llevado(a) -> Dictionary:
	var t := Carry.totals(a)
	for id in a.inventory.items:
		if str(def(str(id)).get("type", "")) == "llave":
			t.erase(str(id))
	return t

## Cuántas unidades de `id` entran ahora (sin tocar nada).
static func entran(a, id: String, n: int) -> int:
	if str(def(id).get("type", "")) == "llave" and not id.begins_with("ammo:"):
		return n
	acomodar(a)
	var lay := {}
	for k in KINDS:
		lay[k] = (a.layout[k] as Array).duplicate(true)
	return n - meter(lay, id, n, orden_de(id))

static func usadas(a) -> Array:
	var u := 0
	var t := 0
	for k in ["belt", "vest", "pack"]:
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
		out.append({"t": "gear", "idx": i, "id": str(Profile.gear[i].id), "dur": float(Profile.gear[i].dur), "n": 1})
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

## Carga lo razonable para salir: balas del tipo elegido, curación en el cinturón y granadas.
static func llenar() -> void:
	al_dia()
	var lay: Dictionary = Profile.contents
	for s in ["primary", "secondary"]:
		var w := str(Profile.equipped.get(s, ""))
		if w == "":
			continue
		var key := Ammo.item_id(w, Profile.ammo_type(w))
		var quiere := int(Firearm.all_stats()[w].mag) * (8 if Ammo.is_shotgun(w) else (5 if s == "primary" else 3))
		_pasar(lay, "ammo:" + key, quiere - _hay(lay, "ammo:" + key), ["vest", "pack"])
	for q in [["torniquete", 1], ["bandage", 3], ["medkit", 1], ["inj_life", 1], ["analgesico", 1], ["surgical_kit", 1], ["inj_adrenaline", 1], ["g_frag", 2], ["g_smoke", 1], ["g_stun", 1], ["g_incendiary", 1], ["placa_rep", 1]]:
		_pasar(lay, q[0], int(q[1]) - _hay(lay, q[0]), ["belt", "vest", "pack"])
	Profile.save()
	Profile.changed.emit()

static func _hay(lay: Dictionary, id: String) -> int:
	var n := 0
	for k in KINDS:
		for e in lay.get(k, []):
			if e is Dictionary and str(e.id) == id:
				n += int(e.n)
	return n

static func _pasar(lay: Dictionary, id: String, n: int, orden: Array) -> int:
	n = mini(n, Profile._stash_have(id))
	if n <= 0:
		return 0
	var queda := meter(lay, id, n, orden)
	if n > queda:
		Profile._stash_take(id, n - queda)
	return n - queda

## Del alijo a un lugar (soltado sobre una casilla, o donde entre). Devuelve cuántas pasaron.
static func guardar(id: String, n: int, kind := "", casilla := -1) -> int:
	var lay: Dictionary = Profile.contents
	n = mini(n, Profile._stash_have(id))
	var p := 0
	if kind != "" and casilla >= 0:
		if n <= 0 or not va_en(kind, id):
			return 0
		var arr: Array = lay[kind]
		var w := ancho(kind)
		var sobre: int = tapadas(arr, w)[casilla]
		if sobre >= 0:
			if str(arr[sobre].id) == id:
				p = mini(n, apila(id) - int(arr[sobre].n))
				arr[sobre].n = int(arr[sobre].n) + p
		else:
			for r in 2:
				if p == 0 and _entra(arr, w, casilla, tam(id), r):
					p = mini(n, apila(id))
					arr[casilla] = {"id": id, "n": p, "r": r}
		if p > 0:
			Profile._stash_take(id, p)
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
	Profile._stash_add(str(arr[i].id), int(arr[i].n))
	arr[i] = null
	Profile.save()
	Profile.changed.emit()
	return true

# ------------------------------------------------------------------------------------------------ equipo puesto

## Cambia una pieza del cuerpo por la `idx` del alijo; lo que guardaba la vieja pasa a la nueva y lo que no entra, al alijo.
static func vestir(idx: int) -> bool:
	if idx < 0 or idx >= Profile.gear.size():
		return false
	var p: Dictionary = Profile.gear[idx]
	var k := str(Gear.def(str(p.id)).kind)
	Profile.gear.remove_at(idx)
	if Profile.worn.get(k) is Dictionary:
		Profile.gear.append(Profile.worn[k])
	Profile.worn[k] = p
	_reacomodar(k)
	return true
static func desvestir(k: String) -> bool:
	if not (Profile.worn.get(k) is Dictionary):
		return false
	Profile.gear.append(Profile.worn[k])
	Profile.worn.erase(k)
	_reacomodar(k)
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
				Profile._stash_add(str(e.id), q)
	Profile.save()
	Profile.changed.emit()
