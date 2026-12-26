extends Node
## Dos operadores enemigos en el mismo punto exacto: ¿se separan sin salir disparados?   godot --headless --path . --fixed-fps 60 tests/encimados.tscn
const GameS := preload("res://systems/core/c90_game.gd")
const MapaS := preload("res://systems/map/mapa_horneado.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")

func _ready() -> void:
	var g = GameS.new()
	g.map_script = MapaS
	g.map_id = "contenedores"
	g.map_estilo = "mapa"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	var p: Vector3 = g.player.global_position + Vector3(0, 0, 3)
	var l := []
	for k in 2:
		var a = ActorS.new()
		a.character_id = "oliver"
		a.team = 5 + k
		g.add_child(a)
		a.global_position = p
		l.append(a)
	var peor := 0.0
	for k in 120:
		await get_tree().physics_frame
		for a in l:
			peor = maxf(peor, a.global_position.distance_to(p))
		if k < 8 or k % 30 == 0:
			print(k, " ", l[0].global_position - p, " ", l[1].global_position - p, " vel ", l[0].velocity)
	print("ENCIMADOS peor distancia %.2f m · separados %.2f m · %s" % [peor, l[0].global_position.distance_to(l[1].global_position), "OK" if peor < 3.0 else "FALLA"])
	get_tree().quit(0 if peor < 3.0 else 1)
