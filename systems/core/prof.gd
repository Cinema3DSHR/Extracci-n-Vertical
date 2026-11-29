class_name Prof
extends RefCounted
## Medidor de tiempos por llamado (microsegundos), casi gratis: acumula total, cantidad y máximo por nombre. Lo usa el
## analizador de rendimiento de la anatomía (AnatomyPerf) para decir QUÉ llamado traba un disparo. Los tiempos se incluyen
## unos dentro de otros (show_xray incluye crear mallas y materiales, etc.).

static var data := {}

static func t() -> int:
	return Time.get_ticks_usec()

static func add(name_: String, t0: int) -> void:
	var d := Time.get_ticks_usec() - t0
	var e: Array = data.get(name_, [0, 0, 0])
	e[0] = int(e[0]) + d
	e[1] = int(e[1]) + 1
	e[2] = maxi(int(e[2]), d)
	data[name_] = e

static func reset() -> void:
	data.clear()

static func snapshot() -> Dictionary:
	return data.duplicate(true)
