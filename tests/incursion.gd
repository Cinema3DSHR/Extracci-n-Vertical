extends Node
## Juega sola una INCURSIÓN en la torre y cuenta qué hizo cada rival: qué revisó, cuánto juntó, a qué piso llegó, si se extrajo o cayó, y si alguno quedó trabado.
##   godot --headless --path . --fixed-fps 30 tests/incursion.tscn -- <plantas> <segundos> [quieto|juega] [semilla]
## «quieto»: el jugador espera en el estacionamiento (todo simulado). «juega»: al jugador también lo maneja la cabeza de bot (cuerpos de verdad alrededor).
## Termina con «INCURSION n fallas».
const GameS := preload("res://systems/core/c90_game.gd")
const EQ := preload("res://systems/ai/equipado.gd")
var fallas := 0
var g
func ok(c: bool, q: String) -> void:
	if not c:
		fallas += 1
	print(("  ok   " if c else "  FALLA ") + q)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var plantas := int(a[0]) if a.size() > 0 else 4
	var seg := float(a[1]) if a.size() > 1 else 700.0
	var juega: bool = a.size() > 2 and a[2] == "juega"
	var sem := int(a[3]) if a.size() > 3 else 7
	seed(sem)
	g = GameS.new()
	g.map_script = load("res://systems/torre/%s.gd" % ("mundo_map" if plantas == 29 else "torre_map"))              # 29 = MERIDIANO
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "%d:%d" % [plantas, sem]
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	var p = g.partida
	p.sin_premio = true
	g.controller.set_physics_process(false)
	var conto := {}                          # quién hizo qué, por nombre: un cuerpo lo usan varias personas
	p.baja.connect(func(q, v, _c): print("%5.0f s  %s bajó a %s (piso %d)%s" % [p.transcurrido, q.nombre if q else "?", v.nombre, v.piso() if absf(v.pos().y) < 300 else -1, " · cerca" if v.activo else ""]))
	p.aviso.connect(func(t, _c): print("%5.0f s  %s" % [p.transcurrido, t]))
	var fin := {}
	p.termino.connect(func(r): fin.merge(r))
	if juega:
		for h in g.get_children():                # que camine como los otros (en coordenadas del mundo), no según la cámara
			if h.get_script() != null and str(h.get_script().resource_path).ends_with("c90_camrot.gd"):
				h.queue_free()
		p.yo.lugares = 12
		p.yo.meta = 1500
		p.yo.destreza(9)
		p.yo.a.max_health = 400.0
		p.yo.a.health = 400.0
	else:
		p.yo.a.max_health = 1e6
		p.yo.a.health = 1e6
	print("contrato %s · %d rivales" % [p.contrato[5], p.gente.size() - 1])
	var antes := {}
	var quieto := {}
	var per := {}                            # nombre → lo que hizo (un cuerpo lo usan varias personas a lo largo de la incursión)
	p.baja.connect(func(q, v, _c):
		if per.has(v.nombre): per[v.nombre].fin = "cayó a los %.0f s" % p.transcurrido
		if q != null and per.has(q.nombre): per[q.nombre].bajas += 1)
	var trab := {}
	var fuera := 0
	var activos := 0.0
	var n := 0
	var t0 := Time.get_ticks_msec()
	var peor := 0.0
	var vivos_s := 0.0
	var hace := {}                           # en qué se les va el tiempo
	var salas := {}
	var limpio := []                         # cuánto del botín se llevaron, cada dos minutos
	var limpio_t := 0.0
	var cuartos := {}                        # cuántos cuartos distintos pisó cada uno
	while p.transcurrido < seg and fin.is_empty():
		var u := Time.get_ticks_usec()
		if juega and p.yo.vivo:
			_manejar(p)
		await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - u) / 1000.0
		if p.transcurrido > 3.0:
			peor = maxf(peor, ms)
		n += 1
		if p.transcurrido >= limpio_t:
			limpio_t += 120.0
			limpio.append(_limpieza(p))
		if OS.has_environment("SIGUE") and n % 45 == 0 and p.transcurrido >= float(OS.get_environment("DESDE")):
			for b in p.gente:
				if b.nombre == OS.get_environment("SIGUE") or (OS.get_environment("SIGUE") == "activos" and b.activo and b != p.yo) or (OS.get_environment("SIGUE") == "todos" and b != p.yo and b.vivo and not b.afuera):
					print("%6.1f %s %s %s · %s c/%s · ruta %d/%d · ocup %.1f %s · %s v %.1f · blanco %s ve %s alerta %.1f huye %.1f vida %.0f" % [p.transcurrido, b.nombre, b.pos().snapped(Vector3.ONE * 0.1), g.map.nombre_amb(b.pos()), b.plan.get("t", "-"),
						(b.plan.c.t + str(b.plan.pos.snapped(Vector3.ONE * 0.1))) if b.plan.has("c") else str(b.plan.get("pos", "")), b.ri, b.ruta.size(), b._ocup, b._ocup_que if b._ocup > 0 else "", b.a.posture, b.a.velocity.length(), b.blanco.nombre if b.blanco else "-", b.ve, b.alerta, b._huye_t, b.a.health])
		for b in p.gente:
			if b == p.yo and not juega:
				continue
			if not b.vivo or b.afuera:
				if b.extrajo and per.has(b.nombre):
					per[b.nombre].fin = "SE EXTRAJO"
				continue
			vivos_s += 1.0
			var h: String = "pelea" if b.ve else ("manos" if b._ocup > 0.0 else ("rodea" if b.plan.get("rodeo", false) else ("busca" if int(b.plan.get("busca", 0)) > 0 else str(b.plan.get("t", "-")))))
			hace[h] = int(hace.get(h, 0)) + 1
			var cu: int = b._en_sala + 100000 * b.get_instance_id()
			if not salas.has(cu):
				salas[cu] = true
				cuartos[b.nombre] = int(cuartos.get(b.nombre, 0)) + 1
			if b.activo:
				activos += 1.0
			if not per.has(b.nombre):
				per[b.nombre] = {"p": b.perso, "eq": b.eq, "par": "%s x%d%s" % [b.esc.estilo, b.esc.l.size(), " · " + EQ.NOMBRE[b.grado]], "g": b.grado, "e0": int(b.get_meta("entro_con", 0)), "e1": 0, "a0": b.arma, "piso": 0, "v": 0, "bajas": 0, "fin": "", "t": p.transcurrido, "arma": b.arma, "rev": {}}
			var q: Dictionary = per[b.nombre]
			q.piso = maxi(q.piso, b.piso())
			q.v = maxi(q.v, b.valor())
			if b.vivo and n % 30 == 0 and b.has_meta("equipo"):
				q.e1 = EQ.valor(b)
			q.rev = maxi(q.rev if q.rev is int else 0, b._vistos.size())
			if b.arma != q.arma:
				q.arma = b.arma
				q.cambio = true
			if n % 30 == 0:
				if absf(b.pos().y - g.map.altura(b.pos().x, b.pos().z, b.pos().y)) > 0.8 and b._viaje.is_empty() and p.torre.ascensores.all(func(x): return not x.adentro(b.pos())):
					fuera += 1
					if fuera < 6: print("    fuera de altura: ", b.nombre, " ", b.pos(), " activo ", b.activo, " plan ", b.plan.get("t"))
				var d: float = b.pos().distance_to(antes.get(b, Vector3.INF)) if antes.has(b) else 99.0
				antes[b] = b.pos()
				var espera: bool = b._ocup > 0.0 or b.plan.get("t", "") in ["acecho", "cuida", "bordo"] or b.ve or not b._viaje.is_empty() or b._cubre_t > 0.0 or not b._asoma.is_empty()
				quieto[b] = 0.0 if d > 0.4 or espera else quieto.get(b, 0.0) + 1.0
				if quieto[b] == 10.0:
					trab[b.nombre + " %.0f" % p.transcurrido] = "%s %s plan=%s pos=%s ruta %d/%d act=%s ocup=%.1f guia=%s blanco=%s perd=%.1f huye=%.1f" % [b.pos(), g.map.nombre_amb(b.pos()), b.plan.get("t"), b.plan.get("pos"), b.ri, b.ruta.size(), b.activo, b._ocup, b.guia, b.blanco.nombre if b.blanco else "-", b.perdido_t, b._huye_t]
	var us := 0
	var nl := 0
	var pico := 0
	for _i in 600:                            # lo que cuesta un rival lejos del jugador, por cuadro
		p.transcurrido += 1.0 / 30.0
		for b in p.gente:
			if b != p.yo and b.vivo and not b.afuera and not b.activo:
				var u := Time.get_ticks_usec()
				b.lejos(1.0 / 30.0)
				var x := Time.get_ticks_usec() - u
				us += x
				pico = maxi(pico, x)
				nl += 1
	print("rival lejos: %.0f µs por cuadro cada uno (pico %d µs)" % [float(us) / maxf(nl, 1), pico])
	var seg_r := (Time.get_ticks_msec() - t0) / 1000.0
	print("%d cuadros en %.0f s reales (%.2f ms por cuadro, peor %.0f) · activos %.1f" % [n, seg_r, seg_r * 1000.0 / maxf(n, 1), peor, activos / maxf(n, 1)])
	print("vivos adentro en promedio: %.1f" % (vivos_s / maxf(n, 1)))
	var hs := []
	for h in hace:
		hs.append([hace[h] / maxf(vivos_s, 1.0) * 100.0, h])
	hs.sort_custom(func(x, y): return x[0] > y[0])
	print("en qué andan: ", " · ".join(hs.map(func(x): return "%s %.0f%%" % [x[1], x[0]])))
	print("cuartos distintos: ", cuartos)
	limpio.append(_limpieza(p))
	print("LIMPIEZA cada 120 s (muebles %% / valor %%): ", "  ".join(limpio.map(func(x): return "%d/%d" % x)), "  · se extrajeron %d, cayeron %d" % [
		per.values().filter(func(q): return q.fin == "SE EXTRAJO").size(), per.values().filter(func(q): return str(q.fin).begins_with("cayó")).size()])
	if p.yo.m.get("cuenta") is Dictionary:
		print("HICIERON: ", p.cuenta)
	if p.ritmo != null:
		print("RITMO: barrio caliente %d–%d · fueron a mirar %d veces (%d a donde estabas vos)" % [p.ritmo.barrio, p.ritmo.barrio + 6, p.ritmo.idas, p.ritmo.idas_a_vos])
	var esc := []
	for k in 5:                                # con qué entra cada grado y con qué termina
		var l: Array = per.values().filter(func(q): return q.g == k and q.e1 > 0)
		if not l.is_empty():
			esc.append("%s ×%d %d→%d" % [EQ.NOMBRE[k], l.size(), l.reduce(func(s, q): return s + q.e0, 0) / l.size(), l.reduce(func(s, q): return s + q.e1, 0) / l.size()])
	print("EQUIPO (valor en la tienda, al entrar → al final): ", "  ·  ".join(esc))
	for m in per:
		var q: Dictionary = per[m]
		if q.g == 0: print("   el nuevo %s: entró con %s ($%d) y terminó con %s ($%d)" % [m, q.a0, q.e0, q.arma, q.e1])
	for m in per:
		var q: Dictionary = per[m]
		print("   %-20s %-10s %-34s entró %4.0f s · piso %2d · revisó %2s · juntó $%5d · bajas %d · %s%s · %s" % [m, q.p, q.par, q.t, q.piso, q.rev, q.v, q.bajas, q.arma, " (cambió)" if q.has("cambio") else "", q.fin if q.fin != "" else "sigue adentro"])
	for q in trab:
		print("   trabado: ", q, " ", trab[q])
	var aire := []
	for k in range(0, p.torre.plantas + 2):
		for j in 2:
			var w: Vector3 = p.torre.boca(k, j)
			if p.nav.camino(w, p.torre.entradas()[0]).is_empty():
				aire.append("%d:%s" % [k, w])
	ok(aire.is_empty(), "toda llegada a un piso tiene suelo y camino %s" % [aire])
	var tot: int = per.size()
	var faltan: int = p.gente.filter(func(b): return b != p.yo and b.afuera and b.entra_t > 0.0 and not per.has(b.nombre)).size()
	ok(tot + faltan >= p.gente.size() - 2, "entraron todos o están por entrar (%d personas, %d por llegar)" % [tot, faltan])
	var nom := {}
	for b in p.gente:
		nom[b.nombre] = true
	ok(nom.size() == p.gente.size(), "ningún nombre repetido (%d)" % nom.size())
	ok(fuera == 0, "nadie fuera de altura (%d)" % fuera)
	ok(trab.size() <= tot * 0.2, "casi nadie trabado (%d)" % trab.size())
	var con := 0
	var sub := 0
	for m in per:
		con += 1 if per[m].v > 100 else 0
		sub += 1 if per[m].piso >= 2 else 0
	ok(con >= tot * 0.4, "juntan cosas (%d de %d)" % [con, tot])
	if p.transcurrido > 240.0:
		ok(sub >= tot * 0.4, "suben (%d)" % sub)
	if not fin.is_empty():
		print("   FIN ", fin)
	print("INCURSION %d fallas" % fallas)
	get_tree().quit(1 if fallas else 0)

## El operador del jugador lo maneja la misma cabeza que a los rivales.
func _manejar(p) -> void:
	var y = p.yo
	y.activo = true
	y.tick(get_process_delta_time())
	for n in get_tree().get_nodes_in_group("hud"):
		pass

## [% de muebles ya abiertos, % de lo que valen]. Sin contar lo que está bajo llave.
func _limpieza(p) -> Array:
	var n := 0.0
	var h := 0.0
	var v := 0.0
	var w := 0.0
	for k in range(0, p.torre.plantas + 1):
		for s in p.torre.planta(k):
			for c in s.botines:
				if p.botin.en_llave(c):
					continue
				var i: float = p.interes(c.t)
				n += 1.0
				v += i
				if c.hecho:
					h += 1.0
					w += i
	return [roundi(100.0 * h / maxf(n, 1.0)), roundi(100.0 * w / maxf(v, 1.0))]
