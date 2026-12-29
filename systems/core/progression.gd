class_name Progression
extends RefCounted
## Progresión y economía del jugador (datos en data/economy.json; estado guardado en Profile: xp, history, contracts, kit_t, premium).
## * Nivel de jugador por experiencia (XP) con premio en créditos al subir.
## * Destreza (0–1) con las últimas partidas: el nivel de los rivales sale del nivel del jugador ± la destreza (si perdés seguido,
##   los rivales aflojan; si extraés y matás seguido, aprietan).
## * Contratos diarios (3, iguales para todos ese día) que se cobran solos al cumplirse.
## * Ofertas del día y paquetes con descuento, reparación de casco/chaleco, kit de reposición gratis contra la bancarrota.
## Regla: el dinero real nunca compra poder (ver «premium»); todo lo que ayuda a pelear se gana jugando.

static var _data := {}

static func data() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/economy.json"))
		_data = d if d is Dictionary else {}
	return _data

static func cfg(section: String) -> Dictionary:
	var s = data().get(section, {})
	return s if s is Dictionary else {}

# ---------------------------------------------------------------- nivel y experiencia

## XP que pide pasar del nivel `lv` al siguiente.
static func xp_need(lv: int) -> int:
	var x := cfg("xp")
	return int(x.base) + int(x.step) * (lv - 1)

## {level, into, need}: nivel actual, XP dentro del nivel y XP que pide el siguiente.
static func level_info(xp: int) -> Dictionary:
	var lv := 1
	var rest := maxi(xp, 0)
	var top := int(cfg("xp").max_level)
	while lv < top and rest >= xp_need(lv):
		rest -= xp_need(lv)
		lv += 1
	return {"level": lv, "into": rest, "need": xp_need(lv)}

static func level() -> int:
	return int(level_info(Profile.xp).level)

## Suma XP; si sube de nivel cobra el premio. Devuelve los niveles nuevos alcanzados.
static func add_xp(n: int) -> Array:
	var before := level()
	Profile.xp = maxi(Profile.xp + n, 0)
	var after := level()
	var gained: Array = []
	var x := cfg("xp")
	for lv in range(before + 1, after + 1):
		gained.append(lv)
		Profile.credits += int(x.level_cr_base) + int(x.level_cr_step) * lv
	return gained

static func level_reward(lv: int) -> int:
	var x := cfg("xp")
	return int(x.level_cr_base) + int(x.level_cr_step) * lv

# ---------------------------------------------------------------- destreza y nivel de los rivales


# ---------------------------------------------------------------- resultado de una partida

## Anota una partida y reparte XP, contratos y premios en UN guardado. r = {mode: "extraccion"|"rapida", result, kills, loot, map, win}
## Devuelve el informe para la pantalla de resultado: {xp, levels, level_cr, contracts:[{text, cr, xp}], contract_cr, cr_quick}
static func record(r: Dictionary) -> Dictionary:
	var x := cfg("xp")
	var mode := str(r.get("mode", "extraccion"))
	var res := str(r.get("result", ""))
	var kills := int(r.get("kills", 0))
	var loot := int(r.get("loot", 0))
	var win := bool(r.get("win", res == "extraido"))
	var xp := 0
	var cr_quick := 0
	if mode == "rapida":
		var q := cfg("quick")
		xp = int(x.quick_play) + int(x.quick_kill) * kills + (int(x.quick_win) if win else 0)
		cr_quick = int(q.cr_play) + int(q.cr_kill) * kills + (int(q.cr_win) if win else 0)
	else:
		match res:
			"extraido":
				xp = int(x.extract) + int(x.kill) * kills + loot / int(x.loot_div)
			"muerto":
				xp = int(x.death) + int(x.kill) * kills
			_:
				xp = int(x.abandon)
	Profile.begin_batch()
	Profile.credits += cr_quick
	Profile.history.append({"m": mode, "r": res, "k": kills, "ok": win})
	while Profile.history.size() > int(cfg("skill").window):
		Profile.history.pop_front()
	# contratos
	var done: Array = []
	var ccr := 0
	for c in contracts():
		if bool(c.done):
			continue
		var add := 0
		match str(c.kind):
			"extract":
				add = 1 if mode != "rapida" and res == "extraido" else 0
			"kills":
				add = kills
			"loot":
				add = int(c.goal) if mode != "rapida" and res == "extraido" and loot >= int(c.goal) else 0
			"quick_win":
				add = 1 if mode == "rapida" and win else 0
			"map":
				add = 1 if mode != "rapida" and res == "extraido" and str(r.get("map", "")) == str(c.get("map", "")) else 0
		if add <= 0:
			continue
		c.prog = mini(int(c.prog) + add, int(c.goal))
		if int(c.prog) >= int(c.goal):
			c.done = true
			Profile.credits += int(c.cr)
			xp += int(c.xp)
			ccr += int(c.cr)
			done.append({"text": contract_text(c), "cr": int(c.cr), "xp": int(c.xp)})
	var before_cr := Profile.credits
	var levels := add_xp(xp)
	var level_cr := Profile.credits - before_cr
	Profile.save()
	Profile.end_batch()
	Profile.changed.emit()
	return {"xp": xp, "levels": levels, "level_cr": level_cr, "contracts": done, "contract_cr": ccr, "cr_quick": cr_quick}

# ---------------------------------------------------------------- contratos diarios

static func day() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)

