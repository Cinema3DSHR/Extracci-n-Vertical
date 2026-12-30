extends Node
## SESIÓN DE FOTOS de las especialidades y habilidades (dueño 30/12/2026: «no lo dejes en letras vacías… mi operador corriendo, una mira, un botiquín, un radarcito»).
## El operador, las armas y el edificio de verdad. Después tools/ui/fotos_operador.sh las achica a systems/ui/fotos/op_*.webp.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --fixed-fps 60 --rendering-driver opengl3 tests/operador_fotos.tscn -- <carpeta> [id,id,…]
const GameS := preload("res://systems/core/c90_game.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const TRAMPA := preload("res://systems/weapons/trampa.gd")
const SENT := preload("res://systems/ui/sentidos_hud.gd")
## en: sector · ropa · arma · cam: [adelante, costado, alto] desde el operador · ve: alto al que mira · fov · mueve: joystick (x, y) · ojos: 1.ª persona
const T := {
	"veloz": {"en": "subte", "semilla": 3, "ropa": ["helmet_1", "vest_2", "belt_2"], "arma": "mp5_1", "cam": [1.5, 1.9, 0.7], "ve": 0.9, "fov": 46, "mueve": [0, 1], "pique": true},
	"fondo": {"en": "t02_o", "ropa": ["gorro_1", "vest_1", "belt_2"], "arma": "none", "cam": [0.3, 2.5, 0.8], "ve": 0.95, "fov": 44, "mueve": [0, 1], "pique": true},
	"trampero": {"en": "banco", "trampa": true},
	"escucha": {"en": "t25_o", "ropa": ["oidos_2", "cara_2", "vest_2"], "arma": "mp5_1", "cam": [0.75, 0.75, 1.50], "ve": 1.43, "fov": 36},
	"oido": {"en": "laboratorio", "ropa": ["oidos_1", "ojos_1", "vest_1"], "arma": "m4a1", "cam": [0.30, -0.95, 1.50], "ve": 1.45, "fov": 34},
	"carga": {"en": "subte", "ropa": ["helmet_3", "vest_3", "belt_3", "pack_7"], "arma": "ak47", "cam": [-1.75, 0.95, 1.45], "ve": 1.15, "fov": 46},
	"carga_h": {"en": "t12_o", "ropa": ["helmet_1", "vest_3", "belt_3", "pack_4"], "arma": "ak47", "cam": [-0.4, 2.0, 1.15], "ve": 1.05, "fov": 44, "mueve": [0, 0.6]},
	"medico": {"en": "t21_e", "cosa": [["medkit", 0, 0, 180], ["inj_life", 0.16, 0.03, 60], ["bandage", -0.16, 0.03, 20]]},
	"tirador": {"en": "t15_e", "ropa": ["helmet_3", "ojos_3", "vest_3"], "arma": "sniper_2+mira_larga", "cam": [1.15, 0.42, 1.50], "ve": 1.47, "fov": 34, "apunta": true},
	"fantasma": {"en": "t24_o", "ropa": ["cara_3", "helmet_5", "vest_2", "belt_2"], "arma": "mp5_1+silenciador", "cam": [1.9, 0.8, 0.95], "ve": 0.85, "fov": 42, "agacha": true, "luz": 0.45, "mueve": [0, 0.3]},
	"mira": {"en": "t24_o", "ojos": true, "arma": "m4a1+mira_holo", "apunta": true},
	"punteria": {"en": "galeria_o", "ropa": ["helmet_3", "vest_3"], "ojos": true, "arma": "sniper_2+mira_larga", "apunta": true, "rival": 14.0},
	"control": {"en": "cochera_e", "ojos": true, "arma": "ak47", "tira": true},
	"frio": {"en": "t18_e", "ropa": ["cara_5", "helmet_5", "vest_3", "cuello_2"], "arma": "m4a1", "cam": [1.0, 0.45, 1.48], "ve": 1.40, "fov": 36},
	"recarga": {"en": "laboratorio", "ojos": true, "arma": "ak47", "recarga": 0.36},
	"cambio": {"en": "cochera_e", "ropa": ["helmet_1", "vest_2", "belt_3"], "arma": "ak47", "corta": true, "cam": [1.35, 1.0, 1.5], "ve": 1.28, "fov": 42},
	"hombro": {"en": "super", "ropa": ["helmet_3", "vest_2", "belt_2"], "arma": "m4a1", "cam": [1.7, -0.75, 1.4], "ve": 1.22, "fov": 42, "zurdo": true},
	"manos": {"en": "t02_o", "ojos": true, "arma": "ak47", "cura": ["bandage", "brazo_i", 0.62]},
	"paso_mira": {"en": "electronica", "ropa": ["helmet_3", "vest_3", "belt_3"], "arma": "m4a1+mira_holo", "cam": [2.2, 0.6, 1.2], "ve": 1.02, "fov": 42, "apunta": true, "mueve": [0, 0.7]},
	"agachado": {"en": "super", "ropa": ["helmet_1", "vest_2", "belt_2"], "arma": "mp5_1", "cam": [1.5, 1.7, 0.75], "ve": 0.72, "fov": 44, "agacha": true, "mueve": [0, 1]},
	"sigilo": {"en": "t10_o", "ropa": ["vest_1"], "arma": "mp5_1", "cam": [1.05, 0.75, 0.22], "ve": 0.20, "fov": 44, "mueve": [0, 0.35]},
	"perfil": {"en": "t12_o", "ropa": ["guilli_2", "cara_1"], "arma": "sniper_2", "cam": [1.7, 0.7, 0.8], "ve": 0.78, "fov": 42, "agacha": true, "luz": 0.55},
	"aguante": {"en": "t21_e", "ropa": ["cara_1", "vest_4", "cuello_2", "belt_2"], "arma": "none", "cam": [1.15, 0.45, 1.30], "ve": 1.25, "fov": 42, "venda": true},
	"radar": {"en": "t25_o", "radar": true}}
var g
var p
var cam: Camera3D
var out := ""
func _f(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame
func _foto(n: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

## Un lugar con aire alrededor y fondo largo del lado que mira la cámara.
func _lugar(s, d: Dictionary) -> Array:
	var pts: PackedVector3Array = s.mod.nav.p
	var e: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var mej := []
	var nota := -1.0
	var c: Array = d.get("cam", [2.0, 0.6, 1.2])
	for i in 900:
		var q: Vector3 = s.xf * pts[randi() % pts.size()]
		var ad := Vector3.FORWARD.rotated(Vector3.UP, (randi() % 8) * PI / 4.0)
		var co := ad.cross(Vector3.UP)
		var o := q + Vector3.UP * float(d.get("ve", 1.2))
		var ojo := q + ad * float(c[0]) + co * float(c[1]) + Vector3.UP * float(c[2])
		if d.get("ojos", false):
			ojo = o
		var libre := func(a: Vector3, b: Vector3) -> float:
			var h := e.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1 | 16))
			return a.distance_to(b) if h.is_empty() else a.distance_to(h.position)
		if not d.get("ojos", false) and libre.call(o, ojo + (ojo - o).normalized() * 0.3) < o.distance_to(ojo) + 0.25:
			continue
		var mira := ad if d.get("ojos", false) else (o - ojo).normalized()
		mira.y = 0.0
		mira = mira.normalized()
		var ll := 0.0
		for k in [-0.35, 0.0, 0.35]:
			ll += minf(libre.call(o, o + mira.rotated(Vector3.UP, k) * 14.0), 14.0 if d.has("rival") or d.get("ojos", false) else 8.0)
		var cerca := 9.0
		for k in 8:
			cerca = minf(cerca, libre.call(q + Vector3.UP * 0.5, q + Vector3.UP * 0.5 + Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0) * 1.2))
		var al: float = libre.call(q + Vector3.UP * 0.3, q + Vector3.UP * 0.3 + ad * 3.0)
		var no := ll + (4.0 if cerca > 0.7 else 0.0) + (al if d.has("mueve") else 0.0) + randf()
		if cerca > 0.4 and no > nota:
			nota = no
			mej = [q, ad, co]
	return mej

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	Opt.vista = 3
	g = GameS.new()
	g.map_script = load("res://systems/torre/mundo_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "29:5"
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	g.partida.sin_premio = true
	while g.camera == null or g.player == null or g.controller == null: await get_tree().process_frame
	g.controller.set_physics_process(false)
	g.partida.set_process(false)
	g.partida.set_physics_process(false)
	g.hud_layer.visible = false
	cam = Camera3D.new()
	cam.near = 0.04
	add_child(cam)
	p = g.player
	p.protegido = 9999.0
	for b in g.partida.gente:
		if b != g.partida.yo:
			b.a.global_position.y -= 300
	for id in (a[1].split(",") if a.size() > 1 else T.keys()):
		seed(int(a[2]) if a.size() > 2 else int(T[id].get("semilla", hash(id))))
		await _una(id, T[id])
	print("FOTOS LISTAS")
	get_tree().quit()

func _una(id: String, d: Dictionary) -> void:
	var s = g.map._por[d.en]
	p.inp.move = Vector2.ZERO
	p.inp.crouch = false
	g.hud.crouch_toggle = false
	g._ads = false
	p.estira = false
	p._proc = {}
	p.injuries.cerrar_todo()
	if d.has("ropa"):
		EQUIPO.vestir(p, EQUIPO.de_piezas(d.ropa.map(func(x): return Gear.piece(x))))
	var ar := str(d.get("arma", "none"))
	if ar == "none":
		p.equip_now("fists")
	else:
		var q := ar.split("+")
		var pz := {}
		for x in q.slice(1):
			pz[str(PZ.ficha(x).s)] = x
		p.equip_now("fists")
		p.dar_arma("primary", q[0], pz)
		p.equip_now("primary")
		p.weapon().mag = p.weapon().mag_cap()
		p.weapon().reserve = 200
	if d.get("corta", false):
		p.give_weapon("secondary", "m1911")
		p.equip_now("secondary")
	var c0: Vector3 = s.xf * (s.mod.nav.p as PackedVector3Array)[0]
	p.global_position = c0 + Vector3.UP * 0.05
	g.map.set_focus(c0)
	g.map.enfocar(g.map.piso_de(c0.y), true)
	for ii in s.on.size():
		s.on[ii] = 1
		s.luz[ii] = Vector4(1, 1, 1, 1)
	g.map._repintar(s)
	await _f(20)
	if d.has("cosa") or d.has("radar") or d.has("trampa"):
		await _otra(id, d, s)
		return
	var l := _lugar(s, d)
	if l.is_empty():
		print("sin lugar: ", id)
		return
	var pie: Vector3 = l[0]
	var ad: Vector3 = l[1]
	var co: Vector3 = l[2]
	var en := pie
	if d.has("mueve"):
		en = pie - ad * (1.7 if float(d.mueve[1]) > 0.9 else 0.5)
	p.global_position = en + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.aim_dir = Vector2(ad.x, -ad.z)
	if p.aim_world().dot(ad) < 0.0:
		p.aim_dir = -p.aim_dir
	p.pitch = 0.0
	g.map.set_focus(pie)
	Opt.vista = 1 if d.get("ojos", false) else 3
	p.inp.crouch = d.get("agacha", false)
	g.hud.crouch_toggle = d.get("agacha", false)
	g._ads = d.get("apunta", false)
	if d.get("zurdo", false) and p.has_method("cambiar_hombro"):
		p.cambiar_hombro()
	p._sin_tiro = 0.0 if d.has("tira") or d.get("apunta", false) else 9.0
	await _f(70)
	if d.has("mueve"):
		p.inp.move = Vector2(d.mueve[0], d.mueve[1])
		p.estira = d.get("pique", false)
		for i in 160:
			await get_tree().physics_frame
			if (p.global_position - pie).dot(ad) >= 0.0: break
	if d.get("rival", 0.0) > 0.0:
		var b = g.partida.gente.filter(func(x): return x != g.partida.yo)[0]
		b.a.process_mode = Node.PROCESS_MODE_DISABLED
		b.a.global_position = pie + ad * float(d.rival)
		b.a.visible = true
	if d.has("cura"):
		p.inventory.add(d.cura[0], 1)
		p.injuries.sangrar(p, d.cura[1], 1.0, "mixamorig_LeftForeArm", p.global_position + Vector3.UP, Vector3.BACK)
		p.CURA.usar(p, d.cura[0])
		while not p._proc.is_empty() and float(p._proc.t) / float(p._proc.dur) < float(d.cura[2]): await get_tree().physics_frame
	if d.has("recarga"):
		p.weapon().mag = 0
		p.weapon().start_reload()
		await _f(int(float(d.recarga) * p.weapon().reload_t * 60.0))
	if d.has("tira"):
		p.inp.fire = true
		await _f(int(d.get("cuadros", 9)))
	if d.get("ojos", false):
		g.camera.make_current()
	else:
		var c: Array = d.get("cam", [2.0, 0.6, 1.2])
		var b0: Vector3 = p.global_position
		cam.fov = float(d.get("fov", 45))
		cam.global_position = b0 + ad * float(c[0]) + co * float(c[1]) + Vector3.UP * float(c[2])
		cam.look_at(b0 + Vector3.UP * float(d.get("ve", 1.2)))
		cam.make_current()
	if d.has("tira"):                                             # el fogonazo dura un par de cuadros: se saca una tira y se elige
		for i in 8:
			await _foto("%s_%d" % [id, i])
	else:
		await _foto(id)
	p.inp.fire = false
	Opt.vista = 3
	if d.get("zurdo", false) and p.has_method("cambiar_hombro"):
		p.cambiar_hombro()


## Las que no son del operador: el botiquín sobre un mueble, la trampa cruzada en una puerta y el radar (el plano de verdad con las zonas en rojo).
func _otra(id: String, d: Dictionary, s) -> void:
	var e: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var c0: Vector3 = s.xf * (s.mod.nav.p as PackedVector3Array)[0]
	if d.has("cosa"):
		p.visible = false
		var mej := Vector3.ZERO
		var ma := Vector3.ZERO
		var nota := -1.0
		for i in 6000:
			var q: Vector3 = s.xf * (s.mod.nav.p as PackedVector3Array)[randi() % s.mod.nav.p.size()]
			var dd := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
			var m := q + dd * randf_range(0.5, 1.1)
			var alto := func(x: Vector3) -> float:
				var h := e.intersect_ray(PhysicsRayQueryParameters3D.create(x + Vector3.UP * 1.5, x, 1 | 16))
				return -9.0 if h.is_empty() else (h.position as Vector3).y - q.y
			var h0: float = alto.call(m)
			if h0 < 0.65 or h0 > 1.05:
				continue
			var co := dd.cross(Vector3.UP)
			var bien := true
			for w in [co * 0.24, -co * 0.24, dd * 0.14, -dd * 0.10]:
				bien = bien and absf(float(alto.call(m + w)) - h0) < 0.02
			if not bien:
				continue
			var o := m + Vector3.UP * (h0 + 0.35)
			var hh := e.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dd * 9.0, 1 | 16))
			var ll: float = 9.0 if hh.is_empty() else o.distance_to(hh.position)
			if ll > nota:
				nota = ll
				mej = m + Vector3.UP * h0
				ma = dd
		if nota < 0.0:
			print("sin mesa ", id)
			return
		var co := ma.cross(Vector3.UP)
		for x in d.cosa:
			var mi: MeshInstance3D = EQUIPO.objeto(x[0], true)
			add_child(mi)
			var bs := Basis.looking_at(-ma, Vector3.UP).rotated(Vector3.UP, deg_to_rad(float(x[3])))
			if x[0] == "inj_life":
				bs = bs * Basis(Vector3.BACK, PI * 0.5)
			mi.transform = Transform3D(bs, Vector3.ZERO)
			var ab: AABB = mi.transform * mi.mesh.get_aabb()
			mi.global_position = mej + co * float(x[1]) - ma * float(x[2]) + Vector3.UP * (0.006 - ab.position.y)
		cam.fov = 33
		cam.global_position = mej - ma * 0.62 + co * 0.16 + Vector3.UP * 0.34
		cam.look_at(mej + Vector3.UP * 0.07)
		cam.make_current()
		g.map.set_focus(mej - ma * 0.5)
		await _f(10)
		await _foto(id)
		p.visible = true
		return
	p.global_position = c0 + Vector3.UP * 0.05
	if d.has("trampa"):
		p.mej = load("res://systems/actor/especialidades.gd").efecto({}, "trampero", 5)
		p.visible = false
		var i := 0
		for v in s.vivas:
			if v.has("llave"):
				continue
			var nn := Vector3.BACK if str(v.ori) == "h" else Vector3.RIGHT
			for lado in [1.0, -1.0]:
				p.global_position = v.p + nn * 1.5 * lado + Vector3.UP * 0.1
				p.velocity = Vector3.ZERO
				p.aim_dir = Vector2(-nn.x * lado, nn.z * lado)
				if p.aim_world().dot(-nn * lado) < 0.0: p.aim_dir = -p.aim_dir
				p.spec_cd = 0.0
				g.map.set_focus(p.global_position)
				await _f(20)
				var n0 := TRAMPA.puestas.size()
				p.use_specialty()
				await _f(6)
				if TRAMPA.puestas.size() > n0 and i < 6:
					var t: Vector3 = TRAMPA.puestas[-1].global_position
					var cc := nn.cross(Vector3.UP)
					cam.fov = 40
					cam.global_position = Vector3(t.x, v.p.y, t.z) + nn * lado * 1.25 + cc * 0.55 + Vector3.UP * 0.50
					cam.look_at(Vector3(t.x, v.p.y + 0.24, t.z))
					cam.make_current()
					await _foto("%s_%d" % [id, i])
					i += 1
		p.visible = true
		return
	var r := Radar.new()
	r.g = g
	r.p = c0
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var cl := CanvasLayer.new()
	cl.layer = 50
	add_child(cl)
	cl.add_child(r)
	r.size = get_viewport().get_visible_rect().size
	for q in s.mod.nav.p:
		r.pts.append(s.xf * q)
	await _foto(id)
	cl.queue_free()

