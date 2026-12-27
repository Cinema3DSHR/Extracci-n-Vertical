extends RefCounted
## TU REFUGIO (dueño 27/12/2026): taller, enfermería y depósito. Cada uno sube tres niveles con plata y con lo que traés de MERIDIANO: por eso cada objeto sirve para algo.
## Qué cuesta y qué se lee: data/refugio.json. Los números de verdad, acá. Guardado en Profile.selected["refugio"] = {taller, enfermeria, deposito, dia}. Sin class_name.

const ARREGLO := [0.0, 0.20, 0.40, 0.60]            ## taller: descuento al reparar
const AL_VOLVER := 0.70                             ## taller III: hasta dónde vuelve gratis el casco y el chaleco
const CURA := [1.0, 0.90, 0.80, 0.70]               ## enfermería: cuánto tarda curarse
const DIARIO := [{}, {"bandage": 2, "torniquete": 1}, {"bandage": 2, "torniquete": 1, "medkit": 1, "analgesico": 1},
	{"bandage": 2, "torniquete": 1, "medkit": 1, "analgesico": 1, "surgical_kit": 1, "inj_life": 1}]
const LUGAR := [0, 20, 40, 80]                      ## depósito: casillas de más en el alijo (en total)
const VENDE := [1.0, 1.05, 1.10, 1.15]              ## depósito: a cuánto se vende lo valioso

static var _d := {}
static func datos() -> Array:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string("res://data/refugio.json"))
	return _d.cuartos
static func cuarto(id: String) -> Dictionary:
	return datos().filter(func(c): return c.id == id)[0]

static func _g() -> Dictionary:
	if not Profile.selected.get("refugio") is Dictionary:
		Profile.selected["refugio"] = {}
	return Profile.selected["refugio"]
static func nivel(id: String) -> int:
	return clampi(int((Profile.selected.get("refugio", {}) as Dictionary).get(id, 0)), 0, 3) if Profile.selected.get("refugio") is Dictionary else 0

## La mejora que sigue, o {} si ya está completo.
static func sigue(id: String) -> Dictionary:
	var n := nivel(id)
	return cuarto(id).niveles[n] if n < 3 else {}

## "" = se puede; si no, qué falta.
static func falta(id: String) -> String:
	var m := sigue(id)
	if m.is_empty():
		return "Completo"
	for i in m.pide:
		if Profile._stash_have(i) < int(m.pide[i]):
			return "Te faltan objetos"
	return "" if Profile.credits >= int(m.cr) else "Te falta plata"

static func mejorar(id: String) -> bool:
	if falta(id) != "":
		return false
	var m := sigue(id)
	Profile.begin_batch()
	for i in m.pide:
		Profile._stash_take(i, int(m.pide[i]))
	Profile.credits -= int(m.cr)
	var n := nivel(id) + 1
	_g()[id] = n
	if id == "deposito":
		Profile.stash_cap += LUGAR[n] - LUGAR[n - 1]
	Profile.save()
	Profile.end_batch()
	Profile.changed.emit()
	return true

# ---- enfermería: lo de cada día
static func hay_diario() -> bool:
	return nivel("enfermeria") > 0 and str(_g().get("dia", "")) != Time.get_date_string_from_system()
static func retirar() -> Dictionary:
	if not hay_diario():
		return {}
	var q: Dictionary = DIARIO[nivel("enfermeria")]
	for i in q:
		Profile._stash_add(i, int(q[i]))
	_g()["dia"] = Time.get_date_string_from_system()
	Profile.save()
	Profile.changed.emit()
	return q

## Taller III: al volver con vida, el casco y el chaleco suben solos.
static func arreglar_al_volver() -> void:
	if nivel("taller") < 3:
		return
	for k in ["helmet", "vest"]:
		var p = Profile.worn.get(k)
		if not p is Dictionary:
			continue
		var m := float(Gear.def(str(p.id)).get("dur", 0.0)) * AL_VOLVER
		for c in ["dur", "df", "dt"]:
			if p.has(c):
				p[c] = maxf(float(p[c]), m)

## Lo que todavía piden las mejoras que siguen (para no venderlo sin querer).
static func pide(id: String) -> int:
	var n := 0
	for c in datos():
		n += int(sigue(c.id).get("pide", {}).get(id, 0))
	return n
static func usos(id: String) -> Array:
	var o := []
	for c in datos():
		for j in range(nivel(c.id), 3):
			if c.niveles[j].pide.has(id):
				o.append("%s %s ×%d" % [c.n, ["I", "II", "III"][j], int(c.niveles[j].pide[id])])
	return o
