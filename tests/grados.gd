extends Node
## EQUIPO DE LOS RIVALES (systems/ai/equipado.gd): viste a cientos de cada grado y revisa que todo se venda, que combine y que cada escalón valga más que el
## anterior; que el que recién empieza se ponga lo que encuentra; y saca una foto con los cinco grados en fila.
##   godot --headless --path . --fixed-fps 30 tests/grados.tscn [-- <semilla> <carpeta para la foto>]
## Termina con «GRADOS n fallas».
const GameS := preload("res://systems/core/c90_game.gd")
const EQ := preload("res://systems/ai/equipado.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
const RIV := preload("res://systems/ai/rivales.gd")
var fallas := 0

func ok(c: bool, q: String) -> void:
	if not c:
		fallas += 1
	print(("  ok   " if c else "  FALLA ") + q)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var sem := int(a[0]) if a.size() > 0 else 7
	seed(sem)
	var g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "4:%d" % sem
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	var p = g.partida
	g.controller.set_physics_process(false)
	while p.gente.size() < 6 or p._eq_max < 11:
		await get_tree().process_frame
	for _i in 40:
		await get_tree().process_frame
	p._relevo_t = 1e9
	var gente: Array = p.gente.filter(func(b): return b != p.yo)
	var rng := RandomNumberGenerator.new()
	rng.seed = sem
	var b = gente[0]
	var antes := -1
	for k in 5:
		var suma := 0
		var sin := 0
		var mal := ""
		var ej := []
		var lleva := {"cara": 0, "cuello": 0, "ingle": 0}
		for i in 240:
			b.perso = RIV.PERSO.keys()[i % RIV.PERSO.size()]
			b.q = RIV.rasgos(b.perso, rng)
			b.grado = k
			EQ.vestir(b, (i % 6) / 5.0, rng)
			suma += EQ.valor(b)
			var e: Dictionary = b.get_meta("equipo")
			if not Firearm.all_stats().has(b.arma) or int(Firearm.all_stats()[b.arma].get("price", 0)) <= 0 and b.arma != "m1911":
				mal = "arma que no se vende: " + b.arma
			for l in b.piezas:
				if not PZ.admite(b.arma, str(b.piezas[l])) or int(PZ.ficha(str(b.piezas[l])).get("precio", 0)) <= 0:
					mal = "%s no va en %s" % [b.piezas[l], b.arma]
			for q in [e.pack, e.belt, e.helmet, e.vest] + e.extra:
				if q != null and not Gear.def(str(q.id)).get("fijo", false) and int(Gear.def(str(q.id)).get("price", 0)) <= 0:
					mal = "no se vende: " + str(q.id)
			var pu: Dictionary = EQUIPO.de_piezas([e.pack, e.belt, e.helmet, e.vest] + e.extra).piezas
			for l in lleva:
				lleva[l] += 1 if PROTE.frena(pu.get(l)) else 0
			for l in pu:
				if EQUIPO.choca(l, str(pu[l].id), pu) != "":
					mal = "no va junto: %s (%s)" % [pu[l].id, EQUIPO.choca(l, str(pu[l].id), pu)]
			var ca: int = Gear.def(str(e.helmet.id)).lvl if e.helmet != null else 0
			var ch: int = Gear.def(str(e.vest.id)).lvl if e.vest != null else 0
			if maxi(ca, ch) < 6 and absi(ca - ch) > (2 if ca == 1 else 1) or k >= 2 and (ca == 0 or ch == 0):      # el reglamentario va con Sombra y con Asalto; lo NEGRO (6), con cualquiera
				mal = "casco %d con chaleco %d" % [ca, ch]
			sin += 1 if e.helmet == null and e.vest == null else 0
			if i < 3:
				ej.append("%s%s" % [Firearm.all_stats()[b.arma].get("name", b.arma), " (%d piezas)" % b.piezas.size() if not b.piezas.is_empty() else ""])
		ok(mal == "", "%s: todo se vende y combina %s" % [EQ.NOMBRE[k], mal])
		ok(suma / 240 > antes * (1.5 if antes > 0 else 0.0), "%s: vale $%d en promedio · sin protección %d%% · %s" % [EQ.NOMBRE[k], suma / 240, sin * 100 / 240, ", ".join(ej)])
		antes = suma / 240
		ok(k < 4 or lleva.cara > 48 and lleva.cara < 180 and lleva.cuello > 60, "%s: careta %d %% · cuello %d %% · ingle %d %%" % [EQ.NOMBRE[k], lleva.cara * 100 / 240, lleva.cuello * 100 / 240, lleva.ingle * 100 / 240])
	# el novato encuentra un cuerpo con cosas buenas
	b.grado = 0
	EQ.vestir(b, 0.0, rng)
	b.arma = "pistol_1"
	b.piezas = {}
	b.bala = "std"
	b.set_meta("equipo", {"pack": null, "belt": null, "helmet": null, "vest": null, "extra": []})
	b.lugares = EQ.lugares(b)
	b.bolsa = []
	var antes_v := EQ.valor(b)
	var f0: float = EQ.falta(b)
	var c: Dictionary = p.botin.cuerpo(b.pos(), "prueba", [[PZ.id_arma("m4a1", {"mira": "mira_holo"}), 1], ["eq_vest_3", 1, 80.0], ["eq_helmet_1", 1, 60.0], ["eq_pack_3", 1], ["eq_ingle_1", 1, 50.0], ["ammo_556_ap", 1], ["cash", 3]])
	b._guardar_de(c)
	var e: Dictionary = b.get_meta("equipo")
	ok(b.arma == "m4a1" and b.piezas.get("mira") == "mira_holo", "el novato agarra el fusil (%s) y suelta la pistola" % b.arma)
	ok(e.vest != null and e.helmet != null and e.pack != null and e.extra.size() == 1 and b.lugares == 30, "se pone chaleco, casco, mochila y cubre ingle")
	ok(b.bala == "ap", "carga las balas que le sirven (%s)" % b.bala)
	ok(EQ.falta(b) <= 0.32 and EQ.falta(b) > 0.0 and f0 > 0.9, "le falta mucho menos, y sigue buscando algo mejor (%.2f → %.2f) · valía $%d y ahora $%d" % [f0, EQ.falta(b), antes_v, EQ.valor(b)])
	e.vest.dur = 20.0
	b._guardar_de(p.botin.cuerpo(b.pos(), "prueba2", [["eq_vest_2", 1, 70.0], ["w_shotgun_1", 1]]))
	ok(str(e.vest.id) == "vest_2" and b.arma == "m4a1", "cambia uno roto por uno sano más barato, y no baja de arma")
	for q in [["eq_helmet_3", 1, 90.0], ["eq_cuello_4", 1, 35.0]]:                # va mejorando pieza por pieza: casco mejor, cuello, careta, y la careta por una mejor
		b._guardar_de(p.botin.cuerpo(b.pos(), "p", [q]))
	var f1: float = EQ.falta(b)
	b._guardar_de(p.botin.cuerpo(b.pos(), "p", [["eq_cara_1", 1]]))
	b._guardar_de(p.botin.cuerpo(b.pos(), "p", [["eq_cara_4", 1, 40.0]]))
	b._guardar_de(p.botin.cuerpo(b.pos(), "p", [["eq_cara_5", 1, 75.0]]))
	b._guardar_de(p.botin.cuerpo(b.pos(), "p", [["eq_vest_4", 1, 130.0], ["eq_gorro_1", 1]]))
	var lo: Array = e.extra.map(func(z): return str(z.id))
	ok(str(e.helmet.id) == "helmet_3" and str(e.vest.id) == "vest_4" and lo.has("cara_5") and not lo.has("cara_4") and not lo.has("cara_1") and lo.has("cuello_4") and EQ.falta(b) < f1, "mejora a medida que explora: %s, %s, %s (le falta %.2f)" % [e.helmet.id, e.vest.id, ", ".join(lo), EQ.falta(b)])
	if a.size() > 1:
		await _foto(g, p, gente, rng, a[1], sem)
	print("GRADOS %d fallas" % fallas)
	get_tree().quit(1 if fallas else 0)

func _foto(g, p, gente: Array, rng: RandomNumberGenerator, carpeta: String, sem: int) -> void:
	for h in g.find_children("*", "CanvasLayer", true, false):
		h.visible = false
	var c := Vector3.ZERO                                          # un lugar con luz y despejado para los cinco
	var mv := 0.0
	for s in p.torre.planta(1):
		for q in s.mod.nav.p:
			var w: Vector3 = s.xf * q
			var ve := true
			for k in 5:
				var u := w + Vector3((k - 2) * 1.05, 0, 0)
				ve = ve and p.nav.pisable(u) and p.torre.linea(w + Vector3(0, 1.3, 4.4), u + Vector3(0, 1.0, 0)) and p.torre.linea(w + Vector3(0, 0.6, 4.4), u + Vector3(0, 0.4, 0))
			if ve and absf(q.y) < 0.2 and p.torre.claridad(w) > mv:
				mv = p.torre.claridad(w)
				c = w
	p.yo.a.global_position = c + Vector3(0, 0, 5.0)
	p.yo.a.visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	var per := ["saqueador", "corredor", "tactico", "tactico", "agresivo"]
	for k in 5:
		var b = gente[k]
		b.perso = per[k]
		b.grado = k
		b.eq = 11 + k
		EQ.vestir(b, 0.6, rng)
		p._poner(b, c + Vector3((k - 2) * 1.05, 0, 0))
		p._ponerle(b, p._tela_de(b))
		b._armarse(b.arma)
		b.vivo = false                                             # quietos: nadie los mueve
		b.a.aim_dir = Vector2(0.25, -1.0).normalized()
	for _i in 60:
		cam.global_position = c + Vector3(0.0, 1.35, 4.6)
		cam.look_at(c + Vector3(0, 0.95, 0))
		cam.make_current()
		p.torre.set_focus(c)
		for k in 5:
			gente[k].a.visible = true
			gente[k].a.global_position = c + Vector3((k - 2) * 1.05, 0, 0)
			gente[k].a.aim_dir = Vector2(0.25, -1.0).normalized()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_webp(carpeta.path_join("grados_%d.webp" % sem), true, 0.9)
