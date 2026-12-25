extends Node
## INVENTARIO de la incursión sin mapa: rejilla, tienda, piezas, levantar, cambiar, tirar, extraer y caer. Lo que se comprueba es que nada se duplica ni se pierde.
##   godot --headless --path . tests/llevar.tscn        → termina con «LLEVAR n fallas»
const REJ := preload("res://systems/inventory/rejilla.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const LLEVAR := preload("res://systems/torre/llevar.gd")
const PZ := preload("res://systems/actor/piezas.gd")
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

func _ready() -> void:
	seed(4)
	Al.perfil()
	Profile.stash_cap = 400
	var bal0 := {}
	for k in ["belt", "vest", "pack", "caja"]:
		for e in Profile.contents[k]:
			if e is Dictionary:
				bal0[e.id] = int(bal0.get(e.id, 0)) + int(e.n)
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
	a.inventory.items.erase("ammo:556_std")
	LLEVAR.guardar(a, "ammo_556_ap", 2)
	_cuadra("vendas y balas de otro calibre")
	ok(a.inventory.count("ammo:556_ap") == 60, "las balas sin arma quedan guardadas (%d)" % a.inventory.count("ammo:556_ap"))
	ok(LLEVAR.lugar_libre(a, "m4a1") == "back", "un segundo fusil va al costado")
	LLEVAR.empunar(a, "back", "w_m4a1+mira_holo")
	ok(a.weapons.back.ammo_type == "ap" and a.weapons.back.reserve == 60 and a.inventory.count("ammo:556_ap") == 0, "y toma sola las balas que tenías (%s %d)" % [a.weapons.back.ammo_type, a.weapons.back.reserve])
	_cuadra("con el segundo fusil")
	var antes := REJ.llevado(a)
	var vieja := LLEVAR.empunar(a, "back", "w_vector")
	ok(vieja == "w_m4a1+mira_holo", "al cambiarlo sale con su mira (%s)" % vieja)
	ok(a.inventory.count("ammo:556_ap") == 60 + 30, "y las balas quedan, también las del cargador (%d)" % a.inventory.count("ammo:556_ap"))
	LLEVAR.empunar(a, "back", vieja)
	ok(a.weapons.back.mag == 0 and a.weapons.back.reserve == 90, "volver a levantarla no regala balas (%d + %d)" % [a.weapons.back.mag, a.weapons.back.reserve])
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
	LLEVAR.desmontar(a, "primary", "carg")
	ok(a.weapons.primary.mag + a.weapons.primary.reserve == tot, "sacar el tambor no pierde balas (%d)" % tot)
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
	var fuera := {}
	var v = LLEVAR.vestir(a, Gear.piece("pack_1"), fuera)
	ok(v.id == "pack_3" and not fuera.is_empty(), "si igual se la pone, sobra %s" % fuera)
	_cuadra("con la mochila chica")
	fuera.clear()
	LLEVAR.vestir(a, Gear.piece("pack_4"), fuera)
	ok(fuera.is_empty(), "a una más grande entra todo")
	LLEVAR._restar(a, "oro_lingote", 1)
	REJ.acomodar(a)
	var id_ch: String = LLEVAR.id_equipo("helmet_4", 33.0)
	ok(LLEVAR.pieza_de(id_ch).dur == 33.0 and LLEVAR.pieza_de(id_ch).id == "helmet_4", "un casco guardado conserva su desgaste")
	a.inventory.items.erase("oro_lingote")
	REJ.acomodar(a)
	LLEVAR.guardar(a, "oro_lingote", 3)
	LLEVAR.guardar(a, id_ch, 1)
	LLEVAR.guardar(a, "joyas", 1)
	LLEVAR.guardar(a, "w_sniper_1+mira_larga", 1)
	_cuadra("con un casco y un fusil adentro")
	# tirar
	LLEVAR.sacar_balas(a, "762x39_ap", 30)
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
	ok(Profile.gear.any(func(g): return g.id == "helmet_4" and float(g.dur) == 33.0), "el casco va al alijo con su desgaste")
	ok("vector" in Profile.owned and TIENDA.piezas("ak47").get("mira", "") == "mira_lpvo" and not TIENDA.piezas("ak47").has("carg") and "carg_tambor" in TIENDA.propias("ak47") and "mira_holo" in TIENDA.propias("ak47"), "el fusil vuelve con las piezas que tiene ahora, y lo que le sacaste sigue siendo de él %s" % TIENDA.piezas("ak47"))
	var dentro := {}
	for k in REJ.KINDS:
		for e in Profile.contents[k]:
			if e is Dictionary:
				dentro[e.id] = int(dentro.get(e.id, 0)) + int(e.n)
	ok(int(dentro.get("762x39_ap", 0)) + int(dentro.get("ammo:762x39_ap", 0)) == int(enc.get("ammo:762x39_ap", 0)), "las balas siguen en el equipo (%s)" % dentro)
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
	ok(a.weapons.primary.reserve > 0, "nunca sale sin balas (%d)" % a.weapons.primary.reserve)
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
