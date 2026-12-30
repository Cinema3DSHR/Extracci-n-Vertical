extends Node
## PARTIDAS RÁPIDAS (systems/modes/dotacion.gd, systems/fx/granadas.gd): arma de fábrica siempre, protección con su desgaste que se reinicia en cada vida, lo que se gasta sale de
## la bolsa y nunca del alijo, comprar, y que el humo tape, la aturdidora ciegue y el fuego queme sólo a quien está adentro y no es tu compañero.
##   godot --headless --fixed-fps 60 --path . tests/rapidas.tscn
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const DOT := preload("res://systems/modes/dotacion.gd")
const GRAN := preload("res://systems/fx/granadas.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const O := Vector3(0, 200, 0)
var g
var p
var fallas := 0

func ok(c: bool, t: String) -> void:
	print(("  ok    " if c else "  FALLA ") + t)
	fallas += 0 if c else 1
func _f(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	seed(7)
	preload("res://tests/alijo.gd").perfil()
	Profile.selected.erase("rap")
	_perfil()
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	g.modo = "duelo"
	g.modo_n = 2
	add_child(g)
	await _f(40)
	g.controller.set_physics_process(false)
	g.partida.sin_premio = true
	p = g.player
	_entrada()
	_gasta()
	await _muere()
	_dormido()
	g.partida.set_process(false)
	g.partida.set_physics_process(false)
	var st := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(200, 1, 200)
	st.add_child(c)
	add_child(st)
	st.global_position = O - Vector3(0, 0.5, 0)
	preload("res://systems/audio/c90_pasos.gd").pisos.append([-100.0, -100.0, 100.0, 100.0, O.y])
	await _granadas()
	print("RÁPIDAS: %d FALLAS" % fallas)
	get_tree().quit(1 if fallas else 0)

## Un rival lejos (dormido) también pierde la protección de recién aparecido; y en LOCALIZÁ Y DESTRUÍ un tiro a la cabeza no suma segundos de presa.
func _dormido() -> void:
	var pt = g.partida
	var b = pt.gente.filter(func(x): return x != pt.yo)[0]
	var activo: bool = b.activo
	b.activo = false
	b.a.process_mode = Node.PROCESS_MODE_DISABLED
	b.vivo = true
	b.a.protegido = 1.8
	for _i in 120:
		if not b.activo:
			pt._process(1.0 / 60.0)
			b.activo = false
			b.a.process_mode = Node.PROCESS_MODE_DISABLED
	ok(b.a.protegido <= 0.0, "un rival lejos deja de estar protegido a los 1,8 s (%.2f)" % b.a.protegido)
	b.activo = activo
	pt.presa_s = {}
	var antes: int = b.puntos
	b.puntos += 125
	ok(pt.segundos_presa(b) == 0, "un tiro a la cabeza no suma segundos de presa")
	b.puntos = antes

func _perfil() -> void:
	Profile.owned = []
	Profile.equipped = {"primary": "", "secondary": ""}
	ok(DOT.arma("primary") == "m4a1" and DOT.arma("secondary") == "m1911", "sin ninguna arma propia, el M4A1 y la M1911 de fábrica están igual")
	Profile.owned = ["ak47", "m1911"]
	Profile.equipped = {"primary": "ak47", "secondary": "m1911"}
	ok(DOT.arma("primary") == "ak47", "con armas de la extracción, entra con la tuya")
	Profile.owned.erase("ak47")
	Profile.equipped.primary = ""
	ok(DOT.arma("primary") == "m4a1", "la perdiste en la extracción: acá tampoco está")
	Profile.owned.append("ak47")
	Profile.equipped.primary = "ak47"
	ok(DOT.hay("inj_life") == 100 and DOT.hay("g_frag") == 20, "de bienvenida, 100 jeringas y 20 granadas (%s)" % DOT.bolsa())
	Profile.credits = 5000
	var alijo := str(Profile.supplies)
	ok(DOT.comprar({"inj_life": 20}, 500) and DOT.hay("inj_life") == 120 and Profile.credits == 4500 and str(Profile.supplies) == alijo, "se compran con lo ganado y van a la bolsa, no al alijo")
	var k: Array = DOT.kit(DOT.reglas().kits.filter(func(q): return q.id == "asalto")[0])
	ok(int(k[1]) < int(k[2]) and DOT.comprar(k[0], k[1]) and DOT.hay("g_stun") == 14, "un kit sale menos que suelto (%d en vez de %d)" % [k[1], k[2]])
	Profile.credits = 10
	ok(not DOT.comprar({"inj_life": 20}, 500) and DOT.hay("inj_life") == 130, "sin créditos no se compra")
	var cr: int = Profile.credits
	DOT.bolsa()["ammo:762x39_ap"] = 50
	ok(not DOT.bolsa().has("ammo:762x39_ap") and Profile.credits > cr and Profile.credits - cr < int(DOT.paquete_bala("ak47", "ap")[1]), "las balas de la bolsa vieja vuelven en créditos (%d)" % (Profile.credits - cr))
	# los cargadores: los mismos de la extracción
	for q in ["vest", "belt", "pack", "bolsa", "caja"]:
		for i in Profile.contents.get(q, []).size():
			Profile.contents[q][i] = null
	Profile.selected.erase("pz:ak47")
	MC.vaciar(["arma", "ak47"])
	ok(DOT.a_mano("ak47").size() == 2 and DOT.a_mano("ak47").all(func(e): return int(e.n) == 30 and CARG.tipo(str(e.id)) == "std"), "sin cargadores encima te prestan dos llenos de la común")
	Profile.ammo["762x39_ap"] = 45
	for i in 3:
		MC.sumar(CARG.id_de("ak47", "std"), 0)
		ok(MC.llevar(["alijo", MC.lista().size() - 1], "mano"), "un cargador al chaleco")
	var ls: Array = MC.todos("ak47", CARG.A_MANO)
	MC.meter(ls[0], "ap")
	MC.meter(ls[1], "ap")
	Profile.worn["vest"] = Gear.piece("vest_3")
	Profile.worn["vest"].dur = float(Gear.def("vest_3").dur) * 0.5
	Profile.worn.erase("helmet")
	Profile.gear.append(Gear.piece("helmet_1"))
	Profile.worn["helmet"] = Gear.piece("helmet_1")
	Profile.supplies["inj_life"] = 4

func _entrada() -> void:
	var w: Firearm = p.weapons.primary
	var m := float(Gear.def("vest_3").dur)
	ok(w.id == "ak47" and w.ammo_type == "std" and w.mag == w.mag_cap() and int(w.reserves.get("ap", 0)) == 45 and int(w.reserves.get("std", 0)) == 30, "tres cargadores: 30 y 15 perforantes como los llenaste y el vacío lleno de la común (%s)" % w.reserves)
	ok(is_equal_approx(float(p.armor.vest.dur), m * 0.5), "el chaleco entra a la mitad (%.0f de %.0f)" % [float(p.armor.vest.dur), m])
	ok(str(p.armor.helmet.id) == "helmet_1", "y el casco")
	ok(p.inventory.count("inj_life") == 3 and int(p.grenades.frag) == 2 and int(p.grenades.smoke) == 1, "tres jeringas y sus granadas por vida (%s)" % p.grenades)
	ok(p.get_node_or_null("mochila") == null and str(DOT.vestido().get("pack", "")) == "", "sin mochila")

func _gasta() -> void:
	var j0: int = DOT.hay("inj_life")
	var alijo: int = Profile._stash_have("inj_life")
	p.protegido = 0.0
	p.health = 40.0
	p.inventory.remove("inj_life", 1)
	p.grenades.frag -= 1
	p.weapons.primary.mag -= 10
	var cont := str(Profile.contents)
	DOT.anotar(p)
	ok(DOT.hay("inj_life") == j0 - 1 and DOT.hay("g_frag") == 25 and str(Profile.contents) == cont, "se descuenta sólo lo usado: 1 jeringa y 1 granada; los cargadores no se tocan (%d, %d)" % [DOT.hay("inj_life"), DOT.hay("g_frag")])
	DOT.anotar(p)
	ok(DOT.hay("inj_life") == j0 - 1, "y una sola vez")
	ok(Profile._stash_have("inj_life") == alijo, "las jeringas de la extracción no se tocan (%d)" % alijo)

## Dueño 30/12/2026: «si gasto las 90 que compré, listo, se terminaron: ahí el juego automáticamente me da las estándar».
func _tirar_todas(w: Firearm, tope := 2000) -> Dictionary:
	var o := {}
	while tope > 0:
		DOT.seguir(p)
		if w.mag == 0 and w.reserve > 0:
			var q := mini(w.mag_cap(), w.reserve)
			w.mag += q
			w.reserve -= q
			CARG.recargo(p, w)
		if w.mag <= 0:
			break
		w.mag -= 1
		o[w.ammo_type] = int(o.get(w.ammo_type, 0)) + 1
		tope -= 1
	return o
func _se_acaban() -> void:
	var w: Firearm = p.weapons.primary
	for l in MC.todos("ak47", ["arma"] + CARG.A_MANO):         # todo con perforante: un tambor de 75 y 3 × 30, y 250 sueltas en la mochila
		MC.vaciar(l)
	Profile.ammo["762x39_ap"] = 165
	for l in MC.todos("ak47", ["arma"] + CARG.A_MANO):
		MC.meter(l, "ap")
	Profile.worn["pack"] = Gear.piece("pack_1")
	REJ.al_dia()
	for i in Profile.contents.pack.size():
		Profile.contents.pack[i] = null
	Profile.ammo["762x39_ap"] = 250
	ok(REJ._pasar(Profile.contents, "ammo:762x39_ap", 250, ["pack"]) == 250 and DOT.tengo("ammo:762x39_ap") == 415, "165 perforantes en los cargadores y 250 en la mochila")
	DOT.cargar(p)
	var o := _tirar_todas(w, 50)
	DOT.anotar(p)
	ok(o == {"ap": 50} and DOT.tengo("ammo:762x39_ap") == 365 and DOT.repuesto("ammo:762x39_ap") == 200, "tirás 50 y te quedan 365: salen de la mochila (%s, %d)" % [o, DOT.tengo("ammo:762x39_ap")])
	DOT.cargar(p)
	ok(w.mag == 75 and int(w.reserves.get("ap", 0)) == 90, "otra vida: los cuatro cargadores llenos de las que quedan")
	o = _tirar_todas(w)
	DOT.anotar(p)
	ok(int(o.get("ap", 0)) == 365 and int(o.get("std", 0)) >= 90 and DOT.tengo("ammo:762x39_ap") == 0, "sin morir: se tiran las 365 de corrido y después sigue solo con la estándar (%s)" % o)
	DOT.cargar(p)
	ok(w.ammo_type == "std" and w.mag == 75 and int(w.reserves.get("std", 0)) == 90 and int(w.reserves.get("ap", 0)) == 0, "y en la vida siguiente, los cuatro cargadores con estándar gratis (%s)" % w.reserves)
	Profile.worn.erase("pack")
	REJ.al_dia()
	Profile.ammo["762x39_ap"] = 45                            # como antes, para lo que sigue
	var ls: Array = MC.todos("ak47", CARG.A_MANO)
	MC.meter(ls[0], "ap")
	MC.meter(ls[1], "ap")
	DOT.cargar(p)

func _muere() -> void:
	p.armor.vest.dur = 1.0
	p.armor.helmet.dur = 0.0
	p.take_damage({"damage": 900.0, "type": "bullet", "zone": "head", "bone": "mixamorig_Head", "point": p.global_position, "dir": Vector3.FORWARD, "shooter": g.partida.gente[1].a})
	ok(p.is_dead(), "te bajan")
	g.volver_jugador()
	p = g.player
	var m := float(Gear.def("vest_3").dur)
	ok(is_equal_approx(float(p.armor.vest.dur), m * 0.5) and float(p.armor.helmet.dur) > 1.0, "al volver, el chaleco otra vez a la mitad y el casco como lo tenías")
	ok(is_equal_approx(float(Profile.worn.vest.dur), m * 0.5) and Profile.gear.any(func(q): return str(q.id) == "helmet_1"), "y en la extracción siguen igual que antes")
	ok(p.inventory.count("inj_life") == 3 and int(p.grenades.frag) == 2 and p.weapons.primary.mag == p.weapons.primary.mag_cap() and int(p.weapons.primary.reserves.get("ap", 0)) == 45 and int(p.weapons.primary.reserves.get("std", 0)) == 30, "con lo que te queda en la bolsa y los mismos cargadores (no tiraste ninguna perforante)")
	_se_acaban()
	DOT.bolsa()["inj_life"] = 0
	DOT.bolsa()["g_frag"] = 0
	DOT.cargar(p)
	ok(p.inventory.count("inj_life") == 0 and int(p.grenades.frag) == 0 and p.weapons.primary.reserve == 30 and int(p.weapons.primary.reserves.get("ap", 0)) == 45, "con la bolsa vacía: sin jeringas ni granadas, pero con tus cargadores")
	DOT.cargar(p, false)
	ok(p.inventory.count("inj_life") == 3 and not p.has_meta("rap"), "en práctica es gratis")
	await _f(2)

class Falsa extends Node3D:
	var fuse := 1.0
func _tirar(k: String, d: Vector3, por) -> void:
	var f := Falsa.new()
	add_child(f)
	f.global_position = d
	GRAN.armar(f, k, por)

func _granadas() -> void:
	var gente: Array = g.partida.gente
	var yo = gente.filter(func(b): return b.a == p)[0]
	var comp = gente.filter(func(b): return b.a != p and b.a.team == p.team)[0]
	var riv = gente.filter(func(b): return b.a.team != p.team)[0]
	var otro = gente.filter(func(b): return b.a.team != p.team)[1]
	p.protegido = 0.0
	yo.vivo = true                                             # (la partida está quieta: volvió a mano)
	for b in [comp, riv, otro]:
		b.vivo = true
		b.a.revivir(b.a.global_position)
		b.a.protegido = 0.0
		b.a.health = b.a.max_health
	var poner := func(a, d: Vector3, mira: Vector2) -> void:
		a.global_position = O + d
		a.velocity = Vector3.ZERO
		a._vcae = 0.0
		a.inp = ActorInput.new()
		a.health = a.max_health
		a.aim_dir = mira
		a.reset_physics_interpolation()
	poner.call(p, Vector3(0, 0, 0), Vector2(1, 0))
	poner.call(riv.a, Vector3(9, 0, 0), Vector2(-1, 0))
	poner.call(comp.a, Vector3(-20, 0, 0), Vector2(1, 0))
	poner.call(otro.a, Vector3(40, 0, 0), Vector2(1, 0))
	await _f(4)
	riv._ver(0.1)
	ok(riv.ve and riv.blanco == yo, "sin humo, el rival te ve a 9 m")
	_tirar("smoke", O + Vector3(4.5, 0.1, 0), p)
	await _f(60 * 3)
	riv._ver(0.1)
	ok(not riv.ve, "con el humo en el medio, no")
	ok(GRAN.tapa(O + Vector3(0, 1.5, 0), O + Vector3(9, 1.2, 0)) and not GRAN.tapa(O + Vector3(0, 1.5, 6), O + Vector3(9, 1.2, 6)), "tapa donde está la nube y no seis metros al costado")
	await _f(60 * 13)
	riv._ver(0.1)
	ok(riv.ve and not GRAN.tapa(O + Vector3(0, 1.5, 0), O + Vector3(9, 1.2, 0)), "cuando se va, te vuelve a ver")
	poner.call(comp.a, Vector3(6, 0, 2), Vector2(1, 0))
	comp.a.stunned = 0.0
	riv.a.stunned = 0.0
	otro.a.stunned = 0.0
	_tirar("stun", O + Vector3(6, 0.1, 0), p)
	await _f(130)
	ok(riv.a.stunned > GRAN.CIEGO and comp.a.stunned <= 0.0 and otro.a.stunned <= 0.0, "la aturdidora: al rival que la mira %.1f s, al compañero nada, al de lejos nada" % riv.a.stunned)
	riv._ver(0.1)
	ok(not riv.ve, "aturdido no ve")
	riv.a.stunned = 0.0
	p.stunned = 0.0
	poner.call(riv.a, Vector3(6, 0, 0), Vector2(-1, 0))
	poner.call(comp.a, Vector3(6, 0, 1.2), Vector2(-1, 0))
	poner.call(otro.a, Vector3(6, 0, 5.5), Vector2(-1, 0))                       # misma X, otra Z: con la de antes se quemaba igual
	var v0: Array = [riv.a.health, comp.a.health, otro.a.health]
	_tirar("incendiary", O + Vector3(6, 0.05, 0), p)
	await _f(60 * 5)
	print("  vida: rival %.0f → %.0f · compañero %.0f → %.0f · a 5,5 m %.0f → %.0f" % [v0[0], riv.a.health, v0[1], comp.a.health, v0[2], otro.a.health])
	ok(riv.a.health < v0[0] - 5.0, "el fuego quema al que está adentro")
	ok(comp.a.health == v0[1] and comp.a.global_position.distance_to(riv.a.global_position) < 1.5, "al compañero que está al lado, no")
	ok(otro.a.health == v0[2] and absf(otro.a.global_position.y - O.y) < 0.1, "ni al que está a 5,5 m al costado")
	var s: Vector3 = GRAN.salir(O + Vector3(6.5, 0, 0))
	ok(s != Vector3.INF and s.distance_to(O + Vector3(6, 0, 0)) > GRAN.FUEGO_R, "y el rival sabe para dónde salir")
	await _f(60 * 7)
	ok(GRAN.fuegos.is_empty(), "se apaga solo")
	# la placa se la frena: el que sabe deja de tirarle al pecho
	riv.destreza(9)
	riv.blanco = comp
	riv.ve = true
	riv._adonde()
	ok(riv._parte == 0 and riv.se_aviva < 6, "de entrada apunta al pecho")
	comp.a.protegido = 0.0
	comp.a.health = comp.a.max_health
	comp.a.armor["vest"] = Gear.piece("vest_6")
	poner.call(comp.a, Vector3(9, 0, 0), Vector2(-1, 0))
	await _f(3)
	for i in riv.se_aviva:
		var pe: Vector3 = comp.pecho()
		comp.a.take_damage({"damage": 28.0, "type": "bullet", "zone": "torso", "bone": "mixamorig_Spine2", "point": pe, "dir": Vector3.RIGHT, "normal": Vector3.LEFT, "distance": 9.0, "shooter": riv.a, "pellets": 1})
	riv._adonde()
	ok(int(riv.a.get_meta("frenadas", 0)) >= riv.se_aviva and riv._parte > 0, "%d tiros frenados y cambia: ahora a %s" % [int(riv.a.get_meta("frenadas", 0)), ["", "las piernas", "la cara"][riv._parte]])
	ok(comp.a.health > comp.a.max_health * 0.7 and comp.a.armor.vest.df < 190.0, "al de las placas le dolió y se le gastó: vida %.0f, placa %.0f" % [comp.a.health, comp.a.armor.vest.df])
	riv.destreza(1)
	ok(riv.se_aviva == 99, "el que recién empieza no se da cuenta")
