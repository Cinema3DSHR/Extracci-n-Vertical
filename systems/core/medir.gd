extends CanvasLayer
## MEDIR LA TORRE EN EL TELÉFONO (0.99.9, AJUSTES › IMAGEN). Cinco lugares fijos de MERIDIANO (semilla 77), con tres rivales quietos en
## cada uno. Con el mapa liviano bajado (0.99.11): el completo, el liviano y otra vez el completo, así el calor no favorece a ninguno. Sin él, tres maneras de dibujar: como antes (el piso entero), como ahora (torre_visibles.gd) y como ahora con cada pieza dibujada dos veces, que dice
## cuánto aguanta el teléfono una torre con el doble de cosas. Cada medida: 1 s para asentar y 4 s contando; ida y vuelta (A B C, C B A), para que el calor no
## favorezca a ninguna. FPS = cuadros dibujados ÷ segundos. No usa ni toca lo guardado del jugador. Es una herramienta: se saca cuando no haga falta. Sin class_name.

const K := preload("res://systems/ui/kit_ui.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const CFG := {"mapa": "nightfall", "modo": "incursion", "n": 0, "tam": "", "variante": "", "mundo": true, "plantas": 29, "semilla": 77, "nombre": "MERIDIANO", "lema": "", "fotos": [], "medir": true}
## [nombre, piso, módulo, dónde, hacia dónde, rivales, con mira, puertas cerradas] (coordenadas del módulo)
const LUGARES := [
	["Galería", 3, "m_galeria_e", Vector3(-13, 0, 0), Vector3(14, 0, 1), [Vector3(-5, 0, 3), Vector3(3, 0, -4), Vector3(12, 0, 3)], false, false],
	["Estación", 0, "m_subte", Vector3(-24, 0, 6), Vector3(24, 0, 6), [Vector3(-14, 0, 7), Vector3(-2, 0, 5), Vector3(12, 0, 7)], false, false],
	["Cocheras", 2, "m_cochera_e", Vector3(-13, 0, 0), Vector3(14, 0, 0), [Vector3(-6, 0, 3), Vector3(2, 0, -3), Vector3(10, 0, 2)], false, false],
	["Pasillo de hotel", 8, "hotel", Vector3(10.2, 0, 0), Vector3(29, 0, 0), [Vector3(17, 0, 0.8), Vector3(25, 0, -0.8), Vector3(20, 0, -5)], false, false],
	["Terraza con mira", 5, "m_terraza", Vector3(-40, 0, 2), Vector3(40, 0, 0), [Vector3(-20, 0, 3), Vector3(0, 0, -3), Vector3(20, 0, 2)], true, false]]
## Para comparar con el mapa liviano: un lugar de cada uno de los primeros módulos convertidos. Un lugar sin versión liviana no se mide (sería el mismo mapa en las dos columnas).
const DOS := [
	["Bowling", 3, "m_bolera", Vector3(-14, 0, -2.9), Vector3(4, 0, -4), [Vector3(-8, 0, 3), Vector3(-2, 0, -1.5), Vector3(4, 0, 4)], false, false],
	["Banco", 3, "m_banco", Vector3(-8, 0, 4.6), Vector3(3, 0, -3), [Vector3(-4, 0, 3), Vector3(0, 0, 0), Vector3(3, 0, 5)], false, false],
	["Restaurante", 9, "restaurante", Vector3(12.2, 0, 2.2), Vector3(27, 0, 9), [Vector3(16, 0, 5), Vector3(21, 0, 4), Vector3(25, 0, 9)], false, false],
	["Oficinas", 16, "oficinas", Vector3(7.5, 0, 7.5), Vector3(16, 0, -5), [Vector3(11, 0, 3), Vector3(14, 0, 2), Vector3(16, 0, -3)], false, false]]
const EQ := preload("res://systems/ai/equipado.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const MOD := preload("res://systems/torre/modulo.gd")
var lug: Array = LUGARES
signal fin
signal otra(cfg: Dictionary)
static var pasada := 0                   ## con el mapa liviano bajado: 0 completo · 1 liviano · 2 completo otra vez (así el calor no favorece a ninguno)
static var asienta := 1.0
static var mide := 4.0
static var vueltas := 2
var juego
static var datos := {}                          ## "lugar:modo" → [[fps, ms p95, dibujos, triángulos], …]
var _t: Label
var _corta := false
var _copias: Array = []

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
	for b in g.partida.gente:
		if b == g.partida.yo:
			continue
		if quietos.size() < 3:
			quietos.append(b.a)
			b.a.process_mode = Node.PROCESS_MODE_INHERIT
		else:
			b.a.process_mode = Node.PROCESS_MODE_DISABLED
			b.a.global_position = Vector3(0, -500, 0)
	_fijos(quietos)
	Engine.max_fps = 0
	var n := 0
	var dos := MOD.hay_liviano()                             # con el mapa liviano bajado se comparan las dos versiones; si no, las tres maneras de dibujar
	if dos:
		lug = (DOS + LUGARES).filter(func(l): return MOD.tiene_liviano(l[2]))
	if not dos or pasada == 0:
		datos = {}
	for vuelta in (1 if dos else vueltas):
		for i in lug.size():
			_modo(1)                                        # (las copias son hijas de piezas que se van con el piso)
			await _ir(lug[i], quietos)
			for q in (([1, 3, 3, 1] if MOD.liviano else [1]) if dos else ([0, 1, 2] if vuelta == 0 else [2, 1, 0])):
				n += 1
				_t.text = "MIDIENDO %d DE %d · %s · no toques la pantalla" % [n + ([0, 1, 5][pasada] * lug.size() if dos else 0), lug.size() * (6 if dos else 3 * vueltas), str(lug[i][0]).to_upper()]
				_modo(q)
				var r: Array = await _contar()
				if _corta or not is_instance_valid(g):
					Settings.apply()
					pasada = 0
					fin.emit()
					return
				var k := "%d:%d" % [i, (int(MOD.liviano) + int(q == 3)) if dos else q]
				datos[k] = datos.get(k, []) + [r]
	_modo(1)
	if (not dos or pasada == 0) and not _corta:
		await _que_frena(quietos)
		if _corta or not is_instance_valid(g):
			Settings.apply()
			pasada = 0
			fin.emit()
			return
	Settings.apply()                                        # vuelve el tope de cuadros elegido
	if dos and pasada < 2:
		pasada += 1
		var c := CFG.duplicate()
		c["liviano"] = pasada == 1
		otra.emit(c)
		return
	pasada = 0
	_mostrar(["COMPLETO", "LIVIANO", "LIVIANO, UNA CARA"] if dos else ["ANTES", "AHORA", "EL DOBLE"])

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
	await _ir(DOS[3], quietos)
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

func _modo(q: int) -> void:
	var m = juego.map
	for c in _copias:
		if is_instance_valid(c):
			c.queue_free()
	_copias.clear()
	m.por_puertas = q > 0
	m.una_cara(q == 3)                                      # prueba: el liviano sin dibujar el lado de atrás de cada cara
	m._rehacer = true
	if q == 2:
		for s in m.planta(m.piso):
			for x in s.mallas:
				var c := MeshInstance3D.new()
				c.mesh = x[0].mesh
				c.material_override = x[0].material_override
				c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
				x[0].add_child(c)                            # hija de la pieza: se ve cuando se ve ella
				_copias.append(c)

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

## Promedio de las dos vueltas de un lugar y un modo.
func prom(i: int, q: int, c: int) -> float:
	var l: Array = datos.get("%d:%d" % [i, q], [])
	return l.reduce(func(a, r): return a + r[c], 0.0) / maxi(l.size(), 1)

func _mostrar(modos: Array) -> void:
	for c in get_children():
		c.queue_free()
	var f := PanelContainer.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.97), 0, Color(), 0, 100, 30))
	add_child(f)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	f.add_child(v)
	v.add_child(K.texto("TU TELÉFONO EN MERIDIANO", 44, K.TEXTO, 800))
	v.add_child(K.texto("Cuadros por segundo (tope: %d) y, al lado, dibujos por cuadro. 3D a %s · detalle %d %% · %s" % [maxi(int(DisplayServer.screen_get_refresh_rate()), 60), "%d×%d" % [Opt.tam_3d().x, Opt.tam_3d().y], Opt.detalle, OS.get_model_name()], 19, K.SUAVE, 500))
	var t := GridContainer.new()
	t.columns = modos.size() + 1
	t.add_theme_constant_override("h_separation", 70)
	t.add_theme_constant_override("v_separation", 8)
	v.add_child(t)
	t.add_child(K.texto("", 20))
	for m in modos:
		t.add_child(K.texto(m, 20, K.FUERTE, 700))
	var tot := [0.0, 0.0, 0.0]
	for i in lug.size():
		t.add_child(K.texto(lug[i][0], 26, K.TEXTO, 600))
		for q in modos.size():
			tot[q] += prom(i, q, 0) / lug.size()
			t.add_child(K.texto(("%.1f   ·   %d" % [prom(i, q, 0), roundi(prom(i, q, 2))]).replace(".", ","), 26, K.TEXTO, 500))
	t.add_child(K.texto("Promedio", 26, K.TEXTO, 800))
	for q in modos.size():
		t.add_child(K.texto(("%.1f" % tot[q]).replace(".", ","), 30, K.VERDE if q == 1 else K.TEXTO, 800))
	var peor := []
	for q in modos.size():
		peor.append(str(roundi(range(lug.size()).map(func(i): return prom(i, q, 1)).max())))
	v.add_child(K.texto("El peor tironcito: %s milésimas de segundo.  %s" % [" · ".join(peor), "Triángulos por cuadro: %s" % " · ".join(range(modos.size()).map(func(q): return "%d mil" % roundi(range(lug.size()).map(func(i): return prom(i, q, 3)).max() / 1000.0))) if modos[0] == "COMPLETO" else "EL DOBLE = lo de ahora con todas las paredes y muebles dibujados dos veces."], 19, K.SUAVE, 500))
	var sin := LUGARES.filter(func(l): return not MOD.tiene_liviano(l[2])).map(func(l): return l[0])
	if modos.size() == 3 and modos[1] == "LIVIANO" and sin.size() > 0:
		v.add_child(K.texto("Sin medir, porque todavía no tienen versión liviana: %s." % ", ".join(sin), 19, K.SUAVE))
	v.add_child(K.texto("Sacale una captura a esta pantalla y mandala por el chat.", 24, K.FUERTE, 700))
	if datos.has("f:0"):
		var d := VBoxContainer.new()
		d.position = Vector2(940, 130)
		d.add_theme_constant_override("separation", 8)
		add_child(d)
		d.add_child(K.texto("QUÉ FRENA  ·  oficinas, mapa completo", 20, K.FUERTE, 700))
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
	var b := K.boton("VOLVER AL MENÚ", "atras", Vector2(280, 56), "fuerte", 22)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func(): fin.emit())
	v.add_child(b)
