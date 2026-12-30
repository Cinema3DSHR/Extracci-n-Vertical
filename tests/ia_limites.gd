extends Node
## QUÉ SABE DE MÁS (y qué no registra) un rival de extracción: ocho situaciones chicas y siempre iguales. Es la línea de base de la evolución de la IA
## (docs/IA_DIAGNOSTICO_FASE0.md): hoy no falla nada, sólo dice cómo está. Cada fase tiene que dar vuelta las suyas.
##   godot --headless --path . --fixed-fps 30 tests/ia_limites.tscn [-- <semilla>]
const GameS := preload("res://systems/core/c90_game.gd")
const RIESGO := preload("res://systems/ai/riesgo.gd")
var g
var p
var b                                    ## el rival que se mira
var c                                    ## su compañero
var si := 0

func dice(fase: int, mal: bool, que: String, dato := "") -> void:
	si += int(mal)
	print("%s  fase %d · %s%s" % ["PENDIENTE" if mal else "YA ESTÁ  ", fase, que, "  [%s]" % dato if dato != "" else ""])

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var sem := int(a[0]) if a.size() > 0 else 7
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
	var l: Array = p.gente.filter(func(x): return x != p.yo)
	for x in l:
		p._afuera(x)
		x.a.max_health = 1e5
		x.a.health = 1e5
	b = l[0]
	c = l[1]
	var esc = preload("res://systems/ai/escuadra.gd").new(p, "tactico")
	esc.l = [b, c]
	for x in [b, c]:
		x.esc = esc
		x.eq = 90
		x.a.team = 90
	for k in b.q:
		b.q[k] = 0.5
	p.yo.a.max_health = 1e6
	p.yo.a.health = 1e6
	await _golpe()
	_riesgo()
	_huida()
	_aviso()
	_ruido_nuevo()
	_memoria()
	_mueble()
	_ritmo()
	print("IA_LIMITES %d pendientes de 8" % si)
	get_tree().quit()

func _parar(x, donde: Vector3) -> void:
	p._poner(x, donde)
	x.activo = true
	x.plan = {}
	x._decide_t = 0.0

func _sitio(d: float) -> Vector3:
	return p.nav.azar_cerca(p.yo.pos(), d)

## Le pegan de atrás, sin ruido que llegue: ¿se entera de que lo están tirando?
func _golpe() -> void:
	_parar(b, _sitio(6.0))
	b.alerta = 0.0
	b._oido = null
	b.a.take_damage({"damage": 20.0, "type": "bullet", "zone": "torso", "bone": "mixamorig_Spine1", "point": b.pecho(), "dir": Vector3.FORWARD, "shooter": p.yo.a, "force": 1.0, "distance": 30.0})
	await get_tree().physics_frame
	dice(1, b.alerta <= 0.0 and b._oido == null, "recibir un tiro no le deja ningún recuerdo: ni alerta, ni de dónde vino", "vida %.0f de %.0f, alerta %.1f" % [b.a.health, b.a.max_health, b.alerta])

## No lo ve hace cinco segundos: ¿la cuenta del riesgo cambia si el otro, sin que nadie lo vea, se da vuelta?
func _riesgo() -> void:
	var de := b.pos() as Vector3
	b.blanco = p.yo
	b.ve = false
	b.perdido_t = 5.0
	b.ult = p.yo.pos()
	var era: Vector3 = p.yo.a.global_position
	var mira: Vector2 = p.yo.a.aim_dir
	p.yo.a.global_position = de + Vector3(8, 0, 0)
	p.yo.a.aim_dir = Vector2.LEFT
	var x := RIESGO.chance(b, p.yo)
	p.yo.a.aim_dir = Vector2.RIGHT
	var y := RIESGO.chance(b, p.yo)
	p.yo.a.global_position = era
	p.yo.a.aim_dir = mira
	dice(1, absf(x - y) > 0.005, "mide el riesgo con el lugar y la mirada reales del que ya no ve", "chance de ganar %.2f si el otro mira para acá y %.2f si se da vuelta, sin verlo" % [x, y])

## Lo perdió y recién 0,7 s después decide: ¿mira hacia dónde va el otro en ese momento?
func _huida() -> void:
	_parar(b, _sitio(6.0))
	b.blanco = p.yo
	b.ve = false
	b.perdido_t = 1.0
	b._reac_hecha = false
	b._mide_t = 1e9
	b._animo = "aprieta"
	b.gran = 0
	b.ult = p.yo.pos()
	p.yo.a.velocity = Vector3(0, 0, 4)
	b._peleando(false)
	dice(4, b._huia.is_equal_approx(Vector3(0, 0, 4)), "sabe para dónde corre el que ya no ve (lee su velocidad)", str(b._huia))
	p.yo.a.velocity = Vector3.ZERO

