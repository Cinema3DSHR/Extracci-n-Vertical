extends "res://systems/modes/reglas/regla.gd"
## JUEGO DE ARMAS: todos contra todos con la misma escalera de armas. Cada baja te da la siguiente; la última es el cuchillo y con ésa se gana. El que te baja con el
## cuchillo te hace bajar un escalón. Las armas son las de la escalera, no las tuyas: nadie entra con ventaja. Las balas especiales de tu bolsa no se usan acá.

const DOT := preload("res://systems/modes/dotacion.gd")
const PZ := preload("res://systems/actor/piezas.gd")
## De la que más perdona a la que menos: subfusiles, fusiles, escopeta, tirador, cerrojo, pistolas y cuchillo.
const ESCALERAS := {6: ["mp5_1", "ak47", "shotgun_2", "m4a1", "deagle", "knife"],
	10: ["mp5_1", "p90", "ak47", "m4a1", "shotgun_2", "scarh", "m4dmr", "sniper_1", "deagle", "knife"],
	15: ["mp5_1", "p90", "vector", "ak47", "m4a1", "g36c", "shotgun_2", "shotgun_3", "aug", "scarh", "m4dmr", "sniper_1", "deagle", "m1911", "knife"]}
var l: Array = []
var nivel := {}                          ## quién → escalón (0 = primera)
var bajo := 0

func preparar() -> void:
	l = ESCALERAS.get(int(m.cfg.get("meta", 10)), ESCALERAS[10])

func empezar() -> void:
	for id in l:                                               # que ninguna se cargue del disco en medio de un tiroteo
		if id != "knife":
			Firearm.create(id).free()

func de(b) -> String:
	return l[mini(int(nivel.get(b, 0)), l.size() - 1)]

func volvio(b) -> void:
	_dar(b)

func _dar(b) -> void:
	if b.a == null or not is_instance_valid(b.a):
		return
	var id := de(b)
	var a = b.a
	b.solo_filo = id == "knife" and b != m.yo
	a.filo = 2.4 if id == "knife" else 1.0                      # de una puñalada, aun con chaleco
	if b == m.yo:
		DOT.anotar(a)
		var marca: Dictionary = a.get_meta("rap", {})
		for k in marca.keys():
			if str(k).begins_with("ammo:"):
				marca.erase(k)
	b.arma = id if id != "knife" else b.arma
	b.piezas = {}
	b.bala = "std"
	var lugar := "secondary" if id != "knife" and str(Firearm.all_stats()[id].get("class", "")) == "pistol" else "primary"
	for k in a.weapons.keys():
		if id == "knife" or k != lugar or (a.weapons[k] as Firearm).id != id:
			(a.weapons[k] as Firearm).queue_free()
			a.weapons.erase(k)
			if a.current == k:
				a.current = "fists"
	if id == "knife":
		a.equip_now("knife")
		BackGear.update(a)
		return
	var w: Firearm = a.weapons.get(lugar)
	if w == null:
		w = a.give_weapon(lugar, id)
		m.juego.style_script.apply(w, m.juego.Opt.estilo == 1 or m.juego.style_always)
	w.reserves.clear()
	w.set_ammo("std")
	PZ.al_dia(w)
	w.mag = w.mag_cap()
	w.reserve = maxi(DOT.tope(id, "std") - w.mag, 0)
	w.reserves = {"std": w.reserve}
	a.equip_now(lugar)

func cayo(b, por, info: Dictionary) -> void:
	if por == null or por == b:
		return
	var filo := str(info.get("type", "")) == "knife"
	if filo and int(nivel.get(b, 0)) > 0:
		nivel[b] = int(nivel[b]) - 1
		bajo += 1
		if b == m.yo:
			m.juego.hud.toast("TE BAJARON UN ESCALÓN")
	if de(por) == "knife":
		if filo or por != m.yo:                                 # el cuchillo se gana con el cuchillo (los bots lejanos pelean con cuentas)
			m._final_solo(por)
		return
	nivel[por] = int(nivel.get(por, 0)) + 1
	por.puntos += 25
	if int(nivel[por]) == l.size() - 1:
		m.aviso.emit("%s LLEGÓ AL CUCHILLO" % ("VOS" if por == m.yo else por.nombre), m.COLOR[1] if por == m.yo else m.COLOR[2])
	if por.vivo:
		_dar.call_deferred(por)
	if por == m.yo and de(por) != "knife":
		m.juego.hud.toast(str(Firearm.all_stats()[de(por)].name))

func valor(b) -> int:
	return int(nivel.get(b, 0)) + 1

func frase() -> Array:
	var q := int(nivel.get(m.yo, 0))
	if q == l.size() - 1:
		return ["CUCHILLO: UNA BAJA MÁS Y GANÁS", Color(1.0, 0.8, 0.3)]
	var s: String = l[q + 1]
	return ["ARMA %d DE %d · SIGUE: %s" % [q + 1, l.size(), "CUCHILLO" if s == "knife" else str(Firearm.all_stats()[s].name).to_upper()], Color(0.86, 0.88, 0.9)]

func medir() -> Dictionary:
	return {"niveles": m.gente.map(func(b): return valor(b)), "bajados": bajo}
