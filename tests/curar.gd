extends Node
## CURACIÓN en la incursión: qué hacen las heridas y cada objeto (números) y, con carpeta, fotos de la mano y de la silueta del cuerpo.
##   godot --headless --fixed-fps 60 --path . tests/curar.tscn
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 --resolution 1600x720 tests/curar.tscn -- <carpeta>
const GameS := preload("res://systems/core/c90_game.gd")
const CURA := preload("res://systems/actor/curar.gd")
var mal := 0
var a
func ok(c: bool, t: String) -> void:
	print(("  bien  " if c else "  FALLA ") + t)
	mal += 0 if c else 1

func _tiro(hueso: String, zona: String, dano := 30.0) -> void:
	a.injuries._herir(a, {"type": "bullet", "zone": zona, "bone": hueso, "damage": dano, "point": a.global_position + Vector3.UP, "dir": Vector3.BACK})
func _limpio() -> void:
	a.injuries.cerrar_todo()
	a.injuries = Injuries.new()
	a.health = 100.0
	a._proc = {}
func _espera(s: float) -> void:
	for i in int(s * 60.0): await get_tree().physics_frame

func _ready() -> void:
	seed(7)
	var ar := OS.get_cmdline_user_args()
	preload("res://tests/alijo.gd").perfil()
	Profile.worn["ingle"] = {"id": "ingle_1", "dur": 12.0}
	var g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "4:5"
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	for b in g.partida.gente:
		b.a.process_mode = Node.PROCESS_MODE_DISABLED
	g.partida.set_physics_process(false)
	a = g.player
	a.process_mode = Node.PROCESS_MODE_INHERIT
	g.controller.set_physics_process(false)
	await _espera(1.0)
	for id in CURA.T:
		if a.inventory.count(id) < 5:
			a.inventory.add(id, 5 - a.inventory.count(id))
	a.layout = {}
	if ar.size() > 0:
		await _fotos(g, ar)
		return
	# cuánto sangran 400 tiros de fusil en cada lugar
	for q in [["mixamorig_LeftLeg", "leg"], ["mixamorig_RightArm", "arm"], ["mixamorig_Spine1", "torso"], ["mixamorig_Neck", "neck"]]:
		var n := [0, 0, 0]
		for i in 400:
			a.injuries = Injuries.new()
			a.injuries.real = true
			_tiro(q[0], q[1])
			var p: Dictionary = a.injuries.peor()
			n[0 if p.is_empty() else (1 if float(p.rate) < 1.0 else 2)] += 1
			a.injuries.cerrar_todo()
		print("  %s: no sangra %d %% · leve %d %% · fuerte %d %%" % [q[1], n[0] / 4, n[1] / 4, n[2] / 4])
		if q[1] == "neck":                                        # el cuello siempre es grave (dueño 27/12/2026)
			ok(n[2] == 400, "neck: siempre fuerte")
		else:
			ok(n[2] > 40 and n[1] > 20, "%s: hay leves y fuertes" % q[1])
	_limpio()
	a.injuries.sangrar(a, "pierna_i", Injuries.FUERTE, "mixamorig_LeftLeg", a.global_position + Vector3.UP * 0.4, Vector3.BACK)
	await _espera(4.0)
	ok(absf(100.0 - a.health - 6.0) < 0.3, "un sangrado fuerte quita 6 de vida en 4 s (%.1f)" % (100.0 - a.health))
	ok(CURA.mejor(a) == "torniquete", "un solo sangrado fuerte en la pierna: torniquete")
	ok(CURA.usar(a, "torniquete"), "se lo pone")
	await _espera(4.0)
	ok(a.injuries.bleeds.is_empty() and a.inventory.count("torniquete") == 4, "torniquete: cortado y gastado")
	_limpio()
	a.injuries.sangrar(a, "torso", Injuries.FUERTE, "mixamorig_Spine1", a.global_position + Vector3.UP * 1.2, Vector3.BACK)
	ok(CURA.motivo(a, "torniquete") != "", "el torniquete no sirve en el torso")
	a.injuries.sangrar(a, "brazo_i", Injuries.LEVE, "mixamorig_LeftArm", a.global_position + Vector3.UP * 1.2, Vector3.BACK)
	a.health = 60.0
	ok(CURA.mejor(a) == "bandage", "sangrando de dos lados: la venda")
	ok(CURA.usar(a, "bandage"), "se venda")
	await _espera(3.0)
	var quieta: float = a.health
	await _espera(3.0)
	ok(a.injuries.bleeds.is_empty() and a.health == quieta and quieta < 57.0, "la venda para todo y NO cura: la vida queda quieta en %.1f" % quieta)
	ok(CURA.motivo(a, "bandage") != "" and CURA.mejor(a) != "bandage", "sin sangre, la venda no se usa para curarse")
	CURA.usar(a, "inj_life")
	await _espera(2.4)
	ok(absf(a.health - minf(quieta + 50.0, 100.0)) < 0.1, "la inyección sube la vida (%.0f)" % a.health)
	_limpio()
	a.injuries.sangrar(a, "pierna_i", Injuries.FUERTE, "mixamorig_LeftLeg", a.global_position + Vector3.UP * 0.4, Vector3.BACK)
	CURA.usar(a, "torniquete")
	await _espera(2.4)
	for i in 60: _tiro("mixamorig_LeftLeg", "leg")
	ok(a.injuries.bleeds.is_empty(), "la pierna con torniquete no vuelve a sangrar")
	a.injuries.cerrar_todo()
	_limpio()
	_tiro("mixamorig_Neck", "neck")
	CURA.usar(a, "bandage")
	await _espera(3.0)
	ok(a.injuries.cuello() and float(a.injuries.peor().rate) < 0.7 and CURA.motivo(a, "bandage") != "", "el cuello vendado sigue goteando: pide operación")
	_limpio()
	a.health = 30.0
	a.injuries.sangrar(a, "torso", Injuries.FUERTE, "mixamorig_Spine1", a.global_position + Vector3.UP * 1.2, Vector3.BACK)
	ok(CURA.mejor(a) == "medkit", "malherido y sangrando del torso: botiquín")
	CURA.usar(a, "medkit")
	await _espera(3.2)
	var v: float = a.health
	CURA.cortar(a)
	await _espera(0.3)
	var q0: float = float(a.charge.get("medkit", CURA.PARTES.medkit)) / CURA.PARTES.medkit
	ok(v > 45.0 and a.injuries.bleeds.is_empty() and q0 < 0.75 and q0 > 0.2 and a.inventory.count("medkit") == 5, "botiquín cortado a la mitad: vida %d, le queda %d %%" % [v, q0 * 100])
	a.health = 40.0
	CURA.usar(a, "medkit")
	await _espera(6.4)
	print("  vida %d · le queda %.2f · botiquines %d" % [a.health, float(a.charge.get("medkit", CURA.PARTES.medkit)) / CURA.PARTES.medkit, a.inventory.count("medkit")])
	ok(a.health > 62.0 and a.inventory.count("medkit") == 4, "el resto termina de curar y se acaba")
	_limpio()
	a.injuries.leg_broken = true
	ok(a.injuries.renguea(), "pierna rota: renguea")
	CURA.usar(a, "analgesico")
	await _espera(1.8)
	ok(not a.injuries.renguea() and a.injuries.leg_broken, "analgésico: camina bien con el hueso roto")
	a.health = 40.0
	CURA.usar(a, "surgical_kit")
	await _espera(9.6)
	ok(not a.injuries.leg_broken and a.health > 99.0, "kit quirúrgico: entero")
	a.armor.vest["df"] = 0.0
	a.armor.vest["dt"] = 100.0
	ok(CURA.usar(a, "placa_rep"), "placa de repuesto")
	await _espera(5.4)
	ok(float(a.armor.vest.df) > 60.0, "la placa de adelante quedó nueva (%d)" % a.armor.vest.df)
	a.health = 50.0
	CURA.usar(a, "inj_life")
	await _espera(0.6)
	a.inp.fire = true
	await _espera(0.1)
	ok(a._proc.is_empty() and a.inventory.count("inj_life") == 4, "el gatillo corta la curación")
	# moverse mientras te curás (dueño 30/12/2026: «si me muevo, me corta la inyección»): lo rápido no se corta; lo largo, sólo si soltás el joystick y lo empujás
	a.inp.fire = false
	g.controller.set_physics_process(false)
	for ojos in [true, false]:
		for q in [["inj_life", "", 2.0], ["bandage", "brazo_i", 1.0], ["bandage", "pierna_i", 0.0]]:
			a.inp.move = Vector2.ZERO
			await _espera(0.8)
			while a.busy(): await get_tree().physics_frame             # que termine de sacar el fusil
			a.injuries.bleeds.clear()
			a.health = 60.0
			if q[1] != "":
				a.injuries.sangrar(a, q[1], Injuries.LEVE, "mixamorig_LeftForeArm", a.global_position + Vector3.UP, Vector3.BACK)
			if a.brazos != null:
				a.brazos.activo = ojos
			if a.inventory.count(q[0]) < 2:
				a.inventory.add(q[0], 3)
			var n0: int = a.inventory.count(q[0])
			CURA.usar(a, q[0])
			var vel := 0.0
			var tt := 0.0
			while not a._proc.is_empty() and tt < 6.0:
				a.inp.move = Vector2(0, 1) if int(tt / 0.8) % 2 == 0 else Vector2(0, -1)
				await get_tree().physics_frame
				tt += 1.0 / 60.0
				vel = maxf(vel, Vector2(a.velocity.x, a.velocity.z).length())
			ok(a.inventory.count(q[0]) == n0 - 1 and vel >= q[2], "%s %s en %s: el joystick a fondo no la corta (llegó a %.1f m/s)" % [q[0], q[1], "1.ª" if ojos else "3.ª", vel])
	a.brazos.activo = true
	a.health = 40.0
	a.inp.move = Vector2(0, 1)
	await _espera(0.3)
	CURA.usar(a, "medkit")
	await _espera(1.2)
	ok(not a._proc.is_empty(), "el botiquín no se corta por tener el joystick empujado de antes")
	a.inp.move = Vector2.ZERO
	await _espera(0.2)
	a.inp.move = Vector2(0, 1)
	await _espera(0.2)
	ok(a._proc.is_empty(), "pero sí si lo soltás y volvés a empujar")
	a.inp.move = Vector2.ZERO
	# una inyección que no existe en el juego: sólo datos, sin una línea de código (docs/SERVIDOR.md §2)
	Inventory.defs()["inj_prueba"] = {"name": "Inyección de prueba", "type": "medico", "value": 70, "precio": 150, "como": "inj_life", "da": {"vida": 30, "corre": 10, "dolor": 40}, "t": "Para probar."}
	var TI = load("res://systems/inventory/tienda.gd")
	Profile.credits = 1000
	ok("inj_prueba" in TI.nuevos() and TI.precio("inj_prueba") == 150 and TI.comprar_n("inj_prueba", 2) == 2 and Profile.credits == 700 and Profile._stash_have("inj_prueba") == 2, "inyección nueva: sale en la tienda y se compra")
	ok(load("res://systems/ui/rejilla_ui.gd").icono("inj_prueba") != null and CURA.nombre("inj_prueba") == "INYECCIÓN", "tiene dibujo y nombre en el botón")
	a.inventory.add("inj_prueba", 2)
	a._proc = {}
	a.inp.fire = false
	a.health = 50.0
	a.boost_t = 0.0
	await _espera(0.5)
	ok(CURA.motivo(a, "inj_prueba") == "" and a.use_medical("inj_prueba"), "se usa")
	await _espera(4.0)
	ok(a.health > 79.0 and a.boost_t > 1.0 and a.inventory.count("inj_prueba") == 1, "y hace lo que dicen los datos: vida %d, corre %.0f s más" % [a.health, a.boost_t])
	print("CURAR %d fallas" % mal)
	get_tree().quit()

