extends Node
## CADA MUNICIÓN HACE LO QUE DICE: la elegida llega a la partida con su tope y se renueva al volver, las cifras de cada bala y cada cartucho, qué frena un chaleco,
## qué paredes atraviesa la perforante, el fuego de la incendiaria, la explosiva, el humo (sin chispas) y las piezas propias de cada arma.
##   godot --headless --fixed-fps 60 --path . tests/municion.tscn
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
const HUMO := preload("res://systems/fx/humo.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
const DOT := preload("res://systems/modes/dotacion.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const O := Vector3(0, 200, 0)
var g
var p
var fallas := 0
var _paredes := []

func ok(c: bool, t: String) -> void:
	print(("  ok    " if c else "  FALLA ") + t)
	fallas += 0 if c else 1

func _ready() -> void:
	seed(5)
	preload("res://tests/alijo.gd").perfil()
	Profile.xp = 9999999
	Profile.equipped = {"primary": "shotgun_1", "secondary": "m1911"}
	for w in ["shotgun_1", "m1911", "m4a1", "scar", "shotgun_2"]:
		if not w in Profile.owned:
			Profile.owned.append(w)
	for k in ["vest", "belt"]:
		for i in Profile.contents.get(k, []).size():
			Profile.contents[k][i] = null
	Profile.ammo["12ga_fl"] = 60
	Profile.ammo["45acp_ap"] = 60
	MC.meter(["arma", "shotgun_1"], "fl")
	MC.meter(["arma", "m1911"], "ap")
	ok(REJ._pasar(Profile.contents, CARG.id_de("shotgun_1", "fl"), 12, CARG.A_MANO) == 12, "una cartuchera de explosivas al chaleco")
	for i in 3:
		MC.sumar(CARG.id_de("m1911", "std"), 0)
		MC.llevar(["alijo", MC.lista().size() - 1], "mano")
	for l in MC.todos("m1911", CARG.A_MANO):
		MC.meter(l, "ap")
	Profile.worn["vest"] = Gear.piece("vest_4")
	Profile.worn["vest"].dur = 60.0
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	g.modo = "duelo"
	g.modo_n = 2
	add_child(g)
	for i in 40: await get_tree().physics_frame
	g.controller.set_physics_process(false)
	g.partida.sin_premio = true
	p = g.player
	_dotacion()
	g.partida.set_process(false)
	g.partida.set_physics_process(false)
	for b in g.npcs:
		b.process_mode = Node.PROCESS_MODE_DISABLED
	var st := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(200, 1, 200)
	st.add_child(c)
	add_child(st)
	st.global_position = O - Vector3(0, 0.5, 0)
	_cifras()
	_fuerza()
	await _paredes_()
	await _fuego()
	await _explosiva()
	await _humo()
	_cambio()
	_piezas()
	print("MUNICIÓN: %d FALLAS" % fallas)
	get_tree().quit(1 if fallas else 0)

func _tot(w) -> int:
	return w.mag + w.reserve

func _dotacion() -> void:
	var a: Firearm = p.weapons.primary
	var b: Firearm = p.weapons.secondary
	ok(a.ammo_type == "fl" and a.stats.has("explota") and int(a.stats.pellets) == 1, "la escopeta entra con la explosiva elegida (no con postas)")
	ok(b.ammo_type == "ap" and b.stats.has("muro"), "la pistola entra con la perforante elegida")
	var ta := _tot(a)
	var tb := _tot(b)
	ok(int(a.reserves.get("fl", 0)) == 12 and int(a.reserves.get("std", 0)) > 0 and _suma(a) <= DOT.tope("shotgun_1") + 12 and tb == b.mag_cap() * 4, "la escopeta con tu cartuchera y las comunes gratis; la pistola con sus 3 cargadores (%s, %d)" % [a.reserves, tb])
	ok(str(p.armor.vest.id) == "vest_4" and float(p.armor.vest.dur) == 60.0, "con tu chaleco, con el desgaste que tiene")
	var antes := str(Profile.ammo) + str(Profile.contents)
	p.armor.vest.dur = 0.0
	var quien: Actor = g.partida.gente[1].a
	p.protegido = 0.0
	p.take_damage({"damage": 900.0, "type": "bullet", "zone": "torso", "bone": "mixamorig_Spine1", "point": p.global_position, "dir": Vector3.FORWARD, "shooter": quien})
	ok(p.is_dead(), "te matan")
	g.volver_jugador()
	p = g.player
	a = p.weapons.primary
	ok(not p.is_dead() and a.ammo_type == "fl" and _tot(a) == ta and _tot(p.weapons.secondary) == tb, "al volver, lo mismo que al entrar")
	ok(float(p.armor.vest.dur) == 60.0 and float(Profile.worn.vest.dur) == 60.0, "y la protección como al entrar, sin tocar la tuya")
	ok(str(Profile.ammo) + str(Profile.contents) == antes, "ni del alijo ni de tus cargadores salió una bala")
	b = p.weapons.secondary
	for e in p.layout.vest:
		if e is Dictionary and CARG.va_con(str(e.id), "m1911"):
			e.n = 0
	CARG.asentar(p)
	ok(b.reserve == 0, "gastaste los tres de la pistola")
	ok(DOT.recoger(p) and int(b.reserves.get("std", 0)) > 0 and b.reserve == 0, "de un caído se junta algo, siempre de la común (%s)" % b.reserves)
	for i in 12: DOT.recoger(p)
	ok(not DOT.recoger(p) and int(b.reserves.get("std", 0)) == b.mag_cap() * 3, "pero nunca más de lo que entra en tus cargadores (%s)" % b.reserves)
	DOT.anotar(p)
	ok(DOT.tengo("ammo:45acp_ap") == b.mag_cap(), "y las perforantes tiradas se descuentan: queda el del arma (%d)" % DOT.tengo("ammo:45acp_ap"))
func _suma(w) -> int:
	return w.mag + w.reserves.values().reduce(func(x, y): return x + y, 0)

func _cifras() -> void:
	var esc := Firearm.all_stats().keys().filter(func(i): return Ammo.is_shotgun(i))
	var vistas := {}
	for e in esc:
		var s := PZ.cifras(e, {}, "std")
		vistas["%s/%s/%s/%s" % [s.damage, s.pellets, s.spread, s.range]] = e
		var h := PZ.cifras(e, {}, "hp")
		var d := PZ.cifras(e, {}, "tr")
		var i := PZ.cifras(e, {}, "in")
		var x := PZ.cifras(e, {}, "fl")
		var a := PZ.cifras(e, {}, "ap")
		if not (int(s.pellets) > 5 and int(h.pellets) == 1 and int(d.pellets) > int(s.pellets) * 2 and int(i.pellets) == int(s.pellets) and int(x.pellets) == 1 and int(a.pellets) == 1 \
				and h.range > s.range * 2.5 and d.range > s.range and i.range < s.range and h.spread < s.spread * 0.4 and x.has("explota") and i.has("quema") and a.has("muro")):
			ok(false, "%s: cartuchos mal: %s" % [e, [s.pellets, h.pellets, d.pellets, i.pellets, x.pellets, a.pellets]])
		print("  %-15s postas %d×%.0f a %.0f m · balón %.0f a %.0f m · dardos %d×%.1f · dragón %d×%.1f · explosiva %.0f+%.0f · perforante %.0f" % [e, s.pellets, s.damage, s.range, h.damage, h.range, d.pellets, d.damage, i.pellets, i.damage, x.damage, x.explota[1], a.damage])
	ok(vistas.size() == esc.size(), "%d escopetas, todas con cifras distintas" % esc.size())
	var m := {}
	for t in Ammo.TYPE_ORDER:
		m[t] = PZ.cifras("m4a1", {}, t)
	ok(m.hp.damage > m.std.damage and m.fl.damage > m.hp.damage and m.ap.penetration > m.std.penetration * 2.0 and m.ap.has("muro") and m["in"].has("quema") and not m.std.has("muro") and not m.std.has("quema"), "las seis balas del M4 son distintas")

func _info(arma: String, tipo: String, d: float) -> float:
	p.weapons.clear()
	p.give_weapon("primary", arma)
	p.equip_now("primary")
	var w: Firearm = p.weapon()
	PZ.bala(w, tipo)
	var i := {"type": "bullet", "distance": d, "shooter": p, "ammo_fx": w.ammo_fx}
	if w.stats.has("fuerza"):
		i["fuerza"] = w.stats.fuerza
	return PROTE.fuerza(i)
func _fuerza() -> void:
	var c: Dictionary = PROTE.CLASE
	var f := {}
	for t in Ammo.TYPE_ORDER:
		f[t] = _info("shotgun_1", t, 8.0)
	print("  fuerza de los cartuchos a 8 m: ", f)
	ok(f.std < c.vest_1 and f.hp > c.vest_1 and f.hp < c.vest_2 and f.tr > c.helmet_1 and f.tr < c.vest_2 and f.ap > c.vest_2 and f.ap < c.vest_4, "postas: las frena un chaleco; balón y dardos: el liviano no; perforante: vence una placa, no la mejor")
	ok(_info("m4a1", "ap", 10.0) > c.vest_3 and _info("m4a1", "std", 10.0) < c.vest_3 and _info("m4a1", "hp", 10.0) < c.vest_2, "5,56: la perforante vence la placa táctica; la común no; la de punta hueca, ni la liviana")

## Pared de un material y un grosor en el medio del campo.
func _pared(letra: String, g_: float, z := 0.0, meta := "") -> StaticBody3D:
	var s := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(3, 3, g_)
	s.add_child(c)
	s.set_meta("mat", letra)
	if meta != "":
		s.set_meta(meta, true)
	add_child(s)
	s.global_position = O + Vector3(0, 1.5, z)
	_paredes.append(s)
	return s
func _sin_paredes() -> void:
	for s in _paredes:
		s.free()
	_paredes.clear()

func _blanco(donde: Vector3, equipo := 9) -> Actor:
	var a = ActorS.new()
	a.team = equipo
	a.character_id = "oliver"
	g.add_child(a)
	a.global_position = donde
	return a

func _tira(desde: Vector3, dir := Vector3(0, 0, 1)) -> void:
	var w: Firearm = p.weapon()
	SHOTS.fire(get_tree(), desde, dir, float(w.stats.damage), p, [], SHOTS.de_arma(w))
func _arma(arma: String, tipo: String) -> Firearm:
	p.weapons.clear()
	p.give_weapon("primary", arma)
	p.equip_now("primary")
	PZ.bala(p.weapon(), tipo)
	return p.weapon()

func _paredes_() -> void:
	p.protegido = 999.0
	p.global_position = O + Vector3(40, 0.05, 0)
	var a := _blanco(O + Vector3(0, 0.02, 3))
	await get_tree().create_timer(0.15).timeout
	var casos := [
		# arma, bala, [[material, grosor]], ¿pasa?, qué es
		["m4a1", "std", [["y", 0.10]], false, "5,56 común · durlock"],
		["m4a1", "ap", [["y", 0.10]], true, "5,56 perforante · durlock 10 cm"],
		["m4a1", "ap", [["m", 0.05]], true, "5,56 perforante · puerta de madera"],
		["m4a1", "ap", [["c", 0.80]], true, "5,56 perforante · armario de chapa"],
		["m4a1", "ap", [["h", 0.08]], true, "5,56 perforante · hormigón 8 cm"],
		["m4a1", "ap", [["h", 0.20]], false, "5,56 perforante · muro de 20 cm"],
		["m1911", "ap", [["m", 0.05]], true, ".45 perforante · puerta de madera"],
		["m1911", "ap", [["h", 0.10]], false, ".45 perforante · hormigón 10 cm"],
		["flat_sniper_m", "ap", [["h", 0.25]], true, ".50 perforante · muro de 25 cm"],
		["shotgun_1", "std", [["m", 0.05]], false, "postas · puerta de madera"],
		["shotgun_1", "ap", [["m", 0.05]], true, "balón perforante · puerta de madera"],
		["m4a1", "ap", [["y", 0.08], ["m", 0.10]], true, "5,56 perforante · durlock y mueble pegados"],
	]
	for q in casos:
		_sin_paredes()
		var z := 0.0
		for k in q[2]:
			_pared(k[0], k[1], z + k[1] * 0.5)
			z += k[1]
		a.queue_free()
		a = _blanco(O + Vector3(0, 0.02, 3))
		a.max_health = 900.0
		a.health = 900.0
		for i in 4: await get_tree().physics_frame
		_arma(q[0], q[1])
		_tira(O + Vector3(0, 1.25, -4))
		ok((a.health < 900.0) == q[3], "%s: %s%s" % [q[4], "pasa" if q[3] else "no pasa", " (−%.0f)" % (900.0 - a.health) if a.health < 900.0 else ""])
	_sin_paredes()
	_pared("m", 0.05, 0.0, "blindado")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_arma("flat_sniper_m", "ap")
	a.health = 900.0
	_tira(O + Vector3(0, 1.25, -4))
	ok(a.health == 900.0, "una puerta blindada no la pasa ni la .50")
	_sin_paredes()
	a.queue_free()
	await get_tree().physics_frame

func _fuego() -> void:
	for q in [["m4a1", "in", true], ["m4a1", "std", false], ["shotgun_1", "in", true]]:
		var a := _blanco(O + Vector3(0, 0.02, 3))
		a.armor["vest"] = Gear.piece("vest_4" if q[0] == "shotgun_1" else "vest_1")
		await get_tree().create_timer(0.1).timeout
		var w := _arma(q[0], q[1])
		a.max_health = 500.0
		a.health = 500.0
		for k in int(w.stats.pellets):
			_tira(O + Vector3(0, 1.25, -1))
		var h: float = a.health
		await _sin_sangrar(a, 90)
		var medio: float = h - a.health
		await _sin_sangrar(a, 240)
		var h2: float = a.health
		await _sin_sangrar(a, 60)
		var fin: float = h - a.health
		ok((medio > 0.0) == q[2] and is_equal_approx(h2, a.health), "%s %s: %s" % [q[0], q[1], "sigue quemando %.0f de vida y se apaga" % fin if fin > 0 else "no quema"])
		if q[2]:
			ok(fin > 6.0 and fin < 45.0, "  quema lo que dice, sin matar solo (%.1f)" % fin)
		a.queue_free()
		await get_tree().physics_frame

## Pasa el tiempo sin que la herida sangre ni se caiga: así se mide sólo el fuego.
func _sin_sangrar(a, cuadros: int) -> void:
	for i in cuadros:
		a.injuries.bleeds.clear()
		a._vcae = 0.0                                  # (acá arriba no hay mapa: sin esto se cae y se lastima)
		await get_tree().physics_frame

func _explosiva() -> void:
	var s := _pared("h", 0.3, 0.0)
	var a := _blanco(O + Vector3(1.0, 0.02, -0.8))
	var lejos := _blanco(O + Vector3(1.0, 0.02, -5.0))
	var amigo := _blanco(O + Vector3(-1.0, 0.02, -0.8), p.team)
	var atras := _blanco(O + Vector3(0.0, 0.02, 0.9))
	await get_tree().create_timer(0.15).timeout
	_arma("shotgun_1", "fl")
	_tira(O + Vector3(0, 1.2, -6))
	ok(a.health < 90.0, "la explosiva en la pared alcanza al que está al lado (−%.0f)" % (100.0 - a.health))
	ok(lejos.health == 100.0 and amigo.health == 100.0, "no al que está lejos ni a tu compañero")
	ok(atras.health > a.health, "al que está detrás de la pared le llega mucho menos (−%.0f)" % (100.0 - atras.health))
	p.protegido = 0.0
	p.health = 100.0
	p.armor = {}
	p.global_position = O + Vector3(0, 0.02, -1.2)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_tira(O + Vector3(0, 1.2, -1.0))
	ok(p.health < 100.0, "y si tirás de muy cerca, a vos también (−%.0f)" % (100.0 - p.health))
	p.protegido = 999.0
	p.health = 100.0
	p.fuego_t = 0.0
	p.global_position = O + Vector3(40, 0.05, 0)
	for x in [a, lejos, amigo, atras]:
		x.queue_free()
	_sin_paredes()
	await get_tree().physics_frame

func _humo() -> void:
	_pared("h", 0.3, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var h = HUMO.yo
	ok(h != null, "el humo está en la partida")
	for q in [["m4a1", "std", 0], ["m4a1", "tr", 1], ["m4a1", "in", 1], ["shotgun_1", "tr", 0]]:
		_arma(q[0], q[1])
		var c0: Dictionary = h.cuenta.duplicate()
		var chispas := _particulas()
		_tira(O + Vector3(0, 1.2, -6))
		ok(h.cuenta.estela == c0.estela + 1 and h.cuenta.boca == c0.boca + 1 and h.cuenta.luz - c0.luz == q[2] and _particulas() == chispas, "%s %s: remolino y bocanada, %s, sin chispas" % [q[0], q[1], "con línea que brilla" if q[2] else "sin línea"])
	# el remolino, más cerrado que la boca del caño de cada arma
	var sh := FileAccess.get_file_as_string("res://systems/render/estela.gdshader")
	var radio := float(sh.get_slice("const float RADIO = ", 1).get_slice(";", 0))
	var mal := []
	for id in Firearm.all_stats():
		_arma(id, "std")
		var boca := float(Ammo.data().calibers[Ammo.caliber_key(id)].d_bullet)
		if not p.weapon() or float(SHOTS.de_arma(p.weapon()).cal) * radio * 2.0 >= boca:
			mal.append(id)
	ok(radio > 0.0 and mal.is_empty(), "las dos hebras van más juntas que la boca del caño en las %d armas %s" % [Firearm.all_stats().size(), mal])
	# un balazo en un cuerpo: niebla roja y ninguna gota; si lo frena el chaleco, no hay sangre
	_arma("m4a1", "std")
	for q in [[{}, true], [{"vest": {"id": "vest_4", "dur": 400.0}}, false]]:
		var a := _blanco(O + Vector3(0, 0.02, -3))
		a.max_health = 900.0
		a.health = 900.0
		a.armor = q[0]
		for i in 3: await get_tree().physics_frame
		var c1: Dictionary = h.cuenta.duplicate()
		var gotas := _particulas()
		_tira(O + Vector3(0, 1.25, -6))
		ok(a.health < 900.0 and (h.cuenta.sangre > c1.sangre) == q[1] and _particulas() == gotas, "balazo %s: %d nubes rojas, sin gotas" % ["sin chaleco" if q[1] else "frenado por la placa", h.cuenta.sangre - c1.sangre])
		a.queue_free()
		await get_tree().physics_frame
	var n: int = h.get_child_count()
	for k in 300:
		_tira(O + Vector3(randf_range(-1, 1), 1.2, -6))
		if k % 10 == 0:
			await get_tree().physics_frame
	ok(h.get_child_count() == n and h.vivas("boca") <= HUMO.N_BOCA and h.vivas("estela") <= HUMO.N_ESTELA, "300 tiros: los mismos %d dibujos (%d estelas, %d bocanadas a la vez)" % [n, h.vivas("estela"), h.vivas("boca")])
	await get_tree().create_timer(2.5).timeout
	ok(h.vivas("boca") + h.vivas("estela") + h.vivas("pedazos") + h.vivas("sangre") == 0 and not h.is_processing(), "a los dos segundos no queda nada dibujándose")
	_sin_paredes()
func _particulas() -> int:
	var n := 0
	for x in Blood.instance._em:                                # las gotas de antes
		n += int(x.emitting)
	return n

func _cambio() -> void:
	var w := _arma("m4a1", "std")
	w.reserves = {"std": 60, "ap": 20}
	w.reserve = 60
	w.mag = 30
	ok(PZ.cambiar_bala(w, "ap") and w.mag == 0 and w.reserve == 20 and int(w.reserves.std) == 90, "cambiar de bala: las 30 cargadas vuelven a la reserva y hay que recargar")
	ok(not PZ.cambiar_bala(w, "fl"), "y no se puede a una que no tenés")

func _piezas() -> void:
	Profile.credits = 200000
	Profile.selected.erase("pz:m4a1")
	Profile.selected.erase("pzt:m4a1")
	Profile.selected.erase("pz:scar")
	Profile.selected.erase("pzt:scar")
	Profile.supplies.erase("pz_mira_punto")
	var cr: int = Profile.credits
	ok(TIENDA.comprar_para("m4a1", "mira_punto") and TIENDA.piezas("m4a1").get("mira") == "mira_punto" and Profile.credits < cr, "comprar una mira para el M4")
	ok(TIENDA.desmontar("m4a1", "mira") and Profile._stash_have("pz_mira_punto") == 0 and "mira_punto" in TIENDA.propias("m4a1"), "al sacarla queda guardada con el M4, no suelta")
	ok(not TIENDA.montar("scar", "mira_punto") and TIENDA.piezas("scar").is_empty(), "el SCAR no la puede usar")
	cr = Profile.credits
	ok(TIENDA.montar("m4a1", "mira_punto") and Profile.credits == cr, "volver a ponérsela al M4 es gratis")
	ok(TIENDA.comprar_para("scar", "mira_punto") and Profile.credits < cr, "la del SCAR se paga aparte")
	Profile._stash_add("pz_mira_holo", 1)
	ok(TIENDA.montar("m4a1", "mira_holo") and Profile._stash_have("pz_mira_holo") == 0 and "mira_punto" in TIENDA.propias("m4a1") and not TIENDA.montar("scar", "mira_holo"), "una suelta sirve para un arma sola; la que estaba queda guardada")
	var j: Dictionary = JSON.parse_string(JSON.stringify(Profile.selected))
	Profile.selected = j
	ok(TIENDA.propias("m4a1").size() == 2 and TIENDA.piezas("m4a1").mira == "mira_holo", "se guarda y se lee igual")
