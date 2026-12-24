extends RefCounted
## Lo que deja una partida: experiencia, créditos, nivel, destreza (mueve a los rivales) y contratos del día. La base la anota
## Progression.record (congelada en la APK, modo «rapida»); acá se suman los puntos por jugar el objetivo y los contratos nuevos
## (ganar en un mapa, ganar en un modo, bajas a la cabeza). Sin class_name (paquete de código).

const VIEJOS := ["extract", "loot", "map"]         ## contratos de cuando se extraía botín: ya no se pueden cumplir

## Si los contratos guardados de hoy son de los viejos, se arman otra vez.
static func limpiar() -> void:
	for c in Profile.contracts.get("list", []) if Profile.contracts.get("list") is Array else []:
		if str(c.kind) in VIEJOS:
			Profile.contracts = {}
			return

## r = resultado de partida.gd. Le agrega niveles [..], premio_nivel y contratos [{text, cr, xp}] y deja r.xp y r.cr con el total cobrado.
static func cobrar(r: Dictionary) -> void:
	limpiar()
	var antes := Profile.credits
	Profile.begin_batch()
	var rep := Progression.record({"mode": "rapida", "result": "ganada" if r.gano else "perdida", "kills": int(r.bajas), "win": bool(r.gano), "map": str(r.mapa)})
	var con: Array = rep.contracts.duplicate()
	var xp_con := 0
	var cr_con := int(rep.contract_cr)
	for c in con:
		xp_con += int(c.xp)
	for c in Progression.contracts():
		if bool(c.done):
			continue
		var n := 0
		match str(c.kind):
			"mapa": n = 1 if r.gano and str(c.get("mapa", "")) == str(r.mapa) else 0
			"modo": n = 1 if r.gano and str(c.get("modo", "")) == str(r.modo) else 0
			"cabezas": n = int(r.get("cabezas", 0))
		if n <= 0:
			continue
		c.prog = mini(int(c.prog) + n, int(c.goal))
		if int(c.prog) >= int(c.goal):
			c.done = true
			Profile.credits += int(c.cr)
			xp_con += int(c.xp)
			cr_con += int(c.cr)
			con.append({"text": Progression.contract_text(c), "cr": int(c.cr), "xp": int(c.xp)})
	# la partida paga r.xp y r.cr; lo que ya anotó record() se descuenta para no pagar dos veces
	var ya_xp := int(rep.xp)
	for c in rep.contracts:
		ya_xp -= int(c.xp)
	var niv: Array = rep.levels.duplicate()
	var falta := maxi(int(r.xp) - ya_xp, 0)
	for c in con:
		if not c in rep.contracts:
			falta += int(c.xp)
	niv.append_array(Progression.add_xp(falta))
	Profile.credits += maxi(int(r.cr) - int(rep.cr_quick), 0)
	Profile.save()
	Profile.end_batch()
	Profile.changed.emit()
	var pn := 0
	for lv in niv:
		pn += Progression.level_reward(lv)
	r.merge({"xp": maxi(int(r.xp), ya_xp) + xp_con, "cr": Profile.credits - antes, "niveles": niv, "premio_nivel": pn, "contratos": con, "contratos_cr": cr_con}, true)
