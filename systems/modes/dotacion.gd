extends RefCounted
## CON QUÉ SE ENTRA A LAS PARTIDAS RÁPIDAS (todo lo que no es extracción). Dueño 30/12/2026: «hacé que los dos sean lo mismo, pero uno me manda a extracción y el otro a partida rápida».
##   * ARMAS, PROTECCIÓN Y CARGADORES: los mismos que llevás a la extracción, de la misma pantalla (systems/ui/stash_screen.gd). Acá nada de eso se pierde ni se gasta: cada vida arranca con lo
##     que llevás puesto, igual que al principio. Dos cargadores → dos; seis → seis. Si no te queda ningún arma, el M4A1 y la M1911 de fábrica están siempre.
##   * BALAS: la común es gratis (un cargador vacío o a medias de ésa entra lleno). Las especiales son de pago y se gastan de verdad: tiro que hacés, tiro que ya no tenés (dueño 30/12/2026:
##     «si gasto las 90 que compré, listo, se terminaron: el juego automáticamente me da las estándar»). Para que duren, sueltas en la MOCHILA: los cargadores se llenan solos de ahí.
##   * LO QUE SE GASTA: jeringas y granadas salen de una BOLSA propia (`selected.rap`), separada del alijo. Cada jugador arranca con 100 jeringas. Sólo se descuenta lo que usaste.
##   * Pasando por encima de un caído se recupera la cuarta parte de lo que entra en tus cargadores. En PRÁCTICA y en el recorrido libre no se gasta nada.
## En EXTRACCIÓN es al revés: se lleva lo del alijo, se gasta y se pierde (systems/torre/llevar.gd). Sin class_name (paquete de código).
const PZ := preload("res://systems/actor/piezas.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const DE_FABRICA := {"primary": "m4a1", "secondary": "m1911"}
const GRANADAS := ["frag", "smoke", "stun", "incendiary"]
const ESPECIALES := ["hp", "tr", "fl", "in", "ap"]
## Balas por vida de las armas que se cargan de a un cartucho, y de las que pone el modo (ESCALERA).
const TOPE := {"rifle": 120, "smg": 120, "dmr": 60, "sniper": 30, "shotgun": 40, "pistol": 48}
const PRESTA := 2                    ## cargadores que te prestan si a un arma no le llevás ninguno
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
	var b: Dictionary = Profile.selected["rap"]
	for id in b.keys():
		if str(id).begins_with("ammo:"):
			_devuelve(str(id), int(b[id]))
			b.erase(id)
	return b
## Hasta la 0.99.34 las balas especiales de las rápidas se compraban aparte: las que quedaban se devuelven en créditos.
static func _devuelve(id: String, n: int) -> void:
	for w in Firearm.all_stats():
		if not str(w).begins_with("_") and id.begins_with("ammo:" + Ammo.caliber_key(str(w)) + "_"):
			var x := paquete_bala(str(w), id.get_slice("_", id.get_slice_count("_") - 1))
			var cr := int(float(x[1]) / float(x[0]) * DEVUELVE * n)
			if cr > 0:
				Profile.credits += cr
				Profile.selected["devuelto"] = int(Profile.selected.get("devuelto", 0)) + cr
				Profile.save()
			return
const DEVUELVE := 0.65
static func hay(id: String) -> int:
	return int(bolsa().get(id, 0))
static func sumar(id: String, n: int) -> void:
	bolsa()[id] = maxi(hay(id) + n, 0)

# ------------------------------------------------------------------------------------------------ lo elegido

static func _listo() -> void:
	Profile.save()
	Profile.changed.emit()

## El arma de ese lugar: la que llevás; si no te queda ninguna, la de fábrica.
static func arma(lugar: String) -> String:
	var id := str(Profile.equipped.get(lugar, ""))
	return id if id != "" and Firearm.all_stats().has(id) and Profile.owned.has(id) else str(DE_FABRICA[lugar])
static func prestada(lugar: String) -> bool:
	return arma(lugar) != str(Profile.equipped.get(lugar, ""))
static func tope(arma_: String) -> int:
	return int(TOPE.get(str(Firearm.all_stats()[arma_].get("class", "rifle")), 120))

## Mochila y visión nocturna son de la extracción: acá no van (pesan y no hacen nada).
const SOLO_PESA := ["pack", "noche"]
static func pieza(k: String) -> Variant:
	return Profile.worn.get(k) if not k in SOLO_PESA else null
static func fija(k: String) -> Dictionary:
	return Profile.worn[k] if Profile.worn.get(k) is Dictionary else Gear.piece(EQUIPO.FIJAS[k])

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
	_cargadores(a)

## Cómo entra un cargador: de la común (o vacío), lleno y gratis; de otra bala, con las que le pusiste.
static func entra(e: Dictionary) -> Dictionary:
	var c := CARG.cabe(str(e.id))
	return {"id": CARG.con_tipo(str(e.id), "std"), "n": c, "r": 0} if int(e.n) <= 0 or CARG.tipo(str(e.id)) == "std" else {"id": str(e.id), "n": mini(int(e.n), c), "r": 0}
## Los que lleva a mano para esa arma, como van a entrar. Sin ninguno, los prestados. Escopeta y revólver: tus cartucheras y, hasta el tope, comunes gratis.
static func a_mano(w: String) -> Array:
	var o := []
	for l in MC.todos(w, CARG.A_MANO):
		o.append(entra(MC.en(l)))
	var std: String = CARG.id_de(w, "std")
	if not CARG.fisico(std):
		while (o.size() + 1) * CARG.CARTUCHERA + CARG.cabe_en(w) <= tope(w) + CARG.CARTUCHERA - 1:
			o.append({"id": std, "n": CARG.CARTUCHERA, "r": 0})
	elif o.is_empty():
		for i in PRESTA:
			o.append({"id": std, "n": CARG.cabe(std), "r": 0})
	for i in ceili(o.size() * (ESP.reserva() - 1.0) - 0.01):             # con la especialidad CARGA, más
		o.append({"id": std, "n": CARG.cabe(std), "r": 0})
	return o
## El que va puesto en el arma.
static func en_el_arma(w: String) -> Dictionary:
	var e: Dictionary = MC.puesto(w) if Profile.owned.has(w) else {}
	if e.is_empty():
		e = {"id": CARG.id_de(w, "std"), "n": 0}
	var q := entra(e)
	if not MC.fisica(w) and CARG.tipo(str(q.id)) == "std":
		q.n = CARG.cabe_en(w)
	return q
## Pone todo eso en la rejilla del operador: se recarga cambiando un cargador por otro, igual que en la extracción.
static func _cargadores(a) -> void:
	var ll: GDScript = load("res://systems/torre/llevar.gd")
	var l := []
	var ya := []
	for s in ["primary", "secondary"]:
		var w = a.weapons.get(s)
		if w == null:
			continue
		w.cancel_reload()
		if w.has_meta("carg_antes"):
			w.remove_meta("carg_antes")
		w.reserves.clear()
		w.reserve = 0
		ll.con(w, en_el_arma(w.id))
		if not CARG.familia(w.id) in ya:
			ya.append(CARG.familia(w.id))
			l += a_mano(w.id)
	a.layout = {"vest": l + [null, null, null, null]}
	CARG.asentar(a)
	a.set_meta("cargadores", true)
	var m := _especiales(a)
	for k in ["pagas", "regalo"]:
		if a.has_meta(k):
			a.remove_meta(k)
	if a.has_meta("rap"):
		a.set_meta("pagas", m)
	if not m.is_empty():
		a.set_meta("regalo", true)                               # cuando se terminen, los cargadores vuelven con la común: una vez por vida

## Las balas especiales que tiene encima ahora: {«ammo:…»: cuántas}.
static func _especiales(a) -> Dictionary:
	CARG.sueltos(a)
	var o := {}
	var pon := func(id: String, n: int) -> void:
		if n > 0 and CARG.tipo(id) != "std":
			o[CARG.bala(id)] = int(o.get(CARG.bala(id), 0)) + n
	for e in a.layout.get("vest", []):
		if e is Dictionary:
			pon.call(str(e.id), int(e.n))
	for w in CARG.armas(a):
		pon.call(CARG.id_de(w.id, w.ammo_type), w.mag)
	return o
## Las sueltas de esa bala que llevás en la mochila.
static func repuesto(bala: String) -> int:
	return (Profile.contents.get("pack", []) as Array).reduce(func(n, e): return n + (int(e.n) if e is Dictionary and str(e.id) == bala else 0), 0)
static func _lugares(bala: String) -> Array:
	var o := []
	for s in ["primary", "secondary"]:
		for l in MC.todos(arma(s), ["arma"] + CARG.A_MANO):
			if CARG.bala(str(MC.en(l).id)) == bala and int(MC.en(l).n) > 0 and not l in o:
				o.append(l)
	return o
## Todas las que te quedan para las rápidas: mochila y cargadores.
static func tengo(bala: String) -> int:
	return _lugares(bala).reduce(func(n, l): return n + int(MC.en(l).n), repuesto(bala))
## Se tiraron `n`: primero salen de la mochila, después de los cargadores, del último al primero.
static func _se_tiraron(bala: String, n: int) -> void:
	var arr: Array = Profile.contents.get("pack", [])
	for i in range(arr.size() - 1, -1, -1):
		if n > 0 and arr[i] is Dictionary and str(arr[i].id) == bala:
			var q := mini(n, int(arr[i].n))
			n -= q
			arr[i].n = int(arr[i].n) - q
			if int(arr[i].n) <= 0:
				arr[i] = null
	var ls := _lugares(bala)
	ls.reverse()
	for l in ls:
		var e := MC.en(l).duplicate()
		var q := mini(n, int(e.n))
		if q <= 0:
			break
		n -= q
		e.n = int(e.n) - q
		if int(e.n) <= 0:                                       # vacío vuelve a ser uno común; la cartuchera sin cartuchos no es nada
			e = {} if str(l[0]) != "arma" and not CARG.fisico(str(e.id)) else {"id": CARG.con_tipo(str(e.id), "std"), "n": 0}
		MC._dejar(l, e)
static func _anotar_balas(a) -> bool:
	if not a.has_meta("pagas") or not a.has_meta("cargadores"):
		return false
	var m: Dictionary = a.get_meta("pagas")
	var q := _especiales(a)
	var algo := false
	for id in m:
		var us := int(m[id]) - int(q.get(id, 0))
		if us > 0:
			_se_tiraron(str(id), us)
			gasto[id] = int(gasto.get(id, 0)) + us
			m[id] = int(q.get(id, 0))
			algo = true
	return algo
## Le llena a esa arma los cargadores vacíos con `n` balas de ese tipo (n < 0: todos). Devuelve cuántas entraron.
static func _llenar(a, w: Firearm, t: String, n: int) -> int:
	var id: String = CARG.id_de(w.id, t)
	var va := 0
	if not CARG.fisico(id):
		va = CARG.CARTUCHERA * 2 if n < 0 else mini(n, CARG.CARTUCHERA * 2)
		w.reserves[t] = int(w.reserves.get(t, 0)) + va
		if t == w.ammo_type:
			w.reserve = int(w.reserves[t])
		CARG.sueltos(a)
	else:
		for e in a.layout.get("vest", []):
			if e is Dictionary and CARG.va_con(str(e.id), w.id) and int(e.n) <= 0:
				var q: int = CARG.cabe(str(e.id)) if n < 0 else mini(CARG.cabe(str(e.id)), n - va)
				if q > 0:
					e.id = CARG.con_tipo(str(e.id), t)
					e.n = q
					va += q
	CARG.asentar(a)
	return va

static var gasto := {}                       ## lo que se usó en esta partida (la tabla del final)
## Descuenta de la bolsa lo que se usó desde la última vez: al morir, al terminar, al salir o si el teléfono manda el juego atrás.
static func anotar(a) -> void:
	if a == null or not is_instance_valid(a) or not a.has_meta("rap"):
		return
	var m: Dictionary = a.get_meta("rap")
	var q := {}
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
	if _anotar_balas(a) or algo:
		Profile.save()
## Cuántas te quedan en total de algo, contando lo que ya usaste en esta vida.
static func quedan(a, id: String) -> int:
	if not a.has_meta("rap"):
		return -1
	var en_mano: int = a.inventory.count(id) if not id.begins_with("g_") else int(a.grenades.get(id.substr(2), 0))
	return hay(id) - maxi(int(a.get_meta("rap").get(id, 0)) - en_mano, 0)

## Se acabaron ésas: los cargadores se llenan de las que lleves en la mochila; si no hay más, sigue con las otras que tengas a mano y, sin ninguna, con la común, gratis.
static func seguir(a) -> void:
	var w: Firearm = a.weapon()
	if w == null or w.mag > 0 or w.reserve > 0 or w.reloading or not a.has_meta("cargadores"):
		return
	var antes := w.ammo_type
	if a.has_meta("pagas") and antes != "std":
		_anotar_balas(a)                                        # (se guarda al morir o al terminar: escribir en plena partida se siente)
		var id: String = CARG.bala(CARG.id_de(w.id, antes))
		var m: Dictionary = a.get_meta("pagas")
		var hay := tengo(id) - int(m.get(id, 0))
		if hay > 0:
			var q := _llenar(a, w, antes, hay)
			if q > 0:
				m[id] = int(m.get(id, 0)) + q
				a.get_tree().call_group("hud", "toast", ("%s: TE QUEDAN %d" % [PZ.nombre_bala(w.id, antes), hay]).to_upper())
				return
	var otras := func() -> String:
		for t in CARG.ORDEN_TIPO:
			if t != w.ammo_type and int(w.reserves.get(t, 0)) > 0:
				return t
		return ""
	var t: String = otras.call()
	if t == "" and a.has_meta("regalo"):
		a.remove_meta("regalo")
		_llenar(a, w, "std", -1)
		t = "" if antes == "std" else otras.call()
	if t != "":
		PZ.bala(w, t)
		a.get_tree().call_group("hud", "toast", ("SIN %s: SEGUÍS CON %s" % [PZ.nombre_bala(w.id, antes), PZ.nombre_bala(w.id, t)]).to_upper())

## Lo que se junta de un caído: la cuarta parte de lo que entra en tus cargadores, de la común, adentro de los que están empezados o vacíos. ¿Entró algo?
static func recoger(a) -> bool:
	var algo := false
	var ya := []
	for s in a.weapons:
		var w: Firearm = a.weapons[s]
		if w == null:
			continue
		if not a.has_meta("cargadores"):                          # ESCALERA: el arma la pone el modo
			var n := mini(ceili(tope(w.id) * 0.25), maxi(tope(w.id), w.mag_cap()) - w.mag - w.reserve)
			if n > 0:
				w.reserve += n
				w.reserves[w.ammo_type] = w.reserve
				algo = true
			continue
		if CARG.familia(w.id) in ya:
			continue
		ya.append(CARG.familia(w.id))
		var fis := CARG.fisico(CARG.id_de(w.id, "std"))
		var mios: Array = a.layout.get("vest", []).filter(func(e): return e is Dictionary and CARG.va_con(str(e.id), w.id))
		var da := ceili(maxi(mios.size(), 1) * CARG.cabe(CARG.id_de(w.id, "std")) * 0.25) if fis else ceili(tope(w.id) * 0.25)
		if not fis:                                               # cartuchos sueltos: la reserva del arma dice cuántos quedan
			w.reserves[w.ammo_type] = w.reserve
			var n := mini(da, maxi(tope(w.id), w.mag_cap()) - w.mag - int(w.reserves.values().reduce(func(x, y): return x + y, 0)))
			if n > 0:
				w.reserves["std"] = int(w.reserves.get("std", 0)) + n
				w.reserve = int(w.reserves[w.ammo_type])
				algo = true
			continue
		for e in mios:
			if CARG.tipo(str(e.id)) != "std":
				if int(e.n) > 0:
					continue
				e.id = CARG.con_tipo(str(e.id), "std")
			var q := mini(da, CARG.cabe(str(e.id)) - int(e.n))
			if q > 0:
				e.n = int(e.n) + q
				da -= q
				algo = true
	if algo and a.has_meta("cargadores"):
		CARG.sueltos(a)
		CARG.asentar(a)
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

## Lo que costaba un paquete de balas especiales (hasta la 0.99.34).
static func paquete_bala(arma_: String, t: String) -> Array:
	var it: Dictionary = Ammo.data().items.get(Ammo.item_id(arma_, t), {})
	var r: Dictionary = reglas().balas
	return [int(it.get("box", 30)) * int(r.cajas), int(round(float(it.get("price", 100)) * float(r.cajas) * (1.0 - float(r.rebaja)) / 10.0)) * 10]

## Lo que trae un kit y su precio con el descuento: [cosas, precio, suelto].
static func kit(k: Dictionary) -> Array:
	var suelto := 0.0
	for id in k.items:
		var l: Array = reglas().paquetes[id]
		suelto += float(l[0][1]) / float(l[0][0]) * int(k.items[id])
	return [(k.items as Dictionary).duplicate(), int(round(suelto * (1.0 - float(k.off) / 100.0) / 10.0)) * 10, int(round(suelto / 10.0)) * 10]

static func comprar(cosas: Dictionary, precio: int) -> bool:
	if precio <= 0 or Profile.credits < precio:
		return false
	Profile.credits -= precio
	for id in cosas:
		sumar(str(id), int(cosas[id]))
	_listo()
	return true
