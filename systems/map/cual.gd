extends RefCounted
## Con qué guion se arma cada mapa de partida rápida: el laboratorio, los horneados y las arenas de MERIDIANO (mer_…). Sin class_name (paquete de código).

static func de(id: String) -> Script:
	if id in ["", "lab", "laboratorio"]:
		return load("res://systems/map/laboratorio_map.gd")
	return load("res://systems/torre/arena_map.gd" if id.begins_with("mer_") else "res://systems/map/mapa_horneado.gd")
