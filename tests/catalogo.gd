extends Node
## EL CATÁLOGO DEL SERVIDOR: todo lo que se compra, se vende o se encuentra, con sus precios, sacado del juego (docs/SERVIDOR.md).
##   godot --headless --path . tests/catalogo.tscn                 comprueba que supabase/catalogo.json está al día y que las cuentas cierran
##   godot --headless --path . tests/catalogo.tscn -- escribir     lo vuelve a escribir (después: python3 tools/online/servidor.py catalogo)
##   godot --headless --path . tests/catalogo.tscn -- npc 1000     arma la gente del mundo, una sola vez (supabase/npc.json)
## Un objeto nuevo no necesita nada acá: se carga en data/*.json con su precio y sale solo.
const TIENDA := preload("res://systems/inventory/tienda.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const REFUGIO := preload("res://systems/modes/refugio.gd")
const DOTACION := preload("res://systems/modes/dotacion.gd")
const DIA := preload("res://systems/modes/dia.gd")
const PLAN := preload("res://systems/torre/plan.gd")
const LLEVAR := preload("res://systems/torre/llevar.gd")
const PAD := preload("res://systems/ai/padron.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const EN_LINEA := preload("res://systems/net/en_linea.gd")
const RUTA := "res://supabase/catalogo.json"

var c := {}                          ## id → fila
var mal := 0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0 and a[0] == "npc":
		_npc(int(a[1]) if a.size() > 1 else 1000)
		get_tree().quit(0)
		return
	var d := hacer()
	_revisar()
	if a.size() > 0 and a[0] == "escribir":
		_escribir(RUTA, d)
		print("catálogo: %d cosas, versión %s" % [d.catalogo.size(), d.version])
	else:
		var v = JSON.parse_string(FileAccess.get_file_as_string(RUTA)) if FileAccess.file_exists(RUTA) else null
		var al_dia: bool = v is Dictionary and str(v.version) == str(d.version)
		mal += int(not al_dia)
		print("%s catálogo al día [%d cosas]%s" % ["ok   " if al_dia else "FALLA", c.size(), "" if al_dia else ": correr con «-- escribir» y subirlo"])
	print("== CATÁLOGO: %d fallas ==" % mal)
	get_tree().quit(int(mal > 0))

static func _escribir(ruta: String, d) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t", true))
	f.close()

func hacer() -> Dictionary:
	_mejor_oferta()
	_todo()
	var lim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://supabase/limites.json"))
	var d := {"catalogo": c.values(), "reglas": _reglas(lim), "eventos": lim.eventos}
	d["version"] = JSON.stringify(d, "", true).md5_text().left(12)
	return d

# ------------------------------------------------------------------------------------------------ precios

var _off := 0.0                      ## la mejor oferta del día posible
func _mejor_oferta() -> void:
	for x in Progression.cfg("deals").discounts:
		_off = maxf(_off, float(x))
func _oferta(p: float) -> float:
	var m := p
	for x in Progression.cfg("deals").discounts:
		m = minf(m, roundf(p * (1.0 - float(x) / 100.0)))
	return m

func _pon(id: String, tipo: String, nombre: String, precio, cuesta, rinde: float, q := {}) -> void:
	var r := {"id": id, "tipo": tipo, "nombre": nombre, "precio": precio, "cuesta": cuesta, "rinde": snappedf(rinde, 0.001), "rinde_inc": snappedf(rinde, 0.001),
		"nivel": 1, "rareza": 1, "da": {}, "pide": [], "cae": false, "dur": null, "usd": null}
	r.merge(q, true)
	if r.precio != null:
		r.precio = snappedf(float(r.precio), 0.001)
	if r.cuesta != null:
		r.cuesta = snappedf(float(r.cuesta), 0.001)
	c[id] = r

func _todo() -> void:
	var tq := {}                                                    # lo que se consigue cambiando cosas
	for t in TIENDA.trueques():
		var id := "mej_caja_%d" % int(t.n) if str(t.da) == "caja" else _suelto(str(t.da))
		tq[id] = tq.get(id, []) + [{"n": 1 if str(t.da) == "caja" else int(t.n), "pide": t.pide, "cr": 0}]
	for id in Firearm.all_stats():
		if str(id).begins_with("_"):
			continue
		var s: Dictionary = Firearm.all_stats()[id]
		var p := float(s.get("price", 0))
		var cid := CARG.id_de(id, "std")
		var da := {}
		if CARG.fisico(cid):
			da = {"puesto": {_suelto(cid): 1, CARG.bala(cid): CARG.cabe(cid)}, "mas": {_suelto(cid): 1 if PZ.es_pistola(id) else 2}}
		else:
			da = {"puesto": {CARG.bala(cid): CARG.cabe_en(id)}}
		_pon("w_" + id, "arma", str(s.name), p, p, p * 0.4, {"da": da, "rareza": mini(RUI.nivel("w_" + id), 4), "rinde_inc": p * 0.4 + 60.0})
	for id in Gear.data():
		if str(id).begins_with("_"):
			continue
		var g := Gear.def(id)
		var p := float(g.get("price", 0))
		var fijo: bool = EQUIPO.es_fija(id)
		var q := {"nivel": TIENDA.nivel_pide("eq_" + id), "rareza": mini(int(g.lvl), 6) if not g.has("viejo") else 1, "dur": float(g.get("dur", 0)), "cae": not g.has("viejo") and not fijo and id != "pack_1"}
		if g.has("viejo"):
			var otra := float(Gear.def(str(g.viejo[0])).get("price", 0)) if str(g.viejo[0]) != "" else 0.0
			_pon("eq_" + id, "equipo", str(g.name), null, null, float(g.viejo[1]) + otra, q)
		elif fijo or p <= 0.0:
			_pon("eq_" + id, "equipo", str(g.name), p, 0.0, 0.0, q)
		else:
			_pon("eq_" + id, "equipo", str(g.name), p, _oferta(p) if int(g.lvl) <= 3 else p, p * 0.4, q)
	for id in PZ.todas():
		if str(id).begins_with("_"):
			continue
		var f: Dictionary = PZ.todas()[id]
		var p := float(f.get("precio", 0))
		var venta: bool = p > 0.0 and int(f.get("tier", 1)) < 6 and id != PZ.NEGRA
		_pon("pz_" + id, "pieza", str(f.n), p if venta else null, p if venta else null, p * 0.4, {"nivel": TIENDA.nivel_pide("pz_" + id), "rareza": 6 if id == PZ.NEGRA else int(f.get("tier", 1)),
			"cae": str(f.get("s", "")) != "carg"})
	for k in Ammo.data().items:
		var it: Dictionary = Ammo.data().items[k]
		var u := float(it.get("price", 0)) / maxf(float(it.get("box", 20)), 1.0)
		_pon("ammo:" + k, "municion", str(it.get("name", k)), u, u, u * 0.5, {"nivel": TIENDA.nivel_pide("ammo:" + k), "rareza": mini(RUI.nivel("ammo:" + k), 4)})
	for w in Firearm.all_stats():
		if str(w).begins_with("_"):
			continue
		for l in CARG.tamanos(w):
			var id := CARG.id_de(w, "std", l)
			var p := float(TIENDA.precio_carg(id))
			_pon(_suelto(id), "cargador", CARG.nombre(id), p, p, p * 0.4, {"nivel": TIENDA.nivel_pide(id)})
	var vende: float = REFUGIO.VENDE.max()
	for id in Inventory.defs():
		var it: Dictionary = Inventory.defs()[id]
		var t := str(it.get("type", ""))
		if str(id).begins_with("_") or t in ["arma", "pieza", "equipo", "municion"] or "+" in str(id) or "@" in str(id):
			continue
		var p := float(TIENDA.precio_base(id))
		var rinde := maxf(float(it.get("value", 0)) * vende, p * 0.5 if t in ["medico", "explosivo"] else 0.0)
		var cu = null
		if p > 0.0:
			cu = _oferta(p)
			for b in Progression.bundles():
				if b.items.has(id):
					cu = minf(cu, _oferta(p) if Profile.supply_price(id) >= 1 << 29 else p * (1.0 - float(b.off) / 100.0))
		_pon(id, "objeto", str(it.name), p if p > 0.0 else null, cu, rinde, {"rareza": RUI.nivel(id), "nivel": TIENDA.nivel_pide(id), "cae": id in ["diamante_negro", "moneda_negra"]})
	for t in EQUIPO.telas().telas:
		var p := float(EQUIPO.telas().telas[t].precio)
		_pon("tela_" + t, "tela", str(EQUIPO.telas().telas[t].get("n", t)), p, p, 0.0)
	# lo que se agranda
	for i in range(1, REJ.CAJA_PRECIO.size()):
		_pon("mej_caja_%d" % i, "mejora", "Caja de seguridad %d" % (i + 1), REJ.CAJA_PRECIO[i], REJ.CAJA_PRECIO[i], 0.0)
	_pon("mej_alijo", "mejora", "Una casilla del alijo", float(REJ.AMPLIAR_CR) / REJ.AMPLIAR_N, float(REJ.AMPLIAR_CR) / REJ.AMPLIAR_N, 0.0)
	for q in REFUGIO.datos():
		for i in q.niveles.size():
			var n: Dictionary = q.niveles[i]
			tq["mej_%s_%d" % [q.id, i + 1]] = [{"n": 1, "pide": n.pide, "cr": int(n.cr)}]
			_pon("mej_%s_%d" % [q.id, i + 1], "mejora", str(n.n), null, null, 0.0, {"da": {"mas": {"mej_alijo": REFUGIO.LUGAR[i + 1] - REFUGIO.LUGAR[i]}} if q.id == "deposito" else {}})
	# la bolsa de las partidas rápidas
	var r := DOTACION.reglas()
	var off := {}
	for k in r.kits:
		for id in k.items:
			var z := "ammo" if str(id).begins_with("ammo:") else str(id)
			off[z] = maxf(off.get(z, 0.0), float(k.off) / 100.0)
	for id in r.paquetes:
		var u := 1e9
		for x in r.paquetes[id]:
			u = minf(u, float(x[1]) / float(x[0]))
		var l: Array = r.paquetes[id]
		_pon("rap|" + id, "rapida", str(Inventory.def(id).name), u, minf(u, float(l[0][1]) / float(l[0][0]) * (1.0 - off.get(id, 0.0)) * 0.97), 0.0)
	for w in Firearm.all_stats():
		if str(w).begins_with("_"):
			continue
		for t in DOTACION.ESPECIALES:
			if Ammo.data().items.has(Ammo.item_id(w, t)):
				var x := DOTACION.paquete_bala(w, t)
				var u := float(x[1]) / float(x[0])
				_pon("rap|" + ("ammo:" + Ammo.item_id(w, t)), "rapida", str(Ammo.data().items[Ammo.item_id(w, t)].get("name", t)), u, u * 0.7 * 0.97, u * DOTACION.DEVUELVE)      # ya no se venden (0.99.35): las que quedaban se devuelven
	for id in tq:
		if c.has(id):
			c[id].pide = tq[id]
		else:
			_falla("el trueque da algo que no está en el catálogo: " + id)

## Un cargador sin decir con qué balas: «carg:556:m4:a»; lo demás, igual.
static func _suelto(id: String) -> String:
	return "carg:" + CARG.fam(id) + (":" + CARG.letra(id) if CARG.letra(id) != "" else "") if CARG.es(id) else id

func _vale(cosas: Dictionary) -> float:
	var v := 0.0
	for id in cosas:
		if c.has(id) and c[id].cuesta != null:
			v += float(c[id].cuesta) * int(cosas[id])
		else:
			_falla("un premio da algo sin precio: " + str(id))
	return v

func _reglas(lim: Dictionary) -> Dictionary:
	var l: Dictionary = lim.limites.duplicate()
	var top := {}
	for k in Progression.cfg("contracts").pool:
		var a: Array = top.get(k.kind, [0, 0])
		top[k.kind] = [maxi(a[0], int(k.cr)), maxi(a[1], int(k.xp))]
	for j in 2:
		var o := top.values().map(func(x): return x[j])
		o.sort()
		o.reverse()
		l["contratos_cr" if j == 0 else "contratos_xp"] = o.slice(0, int(Progression.cfg("contracts").per_day)).reduce(func(x, y): return x + y, 0)
	var e := Progression.cfg("emergency")
	var kit := 0.0
	for w in Firearm.all_stats():
		if not str(w).begins_with("_"):
			var it := Ammo.item(w, "std")
			kit = maxf(kit, float(it.get("price", 0)) * int(e.ammo_boxes) + float(TIENDA.precio_carg(CARG.id_de(w, "std"))) * 3)
	l["kit"] = ceili(kit + _vale({"bandage": int(e.bandages)}))
	var enc := {}
	for x in preload("res://systems/modes/encargos.gd").datos().lista:
		enc[x.id] = {"valor": ceili(float(x.da.cr) + _vale(x.da.items)), "xp": int(x.da.xp)}
	var x := {}
	for k in Progression.cfg("xp"):
		if k != "_doc":
			x[k] = Progression.cfg("xp")[k]
	return {"limites": l, "botin": lim.botin, "xp": x, "encargos": enc, "contratos": PLAN.MERIDIANO.map(func(q): return [q[0], q[2], q[3], q[4], q[5]]),
		"diario": REFUGIO.DIARIO.map(func(q): return ceili(_vale(q))),
		"basicas": LLEVAR.BASICAS.map(func(w): return "w_" + w) + EQUIPO.FIJAS.values().map(func(i): return "eq_" + str(i)) + ["eq_pack_1"],
		"dias": {"ids": DIA.DIAS.map(func(q): return q.id), "pedidos": DIA.PEDIDOS, "lugares": DIA.LUGARES.map(func(q): return [q.id, q.k, q.get("de", [])]), "donde": DIA.DONDE},
		"inicio": {"cr": Profile.START_CREDITS, "xp": 0, "save": EN_LINEA.perfil_nuevo()}}

# ------------------------------------------------------------------------------------------------ que las cuentas cierren

func _falla(t: String) -> void:
	mal += 1
	print("FALLA " + t)

func _revisar() -> void:
	for id in c:
		var q: Dictionary = c[id]
		if q.nombre == "" or q.nombre == "<null>":
			_falla("%s no tiene nombre" % id)
		if q.cuesta != null and float(q.cuesta) < float(q.rinde) - 0.01:
			_falla("%s se vende más caro (%s) de lo que se puede comprar (%s): plata sin fin" % [id, q.rinde, q.cuesta])
		for x in q.pide:                                            # y cambiar cosas para vender lo que dan tampoco puede dejar ganancia
			var da := float(q.rinde) * int(x.n)
			var sale := float(x.cr)
			for i in x.pide:
				if not c.has(i):
					_falla("%s pide algo que no existe: %s" % [id, i])
				else:
					sale += float(c[i].rinde) * int(x.pide[i])
			if da > sale * 1.6 and da - sale > 400:
				print("aviso %s: cambiando cosas por %d se consigue algo que se vende a %d" % [id, sale, da])
		for k in q.da:
			for i in q.da[k]:
				if not c.has(i):
					_falla("%s trae algo que no está en el catálogo: %s" % [id, i])

# ------------------------------------------------------------------------------------------------ la gente del mundo

func _npc(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	PAD.de_prueba()
	var o := []
	var visto := {}
	while o.size() < n:
		PAD.de_prueba()
		PAD.sembrar(rng)
		for id in PAD.datos().gente:
			var f := PAD.ficha(id)
			if visto.has(str(f.n).to_lower()) or o.size() >= n:
				continue
			visto[str(f.n).to_lower()] = true
			o.append([f.n, f.s, f.p, f.h, f.g, f.z])
	var fl := FileAccess.open("res://supabase/npc.json", FileAccess.WRITE)
	fl.store_string("[\n" + ",\n".join(o.map(func(x): return JSON.stringify(x))) + "\n]\n")
	print("%d personas" % o.size())
