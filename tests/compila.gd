extends Node
## Compila los scripts que se le pasan y dice cuáles fallan (con los autoload cargados). Tarda segundos.
##   godot --headless --path . tests/compila.tscn -- systems/map/mapa_horneado.gd …
func _ready() -> void:
	var l: PackedStringArray = OS.get_cmdline_user_args()
	var mal := 0
	for f in l:
		var s = load("res://" + f)
		if s == null or not (s as GDScript).can_instantiate():
			mal += 1
			print("NO COMPILA ", f)
	print("compila: ", l.size(), " scripts, ", mal, " fallas")
	get_tree().quit(1 if mal else 0)
