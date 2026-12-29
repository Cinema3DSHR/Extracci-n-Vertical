extends Node
## FOTOS DE LOS OBJETOS (assets/equipo/ic_<id>.webp): el mismo modelo y el mismo sombreado que en la partida.
## xvfb-run -a -s "-screen 0 640x640x24" godot --path . --rendering-driver opengl3 tools/objetos/iconos.tscn -- <carpeta de objetos.py | -> [equipo] [municion] [solo:<id>] [a:<carpeta de salida>]
const EQUIPO := preload("res://systems/actor/equipo.gd")
const SH := preload("res://systems/render/objeto.gdshader")
const VISTAS := {                       ## desde dónde se saca la foto (x = izquierda del modelo, y = arriba, z = adelante) y cuánto se gira en el plano
	"_": [Vector3(0.50, 0.42, 1.0), 0.0], "g_frag": [Vector3(0.55, 0.18, 1.0), -14.0], "g_smoke": [Vector3(0.55, 0.30, 1.0), -14.0], "g_stun": [Vector3(0.55, 0.25, 1.0), -14.0],
	"g_incendiary": [Vector3(0.55, 0.30, 1.0), -14.0], "inj_life": [Vector3(0.42, 0.1, 1.0), -45.0], "inj_adrenaline": [Vector3(0.42, 0.1, 1.0), -45.0], "surgical_kit": [Vector3(0.18, 1.0, 0.62), -14.0],
	"torniquete": [Vector3(0.18, 0.75, 1.0), -18.0], "mine": [Vector3(0.35, 0.25, 1.0), 0.0], "c4": [Vector3(0.5, 0.25, 1.0), -38.0], "oro_monedas": [Vector3(0.1, 0.85, 1.0), 0.0], "joyas": [Vector3(0.1, 0.95, 1.0), 0.0],
	"reloj": [Vector3(0.28, 0.42, 1.0), -8.0], "cuadro": [Vector3(0.35, 0.10, 1.0), 0.0], "documentos": [Vector3(0.30, 0.15, 1.0), -10.0], "placa_video": [Vector3(0.40, 0.45, 1.0), -14.0], "ram": [Vector3(0.40, 0.50, 1.0), -14.0],
	"telefono": [Vector3(0.40, 0.10, 1.0), -14.0], "whisky": [Vector3(0.35, 0.18, 1.0), -8.0], "cobre": [Vector3(0.3, 0.85, 1.0), 0.0], "cigarros": [Vector3(0.45, 0.85, 1.0), 0.0], "prototipo": [Vector3(0.4, 1.0, 1.0), 0.0], "maletin": [Vector3(0.35, 0.75, 1.0), 0.0], "servidor_nucleo": [Vector3(0.45, 1.0, 1.0), 0.0], "muestra": [Vector3(0.30, 0.45, 1.0), 0.0], "billetera": [Vector3(0.35, 1.2, 1.0), 0.0], "caja_seg": [Vector3(0.45, 0.6, 1.0), 0.0], "camara": [Vector3(0.45, 0.25, 1.0), 0.0],
	"tarjeta_boveda": [Vector3(0.25, 0.32, 1.0), -10.0], "tarjeta_bunker": [Vector3(0.25, 0.32, 1.0), -10.0], "oro_lingote": [Vector3(0.45, 0.95, 1.0), 0.0], "placa_rep": [Vector3(0.45, 0.1, 1.0), -6.0], "herramienta": [Vector3(-1.0, 0.25, 0.55), 0.0]}
