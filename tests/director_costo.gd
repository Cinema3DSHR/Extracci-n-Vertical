extends Node
## CUÁNTO CUESTA TENER GENTE: `a` rivales con cuerpo alrededor del jugador y `b` lejos, por cuentas. Nadie cae y nadie cambia de lado, para medir siempre lo mismo. Corre igual en una versión sin
## director. Escribe una línea de JSON. Los milisegundos son de la máquina donde corre, NO del teléfono.
##   godot --headless --path . --fixed-fps 60 tests/director_costo.tscn -- <con cuerpo> <lejos> <segundos> <semilla> <salida.jsonl>
const GameS := preload("res://systems/core/c90_game.gd")
const MED := preload("res://systems/ai/medidor.gd")

func _ready() -> void:
	var x := OS.get_cmdline_user_args()
	var na := int(x[0])
	var nb := int(x[1])
	var sem := int(x[3])
	seed(sem)
	var g = GameS.new()
	g.map_estilo = "mapa"
	g.map_script = preload("res://systems/torre/mundo_map.gd")
	g.map_id = "nightfall"
	g.map_variante = "29:%d:5" % sem
	g.modo = "incursion"
	g.medir = true
	g.modo_n = maxi(na + nb, 1)
	add_child(g)
	if not g.armada:
		await g.lista
	var p = g.partida
	g.controller.set_physics_process(false)
	MED.poner(p)
	seed(sem)
	p._rng.seed = sem
	p.yo.a.max_health = 1e6
	p.yo.a.health = 1e6
	p._relevo_t = 1e9
	p._lod_t = 1e9
	var i := 0
	for b in p.gente:
		if b == p.yo:
			continue
		b.a.max_health = 1e5
		b.a.health = 1e5
		b.meta = 1 << 30                                             # que nadie se vaya
		b.entra_t = 0.0
		if i < na:
			p._poner(b, p.nav.azar_cerca(p.yo.pos(), 12.0))
			b.activo = true
			b.a.process_mode = Node.PROCESS_MODE_INHERIT
			b.desperto()
		else:
			if b.afuera:
				p._poner(b, p.torre.boca(randi_range(4, 26), 0))
			if b.activo:
				p._dormir(b)
		i += 1
	for j in 60:
		await get_tree().process_frame
	MED.R.empezar()
	var cuadro := PackedFloat64Array()
	var t0: float = p.transcurrido
	var ant := Time.get_ticks_usec()
	var na_real := 0.0
	var nb_real := 0.0
	var dir = p.get("director")
	while p.transcurrido - t0 < float(x[2]):
		if dir != null and cuadro.size() % 12 == 0:                  # lo que haría _lod, que está parado
			dir.al_dia(p.torre.piso_en(p.yo.pos()))
		await get_tree().process_frame
		var u := Time.get_ticks_usec()
		cuadro.append((u - ant) / 1000.0)
		MED.cuadro(p)
		for b in p.gente:
			if b != p.yo and b.vivo and not b.afuera:
				na_real += float(b.activo)
				nb_real += float(not b.activo)
		ant = Time.get_ticks_usec()
	var r: Dictionary = MED.resumen(p.transcurrido - t0)
	var m := maxf(cuadro.size(), 1.0)
	var s := {"a": na, "b": nb, "a_real": snappedf(na_real / m, 0.1), "b_real": snappedf(nb_real / m, 0.1), "director": p.get("director") != null, "cuadro": MED.curva(cuadro), "ia": r.ms.total, "lejos": r.ms.lejos,
		"mem_mb": roundi(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)}
	var f := FileAccess.open(x[4], FileAccess.READ_WRITE) if FileAccess.file_exists(x[4]) else FileAccess.open(x[4], FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify(s))
	f.close()
	print("COSTO ", JSON.stringify(s))
	get_tree().quit()
