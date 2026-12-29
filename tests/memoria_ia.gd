extends Node
## LA MEMORIA DE LOS RIVALES (evolución de la IA, fase 1): pruebas A a H de la orden. Lo que se comprueba de fondo es que un rival decida igual con la misma información,
## esté donde esté de verdad el que ya no ve.
##   godot --headless --path . --fixed-fps 60 tests/memoria_ia.tscn [-- <semilla>]
const GameS := preload("res://systems/core/c90_game.gd")
const RIESGO := preload("res://systems/ai/riesgo.gd")
const RIV := preload("res://systems/ai/rivales.gd")
const MEM := preload("res://systems/ai/memoria.gd")
var g
var p
var b
var yo
var otros := []
var mal := 0
var bien := 0
var sem := 7

func ok(si: bool, que: String, dato := "") -> void:
	bien += int(si)
	mal += int(not si)
	print("  %s %s%s" % ["ok   " if si else "FALLA", que, "  [%s]" % dato if dato != "" else ""])

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	sem = int(a[0]) if a.size() > 0 else 7
	seed(sem)
	g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "4:%d" % sem
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	p.sin_premio = true
	g.controller.set_physics_process(false)
	for i in 20:
		await get_tree().process_frame
	p.set_process(false)
	p.set_physics_process(false)
	yo = p.yo
	otros = p.gente.filter(func(x): return x != yo)
	for x in otros:
		p._afuera(x)
		x.a.max_health = 1e5
		x.a.health = 1e5
	b = otros[0]
	b.esc = preload("res://systems/ai/escuadra.gd").new(p, "solo")
	b.esc.l = [b]
	b.eq = 90
	b.a.team = 90
	b.meta = 999999
	yo.a.max_health = 1e6
	yo.a.health = 1e6
	_rasgos("tactico")
	_pierde_contacto()
	_cambia_de_rumbo()
	_muere_sin_verlo()
	_varios_ruidos()
	await _un_tiro()
	_confianza()
	_limite()
	await _personalidades()
	await _interrumpe()
	print("MEMORIA_IA %d bien, %d fallas" % [bien, mal])
	get_tree().quit(int(mal > 0))

func _rasgos(cual: String) -> void:
	for k in ["caza", "codicia", "sigilo", "huye", "granada", "espera"]:
		b.q[k] = RIV.PERSO[cual][k]
	b.perso = cual

func _en(donde: Vector3) -> void:
	p._poner(b, donde)
	b.activo = true
	b.plan = {}
	b._decide_t = 0.0
	b._ojimetro = 0.0
	b.gran = 0
	b.humo = 0
	b.meds = 0

## b mira a yo desde `d` metros, con la vista libre, y lo ve de verdad (_ver, no a mano).
func _se_ven(v := Vector3.ZERO) -> bool:
	for i in 200:
		var w: Vector3 = p.nav.azar_cerca(yo.pos(), 9.0)
		if absf(w.y - yo.pos().y) > 0.5 or w.distance_to(yo.pos()) < 3.0 or not p.torre.linea(w + Vector3(0, 1.4, 0), yo.pecho()):
			continue
		_en(w)
		var d: Vector3 = yo.pos() - w
		b.a.aim_dir = Vector2(d.x, -d.z).normalized()
		yo.a.aim_dir = -b.a.aim_dir
		yo.a.velocity = v
		yo.a.linterna = true
		for _i in 3:
			b._ver(0.2)
		if b.ve and b.blanco == yo:
			return true
	return false

var _lugar: Vector3
func _esconde(k: int) -> void:
	yo.a.global_position = [Vector3(0, -300, 0), Vector3(80, -300, 40), Vector3(-60, -250, 90)][k]
	yo.a.velocity = [Vector3(5, 0, 0), Vector3(0, 0, -5), Vector3.ZERO][k]
	yo.a.aim_dir = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP][k]

