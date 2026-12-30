extends Node
## La música entra en el menú, sube, y se calla del todo al empezar la partida.
func _ready() -> void:
	var m = load("res://systems/ui/musica.gd").new()
	add_child(m)
	m.suena()
	await get_tree().create_timer(3.0).timeout
	var a: bool = m.playing and m.volume_db > -10.0 and m.stream.loop
	m.calla()
	await get_tree().create_timer(1.3).timeout
	var b: bool = not m.playing
	m.suena()
	await get_tree().create_timer(0.3).timeout
	m.calla()
	m.suena()                                              # volver enseguida no la deja muda
	await get_tree().create_timer(3.0).timeout
	var c: bool = m.playing and m.volume_db > -10.0
	print("MUSICA entra=%s calla=%s vuelve=%s" % [a, b, c])
	get_tree().quit(0 if a and b and c else 1)
