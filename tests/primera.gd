extends Node
## 1.ª PERSONA jugada de verdad: fotos por arma y por situación, y control de que la cámara nunca queda a menos de 3 cm de un triángulo del arma o de los brazos.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/primera.tscn -- <carpeta> <arma,arma,…|todas> [situaciones,…] [i/n]
## Un arma con piezas: ak47+mira_holo+silenciador. Con «nightfall[:módulo]» como 5.º argumento, en la torre (si no, en el laboratorio).
## Situaciones: cadera mira paso corre tiro recarga:<k> vacia:<k> hombro cambio:<k> inclina alza:<cm> culatazo:<k> ciclo:<c> granada:<k> cuchillo punos medir
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var g
var out := ""
var peor := {}
func _cuadros(n: int) -> void:
	for k in n:
		await get_tree().process_frame
func _foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	Opt.vista = 1
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	if a.size() > 4:
		g.map_script = load("res://systems/torre/torre_map.gd")
		g.map_estilo = "mapa"
		g.map_id = "nightfall"
		g.map_variante = "8:5"
		g.modo = "incursion"
		g.modo_n = 0
	add_child(g)
	if a.size() > 4:
		g.partida.sin_premio = true
		g.partida.set_process(false)
	await get_tree().create_timer(0.6).timeout
	g.controller.set_physics_process(false)
	g.hud.oculto = true
	g.hud._layout()
	var queda = null                                       # «rival» entre las situaciones: deja uno parado adelante
	for e in get_tree().get_nodes_in_group("enemies"):
		if queda == null and a.size() > 2 and "rival" in a[2].split(","):
			queda = e
		else:
			e.queue_free()
	g.npcs = g.npcs.filter(func(n): return n == queda)
	if g.partida:
		g.partida.gente = [g.partida.yo]
	var p = g.player
	p.global_position = Vector3(37, 0, 15)
	p.aim_dir = Vector2(-1, 0)
	if a.size() > 4:
		var q := a[4].split(":")
		for i in g.map.insts:
			if i.mod.id == (q[1] if q.size() > 1 else "oficinas"):
				var r: Array = i.mod.d.ambientes[int(q[2]) if q.size() > 2 else 0].rect
				p.global_position = i.xf * Vector3(lerpf(r[0], r[2], 0.15), float(i.mod.d.ambientes[int(q[2]) if q.size() > 2 else 0].y) + 0.05, (r[1] + r[3]) * 0.5)
				p.aim_dir = Vector2(1, 0) if (i.xf.basis * Vector3.RIGHT).x > 0 else Vector2(-1, 0)
				g.map.set_focus(p.global_position)
				g.map.enfocar(g.map.piso_de(p.global_position.y), true)
				if q.size() > 3: g.map.llave_luz(i, int(q[2]), p)
				break
	if queda != null:
		queda.visible = true
		queda.process_mode = Node.PROCESS_MODE_INHERIT
		queda.global_position = p.global_position + p.aim_world() * 6.0 + Vector3(0.9, 0, 0.9)
		queda.aim_dir = -p.aim_dir
		for k in 20: await get_tree().physics_frame
	var ids: Array = Firearm.all_stats().keys() if a[1] == "todas" else Array(a[1].split(","))
	ids = ids.filter(func(q): return Firearm.all_stats().has(str(q).get_slice("+", 0)))
	if a.size() > 3:
		var q := a[3].split("/")
		ids = range(int(q[0]), ids.size(), int(q[1])).map(func(i): return ids[i])
	var sit: Array = Array(a[2].split(",")) if a.size() > 2 else ["cadera", "mira"]
	for id in ids:
		p.equip_now("fists")
		var pz := {}
		for q in str(id).split("+").slice(1):
			pz[str(PZ.ficha(q).s)] = q
		p.dar_arma("primary", str(id).get_slice("+", 0), pz)
		p.equip_now("primary")
		var w: Firearm = p.weapon()
		w.mag = w.mag_cap()
		w.reserve = 200
		await _cuadros(4)
		g.brazos._baja = 0.0
		for s in sit:
			await _situacion(str(s), id, w)
	if "medir" in sit:
		var l := peor.keys()
		l.sort_custom(func(x, y): return peor[x][0] < peor[y][0])
		print("LIBRE mínimo %.1f cm en %d armas; las peores: %s" % [peor[l[0]][0] * 100.0, l.size(), ", ".join(l.slice(0, 6).map(func(q): return "%s %.1f (%s)" % [q, peor[q][0] * 100.0, peor[q][1]]))])
	get_tree().quit()

