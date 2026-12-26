extends Node
## ¿Se queda clavado contra un canto? El operador camina derecho contra la punta de la pared de un contenedor (10 cm de espesor), corrido de a 4 cm:
## a los 3 s tiene que haber pasado de largo por un lado o por el otro.   godot --headless --path . --fixed-fps 60 tests/cantos.tscn [-- 15]
const GameS := preload("res://systems/core/c90_game.gd")
const MapaS := preload("res://systems/map/mapa_horneado.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")

func _ready() -> void:
	var g = GameS.new()
	g.map_script = MapaS
	g.map_id = "barco"
	g.map_estilo = "mapa"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	var p = ActorS.new()
	p.character_id = "oliver"
	p.team = 5
	g.add_child(p)
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		p.wall_min_slide_angle = deg_to_rad(float(a[0]))          # para comparar con el valor de fábrica
	var mal := 0
	for k in range(-4, 5):
		p.global_position = Vector3(-21.6, 0.0, 5.55 + k * 0.04)
		p.velocity = Vector3.ZERO
		for f in 180:
			p.aim_dir = Vector2(1, 0)
			p.inp.aim = Vector2.ZERO
			p.inp.move = Vector2(1, 0)
			await get_tree().physics_frame
			if p.global_position.x > -20.0:
				break
		var ok: bool = p.global_position.x > -20.1
		mal += 0 if ok else 1
		print("corrido %+.2f m → x %.2f z %.2f %s" % [k * 0.04, p.global_position.x, p.global_position.z, "pasa" if ok else "CLAVADO"])
	print("CANTOS clavados %d de 9 · %s" % [mal, "OK" if mal == 0 else "FALLA"])
	get_tree().quit(0 if mal == 0 else 1)
