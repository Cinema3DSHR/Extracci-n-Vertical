extends "res://systems/net/en_linea.gd"
## Para tests/entrada_shots.gd: una tabla de mentira, sin servidor.
func ranking(_n := 50) -> Dictionary:
	player_name = "Ñandú 7"
	var l := []
	for i in 50:
		var yo := i == 4
		l.append({"puesto": i + 1, "nombre": "Ñandú 7" if yo else ["LMDT·Bigote'e Mate", "elRatasal28", "Hueso ciego", "BOP·Oleg Correa", "xPlomox"][i % 5], "puntos": 2400 - i * 37, "extracciones": 20 - i / 4, "bajas": 64 - i, "muertes": 9 + i / 3, "persona": yo or i == 11, "yo": yo})
	return {"total": 214, "arriba": l, "cerca": [], "yo": l[4]}
