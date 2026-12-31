extends Node3D
## PASTIZAL ALTO de los mapas armados (dueño 31/12/2026): esconde a los operadores, se abre por donde pasa cada uno y vuelve solo. Sin viento.
## Una mata repetida por instancias, en lotes de 6 m: el que no entra en la vista no se dibuja, el lejano usa una mata más simple del mismo alto, y sólo el que
## tiene a alguien cerca calcula cómo se dobla. En los «claros» (elipses) el pasto llega a la cintura.
## `tapa` = la regla para los rivales: tampoco ven a través (bot_tactico._ver). Sin class_name (paquete de código).

static var actual = null                 ## el pastizal de la partida, o null
const LOTE := 6.0
const CERCA := 6.5                       ## m: hasta acá la mata fina
const VEN_CUERPO := 3.2                  ## m de pasto que deja ver un cuerpo; si se mueve, un poco más (las matas lo delatan)
const VEN_CABEZA := 7.0                  ## m de puntas que dejan ver la cabeza de uno parado
const MAX := 24
const SHADER := preload("res://systems/map/pasto.gdshader")

var alto := 1.72
var bajo := 0.92
var claros: Array = []
var rect := Rect2()
var juego
var _p := {}
var _quieto: ShaderMaterial
var _vivo: ShaderMaterial
var _lotes: Array = []                   ## [Rect2, [MultiMeshInstance3D, MultiMeshInstance3D], ¿vivo?]
var _rastro: Array = []                  ## [lugar, cuándo]
var _paso := {}                          ## quién → [último lugar, metros desde el último roce]
var _voces: Array = []
var _sones: Array = []
var _t := 0.0

