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

## Destreza 0–1 con las últimas partidas (0,5 si todavía no hay datos suficientes).
static func skill() -> float:
	var s := cfg("skill")
	var h: Array = Profile.history
	if h.size() < 3:
		return 0.5
	var ext := 0.0
	var kills := 0.0
	var alive := 0.0
	for e in h:
		ext += 1.0 if bool(e.get("ok", false)) else 0.0
		kills += float(e.get("k", 0))
		alive += 0.0 if str(e.get("r", "")) in ["muerto", "abandono"] else 1.0
	var n := float(h.size())
	var v := float(s.w_extract) * ext / n + float(s.w_kills) * minf(kills / n / float(s.kills_ref), 1.0) + float(s.w_alive) * alive / n
	return clampf(v, 0.0, 1.0)

## Nivel de los rivales (1–10): base por el nivel del jugador y ± por la destreza.
static func bot_level() -> int:
	var s := cfg("skill")
	var base := 1 + (level() - 1) / int(s.levels_per_bot)
	var off := 0
	if Profile.history.size() >= 3:
		off = roundi((skill() - 0.5) * 2.0 * float(s.spread))
	return clampi(base + off, 1, BotLevel.MAX)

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

## Precio de un consumible hoy (con la oferta del día si la tiene).
static func supply_price(id: String) -> int:
	var base := Profile.supply_price(id)
	return int(round(float(base) * (1.0 - float(deal_off(id)) / 100.0)))

static func gear_price(id: String) -> int:
	var base := int(Gear.def(id).price)
	return int(round(float(base) * (1.0 - float(deal_off(id)) / 100.0)))

static func gear_min_level(id: String) -> int:
	return int(cfg("gear_level").get(str(int(Gear.def(id).get("lvl", 1))), 1))

static func bundles() -> Array:
	return data().get("bundles", [])

static func bundle_price(b: Dictionary) -> int:
	var sum := 0
	for id in b.items:
		sum += Profile.supply_price(str(id)) * int(b.items[id])
	return int(round(float(sum) * (1.0 - float(b.get("off", 0)) / 100.0)))

## Celdas del depósito que agrega el paquete.
static func bundle_cells(b: Dictionary) -> int:
	var n := 0
	for id in b.items:
		var cur := int(Profile.supplies.get(str(id), 0))
		var st := maxi(Carry.stack_of(str(id)), 1)
		n += ceili(float(cur + int(b.items[id])) / st) - ceili(float(cur) / st)
	return n

static func can_buy_bundle(b: Dictionary) -> bool:
	return Profile.credits >= bundle_price(b) and bundle_cells(b) <= Profile.stash_free()

static func buy_bundle(b: Dictionary) -> bool:
	if not can_buy_bundle(b):
		return false
	Profile.credits -= bundle_price(b)
	for id in b.items:
		Profile.supplies[str(id)] = int(Profile.supplies.get(str(id), 0)) + int(b.items[id])
	Profile.save()
	Profile.changed.emit()
	return true

# ---------------------------------------------------------------- reparación

## Costo de dejar como nueva la pieza vestida de ese tipo (0 si no hay nada que reparar).
static func repair_cost(kind: String) -> int:
	var p = Profile.worn.get(kind)
	if not (p is Dictionary):
		return 0
	var d := Gear.def(str(p.id))
	var mx := float(d.get("dur", 0))
	if mx <= 0.0:
		return 0
	var miss := clampf(1.0 - float(p.get("dur", mx)) / mx, 0.0, 1.0)
	if miss <= 0.001:
		return 0
	return maxi(ceili(float(d.price) * float(cfg("repair").rate) * miss), 1)

static func repair(kind: String) -> bool:
	var c := repair_cost(kind)
	if c <= 0 or Profile.credits < c:
		return false
	Profile.credits -= c
	Profile.worn[kind].dur = float(Gear.def(str(Profile.worn[kind].id)).dur)
	Profile.save()
	Profile.changed.emit()
	return true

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
	Profile.kit_t = now
	Profile.save()
	Profile.end_batch()
	Profile.changed.emit()
	return "KIT DE REPOSICIÓN: el cuartel te dio %d cajas de munición y %d vendas para volver a salir." % [int(e.ammo_boxes), int(e.bandages)]

# ---------------------------------------------------------------- tienda premium y campaña (preparado, sin cobro)

static func premium_items() -> Array:
	return cfg("premium").get("items", [])

static func owns_premium(id: String) -> bool:
	return Profile.premium.has(id)

static func chapters() -> Array:
	return cfg("campaign").get("chapters", [])

static func chapter_open(c: Dictionary) -> bool:
	return bool(c.get("free", false)) or owns_premium("campana_completa")