## Lo mismo tres veces, con la misma suerte y el jugador escondido en tres lugares distintos: qué decidió cada vez.
func _tres(pasos: int, antes: Callable) -> Array:
	var r := []
	var w: Vector3 = b.pos()
	var mira: Vector2 = b.a.aim_dir
	var v: Vector3 = yo.a.velocity
	var t: float = p.transcurrido
	for k in [0, 0, 1, 2]:                                             # la primera no cuenta: es la que llena los cachés de cuartos y caminos
		p.transcurrido = t
		yo.a.global_position = _lugar
		yo.a.velocity = v
		_en(w)
		b.a.aim_dir = mira
		yo.a.aim_dir = -mira
		b._ir_t = 0.0                                                 # el reloj vuelve atrás: que no quede nada de la vuelta anterior
		b._huia = Vector3.ZERO
		b.a.weapon().mag = b.a.weapon().mag_cap()
		seed(sem * 100 + 5)
		for _i in 8:
			b._ver(0.2)
		b._medir()
		_esconde(k)
		antes.call()
		var x := []
		for _i in pasos:
			p.transcurrido += 0.2
			b._pensar(0.2)
			x.append([b.plan.get("t", ""), (b.plan.get("pos", Vector3.ZERO) as Vector3).snapped(Vector3.ONE * 0.01), b._destino.snapped(Vector3.ONE * 0.01), b._huia.snapped(Vector3.ONE * 0.01), b._animo, b._oido])
		r.append(str(x))
	yo.a.global_position = _lugar
	return r.slice(1)

func _pierde_contacto() -> void:
	print("A · perder contacto (D1)")
	_lugar = yo.pos()
	ok(_se_ven(), "lo ve de verdad")
	var k: int = b.mem.de(yo.a.get_instance_id())
	ok(k >= 0 and b.mem.tipo[k] == MEM.ENEMIGO_VISTO and b.mem.fuente[k] == MEM.VISTA, "mientras lo mira, es seguro")
	_esconde(0)
	p.transcurrido += 0.2
	b._ver(0.2)
	ok(not b.ve and b.mem.tipo[k] == MEM.ULTIMA_POSICION and b.mem.lugar[k].distance_to(_lugar) < 0.01 and b.ult.distance_to(_lugar) < 0.01, "al perderlo queda el último lugar visto")
	var l := []
	var chapa: Dictionary = yo.a.armor
	for i in 3:
		_esconde(i)
		yo.a.armor = {} if i != 1 else {"vest": Gear.piece("vest_4"), "helmet": Gear.piece("helmet_3")}
		l.append(RIESGO.chance(b, yo))
	yo.a.armor = chapa
	ok(is_equal_approx(l[0], l[1]) and is_equal_approx(l[1], l[2]), "el riesgo no cambia aunque el otro se mueva, se dé vuelta o se ponga placas", "%.3f %.3f %.3f" % l)
	yo.a.global_position = _lugar

## Si no dieron igual, en qué pensamiento se separaron.
func _cuenta(r: Array) -> void:
	for k in [1, 2]:
		var x: PackedStringArray = r[0].split("], [")
		var y: PackedStringArray = r[k].split("], [")
		for j in mini(x.size(), y.size()):
			if x[j] != y[j]:
				print("     distinto en el pensamiento %d: %s\n                                %s" % [j, x[j], y[j]])
				break

func _cambia_de_rumbo() -> void:
	print("B · cambia de dirección escondido (D2)")
	var iguales := 0
	var con_plan := 0
	var rumbo := true
	for i in 12:
		if not _se_ven(Vector3(2.0, 0, 1.0)):
			continue
		var r := _tres(12, func(): pass)
		iguales += int(r[0] == r[1] and r[1] == r[2])
		_cuenta(r)
		rumbo = rumbo and b._huia.distance_to(Vector3(2, 0, 1)) < 0.05 or b._huye_t > 0.0
		con_plan += 1
		sem += 1
	ok(con_plan >= 8 and iguales == con_plan, "decide exactamente lo mismo esté donde esté de verdad", "%d de %d situaciones, 12 pensamientos cada una" % [iguales, con_plan])
	ok(rumbo, "recuerda para dónde iba cuando lo vio, no para dónde va")
	var cubre := 0
	var n := 0
	for i in 8:
		if not _se_ven():
			continue
		var r := _tres(2, func(): b.a.weapon().mag = 0)
		n += 1
		cubre += int(r[0] == r[1] and r[1] == r[2])
		_cuenta(r)
	ok(n >= 5 and cubre == n, "sin balas se cubre de donde lo recuerda", "%d de %d" % [cubre, n])
	yo.a.velocity = Vector3.ZERO