var salida := "res://assets/equipo"
var solo := ""

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for x in a:
		if x.begins_with("solo:"):
			solo = x.substr(5)
		if x.begins_with("a:"):
			salida = x.substr(2)
	if a[0] != "-":
		for f in DirAccess.get_files_at(a[0]):
			if f.ends_with(".glb") and f.begins_with("o_"):
				var id := f.trim_prefix("o_").trim_suffix(".glb")
				if solo == "" or id in solo.split(","):
					await foto(id, suelto(a[0], id), VISTAS.get(id, VISTAS._), 0.95)
	if "equipo" in a:
		for id in ["pack_1", "pack_2", "pack_3", "pack_4", "helmet_1", "helmet_2", "helmet_3", "helmet_4", "belt_1", "belt_2", "belt_3", "vest_1", "vest_2", "vest_3", "vest_4"]:
			var n := EQUIPO.pieza(id, "coyote")
			if n and (solo == "" or id in solo.split(",")):
				await foto(id, n, [Vector3(-0.55, 0.32, -0.8) if id.begins_with("pack") else (Vector3(0.5, 0.55, 1.0) if id.begins_with("belt") else Vector3(0.75, 0.28, 0.8)), 0.0], 0.98)
		for q in [["lateral_1", "placa_4", Vector3(0.75, 0.35, 0.9)], ["cuello_1", "placa_3", Vector3(0.45, 0.35, -0.9)], ["hombros_1", "placa_2", Vector3(0.35, 0.65, 0.9)], ["ingle_1", "placa_1", Vector3(0.45, 0.12, 0.9)]]:
			if solo == "" or solo == q[0]:
				var n := Node3D.new()
				n.add_child(EQUIPO.pieza(q[1], "coyote"))
				if q[0] == "hombros_1":                               # el par
					var o := EQUIPO.pieza(q[1], "coyote")
					o.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.10, 0, -0.10))
					(n.get_child(0) as Node3D).transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.13, 0, 0.02))
					n.add_child(o)
				await foto(q[0], n, [q[2], 0.0], 0.96)
	if "piezas" in a:
		var pd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/piezas.json"))
		for id in pd:
			if str(id).begins_with("_") or (solo != "" and not id in solo.split(",")):
				continue
			var n := Node3D.new()
			for q in ([["carg_cuello", 0.030], ["carg_tambor", 0.0]] if id == "carg_tambor" else [[pd[id].get("m", id), 0.0]]):
				var o := EQUIPO.objeto(q[0], false)
				o.set_instance_shader_parameter("tono", Vector3(0.86, 0.86, 0.88))
				o.position.y = q[1]
				n.add_child(o)
			await foto("pz_" + id, n, [Vector3(1.0, 0.35, 0.55) if str(pd[id].s) in ["mira", "boca", "cano", "culata"] else (Vector3(-0.85, -0.10, -1.0) if str(pd[id].s) == "laser" and id != "laser_v" else Vector3(1.0, 0.25, 0.75)), 0.0], 0.94)
	if "balas" in a:
		await paradas()
	if "municion" in a:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ammo.json"))
		for c in d.calibers:
			for t in d.types:
				if solo == "" or solo == c:
					await foto("mun_%s_%s" % [c, t], cartuchos(c, t, d.calibers[c]), [Vector3(0.0, 0.10, 1.0), 0.0], 0.93, 192)
	get_tree().quit()

func suelto(dir: String, id: String) -> Node3D:
	var g := GLTFDocument.new()
	var st := GLTFState.new()
	g.append_from_file("%s/o_%s.glb" % [dir, id], st)
	var r := g.generate_scene(st)
	var mi: MeshInstance3D = r if r is MeshInstance3D else r.find_children("*", "MeshInstance3D", true, false)[0]
	var o := MeshInstance3D.new()
	o.mesh = mi.mesh
	r.free()
	var m := ShaderMaterial.new()
	m.shader = SH
	for q in ["c", "n"]:
		var im := Image.load_from_file("%s/o_%s_%s.png" % [dir, id, q])
		im.generate_mipmaps()
		m.set_shader_parameter("tex_" + q, ImageTexture.create_from_image(im))
	o.material_override = m
	return o

