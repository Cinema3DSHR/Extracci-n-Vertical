extends RefCounted
## PRECIOS, VENTA, REPARACIÓN Y TRUEQUE del alijo. Lo que el perfil de la APK no conoce (piezas, objetos de valor, torniquete…) se compra y se vende por acá.
## Sin class_name (paquete de código).

const REJ := preload("res://systems/inventory/rejilla.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const RI := preload("res://systems/actor/rieles.gd")
const REFUGIO := preload("res://systems/modes/refugio.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const NUEVOS := {"torniquete": 60, "analgesico": 80, "placa_rep": 240, "inj_stamina": 110}
## Lo que se cobra solo al extraer; lo demás va al alijo: se vende o se cambia (TRUEQUE).
static var precios := {}               ## los que cambió el servidor (en_linea.gd › poner_precios)
const SE_COBRA := ["coins", "cash", "oro_monedas", "oro_lingote"]

## Cartuchos de una caja y precio de compra de una unidad (0 = no se vende en la tienda).
static func caja_de(id: String) -> int:
	return int(Ammo.data().items.get(id.substr(5), {}).get("box", 20)) if id.begins_with("ammo:") else 1
## Los consumibles agregados por datos (systems/actor/curar.gd › da): van solos a la solapa CURACIÓN.
static func nuevos() -> Array:
	return Inventory.defs().keys().filter(func(i): return Inventory.def(str(i)).has("precio") and Inventory.def(str(i)).has("da"))
## Precio de hoy: con la oferta del día si la tiene.
static func precio(id: String) -> int:
	return int(round(precio_base(id) * (1.0 - Progression.deal_off(id.trim_prefix("eq_")) / 100.0)))
## Un cargador, según el arma y el tamaño (data/cargadores.json).
static func precio_carg(id: String) -> int:
	if not CARG.fisico(id):
		return 0
	var w: String = CARG.datos().tipos[id.get_slice(":", 2)][1] if CARG.datos().tipos.has(id.get_slice(":", 2)) else "m4a1"
	return roundi(float(CARG.datos().precio.get(str(Firearm.all_stats()[w].get("class", "rifle")), 80)) * float(CARG.datos().veces[CARG.letra(id)]) / 5.0) * 5
static func precio_base(id: String) -> int:
	if precios.has(id):
		return int(precios[id])
	if CARG.es(id):
		return precio_carg(id)
	if id.begins_with("ammo:"):
		return int(Ammo.data().items.get(id.substr(5), {}).get("price", 0))
	if id.begins_with("pz_"):
		return int(PZ.ficha(id.substr(3)).get("precio", 0))
	if id.begins_with("eq_"):
		return int(Gear.def(id.substr(3)).get("price", 0))
	if NUEVOS.has(id):
		return NUEVOS[id]
	if Inventory.def(id).has("precio"):                          # lo que se agregue de acá en más trae su precio en data/items.json
		return int(Inventory.def(id).precio)
	var p := Profile.supply_price(id)
	return p if p < 1 << 29 else 0

## Nivel de operador desde el que se vende. Antes de eso, sólo se consigue en la torre.
static func nivel_pide(id: String) -> int:
	if CARG.es(id):
		return {"r": 2, "a": 2, "t": 5}.get(CARG.letra(id), 1)
	if id.begins_with("pz_"):
		return [1, 1, 2, 5, 9, 14, 99][clampi(int(PZ.ficha(id.substr(3)).get("tier", 1)), 0, 6)]
	if id.begins_with("eq_"):
		var n := Progression.gear_min_level(id.substr(3))         # lo de segundo nivel (chaleco Sombra, cubre ingle, casco Vigía…) se vende desde el principio: antes, de nuevo, no había con qué cubrirse (dueño 27/12)
		return 1 if n <= 3 else n
	if id.begins_with("ammo:"):
		if id == "ammo:12ga_fl":
			return 9
		return {"in": 4, "ap": 7}.get(id.get_slice("_", id.get_slice_count("_") - 1), 1)
	return int(Inventory.def(id).get("nivel", 1))
## ¿Hay lugar en el alijo para una más?
static func entra(id: String) -> bool:
	var t := REJ.tam(id)
	if CARG.es(id):
		return REJ.alijo_libre() >= 1
	if not id.begins_with("eq_") and not id.begins_with("w_"):
		var ap := maxi(REJ.apila(id), 1)
		var hay := Profile._stash_have(id)
		return REJ.alijo_libre() >= t.x * t.y * (ceili(float(hay + caja_de(id)) / ap) - ceili(float(hay) / ap))
	return REJ.alijo_libre() >= t.x * t.y

## Cuántas compras seguidas entran en el alijo (hasta 99).
static func entran(id: String) -> int:
	var t := REJ.tam(id)
	var a := maxi(t.x * t.y, 1)
	var libre := REJ.alijo_libre()
	if id.begins_with("eq_") or id.begins_with("w_") or CARG.es(id):
		return clampi(libre / a, 0, 99)
	var ap := maxi(REJ.apila(id), 1)
	var hay := Profile._stash_have(id)
	var pilas := ceili(float(hay) / ap) + libre / a
	return clampi((pilas * ap - hay) / caja_de(id), 0, 99)
## Compra hasta `n` de una vez (la tarjeta de compra, systems/ui/comprar_ui.gd). Devuelve cuántas compró.
static func comprar_n(id: String, n: int) -> int:
	n = mini(mini(n, entran(id)), Profile.credits / maxi(precio(id), 1))
	if n <= 0 or precio(id) <= 0 or Progression.level() < nivel_pide(id):
		return 0
	Profile.credits -= precio(id) * n
	for _i in n:
		if id.begins_with("eq_"):
			Profile.gear.append(Gear.piece(id.substr(3)))
	if CARG.es(id):                                             # vienen vacíos
		MC.sumar(id, 0, n)
	elif not id.begins_with("eq_"):
		Profile._stash_add(id, caja_de(id) * n)
	_listo()
	return n
static func comprar(id: String) -> bool:
	return comprar_n(id, 1) > 0

static func comprar_paquete(b: Dictionary) -> bool:
	var p := Progression.bundle_price(b)
	if Profile.credits < p:
		return false
	Profile.credits -= p
	for id in b.items:
		Profile._stash_add(str(id), int(b.items[id]))
	_listo()
	return true
static func agrandar_caja() -> bool:
	var c := int(Profile.selected.get("caja", 0)) + 1
	if c >= REJ.CAJA_PRECIO.size() or Profile.credits < int(REJ.CAJA_PRECIO[c]):
		return false
	Profile.credits -= int(REJ.CAJA_PRECIO[c])
	Profile.selected["caja"] = c
	REJ.al_dia()
	_listo()
	return true

## Lo que dan por una entrada del alijo ({t, id, n, dur}).
static func vale(e: Dictionary) -> int:
	var id := str(e.id)
	match str(e.t):
		"carg":                                                  # con las balas que tenga
			return int(precio_carg(id) * 0.4) + (vale({"t": "supply", "id": CARG.bala(id), "n": int(e.n)}) if int(e.n) > 0 else 0)
		"weapon":                                                # con todas sus piezas, puestas y guardadas: se van con ella
			var v := 0
			for i in propias(id):
				v += int(PZ.ficha(str(i)).precio)
			return int(Profile.weapon_price(id) * 0.4) + int(v * 0.4)
		"gear":
			var d := Gear.def(id)
			return int(float(d.price) * 0.4 * (1.0 if float(d.get("dur", 0)) <= 0.0 else 0.25 + 0.75 * clampf(float(e.get("dur", d.dur)) / float(d.dur), 0.0, 1.0)))
	if id.begins_with("ammo:"):
		return int(float(precio_base(id)) / maxf(caja_de(id), 1.0) * 0.5 * int(e.n))
	var d2 := REJ.def(id)
	if str(d2.get("type", "")) in ["medico", "explosivo"] and precio_base(id) > 0:
		return int(precio_base(id) * 0.5 * int(e.n))
	return int(int(d2.get("value", 0)) * (REFUGIO.VENDE[REFUGIO.nivel("deposito")] if str(d2.get("type", "")) in ["componente", "especial"] else 1.0)) * int(e.n)

static func vender(e: Dictionary) -> int:
	var v := vale(e)
	var id := str(e.id)
	match str(e.t):
		"weapon":
			if id == str(Profile.equipped.get("primary")) or id == str(Profile.equipped.get("secondary")) or not Profile.owned.has(id):
				return -1
			if MC.fisica(id) and not MC.puesto(id).is_empty():      # el cargador se queda con vos
				MC.sumar(str(MC.puesto(id).id), int(MC.puesto(id).n))
			MC.olvidar(id)
			Profile.owned.erase(id)
			Profile.selected.erase("pz:" + id)
			Profile.selected.erase("pzt:" + id)
		"gear":
			if int(e.idx) < 0 or int(e.idx) >= Profile.gear.size():
				return -1
			Profile.gear.remove_at(int(e.idx))
		"carg":
			var l: Array = MC.lista()
			if int(e.idx) >= l.size() or str(l[int(e.idx)].id) != id or int(l[int(e.idx)].n) != int(e.n):
				return -1
			l.remove_at(int(e.idx))
		_:
			if Profile._stash_have(id) < int(e.n):
				return -1
			Profile._stash_take(id, int(e.n))
	Profile.credits += v
	_listo()
	return v

## Todo lo que sólo sirve para vender (o para el trueque). Lo que pide la próxima mejora del refugio se aparta: «vender todo» no se lo lleva.
static func valioso() -> Array:
	return Profile.supplies.keys().filter(func(id): return REJ.clase({"t": "supply", "id": str(id)}) == "valor").map(func(id): return {"t": "supply", "id": str(id), "n": int(Profile.supplies[id]) - REFUGIO.pide(str(id))}).filter(func(e): return e.n > 0)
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

## Lo que se puede arreglar: lo puesto primero, después lo del alijo. [{p, donde, cr}]
static func gastados() -> Array:
	var o := []
	for k in Profile.worn:
		if costo_reparar(Profile.worn[k]) > 0:
			o.append({"p": Profile.worn[k], "donde": "puesto", "cr": costo_reparar(Profile.worn[k])})
	for i in Profile.gear.size():
		if costo_reparar(Profile.gear[i]) > 0:
			o.append({"p": Profile.gear[i], "donde": "alijo%d" % i, "cr": costo_reparar(Profile.gear[i])})
	return o
static func costo_reparar(p) -> int:
	if not (p is Dictionary):
		return 0
	var d := Gear.def(str(p.id))
	if float(d.get("dur", 0)) <= 0.0:
		return 0
	return int(ceil((1.0 - float(p.dur) / float(d.dur)) * float(d.price) * 0.35 * (1.0 - REFUGIO.ARREGLO[REFUGIO.nivel("taller")])))
static func reparar(p) -> bool:
	var c := costo_reparar(p)
	if c <= 0 or Profile.credits < c:
		return false
	Profile.credits -= c
	p.dur = float(Gear.def(str(p.id)).dur)
	_listo()
	return true

# ------------------------------------------------------------------------------------------------ piezas de las armas propias
#
# CADA ARMA LLEVA LAS SUYAS (dueño 25/12/2026: «cada arma se edita por separado… otra arma no la ocupa»). `selected["pz:"+arma]` = lo que tiene puesto;
# `selected["pzt:"+arma]` = todas las que son de ella, puestas o guardadas. Una pieza suelta (comprada en la tienda o traída de la torre) se puede poner en cualquier
# arma que la admita, una sola vez: desde ahí es de esa arma. Sacarla la guarda con el arma; volver a ponérsela no cuesta nada.
# EL CARGADOR NO ES UNA PIEZA DEL ARMA: es un objeto aparte (systems/inventory/mis_cargadores.gd). `piezas()` agrega el que tenga puesto, para verlo; acá no se guarda, ni se compra como mejora.
static func sin_carg(pz: Dictionary) -> Dictionary:
	pz = pz.duplicate()
	pz.erase("carg")
	return pz
static func es_carg(pieza: String) -> bool:
	return str(PZ.ficha(pieza).get("s", "")) == "carg"

static func piezas(arma: String) -> Dictionary:
	var g: Dictionary = Profile.selected.get("pz:" + arma, {})
	var pz := PZ.limpias(arma, g)
	var suyas: Array = Profile.selected.get("pzt:" + arma, [])                  # las guardadas con ella que dejaron de ir en esta arma (0.99.13), también al alijo
	var fuera := suyas.filter(func(i): return not PZ.ficha(str(i)).is_empty() and not PZ.le_va(arma, str(i)) and not str(i).begins_with("laser"))
	if not fuera.is_empty():
		for i in fuera:
			if not i in g.values():
				Profile._stash_add("pz_" + str(i), 1)
		Profile.selected["pzt:" + arma] = suyas.filter(func(i): return not i in fuera)
		Profile.save()
	if pz.size() < g.size():                            # lo que ya no entra en esta arma (el láser en un fusil de precisión, desde la 0.99.3) vuelve al alijo
		for l in g:
			if not str(g[l]) in pz.values() and not (str(g[l]) == "laser_v" and pz.has("laser")) and not PZ.ficha(str(g[l])).is_empty():
				Profile._stash_add("pz_" + str(g[l]), 1)
		_fijar(arma, pz)
		Profile.save()
	return MC.con_puesto(arma, pz)
static func _fijar(arma: String, pz: Dictionary) -> void:
	pz = sin_carg(pz)
	if pz.is_empty():
		Profile.selected.erase("pz:" + arma)
	else:
		Profile.selected["pz:" + arma] = pz
	for i in PZ.puestas(pz):
		es_de(arma, str(i))

## Todas las piezas de esa arma (las puestas también).
static func propias(arma: String) -> Array:
	var o: Array = (Profile.selected.get("pzt:" + arma, []) as Array).filter(func(i): return not PZ.ficha(str(i)).is_empty() and PZ.le_va(arma, str(i)))
	for i in PZ.puestas(sin_carg(piezas(arma))):
		if not i in o:
			o.append(i)
	return o
## La pieza queda en esa arma. Falso si ya tenía una igual.
static func es_de(arma: String, pieza: String) -> bool:
	if es_carg(pieza):
		return false
	var l: Array = Profile.selected.get("pzt:" + arma, [])
	if pieza in l:
		return false
	Profile.selected["pzt:" + arma] = l + [pieza]
	return true
## Se perdió el arma: se van las que tenía puestas; las guardadas esperan a que consigas otra igual.
static func perder(arma: String, puestas: Array) -> void:
	var l: Array = (Profile.selected.get("pzt:" + arma, []) as Array).filter(func(i): return not i in puestas)
	Profile.selected.erase("pz:" + arma)
	MC.olvidar(arma)
	if l.is_empty():
		Profile.selected.erase("pzt:" + arma)
	else:
		Profile.selected["pzt:" + arma] = l

## Pone una pieza en su lugar natural: propia del arma (gratis) o suelta del alijo (queda de esta arma). La que estaba se guarda con el arma.
static func montar(arma: String, pieza: String) -> bool:
	REJ.al_dia()
	var r := RI.natural(arma, piezas(arma), pieza)
	return str(r.no) == "" and dejar(arma, r.pz)
## Deja el arma con esas piezas, cada una en su riel (systems/actor/rieles.gd). Todas tienen que ser de ella o estar sueltas en el alijo: no cobra nada.
static func dejar(arma: String, pz: Dictionary) -> bool:
	REJ.al_dia()
	pz = sin_carg(PZ.limpias(arma, pz))
	var antes := sin_carg(piezas(arma))
	var mias := propias(arma)
	var sueltas := PZ.puestas(pz).filter(func(i): return not i in mias)
	if sueltas.any(func(i): return Profile._stash_have("pz_" + str(i)) < 1):
		return false
	for i in sueltas:
		Profile._stash_take("pz_" + str(i), 1)
	for i in PZ.puestas(antes):
		es_de(arma, str(i))
	if pz.has("laser") and str(pz.laser) != str(antes.get("laser", "")):
		Settings.laser = true                           # recién puesto, prendido
	_fijar(arma, pz)                                    # si cambió la mira y la segunda ya no va, queda guardada con el arma
	_listo()
	return true
## Comprar lo que falte de ese conjunto y dejarlo puesto: no pasa por el alijo. Todo o nada.
static func comprar_piezas(arma: String, pz: Dictionary) -> bool:
	pz = sin_carg(PZ.limpias(arma, pz))
	var l := PZ.puestas(pz)
	var v := 0
	for i in l:
		v += cuesta(arma, str(i))
	if Profile.credits < v or not l.all(func(i): return se_puede(arma, str(i))):
		return false
	Profile.credits -= v
	for i in l:
		if cuesta(arma, str(i)) > 0:
			es_de(arma, str(i))
	return dejar(arma, pz)
## Comprar una sola para un arma y dejarla puesta.
static func comprar_para(arma: String, pieza: String) -> bool:
	if precio("pz_" + pieza) <= 0 or pieza in propias(arma) or Profile.credits < precio("pz_" + pieza) or Progression.level() < nivel_pide("pz_" + pieza):
		return false
	var r := RI.natural(arma, piezas(arma), pieza)
	if str(r.no) != "":
		return false
	Profile.credits -= precio("pz_" + pieza)
	es_de(arma, pieza)
	return dejar(arma, r.pz)
## COMPRARLA YA EQUIPADA (dueño 25/12/2026: «revisá cómo hace Black Veil para comprar armas equipadas en el momento»): en el banco se arma antes de pagar y se
## compra todo junto. `RECOM` = lo que se propone para cada tipo de arma, lo que más se nota primero y, por lugar, de lo mejor a lo más barato.
const RECOM := {
	"pistol": [["mira_rmr"], ["carg_amp"], ["laser_p"]],
	"smg": [["mira_holo", "mira_abierta", "mira_rmr"], ["grip_v"], ["carg_amp"], ["laser_s"], ["silenciador", "apagallamas"]],
	"rifle": [["mira_holo", "mira_punto", "mira_rmr"], ["grip_a", "grip_v"], ["carg_amp"], ["freno", "apagallamas"]],
	"shotgun": [["mira_rmr"], ["culata_cant"], ["carg_amp"], ["laser_e"]],
	"dmr": [["mira_prisma", "mira_punto"], ["freno", "apagallamas"], ["bipode", "grip_v"], ["carg_amp"]],
	"sniper": [["mira_larga", "mira_prisma"], ["bipode"], ["freno"], ["culata_cant"]]}
## Lo que cuesta ponerle esa pieza a esa arma: nada si ya era de ella o si hay una suelta en el alijo. Un cargador, lo que vale uno.
static func cuesta(arma: String, pieza: String) -> int:
	if es_carg(pieza):
		return precio(CARG.id_de(arma, "std", str(CARG.PIEZA.find_key(pieza))))
	return 0 if pieza in propias(arma) or Profile._stash_have("pz_" + pieza) > 0 else precio("pz_" + pieza)
static func se_puede(arma: String, pieza: String) -> bool:
	return PZ.le_va(arma, pieza) and (cuesta(arma, pieza) == 0 or Progression.level() >= nivel_pide(CARG.id_de(arma, "std", str(CARG.PIEZA.find_key(pieza))) if es_carg(pieza) else "pz_" + pieza))
static func recomendada(arma: String, plata: int) -> Dictionary:
	var o := {}
	for l in RECOM.get(str(Firearm.all_stats()[arma].get("class", "rifle")), []):
		for i in l:
			if se_puede(arma, i) and cuesta(arma, i) <= plata:
				plata -= cuesta(arma, i)
				o[str(PZ.ficha(i).s)] = i
				break
	return o
static func precio_asi(arma: String, pz: Dictionary) -> int:
	var v := Profile.weapon_price(arma)
	for i in PZ.puestas(pz):
		v += cuesta(arma, str(i))
	return v
## Compra el arma con esas piezas puestas. Falso si no alcanza, no hay lugar o alguna no se puede: no se cobra nada.
static func comprar_asi(arma: String, pz: Dictionary) -> bool:
	if Profile.credits < precio_asi(arma, pz) or not PZ.puestas(pz).all(func(i): return se_puede(arma, str(i))) or not Profile.buy_weapon(arma):
		return false
	Profile.credits -= cuesta(arma, str(pz.carg)) if pz.has("carg") else 0
	MC.estrenar(arma, CARG.letra_pz(pz))
	return comprar_piezas(arma, pz)                     # una que ya tenía de antes y en esta compra no se eligió queda guardada con el arma
static func desmontar(arma: String, lugar: String) -> bool:
	REJ.al_dia()
	var pz := sin_carg(piezas(arma))
	if not pz.has(lugar):
		return false
	es_de(arma, str(pz[lugar]))
	pz.erase(lugar)
	_fijar(arma, PZ.limpias(arma, pz))
	_listo()
	return true

# ------------------------------------------------------------------------------------------------ trueque (data/trueques.json)

static var _tr := []
static func trueques() -> Array:
	if _tr.is_empty():
		_tr = JSON.parse_string(FileAccess.get_file_as_string("res://data/trueques.json")).lista
	return _tr.map(func(t): return t if not es_carg(str(t.da).trim_prefix("pz_")) else t.merged({"da": de_tamano(str(CARG.PIEZA.find_key(str(t.da).substr(3))))}, true))
## Un cargador de ese tamaño para la primera de tus armas que lo use.
static func de_tamano(tam: String) -> String:
	var w := MC.para_mi(tam)
	return CARG.id_de(w if w != "" else "m4a1", "std", tam)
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
	elif CARG.es(d):
		MC.sumar(d, 0, int(t.n))
	else:
		Profile._stash_add(d, int(t.n))
	_listo()
	return true

static func _listo() -> void:
	Profile.save()
	Profile.changed.emit()