class Radar extends Control:
	const K := preload("res://systems/ui/kit_ui.gd")
	var g
	var p := Vector3.ZERO
	var pts := []
	func _draw() -> void:
		var c := Color(0.42, 0.86, 0.95)
		draw_rect(Rect2(Vector2.ZERO, size), Color("0a1418"))
		var o := size * Vector2(0.5, 0.54)
		var k := size.y / 21.0
		pts.sort_custom(func(a, b): return a.distance_to(p) < b.distance_to(p))
		p = pts[pts.size() / 2]
		pts.sort_custom(func(a, b): return a.distance_to(p) < b.distance_to(p))
		draw_set_transform(o, 0.42, Vector2.ONE * k)
		draw_set_transform_matrix(Transform2D(0.42, Vector2.ONE * k, 0.0, o) * Transform2D(0.0, Vector2(-p.x, -p.z)))
		SENT.cuartos(self, g.map, p, 22.0)
		draw_set_transform_matrix(Transform2D())
		for i in 4:
			draw_arc(o, size.y * 0.13 * (i + 1), 0, TAU, 90, Color(c, 0.35), 2.0, true)
		for i in 44:                                       # el barrido
			var a := -1.0 - i * 0.022
			draw_colored_polygon(PackedVector2Array([o, o + Vector2.from_angle(a) * size.y * 0.52, o + Vector2.from_angle(a - 0.024) * size.y * 0.52]), Color(c, 0.40 * pow(1.0 - i / 44.0, 1.6)))
		draw_line(o, o + Vector2.from_angle(-1.0) * size.y * 0.52, c, 4.0, true)
		for n in [Vector2(0.20, -0.23), Vector2(-0.27, -0.10), Vector2(0.30, 0.13), Vector2(-0.10, 0.24)]:
			var q: Vector2 = o + n * size.y
			K.disco(self, q, 46.0, Color(1.0, 0.22, 0.16, 0.28))
			K.disco(self, q, 13.0, Color(1.0, 0.25, 0.18))
		draw_colored_polygon(PackedVector2Array([o + Vector2(0, -26), o + Vector2(19, 20), o + Vector2(0, 10), o + Vector2(-19, 20)]), Color.WHITE)
