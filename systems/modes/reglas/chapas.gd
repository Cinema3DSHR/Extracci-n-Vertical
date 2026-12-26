extends "res://systems/modes/reglas/regla.gd"
## BAJA CONFIRMADA: cada caído suelta su chapa. Si la levanta un rival, vale un punto; si la levanta un compañero, se niega. Las bajas solas no suman.
## La chapa cae siempre donde se puede llegar caminando (el punto más cercano de la red) y se va a los 30 s. Todas se dibujan juntas, en un solo dibujo.

const DURA := 30.0
const MAXIMO := 20
const RADIO := 1.35
var chapas: Array = []                   ## {p, eq: de quién era, t, de}
var _mm: MultiMeshInstance3D
var _t := 0.0
var _busca := 0.0
var n_conf := 0
var n_neg := 0
var n_vencidas := 0

func empezar() -> void:
	_mm = MultiMeshInstance3D.new()
	_mm.name = "Chapas"
	var q := MultiMesh.new()
	q.transform_format = MultiMesh.TRANSFORM_3D
	q.use_colors = true
	q.mesh = _malla()
	q.instance_count = MAXIMO
	q.visible_instance_count = 0
	_mm.multimesh = q
	_mm.custom_aabb = AABB(Vector3(-200, -40, -200), Vector3(400, 80, 400))
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mm.material_override = mt
	m.juego.add_child(_mm)

## Placa ovalada con su agujero, de 24 cm (más grande que una de verdad: hay que verla de lejos).
static func _malla() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fuera := []
	var dentro := []
	for i in 16:
		var a := TAU * i / 16.0
		var c := Vector2(cos(a), sin(a))
		fuera.append(Vector3(c.x * 0.085, c.y * 0.085 + signf(c.y) * 0.05, 0.0))
		dentro.append(Vector3(c.x * 0.022, c.y * 0.022 + 0.09, 0.0))
	for z in [0.008, -0.008]:
		for i in 16:
			var j := (i + 1) % 16
			for q in [[fuera[i], 1.0], [fuera[j], 1.0], [dentro[j], 0.55], [fuera[i], 1.0], [dentro[j], 0.55], [dentro[i], 0.55]]:
				var k: float = q[1] * (1.0 if z > 0.0 else 0.8)
				st.set_color(Color(k, k, k))
				st.add_vertex(q[0] + Vector3(0, 0, z))
	return st.commit()

func cayo(b, por, _info: Dictionary) -> void:
	var p: Vector3 = b.pos()
	var i: int = m.nav.cerca(p)
	if i < 0:
		i = m.nav.a.get_closest_point(p)
	if i < 0:
		return
	chapas.append({"p": m.nav.p[i], "eq": b.eq, "t": DURA, "de": b.nombre, "por": por, "niega": m._rng.randf() < 0.4})
	if chapas.size() > MAXIMO:
		chapas.pop_front()
	for o in m.gente:                                          # los que estén cerca lo piensan de nuevo ya
		if o.vivo and o.pos().distance_to(p) < 16.0:
			o.orden_t = minf(o.orden_t, m._rng.randf_range(0.2, 0.9))
	if por != null and por.vivo:                               # el que lo bajó va a buscar lo suyo
		por.orden_t = minf(por.orden_t, 0.3)

func tic(dt: float) -> void:
	_t += dt
	for c in chapas:
		c.t -= dt
	n_vencidas += chapas.filter(func(c): return c.t <= 0.0).size()
	chapas = chapas.filter(func(c): return c.t > 0.0)
	_busca -= dt
	if _busca <= 0.0:
		_busca = 0.1
		for c in chapas.duplicate():
			for b in m.gente:
				if b.vivo and b.pos().distance_squared_to(c.p) < RADIO * RADIO and (b.eq != c.eq or b == m.yo or b.orden.get("chapa") == c):      # un compañero que sólo pasa por arriba no la niega
					_levanta(b, c)
					break
	var mm := _mm.multimesh
	mm.visible_instance_count = chapas.size()
	for i in chapas.size():
		var c: Dictionary = chapas[i]
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _t * 2.4 + i), c.p + Vector3.UP * (0.95 + sin(_t * 2.6 + i) * 0.06)))
		mm.set_instance_color(i, (m.COLOR[2] if c.eq == 2 else m.COLOR[1]) if c.t > 5.0 or fmod(c.t, 0.5) < 0.3 else Color.WHITE)

func _levanta(b, c: Dictionary) -> void:
	chapas.erase(c)
	if b.eq == c.eq:
		n_neg += 1
		b.puntos += 50
		if b == m.yo:
			m.juego.hud.toast("CHAPA NEGADA")
	else:
		n_conf += 1
		m.sumar(b.eq, 1.0)
		b.puntos += 60
		if b == m.yo:
			m.juego.hud.toast("BAJA CONFIRMADA")
	if b == m.yo:
		preload("res://systems/audio/espacio.gd").sonar("nf_mochila", b.pos() + Vector3.UP, -9.0, 1.5, 3.0, b.a)

func orden(b) -> Dictionary:
	var mejor := {}
	var md := 38.0
	for c in chapas:
		var d: float = b.pos().distance_to(c.p) + absf(b.pos().y - (c.p as Vector3).y) * 3.0
		if c.eq == b.eq:                                       # negar la de un compañero: a veces, y sólo si queda a mano (si la niegan siempre, nadie suma)
			if not c.niega or d > 9.0:
				continue
			d = d * 1.5 + 6.0
		elif c.por == b:
			d *= 0.6
		for o in m.gente:                                      # si ya va otro más cerca, que vaya ése
			if o != b and o.vivo and o.eq == b.eq and o.orden.get("chapa") == c:
				d += 14.0
		if d < md:
			md = d
			mejor = c
	return {} if mejor.is_empty() else m._orden("chapa", mejor.p, 0.5, {"chapa": mejor, "entra": 5.0})

func orden_vale(_b, o: Dictionary) -> bool:
	return not o.has("chapa") or o.chapa in chapas

func marcas() -> Array:
	var r := []
	for c in chapas:
		if m.yo.pos().distance_to(c.p) < 30.0:
			r.append({"p": c.p + Vector3.UP * 1.35, "icono": "chapa", "col": m.COLOR[int(c.eq)], "chica": true})
	return r

func medir() -> Dictionary:
	return {"confirmadas": n_conf, "negadas": n_neg, "vencidas": n_vencidas}