## Contratos de hoy (se arman al primer pedido del día; el progreso queda en Profile.contracts).
static func contracts() -> Array:
	var today := day()
	if int(Profile.contracts.get("day", -1)) != today or not (Profile.contracts.get("list") is Array):
		var cc := cfg("contracts")
		var pool: Array = cc.pool
		var rng := RandomNumberGenerator.new()
		rng.seed = today * 7919 + 13
		var picks: Array = []
		var kinds := {}
		var guard := 0
		while picks.size() < int(cc.per_day) and guard < 200:
			guard += 1
			var i := rng.randi_range(0, pool.size() - 1)
			var p: Dictionary = pool[i]
			if kinds.has(str(p.kind)):
				continue                       # tres contratos de tipos distintos
			kinds[str(p.kind)] = true
			var c := p.duplicate()
			c["prog"] = 0
			c["done"] = false
			picks.append(c)
		Profile.contracts = {"day": today, "list": picks}
	return Profile.contracts.list

static func contract_text(c: Dictionary) -> String:
	var t := str(c.get("text", ""))
	return t % int(c.goal) if t.contains("%d") else t

## Horas y minutos que faltan para los contratos y ofertas nuevos.
static func time_left_text() -> String:
	var s := 86400 - int(Time.get_unix_time_from_system()) % 86400
	return "%d h %02d min" % [s / 3600, (s % 3600) / 60]

# ---------------------------------------------------------------- tienda: ofertas, paquetes, nivel del equipo

## Ofertas de hoy: [{id, t ("supply"|"gear"), off}]. Iguales para todos ese día.
static func deals() -> Array:
	var dc := cfg("deals")
	var cands: Array = []
	for e in Profile.SHOP:
		cands.append({"id": str(e[0]), "t": "supply"})
	for id in Gear.data():
		if not str(id).begins_with("_") and int(Gear.def(str(id)).lvl) <= 3:
			cands.append({"id": str(id), "t": "gear"})
	var rng := RandomNumberGenerator.new()
	rng.seed = day() * 104729 + 7
	var out: Array = []
	var offs: Array = dc.discounts
	while out.size() < int(dc.count) and not cands.is_empty():
		var i := rng.randi_range(0, cands.size() - 1)
		var c: Dictionary = cands[i]
		cands.remove_at(i)
		c["off"] = int(offs[out.size() % offs.size()])
		out.append(c)
	return out

static func deal_off(id: String) -> int:
	for d in deals():
		if str(d.id) == id:
			return int(d.off)
	return 0


static func gear_min_level(id: String) -> int:
	return int(cfg("gear_level").get(str(int(Gear.def(id).get("lvl", 1))), 1))

static func bundles() -> Array:
	return data().get("bundles", [])

static func bundle_price(b: Dictionary) -> int:
	var sum := 0
	for id in b.items:
		sum += Profile.supply_price(str(id)) * int(b.items[id])
	return int(round(float(sum) * (1.0 - float(b.get("off", 0)) / 100.0)))


# ---------------------------------------------------------------- kit de reposición (contra la bancarrota)

## ¿Puede salir a jugar con lo que tiene? Munición para el arma principal (depósito o contenedores) o créditos para comprarla.
static func broke() -> bool:
	var e := cfg("emergency")
	if Profile.credits >= int(e.below_cr):
		return false
	var wid := str(Profile.equipped.get("primary", ""))
	if wid == "":
		wid = str(Profile.equipped.get("secondary", ""))
	if wid == "":
		return true
	for key in Profile.ammo:
		if Ammo.data().items.get(str(key), {}).get("weapons", []).has(wid) and int(Profile.ammo[key]) > 0:
			return false
	var MC = load("res://systems/inventory/mis_cargadores.gd")      # y las que están adentro de los cargadores
	if MC.todos(wid, ["vest", "belt", "bolsa", "pack", "caja", "alijo"]).any(func(l): return int(MC.en(l).n) > 0):
		return false
	for k in ["vest", "belt", "pack"]:
		for s in Profile.contents.get(k, []):
			if s is Dictionary and str(s.id).begins_with("ammo:") and Ammo.data().items.get(str(s.id).substr(5), {}).get("weapons", []).has(wid):
				return false
	return true

## Si está en bancarrota y pasó el tiempo de espera, le da el kit gratis. Devuelve el texto del aviso ("" si no hubo kit).
static func emergency_kit() -> String:
	var e := cfg("emergency")
	var now := int(Time.get_unix_time_from_system())
	if not broke() or now - Profile.kit_t < int(e.hours) * 3600:
		return ""
	var wid := str(Profile.equipped.get("primary", ""))
	if wid == "":
		wid = str(Profile.equipped.get("secondary", "m1911"))
	Profile.begin_batch()
	var it := Ammo.item(wid, "std")
	Profile.add_rounds(wid, "std", int(it.get("box", 30)) * int(e.ammo_boxes))
	Profile.supplies["bandage"] = int(Profile.supplies.get("bandage", 0)) + int(e.bandages)
	var MC = load("res://systems/inventory/mis_cargadores.gd")
	if MC.fisica(wid) and MC.todos(wid).size() < 3:              # balas sin dónde ponerlas no sirven
		MC.sumar(MC.CARG.id_de(wid, "std"), 0, 3 - MC.todos(wid).size())
	Profile.kit_t = now
	Profile.save()
	Profile.end_batch()
	Profile.changed.emit()
	return "KIT DE REPOSICIÓN: el cuartel te dio %d cajas de munición y %d vendas para volver a salir." % [int(e.ammo_boxes), int(e.bandages)]

# ---------------------------------------------------------------- tienda premium y campaña (preparado, sin cobro)


static func chapters() -> Array:
	return cfg("campaign").get("chapters", [])

