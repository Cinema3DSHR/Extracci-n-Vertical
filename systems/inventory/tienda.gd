extends RefCounted
## PRECIOS, VENTA, REPARACIÓN Y TRUEQUE del alijo. Lo que el perfil de la APK no conoce (piezas, objetos de valor, torniquete…) se compra y se vende por acá.
## Sin class_name (paquete de código).

const REJ := preload("res://systems/inventory/rejilla.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const NUEVOS := {"torniquete": 60, "analgesico": 80, "placa_rep": 240}
## Lo que se cobra solo al extraer; lo demás va al alijo: se vende o se cambia (TRUEQUE).
const SE_COBRA := ["coins", "cash", "oro_monedas", "oro_lingote"]

## Cartuchos de una caja y precio de compra de una unidad (0 = no se vende en la tienda).
static func caja_de(id: String) -> int:
	return int(Ammo.data().items.get(id.substr(5), {}).get("box", 20)) if id.begins_with("ammo:") else 1
static func precio(id: String) -> int:
	if id.begins_with("ammo:"):
		return int(Ammo.data().items.get(id.substr(5), {}).get("price", 0))
	if id.begins_with("pz_"):
		return int(PZ.ficha(id.substr(3)).get("precio", 0))
	if id.begins_with("eq_"):
		return int(Gear.def(id.substr(3)).get("price", 0))
	if NUEVOS.has(id):
		return NUEVOS[id]
	var p := Profile.supply_price(id)
	return p if p < 1 << 29 else 0

static func comprar(id: String) -> bool:
	var p := precio(id)
	if p <= 0 or Profile.credits < p:
		return false
	Profile.credits -= p
	if id.begins_with("eq_"):
		Profile.gear.append(Gear.piece(id.substr(3)))
	else:
		Profile._stash_add(id, caja_de(id))
	_listo()
	return true

## Lo que dan por una entrada del alijo ({t, id, n, dur}).
static func vale(e: Dictionary) -> int:
	var id := str(e.id)
	match str(e.t):
		"weapon": return int(Profile.weapon_price(id) * 0.4) + int(PZ.valor(piezas(id)) * 0.4)
		"gear":
			var d := Gear.def(id)
			return int(float(d.price) * 0.4 * (1.0 if float(d.get("dur", 0)) <= 0.0 else 0.25 + 0.75 * clampf(float(e.get("dur", d.dur)) / float(d.dur), 0.0, 1.0)))
	if id.begins_with("ammo:"):
		return int(float(precio(id)) / maxf(caja_de(id), 1.0) * 0.5 * int(e.n))
	var d2 := REJ.def(id)
	if str(d2.get("type", "")) in ["medico", "explosivo"] and precio(id) > 0:
		return int(precio(id) * 0.5 * int(e.n))
	return int(d2.get("value", 0)) * int(e.n)

static func vender(e: Dictionary) -> int:
	var v := vale(e)
	var id := str(e.id)
	match str(e.t):
		"weapon":
			if id == str(Profile.equipped.get("primary")) or id == str(Profile.equipped.get("secondary")) or not Profile.owned.has(id):
				return -1
			Profile.owned.erase(id)
			Profile.selected.erase("pz:" + id)
		"gear":
			if int(e.idx) < 0 or int(e.idx) >= Profile.gear.size():
				return -1
			Profile.gear.remove_at(int(e.idx))
		_:
			if Profile._stash_have(id) < int(e.n):
				return -1
			Profile._stash_take(id, int(e.n))
	Profile.credits += v
	_listo()
	return v

## Todo lo que sólo sirve para vender (o para el trueque).
static func valioso() -> Array:
	return Profile.supplies.keys().filter(func(id): return REJ.clase({"t": "supply", "id": str(id)}) == "valor").map(func(id): return {"t": "supply", "id": str(id), "n": int(Profile.supplies[id])})
static func total_valioso() -> int:
	var v := 0
	for e in valioso():
		v += vale(e)
	return v
static func vender_valioso() -> int:
	var v := 0
	for e in valioso():
		v += vale(e)
		Profile._stash_take(e.id, e.n)
	Profile.credits += v
	_listo()
	return v

# ------------------------------------------------------------------------------------------------ reparar

static func costo_reparar(p) -> int:
	if not (p is Dictionary):
		return 0
	var d := Gear.def(str(p.id))
	if float(d.get("dur", 0)) <= 0.0:
		return 0
	return int(ceil((1.0 - float(p.dur) / float(d.dur)) * float(d.price) * 0.35))
static func reparar(p) -> bool:
	var c := costo_reparar(p)
	if c <= 0 or Profile.credits < c:
		return false
	Profile.credits -= c
	p.dur = float(Gear.def(str(p.id)).dur)
	_listo()
	return true

# ------------------------------------------------------------------------------------------------ piezas de las armas propias

static func piezas(arma: String) -> Dictionary:
	return PZ.limpias(arma, Profile.selected.get("pz:" + arma, {}))
static func _fijar(arma: String, pz: Dictionary) -> void:
	if pz.is_empty():
		Profile.selected.erase("pz:" + arma)
	else:
		Profile.selected["pz:" + arma] = pz
## Monta una pieza suelta del alijo; la que estaba vuelve al alijo.
static func montar(arma: String, pieza: String) -> bool:
	if Profile._stash_have("pz_" + pieza) < 1 or not PZ.admite(arma, pieza):
		return false
	var pz := piezas(arma)
	var l := str(PZ.ficha(pieza).s)
	Profile._stash_take("pz_" + pieza, 1)
	if pz.has(l):
		Profile._stash_add("pz_" + str(pz[l]), 1)
	pz[l] = pieza
	_fijar(arma, pz)
	_listo()
	return true
static func desmontar(arma: String, lugar: String) -> bool:
	var pz := piezas(arma)
	if not pz.has(lugar):
		return false
	Profile._stash_add("pz_" + str(pz[lugar]), 1)
	pz.erase(lugar)
	_fijar(arma, pz)
	_listo()
	return true

# ------------------------------------------------------------------------------------------------ trueque (data/trueques.json)

static var _tr := []
static func trueques() -> Array:
	if _tr.is_empty():
		_tr = JSON.parse_string(FileAccess.get_file_as_string("res://data/trueques.json")).lista
	return _tr
static func puede_trueque(t: Dictionary) -> bool:
	if str(t.da) == "caja" and int(Profile.selected.get("caja", 0)) != int(t.n) - 1:
		return false
	for id in t.pide:
		if Profile._stash_have(str(id)) < int(t.pide[id]):
			return false
	return true
static func trocar(t: Dictionary) -> bool:
	if not puede_trueque(t):
		return false
	for id in t.pide:
		Profile._stash_take(str(id), int(t.pide[id]))
	var d := str(t.da)
	if d == "caja":
		Profile.selected["caja"] = int(t.n)
		REJ.al_dia()
	elif d.begins_with("eq_"):
		Profile.gear.append(Gear.piece(d.substr(3)))
	else:
		Profile._stash_add(d, int(t.n))
	_listo()
	return true

static func _listo() -> void:
	Profile.save()
	Profile.changed.emit()