func _muere_sin_verlo() -> void:
	ok(_se_ven(), "(lo ve otra vez)")
	_esconde(0)
	b._ver(0.2)
	yo.vivo = false
	p.transcurrido += 1.0
	b._ver(0.2)
	ok(b.blanco == yo, "si cae donde no lo ve, no se entera")
	yo.vivo = true
	yo.a.global_position = _lugar

func _sitio() -> Vector3:
	return p.nav.azar_cerca(yo.pos(), 9.0)

func _varios_ruidos() -> void:
	print("C · varios ruidos (D6)")
	yo.a.global_position = Vector3(0, -300, 0)
	_en(p.nav.azar_cerca(_lugar, 5.0))
	b._decide_t = 1e9
	b._urge_t = 1e9
	var tiro: Vector3 = b.pos() + Vector3(4, 0, 0)
	b.oir_de(tiro, 60.0, yo.a)
	for i in 12:
		p.transcurrido += 0.5
		b.oir_de(b.pos() + Vector3(-9, 0, 0).rotated(Vector3.UP, i * 0.5), 12.0, null)
	var i: int = b.mem.pista(p.transcurrido, b.pos())
	ok(i >= 0 and b.mem.tipo[i] == MEM.DISPARO and b.mem.lugar[i].distance_to(tiro) < 2.0, "doce ruidos después sigue pesando más el tiro de al lado")
	ok(b._oido.distance_to(tiro) < 2.0, "y mira hacia ahí")
	ok(b.mem.cuantos(p.transcurrido) >= 4, "guarda varios a la vez", "%d" % b.mem.cuantos(p.transcurrido))
	b.mem.revisado(tiro, p.transcurrido)
	i = b.mem.pista(p.transcurrido, b.pos())
	ok(i >= 0 and b.mem.lugar[i].distance_to(tiro) > 3.0 and b.mem.vacio(tiro, p.transcurrido) > 0.8, "si fue y no había nadie, pasa a la pista que sigue")
	var hizo := {}
	for k in 40:
		_en(b.pos())
		p.transcurrido += 20.0
		b._decide_t = p.transcurrido + 12.0                           # recién decidió algo
		b.oir_de(b.pos() + Vector3(3, 0, 0), 60.0, yo.a)
		var h := str(b.plan.get("t", "sigue"))
		hizo[h] = int(hizo.get(h, 0)) + 1
	ok(int(hizo.get("sigue", 0)) < 30 and not hizo.has("ver"), "un tiro al lado corta la espera, para cuidarse y no para ir corriendo", str(hizo))

func _tiro(de: Vector3, placa := false) -> void:
	b.a.armor = {"vest": Gear.piece("vest_4")} if placa else {}
	b.a.take_damage({"damage": 20.0, "type": "bullet", "zone": "torso", "bone": "mixamorig_Spine1", "point": b.pecho(), "dir": (b.pos() - de).normalized(), "shooter": yo.a, "force": 1.0, "distance": 30.0})

func _un_tiro() -> void:
	print("D · le pegan y no sabe de dónde (D8)")
	yo.a.global_position = Vector3(0, -300, 0)
	for placa in [false, true]:
		_en(p.nav.azar_cerca(_lugar, 5.0))
		await get_tree().physics_frame
		b.alerta = 0.0
		_tiro(b.pos() + Vector3(25, 0, 0), placa)
		var i: int = b.mem.pista(p.transcurrido, b.pos())
		ok(b.alerta > 5.0 and i >= 0 and b.mem.tipo[i] == MEM.AMENAZA and b.mem.fuente[i] == MEM.GOLPE and b.mem.quien[i] == 0 and b.blanco == null,
			"queda alerta y no inventa quién fue" + (", aunque lo frenó la placa" if placa else ""), "freno %s" % b.a.last_hit_info.get("freno", "—"))
	var w: Vector3 = b.pos()
	var l := []
	for d in [5.0, 60.0]:
		_en(w)
		seed(3)
		p.transcurrido += 5.0
		b.recibio({"type": "bullet", "dir": Vector3.LEFT, "distance": d, "shooter": yo.a})
		l.append(b._golpe_a)
	ok(l[0].distance_to(l[1]) < 0.01, "cree lo mismo si le tiraron de 5 m o de 60 m: sólo siente el lado")
	var peor := 0.0
	for i in 60:
		_en(w)
		p.transcurrido += 5.0
		_tiro(w + Vector3(25, 0, 0))
		peor = maxf(peor, absf(rad_to_deg((b._golpe_a - w).signed_angle_to(Vector3.RIGHT, Vector3.UP))))
	ok(peor > 5.0 and peor < 50.0, "le erra un poco al lado", "hasta %.0f grados" % peor)
	_en(w)
	p.transcurrido += 5.0
	seed(3)
	b.herido_lejos(1.0, yo)
	ok(b._oido != null and b._oido.distance_to(yo.pos()) > 50.0 and b.alerta > 5.0, "simulado: igual, sin el lugar exacto")

