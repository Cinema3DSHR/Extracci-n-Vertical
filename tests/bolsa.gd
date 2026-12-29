extends Node
## FOTOS de la mochila y el botín en plena incursión (systems/ui/mochila_ui.gd) y de las pantallas de cierre.
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 tests/bolsa.tscn -- <carpeta> [botin,arma,mochila,mia,fin,caido]
const GameS := preload("res://systems/core/c90_game.gd")
const Al := preload("res://tests/alijo.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const LLEVAR := preload("res://systems/torre/llevar.gd")
var g
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(5)
	Al.perfil()
	g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "4:5"
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	var p = g.partida
	for b in p.gente:
		b.a.process_mode = Node.PROCESS_MODE_DISABLED
	p.set_physics_process(false)
	var op = p.yo.a
	op.process_mode = Node.PROCESS_MODE_INHERIT
	op.max_health = 1e5
	op.health = 1e5
	for i in 50: await get_tree().process_frame
	var c = p.torre.insts[2].botines[0]
	op.global_position = p.botin.frente(c)
	p.torre.set_focus(op.global_position)
	p.torre.enfocar(p.torre.piso_de(op.global_position.y), true)
	c.hecho = true
	c.items = [["oro_lingote", 1], ["w_m4a1+mira_holo+freno+grip_a", 1], ["eq_vest_4", 1, 71.0], ["ammo_762x39_ap", 2], ["pz_mira_lpvo", 1], ["medkit", 1], ["cash", 3], ["notebook", 1], ["torniquete", 1]]
	var h = null
	for n in g.hud_layer.get_children():
		if n.get_script() != null and "hud_incursion" in str(n.get_script().resource_path):
			h = n
	for q in (a[1] if a.size() > 1 else "botin,arma,mochila,mia,fin,caido").split(","):
		var m = null
		match q:
			"botin", "arma", "equipo":
				p.abrir_botin.emit(c)
				await get_tree().process_frame
				m = _busca(g.hud_layer)
				for x in m._botin.cosas:
					if q == "arma" and str(x.e.id).begins_with("w_") or q == "equipo" and str(x.e.id).begins_with("eq_"):
						m._tocar(x.e, "botin", 0)
			"mochila":
				h.cerrar_panel()
				LLEVAR.guardar(op, "pz_mira_lpvo", 1)
				LLEVAR.guardar(op, "w_vector+silenciador", 1)
				h.mochila()
				await get_tree().process_frame
				m = _busca(g.hud_layer)
				for x in m._cont.pack.cosas:
					if x.e.id == "pz_mira_lpvo":
						m._tocar(x.e, "pack", 0)
			"cargs":                                         # los cargadores en la torre: uno a medias elegido y uno vacío
				h.cerrar_panel()
				op.layout.vest[0].n = 41
				op.layout.vest[1].n = 0
				CARG.asentar(op)
				h.mochila()
				await get_tree().process_frame
				m = _busca(g.hud_layer)
				for x in m._cont.vest.cosas:
					if str(x.e.id).begins_with("carg:") and int(x.e.n) == 41:
						m._tocar(x.e, "vest", 0)
			"mia":
				m = _busca(g.hud_layer)
				m._tocar(m._armas.primary.e, "arma:primary", 0)
			"fin", "caido":
				LLEVAR.guardar(op, "cash", 4)
				LLEVAR.guardar(op, "joyas", 1)
				LLEVAR.guardar(op, "oro_lingote", 1)
				h.juego = g
				p.fin = false
				p._fin_inc("extraido" if q == "fin" else "muerto", null if q == "fin" else p.gente[1])
		for i in 30: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/bolsa_%s.png" % [a[0], q])
	print("BOLSA LISTO")
	get_tree().quit()
func _busca(n: Node) -> Node:
	if n.get_script() != null and "mochila_ui" in str(n.get_script().resource_path) and not n.is_queued_for_deletion():
		return n
	for x in n.get_children():
		var r := _busca(x)
		if r != null:
			return r
	return null
