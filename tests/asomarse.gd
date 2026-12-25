extends Node
## ASOMARSE SOLO: con una esquina al lado alcanza un paso lento de costado; al descubierto, tres; caminando de frente o corriendo, nunca.
const GameS := preload("res://systems/core/c90_game.gd")
var mal := 0
var g
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1
## Va de costado `m` metros a `vel` y devuelve en qué metro se inclinó (−1 = no se inclinó).
func anda(p: Vector3, fw: Vector3, lado: float, m: float, vel := 1.3, de_frente := false) -> float:
	var a = g.player
	g._asoma_d = 0.0
	g._asoma_s = 0.0
	a.aim_dir = Vector2(fw.x, -fw.z)
	var d := (fw if de_frente else fw.cross(Vector3.UP) * lado)
	var r := 0.0
	while r < m:
		a.global_position = p + d * r
		a.velocity = d * vel
		if g._asomarse_solo(1.0 / 60.0) == lado and not de_frente or g._asoma_s != 0.0:
			return r
		r += vel / 60.0
	return -1.0
func _ready() -> void:
	preload("res://tests/alijo.gd").perfil()
	g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "8:4"
	g.modo = "incursion"
	g.modo_n = 1
	add_child(g)
	for i in 120: await get_tree().physics_frame       # que termine de sacar el arma
	for b in g.partida.gente:
		b.a.process_mode = Node.PROCESS_MODE_DISABLED
	g.partida.set_process(false)
	g.partida.set_physics_process(false)
	g.set_process(false)
	g.set_physics_process(false)
	var t = g.torre
	t.set_focus(Vector3(0, 3 * t.ALTO, 0))
	t.enfocar(3, true)
	for i in 5: await get_tree().physics_frame
	var esq := []
	for p in t.doors:                                      # el marco de cada puerta es una esquina: parado frente a la pared, yendo hacia el vano
		var r: Dictionary = p.reg if "reg" in p else {}
		var c: Vector3 = p.global_position
		if t.piso_de(c.y) != 3 or not p.is_open():
			continue
		esq.append(c)
	print("  %d puertas abiertas en el piso" % esq.size())
	print("  estado: gait %s postura %s ocupado %s" % [g.player.gait, g.player.posture, g.player.busy()])
	var hechas := 0
	var bien := 0
	for s in t.planta(3):
		for v in s.vivas:
			var n := Vector3.BACK if str(v.ori) == "h" else Vector3.RIGHT
			var e := n.cross(Vector3.UP)
			for l in [1.0, -1.0]:
				var nn: Vector3 = n * l
				var nodo = t.nodo_puerta(v)
				if nodo == null:
					continue
				nodo.process_mode = Node.PROCESS_MODE_DISABLED
				for b in nodo.find_children("*", "StaticBody3D", true, false) + nodo.find_children("*", "AnimatableBody3D", true, false):
					b.collision_layer = 0
				if nodo is CollisionObject3D:
					nodo.collision_layer = 0
				var p0: Vector3 = v.p - nn * 0.9 - (nn.cross(Vector3.UP)) * 1.35      # yendo a la derecha, llega al vano
				if not t.nav.pisable(p0) or not t.linea(p0 + Vector3.UP * 1.3, p0 + nn.cross(Vector3.UP) * 1.2 + Vector3.UP * 1.3):
					continue
				await get_tree().physics_frame
				hechas += 1
				var r := anda(p0, nn, 1.0, 1.5)
				bien += int(r >= 0.0 and r < 1.4)
	ok(hechas >= 4 and bien >= hechas * 0.7, "frente al marco de una puerta se asoma antes de llegar: %d de %d" % [bien, hechas])
	# al descubierto
	var ab := []
	for i in 400:
		var p: Vector3 = t.nav.azar_cerca(Vector3(randf_range(-26, 26), 3 * t.ALTO, randf_range(-11, 11)), 1.0)
		var o := p + Vector3.UP * 1.3
		if t.linea(o, o + Vector3(4, 0, 0)) and t.linea(o, o + Vector3(0, 0, 4)) and t.linea(o + Vector3(0, 0, 0), o + Vector3(4, 0, 4)) and t.linea(o, o + Vector3(-1, 0, 4)):
			ab.append(p)
	ok(not ab.is_empty(), "%d lugares abiertos" % ab.size())
	var peor := 9.0
	var va := 0
	for p in ab.slice(0, 20):
		var r := anda(p, Vector3.BACK, -1.0, 2.6)
		if r >= 0.0:
			va += 1
			peor = minf(peor, r)
	ok(va >= ab.slice(0, 20).size() * 0.9 and peor > 0.55, "al descubierto se inclina recién a los %.1f m (%d de %d)" % [peor, va, ab.slice(0, 20).size()])
	ok(anda(ab[0], Vector3.BACK, 1.0, 2.6, 1.6, true) < 0.0, "caminando de frente no se inclina")
	ok(anda(ab[0], Vector3.BACK, -1.0, 2.6, 3.4) < 0.0, "corriendo de costado no se inclina")
	print("ASOMARSE %d fallas" % mal)
	get_tree().quit()
