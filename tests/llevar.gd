extends Node
## INVENTARIO de la incursión sin mapa: rejilla, tienda, piezas, levantar, cambiar, tirar, extraer y caer. Lo que se comprueba es que nada se duplica ni se pierde.
##   godot --headless --path . tests/llevar.tscn        → termina con «LLEVAR n fallas»
const REJ := preload("res://systems/inventory/rejilla.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const LLEVAR := preload("res://systems/torre/llevar.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
const Al := preload("res://tests/alijo.gd")
var fallas := 0
var a

func ok(c: bool, q: String) -> void:
	if not c:
		fallas += 1
	print(("  ok   " if c else "  FALLA ") + q)

func _res() -> Dictionary:
	return {"botin": [], "valor": 0, "armas": [], "vendidas": [], "salvado": [], "perdido": [], "alijo": [], "cobro": 0, "lleno": false}

func _salir() -> void:
	if a != null:
		a.queue_free()
	a = ActorS.new()
	a.is_player = true
	add_child(a)
	for s in ["primary", "secondary"]:
		PZ.poner(a.give_weapon(s, Profile.equipped[s]), TIENDA.piezas(Profile.equipped[s]))
	a.equip("primary")
	LLEVAR.desplegar(a)

## Lo de la rejilla es exactamente lo que lleva encima, y nada se pisa.
func _cuadra(q: String) -> void:
	var hay := {}
	var pisa := false
	for k in REJ.KINDS:
		var arr: Array = a.layout[k]
		if arr.size() != REJ.casillas(k):
			pisa = true
		for i in arr.size():
			if arr[i] is Dictionary:
				hay[str(arr[i].id)] = int(hay.get(str(arr[i].id), 0)) + int(arr[i].n)
				if not REJ._entra(arr, REJ.ancho(k), i, REJ.tam(str(arr[i].id)), int(arr[i].get("r", 0)), i) or not REJ.va_en(k, str(arr[i].id)) or int(arr[i].n) > REJ.apila(str(arr[i].id)):
					pisa = true
	var real: Dictionary = REJ.llevado(a)
	var igual: bool = hay.size() == real.size()
	for id in real:
		igual = igual and int(hay.get(id, 0)) == int(real[id])
	ok(igual and not pisa, "%s: la rejilla coincide con lo que lleva%s" % [q, "" if igual else " %s ≠ %s" % [hay, real]])

## Un cargador más, lleno, en ese lugar. Devuelve cuántas balas le entraron.
func _carga(arma: String, tipo: String, donde: Array) -> int:
	MC.sumar(CARG.id_de(arma, "std"), 0)
	var l := ["alijo", MC.lista().size() - 1]
	var n := MC.meter(l, tipo)
	return n if donde.any(func(k): return MC.llevar(l, k)) else 0
func _cargs(p: Dictionary, f: Callable) -> int:
	var n := 0
	for k in p:
		for e in p[k]:
			n += 1 if e is Dictionary and CARG.es(str(e.id)) and f.call(k, e) else 0
	return n

## CARGADORES (dueño 25/12/2026): a mano se recarga; en la mochila, no.
func _cargadores() -> void:
	Al.perfil()
	Profile.stash_cap = 400
	Profile.equipped = {"primary": "m4a1", "secondary": "m1911"}
	Profile.owned.append("pistol_2")
	Profile.ammo = {"556_std": 400, "556_ap": 60, "45acp_std": 100, "9x19_std": 100}
	Profile.worn["vest"] = Gear.piece("vest_4")
	Profile.contents = {}
	REJ.al_dia()
	for i in 7:
		_carga("m4a1", "std", ["vest", "belt"])
	var c := CARG.cuenta(Profile.contents, "m4a1")
	ok(c.mano == 7 and c.balas_mano == 210 and int(Profile.ammo["556_std"]) == 190, "se cargan 7 cargadores de 30 con balas del alijo (%s, quedan %d)" % [c, int(Profile.ammo["556_std"])])
	ok(CARG.familia("m4a1") == CARG.familia("m16") and CARG.familia("m4a1") != CARG.familia("ak47") and CARG.familia("pistol_2") != CARG.familia("mp5_1") and CARG.familia("pistol_2") != CARG.familia("m1911"),
		"cada calibre y clase tiene el suyo (%s · %s · %s · %s · %s)" % [CARG.familia("m4a1"), CARG.familia("ak47"), CARG.familia("pistol_2"), CARG.familia("mp5_1"), CARG.familia("m1911")])
	ok(_carga("m4a1", "std", ["pack"]) == 30 and _carga("m4a1", "ap", ["pack"]) == 30, "y también en la mochila")
	_salir()
	var w: Firearm = a.weapons.primary
	ok(w.reserve == 210 and a.inventory.count("carg:556:m4:std") == 30, "en la partida: 210 a mano y 30 en la mochila (%d, %d)" % [w.reserve, a.inventory.count("carg:556:m4:std")])
	_cuadra("con siete cargadores")
	for k in CARG.A_MANO:                                      # gastó todo lo de a mano
		for e in a.layout[k]:
			if e is Dictionary and CARG.va_con(str(e.id), "m4a1"):
				e.n = 0
	w.mag = 0
	REJ.acomodar(a)
	_cuadra("sin nada a mano")
	ok(not w.can_reload() and a.inventory.count("carg:556:m4:std") == 30 and CARG.lejos_de(a, w)[0] == 2, "con los de la mochila el botón no recarga (%s)" % [CARG.lejos_de(a, w)])
	var i := -1
	for j in a.layout.pack.size():
		if a.layout.pack[j] is Dictionary and str(a.layout.pack[j].id) == "carg:556:m4:std":
			i = j
	ok(REJ.a_mano(a.layout, "pack", i), "se pasa al chaleco")
	CARG.asentar(a)
	ok(w.can_reload() and w.reserve == 30 and a.inventory.count("carg:556:m4:std") == 0, "y ahí sí recarga (%d)" % w.reserve)
	_cuadra("con uno pasado")
	LLEVAR.guardar(a, "ammo_9x19_std", 3)
	ok(a.inventory.count("ammo:9x19_std") == 90 and w.reserve == 30, "las balas de 9 mm no entran en un cargador de 5.56: quedan sueltas en la mochila")
	LLEVAR.guardar(a, "ammo_556_std", 2)
	var su: int = a.inventory.count("ammo:556_std")
	ok(w.reserve == 30 and su == 2 * int(REJ.def("ammo_556_std").amount), "las de 5.56 que levantás quedan sueltas (%d a mano, %d sueltas)" % [w.reserve, su])
	_cuadra("con balas levantadas")
	var vacios := 0
	for k in REJ.KINDS:
		for e in a.layout[k]:
			vacios += 1 if e is Dictionary and str(e.id) == "carg:556:m4:std" and int(e.n) == 0 else 0
	ok(vacios > 0, "los cargadores que vaciaste siguen siendo tuyos (%d vacíos)" % vacios)
	var van: int = CARG.por_cargar(a)
	ok(van > 0 and CARG.cargar_sueltas(a) == van and w.reserve + a.inventory.count("carg:556:m4:std") == 30 + van and a.inventory.count("ammo:556_std") == su - van, "CARGAR BALAS las mete en los vacíos (%d)" % van)
	_cuadra("con las balas cargadas")
	ok(LLEVAR.todo_a_mano(a) != "" and int(w.reserves.get("ap", 0)) == 30, "CARGADORES A MANO pasa lo que quedaba en la mochila")
	_cuadra("todo a mano")
	# recargar cambia un cargador por otro
	w.mag = 12
	var tot: int = w.mag + w.reserve
	var lleno: int = CARG.a_mano(a, w)[0]
	w.reserve -= w.mag_cap() - w.mag                           # lo que hace el arma al terminar
	w.mag = w.mag_cap()
	CARG.recargo(a, w)
	ok(w.mag == lleno and w.mag + w.reserve == tot and 12 in CARG.a_mano(a, w), "recargar pone el más lleno (%d) y guarda el que tenía 12: %s" % [w.mag, CARG.a_mano(a, w)])
	_cuadra("después de recargar")
	var sale := CARG.quitar(a, w)
	ok(sale == ["carg:556:m4:std", lleno] and w.mag == 0, "se le puede sacar el cargador (%s)" % [sale])
	ok(CARG.poner(a, w, "carg:556:m4:ap", 25) == [] and w.mag == 25 and w.ammo_type == "ap", "y ponerle otro directo, con otra bala")
	ok(CARG.guardar(a, "carg:762x39:ak:hp", 17), "un cargador ajeno se guarda entero")
	_cuadra("con un cargador de AK")
	ok(not CARG.va_con("carg:762x39:ak:hp", "ar2_3") and not CARG.va_con("carg:556:g36:std", "m4a1"), "el de una no entra en la otra, aunque sea la misma bala")
	var nm := {}
	for ar in Firearm.all_stats():
		if not str(ar).begins_with("_"):
			nm[CARG.nombre(CARG.id_de(str(ar), "std"))] = 1
	print("  cargadores: ", nm.keys())
	var antes := REJ.llevado(a)
	LLEVAR.entra_todo_con(a, Gear.piece("pack_1"))
	var igual := antes.hash() == REJ.llevado(a).hash()
	ok(igual, "preguntar si entra en otra mochila no toca nada")
	var r := _res()
	LLEVAR.caer(a, r)
	print("  cayó con cargadores: ", r)
	Profile.contents = {}
	Profile.worn["vest"] = Gear.piece("vest_2")
	Profile.worn["belt"] = Gear.piece("belt_2")
	Profile.equipped = {"primary": "m4a1", "secondary": "m1911"}
	REJ.al_dia()
	Profile.contents.vest[0] = {"id": "ammo:556_std", "n": 100}
	var a0 := int(Profile.ammo.get("556_std", 0))
	REJ.al_dia()
	ok(int(Profile.ammo.get("556_std", 0)) == a0 + 100 and Profile.contents.vest[0] == null, "el perfil viejo: las balas sueltas no van en el chaleco, vuelven al alijo")
	_piezas_de_verdad()

## CADA CARGADOR ES UNA PIEZA (dueño 29/12/2026): vaciarlo no lo borra, se saca del fusil, va a medias, el más grande es otro y vuelve de la torre como estaba.
func _piezas_de_verdad() -> void:
	Al.perfil()
	Profile.stash_cap = 400
	Profile.equipped = {"primary": "m4a1", "secondary": "m1911"}
	Profile.ammo = {"556_std": 300, "556_ap": 60, "45acp_std": 50}
	Profile.credits = 20000
	Profile.xp = 500000
	Profile.contents = {}
	Profile.selected["cargs"] = []
	Profile.selected["m4a1"] = "std"
	Profile.worn["vest"] = Gear.piece("vest_4")
	MC.olvidar("m4a1")
	REJ.al_dia()
	var balas := func(t: String) -> int:                       # todas las de ese tipo que hay en la casa
		var n := int(Profile.ammo.get(t, 0))
		for l in MC.todos("m4a1"):
			n += int(MC.en(l).n) if CARG.bala(str(MC.en(l).id)) == "ammo:" + t else 0
		return n
	var std0: int = balas.call("556_std")
	var antes: int = MC.todos("m4a1").size()
	ok(MC.puesto("m4a1") == {"id": "carg:556:m4:std", "n": 30} and antes == 3, "el arma tiene su cargador y dos vacíos de repuesto (%d)" % antes)
	ok(MC.vaciar(["arma", "m4a1"]) == 30 and MC.puesto("m4a1") == {"id": "carg:556:m4:std", "n": 0} and MC.todos("m4a1").size() == antes and balas.call("556_std") == std0, "vaciar el del fusil: queda puesto, vacío, y las balas en el alijo")
	ok(MC.llevar(["arma", "m4a1"], "alijo") and MC.puesto("m4a1").is_empty() and MC.todos("m4a1").size() == antes, "se le saca el cargador al fusil y va al alijo")
	ok(not CARG.tamanos("sniper_1").has("t") and CARG.cabe("carg:556:m4:std") == 30 and CARG.cabe("carg:556:m4:std:a") > 30 and CARG.cabe("carg:556:m4:std:t") == 60, "cada arma tiene sus tamaños (30 · %d · 60)" % CARG.cabe("carg:556:m4:std:a"))
	var cr := Profile.credits
	ok(TIENDA.comprar_n("carg:556:m4:std:t", 1) == 1 and Profile.credits == cr - TIENDA.precio("carg:556:m4:std:t") and MC.tengo("m4a1", "t") == 1, "se compra un tambor: es otro objeto y viene vacío")
	var t: Array = MC.todos("m4a1", ["alijo"]).filter(func(l): return CARG.letra(str(MC.en(l).id)) == "t")[0]
	ok(MC.meter(t, "std", 40) == 40 and MC.cabe(t) == 60 and int(MC.en(t).n) == 40, "un tambor de 60 con 40 balas")
	ok(MC.meter(["alijo", 0], "std", 99) == 30, "y uno de 30 no pasa de 30")
	ok(MC.llevar(t, "arma", "m4a1") and TIENDA.piezas("m4a1").get("carg", "") == "carg_tambor" and PZ.cifras("m4a1", TIENDA.piezas("m4a1")).mag == 60, "puesto, el fusil se ve con el tambor y carga 60")
	ok(not MC.llevar(["alijo", 0], "arma", "ak47"), "en una AK no entra")
	ok(MC.meter(["alijo", 0], "ap", 10) == 10 and MC.en(["alijo", 0]).id == "carg:556:m4:ap" and balas.call("556_std") == std0 and balas.call("556_ap") == 60, "cambiarle la bala le saca las otras: una sola clase por cargador, y no se pierde ninguna")
	for x in 2:
		MC.meter(["alijo", x], "ap" if x == 0 else "std")
	ok(MC.llevar(["alijo", 0], "mano") and MC.llevar(["alijo", 0], "mano"), "dos al chaleco, con balas distintas")
	Profile.selected["m4a1"] = "std"
	_salir()
	var w: Firearm = a.weapons.primary
	ok(w.mag == 40 and w.mag_cap() == 60 and w.reserve == 30 and int(w.reserves.get("ap", 0)) == 30, "en la torre sale igual: 40 de 60, y a mano 30 comunes y 30 perforantes (%d de %d, %d)" % [w.mag, w.mag_cap(), w.reserve])
	_cuadra("con el tambor a medias")
	w.mag = 3
	w.reserve -= 57 if w.reserve >= 57 else w.reserve
	w.mag = 33
	CARG.recargo(a, w)
	ok(w.mag == 30 and w.mag_cap() == 30 and _cargs(a.layout, func(_k, e): return str(e.id) == "carg:556:m4:std:t" and int(e.n) == 3) == 1, "recargar cambia el tambor por el de 30: el fusil pasa a cargar 30 y el tambor vuelve al bolsillo con 3")
	_cuadra("después de recargar")
	var suelt: int = a.inventory.count("ammo:556_std")
	ok(CARG.vaciar(a, "", -1, w) == 30 and w.mag == 0 and not w.has_meta("sin_carg") and a.inventory.count("ammo:556_std") == suelt + 30, "vaciar el puesto en la torre: el cargador sigue en el fusil y las balas quedan sueltas")
	var s := CARG.quitar(a, w)
	ok(s == ["carg:556:m4:std", 0] and CARG.guardar(a, s[0], s[1]) and w.has_meta("sin_carg"), "y se le saca vacío")
	_cuadra("con el fusil sin cargador")
	var total := _cargs(a.layout, func(_k, e): return CARG.va_con(str(e.id), "m4a1"))
	LLEVAR.volver(a, _res(), ["m4a1", "m1911"])
	ok(MC.puesto("m4a1").is_empty() and _cargs(Profile.contents, func(_k, e): return CARG.va_con(str(e.id), "m4a1")) == total, "volvés con el fusil sin cargador y todos los cargadores encima, también los vacíos (%d)" % total)
	# en casa, prepararse solo
	REJ.llenar()
	ok(int(MC.puesto("m4a1").get("n", 0)) > 0 and CARG.cuenta(Profile.contents, "m4a1").mano == MC.todos("m4a1").size() - 1, "CARGAR SOLO le pone uno y llena los que tenés, sin inventar ninguno (%s)" % CARG.cuenta(Profile.contents, "m4a1"))
	var v0: int = MC.lista().size()
	Profile.equipped.primary = "ak47"
	ok(TIENDA.vender({"t": "weapon", "id": "m4a1", "n": 1}) > 0 and MC.lista().size() == v0 + 1, "vender un arma te deja su cargador")

func _ready() -> void:
	seed(4)
	Al.perfil()
	Profile.stash_cap = 400
	var bal0 := {}
	for k in ["belt", "vest", "pack", "caja"]:
		for e in Profile.contents[k]:
			if e is Dictionary:
				bal0[e.id] = int(bal0.get(e.id, 0)) + int(e.n)
	var sin := Gear.data().keys().filter(func(k): return not Gear.def(k).has("viejo") and (not Inventory.defs().has("eq_" + str(k)) or preload("res://systems/ui/rejilla_ui.gd").icono("eq_" + str(k)) == null))
	ok(sin.is_empty(), "cada pieza de equipo se puede encontrar y tiene foto %s" % [sin])
	print("sale con ", bal0)
	_salir()
	_cuadra("al entrar")
	var igual := true
	for id in bal0:
		igual = igual and int(REJ.llevado(a).get(id, 0)) == bal0[id]
	ok(igual, "sale con lo mismo que preparó")
	ok(PZ.de(a.weapons.primary).size() == 4 and a.weapons.primary.mag == a.weapons.primary.mag_cap(), "el fusil sale con sus piezas y el cargador lleno (%d)" % a.weapons.primary.mag)
	ok(a.weapons.primary.ammo_type == "ap", "y con las balas elegidas (%s)" % a.weapons.primary.ammo_type)
	# levantar
	LLEVAR.guardar(a, "bandage", 1)
	LLEVAR.guardar(a, "ammo_556_ap", 2)
	_cuadra("vendas y balas de otro calibre")
	ok(a.inventory.count("ammo:556_ap") == 60, "las balas sin arma quedan guardadas (%d)" % a.inventory.count("ammo:556_ap"))
	ok(LLEVAR.lugar_libre(a, "m4a1") == "back", "un segundo fusil va al costado")
	LLEVAR.empunar(a, "back", "w_m4a1+mira_holo")
	var lug := func(id: String) -> Array:                      # [a mano, lejos]
		var q := [0, 0]
		for k in REJ.KINDS:
			for e in a.layout[k]:
				if e is Dictionary and str(e.id) == id:
					q[0 if k in CARG.A_MANO else 1] += int(e.n)
		return q
	var w2: Firearm = a.weapons.back
	var suel: int = a.inventory.count("ammo:556_ap")
	var man: Array = lug.call("carg:556:m4:ap")
	ok(suel == 60 and int(man[0]) == 0 and w2.mag == 30 and w2.ammo_type == "std", "viene con su cargador lleno y las balas que tenías siguen sueltas hasta que las cargues (%s, sueltas %d, %d puestas)" % [man, suel, w2.mag])
	_cuadra("con el segundo fusil")
	var vieja := LLEVAR.empunar(a, "back", "w_vector")
	ok(vieja == "w_m4a1+mira_holo", "al cambiarlo sale con su mira (%s)" % vieja)
	var nb := 0
	for id in REJ.llevado(a):
		if str(id).begins_with("carg:556:m4:") or str(id).begins_with("ammo:556"):
			nb += int(REJ.llevado(a)[id])
	ok(nb == 90, "y las balas quedan, también las del cargador puesto (%d)" % nb)
	_cuadra("con sus cargadores sin arma")
	LLEVAR.empunar(a, "back", vieja)
	ok(a.weapons.back.mag == 0 and a.weapons.back.has_meta("sin_carg"), "volver a levantarla no regala balas: viene sin cargador, que lo tenés vos")
	LLEVAR.empunar(a, "back", "w_vector")
	_cuadra("después de cambiarlo")
	# piezas
	LLEVAR.guardar(a, "pz_mira_lpvo", 1)
	LLEVAR.montar(a, "primary", "mira_lpvo")
	ok(PZ.de(a.weapons.primary).mira == "mira_lpvo" and a.inventory.count("pz_mira_holo") == 0 and "mira_holo" in LLEVAR.guardadas(a.weapons.primary) and a.inventory.count("pz_mira_lpvo") == 0, "montar una mira guarda la otra con el arma: no queda suelta")
	LLEVAR.montar(a, "primary", "mira_holo")
	LLEVAR.montar(a, "primary", "mira_lpvo")
	ok(PZ.de(a.weapons.primary).mira == "mira_lpvo" and LLEVAR.guardadas(a.weapons.primary) == ["mira_holo"], "se puede volver a poner la guardada, las veces que uno quiera")
	LLEVAR.guardar(a, "pz_mira_holo", 1)
	var tot: int = a.weapons.primary.mag + a.weapons.primary.reserve
	var tb := CARG.quitar(a, a.weapons.primary)
	ok(CARG.guardar(a, tb[0], tb[1]) and REJ.llevado(a).keys().reduce(func(n, i): return n + (int(REJ.llevado(a)[i]) if str(i).begins_with("carg:762x39:ak:ap") else 0), 0) == tot and tb[0] == "carg:762x39:ak:ap:t", "sacar el tambor no pierde balas (%d, %s)" % [tot, tb])
	_cuadra("con el tambor en el bolsillo")
	var otra_vez: Array = CARG.proximo(a, a.weapons.primary)
	var tq: Dictionary = a.layout[otra_vez[0]][otra_vez[1]]
	a.layout[otra_vez[0]][otra_vez[1]] = null
	ok(CARG.poner(a, a.weapons.primary, str(tq.id), int(tq.n)) == [] and a.weapons.primary.mag == int(tq.n), "y se le vuelve a poner")
	ok(LLEVAR.montar(a, "secondary", "mira_holo") != "" and a.inventory.count("pz_mira_holo") == 1, "una pistola no toma una holográfica")
	_cuadra("después de las piezas")
	# llenar hasta que no entre
	var pudo := 0
	for i in 40:
		if LLEVAR.guardar(a, "oro_lingote", 1) == 0:
			pudo += 1
	_cuadra("llena de oro (%d lingotes)" % pudo)
	ok(LLEVAR.guardar(a, "notebook", 1) == 1, "llena, no entra una notebook")
	ok(not LLEVAR.entra_todo_con(a, Gear.piece("pack_1")), "no deja pasar todo a una mochila más chica")
	var fuera := []
	var v = LLEVAR.vestir(a, Gear.piece("pack_1"), fuera)
	ok(v.id == "pack_3" and not fuera.is_empty(), "si igual se la pone, sobra %s" % fuera)
	_cuadra("con la mochila chica")
	fuera.clear()
	LLEVAR.vestir(a, Gear.piece("pack_4"), fuera)
	ok(fuera.is_empty(), "a una más grande entra todo")
	LLEVAR._restar(a, "oro_lingote", 1)
	REJ.acomodar(a)
	var id_ch: String = LLEVAR.id_equipo("helmet_3", 33.0)
	ok(LLEVAR.pieza_de(id_ch).dur == 33.0 and LLEVAR.pieza_de(id_ch).id == "helmet_3", "un casco guardado conserva su desgaste")
	a.inventory.items.erase("oro_lingote")
	REJ.acomodar(a)
	LLEVAR.guardar(a, "oro_lingote", 3)
	LLEVAR.guardar(a, id_ch, 1)
	LLEVAR.guardar(a, "joyas", 1)
	LLEVAR.guardar(a, "w_sniper_1+mira_larga", 1)
	_cuadra("con un casco y un fusil adentro")
	# tirar
	for id_t in REJ.llevado(a):
		if str(id_t).begins_with("carg:762x39:ak:ap"):
			LLEVAR._restar(a, id_t, 1)
			break
	LLEVAR._restar(a, "bandage", 1)
	REJ.acomodar(a)
	_cuadra("después de tirar")
	# extraer
	var enc := REJ.llevado(a)
	var cr := Profile.credits
	var alijo_j := int(Profile.supplies.get("joyas", 0))
	var r := _res()
	LLEVAR.volver(a, r, ["ak47", "m1911"])
	print("  extrajo: ", r)
	ok(Profile.credits - cr == int(r.cobro) and r.cobro >= 3 * int(Inventory.def("oro_lingote").value), "el oro se cobra ($ %d)" % r.cobro)
	ok(int(Profile.supplies.get("joyas", 0)) == alijo_j + 1, "las joyas van al alijo")
	ok(Profile.gear.any(func(g): return g.id == "helmet_3" and float(g.dur) == 33.0), "el casco va al alijo con su desgaste")
	ok("vector" in Profile.owned and TIENDA.piezas("ak47").get("mira", "") == "mira_lpvo" and TIENDA.piezas("ak47").get("carg", "") == "carg_tambor" and MC.puesto("ak47").id == "carg:762x39:ak:ap:t" and not Profile.supplies.has("pz_carg_tambor") and "mira_holo" in TIENDA.propias("ak47"), "el fusil vuelve con las piezas que tiene ahora, y lo que le sacaste vuelve suelto %s" % TIENDA.piezas("ak47"))
	var dentro := {}
	for k in REJ.KINDS:
		for e in Profile.contents[k]:
			if e is Dictionary:
				dentro[e.id] = int(dentro.get(e.id, 0)) + int(e.n)
	var de_ak := func(q: Dictionary) -> int: return q.keys().reduce(func(n, i): return n + (int(q[i]) if str(i).begins_with("carg:762x39:ak:") else 0), 0)
	ok(de_ak.call(dentro) == de_ak.call(enc) and de_ak.call(enc) > 0, "los cargadores siguen en el equipo (%s)" % dentro)
	# otra vez, y caer
	_salir()
	_cuadra("segunda salida")
	LLEVAR.guardar(a, "cuadro", 1)
	var cinto := {}
	for k in ["belt", "caja"]:
		for e in a.layout[k]:
			if e is Dictionary:
				cinto[e.id] = int(cinto.get(e.id, 0)) + int(e.n)
	cr = Profile.credits
	r = _res()
	LLEVAR.caer(a, r)
	print("  cayó: ", r)
	ok(Profile.credits - cr == int(r.cobro), "al caer sólo se cobra lo que iba en la caja")
	ok(not "ak47" in Profile.owned and "m4a1" in Profile.owned and Profile.equipped.primary == "m4a1", "pierde el fusil y queda uno básico")
	ok(not Profile.worn.has("helmet") and Profile.worn.vest.id == "vest_1" and Profile.worn.pack.id == "pack_1", "pierde lo puesto")
	var med := 0
	for e in Profile.contents.belt:
		med += int(e.n) if e is Dictionary else 0
	ok(not cinto.is_empty() and med > 0, "lo del cinturón se salva (%d cosas)" % med)
	_salir()
	_cuadra("tercera salida, con lo básico")
	ok(a.weapons.primary.mag > 0, "nunca sale sin balas (%d)" % a.weapons.primary.mag)
	_cargadores()
	# tienda
	Profile.credits = 20000
	ok(TIENDA.comprar("pz_mira_punto") and TIENDA.montar("m4a1", "mira_punto") and TIENDA.piezas("m4a1").mira == "mira_punto", "comprar y montar una mira")
	ok(TIENDA.desmontar("m4a1", "mira") and int(Profile.supplies.get("pz_mira_punto", 0)) == 0 and "mira_punto" in TIENDA.propias("m4a1"), "desmontarla la guarda con el arma")
	for t in TIENDA.trueques():
		for id in t.pide:
			if not Inventory.defs().has(str(id)):
				ok(false, "trueque pide algo que no existe: %s" % id)
	print("LLEVAR %d fallas" % fallas)
	get_tree().quit(1 if fallas > 0 else 0)