func _situacion(s: String, id: String, w: Firearm) -> void:
	var p = g.player
	var b = g.brazos
	var n := s.split(":")
	var k := float(n[1]) if n.size() > 1 else 0.0
	var nom := "%s_%s" % [id, s.replace(":", "")]
	g._ads = false
	p.inp.move = Vector2.ZERO
	match n[0]:
		"cadera", "sinc":                                # sinc: se le sacó el cargador
			if n[0] == "sinc":
				w.set_meta("sin_carg", true)
				w.mag = 0
			await _cuadros(6)
			await _foto(nom)
		"luz":                                           # la linterna prendida
			p.linterna = true
			await _cuadros(10)
			await _foto(nom)
			p.linterna = false
		"mira":
			g._ads = true
			await _cuadros(26)
			await _foto(nom)
			g._ads = false
			await _cuadros(20)
		"alza":                                          # alza:<cm>: la misma foto con el ojo corrido en altura (para buscar el centro del visor)
			var m0: Vector3 = b._a.mira
			b._a.mira = m0 + Vector3(0, k * 0.01, 0)
			g._ads = true
			await _cuadros(18)
			await _foto(nom + "_mira")
			g._ads = false
			b._a.mira = m0
			await _cuadros(4)
		"paso", "corre":
			p.global_position = Vector3(45, 0, 15)
			for j in 40:
				p.inp.move = Vector2(0, 0.5 if n[0] == "paso" else 1.0)
				await get_tree().physics_frame
			await _foto(nom)
			p.inp.move = Vector2.ZERO
			p.global_position = Vector3(37, 0, 15)
			await _cuadros(25)
		"tiro":
			p.inp.fire = true
			await get_tree().physics_frame
			await get_tree().process_frame
			await _foto(nom)
			p.inp.fire = false
			await _cuadros(20)
		"rafaga", "rafagamira":                          # rafaga:<cuadro>: tirando sin soltar, la foto a los <cuadro> cuadros (el retroceso)
			g._ads = n[0] == "rafagamira"
			await _cuadros(30)
			p.inp.fire = true
			await _cuadros(int(n[1]))
			await _foto(nom)
			p.inp.fire = false
			g._ads = false
			w.mag = w.mag_cap()
			await _cuadros(60)
		"recarga", "vacia":
			w.mag = 0 if n[0] == "vacia" else 1
			w.start_reload()
			b._rec = {}
			for j in 6:
				if b._rec.is_empty():
					await get_tree().process_frame
			if b._rec.is_empty():
				print("SIN RECARGA ", id)
				return
			w.reload_t = float(b._rec.total) * (1.0 - k)
			get_tree().paused = true
			g.brazos.process_mode = Node.PROCESS_MODE_ALWAYS
			await _cuadros(5)
			await _foto(nom)
			get_tree().paused = false
			w.cancel_reload()
			w.mag = w.mag_cap()
			await _cuadros(4)
		"ciclo":
			w.cycle_left = w.interval() * 0.8
			p._cycle_len = w.cycle_left
			w.cycle_left *= 1.0 - k
			get_tree().paused = true
			g.brazos.process_mode = Node.PROCESS_MODE_ALWAYS
			await _cuadros(3)
			await _foto(nom)
			get_tree().paused = false
			w.cycle_left = 0.0
		"culatazo":
			p._start_proc("culatazo", 1.1, {})
			p._proc.t = k * 1.1
			get_tree().paused = true
			g.brazos.process_mode = Node.PROCESS_MODE_ALWAYS
			await _cuadros(3)
			await _foto(nom)
			get_tree().paused = false
			p._proc = {}
			await _cuadros(3)
		"hombro":
			p.shoulder_left = true
			await _cuadros(60)
			await _foto(nom)
			p.shoulder_left = false
			await _cuadros(50)
		"cambio":                                        # cambio:<k>: a mitad del cambio de hombro (0…1), del derecho al izquierdo
			p.shoulder_left = true
			var tope := 200
			while tope > 0 and (b._cambio < k or b._cambio <= 0.0) and b._de_lado > 0.0:
				tope -= 1
				await _cuadros(1)
			await _foto(nom)
			await _cuadros(50)
			p.shoulder_left = false
			await _cuadros(50)
		"inclina":
			g._lean_val = -1.0
			await _cuadros(60)
			await _foto(nom)
			g._lean_val = 0.0
			await _cuadros(50)
		"cuchillo", "punos":
			p.equip_now("knife" if n[0] == "cuchillo" else "fists")
			await _cuadros(30)
			await _foto(nom)
			p.equip_now("primary")
			await _cuadros(20)
		"hud":
			g.hud.oculto = false
			g.hud.touch_mode = true
			g.hud._layout()
			await _cuadros(8)
			await _foto(nom)
			g.hud.oculto = true
			g.hud._layout()
		"ropa":
			p.character_id = n[1]
			b.vestir()
			await _cuadros(4)
			await _foto(nom)
			p.character_id = "oliver"
			b.vestir()
		"granada":
			p._grenade_hold = true
			await _cuadros(30)
			await _foto(nom)
			p._grenade_hold = false
			await _cuadros(25)
		"medir":
			await _medir(id, w)