func foto(id: String, n: Node3D, vista: Array, zoom: float, lado := 256) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(lado * 3, lado * 3)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	vp.add_child(n)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.near = 0.001
	vp.add_child(c)
	var pts := PackedVector3Array()
	for mi: MeshInstance3D in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			for p in (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				pts.append(mi.global_transform * p)
	c.look_at_from_position((vista[0] as Vector3).normalized() * 3.0, Vector3.ZERO)
	c.rotate_object_local(Vector3.BACK, deg_to_rad(-float(vista[1])))
	var inv := c.global_transform.affine_inverse()
	var r := Rect2()
	for i in pts.size():
		var q := inv * pts[i]
		r = Rect2(q.x, q.y, 0, 0) if i == 0 else r.expand(Vector2(q.x, q.y))
	c.size = maxf(r.size.x, r.size.y) / zoom
	c.translate_object_local(Vector3(r.get_center().x, r.get_center().y, 0))
	for _i in 3:
		await get_tree().process_frame
	var im := vp.get_texture().get_image()
	im.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
	im.save_webp("%s/ic_%s.webp" % [salida, id], true, 0.90)
	vp.queue_free()

# ------------------------------------------------------------------------------------------------ munición: medidas reales de data/ammo.json
const PUNTA := {"std": "cobre", "tr": "naranja", "hp": "cobre", "ap": "negro", "in": "azul", "fl": "plomo"}
const COL := {"laton": [Color(0.80, 0.58, 0.25), 1.0, 0.78], "cobre": [Color(0.76, 0.40, 0.23), 1.0, 0.72], "naranja": [Color(0.92, 0.30, 0.05), 0.0, 0.5], "negro": [Color(0.05, 0.05, 0.06), 0.0, 0.6], "azul": [Color(0.12, 0.32, 0.85), 0.0, 0.5],
	"plomo": [Color(0.42, 0.43, 0.46), 1.0, 0.25], "hueco": [Color(0.05, 0.03, 0.02), 0.0, 0.1], "acero": [Color(0.70, 0.71, 0.73), 1.0, 0.75], "rojo": [Color(0.55, 0.05, 0.04), 0.0, 0.45], "verde": [Color(0.05, 0.28, 0.12), 0.0, 0.45], "gris": [Color(0.20, 0.21, 0.23), 0.0, 0.45]}
static var _m := {}

func liso(k: String) -> ShaderMaterial:
	if not _m.has(k):
		var m := ShaderMaterial.new()
		m.shader = SH
		var a := Image.create(4, 4, false, Image.FORMAT_RGB8)
		a.fill(COL[k][0])
		var b := Image.create(4, 4, false, Image.FORMAT_RGBF)
		b.fill(Color(0.5, 0.5, 0.5 * COL[k][1] + 0.47 * COL[k][2]))
		m.set_shader_parameter("tex_c", ImageTexture.create_from_image(a))
		m.set_shader_parameter("tex_n", ImageTexture.create_from_image(b))
		_m[k] = m
	return _m[k]

func torno(p: Array, mat: String, padre: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for j in p.size() - 1:
		var a: Vector2 = p[j]
		var b: Vector2 = p[j + 1]
		if a.is_equal_approx(b):
			continue
		var e := (b - a).normalized()
		var suave := func(i: int, q: Vector2) -> Vector2:          # normal compartida cuando el quiebre es chico
			if i <= 0 or i >= p.size() - 1:
				return q
			var x := ((p[i] as Vector2) - (p[i - 1] as Vector2)).normalized()
			var y := ((p[i + 1] as Vector2) - (p[i] as Vector2)).normalized()
			if x.dot(y) < 0.80:
				return q
			var z := (x + y).normalized()
			return Vector2(z.y, -z.x)
		var na: Vector2 = suave.call(j, Vector2(e.y, -e.x))
		var nb: Vector2 = suave.call(j + 1, Vector2(e.y, -e.x))
		for i in n:
			var v := []
			for q: Array in [[a, na, i], [b, nb, i], [b, nb, i + 1], [a, na, i + 1]]:
				var w := TAU * float(q[2]) / n
				v.append([Vector3(q[0].x * cos(w), q[0].y, q[0].x * sin(w)), Vector3(q[1].x * cos(w), q[1].y, q[1].x * sin(w)), Plane(-sin(w), 0, cos(w), 1)])
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_normal(v[t][1])
				st.set_tangent(v[t][2])
				st.set_uv(Vector2(0.5, 0.5))
				st.add_vertex(v[t][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = liso(mat)
	padre.add_child(mi)

func cartucho(c: Dictionary, t: String) -> Node3D:
	var o := Node3D.new()
	var R := float(c.d_base) * 0.5
	var N := float(c.d_neck) * 0.5
	var B := float(c.d_bullet) * 0.5
	var L := float(c.case_len)
	var O := float(c.oal)
	if str(c.shape) == "shell" or str(c.name).begins_with("12"):              # cartucho de escopeta: culote de latón y vaina de plástico
		var H := maxf(O, L)
		torno([Vector2(0, 0), Vector2(R * 1.08, 0), Vector2(R * 1.08, 1.4), Vector2(R, 1.6), Vector2(R, H * 0.24), Vector2(R * 0.985, H * 0.245)], "laton", o)
		var pl: String = {"std": "rojo", "tr": "naranja", "hp": "gris", "ap": "negro", "in": "azul", "fl": "verde"}[t]
		torno([Vector2(R * 0.985, H * 0.24), Vector2(R * 0.985, H - 2.0), Vector2(R * 0.93, H - 0.4), Vector2(R * 0.80, H), Vector2(R * 0.72, H - 1.0)], pl, o)
		if t in ["std", "tr", "in"]:
			torno([Vector2(R * 0.74, H - 1.0), Vector2(R * 0.3, H - 2.2), Vector2(0, H - 2.4)], pl, o)
			for k in 6:                                                       # cierre en estrella
				var x := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(R * 0.72, 0.8, 0.9)
				x.mesh = bm
				x.material_override = liso("hueco")
				x.position = Vector3(cos(k * TAU / 6), 0, sin(k * TAU / 6)) * R * 0.38 + Vector3(0, H - 1.7, 0)
				x.rotation.y = -k * TAU / 6
				o.add_child(x)
		else:
			torno([Vector2(R * 0.72, H - 2.5), Vector2(R * 0.70, H + 1.0), Vector2(R * 0.45, H + 4.5), Vector2(0, H + 5.5)], "acero" if t == "ap" else "plomo", o)
		return o
	var rim := R * (1.10 if bool(c.rimmed) else 1.0)
	var p := [Vector2(0, 0), Vector2(rim * 0.94, 0), Vector2(rim, 0.25), Vector2(rim, 1.15), Vector2(R * 0.86, 1.45), Vector2(R * 0.86, 2.1), Vector2(R, 2.8)] if not bool(c.rimmed) else [Vector2(0, 0), Vector2(rim * 0.94, 0), Vector2(rim, 0.25), Vector2(rim, 1.3), Vector2(R, 1.5)]
	if str(c.shape) == "straight" or absf(R - N) < 0.35:
		p.append(Vector2(N, L - 0.3))
	else:
		var hom := L - (N * 2.0 + (R - N) * 1.6)                                # cuerpo cónico, hombro y cuello
		p.append(Vector2(R * 0.95, hom))
		p.append(Vector2(N, hom + (R * 0.95 - N) * 1.7))
		p.append(Vector2(N, L - 0.2))
	p.append(Vector2(N * 0.97, L))
	p.append(Vector2(B, L))
	torno(p, "laton", o)
	var largo := O - L                                                         # la ojiva
	var fino := str(c.shape) != "straight" and largo > B * 2.2
	var og := []
	var K := 14
	for i in K + 1:
		var u := float(i) / K
		var r := B * (pow(1.0 - pow(u, 1.75), 0.80) if fino else sqrt(maxf(1.0 - pow(u, 2.6), 0.0)))
		og.append(Vector2(r, L + largo * (0.10 + 0.90 * u)))
	og.push_front(Vector2(B, L - 0.5))
	var corte := {"std": 1.0, "tr": 0.62, "hp": 0.86 if fino else 0.80, "ap": 0.55, "in": 0.62, "fl": 0.66}[t] as float
	var a := []
	var b := []
	for q: Vector2 in og:
		if q.y <= L + largo * corte:
			a.append(q)
		else:
			if b.is_empty():
				b.append(a[-1])
			b.append(q)
	torno(a, "cobre", o)
	if t == "hp":                                                              # punta hueca: borde y cavidad
		var e: Vector2 = a[-1]
		torno([e, Vector2(e.x * 0.80, e.y + 0.25), Vector2(e.x * 0.62, e.y - 0.1)], "cobre", o)
		torno([Vector2(e.x * 0.66, e.y - 0.05), Vector2(0, e.y - 0.6)], "hueco", o)
	elif not b.is_empty():
		if t == "fl":                                                          # plomo a la vista, chato
			b = b.filter(func(q: Vector2) -> bool: return q.y < L + largo * 0.93)
			b.append(Vector2(0, (b[-1] as Vector2).y + 0.1))
		torno(b, PUNTA[t], o)
	torno([Vector2(0, -0.05), Vector2(R * 0.42, -0.05)], "cobre", o)
	return o

## UNA BALA PARADA de cada calibre y tipo, todas en una lámina (assets/equipo/balas.webp) con el recorte de cada una en data/balas.json: la que muestran los
## cargadores (dueño 29/12/2026: «meter las balas reales en los cargadores… parada a un costado»).  … iconos.tscn -- - balas
func paradas() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ammo.json"))
	var tmp := salida
	salida = OS.get_user_data_dir()
	var lam := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	var o := {}
	var x := 0
	var y := 0
	for c in d.calibers:
		for t in d.types:
			var n := Node3D.new()
			n.add_child(cartucho(d.calibers[c], t))
			(n.get_child(0) as Node3D).rotation.z = -PI * 0.5       # acostada: así el latón agarra la luz de arriba; después se para
			n.scale = Vector3.ONE * 0.01
			await foto("bala", n, [Vector3(0.0, 0.35, 1.0), 0.0], 0.99, 128)
			var im := Image.load_from_file(salida + "/ic_bala.webp")
			im.convert(Image.FORMAT_RGBA8)
			im.rotate_90(COUNTERCLOCKWISE)
			var r := im.get_used_rect()
			if x + r.size.x > 1024:
				x = 0
				y += 130
			lam.blit_rect(im, r, Vector2i(x, y))
			o["%s_%s" % [c, t]] = [x, y, r.size.x, r.size.y]
			x += r.size.x + 2
	salida = tmp
	lam.crop(1024, y + 128)
	lam.save_webp(salida + "/balas.webp", true, 0.92)
	FileAccess.open("res://data/balas.json", FileAccess.WRITE).store_string(JSON.stringify(o))
	print("BALAS ", o.size(), " ", lam.get_size())
func cartuchos(c: String, t: String, d: Dictionary) -> Node3D:
	var o := Node3D.new()
	var paso := float(d.d_base) * (1.16 if bool(d.rimmed) else 1.08)
	for k in 3:
		var n := cartucho(d, t)
		n.position = Vector3((k - 1) * paso, (1 - k) * paso * 0.30 - float(d.oal) * 0.5, -absf(k - 1) * 1.5)
		o.add_child(n)
	var g := Node3D.new()
	g.add_child(o)
	o.rotation = Vector3(0.0, 0.0, deg_to_rad(-42.0))
	g.scale = Vector3.ONE * 0.01
	return g
