extends RefCounted
## ENTRAR CON EQUIPO PRESTADO (dueño 27/12/2026: «ganás menos, pero no tenés nada que perder»). El ARMERO te da un equipo cerrado; lo tuyo queda guardado tal cual está. Si salís,
## se queda con la mitad de lo que valga lo que traigas y te paga el resto en plata; si te bajan, no perdiste nada. Sólo para el contrato de RECONOCIMIENTO: arriesgar lo propio paga más.
## Lo tuyo se guarda en Profile.selected["prestado"] y vuelve al terminar, al salir o, si el juego se cerró en el medio, al abrirlo. Sin class_name (paquete de código).

const REJ := preload("res://systems/inventory/rejilla.gd")
const REFUGIO := preload("res://systems/modes/refugio.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const PARTE := 0.5                         ## lo que te queda
## Cada día presta uno distinto; con el taller, los buenos.
const EQUIPOS := [
	{"n": "PASILLERO", "t": "Para pelear cerca y salir corriendo.", "arma": "mp5_1", "pistola": "m1911", "puesto": ["helmet_1", "vest_1", "pack_1"]},
	{"n": "PORTERO", "t": "Una escopeta: de cerca no hace falta apuntar mucho.", "arma": "shotgun_1", "pistola": "pistol_1", "puesto": ["helmet_1", "vest_1", "pack_5"]},
	{"n": "RECLUTA", "t": "Un fusil honesto, para aprender el edificio.", "arma": "m4a1", "pistola": "m1911", "puesto": ["gorro_1", "vest_1", "pack_1"]}]
const BUENOS := [
	{"n": "VETERANO", "t": "El armero te tiene confianza: placas y fusil.", "arma": "ar_1", "pistola": "pistol_1", "puesto": ["helmet_5", "vest_2", "pack_5"]},
	{"n": "NOCTURNO", "t": "Subfusil rápido y chaleco de placas.", "arma": "mp7", "pistola": "pistol_3", "puesto": ["helmet_5", "vest_2", "pack_2"]}]
const TRAE := {"bandage": 3, "torniquete": 1, "inj_life": 1, "g_frag": 1}

static func parte() -> float:
	return PARTE + (0.10 if REFUGIO.nivel("deposito") >= 3 else 0.0)
static var fijo := {}                      ## (pruebas) este equipo, sea el día que sea
static func equipo() -> Dictionary:
	if not fijo.is_empty():
		return fijo
	var l: Array = BUENOS if REFUGIO.nivel("taller") >= 2 else EQUIPOS
	return l[absi(hash("presta " + Time.get_date_string_from_system())) % l.size()]

static func activo() -> bool:
	return Profile.selected.get("prestado") is Dictionary

static func poner() -> void:
	sacar()
	REJ.al_dia()                                 # lo tuyo, al día antes de guardarlo
	var q := equipo()
	Profile.begin_batch()
	Profile.selected["prestado"] = {"equipped": Profile.equipped.duplicate(true), "worn": Profile.worn.duplicate(true), "contents": Profile.contents.duplicate(true),
		"tipos": [Profile.selected.get(q.arma, null), Profile.selected.get(q.pistola, null)],
		"cargs": MC.lista().duplicate(true), "puestos": [Profile.selected.get("carg:" + q.arma, null), Profile.selected.get("carg:" + q.pistola, null)]}
	var ammo: Dictionary = Profile.ammo.duplicate(true)
	var sup: Dictionary = Profile.supplies.duplicate(true)
	Profile.selected.erase(q.arma)
	Profile.selected.erase(q.pistola)
	Profile.equipped = {"primary": q.arma, "secondary": q.pistola}
	Profile.worn = {"belt": Gear.piece("belt_1"), "bolsa": Gear.piece("bolsa_1")}
	for p in q.puesto:
		Profile.worn[str(Gear.def(p).kind)] = Gear.piece(p)
	Profile.contents = {}
	Profile.selected["cargs"] = []
	for w in [q.arma, q.pistola]:                # con los cargadores que hacen falta, de los comunes
		MC.estrenar(w)
		if MC.fisica(w):
			MC.sumar(MC.CARG.id_de(w, "std"), 0, 5)
	REJ.al_dia()
	Profile.supplies = TRAE.duplicate()
	Profile.ammo = {}
	for w in [q.arma, q.pistola]:
		Profile.add_rounds(w, "std", 400)
	REJ.llenar()
	Profile.selected["cargs"] = Profile.selected["prestado"].cargs.duplicate(true)      # el alijo es el tuyo: lo que traigas se suma ahí
	Profile.ammo = ammo                          # el alijo, como estaba
	Profile.supplies = sup
	Profile.save()
	Profile.end_batch()

## Devuelve lo prestado y te da lo tuyo. Se puede llamar siempre.
static func sacar() -> void:
	if not activo():
		return
	var g: Dictionary = Profile.selected["prestado"]
	var q := [str(Profile.equipped.get("primary", "")), str(Profile.equipped.get("secondary", ""))]
	Profile.begin_batch()
	Profile.equipped = g.equipped
	Profile.worn = g.worn
	Profile.contents = g.contents
	for i in 2:
		if g.get("tipos", [null, null])[i] != null and q[i] != "":
			Profile.selected[q[i]] = g.tipos[i]
		elif q[i] != "":
			Profile.selected.erase(q[i])
		if q[i] != "":
			var pu = g.get("puestos", [null, null])[i]
			if pu != null:
				Profile.selected["carg:" + q[i]] = pu
			else:
				MC.olvidar(q[i])
	Profile.selected.erase("prestado")
	Profile.raid = {}
	REJ.al_dia()
	Profile.save()
	Profile.end_batch()
	Profile.changed.emit()
