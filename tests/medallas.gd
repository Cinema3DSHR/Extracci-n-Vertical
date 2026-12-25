extends Node
## MEDALLAS de las partidas rápidas (systems/modes/medallas.gd): qué medalla da cada baja, la tanda, la racha, la venganza, el colateral y el tiro a través de una pared con balas
## de verdad, lo que llega al resumen, y que en la extracción no haya nada de esto.
##   godot --headless --fixed-fps 60 --path . tests/medallas.tscn
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const MED := preload("res://systems/modes/medallas.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
const O := Vector3(0, 200, 0)
var g
var m
var p
var fallas := 0
var ult := {}
var n := 0

func ok(c: bool, t: String) -> void:
	print(("  ok    " if c else "  FALLA ") + t)
	fallas += 0 if c else 1
func _f(k: int) -> void:
	for i in k:
		await get_tree().physics_frame

func _rivales() -> Array:
	return m.gente.filter(func(b): return b.eq == 2)

func _pone(b, d: float, x := 0.0) -> void:
	if not b.vivo:
		m._volver(b)
	b.a.process_mode = Node.PROCESS_MODE_INHERIT
	b.a.protegido = 0.0
	b.a.armor = {}
	b.a.global_position = O + Vector3(x, 0, -d)
	b.ve = true                                       # ya andaba a los tiros con otro
	b.blanco = null

## Baja uno a `d` metros con esa clase de golpe, `s` segundos después de lo anterior.
func _mata(s: float, d: float, info := {}, b = null) -> Dictionary:
	m.transcurrido += s
	b = b if b != null else _rivales()[n % 4]
	n += 1
	if b.vivo == false or b.pos().distance_to(p.global_position) > d + 0.5 or b.pos().distance_to(p.global_position) < d - 0.5:
		_pone(b, d)
	ult = {}
	var i := {"damage": 900.0, "type": "bullet", "zone": "torso", "bone": "mixamorig_Spine1", "point": b.pos() + Vector3.UP * 1.2, "dir": Vector3.FORWARD, "shooter": p, "ammo": "std", "muros": 0, "tiro": 100000 + n, "distance": d}
	i.merge(info, true)
	b.a.take_damage(i)
	return ult

func _dice(q: Dictionary) -> String:
	return "".join(q.get("partes", []).map(func(x): return x[0]))

func _ready() -> void:
	seed(7)
	preload("res://tests/alijo.gd").perfil()
	ok(MED.ORDEN.size() == 16 and MED.M.size() == 16 and MED.GANA.size() == 16 and MED.ORDEN.all(func(k): return MED.M.has(k) and k in MED.GANA), "las 16 están en la lámina, con nombre y orden")
	ok(MED.lamina().get_size() == Vector2(4, 4) * MED.CELDA, "la lámina mide lo que tiene que medir (%s)" % MED.lamina().get_size())
	var baja := 9
	for k in MED.GANA:
		if int(MED.M[k][1]) > baja:
			ok(false, "%s vale más que la anterior" % k)
		baja = int(MED.M[k][1])
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	g.modo = "duelo"
	g.modo_n = 5
	add_child(g)
	for i in 120:
		await _f(5)
		if g.partida != null and g.partida.gente.size() == 10 and g.hud_p != null:
			break
	g.controller.set_physics_process(false)
	m = g.partida
	m.sin_premio = true
	m.set_process(false)
	m.set_physics_process(false)
	p = g.player
	p.set_physics_process(false)
	var st := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(200, 1, 200)
	st.add_child(c)
	add_child(st)
	st.global_position = O - Vector3(0, 0.5, 0)
	p.global_position = O
	for b in m.gente:
		if b != m.yo:
			b.a.global_position = O + Vector3(60 + n, 0, 60)
			b.a.process_mode = Node.PROCESS_MODE_DISABLED
	m.medalla.connect(func(q): ult = q)
	var med = m.medallas
	var ui = g.hud_p._med
	ok(med != null and ui != null and not ui.visible, "la partida rápida las tiene y sin bajas no se dibuja nada")
	# ---- una por una
	ok(_mata(20, 12).id == "sangre", "la primera baja de la partida: PRIMERA SANGRE")
	ok(_mata(20, 12).id == "kill" and _dice(ult).begins_with("Eliminaste a "), "una cualquiera: KILL · «%s»" % _dice(ult))
	await _f(3)
	ok(ui.visible and ui._fila.size() == 1, "aparece abajo")
	_mata(2, 12, {"zone": "head"})
	ok(ult.id == "headshot" and "doble" in ult.todas and _dice(ult).begins_with("DOBLE KILL"), "la segunda, a la cabeza: HEADSHOT y se anota la doble · «%s»" % _dice(ult))
	ok(_mata(2, 12).id == "triple", "la tercera: TRIPLE KILL")
	_mata(2, 12)
	ok(ult.id == "racha5" and "multi" in ult.todas, "la cuarta seguida es la quinta sin morir: RACHA DE 5, y la multi se anota")
	ok(_mata(3, 12).id == "kill" and _dice(ult).begins_with("MULTI KILL"), "la quinta seguida vuelve a la común, con MULTI KILL en el renglón")
	await _f(60)
	ok(ui._fila.size() == 5, "se van sumando en la fila (%d)" % ui._fila.size())
	await _f(270)
	ok(not ui.visible and ui._fila.is_empty(), "a los 4 s sin otra baja se van solas")
	ok(_mata(4.5, 12).tanda == 1, "pasados 4 s la tanda empieza de nuevo")
	ok(_mata(20, 1.5, {"type": "knife"}).id == "silencioso", "con cuchillo: SILENCIOSO")
	ok(_mata(20, 2.0).id == "quemarropa", "a 2 m: QUEMARROPA")
	_mata(20, 48.0)
	ok("lejano" in ult.todas and "48 metros" in _dice(ult), "a 48 m: TIRO LEJANO · «%s»" % _dice(ult))
	ok(ult.id == "racha10", "y como es la décima sin morir, sale RACHA DE 10")
	ok(_mata(20, 9, {"type": "blast", "explosion": "frag"}).id == "granada" and _mata(20, 9, {"type": "fragment"}).id == "granada", "onda o esquirla: GRANADA")
	ok(_mata(20, 9, {"type": "blast", "explosion": "cartucho"}).id == "kill", "el cartucho explosivo no es una granada")
	ok(_mata(20, 9, {"type": "fire"}).id == "fuego" and _mata(20, 9, {"ammo": "in"}).id == "fuego", "quemado o con bala incendiaria: FUEGO")
	# ---- desprevenido
	var b = _rivales()[0]
	_pone(b, 14)
	b.ve = false
	b.perdido_t = 30.0
	ok(_mata(20, 14, {}, b).id == "silencioso", "no te vio nunca: SILENCIOSO")
	_pone(b, 14)
	b.ve = false
	b.perdido_t = 30.0
	m.transcurrido += 20
	b.a.take_damage({"damage": 10.0, "type": "bullet", "zone": "leg", "bone": "", "point": b.pos(), "dir": Vector3.FORWARD, "shooter": p})
	b.ve = true
	b.blanco = m.yo
	ok(_mata(1, 14, {}, b).id == "kill", "si alcanza a verte antes de caer, no")
	# ---- venganza y racha
	b = _rivales()[1]
	_pone(b, 14)
	m.murio_jugador({"shooter": b.a, "zone": "torso"})
	ok(med.racha == 0 and med.racha_max >= 10, "te bajan: la racha vuelve a cero (la mejor fue %d)" % med.racha_max)
	m.yo.vivo = true
	ok(_mata(20, 14, {}, _rivales()[2]).id == "kill" and _mata(20, 14, {}, b).id == "venganza" and _mata(20, 14, {}, b).id == "kill", "VENGANZA sólo con el que te bajó, y una vez")
	ult = {}
	var otro = m.gente.filter(func(q): return q.eq == 1 and q != m.yo)[0]
	_pone(b, 14)
	b.a.take_damage({"damage": 900.0, "type": "bullet", "zone": "torso", "bone": "", "point": b.pos(), "dir": Vector3.FORWARD, "shooter": otro.a})
	ok(ult.is_empty() and not b.vivo, "la baja de un compañero no da medalla")
	# ---- con balas de verdad: dos cabezas en línea, y uno atrás de una chapa
	var x = _rivales()[2]
	var y = _rivales()[3]
	await _linea([x, y])
	var salen := []
	var cb := func(q): salen.append(q)
	m.medalla.connect(cb)
	m.transcurrido += 20
	var cab: Vector3 = _cabeza(x)
	var dir := (_cabeza(y) - cab).normalized()
	SHOTS.fire(get_tree(), cab - dir * 6.0, dir, 900.0, p, p.hitbox_rids(), {"penetration": 9.0})
	ok(salen.size() == 2 and salen[1].id == "colateral" and "headshot" in salen[1].todas, "dos cabezas con una bala: COLATERAL (%s)" % [salen.map(func(q): return q.id)])
	await _linea([x])
	var pared := StaticBody3D.new()
	var pc := CollisionShape3D.new()
	pc.shape = BoxShape3D.new()
	pc.shape.size = Vector3(3, 3, 0.05)
	pared.add_child(pc)
	add_child(pared)
	pared.global_position = x.pos() + Vector3(0, 1.5, 2.0)
	await _f(2)
	salen.clear()
	m.transcurrido += 20
	var pe: Vector3 = x.pos() + Vector3(0, 1.25, 0)
	SHOTS.fire(get_tree(), pe + Vector3(0, 0, 8), Vector3.FORWARD, 900.0, p, p.hitbox_rids(), {"penetration": 12.0, "muro": 1.0})
	ok(salen.size() == 1 and salen[0].id == "atraves", "a través de una pared: TRASPASADO (%s)" % [salen.map(func(q): return q.id)])
	pared.queue_free()
	# ---- resumen
	var tot: int = m.yo.bajas
	var r := {}
	m.termino.connect(func(q): r.merge(q))
	m._final(1)
	ok(r.get("medallas", {}).get("colateral", 0) == 1 and int(r.racha) == med.racha_max and int(r.dano) > 100 * tot / 2 and int(r.dano) <= 100 * (tot + 1), "llegan al resumen: %d medallas, racha %d, daño %d en %d bajas" % [r.get("medallas", {}).size(), r.racha, r.dano, tot])
	await _f(4)
	ok(g.hud_p._final.get_children().any(func(q): return q is Control and q.get("_ids") is Array and q._ids.size() == r.medallas.size()), "el cuadro TUS MEDALLAS está en la pantalla final")
	var inc: String = FileAccess.get_file_as_string("res://systems/modes/incursion.gd") + FileAccess.get_file_as_string("res://systems/ui/hud_incursion.gd")
	ok(load("res://systems/modes/incursion.gd").new().medallas == null and not "MED.new" in inc and not "medalla.emit" in inc, "en la extracción no hay medallas")
	print("MEDALLAS: %d FALLAS" % fallas)
	get_tree().quit(1 if fallas else 0)

func _cabeza(b) -> Vector3:
	for h in b.a.hitboxes:
		if str(h.get_meta("zone", "")) == "head":
			return h.global_position
	return b.pos() + Vector3.UP * 1.65

func _linea(l: Array) -> void:
	for b in m.gente:
		if b != m.yo and not b in l:
			b.a.global_position = O + Vector3(60, 0, 60)
	for i in l.size():
		_pone(l[i], 10.0 + i * 1.5)
		l[i].a.set_physics_process(false)
	await _f(6)
