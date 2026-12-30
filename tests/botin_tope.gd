extends Node
## CUÁNTO VALE LO QUE HAY EN MERIDIANO, contado como lo cuenta el servidor: para poner `botin_base` en supabase/limites.json sin rechazarle nada a quien jugó limpio.
## Abre todos los muebles y arma la mejor carga posible (mochila más grande, chaleco, cinturón y caja) con TODO el edificio, con la cuarta parte y con lo de un paseo de 40 muebles.
##   godot --headless --path . tests/botin_tope.tscn -- [contrato 0-5] [semillas]
const GameS := preload("res://systems/core/c90_game.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const BOT := preload("res://systems/torre/botin.gd")
var val := {}
var raro := {}

func _vale(it: Array) -> float:                    # valor por unidad según el catálogo del servidor
	var id := str(it[0]).get_slice("@", 0)
	if id.begins_with("w_"):
		id = id.get_slice("+", 0)
	return float(val.get(id, BOT.valor_de(id)))

func _mejor(cajas: Array, casillas: int) -> Array:
	var l := []
	var raros := 0
	for c in cajas:
		for it in c:
			var t: Vector2i = REJ.tam(str(it[0]))
			var ap := maxi(REJ.apila(str(it[0])), 1)
			var n := int(it[1])
			while n > 0:
				var k := mini(n, ap)
				l.append([_vale(it) * k, t.x * t.y, k * int(raro.get(str(it[0]), 0))])
				n -= k
	l.sort_custom(func(a, b): return a[0] / a[1] > b[0] / b[1])
	var v := 0.0
	var lugar := casillas
	for q in l:
		if q[1] <= lugar:
			lugar -= q[1]
			v += q[0]
			raros += q[2]
	return [v, raros]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var con := int(a[0]) if a.size() > 0 else 0
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://supabase/catalogo.json"))
	for q in j.catalogo:
		val[q.id] = maxf(float(q.rinde_inc), float(q.cuesta if q.cuesta != null else 0.0) * 0.25)
		raro[q.id] = int(int(q.rareza) >= 5 and q.cae)
	Profile.selected["caja"] = 2
	Profile.xp = 9000000
	var pk := ""
	for i in Gear.data():
		if not str(i).begins_with("_") and str(Gear.def(i).get("kind", "")) == "pack" and (pk == "" or Gear.slots_of(Gear.piece(i)) > Gear.slots_of(Gear.piece(pk))):
			pk = i
	Profile.worn["pack"] = Gear.piece(pk)
	Profile.worn["vest"] = Gear.piece("vest_4")
	Profile.worn["belt"] = Gear.piece("belt_2")
	var cas := 0
	for k in ["pack", "vest", "belt", "caja", "bolsa"]:
		cas += REJ.casillas(k)
	for s in int(a[1]) if a.size() > 1 else 2:
		var g = GameS.new()
		g.map_script = load("res://systems/torre/mundo_map.gd")
		g.map_estilo = "mapa"
		g.map_id = "nightfall"
		g.map_variante = "29:%d" % (s * 7 + 3)
		g.modo = "incursion"
		g.modo_n = con
		add_child(g)
		var b = g.partida.botin
		b.lista = []
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var todo := []
		var tot := 0.0
		for i in g.partida.torre.insts:
			for c in i.botines:
				var it: Array = b.llenar(c)
				todo.append(it)
				for q in it: tot += _vale(q) * int(q[1])
		for i in range(todo.size() - 1, 0, -1):
			var r := rng.randi_range(0, i)
			var t = todo[i]
			todo[i] = todo[r]
			todo[r] = t
		var m := _mejor(todo, cas)
		var cu := _mejor(todo.slice(0, todo.size() / 4), cas)
		var pa := _mejor(todo.slice(0, 40), cas)
		print("contrato %d · %s · %d casillas · %d muebles valen %.0f · mejor carga: todo %.0f (%d raros), un cuarto %.0f (%d), 40 muebles %.0f (%d)" % [con, pk, cas, todo.size(), tot, m[0], m[1], cu[0], cu[1], pa[0], pa[1]])
		g.free()
	Profile.reset()
	get_tree().quit()
