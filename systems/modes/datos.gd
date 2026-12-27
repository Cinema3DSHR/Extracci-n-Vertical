extends RefCounted
## TUS DATOS (dueño 27/12/2026: «mi promedio de kill, el de extracción y el de partidas rápidas, en mis estadísticas»). Bajas, muertes, tiros a la cabeza, partidas y
## ganadas de cada modo, por separado, y el PROMEDIO (bajas por cada muerte: KDR). De las últimas doce partidas sale además qué tan buenos son los rivales de ese
## modo: si venís bien, traen más; si venís mal, menos. Y nunca son todos iguales (`reparte`).
##   Profile.selected["datos"] = {"ext": {p, b, m, c, g, ult: [[bajas, muertes], …]}, "rap": {…}}. Sin class_name (paquete de código).

const RIV := preload("res://systems/ai/rivales.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const ULTIMAS := 12
const NOMBRE := {"ext": "EXTRACCIÓN", "rap": "PARTIDAS RÁPIDAS"}
const CURVA := [[0.0, 1.0], [0.5, 2.6], [1.0, 4.5], [2.0, 7.0], [3.0, 8.5], [4.5, 10.0]]      ## promedio reciente → nivel de los rivales

static func de(q: String) -> Dictionary:
	var d = Profile.selected.get("datos")
	var r = d.get(q) if d is Dictionary else null
	return r if r is Dictionary else {"p": 0, "b": 0, "m": 0, "c": 0, "g": 0, "ult": []}

static func cual(modo: String) -> String:
	return "ext" if modo == "incursion" else "rap"

static func sumar(modo: String, bajas: int, muertes: int, cabezas: int, gano: bool) -> void:
	var q := cual(modo)
	var r := de(q).duplicate(true)
	r.p = int(r.p) + 1
	r.b = int(r.b) + bajas
	r.m = int(r.m) + muertes
	r.c = int(r.c) + cabezas
	r.g = int(r.g) + (1 if gano else 0)
	r.ult.append([bajas, muertes])
	while r.ult.size() > ULTIMAS:
		r.ult.pop_front()
	var d: Dictionary = Profile.selected.get("datos") if Profile.selected.get("datos") is Dictionary else {}
	d[q] = r
	Profile.selected["datos"] = d

## Bajas por cada muerte (sin muertes, las bajas).
static func kdr(q: String) -> float:
	var r := de(q)
	return float(r.b) / maxf(float(r.m), 1.0)
static func kdr_texto(q: String) -> String:
	return ("%.2f" % kdr(q)).replace(".", ",") if int(de(q).p) > 0 else "—"

## El de las últimas partidas, arrancando de abajo: el que recién empieza se cruza con gente fácil.
static func reciente(q: String) -> float:
	var b := 1.2
	var m := 2.0
	for u in de(q).ult:
		b += float(u[0])
		m += float(u[1])
	return b / m

static func nivel(q: String) -> int:
	var k := reciente(q)
	for i in CURVA.size() - 1:
		if k <= float(CURVA[i + 1][0]):
			return clampi(roundi(remap(k, CURVA[i][0], CURVA[i + 1][0], CURVA[i][1], CURVA[i + 1][1])), 1, 10)
	return 10

## El nivel de UNO de ellos: alrededor del que te toca, con gente bastante peor y bastante mejor.
static func reparte(n: int, rng: RandomNumberGenerator) -> int:
	return clampi(roundi(n * rng.randf_range(0.5, 1.4) + rng.randf_range(-0.6, 0.6)), 1, 10)

## Sus habilidades y su especialidad, según ese nivel y lo que esa especialidad viene aprendiendo contra vos.
static func formar(b, n: int, rng: RandomNumberGenerator) -> void:
	var e = ESP.de_bot(n, str(b.get("perso") if "perso" in b else ""), rng)
	var ap: float = RIV.aprendio(e.esp)
	b.mejora = ESP.efecto(e.hab, e.esp, clampi(e.n + roundi(ap), 1, ESP.TOPE))
	if b.a != null and is_instance_valid(b.a):
		b.a.mej = b.mejora

## Cayó uno: experiencia de tu especialidad si fuiste vos, y ellos aprenden de lo que les sale y de lo que no.
static func cayo(yo, b, por, info: Dictionary) -> void:
	if yo == null or por == null or por == b or not is_instance_valid(por.a) or not is_instance_valid(b.a):
		return
	if por == yo:
		ESP.bajo(yo.a, info, b.a, not b.ve or b.blanco != yo)
		RIV.aprende(b.a.mej.esp, -0.15)
	elif b == yo:
		RIV.aprende(por.a.mej.esp, 0.35)

## Para la pantalla del final: qué ganó tu especialidad.
static func cierre(a) -> Dictionary:
	if a == null or not is_instance_valid(a) or a.mej.esp == "":
		return {}
	ESP.guardar()
	return {"id": a.mej.esp, "n": str(ESP.DEFS[a.mej.esp].n), "gano": a.mej.gano, "nivel": ESP.nivel(a.mej.esp), "antes": ESP.nivel_de(ESP.xp(a.mej.esp) - a.mej.gano)}
