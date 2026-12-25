extends Node
## VIDRIOS de Nightfall: rajar, romper, saltar una mampara rota, crujido (números) y, con carpeta, fotos.
const GameS := preload("res://systems/core/c90_game.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
var mal := 0
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1
func _ready() -> void:
	seed(3)
	var ar := OS.get_cmdline_user_args()
	preload("res://tests/alijo.gd").perfil()
	var g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "12:5"
	g.modo = "incursion"
	g.modo_n = 2
	add_child(g)
	for b in g.partida.gente:
		b.a.process_mode = Node.PROCESS_MODE_DISABLED
	g.partida.set_physics_process(false)
	var a = g.player
	a.process_mode = Node.PROCESS_MODE_INHERIT
	a.max_health = 1e5
	a.health = 1e5
	g.controller.set_physics_process(false)
	var t = g.torre
	var tot := 0
	for s in t.insts:
		tot += t.vidrios._de(s).v.size()
	print("  %d vidrios en %d módulos" % [tot, t.insts.size()])
	# una mampara de adentro sana, con antepecho bajo, en una planta alta
	var s0 = null
	var i0 := -1
	for s in t.insts:
		for i in t.vidrios._de(s).v.size():
			var v = t.vidrios._de(s).v[i]
			if s0 == null and not v.ext and v.st == 0 and v.c.y - v.h.y - v.piso < 1.05 and v.h.y > 0.6 and (v.h.z if v.x else v.h.x) > 0.9:
				s0 = s
				i0 = i
	ok(s0 != null, "hay mamparas de adentro (%s)" % (s0.mod.d.modulo if s0 else "-"))
	var v = t.vidrios._de(s0).v[i0]
	var n := Vector3.RIGHT if v.x else Vector3.BACK
	var libre := func(q: Vector3) -> bool: return t.linea(Vector3(v.c.x, v.c.y, v.c.z) + n * signf((q - v.c).dot(n)) * 0.2, q + Vector3.UP * 1.3)
	var p: Vector3 = Vector3(v.c.x, v.piso, v.c.z) + n * 2.2
	a.global_position = p
	t.set_focus(p)
	t.enfocar(s0.piso, true)
	for i in 20: await get_tree().physics_frame
	if not libre.call(p):
		n = -n
		p = Vector3(v.c.x, v.piso, v.c.z) + n * 2.2
	a.global_position = p
	a.aim_dir = Vector2(-n.x, n.z)
	a.pitch = 0.0
	for i in 40: await get_tree().physics_frame
	var foto := func(nom: String) -> void:
		if ar.size() > 0:
			for i in 12: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/vid_%s.png" % [ar[0], nom])
	await foto.call("sano")
	var de := Vector3(v.c.x, v.c.y + 0.1, v.c.z) + n * 2.0
	for i in 30:
		if v.st == 0:
			t.vidrios.tiro(de + Vector3(0, 0, 0.2 if v.x else 0.0), de - n * 5.0, 30.0, a)
	ok(v.st >= 1, "el tiro lo raja o lo rompe")
	if v.st == 2:
		v.st = 1
		t.vidrios._poner(s0, i0)
	await foto.call("rajado")
	ok(t.vidrios.paso(a.global_position - n * 1.4, -n).is_empty(), "rajado no se puede saltar")
	SHOTS.fire(get_tree(), de, -n, 35.0, a, a.hitbox_rids())
	ok(v.st == 2, "el segundo tiro (de verdad) lo rompe")
	await foto.call("roto")
	a.pitch = -0.7
	await foto.call("piso")
	a.pitch = 0.0
	a.global_position = Vector3(v.c.x, v.piso, v.c.z) + n * 0.55
	for i in 10: await get_tree().physics_frame
	ok(t.vidrios.pisa(a.global_position), "cruje bajo los pies")
	ok(g._ctx_target()[0] == "SALTAR", "ofrece SALTAR")
	var salto: bool = a.vault_window()
	for i in 120: await get_tree().physics_frame
	var d: float = (a.global_position - v.c).dot(n)
	ok(salto and d < -0.2 and absf(a.global_position.y - v.piso) < 0.3, "pasó del otro lado (%.2f m, alto %.2f)" % [d, a.global_position.y - v.piso])
	# desarmar y rearmar el piso: sigue roto y abierto
	t.enfocar(0, true)
	for i in 5: await get_tree().physics_frame
	t.enfocar(s0.piso, true)
	for i in 5: await get_tree().physics_frame
	var c: StaticBody3D = s0.choques.get_node("Col_2_glass")
	ok(c.is_shape_owner_disabled(c.get_shape_owners()[int(v.j)]), "sigue roto al volver a armar el piso")
	# ventana de la fachada
	for s in t.planta(s0.piso):
		for i in t.vidrios._de(s).v.size():
			var q = t.vidrios._de(s).v[i]
			if q.ext and q.st == 0 and ar.size() > 0:
				var m := (Vector3(-signf(q.c.x), 0, 0) if q.x else Vector3(0, 0, -signf(q.c.z)))
				a.global_position = Vector3(q.c.x, q.piso, q.c.z) + m * 2.0
				a.aim_dir = Vector2(-m.x, m.z).rotated(0.35)
				for k in 40: await get_tree().physics_frame
				await foto.call("fachada")
				t.vidrios._romper(s, i, q.c, -m, a)
				await foto.call("fachada_rota")
				print("VIDRIOS %d fallas" % mal)
				get_tree().quit()
				return
	print("VIDRIOS %d fallas" % mal)
	get_tree().quit()