func armar(p: Dictionary, r: Rect2, tapados: Array, dir: String) -> void:
	_p = p
	rect = r
	alto = float(p.get("alto", alto))
	bajo = float(p.get("bajo", bajo))
	claros = p.get("claros", [])
	actual = self
	_quieto = ShaderMaterial.new()
	_quieto.shader = SHADER
	_vivo = ShaderMaterial.new()
	_vivo.shader = SHADER
	if p.has("hoja"):
		var im: Texture2D = load(dir + str(p.hoja) + ".webp")
		_quieto.set_shader_parameter("hoja", im)
		_vivo.set_shader_parameter("hoja", im)
	var mallas := [_mata(15, 2, 0.9), _mata(5, 1, 2.9)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var nx := ceili(r.size.x / LOTE)
	var nz := ceili(r.size.y / LOTE)
	var tl := Vector2(r.size.x / nx, r.size.y / nz)
	for i in nx:
		for j in nz:
			var q := Rect2(r.position + Vector2(i, j) * tl, tl)
			var c := q.get_center()
			var tr: Array = []
			for k in int(tl.x * tl.y * float(p.get("densidad", 5.0))):
				var w := q.position + Vector2(rng.randf(), rng.randf()) * tl
				var giro := rng.randf() * TAU
				var var_ := rng.randf_range(0.84, 1.14)
				if tapados.any(func(b): return b.has_point(w)):
					continue
				var h := altura(w.x, w.y) / alto
				tr.append(Transform3D(Basis(Vector3.UP, giro).scaled(Vector3(1.0, h * var_, 1.0)), Vector3(w.x - c.x, 0.0, w.y - c.y)))
			var par := []
			for v in 2:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mallas[v]
				mm.instance_count = tr.size()
				for k in tr.size():
					mm.set_instance_transform(k, tr[k])
				var m := MultiMeshInstance3D.new()
				m.multimesh = mm
				m.material_override = _quieto
				m.position = Vector3(c.x, 0.0, c.y)
				m.custom_aabb = AABB(Vector3(-tl.x * 0.5 - 0.5, 0.0, -tl.y * 0.5 - 0.5), Vector3(tl.x + 1.0, 2.2, tl.y + 1.0))
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
				if v == 0:
					m.visibility_range_end = CERCA
				else:
					m.visibility_range_begin = CERCA
				add_child(m)
				par.append(m)
			_lotes.append([q.grow(1.0), par, false])
	for n in p.get("roce", []):
		if ResourceLoader.exists(dir + str(n) + ".wav"):
			_sones.append(load(dir + str(n) + ".wav"))
	for i in (6 if not _sones.is_empty() else 0):
		var s := AudioStreamPlayer3D.new()
		s.max_distance = 22.0
		s.unit_size = 3.0
		add_child(s)
		_voces.append(s)

func _exit_tree() -> void:
	if actual == self:
		actual = null

func tono(c: Color) -> void:
	for m in [_quieto, _vivo]:
		m.set_shader_parameter("tono", Vector3(c.r, c.g, c.b))

## Qué alto tiene el pasto ahí (0 afuera). El borde de un claro sube en medio metro.
func altura(x: float, z: float) -> float:
	if not rect.has_point(Vector2(x, z)):
		return 0.0
	var k := 1.0
	for c in claros:
		var d := Vector2((x - float(c[0])) / float(c[2]), (z - float(c[1])) / float(c[3])).length()
		k = minf(k, smoothstep(0.92, 1.12, d + 0.07 * sin(x * 2.3 + z * 1.7)))
	return lerpf(bajo, alto, k)

## Metros de ese tramo que van por adentro del pasto.
func _adentro(a: Vector3, b: Vector3) -> float:
	var l := a.distance_to(b)
	var n := maxi(ceili(l / 0.6), 1)
	var hay := 0
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		if p.y < altura(p.x, p.z):
			hay += 1
	return l * hay / n

## ¿El pasto le tapa a `ojo` ese operador? Lo mismo que ve el jugador: parado asoma la cabeza; agachado o de lejos, nada.
static func tapa(ojo: Vector3, quien) -> bool:
	if actual == null or not is_instance_valid(actual):
		return false
	var p: Vector3 = quien.global_position
	var h: float = {"stand": 1.70, "crouch": 1.18, "prone": 0.40}.get(str(quien.posture), 1.70)
	var corre: float = clampf((quien.velocity as Vector3).length() / 3.0, 0.0, 1.0)
	if actual._adentro(ojo, p + Vector3(0, h * 0.72, 0)) <= VEN_CUERPO * (1.0 + 0.6 * corre):
		return false
	return actual._adentro(ojo, p + Vector3(0, h, 0)) > VEN_CABEZA * (1.0 + 0.4 * corre) * (1.0 if h > 1.5 else 0.5)

## ¿El pasto corta esa línea? Para lo que sólo mira lugares: dónde reaparecer, qué bases se ven.
static func corta(a: Vector3, b: Vector3) -> bool:
	return actual != null and is_instance_valid(actual) and actual._adentro(a, b) > VEN_CABEZA

func _process(dt: float) -> void:
	_t += dt
	if juego == null or juego.player == null or not is_instance_valid(juego.player):
		return
	var l: Array = [juego.player] + get_tree().get_nodes_in_group("enemies")
	var de: Vector3 = juego.camera.global_position if juego.camera else juego.player.global_position
	_rastro = _rastro.filter(func(q): return _t - q[1] < 2.4)
	var r: Array = []                                              # [qué tan lejos, vec4]
	for a in l:
		if not is_instance_valid(a) or not a is Node3D or not a.is_inside_tree():
			continue
		var p: Vector3 = a.global_position
		var d := p.distance_squared_to(de)
		if d > 625.0 and a != juego.player:
			continue
		r.append([d - 9.0, Vector4(p.x, p.y, p.z, 0.85)])
		_rozar(a, p)
	for q in _rastro:
		var e: float = _t - q[1]
		r.append([q[0].distance_squared_to(de) + e * 4.0, Vector4(q[0].x, q[0].y, q[0].z, 0.62 * exp(-e * 1.5) * (0.75 + 0.25 * cos(e * 7.0)))])      # vuelve hamacándose
	r.sort_custom(func(x, y): return x[0] < y[0])
	r.resize(mini(r.size(), MAX))
	var v := PackedVector4Array()
	for q in r:
		v.append(q[1])
	for o in _lotes:
		var hay := false
		for q in v:
			if (o[0] as Rect2).has_point(Vector2(q.x, q.z)):
				hay = true
				break
		if hay != o[2]:
			o[2] = hay
			for m in o[1]:
				m.material_override = _vivo if hay else _quieto
	_vivo.set_shader_parameter("cuantos", v.size())
	v.resize(MAX)
	_vivo.set_shader_parameter("cuerpos", v)
	_vivo.set_shader_parameter("hora", _t)

## Deja el rastro y suena: más fuerte cuanto más rápido; agachado, casi nada.
func _rozar(a: Node3D, p: Vector3) -> void:
	var id := a.get_instance_id()
	if not _paso.has(id):
		_paso[id] = [p, 0.0]
		return
	var u: Array = _paso[id]
	var m := Vector2(p.x - u[0].x, p.z - u[0].z).length()
	if m < 0.45:
		return
	u[0] = p
	if m > 3.0:                                                       # reapareció en otro lado
		return
	_rastro.append([p, _t])
	u[1] += m
	var v := (a.get("velocity") as Vector3).length() if a.get("velocity") != null else 1.0
	if u[1] > (1.5 if v > 2.5 else 1.0) and not _voces.is_empty() and altura(p.x, p.z) > 0.0:
		u[1] = 0.0
		for s in _voces:
			if not s.playing:
				s.stream = _sones[randi() % _sones.size()]
				s.global_position = p + Vector3.UP * 0.8
				s.pitch_scale = randf_range(0.85, 1.15)
				s.volume_db = lerpf(-20.0, -7.0, clampf(v / 4.0, 0.0, 1.0)) - (4.0 if a == juego.player else 0.0)
				s.play()
				break

## Con «hoja» el color sale de la foto: 8 hojas de 1/16 a la izquierda para la mata fina, 4 manojos de 1/8 a la derecha para la lejana.
func _mata(hojas: int, tramos: int, ancho: float) -> ArrayMesh:
	var pal: Array = _p.get("colores", ["6f7a45", "85854f", "5d6a3b"])
	var con: bool = _p.has("hoja")
	var punta := Color(str(_p.get("punta", "cdbb86"))).srgb_to_linear()
	var r := RandomNumberGenerator.new()
	r.seed = 3 + hojas
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in hojas:
		var g := TAU * (i + r.randf()) / hojas
		var p := Vector3(cos(g), 0, sin(g)) * r.randf_range(0.03, 0.24)
		var cae := Vector3(cos(g + r.randf_range(-0.8, 0.8)), 0, sin(g + r.randf_range(-0.8, 0.8))) * r.randf_range(0.10, 0.42)
		var al := r.randf_range(1.45, 2.05)
		var s := Vector3(-sin(g + 0.6), 0, cos(g + 0.6)) * r.randf_range(0.022, 0.036) * ancho
		var col := Color(str(pal[r.randi() % pal.size()])).srgb_to_linear() * r.randf_range(0.7, 1.1)
		if con:
			col = Color(1.0, r.randf_range(0.96, 1.0), r.randf_range(0.92, 1.0)) * r.randf_range(0.74, 1.12)
		var uw := 0.0625 if tramos > 1 else 0.125
		var uc: float = (r.randi() % 8 + 0.5) * uw if tramos > 1 else 0.5 + (r.randi() % 4 + 0.5) * uw
		var pt := func(t: float) -> Vector3: return p + Vector3.UP * al * (t - 0.10 * t * t) + cae * t * t
		for k in tramos:
			var t0 := float(k) / tramos
			var t1 := float(k + 1) / tramos
			var a: Vector3 = pt.call(t0)
			var b: Vector3 = pt.call(t1)
			var s0 := s * (1.0 - t0 * t0 * 0.8)
			var s1 := s * (1.0 - t1 * t1 * 0.8)
			for v in ([a - s0, a + s0, b] if k == tramos - 1 else [a - s0, a + s0, b + s1, a - s0, b + s1, b - s1]):
				var h: float = v.y / al
				st.set_color(col if con else col.lerp(punta, h * h * 0.55))  # la punta, seca
				st.set_uv(Vector2(uc + clampf((v - pt.call(h)).dot(s) / s.length_squared(), -1.0, 1.0) * uw * 0.46, 1.0 - h * 0.985))
				st.add_vertex(v)
	st.index()
	return st.commit()