func _confianza() -> void:
	print("E · la confianza baja con el tiempo")
	var x = MEM.new()
	var i: int = x.anotar(MEM.MOVIMIENTO, Vector3.ZERO, 0.8, MEM.OIDO, 100.0, Vector3.ZERO)
	var tau: float = MEM.TAU[MEM.MOVIMIENTO]
	ok(is_equal_approx(x.confianza(i, 100.0), 0.8) and absf(x.confianza(i, 100.0 + tau) - 0.8 / exp(1.0)) < 0.001, "0,80 recién oído; a los %d s, %.2f" % [tau, x.confianza(i, 100.0 + tau)])
	for _i in 500:
		x.confianza(i, 110.0)
		x.pista(110.0, Vector3.ZERO)
	ok(is_equal_approx(x.c0[i], 0.8) and is_equal_approx(x.confianza(i, 110.0), 0.8 * exp(-10.0 / tau)), "preguntarla 500 veces no la gasta")
	var k: int = x.viendo(5, Vector3.ZERO, Vector3.ZERO, false, 100.0)
	x.perdio()
	ok(x.sigue(k, 109.0) < x.confianza(k, 109.0) * 0.7, "a los 9 s se acuerda del lugar (%.2f) pero ya duda de que siga ahí (%.2f)" % [x.confianza(k, 109.0), x.sigue(k, 109.0)])
	ok(x.pista(100.0 + 300.0, Vector3.ZERO) == -1 and x.cuantos(400.0) == 0, "a los cinco minutos no le queda nada")

func _limite() -> void:
	print("F · el tope")
	var x = MEM.new()
	x.anotar(MEM.DISPARO, Vector3(3, 0, 0), 0.9, MEM.OIDO, 0.0, Vector3.ZERO)
	x.viendo(77, Vector3(6, 0, 0), Vector3.ZERO, true, 0.0)
	x.perdio()
	for i in 60:
		x.anotar(MEM.RUIDO, Vector3(20 + i * 5.0, 0, 0), 0.4, MEM.OIDO, i * 0.05, Vector3.ZERO)
	ok(x.tipo.size() == MEM.CABEN and x.lugar.size() == MEM.CABEN and x.arma.size() == MEM.CABEN and x.cuantos(3.0) == MEM.CABEN, "60 ruidos: nunca más de %d recuerdos" % MEM.CABEN)
	ok(x.tipo.has(MEM.DISPARO) and x.de(77) >= 0, "el tiro cercano y el que vio no se borran por ruidos lejanos")
	var k: int = x.anotar(MEM.AMENAZA, Vector3(1, 0, 0), 0.75, MEM.GOLPE, 3.0, Vector3.ZERO)
	ok(k >= 0 and x.tipo.has(MEM.DISPARO) and x.de(77) >= 0, "algo grave entra y sale lo que menos importa")
	k = x.anotar(MEM.RUIDO, Vector3(400, 0, 0), 0.3, MEM.OIDO, 3.0, Vector3.ZERO)
	ok(k == -1, "algo sin importancia no entra si está lleno")