## Uno lo ve: ¿qué le llega al compañero?
func _aviso() -> void:
	_parar(b, _sitio(5.0))
	_parar(c, p.nav.al_lado(b.pos(), 3.0))
	b.esc._contacto_t = -99.0
	b.visto_t = 1.0
	b.blanco = p.yo
	b.ve = true
	b.esc.contacto(b, p.yo)
	var exacto: bool = c._oido != null and (c._oido as Vector3).distance_to(p.yo.pos()) < 0.05
	dice(2, exacto, "al compañero le llega el lugar exacto, en el acto, sin saber quién lo dijo ni cuándo", "error %.2f m, blanco puesto: %s" % [(c._oido as Vector3).distance_to(p.yo.pos()) if c._oido != null else -1.0, c.blanco == p.yo])
	b.ve = false

## Oye algo lejos, decide, y al segundo oye un tiro al lado.
func _ruido_nuevo() -> void:
	var ignora := 0
	for i in 40:
		_parar(b, _sitio(5.0))
		p.transcurrido += 60.0
		b.oir_de(b.pos() + Vector3(12, 0, 0), 14.0, null)
		var antes: Dictionary = b.plan.duplicate()
		var hasta: float = b._decide_t
		p.transcurrido += 1.0
		b.oir_de(b.pos() + Vector3(2, 0, 0), 60.0, p.yo.a)
		ignora += int(b.plan == antes and b._decide_t == hasta)
	dice(3, ignora > 0, "después de decidir por un ruido, no vuelve a decidir por otro más grave durante 6 a 12 s", "%d de 40 veces" % ignora)

## Dos cosas que recordar a la vez: tienen que quedar las dos, cada una en su lugar, con su hora, de dónde salió y cuánto la cree.
func _memoria() -> void:
	_parar(b, _sitio(5.0))
	b._decide_t = 1e9
	var uno: Vector3 = b.pos() + Vector3(10, 0, 0)
	var dos: Vector3 = b.pos() - Vector3(10, 0, 0)
	b.oir_de(uno, 60.0, null)
	b.oir_de(dos, 60.0, null)
	var hay := [false, false]
	if "mem" in b:
		for i in b.mem.CABEN:
			if b.mem.tipo[i] != 0 and b.mem.fuente[i] == b.mem.OIDO and is_equal_approx(b.mem.hora[i], p.transcurrido) and b.mem.confianza(i, p.transcurrido) > 0.3:
				for k in 2:
					hay[k] = hay[k] or b.mem.lugar[i].distance_to([uno, dos][k]) < 2.0
	dice(1, not (hay[0] and hay[1]), "recuerda un solo ruido: el segundo borra el primero, sin hora, fuente ni confianza")

## Otro vació un cajón en la otra punta del piso: ¿lo sabe sin haber ido?
func _mueble() -> void:
	_parar(b, _sitio(5.0))
	var k: int = b.piso()
	seed(5)
	var x = b._elegir_mueble(k)
	if x == null:
		dice(3, false, "sin muebles para probar")
		return
	x.hecho = true
	seed(5)
	dice(3, b._elegir_mueble(k) != x, "sabe qué muebles vaciaron otros sin haberlos mirado", "%s a %.0f m" % [x.t, b.pos().distance_to(x.p)])
	x.hecho = false

## El director manda un grupo a alguna parte: ¿tiene algo que ver con dónde estás vos?
func _ritmo() -> void:
	var r = p.director
	var l := []
	b.meta = 999999
	b.q.caza = 1.0
	b.a.health = b.a.max_health
	for i in 60:
		p.gente = [p.yo, b]
		_parar(b, _sitio(9.0))
		b.plan = {}
		r._va = {}
		r._t = 0.0
		r._calma = -300.0
		r.tic(0.01)
		if b._oido != null and r.act.has(b.eq):
			l.append((r.act[b.eq].p as Vector3).distance_to(p.yo.pos()))
	l.sort()
	if l.is_empty():
		print("SIN DATO   fase 6 · el director no mandó a nadie")
		return
	dice(6, l[l.size() / 2] < 8.0, "el director le pasa tu lugar real con un error chico", "la mitad de las veces, a menos de %.1f m; la peor, %.1f m (%d avisos)" % [l[l.size() / 2], l[-1], l.size()])
