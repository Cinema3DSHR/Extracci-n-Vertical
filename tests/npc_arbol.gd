extends Node
const GameS := preload("res://systems/core/c90_game.gd")
const HMap := preload("res://systems/map/hacienda_map.gd")
func _ready() -> void:
	var g = GameS.new()
	g.map_script = HMap
	g.map_estilo = "nocturno"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	var e = get_tree().get_nodes_in_group("enemies")[0]
	var cnt := {}
	var stack := [e]
	var total := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		total += 1
		var k := n.get_class() + (":" + str(n.get_script().resource_path.get_file()) if n.get_script() != null else "")
		cnt[k] = int(cnt.get(k, 0)) + 1
		for c in n.get_children():
			stack.append(c)
	print("NPCARBOL total=", total, " ", cnt)
	get_tree().quit()
