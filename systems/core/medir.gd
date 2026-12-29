extends CanvasLayer
## MEDIR MERIDIANO EN EL TELÉFONO (0.99.9, AJUSTES › IMAGEN). Nueve lugares fijos (semilla 77), con los mismos tres rivales quietos en cada uno. Cada medida: 1 s para asentar y 4 s
## contando; ida y vuelta, para que el calor no favorezca a ninguno. FPS = cuadros dibujados ÷ segundos. Lo medido se guarda (user://medir.json): al lado sale la vez anterior, así se ve
## si una versión nueva anda mejor o peor. No usa ni toca lo guardado del jugador. Es una herramienta: se saca cuando no haga falta. Sin class_name.

const K := preload("res://systems/ui/kit_ui.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const CFG := {"mapa": "nightfall", "modo": "incursion", "n": 0, "tam": "", "variante": "", "mundo": true, "plantas": 29, "semilla": 77, "nombre": "MERIDIANO", "lema": "", "fotos": [], "medir": true}
## [nombre, piso, módulo, dónde, hacia dónde, rivales, con mira, puertas cerradas] (coordenadas del módulo)
const LUGARES := [
	["Galería", 3, "m_galeria_e", Vector3(-13, 0, 0), Vector3(14, 0, 1), [Vector3(-5, 0, 3), Vector3(3, 0, -4), Vector3(12, 0, 3)], false, false],
	["Estación", 0, "m_subte", Vector3(-24, 0, 6), Vector3(24, 0, 6), [Vector3(-14, 0, 7), Vector3(-2, 0, 5), Vector3(12, 0, 7)], false, false],
	["Cocheras", 2, "m_cochera_e", Vector3(-13, 0, 0), Vector3(14, 0, 0), [Vector3(-6, 0, 3), Vector3(2, 0, -3), Vector3(10, 0, 2)], false, false],
	["Pasillo de hotel", 8, "hotel", Vector3(10.2, 0, 0), Vector3(29, 0, 0), [Vector3(17, 0, 0.8), Vector3(25, 0, -0.8), Vector3(20, 0, -5)], false, false],
	["Terraza con mira", 5, "m_terraza", Vector3(-40, 0, 2), Vector3(40, 0, 0), [Vector3(-20, 0, 3), Vector3(0, 0, -3), Vector3(20, 0, 2)], true, false],
	["Bowling", 3, "m_bolera", Vector3(-14, 0, -2.9), Vector3(4, 0, -4), [Vector3(-8, 0, 3), Vector3(-2, 0, -1.5), Vector3(4, 0, 4)], false, false],
	["Banco", 3, "m_banco", Vector3(-8, 0, 4.6), Vector3(3, 0, -3), [Vector3(-4, 0, 3), Vector3(0, 0, 0), Vector3(3, 0, 5)], false, false],
	["Restaurante", 9, "restaurante", Vector3(12.2, 0, 2.2), Vector3(27, 0, 9), [Vector3(16, 0, 5), Vector3(21, 0, 4), Vector3(25, 0, 9)], false, false],
	["Oficinas", 16, "oficinas", Vector3(7.5, 0, 7.5), Vector3(16, 0, -5), [Vector3(11, 0, 3), Vector3(14, 0, 2), Vector3(16, 0, -3)], false, false]]
const EQ := preload("res://systems/ai/equipado.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const IA := preload("res://systems/ai/medidor.gd")
const GUARDA := "user://medir.json"
const OFICINAS := 8                     ## el lugar donde se mira qué frena
signal fin
static var asienta := 1.0
static var mide := 4.0
static var vueltas := 2
var juego
var datos := {}                          ## lugar → [[fps, ms p95, dibujos, triángulos], …] · "f:k" → lo mismo, con la cosa k apagada
var _t: Label
var _corta := false
var ia := []                            ## la cabeza de los rivales: [casi todos lejos, tres grupos encima] (medidor.gd · resumen, y los cuadros por segundo)

func _ready() -> void:
	layer = 50
	var tapa := Control.new()                               # nada de toques mientras mide
	tapa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(tapa)
	_t = K.texto("", 22, K.TEXTO, 700)
	_t.position = Vector2(300, 64)
	tapa.add_child(_t)
	var b := K.boton("CANCELAR", "salir", Vector2(180, 48))
	b.position = Vector2(100, 56)
	b.pressed.connect(func(): _corta = true)
	tapa.add_child(b)
	_medir()

func _medir() -> void:
	var g = juego
	g.controller.set_physics_process(false)
	g.partida.set_process(false)
	g.partida.set_physics_process(false)
	g.player.max_health = 1e6
	g.player.health = 1e6
	var quietos := []
	var estaban := {}
	for b in g.partida.gente:
		if b == g.partida.yo:
			continue
		estaban[b] = b.pos()
		if quietos.size() < 3:
			quietos.append(b.a)
			b.a.process_mode = Node.PROCESS_MODE_INHERIT
		else:
			b.a.process_mode = Node.PROCESS_MODE_DISABLED
			b.a.global_position = Vector3(0, -500, 0)
	_fijos(quietos)
	Engine.max_fps = 0
	var n := 0
	for vuelta in vueltas:
		for j in LUGARES.size():
			var i := j if vuelta % 2 == 0 else LUGARES.size() - 1 - j
			n += 1
			_t.text = "MIDIENDO %d DE %d · %s · no toques la pantalla" % [n, LUGARES.size() * vueltas, str(LUGARES[i][0]).to_upper()]
			await _ir(LUGARES[i], quietos)
			var r: Array = await _contar()
			if not is_instance_valid(g):
				return
			if _corta:
				Settings.apply()
				fin.emit()
				return
			datos[i] = datos.get(i, []) + [r]
	await _que_frena(quietos)
	if not is_instance_valid(g):
		return
	if not _corta:
		await _cabezas(estaban)
	if not is_instance_valid(g):
		return
	Settings.apply()                                        # vuelve el tope de cuadros elegido
	if _corta:
		fin.emit()
		return
	_mostrar()

## Los tres rivales, SIEMPRE con lo mismo puesto (0.99.18). Salían del reparto de la partida, que mira lo guardado: dos mediciones de distinto día tenían otra gente
## enfrente (41 mil triángulos de diferencia en el Z2356) y no se podían comparar.
func _fijos(quietos: Array) -> void:
	var p = juego.partida
	p._tela0 = 0
	for b in p.gente:
		var k := quietos.find(b.a)
		if k < 0:
			continue
		b.grado = [4, 3, 1][k]
		b.perso = "tactico"
		var r := RandomNumberGenerator.new()
		r.seed = 100 + k
		EQ.vestir(b, 0.5, r)
		b.arma = ["ar2_1", "m16_1", "mp5_1"][k]
		b.piezas = [{"mira": "mira_holo", "boca": "freno"}, {"mira": "mira_holo"}, {}][k]
		b.bala = "std"
		b.a.give_weapon("primary", b.arma)
		p.cargar_arma(b)
		b.a.equip_now("primary")
		p._ponerle(b, str(EQUIPO.telas().orden[k]))

## QUÉ FRENA (0.99.18): el mismo lugar, apagando una cosa por vez. Lo que más suba al apagarse es lo que hay que aligerar. «Juego quieto» deja sólo el dibujo: la
## diferencia es lo que gasta el procesador en cuentas. Ida y vuelta, por el calor.
const FRENA := ["COMO SE JUEGA", "SIN RIVALES", "SIN MAPA", "SIN BRAZOS NI ARMA", "SIN BOTONES NI TEXTOS", "JUEGO QUIETO", "OTRA RESOLUCIÓN"]
func _que_frena(quietos: Array) -> void:
	await _ir(LUGARES[OFICINAS], quietos)
	var orden := range(FRENA.size())
	for k in orden + range(FRENA.size() - 1, -1, -1):
		_t.text = "QUÉ FRENA · %s · no toques la pantalla" % FRENA[k]
		var vuelve := _apagar(k, quietos)
		var r: Array = await _contar()
		if not is_instance_valid(juego):
			return
		vuelve.call()
		datos["f:%d" % k] = datos.get("f:%d" % k, []) + [r]
		if _corta:
			return

func _apagar(k: int, quietos: Array) -> Callable:
	var g = juego
	match k:
		1:
			for a in quietos:
				a.process_mode = Node.PROCESS_MODE_DISABLED
			var ver := _ocultar(quietos)
			return func():
				ver.call()
				for a in quietos:
					a.process_mode = Node.PROCESS_MODE_INHERIT
		2:
			g.map.visible = false
			return func(): g.map.visible = true
		3:
			return _ocultar([g.brazos])
		4:
			var l: Array = g.find_children("*", "CanvasLayer", true, false).filter(func(c): return c != self and c.visible)
			for c in l:
				c.visible = false
				c.process_mode = Node.PROCESS_MODE_DISABLED
			return func():
				for c in l:
					if is_instance_valid(c):
						c.visible = true
						c.process_mode = Node.PROCESS_MODE_INHERIT
		5:
			process_mode = Node.PROCESS_MODE_ALWAYS
			g.process_mode = Node.PROCESS_MODE_DISABLED
			return func(): g.process_mode = Node.PROCESS_MODE_INHERIT
		6:
			Settings.render_scale = 1.0 if Opt.alto_3d != 720 else 100.0
			Settings.apply()
			Engine.max_fps = 0
			return func():
				Opt.imagen()
				Engine.max_fps = 0
	return func(): pass

## LO QUE PIENSAN LOS RIVALES (evolución de la IA, fase 0): la partida vuelve a andar, con el reloj puesto en la cabeza de cada uno. Primero cada cual en lo suyo por el edificio
## y después tres grupos encima tuyo, que es lo más caro. Nadie cae. Va al final: los rivales quedan en cualquier parte.
func _cabezas(estaban: Dictionary) -> void:
	var g = juego
	var p = g.partida
	for b in estaban:
		b.a.max_health = 1e5
		b.a.health = 1e5
		if not b.afuera:
			b.a.global_position = estaban[b]
			b.a.process_mode = Node.PROCESS_MODE_DISABLED
	IA.poner(p)
	p.set_process(true)
	p.set_physics_process(true)
	for k in 2:
		_t.text = "LOS RIVALES · %s · no toques la pantalla" % ["CADA UNO EN LO SUYO", "TRES GRUPOS ENCIMA"][k]
		if k == 1:
			IA.encima(p)
		await get_tree().create_timer(asienta * 2.0).timeout
		if not is_instance_valid(g) or _corta:
			return
		IA.R.empezar()
		var t0 := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t0 < int(mide * 5e6) and not _corta:
			await get_tree().process_frame
			if not is_instance_valid(g):
				return
			IA.cuadro(p)
		var seg := (Time.get_ticks_usec() - t0) / 1e6
		var r: Dictionary = IA.resumen(seg)
		r["fps"] = snappedf(r.cuadros / seg, 0.1)
		ia.append(r)
	p.set_process(false)
	p.set_physics_process(false)

## Deja de dibujar todo lo que cuelga de esos nodos y devuelve cómo volver atrás. Por capa: la partida les prende `visible` en cada cuadro (hasta la 0.99.18 «sin brazos
## ni arma» no apagaba nada por eso).
func _ocultar(nodos: Array) -> Callable:
	var l := []
	for a in nodos:
		for m in a.find_children("*", "VisualInstance3D", true, false):
			l.append([m, m.layers])
			m.layers = 0
	return func():
		for x in l:
			if is_instance_valid(x[0]):
				x[0].layers = x[1]

func _ir(l: Array, quietos: Array) -> void:
	var g = juego
	var m = g.map
	var s = null
	for x in m.planta(l[1]):
		if x.mod.id == l[2]:
			s = x
	var pisa := func(q: Vector3) -> Vector3:
		var j: int = s.mod.cerca(q)
		return s.xf * (s.mod.nav.p[j] if j >= 0 else q) + Vector3.UP * 0.05
	var p: Vector3 = pisa.call(l[3])
	g._ads = false
	g._poner_jugador(p, s.xf * (l[4] as Vector3) - p)
	g.player.velocity = Vector3.ZERO
	m.enfocar(l[1], true)
	for x in s.puertas:
		if l[7] and x.is_open():
			x._rotate_to(0.0, 0.1)
	for i in 3:
		quietos[i].process_mode = Node.PROCESS_MODE_INHERIT     # al cambiar de piso la partida los duerme: quedaban congelados con los brazos abiertos
		quietos[i].global_position = pisa.call(l[5][i])
		quietos[i].velocity = Vector3.ZERO
		var d: Vector3 = p - quietos[i].global_position
		quietos[i].aim_dir = Vector2(d.x, -d.z).normalized()
	if l[6]:
		preload("res://systems/actor/piezas.gd").poner(g.player.weapon(), {"mira": "mira_prisma"})
		g._ads = true
	await get_tree().create_timer(1.5).timeout

func _contar() -> Array:
	await get_tree().create_timer(asienta, true, false, true).timeout
	var ms: Array[float] = []
	var dib := 0
	var tri := 0
	var t0 := Time.get_ticks_usec()
	var n0 := Engine.get_frames_drawn()
	var antes := t0
	while Time.get_ticks_usec() - t0 < int(mide * 1e6) and not _corta:
		await RenderingServer.frame_post_draw
		var u := Time.get_ticks_usec()
		ms.append((u - antes) / 1000.0)
		antes = u
		dib += int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		tri += int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var fps := (Engine.get_frames_drawn() - n0) * 1e6 / maxf(Time.get_ticks_usec() - t0, 1.0)
	ms.sort()
	var c := maxi(ms.size(), 1)
	return [fps, ms[int(ms.size() * 0.95)] if ms.size() else 0.0, float(dib) / c, float(tri) / c]

## Promedio de las vueltas de un lugar.
func prom(i: int, c: int) -> float:
	var l: Array = datos.get(i, [])
	return l.reduce(func(a, r): return a + r[c], 0.0) / maxi(l.size(), 1)

## Guarda esta medida y devuelve la anterior ({} si no hay): {dia, tam, fps: [por lugar]}.
func _guardar() -> Dictionary:
	var antes = JSON.parse_string(FileAccess.get_file_as_string(GUARDA)) if FileAccess.file_exists(GUARDA) else null
	var f := FileAccess.open(GUARDA, FileAccess.WRITE)
	if f:
		var h := Time.get_date_dict_from_system()
		f.store_string(JSON.stringify({"dia": "%d/%d/%d" % [h.day, h.month, h.year], "tam": "%d×%d" % [Opt.tam_3d().x, Opt.tam_3d().y], "fps": range(LUGARES.size()).map(func(i): return snappedf(prom(i, 0), 0.1)), "ia": ia}))
	return antes if antes is Dictionary and (antes.get("fps", []) as Array).size() == LUGARES.size() else {}

func _mostrar() -> void:
	for c in get_children():
		c.queue_free()
	var antes := _guardar()
	var f := PanelContainer.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.97), 0, Color(), 0, 100, 24))
	add_child(f)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	f.add_child(v)
	v.add_child(K.texto("TU TELÉFONO EN MERIDIANO", 40, K.TEXTO, 800))
	v.add_child(K.texto("Cuadros por segundo (tope: %d) y dibujos por cuadro. 3D a %d×%d · detalle %d %%" % [maxi(int(DisplayServer.screen_get_refresh_rate()), 60), Opt.tam_3d().x, Opt.tam_3d().y, Opt.detalle], 19, K.SUAVE))
	var t := GridContainer.new()
	t.columns = 4 if antes else 3
	t.add_theme_constant_override("h_separation", 60)
	t.add_theme_constant_override("v_separation", 4)
	v.add_child(t)
	for x in ["", "AHORA", "DIBUJOS"] + (["LA VEZ ANTERIOR"] if antes else []):
		t.add_child(K.texto(x, 19, K.FUERTE, 700))
	var n := LUGARES.size()
	var media := func(l: Array) -> float: return l.reduce(func(a, q): return a + float(q), 0.0) / n
	for i in n + 1:
		var fin_ := i == n
		var h: float = media.call(range(n).map(func(k): return prom(k, 0))) if fin_ else prom(i, 0)
		var dib: float = media.call(range(n).map(func(k): return prom(k, 2))) if fin_ else prom(i, 2)
		t.add_child(K.texto("Promedio" if fin_ else LUGARES[i][0], 23, K.TEXTO, 800 if fin_ else 600))
		t.add_child(K.texto(("%.1f" % h).replace(".", ","), 23, K.VERDE, 800 if fin_ else 600))
		t.add_child(K.texto(str(roundi(dib)), 23, K.TEXTO, 500))
		if antes:
			t.add_child(K.texto(("%.1f" % (media.call(antes.fps) if fin_ else float(antes.fps[i]))).replace(".", ","), 23, K.SUAVE, 500))
	v.add_child(K.texto("El peor tironcito: %d milésimas de segundo.  Triángulos por cuadro, en el lugar más cargado: %d mil." % [roundi(range(n).map(func(i): return prom(i, 1)).max()), roundi(range(n).map(func(i): return prom(i, 3)).max() / 1000.0)], 19, K.SUAVE))
	if antes:
		v.add_child(K.texto("La vez anterior: %s, 3D a %s." % [antes.dia, antes.tam], 19, K.SUAVE))
	v.add_child(K.texto("Sacale una captura a esta pantalla y mandala por el chat.", 24, K.FUERTE, 700))
	if datos.has("f:0"):
		var d := VBoxContainer.new()
		d.position = Vector2(940, 130)
		d.add_theme_constant_override("separation", 8)
		add_child(d)
		d.add_child(K.texto("QUÉ FRENA  ·  oficinas", 20, K.FUERTE, 700))
		var u := GridContainer.new()
		u.columns = 4
		u.add_theme_constant_override("h_separation", 34)
		u.add_theme_constant_override("v_separation", 6)
		d.add_child(u)
		for x in ["", "FPS", "ms", "mil tri."]:
			u.add_child(K.texto(x, 18, K.SUAVE))
		for k in FRENA.size():
			var l: Array = datos["f:%d" % k]
			var pr := func(c: int) -> float: return l.reduce(func(a, r): return a + r[c], 0.0) / l.size()
			var nom: String = FRENA[k] if k != 6 else ("A 720" if Opt.alto_3d != 720 else "A NATIVA")
			u.add_child(K.texto(nom, 22, K.TEXTO, 700 if k == 0 else 500))
			for x in ["%.1f" % pr.call(0), "%.1f" % (1000.0 / maxf(pr.call(0), 0.1)), str(roundi(pr.call(3) / 1000.0))]:
				u.add_child(K.texto(x.replace(".", ","), 22, K.TEXTO, 700 if k == 0 else 500))
		if ia.size() == 2:
			d.add_child(K.texto("LO QUE PIENSAN LOS RIVALES  ·  milésimas por cuadro", 20, K.FUERTE, 700))
			var w := GridContainer.new()
			w.columns = 5
			w.add_theme_constant_override("h_separation", 26)
			w.add_theme_constant_override("v_separation", 4)
			d.add_child(w)
			for x in ["", "lo normal", "p95", "lo peor", "FPS"]:
				w.add_child(K.texto(x, 18, K.SUAVE))
			for k in 2:
				var q: Dictionary = ia[k]
				w.add_child(K.texto("%s (%d cerca, %d lejos)" % [["En lo suyo", "Encima"][k], roundi(q.activos), roundi(q.simulados)], 20, K.TEXTO, 600))
				for x in [q.ms.total.p50, q.ms.total.p95, q.ms.total.max, q.fps]:
					w.add_child(K.texto(("%.1f" % float(x)).replace(".", ","), 20, K.TEXTO, 600))
			for k in 2:
				var l := []
				for n_ in IA.PARTE:
					l.append("%s %s" % [n_, ("%.2f" % float(ia[k].ms[n_].media)).replace(".", ",")])
				d.add_child(K.texto("%s: %s" % [["En lo suyo", "Encima"][k], " · ".join(l)], 15, K.SUAVE))
	var b := K.boton("VOLVER AL MENÚ", "atras", Vector2(280, 56), "fuerte", 22)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func(): fin.emit())
	v.add_child(b)
