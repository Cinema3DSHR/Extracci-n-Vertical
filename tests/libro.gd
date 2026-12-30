extends Node
## EL LIBRO DE CUENTAS CONTRA EL JUEGO DE VERDAD: jugadores que compran, venden, cambian, mejoran, juegan y extraen al azar con el código del juego. Escribe cada partida guardada para que
## el SQL del servidor las repita (tools/online/libro_test.sql): todo lo legítimo tiene que pasar sin tocar el margen de las partidas rápidas, y las trampas, no.
##   godot --headless --path . tests/libro.tscn -- <archivo> [jugadores] [pasos] [semilla]
const REJ := preload("res://systems/inventory/rejilla.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const LLEVAR := preload("res://systems/torre/llevar.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const REFUGIO := preload("res://systems/modes/refugio.gd")
const DOTACION := preload("res://systems/modes/dotacion.gd")
const DIA := preload("res://systems/modes/dia.gd")
const PREMIOS := preload("res://systems/modes/premios.gd")
const EN_LINEA := preload("res://systems/net/en_linea.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
var f: FileAccess
var r := RandomNumberGenerator.new()
var u := 0
var usos := {}

func _pasa(op: String, q := {}) -> void:
	usos[op] = int(usos.get(op, 0)) + 1
	f.store_line(JSON.stringify({"u": u, "op": op, "save": Profile.to_dict()}.merged(q, true)))

func _de(l: Array):
	return l[r.randi() % l.size()] if not l.is_empty() else null

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	f = FileAccess.open(a[0], FileAccess.WRITE)
	r.seed = int(a[3]) if a.size() > 3 else 7
	seed(r.seed)
	EN_LINEA.poner(Online)
	for i in int(a[1]) if a.size() > 1 else 20:
		u = i
		_nuevo()
		for _p in int(a[2]) if a.size() > 2 else 40:
			_paso()
		await get_tree().process_frame
	f.close()
	print("LIBRO %s" % usos)
	get_tree().quit()

var ids := []
func _nuevo() -> void:
	EN_LINEA.de_cero()
	DIA._guardado().entregado = 0
	_pasa("nuevo", {"dia": {"id": "oro", "pedido": DIA.hoy().pedido}})
	Profile.credits = r.randi_range(3000, 400000)
	Profile.xp = r.randi_range(0, 60000)
	Profile.stash_cap = 600
	for _i in 14:
		var id := str(_de(Inventory.defs().keys()))
		if not id.begins_with("_") and not id.begins_with("ammo_") and not str(Inventory.defs()[id].get("type", "")) in ["arma", "pieza", "equipo", "municion"] and not "+" in id and not "@" in id and not CARG.es(id):
			Profile.supplies[id] = r.randi_range(1, 12)
	for id in PZ.todas():
		if not str(id).begins_with("_") and id != PZ.NEGRA and str(PZ.ficha(id).get("s", "")) != "carg" and r.randf() < 0.15:
			Profile.supplies["pz_" + str(id)] = 1
	REJ.al_dia()
	_pasa("siembra")
	ids = Inventory.defs().keys().filter(func(i): return TIENDA.precio(str(i)) > 0 and not str(i).begins_with("_") and not str(i).begins_with("w_"))
	for g in Gear.data():
		if not str(g).begins_with("_") and TIENDA.precio("eq_" + g) > 0 and not ("eq_" + g) in ids:
			ids.append("eq_" + g)
	for k in Ammo.data().items:
		if not "ammo:" + k in ids:
			ids.append("ammo:" + k)
	for w in Firearm.all_stats():
		if not str(w).begins_with("_") and r.randf() < 0.3:
			for t in CARG.tamanos(w):
				ids.append(CARG.id_de(w, "std", t))

func _paso() -> void:
	match r.randi() % 24:
		0, 1, 2, 3:
			var id := str(_de(ids))
			if TIENDA.comprar_n(id, r.randi_range(1, 3)) > 0:
				_pasa("compra", {"que": id})
		4:
			var w := str(_de(Firearm.all_stats().keys().filter(func(i): return not str(i).begins_with("_") and not Profile.owned.has(i))))
			if TIENDA.comprar_asi(w, TIENDA.recomendada(w, 9000) if r.randf() < 0.6 else {}):
				_pasa("arma", {"que": w})
		5, 6:
			var e = _de(REJ.del_alijo())
			if e != null and TIENDA.vender(e) >= 0:
				_pasa("vende", {"que": str(e.id)})
		7:
			TIENDA.vender_valioso()
			_pasa("vende_todo")
		8, 9:
			var w := str(_de(Profile.owned))
			var p := str(_de(PZ.para(w, str(_de(PZ.LUGARES))))) if r.randf() < 0.9 else ""
			if p != "" and p != "<null>" and (TIENDA.comprar_para(w, p) if r.randf() < 0.6 else TIENDA.montar(w, p)):
				_pasa("pieza", {"que": w + "+" + p})
		10:
			var w := str(_de(Profile.owned))
			var l = _de(TIENDA.piezas(w).keys())
			if l != null and TIENDA.desmontar(w, str(l)):
				_pasa("saca", {"que": w})
		11, 12:
			var t = _de(TIENDA.trueques().filter(func(x): return TIENDA.puede_trueque(x)))
			if t != null and TIENDA.trocar(t):
				_pasa("trueque", {"que": str(t.da)})
		13:
			var b = _de(Progression.bundles())
			if b != null and TIENDA.comprar_paquete(b):
				_pasa("paquete")
		14:
			if TIENDA.agrandar_caja() if r.randf() < 0.5 else REJ.ampliar():
				_pasa("agranda")
		15:
			var c := str(_de(REFUGIO.datos()).id)
			if r.randf() < 0.5:                             # con lo que pide en la mano
				for i in REFUGIO.sigue(c).get("pide", {}):
					Profile.supplies[i] = int(REFUGIO.sigue(c).pide[i])
				_pasa("siembra")
			if REFUGIO.mejorar(c):
				_pasa("refugio", {"que": c})
		16:
			if not REFUGIO.retirar().is_empty():
				_pasa("enfermeria")
			for g in TIENDA.gastados():
				TIENDA.reparar(g.p)
			_pasa("repara")
		17:
			var k = _de(DOTACION.reglas().kits)
			var q := DOTACION.kit(k)
			if DOTACION.comprar(q[0], int(q[1])):
				_pasa("kit rápidas")
			var id := str(_de(DOTACION.reglas().paquetes.keys()))
			var l: Array = _de(DOTACION.reglas().paquetes[id])
			if DOTACION.comprar({id: int(l[0])}, int(l[1])):
				_pasa("bolsa rápidas", {"que": id})
			var w := str(_de(Profile.owned))
			var t := str(_de(DOTACION.ESPECIALES))
			if Ammo.data().items.has(Ammo.item_id(w, t)):
				if r.randf() < 0.1:                                   # las que quedaban de antes de la 0.99.35 se devuelven en créditos
					DOTACION.bolsa()["ammo:" + Ammo.item_id(w, t)] = 1
					DOTACION.bolsa()
					_pasa("devuelve balas rápidas", {"que": w + ":" + t})
		18:
			for i in Profile.gear.size():
				if r.randf() < 0.4 and i < Profile.gear.size():
					REJ.vestir(i)
			if r.randf() < 0.4:
				REJ.desvestir(str(_de(Profile.worn.keys())))
			var w := str(_de(Profile.owned))
			Profile.equipped[Profile.slot_for(w)] = w
			REJ.llenar()
			Profile.save()
			_pasa("se viste")
		19:
			var w := str(_de(Profile.owned))
			MC.preparar(w, r.randi_range(1, 4), ["vest", "belt", "pack"])
			Profile.save()
			_pasa("carga", {"que": w})
			for i in MC.lista().size():
				if r.randf() < 0.3:
					if r.randf() < 0.5: MC.vaciar(["alijo", i])
					else: MC.meter(["alijo", i], str(_de(["std", "ap", "hp"])))
			Profile.save()
			_pasa("cargadores")
			var ta: Array = CARG.tamanos(w)                            # desde la hoja del arma: comprar varios, que van al chaleco, y comprar y llenar
			if MC.fisica(w) and MC.comprar_y_llevar(CARG.id_de(w, "std", str(_de(ta))), r.randi_range(1, 4)):
				Profile.save()
				_pasa("compra al chaleco", {"que": w})
			if MC.comprar_y_llenar(w, MC.todos(w, ["arma", "vest", "belt"]), str(_de(["std", "tr", "hp", "ap"]))):
				Profile.save()
				_pasa("compra y llena", {"que": w})
			for s in ["primary", "secondary"]:                         # una rápida: las especiales se gastan
				for t in ["tr", "hp", "ap"]:
					var b := "ammo:" + Ammo.item_id(DOTACION.arma(s), t)
					if DOTACION.tengo(b) > 0:
						DOTACION._se_tiraron(b, r.randi_range(1, DOTACION.tengo(b)))
						Profile.save()
						_pasa("tira en rápidas", {"que": b})
		20:
			var t := str(_de(EQUIPO.telas().telas.keys()))
			if not EQUIPO.tiene_tela(t) and EQUIPO.comprar_tela(t):
				_pasa("tela", {"que": t})
		21:
			var secs := r.randi_range(180, 600)
			var res := {"gano": r.randf() < 0.5, "bajas": r.randi_range(0, 18), "cabezas": r.randi_range(0, 5), "puntos": r.randi_range(100, 1500), "segundos": secs, "mapa": "nucleo", "modo": "duelo", "medallas": [], "xp": 0, "cr": 0}
			PREMIOS.cobrar(res)
			_pasa("rápida", {"secs": secs})
		22, 23:
			_extraccion()

func _extraccion() -> void:
	Profile.save()
	_pasa("abre", {"contrato": 0})
	Profile.begin_raid("nightfall")
	var ini := [Profile.equipped.primary, Profile.equipped.secondary]
	var a = ActorS.new()
	a.is_player = true
	add_child(a)
	for s in ["primary", "secondary"]:
		if str(Profile.equipped[s]) != "":
			PZ.poner(a.give_weapon(s, Profile.equipped[s]), TIENDA.piezas(Profile.equipped[s]))
	a.equip("primary")
	LLEVAR.desplegar(a)
	if r.randf() < 0.7:
		_pasa("adentro")
	if r.randf() < 0.12:                                    # se cortó: al volver a abrir el juego lo da por perdido
		a.free()
		Profile.recover_raid()
		LLEVAR.abandonar()
		Profile.recovered = {}
		_pasa("cierra", {"parte": {"res": "abandono"}, "secs": 200})
		return
	var bajas := r.randi_range(0, 6)
	for _i in r.randi_range(0, 9):
		var id := str(_de(Inventory.defs().keys()))
		if id.begins_with("_") or id.begins_with("ammo_") or preload("res://systems/ui/rejilla_ui.gd").nivel(id) >= 5 or Gear.def(id.trim_prefix("eq_")).has("viejo"):
			continue
		REJ.meter(a.layout, id, 1, REJ.orden_de(id))
		a.inventory.items[id] = int(a.inventory.items.get(id, 0)) + 1
	for w in a.weapons.values():                             # tiró
		w.mag = maxi(w.mag - r.randi_range(0, 12), 0)
	for s in REJ.KINDS:
		var l: Array = a.layout[s]
		for i in l.size():
			if l[i] is Dictionary and r.randf() < 0.2 and not CARG.es(str(l[i].id)):
				l[i] = null
	var res := "extraido" if r.randf() < 0.65 else "muerto"
	var x := {"botin": [], "valor": 0, "armas": [], "vendidas": [], "salvado": [], "perdido": [], "alijo": [], "cobro": 0, "lleno": false}
	Profile.begin_batch()
	var ped := [0, 0]
	if res == "extraido":
		LLEVAR.volver(a, x, ini)
		x.valor = x.botin.reduce(func(t, q): return t + int(q[2]), 0) + x.alijo.reduce(func(t, q): return t + int(q[2]), 0)
		ped = DIA.entregar(x.botin + x.alijo)
		Profile.credits += int(ped[1])
	else:
		LLEVAR.caer(a, x)
	Profile.end_raid(res)
	Progression.record({"mode": "extraccion", "result": res, "kills": bajas, "loot": int(x.valor), "map": "nightfall"})
	Profile.end_batch()
	a.free()
	_pasa("cierra", {"parte": {"res": res, "bajas": bajas, "valor": int(x.valor), "secs": 700, "pedido": int(ped[0])}, "secs": 700})
