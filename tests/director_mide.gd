extends Node
## CÓMO ES UNA INCURSIÓN ENTERA vista desde arriba: cuánta gente pasa, cuánto pelean entre ellos, cuánto se cruzan con el jugador y cuánto cuesta simularlos. Sirve para
## comparar una versión con otra (corre igual con o sin director). Escribe una línea de JSON.
##   godot --headless --path . --fixed-fps 20 tests/director_mide.tscn -- <contrato 0-5> <segundos> <quieto|juega> <semilla> <salida.jsonl> [rivales] [muebles por piso]
## quieto: el jugador espera en la entrada. juega: lo lleva la cabeza de un bot, que no cae. Los milisegundos son de la máquina donde corre, NO del teléfono.
const GameS := preload("res://systems/core/c90_game.gd")
var g
var p

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var seg := float(a[1])
	var juega: bool = a[2] == "juega"
	var sem := int(a[3])
	seed(sem)
	g = GameS.new()
	g.map_estilo = "mapa"
	g.map_script = preload("res://systems/torre/mundo_map.gd")
	g.map_id = "nightfall"
	g.map_variante = "29:%d:%s" % [sem, a[0]]
	g.modo = "incursion"
	g.modo_n = int(a[5]) if a.size() > 5 else 0
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	p.sin_premio = true
	g.controller.set_physics_process(false)
	p.yo.a.max_health = 1e6
	p.yo.a.health = 1e6
	if juega:
		p.yo.destreza(6)
		p.yo.lugares = 12
		p.yo.meta = 999999
		p.yo.quiere = 1e9
	seed(sem)
	p._rng.seed = sem
	var gente := {}
	var bajas := []
	var cerca := []
	var cruces := []
	p.baja.connect(func(q, v, _c):
		if v != p.yo:
			bajas.append([snappedf(p.transcurrido, 0.1), q == p.yo])
			if absf(v.pos().y - p.yo.pos().y) < 9.0:
				cerca.append(p.transcurrido))
	p.descubierto.connect(func(b): cruces.append([p.transcurrido, b.eq]))
	var fin := {}
	p.termino.connect(func(r): fin.merge({"x": r}))
	var vivos := 0.0
	var act := 0.0
	var n := 0
	var us := PackedFloat64Array()
	var murio := 0
	var peleas := {}
	var pelea_t := 0.0
	while p.transcurrido < seg and fin.is_empty():
		if juega and p.yo.vivo:
			p.yo.activo = true
			if a.size() > 6:
				p.yo._cupo = mini(p.yo._cupo, int(a[6]))
			p.yo.tick(1.0 / 20.0)
			if p.get("director") != null:
				p.director.act.erase(p.yo.eq)                    # una persona no le cuenta a nadie en qué anda
			g.player.inp.aim = Vector2.ZERO
		await get_tree().process_frame
		n += 1
		var u := Time.get_ticks_usec()
		us.append(float(u - int(get_meta("u", u))) / 1000.0)
		set_meta("u", u)
		if n % 5:
			continue
		var hay := false
		for b in p.gente:
			if b == p.yo or not b.vivo or b.afuera:
				continue
			vivos += 1.0
			act += float(b.activo)
			gente[b.nombre] = maxi(int(gente.get(b.nombre, 0)), b.valor())
			if b.ve and b.blanco != null and b.blanco != p.yo:
				hay = true
				peleas[[mini(b.eq, b.blanco.eq), maxi(b.eq, b.blanco.eq)]] = true
		pelea_t += 0.25 if hay else 0.0
	var primer := []
	for c in cruces:                                             # un cruce = un grupo que te descubre, si hacía un minuto que ése no te veía
		if not primer.any(func(x): return x[1] == c[1] and c[0] - x[0] < 60.0):
			primer.append(c)
	var hue := []
	var ant := 0.0
	for c in primer:
		hue.append(c[0] - ant)
		ant = c[0]
	hue.append(p.transcurrido - ant)
	us.sort()
	var r := {"clave": "|".join(a.slice(0, 4)), "seg": roundi(p.transcurrido), "cuerpos": p.gente.size() - 1, "personas": gente.size(), "bajas": bajas.size(), "por_vos": bajas.filter(func(x): return x[1]).size(),
		"extraidos": p.extraidos.size(), "caidos": p.gente.reduce(func(t, b): return t + (0 if b == p.yo else b.muertes), 0), "cruces_con_vos": primer.size(), "silencio_max": roundi(hue.max()), "grupos_que_se_cruzaron": peleas.size(), "s_peleando_entre_ellos": roundi(pelea_t), "vivos": snappedf(vivos / maxf(n / 5, 1.0), 0.1),
		"activos": snappedf(act / maxf(n / 5, 1.0), 0.1), "ms_p50": snappedf(us[us.size() / 2], 0.01), "ms_p95": snappedf(us[int(us.size() * 0.95)], 0.01), "cuenta": p.cuenta,
		"ritmo": [p.ritmo.idas, p.ritmo.idas_a_vos] if p.get("ritmo") != null else p.director.resumen() if p.get("director") != null else [],
		"botin": gente.values().reduce(func(x, y): return x + y, 0) / maxi(gente.size(), 1)}
	var f := FileAccess.open(a[4], FileAccess.READ_WRITE) if FileAccess.file_exists(a[4]) else FileAccess.open(a[4], FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify(r))
	f.close()
	print("DIRECTOR_MIDE ", JSON.stringify(r))
	get_tree().quit()