func _personalidades() -> void:
	print("G · las ocho personalidades")
	yo.a.global_position = Vector3(0, -300, 0)
	var w: Vector3 = p.nav.azar_cerca(_lugar, 4.0)
	var seva := {}
	var sigue := {}
	var ret := {}
	for k in RIV.PERSO:
		_rasgos(k)
		var n := 0
		var s := 0
		for i in 60:
			_en(w)
			p.transcurrido += 20.0
			_tiro(w + Vector3(12, 0, 0))
			b._pensar(0.2)
			n += int(b.plan.get("t", "") == "sale")
			_en(w)
			b.mem.anotar(MEM.RUIDO, w + Vector3(6, 0, 0), 0.42, MEM.OIDO, p.transcurrido, w)
			b.plan = {}
			b._otra_pista()
			s += int(b.plan.get("t", "") == "ver")
		seva[k] = n / 60.0
		sigue[k] = s / 60.0
		ret[k] = b.mem.tenaz
		print("     %-11s bajo fuego se va %3d %% (si no, se cubre) · sigue una pista floja %3d %% · retiene ×%.2f" % [k, seva[k] * 100, sigue[k] * 100, ret[k]])
		await get_tree().process_frame
	ok(seva.saqueador > seva.agresivo + 0.15 and seva.prudente > seva.agresivo + 0.15, "el saqueador y el prudente se van más que el agresivo")
	ok(sigue.agresivo > sigue.saqueador + 0.3, "el agresivo va detrás de una pista floja y el saqueador no")
	ok(ret.values().max() <= 1.2 and ret.values().min() >= 0.85 and ret.emboscador > ret.corredor, "retienen distinto, sin pasar de ±20 %")
	_rasgos("tactico")

## Con la partida andando de verdad: cuánto tarda en dejar lo que hacía.
func _interrumpe() -> void:
	print("H · interrupciones")
	yo.a.global_position = _lugar
	var lejos: Vector3 = p.torre.boca(3, 0)
	for caso in ["saqueando", "caminando", "investigando", "esperando", "cambiando de cuarto", "saqueando, simulado"]:
		var peor := 0.0
		var hizo := {}
		for v in 5:
			yo.a.global_position = lejos if caso.ends_with("simulado") or v % 2 == 0 else _lugar
			_en(p.nav.azar_cerca(yo.pos(), 6.0))
			for i in 60:
				if not p.torre.linea(b.ojo(), yo.pecho()) and b.pos().distance_to(yo.pos()) > 2.0:
					break
				_en(p.nav.azar_cerca(yo.pos(), 9.0))
			var de: Vector3 = b.pos() + (b.pos() - yo.pos()).normalized() * 20.0
			p.transcurrido += 20.0
			b._decide_t = p.transcurrido + 12.0                      # recién decidió algo: no tiene que importar
			b._urge_t = p.transcurrido + 12.0
			var lej: Vector3 = p.nav.azar_cerca(b.pos(), 9.0)
			b.plan = {"saqueando": {"t": "mueble", "pos": b.pos(), "c": {"hecho": false, "items": [], "t": "x"}}, "caminando": {"t": "subir", "k": 2, "pos": p.nav.azar_cerca(lejos, 4.0), "a_pie": true},
				"investigando": {"t": "ver", "pos": lej}, "esperando": {"t": "acecho", "pos": b.pos(), "hasta": 1e9}, "cambiando de cuarto": b._otra_sala(b.piso())}.get(caso.get_slice(",", 0))
			if caso.begins_with("saqueando"):
				b._ponerse(8.0, "revisa", b.pos() + Vector3(1, 0, 0), func(): pass)
			var era: Dictionary = b.plan
			p.set_process(true)
			p.set_physics_process(true)
			if caso.ends_with("simulado"):
				b.activo = false
				b.herido_lejos(1.0, yo)
			else:
				_tiro(de)
			var t0: float = p.transcurrido
			while is_same(b.plan, era) and not b.ve and p.transcurrido - t0 < 3.0:
				await get_tree().process_frame
			peor = maxf(peor, p.transcurrido - t0)
			var h := "lo vio" if b.ve else str(b.plan.get("t", "nada"))
			hizo[h] = int(hizo.get(h, 0)) + 1
			p.set_process(false)
			p.set_physics_process(false)
			if b._ocup > 0.0:
				peor = 9.0
		ok(peor < 0.6, caso, "lo deja en %.2f s como mucho; después %s" % [peor, hizo])