## Fotos: `-- <carpeta> [cosa:momentos:lugar,…] [ancho]`, p. ej. «bandage:0.2/0.5/0.8:brazo_i». Lugares: brazo_i brazo_d pierna_i pierna_d torso.
func _fotos(g, ar: Array) -> void:
	a.injuries.arm = 0.7
	a.armor.vest["df"] = 30.0
	a.armor.vest["dt"] = 100.0
	a.max_health = 200.0
	a.with_pack = true
	if ar.size() > 2:
		g.hud.oculto = true
		g.hud._layout()
	if ar.size() > 3:                                             # la misma cura vista en 3.ª persona, caminando
		load("res://systems/map/c90_options.gd").vista = 3
		a.brazos.activo = false
		g.controller.set_physics_process(false)
	for q in (ar[1] if ar.size() > 1 else "torniquete:0.5:brazo_i,bandage:0.5:brazo_i,bandage:0.5:pierna_i,bandage:0.5:torso,inj_life:0.5,analgesico:0.5,medkit:0.2:torso,surgical_kit:0.5:brazo_d,placa_rep:0.6").split(","):
		var x: PackedStringArray = q.split(":")
		a._proc = {}
		a.injuries.bleeds.clear()
		a.health = 90.0
		if x.size() > 2:
			a.injuries.sangrar(a, x[2], Injuries.FUERTE, "mixamorig_Spine1", a.global_position + Vector3.UP * 1.2, Vector3.BACK)
		await _espera(0.6)
		CURA.usar(a, x[0])
		var n := 0
		for k in x[1].split("/"):
			while not a._proc.is_empty() and float(a._proc.t) / float(a._proc.dur) < float(k):
				if ar.size() > 3:
					a.inp.move = Vector2(0, 1)
				await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			if ar.size() > 2:
				im.resize(int(ar[2]), int(float(ar[2]) * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
			im.save_png("%s/%s_%s_%02d.png" % [ar[0], x[0], x[2] if x.size() > 2 else "", n])
			n += 1
	print("CURAR LISTO")
	get_tree().quit()
