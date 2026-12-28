extends RefCounted
## CON QUÉ SE ENTRA A LAS PARTIDAS RÁPIDAS (todo lo que no es extracción). Dueño 25/12/2026: «separá extracción de los otros modos, es un mundo aparte».
##   * ARMAS Y PROTECCIÓN: las mismas que tenés para la extracción, elegidas aparte (`selected.rap_eq`). Acá no se pierden ni se gastan: un chaleco a la mitad entra a la mitad y
##     en cada vida vuelve a la mitad. Si no te queda ninguna, el M4A1 y la M1911 de fábrica están siempre. Sin casco ni chaleco también se puede ir: se nota.
##   * LO QUE SE GASTA: jeringas, granadas y balas especiales salen de una BOLSA propia (`selected.rap`), separada del alijo: lo de curarte en la extracción no se toca. Cada jugador
##     arranca con 100 jeringas. Sólo se descuenta lo que de verdad usaste. La bala común no se acaba nunca.
##   * Por vida entra un tope de cada cosa (data/economy.json › rapidas); al morir, o en cada ronda, se vuelve a cargar. Pasando por encima de un caído se recuperan balas.
##   * En PRÁCTICA y en el recorrido libre no se gasta nada.
## En EXTRACCIÓN es al revés: se lleva lo del alijo, se gasta y se pierde (systems/torre/llevar.gd). Sin class_name (paquete de código).
const PZ := preload("res://systems/actor/piezas.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const DE_FABRICA := {"primary": "m4a1", "secondary": "m1911"}
const GRANADAS := ["frag", "smoke", "stun", "incendiary"]
const ESPECIALES := ["hp", "tr", "fl", "in", "ap"]
## Balas por vida, contando las del cargador.
const TOPE := {"rifle": 120, "smg": 120, "dmr": 60, "sniper": 30, "shotgun": 40, "pistol": 48}
const PARTE := {"std": 1.0, "hp": 1.0, "tr": 1.0, "fl": 0.75, "in": 0.75, "ap": 0.5}
const PARTE_12 := {"std": 1.0, "hp": 0.6, "tr": 0.6, "in": 0.5, "ap": 0.4, "fl": 0.2}
## Qué llevan los demás, según tu nivel: [desde qué nivel, cascos, chalecos]. («» = nada.) Compañeros y rivales por igual.
const RIVALES := [[1, ["gorro_1", "", "helmet_1"], ["vest_1"]], [3, ["gorro_2", "helmet_1", "helmet_1"], ["vest_1", "vest_2"]], [7, ["helmet_1", "helmet_1", "helmet_3"], ["vest_2", "vest_2", "vest_3"]],
	[13, ["helmet_1", "helmet_3", "helmet_3"], ["vest_2", "vest_3", "vest_3", "vest_4"]]]

static func reglas() -> Dictionary:
	return Progression.cfg("rapidas")

# ------------------------------------------------------------------------------------------------ la bolsa

static func bolsa() -> Dictionary:
	if not Profile.selected.get("rap") is Dictionary:
		Profile.selected["rap"] = (reglas().bienvenida as Dictionary).duplicate()
		Profile.save()
	return Profile.selected["rap"]
static func hay(id: String) -> int:
	return int(bolsa().get(id, 0))
static func sumar(id: String, n: int) -> void:
	bolsa()[id] = maxi(hay(id) + n, 0)
static func id_bala(arma: String, tipo: String) -> String:
	return "ammo:" + Ammo.item_id(arma, tipo)

# ------------------------------------------------------------------------------------------------ lo elegido

static func _eq() -> Dictionary:
	if not Profile.selected.get("rap_eq") is Dictionary:
		Profile.selected["rap_eq"] = {}
	return Profile.selected["rap_eq"]
static func _listo() -> void:
	Profile.save()
	Profile.changed.emit()

## El arma de ese lugar: la elegida si sigue siendo tuya; si no elegiste, la de la extracción; si no te queda ninguna, la de fábrica.
static func arma(lugar: String) -> String:
	for id in [str(_eq().get(lugar, "")), str(Profile.equipped.get(lugar, ""))]:
		if id != "" and Firearm.all_stats().has(id) and Profile.owned.has(id) and Profile.slot_for(id) == lugar:
			return id
	return DE_FABRICA[lugar]
static func elegir_arma(id: String) -> void:
	_eq()[Profile.slot_for(id)] = id
	_listo()
## Tus armas de ese lugar; las de fábrica primero.
static func armas(lugar: String) -> Array:
	var o := Profile.owned.filter(func(i): return Firearm.all_stats().has(str(i)) and Profile.slot_for(str(i)) == lugar and str(i) != DE_FABRICA[lugar])
	o.sort_custom(func(x, y): return Profile.weapon_price(x) > Profile.weapon_price(y))
	return [DE_FABRICA[lugar]] + o

## La bala elegida para esa arma en las rápidas, si te quedan; si no, la común.
static func bala(arma_: String, gasta := true) -> String:
	var b = _eq().get("bala", {})
	var t := str(b.get(arma_, "std")) if b is Dictionary else "std"
	return t if t != "std" and Ammo.data().items.has(Ammo.item_id(arma_, t)) and (not gasta or hay(id_bala(arma_, t)) > 0) else "std"
static func elegir_bala(arma_: String, t: String) -> void:
	if not _eq().get("bala") is Dictionary:
		_eq()["bala"] = {}
	_eq().bala[arma_] = t
	_listo()
static func tope(arma_: String, tipo: String) -> int:
	var b := float(TOPE.get(str(Firearm.all_stats()[arma_].get("class", "rifle")), 120))
	return roundi(b * float((PARTE_12 if Ammo.is_shotgun(arma_) else PARTE).get(tipo, 1.0)))

## Las piezas de protección que tenés de ese tipo, puestas en la extracción o en el alijo; la que más aguanta primero.
static func piezas(k: String) -> Array:
	var o := []
	if Profile.worn.get(k) is Dictionary:
		o.append(Profile.worn[k])
	for q in Profile.gear:
		if q is Dictionary and str(Gear.def(str(q.id)).get("kind", "")) == k:
			o.append(q)
	o.sort_custom(func(x, y): return [float(PROTE.CLASE.get(str(x.id), 0.0)), float(x.dur)] > [float(PROTE.CLASE.get(str(y.id), 0.0)), float(y.dur)])
	return o
## Mochila y visión nocturna son de la extracción: acá se pueden llevar, pero pesan y no hacen nada. De entrada, no van.
const SOLO_PESA := ["pack", "noche"]
## La elegida (null = nada). Sin elegir todavía, la que llevás a la extracción. Si la perdiste allá, otra igual; si no hay, nada.
static func pieza(k: String) -> Variant:
	if not _eq().has(k):
		return Profile.worn.get(k) if not k in SOLO_PESA else null
	var e = _eq()[k]
	if not e is Dictionary:
		return null
	var parecida = null
	for q in piezas(k):
		if str(q.id) == str(e.id):
			if absf(float(q.dur) - float(e.dur)) < 0.5:
				return q
			if parecida == null:
				parecida = q
	return parecida
## La de entrada (chaleco, cinturón, bolsa) cuando ahí no llevás otra: también guarda su color.
static func fija(k: String) -> Dictionary:
	var id: String = EQUIPO.FIJAS[k]
	if Profile.worn.get(k) is Dictionary and str(Profile.worn[k].id) == id:
		return Profile.worn[k]
	if not Profile.selected.get("rap_fijas") is Dictionary:
		Profile.selected["rap_fijas"] = {}
	if not Profile.selected.rap_fijas.has(k):
		Profile.selected.rap_fijas[k] = Gear.piece(id)
	return Profile.selected.rap_fijas[k]
static func elegir_pieza(k: String, q) -> void:
	_eq()[k] = {"id": str(q.id), "dur": float(q.dur)} if q is Dictionary else null
	_listo()

## Lo que se le ve puesto: lo elegido y tu camuflaje. Lo que no va junto (auriculares con el casco reglamentario, careta sin casco con riel) se queda afuera.
static func vestido() -> Dictionary:
	var o := {}
	for k in EQUIPO.LUGARES:
		var q = pieza(k)
		if q is Dictionary:
			o[k] = q
	for k in EQUIPO.FIJAS:
		if not o.has(k):
			o[k] = fija(k)
	for k in ["cara", "ojos", "oidos", "noche", "bolsa"]:
		if o.has(k) and EQUIPO.choca(k, str(o[k].id), o) != "":
			o.erase(k)
	return EQUIPO.de_piezas(o.values(), EQUIPO.traje())

# ------------------------------------------------------------------------------------------------ cada vida

## Armas cargadas, granadas y jeringas de esta vida. `gasta`: sale de la bolsa (falso: práctica, todo gratis).
static func cargar(a, gasta := true) -> void:
	var b := bolsa().duplicate() if gasta else {}
	var marca := {}
	var saca := func(id: String, quiero: int) -> int:
		if not gasta:
			return quiero
		var n := mini(quiero, int(b.get(id, 0)))
		b[id] = int(b.get(id, 0)) - n
		marca[id] = int(marca.get(id, 0)) + n
		return n
	for l in a.weapons:
		var w: Firearm = a.weapons[l]
		if w == null:
			continue
		var t := bala(w.id, gasta)
		if t != "std" and gasta and int(b.get(id_bala(w.id, t), 0)) <= 0:              # las dos armas usan la misma y ya no alcanza
			t = "std"
		w.cancel_reload()
		w.mag = 0
		w.reserve = 0
		w.reserves.clear()
		PZ.bala(w, t)
		var quiero := maxi(roundi(tope(w.id, t) * ESP.reserva()), w.mag_cap())      # con la especialidad CARGA, más
		var n: int = quiero if t == "std" else saca.call(id_bala(w.id, t), quiero)
		w.mag = mini(w.mag_cap(), n)
		w.reserve = n - w.mag
		w.reserves = {t: w.reserve}
		if n < quiero:                                                                   # lo que falta, con la común
			w.reserves["std"] = roundi(maxi(tope(w.id, "std"), w.mag_cap()) * (1.0 - float(n) / quiero))
	var pv: Dictionary = reglas().por_vida
	a.grenades = {"c4": 0}
	for k in GRANADAS:
		a.grenades[k] = saca.call("g_" + k, int(pv["g_" + k]))
	a.inventory.items.clear()
	var j: int = saca.call("inj_life", int(pv.inj_life))
	if j > 0:
		a.inventory.add("inj_life", j)
	if gasta:
		a.set_meta("rap", marca)
	elif a.has_meta("rap"):
		a.remove_meta("rap")

static var gasto := {}                       ## lo que se usó en esta partida (la tabla del final)
## Descuenta de la bolsa lo que se usó desde la última vez: al morir, al terminar, al salir o si el teléfono manda el juego atrás.
static func anotar(a) -> void:
	if a == null or not is_instance_valid(a) or not a.has_meta("rap"):
		return
	var m: Dictionary = a.get_meta("rap")
	var q := {}
	for l in a.weapons:
		var w: Firearm = a.weapons[l]
		if w == null:
			continue
		var r := w.reserves.duplicate()
		r[w.ammo_type] = w.reserve + w.mag
		for t in r:
			q[id_bala(w.id, str(t))] = int(q.get(id_bala(w.id, str(t)), 0)) + int(r[t])
	for k in GRANADAS:
		q["g_" + k] = int(a.grenades.get(k, 0))
	q["inj_life"] = a.inventory.count("inj_life")
	var algo := false
	for id in m:
		var us := int(m[id]) - int(q.get(id, 0))
		if us > 0:                                                                       # (lo que se junta de un caído no suma a la bolsa, pero tapa lo que se tiró)
			sumar(id, -us)
			gasto[id] = int(gasto.get(id, 0)) + us
			m[id] = int(q.get(id, 0))
			algo = true
	if algo:
		Profile.save()
## Cuántas te quedan en total de algo, contando lo que ya usaste en esta vida.
static func quedan(a, id: String) -> int:
	if not a.has_meta("rap"):
		return -1
	var en_mano: int = a.inventory.count(id) if not id.begins_with("g_") else int(a.grenades.get(id.substr(2), 0))
	return hay(id) - maxi(int(a.get_meta("rap").get(id, 0)) - en_mano, 0)

## Se acabó la especial: sigue con la común sin que tengas que hacer nada.
static func seguir(a) -> void:
	var w: Firearm = a.weapon()
	if w != null and w.mag <= 0 and w.reserve <= 0 and w.ammo_type != "std" and not w.reloading and int(w.reserves.get("std", 0)) > 0:
		var n := PZ.nombre_bala(w.id, w.ammo_type)
		if PZ.cambiar_bala(w, "std"):
			a.get_tree().call_group("hud", "toast", "SIN %s: SEGUÍS CON LA COMÚN" % n.to_upper())

## Lo que se junta de un caído: la cuarta parte del tope de cada arma. ¿Entró algo?
static func recoger(a) -> bool:
	var algo := false
	for l in a.weapons:
		var w: Firearm = a.weapons[l]
		if w == null:
			continue
		var t := tope(w.id, w.ammo_type)
		var n := mini(ceili(t * 0.25), maxi(t, w.mag_cap()) - w.mag - w.reserve)
		if n > 0:
			w.reserve += n
			w.reserves[w.ammo_type] = w.reserve
			algo = true
	return algo

## Tu protección, con el desgaste que tiene: una copia, la tuya no se toca.
static func proteger(a) -> void:
	a.armor = {}
	for k in PROTE.KINDS:
		var q = pieza(k)
		if PROTE.frena(q):
			a.armor[k] = q.duplicate(true)

## Qué se pone cada uno se sortea UNA vez por partida: antes se sorteaba en cada reaparición y el teléfono tenía que armar y subir un cuerpo entero nuevo en plena
## partida (28/12/2026: «cuando aparecen los enemigos baja a 20, después se estabiliza»). Y son pocos conjuntos distintos, que se arman con la pantalla de carga; el color
## es de cada uno.
const CONJUNTOS := 6
static var _conjuntos := []
static var _de_quien := 0
static func proteger_otro(a) -> void:
	var f: Array = RIVALES[0]
	for x in RIVALES:
		if Progression.level() >= int(x[0]):
			f = x
	a.armor = {}
	if not a.has_meta("le_toco"):
		var pa: int = a.get_parent().get_instance_id() if a.get_parent() != null else 0
		if pa != _de_quien:
			_de_quien = pa
			_conjuntos = []
		if _conjuntos.size() < CONJUNTOS:
			var ca: String = f[1].pick_random()
			var cu := "cara_%d" % (1 + randi() % 3) if randf() < 0.5 else ""
			if ca in EQUIPO.CON_CARETA and randf() < 0.35:
				cu = "cara_4" if randf() < 0.6 else "cara_5"
			_conjuntos.append({"helmet": ca, "vest": f[2].pick_random(), "cara": cu, "cuello": "cuello_4" if int(f[0]) >= 7 and randf() < 0.3 else "", "ojos": "ojos_1" if randf() < 0.35 else ""})
			a.set_meta("le_toco", _conjuntos[-1])
		else:
			a.set_meta("le_toco", _conjuntos.pick_random())
	var l := []
	var c_: Dictionary = a.get_meta("le_toco")
	for k in c_:
		if c_[k] != "":
			l.append(Gear.piece(c_[k]))                          # sin estrenar cada vez que vuelve
			if PROTE.frena(l[-1]):
				a.armor[k] = l[-1]
	var c: Array = BANDOS.get(int(a.team), [])
	if c.is_empty():                                             # todos contra todos: cada uno a su gusto
		var t: Array = EQUIPO.telas().orden
		c = [t[(int(a.team) * 5) % t.size()], t[(int(a.team) * 3 + 1) % 5]]
	EQUIPO.vestir(a, EQUIPO.de_piezas(l, c[0]), c[1])
## Por equipos, cada bando de un color: [uniforme, equipo]. Los tuyos, arena; los otros, oscuros.
const BANDOS := {1: ["multi", "coyote"], 2: ["negro", "grafito"]}

# ------------------------------------------------------------------------------------------------ comprar para la bolsa

## Balas de un paquete y lo que cuesta.
static func paquete_bala(arma_: String, t: String) -> Array:
	var it: Dictionary = Ammo.data().items.get(Ammo.item_id(arma_, t), {})
	var r: Dictionary = reglas().balas
	return [int(it.get("box", 30)) * int(r.cajas), int(round(float(it.get("price", 100)) * float(r.cajas) * (1.0 - float(r.rebaja)) / 10.0)) * 10]

## Lo que trae un kit, ya con la bala de tu arma principal: {id: cantidad}, y su precio con el descuento: [cosas, precio, suelto].
static func kit(k: Dictionary) -> Array:
	var c := {}
	var suelto := 0.0
	var w := arma("primary")
	for id in k.items:
		var n := int(k.items[id])
		if str(id).begins_with("ammo:"):
			var t := str(id).substr(5)
			var p := paquete_bala(w, t)
			c[id_bala(w, t)] = int(p[0]) * n
			suelto += int(p[1]) * n
		else:
			c[str(id)] = n
			var l: Array = reglas().paquetes[id]
			suelto += float(l[0][1]) / float(l[0][0]) * n
	return [c, int(round(suelto * (1.0 - float(k.off) / 100.0) / 10.0)) * 10, int(round(suelto / 10.0)) * 10]

static func comprar(cosas: Dictionary, precio: int) -> bool:
	if precio <= 0 or Profile.credits < precio:
		return false
	Profile.credits -= precio
	for id in cosas:
		sumar(str(id), int(cosas[id]))
	_listo()
	return true
