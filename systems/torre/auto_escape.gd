extends Node3D
## AUTO PARA ESCAPAR (MERIDIANO): uno de los cinco autos livianos (tools/mapas/autos_escape.py) puesto en una plaza vacía del estacionamiento. Se abre sólo con SU llave.
## Arrancarlo hace ruido y tarda; después sale solo por la calle, la rampa y el portón. Lo maneja systems/modes/salidas.gd. Sin class_name (paquete de código).

const MOD := preload("res://systems/torre/modulo.gd")
const PUERTA := preload("res://systems/torre/puerta.gd")
const ARRANCA_S := 8.6                 ## lo que tarda en arrancar (dos intentos fallidos y el tercero prende)

var torre
var id := ""
var ficha := {}                        ## {nombre, patente, ejes, zr, rueda, goma, largo, ancho, alto, color, cuenta}
var plaza := ""                        ## «B33»
var s                                  ## el sector donde está
var estado := "quieto"                 ## quieto · arranca · sale · fuera
var quien = null                       ## quién lo está arrancando
var t := 0.0
var _ruedas: Array = []                ## [Node3D (dobla), MeshInstance3D (gira), adelante]
var _mats: Array = []                  ## [material, zona]
var _luces: Array = []                 ## [MeshInstance3D, adelante]
var _guino := 0.0
var visto := 0.0                       ## s que queda marcado en la pantalla después de contestar
var alarma := false                    ## algunos la tienen puesta (dueño 27/12/2026): suena si se lo abre sin sacarla antes con la llave
var forzado := false                   ## ya le revisaron la guantera
var suena := 0.0                       ## s que faltan de alarma
var _suena_n := 0.0
var _choque: StaticBody3D
var _son: AudioStreamPlayer3D
var _curva: Curve3D
var _d := 0.0
var _v := 0.0
var _tapados := PackedInt32Array()
var _m