## Distancia de la cámara al triángulo más cercano del arma (y a los vértices de los brazos) en cada situación.
func _medir(id: String, w: Firearm) -> void:
	var b = g.brazos
	var tri: PackedVector3Array = []
	for mi in b._a.n.find_children("*", "MeshInstance3D", true, false):
		for v in (mi as MeshInstance3D).mesh.get_faces():
			tri.append((mi as MeshInstance3D).transform * v)
	get_viewport().disable_3d = true                 # sólo cuentas: no hace falta dibujar
	var celdas := {}                                  # triángulos por celda de 5 cm con su caja: se saltean las celdas que no pueden mejorar el mínimo
	for i in range(0, tri.size(), 3):
		var c := Vector3i(((tri[i] + tri[i + 1] + tri[i + 2]) / 3.0 / 0.05).floor())
		if not celdas.has(c):
			celdas[c] = [AABB(tri[i], Vector3.ZERO), PackedInt32Array()]
		celdas[c][0] = (celdas[c][0] as AABB).expand(tri[i]).expand(tri[i + 1]).expand(tri[i + 2])
		celdas[c][1].append(i)
	peor[id] = [9.0, ""]
	var prueba := func(sit: String) -> void:
		var inv: Transform3D = b.wx.affine_inverse()
		var o: Vector3 = inv.origin
		for ce in celdas.values():
			var ca: AABB = ce[0]
			if o.clamp(ca.position, ca.end).distance_to(o) >= peor[id][0]:
				continue
			for i in ce[1]:
				var d := _cerca_tri(o, tri[i], tri[i + 1], tri[i + 2]).distance_to(o)
				if d < peor[id][0]:
					peor[id] = [d, sit]
		for br in [b._der, b._izq]:
			for h in ["Mano", "Antebrazo2", "Antebrazo1"]:
				var d2: float = br.sk.get_bone_global_pose(br.i[h]).origin.length() - 0.05
				if d2 < peor[id][0]:
					peor[id] = [d2, sit + " brazo"]
	await _cuadros(2)
	prueba.call("cadera")
	g._ads = true
	await _cuadros(26)
	prueba.call("mira")
	for t in 8:
		b._tiro(4.0)
		await get_tree().process_frame
		prueba.call("mira tirando")
	g._ads = false
	for t in 14:
		await get_tree().process_frame
		prueba.call("bajando la mira")
	for t in 10:
		b._tiro(5.0)
		await get_tree().process_frame
		prueba.call("cadera tirando")
	for vacia in [false, true]:
		w.mag = 0 if vacia else 1
		w.start_reload()
		b._rec = {}
		for j in 6:
			if b._rec.is_empty():
				await get_tree().process_frame
		get_tree().paused = true
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		for t in 20:
			w.reload_t = float(b._rec.total) * (1.0 - t / 20.0)
			await get_tree().process_frame
			prueba.call("recarga %.2f" % (t / 20.0))
		get_tree().paused = false
		w.cancel_reload()
		w.mag = w.mag_cap()
	g.player._start_proc("culatazo", 1.1, {})
	get_tree().paused = true
	for t in 16:
		g.player._proc.t = 1.1 * t / 16.0
		await get_tree().process_frame
		prueba.call("culatazo %.2f" % (t / 16.0))
	get_tree().paused = false
	g.player._proc = {}
	for t in 12:
		b._corre = t / 11.0
		await get_tree().process_frame
		prueba.call("carrera")
	b._corre = 0.0

static func _cerca_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-16:
		n = n.normalized()
		var q := p - n * (p - a).dot(n)
		if (b - a).cross(q - a).dot(n) >= 0.0 and (c - b).cross(q - b).dot(n) >= 0.0 and (a - c).cross(q - c).dot(n) >= 0.0:
			return q
	var m := Geometry3D.get_closest_point_to_segment(p, a, b)
	for s in [[b, c], [c, a]]:
		var r := Geometry3D.get_closest_point_to_segment(p, s[0], s[1])
		if r.distance_squared_to(p) < m.distance_squared_to(p):
			m = r
	return m
