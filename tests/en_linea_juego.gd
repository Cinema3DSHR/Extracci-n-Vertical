extends Node
## EN VIVO, UNA INCURSIÓN DE VERDAD con lo que manda el servidor (rivales prestados, botín, evento): se juega un rato con el juego entero, se junta botín y se cierra. Necesita red.
##   godot --headless --path . --fixed-fps 30 tests/en_linea_juego.tscn -- <extraido|muerto|prestado> [segundos de juego]
## Deja una cuenta de prueba borrada; los rivales quedan con lo que hicieron: `python3 tools/online/servidor.py limpiar`.
const EN_LINEA := preload("res://systems/net/en_linea.gd")
const GameS := preload("res://systems/core/c90_game.gd")
const PRESTADO := preload("res://systems/modes/prestado.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
var fallas := 0
var red := true                                    # mientras habla con el servidor el reloj va a tiempo real (con --fixed-fps los 12 s de espera pasarían en un instante)
func _process(_dt: float) -> void:
	if red:
		OS.delay_msec(33)
func ok(c: bool, q: String) -> void:
	fallas += int(not c)
	print(("  ok   " if c else "  FALLA ") + q)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var que := a[0] if a.size() > 0 else "extraido"
	var seg := float(a[1]) if a.size() > 1 else 240.0
	EN_LINEA.poner(Online)
	Online.set_process(false)
	Online.aviso.connect(func(t): print("  aviso: ", t.replace("\n", " · ")))
	var e: String = await Online.invitado_nuevo("Prueba%06d" % (Time.get_ticks_usec() * 7 % 900000 + 100000))
	ok(e == "", "entra %s" % e)
	if e != "":
		get_tree().quit(1)
		return
	TIENDA.comprar_n("bandage", 2)
	preload("res://systems/ui/preparar_incursion.gd").reponer(true)
	ok(await Online._subir(), "compra y repone")
	var m: Dictionary = await Online.abrir_incursion(0, que == "prestado")
	ok(m.get("ok", false), "abre con %d rivales · botín %s · evento %s" % [int(m.get("gente", 0)), m.get("botin"), str((m.get("evento") if m.get("evento") is Dictionary else {}).get("n", "-"))])
	if que == "prestado":
		PRESTADO.poner()
	var g = GameS.new()
	g.set_meta("mundo", m)
	g.map_script = load("res://systems/torre/mundo_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "29:77:0"
	g.modo = "incursion"
	add_child(g)
	var p = g.partida
	ok(p.gente.size() - 1 <= int(m.gente) and p.gente.size() > 4 and p.gente.all(func(b): return b == p.yo or str(b.id).begins_with("W")), "%d adentro al empezar, todos del mundo: %s" % [p.gente.size() - 1, ", ".join(p.gente.slice(1, 5).map(func(b): return b.nombre))])
	for x in m.botin:
		ok(p.torre.insts.any(func(s): return s.botines.any(func(c): return c.items is Array and c.items.any(func(i): return str(i[0]).begins_with(str(x[0])) or (str(x[0]) == "pz_negra" and "negra" in str(i[0]))))), "%s está en el edificio" % x[0])
	g.controller.set_physics_process(false)
	Profile.begin_raid("nightfall")
	Profile.save()
	ok(await Online._subir(), "adentro, lo puesto queda anotado")
	p.yo.a.max_health = 1e6
	p.yo.a.health = 1e6
	red = false
	var t0 := Time.get_ticks_msec()
	while p.transcurrido < seg and not p.fin and Time.get_ticks_msec() - t0 < 75000:
		await get_tree().process_frame
	red = true
	# a llenar la mochila
	var toco := []
	for s in p.torre.insts:
		for c in s.botines:
			if toco.size() >= 14: break
			for i in range(p.botin.llenar(c).size() - 1, -1, -1):
				var id := str(c.items[i][0])
				if "No entra" in p.tomar(c, i, "mochila"): continue
				toco.append(id)
	print("  %.0f s de juego en %.0f s · junta: %s · vale %d · bajas de otros %d" % [p.transcurrido, (Time.get_ticks_msec() - t0) / 1000.0, ", ".join(toco), p.valor_llevado(), p.gente.reduce(func(t, b): return t + b.bajas, 0)])
	var fin := {}
	p.termino.connect(func(r): fin.merge(r))
	p._fin_inc("muerto" if que == "muerto" else "extraido")
	var pa: Dictionary = Online.q.cierre.parte if Online.q.get("cierre") is Dictionary else {}
	var faltan: Array = p.gente.filter(func(b): return b != p.yo and b.afuera and b.entra_t > 0.0 and not b.extrajo).map(func(b): return str(b.id).substr(1))        # grupos que llegan después: si no entraron, no van en el parte
	ok(not pa.is_empty() and p.gente.all(func(b): return b == p.yo or pa.gente.has(str(b.id).substr(1)) != (str(b.id).substr(1) in faltan)), "parte con %d rivales (%d todavía no habían entrado): %s" % [pa.get("gente", {}).size(), faltan.size(), pa.get("gente", {}).values().map(func(h): return h.res).reduce(func(t, r): return t.merged({r: int(t.get(r, 0)) + 1}, true), {})])
	var cr := Profile.credits
	var xp := Profile.xp
	ok(await Online._subir() and Online.ultimo.get("ok", false) and Profile.credits == cr and Profile.xp == xp, "las cuentas cierran: %d CR, %d XP, %s puntos %s" % [cr, xp, str(Online.ultimo.get("puntos")), str(Online.ultimo).left(160)])
	var r: Dictionary = await Online.ranking(50)
	ok(r.arriba.size() > 3 and r.arriba.any(func(f): return not f.persona), "ranking: %s" % " · ".join(r.arriba.slice(0, 5).map(func(f): return "%d %s %d%s" % [f.puesto, f.nombre, f.puntos, "*" if f.persona else ""])))
	TIENDA.comprar_n("bandage", 1)
	ok(await Online._subir(), "y se puede seguir comprando")
	g.queue_free()
	ok(await Online.delete_account() == "", "borra la cuenta de prueba")
	print("== EN LINEA JUEGO (%s) %d fallas ==" % [que, fallas])
	get_tree().quit(int(fallas > 0))