func poner(torre_, id_: String, sector, pl: Dictionary) -> void:
	torre = torre_
	id = id_
	s = sector
	plaza = str(pl.n)
	_m = MOD.de("auto_" + id)
	ficha = _m.d.auto
	name = "Auto_" + id
	var yaw := -deg_to_rad(float(pl.r)) + (PI if s.giro else 0.0)
	transform = Transform3D(Basis(Vector3.UP, yaw), s.xf * Vector3(float(pl.c[0]), float(pl.c[1]), float(pl.c[2])))
	position += transform.basis.x * maxf(float(ficha.largo) * 0.5 - 2.35, 0.0)      # los largos asoman la trompa: la cola no se mete en la pared

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sombra()
	for zid in _m.orden_z:
		var z: Dictionary = _m.zonas[zid]
		var mat := PUERTA.material(z.on if z.on != null else z.on_b)
		_mats.append([mat, z])
		if float(z.rect[1]) < 2.0:                              # la carrocería
			add_child(_malla(z.malla, mat))
			continue
		for i in 4:                                            # la rueda se horneó una vez, en (0, r, 5) con la cara de afuera hacia +z
			var lado := 1.0 if i % 2 == 0 else -1.0
			var eje := i / 2
			var n := Node3D.new()
			n.position = Vector3(float(ficha.ejes[eje]), float(ficha.rueda), lado * (float(ficha.zr[eje]) + 0.012 - float(ficha.goma) * 0.5))
			var g := Node3D.new()
			var mi := _malla(z.malla, mat)
			mi.position = Vector3(0, -float(ficha.rueda), -5.0)
			g.add_child(mi)
			var vuelta := Node3D.new()                         # del otro lado, media vuelta
			vuelta.rotation.y = 0.0 if lado > 0.0 else PI
			vuelta.add_child(g)
			n.add_child(vuelta)
			add_child(n)
			_ruedas.append([n, g, eje == 1, lado])
	for q in [[1.0, Color(1.0, 0.93, 0.78)], [-1.0, Color(1.0, 0.16, 0.08)]]:
		for z in [-1.0, 1.0]:
			_luces.append([_brillo(Vector3(q[0] * (float(ficha.largo) * 0.5 + 0.03), 0.66, z * float(ficha.ancho) * 0.36), q[1]), q[0] > 0.0])
	_choque = StaticBody3D.new()
	_choque.collision_layer = 1
	_choque.collision_mask = 0
	_choque.set_meta("surface", "metal")
	for q in [[Vector3(float(ficha.largo), 0.72, float(ficha.ancho)), Vector3(0, 0.56, 0)], [Vector3(float(ficha.largo) * 0.46, 0.55, float(ficha.ancho) * 0.82), Vector3(-0.2, float(ficha.alto) - 0.28, 0)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = q[0]
		cs.shape = bs
		cs.position = q[1]
		_choque.add_child(cs)
	add_child(_choque)
	_son = AudioStreamPlayer3D.new()
	_son.unit_size = 9.0
	_son.max_distance = 75.0
	_son.bus = "SFX"
	_son.position = Vector3(float(ficha.ejes[1]), 0.7, 0)
	add_child(_son)
	_tapar_camino(true)
	_trazar()

func _malla(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.set_meta("no_tech", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return mi

static var _halo: GradientTexture2D
static var _mancha: GradientTexture2D

## Un faro prendido: un brillo chico, sin luz de verdad.
func _brillo(p: Vector3, c: Color) -> MeshInstance3D:
	if _halo == null:
		_halo = GradientTexture2D.new()
		_halo.width = 32
		_halo.height = 32
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(0.5, 0.0)
		_halo.gradient = Gradient.new()
		_halo.gradient.set_color(0, Color(1, 1, 1, 1))
		_halo.gradient.set_color(1, Color(1, 1, 1, 0))
	var q := QuadMesh.new()
	q.size = Vector2(0.62, 0.42)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _halo
	m.albedo_color = c
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var mi := _malla(q, m)
	mi.position = p
	mi.visible = false
	add_child(mi)
	return mi

## El estacionamiento se horneó con la plaza vacía: la sombra de abajo es una mancha.
func _sombra() -> void:
	if _mancha == null:
		_mancha = GradientTexture2D.new()
		_mancha.width = 64
		_mancha.height = 64
		_mancha.fill = GradientTexture2D.FILL_SQUARE
		_mancha.fill_from = Vector2(0.5, 0.5)
		_mancha.fill_to = Vector2(0.5, 0.0)
		_mancha.gradient = Gradient.new()
		_mancha.gradient.set_color(0, Color(0, 0, 0, 0.82))
		_mancha.gradient.set_color(1, Color(0, 0, 0, 0))
		_mancha.gradient.add_point(0.62, Color(0, 0, 0, 0.72))
	var q := QuadMesh.new()
	q.size = Vector2(float(ficha.largo) + 0.5, float(ficha.ancho) + 0.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _mancha
	var mi := _malla(q, m)
	mi.rotation.x = -PI * 0.5
	mi.position.y = 0.012
	add_child(mi)

## Donde está el auto no se camina (y cuando se va, sí).
func _tapar_camino(on: bool) -> void:
	var a: AStar3D = s.mod.nav.a
	if on:
		var inv := global_transform.affine_inverse()
		var P: PackedVector3Array = s.mod.nav.p
		for i in P.size():
			var q: Vector3 = inv * (s.xf * P[i])
			if absf(q.x) < float(ficha.largo) * 0.5 + 0.30 and absf(q.z) < float(ficha.ancho) * 0.5 + 0.30 and absf(q.y) < 0.5 and not a.is_point_disabled(i):
				a.set_point_disabled(i, true)
				_tapados.append(i)
	else:
		for i in _tapados:
			a.set_point_disabled(i, false)
		_tapados.clear()

## De la plaza a la calle, por la rampa y hasta el portón. `radio` = lo cerrado de las curvas; `pasa` = cuánto se pasa del medio de la calle antes de doblar.
func _trazar(radio := 3.2, pasa := 0.0) -> void:
	var e = null
	for o in torre.insts:
		if o.mod.d.get("rampa") is Array:
			e = o
	if e == null:
		return
	var R: Array = e.mod.d.rampa
	var f := global_transform.basis.x
	var p := global_position
	var calle := p.z
	var md := 1e9
	for z in s.mod.d.calles:                                   # la calle que tiene adelante
		var w: float = (s.xf * Vector3(0, 0, float(z))).z
		var d: float = (w - p.z) * signf(f.z)
		if d > 0.0 and d < md:
			md = d
			calle = w
	var r0: Vector3 = e.xf * Vector3(R[0][0], R[0][1], R[0][2])
	var l := [p + f * float(ficha.ejes[0]), Vector3(p.x, p.y, calle + pasa * signf(f.z)), Vector3(r0.x, p.y, calle)]
	for q in R:
		var w: Vector3 = e.xf * Vector3(q[0], q[1], q[2])
		if w.z > calle + 0.5:
			l.append(w)
	_curva = Curve3D.new()
	_curva.bake_interval = 0.15
	_curva.add_point(l[0])
	for i in range(1, l.size() - 1):
		var a: Vector3 = l[i] - l[i - 1]
		var b: Vector3 = l[i + 1] - l[i]
		if a.length() < 0.2 or b.length() < 0.2:
			continue
		var r: float = minf(radio, minf(a.length(), b.length()) * 0.48)
		if a.normalized().dot(b.normalized()) > 0.9:
			_curva.add_point(l[i])
			continue
		_curva.add_point(l[i] - a.normalized() * r, Vector3.ZERO, a.normalized() * r * 0.55)
		_curva.add_point(l[i] + b.normalized() * r, -b.normalized() * r * 0.55, Vector3.ZERO)
	_curva.add_point(l[-1] - Vector3(0, 0, float(ficha.largo) * 0.5 - float(ficha.ejes[1]) + 0.12))      # la trompa llega justo al portón

## Dónde queda el auto cuando el eje de adelante va por el metro d.
func _pose(d: float) -> Transform3D:
	var L := largo_salida()
	var a := _curva.sample_baked(minf(d, L))
	var b := _curva.sample_baked(minf(d, L) - (float(ficha.ejes[1]) - float(ficha.ejes[0])))
	var x := (a - b).normalized()
	var z := x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, z.cross(x), z), b - x * float(ficha.ejes[0]))

## Prueba curvas más cerradas y más abiertas hasta dar con una que no roce ninguna columna ni ningún auto estacionado.
func _elegir_curva() -> void:
	var sh := BoxShape3D.new()
	sh.size = Vector3(float(ficha.largo) - 0.2, 0.5, float(ficha.ancho))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	q.exclude = [_choque.get_rid()]
	var esp := get_world_3d().direct_space_state
	var mejor := [3.2, 0.0]
	var mc := 9999
	for k in 20:
		var r: Array = [[3.2, 2.7, 2.2, 1.8][k % 4], (k / 4) * 0.4]
		_trazar(r[0], r[1])
		var c := 0
		var d := float(ficha.ejes[1]) - float(ficha.ejes[0]) + 0.5
		while d < largo_salida() - 0.5:
			q.transform = _pose(d) * Transform3D(Basis(), Vector3(0, 0.95, 0))
			c += int(not esp.intersect_shape(q, 1).is_empty())
			d += 0.35
		if c < mc:
			mc = c
			mejor = r

		if c == 0:
			return
	_trazar(mejor[0], mejor[1])

func largo_salida() -> float:
	return _curva.get_baked_length() if _curva != null else 0.0

## La llave: contesta con las luces y dos pitidos.
func contestar() -> void:
	_guino = 0.9
	visto = 4.0
	_tocar("nf_auto_llave", -2.0, 1.0)

const ALARMA_S := 16.0
## Suena, titila y la oye medio edificio. `b`: el que la hizo saltar.
func saltar(b) -> void:
	if not alarma:
		return
	alarma = false
	suena = ALARMA_S
	_suena_n = 0.0
	set_meta("salto", b)
func callar() -> void:
	alarma = false
	suena = 0.0
func _alarma(dt: float) -> void:
	suena -= dt
	_suena_n -= dt
	if _suena_n <= 0.0 and suena > 0.4:
		_suena_n = 1.6
		if estado != "arranca":
			_tocar("nf_auto_alarma", 5.0, tono())
		else:
			Sfx.play("nf_auto_alarma", global_position + Vector3.UP, 3.0, tono())
		NoiseBus.emit_noise(global_position, 62.0, null)
	if estado == "quieto":
		_ver_luces(suena > 0.0 and fmod(suena, 0.5) < 0.26)

func _tocar(n: String, vol: float, tono: float) -> void:
	var st: AudioStream = Sfx._pick(n)
	if st == null:
		return
	_son.stream = st
	_son.volume_db = vol
	_son.pitch_scale = tono
	_son.play()

func tono() -> float:
	return {"rugido": 0.80, "patagon": 0.86, "lucero": 1.10, "pampero": 1.04}.get(id, 1.0)

func arrancar(b) -> bool:
	if estado != "quieto":
		return false
	estado = "arranca"
	quien = b
	t = 0.0
	_tocar("nf_auto_arranque", 2.0, 1.0)
	return true

## Se alejó o lo bajaron antes de que prendiera.
func apagar() -> void:
	if estado != "arranca":
		return
	estado = "quieto"
	quien = null
	_son.stop()
	_ver_luces(false)

func salir() -> void:
	_elegir_curva()
	estado = "sale"
	t = 0.0
	_d = float(ficha.ejes[1]) - float(ficha.ejes[0])
	_v = 0.0
	_choque.collision_layer = 0
	_tapar_camino(false)
	_tocar("nf_auto_sale", 2.0, tono())
	_ver_luces(true)

func _ver_luces(on: bool) -> void:
	for q in _luces:
		q[0].visible = on

func _exit_tree() -> void:
	if not _tapados.is_empty():
		_tapar_camino(false)

func _process(dt: float) -> void:
	if estado == "fuera":
		return
	visible = estado == "sale" or torre._montados.has(s) and torre.piso == s.piso
	if visible:
		for q in _mats:
			if q[1].on == null:
				_m.pedir(2)
				_m.recibir()
			elif q[0].get_shader_parameter("img") != q[1].on:
				q[0].set_shader_parameter("img", q[1].on)
		if estado != "sale":
			var am: Array = torre.ambiente(global_position + Vector3.UP * 0.5)
			var c: Color = torre._de_puerta(torre.tinte_de(am[0], am[1])) if am[1] >= 0 else Color.WHITE
			for q in _mats:
				q[0].set_shader_parameter("luz", c)
	visto = maxf(visto - dt, 0.0)
	if _guino > 0.0:
		_guino -= dt
		_ver_luces(_guino > 0.0 and fmod(0.9 - _guino, 0.42) < 0.24)
	if suena > 0.0 and estado != "sale":
		_alarma(dt)
	if estado == "arranca":
		t += dt
		if t > ARRANCA_S * 0.72:
			_ver_luces(true)
	elif estado == "sale":
		_andar(dt)

func _andar(dt: float) -> void:
	t += dt
	var L := largo_salida()
	var gira := _curva.sample_baked(minf(_d + 2.2, L)).direction_to(_curva.sample_baked(minf(_d + 3.4, L))).dot(global_transform.basis.x)
	_v = move_toward(_v, lerpf(5.4, 10.5, clampf((gira - 0.72) / 0.26, 0.0, 1.0)), dt * 5.2)      # en la curva levanta el pie
	_d += _v * dt
	global_transform = _pose(_d)
	var x := global_transform.basis.x
	var tan_ := _curva.sample_baked(minf(_d, L - 0.4)).direction_to(_curva.sample_baked(minf(_d + 0.4, L)))
	var dobla := clampf(x.signed_angle_to(tan_, Vector3.UP), -0.6, 0.6)
	for q in _ruedas:
		if q[2]:
			q[0].rotation.y = dobla
		q[1].rotation.z -= _v * dt / float(ficha.rueda) * q[3]
	if _d >= L:                                               # revienta el portón de chapa y chau
		estado = "fuera"
		visible = false
		Sfx.play("nf_auto_porton", global_position, 4.0)
