extends Node
## EFECTOS SUELTOS (autoload «Fx»): el fogonazo de la boca, los pedacitos de vidrio y la marca que deja cada bala en la pared. El humo, las llamas, la
## estela y las bocanadas son de systems/fx/humo.gd; la sangre, de blood.gd. Todo sale de grupos fijos: en plena partida no se crea nada.

const POOL := {"glass": 4, "muzzle": 6}
const MARCAS := 48

var _pools := {}                       ## tipo → Array[CPUParticles3D]
var _idx := {}
var _marcas: MultiMesh                 ## las 48 marcas son UN dibujo (hasta la 0.99.19 cada una era uno, con su propio material)
var _n := 0

## Se llama al cargar un mapa: los nodos viven dentro del mundo.
func attach(mundo: Node3D) -> void:
	var raiz := Node3D.new()
	raiz.name = "FxPool"
	raiz.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF     # se ponen a mano en el punto justo: con interpolación se los veía viajar
	mundo.add_child(raiz)
	for kind in POOL:
		_pools[kind] = []
		_idx[kind] = 0
		for i in POOL[kind]:
			var p := _hacer(kind)
			raiz.add_child(p)
			_pools[kind].append(p)
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	_marcas = MultiMesh.new()
	_marcas.transform_format = MultiMesh.TRANSFORM_3D
	_marcas.mesh = q
	_marcas.instance_count = MARCAS
	_marcas.visible_instance_count = 0
	_marcas.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1500, 4000))
	_n = 0
	var mi := MultiMeshInstance3D.new()
	mi.name = "Marcas"
	mi.multimesh = _marcas
	mi.material_override = _mat_marca()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(mi)
	var sangre := Blood.new()
	sangre.name = "Sangre"
	raiz.add_child(sangre)

static func _redondel(g: Gradient) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t

func _mat_marca() -> StandardMaterial3D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.6, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0.05, 0.04, 0.03, 0.95), Color(0.12, 0.1, 0.08, 0.5), Color(0, 0, 0, 0)])
	var m := StandardMaterial3D.new()
	m.albedo_texture = _redondel(g)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.render_priority = 1
	return m

var _suave: Texture2D
func _hacer(kind: String) -> CPUParticles3D:
	if _suave == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_suave = _redondel(g)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _suave
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new()
	q.material = m
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.direction = Vector3(0, 0, 1)
	if kind == "glass":
		m.albedo_color = Color(0.84, 1.02, 1.14, 0.8)
		q.size = Vector2(0.05, 0.05)
		p.amount = 24
		p.lifetime = 0.9
		p.spread = 70.0
		p.initial_velocity_min = 1.5
		p.initial_velocity_max = 5.0
		p.gravity = Vector3(0, -9.8, 0)
	else:
		m.albedo_color = Color(1.2, 0.96, 0.48, 1.0)
		q.size = Vector2(0.22, 0.22)
		p.amount = 5
		p.lifetime = 0.06
		p.spread = 12.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 3.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.3
	p.set_meta("n", p.amount)
	return p

static func _mira(d: Vector3) -> Basis:
	return Basis.looking_at(-d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)

## Suelta un efecto en ese punto, hacia `dir` (la normal de la superficie o el chorro).
func emit(kind: String, pos: Vector3, dir := Vector3.UP, scale := 1.0) -> void:
	var arr: Array = _pools.get(kind, [])
	if arr.is_empty() or not is_instance_valid(arr[_idx[kind]]):       # el grupo quedó de un mapa anterior ya liberado
		return
	var p: CPUParticles3D = arr[_idx[kind]]
	_idx[kind] = (_idx[kind] + 1) % arr.size()
	p.global_position = pos
	if dir.length_squared() > 0.0001:
		p.global_basis = _mira(dir.normalized())
	var quiere := maxi(2, int(float(p.get_meta("n")) * Settings.level_mult(Settings.particles) * scale))
	if p.amount != quiere:
		p.amount = quiere
	p.restart()
	p.emitting = true

func muzzle(pos: Vector3, dir: Vector3) -> void:
	emit("muzzle", pos, dir)

## La marca de una bala en la pared o en el piso. Cuando están las 48, la más vieja deja su lugar.
func mark(pos: Vector3, normal: Vector3) -> void:
	if _marcas == null:
		return
	var n := normal.normalized()
	_marcas.set_instance_transform(_n % MARCAS, Transform3D(_mira(n).scaled(Vector3.ONE * randf_range(0.7, 1.3)), pos + n * 0.012))
	_n += 1
	_marcas.visible_instance_count = mini(_n, MARCAS)

## Detrás de la pantalla de carga se dibuja uno de cada cosa: el teléfono prepara cada dibujo la primera vez que lo ve, y eso no puede caer en pleno tiroteo.
func calentar(p: Vector3, hacia: Vector3) -> void:
	emit("glass", p, Vector3.UP, 0.3)
	muzzle(p, Vector3.UP)
	mark(p, hacia)
	Blood.instance.calentar(p)

func enfriar() -> void:
	_n = 0
	_marcas.visible_instance_count = 0
	var l: Array = Blood.instance.enfriar()
	for k in _pools:
		l += _pools[k]
	for q: CPUParticles3D in l:
		if q.emitting:
			q.emitting = false
			q.amount += 1                      # cambiar la cantidad borra las que vuelan (el próximo uso la vuelve a poner)
