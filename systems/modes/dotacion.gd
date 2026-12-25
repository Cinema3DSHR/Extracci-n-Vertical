extends RefCounted
## CON QUÉ SE ENTRA A LAS PARTIDAS QUE NO SON INCURSIÓN (dueño 25/12/2026: «no se paga munición por ingresar, hay un tope… si morís se reinicia ese contador»):
##   * tus armas con sus piezas y tu protección puesta, sin riesgo: nada se gasta, se rompe ni se pierde del alijo;
##   * la bala que elegiste en el banco, GRATIS, con un tope por vida. Cuanto mejor la bala, menos entran: perforar o explotar no reemplaza a la común;
##   * al morir (o en cada ronda) se vuelve a empezar con el tope entero; pasando por encima de un caído se recuperan algunas.
## En INCURSIÓN es al revés: se llevan las balas del alijo, se gastan y se pierden (systems/torre/llevar.gd). Sin class_name (paquete de código).
const PZ := preload("res://systems/actor/piezas.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
## Balas por vida, contando las del cargador.
const TOPE := {"rifle": 120, "smg": 120, "dmr": 60, "sniper": 30, "shotgun": 40, "pistol": 48}
const PARTE := {"std": 1.0, "hp": 1.0, "tr": 1.0, "fl": 0.75, "in": 0.75, "ap": 0.5}
const PARTE_12 := {"std": 1.0, "hp": 0.6, "tr": 0.6, "in": 0.5, "ap": 0.4, "fl": 0.2}

static func tope(arma: String, tipo: String) -> int:
	var b := float(TOPE.get(str(Firearm.all_stats()[arma].get("class", "rifle")), 120))
	return roundi(b * float((PARTE_12 if Ammo.is_shotgun(arma) else PARTE).get(tipo, 1.0)))

## La bala elegida en el banco, si ya se te vende o tenés de esas; si no, la común.
static func bala(arma: String) -> String:
	var t := Profile.ammo_type(arma)
	return t if disponible(arma, t) else "std"
static func disponible(arma: String, t: String) -> bool:
	return Progression.level() >= TIENDA.nivel_pide("ammo:" + Ammo.item_id(arma, t)) or Profile.rounds(arma, t) > 0

static func cargar(a) -> void:
	for l in a.weapons:
		var w: Firearm = a.weapons[l]
		if w == null:
			continue
		var t := bala(w.id)
		w.cancel_reload()
		w.mag = 0
		w.reserve = 0
		w.reserves.clear()
		PZ.bala(w, t)
		var hay := maxi(tope(w.id, t), w.mag_cap())
		w.mag = w.mag_cap()
		w.reserve = hay - w.mag
		w.reserves = {t: w.reserve}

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

## Casco y chaleco de base, o lo que llevás puesto si es mejor. Siempre entero: acá no se gasta.
static func proteger(a) -> void:
	for k in PROTE.KINDS:
		var q = Profile.worn.get(k)
		if q is Dictionary and (not a.armor.has(k) or float(PROTE.CLASE.get(str(q.id), 0.0)) > float(PROTE.CLASE.get(str(a.armor[k].id), 0.0))):
			a.armor[k] = Gear.piece(str(q.id))
