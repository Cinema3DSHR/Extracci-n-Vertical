extends Node3D
## HUMO EN VEZ DE FUEGO (dueño 25/12/2026: «en vez de ver fuegos de las balas… como un humo… Black Veil… súper fina», «hacen un remolino atrás de cada munición»):
##   * ESTELA: una línea de humo con el remolino adentro, más angosto que la boca del caño por la que salió; se deshace en 0,75 s. Sólo la trazante y la incendiaria brillan.
##   * BOCANADA: en pared, suelo o mueble sale humo del color del material (lámina simulada, tools/fx/humo.py) y saltan pedacitos. Sin chispas ni fuego.
##   * NIEBLA ROJA: el balazo en un cuerpo pulveriza la sangre («como fumigación… lo mismo que humo pero rojo»): una nube finita hacia el que tiró y otra, más larga, por donde sale la bala.
##     Reemplaza las gotas del impacto; las manchas en piso y pared y lo que gotea una herida siguen igual.
## Grupos fijos: cada cosa es un MultiMesh, o sea un dibujo en total por más que tiren ocho personas; cuando no hay nada vivo no se dibuja ni se procesa nada.
## El reloj da la vuelta cada 16 s (los datos por instancia son de media precisión: con un reloj largo el humo iba a los saltos), por eso lo que terminó se apaga.
## El color toma la luz del ambiente (NIGHTFALL a oscuras: humo oscuro). Sin class_name (paquete de código). Lo crea c90_game.

const LENTE := preload("res://systems/actor/lente.gd")
const N_BOCA := 40
const N_ESTELA := 24
const N_SANGRE := 18
const LADO := 0.78                           ## «bajá a la mitad el humo» (dueño 25/12/2026): lado × lado × lo que tapa = 0,49 de lo que era
const TAPA := 0.80
const N_PEDAZOS := 28
const N_NUBE := 36                           ## tres granadas de humo a la vez, doce copos cada una
## material → [color del humo, cuánto tapa, lado (m), duración (s), color de los pedacitos, velocidad de los pedacitos (0 = no salta nada)]
const MAT := {
	"hormigon": [Color(0.74, 0.72, 0.69), 0.76, 0.91, 0.95, Color(0.50, 0.48, 0.45), 1.0],
	"yeso": [Color(0.93, 0.92, 0.89), 0.83, 0.98, 1.05, Color(0.86, 0.85, 0.82), 0.8],
	"madera": [Color(0.68, 0.58, 0.46), 0.59, 0.73, 0.75, Color(0.55, 0.39, 0.22), 1.0],
	"chapa": [Color(0.66, 0.67, 0.69), 0.49, 0.60, 0.55, Color(0.42, 0.43, 0.45), 0.8],
	"acero": [Color(0.66, 0.67, 0.69), 0.46, 0.60, 0.50, Color(0.60, 0.61, 0.63), 1.1],
	"piso": [Color(0.86, 0.85, 0.83), 0.68, 0.77, 0.80, Color(0.84, 0.82, 0.78), 1.1],
	"tierra": [Color(0.53, 0.45, 0.35), 0.88, 1.16, 1.10, Color(0.33, 0.26, 0.18), 0.9],
	"tela": [Color(0.80, 0.78, 0.75), 0.44, 0.73, 0.85, Color.WHITE, 0.0],
	"vidrio": [Color(0.86, 0.91, 0.93), 0.41, 0.56, 0.50, Color(0.72, 0.84, 0.88), 1.1],
	"placa": [Color(0.62, 0.61, 0.58), 0.56, 0.60, 0.60, Color(0.30, 0.30, 0.29), 0.7],          # lo que frenó un chaleco o un casco
	"ropa": [Color(0.24, 0.22, 0.21), 0.51, 0.70, 0.90, Color.WHITE, 0.0]}                       # tela que se quema

static var yo                                ## el de la partida (null fuera de ella)
var _mm := {}                                ## nombre → [MultiMeshInstance3D, material, siguiente, cuántos]
var _ahora := 0.0
var _reloj := 0.0
var mapa = null                              ## para preguntar la luz del lugar (torre_map.tinte)
var cuenta := {"sangre": 0, "boca": 0, "estela": 0, "luz": 0, "pedazos": 0, "llama": 0}      ## lo mira tests/municion.gd

func _ready() -> void:
	yo = self
	top_level = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var lam: Texture2D = load("res://assets/piezas/humo.png") if ResourceLoader.exists("res://assets/piezas/humo.png") else null
	_grupo("pedazos", _seis(), "pedacitos", N_PEDAZOS, 0)
	_grupo("estela", _tira(), "estela", N_ESTELA, 1)
	_grupo("propia", _tira(), "estela", 12, 1)
	_mm.propia[0].layers = LENTE.CAPA                # la de tu propia arma en 1.ª persona no se ve por la lente: ampliada tapaba el blanco
	_grupo("boca", q, "humo", N_BOCA if lam != null else 0, 2)
	_mm.boca[1].set_shader_parameter("lamina", lam)
	var nie: Texture2D = load("res://assets/piezas/niebla.png") if ResourceLoader.exists("res://assets/piezas/niebla.png") else null
	_grupo("sangre", q, "humo", N_SANGRE if nie != null else 0, 2)
	_mm.sangre[1].set_shader_parameter("lamina", nie)
	_mm.sangre[1].set_shader_parameter("sube", -0.10)
	_mm.sangre[1].set_shader_parameter("punta", 1.6)
	_mm.sangre[1].set_shader_parameter("aplana", 0.42)
	var nu: Texture2D = load("res://assets/piezas/nube.png") if ResourceLoader.exists("res://assets/piezas/nube.png") else null
	_grupo("nube", q, "nube", N_NUBE if nu != null else 0, 1)
	_mm.nube[1].set_shader_parameter("lamina", nu)
	set_process(false)

func _exit_tree() -> void:
	if yo == self:
		yo = null

func _grupo(n: String, malla: Mesh, sh: String, k: int, orden: int) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://systems/render/%s.gdshader" % sh)
	m.render_priority = orden
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = malla
	mm.instance_count = k
	mm.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	for i in k:
		mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.set_meta("no_tech", true)
	mi.visible = false
	add_child(mi)
	_mm[n] = [mi, m, 0, k, []]

## Dos cintas a lo largo del recorrido: el humo (el remolino lo dibuja el shader adentro) y lo que va pegado a la bala. El shader reparte los cortes: más donde pasa cerca de la cámara.
static func _tira() -> ArrayMesh:
	var v := PackedVector3Array()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for h in 2:
		var k := 150 if h == 0 else 40
		var base := v.size()
		for i in k + 1:
			var x := float(i) / k
			for y in 2:
				v.append(Vector3(0, 0, x))
				u.append(Vector2(x, y))
				u2.append(Vector2(h, 0))
			if i > 0:
				var a := base + i * 2
				ix.append_array([a - 2, a - 1, a, a - 1, a + 1, a])
	var q := []
	q.resize(Mesh.ARRAY_MAX)
	q[Mesh.ARRAY_VERTEX] = v
	q[Mesh.ARRAY_TEX_UV] = u
	q[Mesh.ARRAY_TEX_UV2] = u2
	q[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q)
	return m

## Seis cascotes de forma irregular en una sola malla; en UV2.x, cuál es cada uno.
static func _seis() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		var e := Vector3(1.0, [0.55, 0.8, 0.4, 0.65, 0.9, 0.5][k], [0.8, 0.45, 0.7, 0.35, 0.6, 0.9][k])
		for f in [[0, 1, 2], [1, 2, 0], [2, 0, 1]]:
			for s in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[f[0]] = s
				var p := []
				for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var x := n
					x[f[1]] = c[0] * 1.0
					x[f[2]] = c[1] * 1.0
					p.append(x * e * 0.5)
				for t in ([0, 1, 2, 0, 2, 3] if s < 0.0 else [0, 2, 1, 0, 3, 2]):
					st.set_normal(n)
					st.set_uv2(Vector2(k, 0))
					st.add_vertex(p[t])
	return st.commit()

const VUELTA := 16.0
func _process(delta: float) -> void:
	_ahora = fposmod(_ahora + delta, VUELTA)
	_reloj += delta
	var vivo := false
	for n in _mm:
		var g: Array = _mm[n]
		var cola: Array = g[4]                      # [instancia, cuándo termina]
		if cola.is_empty():
			continue
		for i in range(cola.size() - 1, -1, -1):
			if float(cola[i][1]) <= _reloj:
				g[0].multimesh.set_instance_custom_data(cola[i][0], Color(0, 0, 0, 0))
				cola.remove_at(i)
		g[0].visible = not cola.is_empty()
		g[1].set_shader_parameter("ahora", _ahora)
		vivo = vivo or not cola.is_empty()
	if not vivo:                                    # nada en el aire: no se dibuja ni se cuenta el tiempo
		_reloj = 0.0
		set_process(false)

func _pon(n: String, x: Transform3D, c: Color, dura: float, z: float, w: float) -> void:
	var g: Array = _mm[n]
	if int(g[3]) == 0:
		return
	var mm: MultiMesh = g[0].multimesh
	var i: int = g[2]
	g[2] = (i + 1) % int(g[3])
	mm.set_instance_transform(i, x)
	mm.set_instance_color(i, c)
	mm.set_instance_custom_data(i, Color(_ahora, dura, z, w))
	var cola: Array = g[4]
	for q in cola:
		if q[0] == i:
			cola.erase(q)
			break
	cola.append([i, _reloj + dura])
	g[1].set_shader_parameter("ahora", _ahora)
	g[0].visible = true
	set_process(true)

## Cuántas cosas hay vivas en un grupo (tests/municion.gd).
func vivas(n: String) -> int:
	return (_mm[n][4] as Array).size()

## Se borra todo lo que esté en el aire (después de dibujarlo una vez detrás de la foto de carga).
func limpiar() -> void:
	for n in _mm:
		for q in _mm[n][4]:
			_mm[n][0].multimesh.set_instance_custom_data(q[0], Color(0, 0, 0, 0))
		_mm[n][4].clear()
		_mm[n][0].visible = false

func _azar() -> float:
	return randf_range(0.0, 0.99)

## El humo se ve con la luz que hay ahí.
func _luz(p: Vector3) -> Color:
	if mapa == null or not is_instance_valid(mapa) or not mapa.has_method("tinte"):
		return Color.WHITE
	var c: Color = mapa.tinte(p)
	var f := maxf(0.20 / maxf(c.get_luminance(), 0.01), 1.0)              # a oscuras del todo igual se adivina
	return Color(minf(c.r * f, 1.0), minf(c.g * f, 1.0), minf(c.b * f, 1.0)) if f > 1.0 else c

static func _hacia(n: Vector3, p: Vector3) -> Transform3D:
	n = n.normalized() if n.length_squared() > 1e-6 else Vector3.UP
	var a := (Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT).cross(n).normalized()
	return Transform3D(Basis(a, n.cross(a), n), p)

## Pegó una bala: `esc` 1 = fusil, 0,5 = un perdigón, 1,5 = francotirador.
static func pega(mat: String, p: Vector3, normal: Vector3, esc := 1.0) -> void:
	if yo == null or not is_instance_valid(yo):
		return
	var d: Array = MAT.get(mat, MAT.hormigon)
	var l: Color = yo._luz(p + normal * 0.15)
	var x := _hacia(normal, p)
	var c: Color = d[0] * l
	c.a = float(d[1]) * TAPA * randf_range(0.8, 1.0) * clampf(0.55 + 0.45 * esc, 0.5, 1.15)
	yo._pon("boca", x, c, float(d[3]) * randf_range(0.85, 1.2) * lerpf(0.75, 1.0, minf(esc, 1.0)), float(d[2]) * LADO * esc * randf_range(0.82, 1.2), yo._azar())
	yo.cuenta.boca += 1
	if float(d[5]) > 0.0 and Settings.level_mult(Settings.particles) >= 0.4:
		yo._pon("pedazos", x, (d[4] as Color) * l, randf_range(0.45, 0.7), float(d[5]) * lerpf(0.7, 1.0, minf(esc, 1.0)), yo._azar())
		yo.cuenta.pedazos += 1

## Un balazo en un cuerpo. `dir`: hacia dónde iba la bala; `sale`: lo atravesó; `fuerza` 1 = fusil. Hasta dos por cuadro (escopetazo, o la bala que cruza el brazo y sigue al pecho).
static var _cuadro := -1
static var _nubes := 0
static func sangre(p: Vector3, dir: Vector3, sale := false, fuerza := 1.0) -> void:
	if yo == null or not is_instance_valid(yo):
		return
	if Engine.get_physics_frames() != _cuadro:
		_cuadro = Engine.get_physics_frames()
		_nubes = 0
	_nubes += 1
	if _nubes > 2:
		return
	dir = dir.normalized() if dir.length_squared() > 1e-6 else Vector3.FORWARD
	var k := clampf(pow(maxf(fuerza, 0.1), 0.35), 0.7, 1.45)
	var c: Color = Color(0.50, 0.035, 0.028) * yo._luz(p)
	c.a = 0.72 if _nubes == 1 else 0.34
	yo._pon("sangre", _hacia(-dir, p + dir * 0.08), c, randf_range(0.55, 0.75), 0.78 * k * randf_range(0.88, 1.15), yo._azar())
	yo.cuenta.sangre += 1
	if sale:
		yo._pon("sangre", _hacia(dir, p + dir * 0.12), c, randf_range(0.70, 0.95), 1.10 * k * randf_range(0.88, 1.15), yo._azar())
		yo.cuenta.sangre += 1

## Fuego de verdad: sólo lo que quema o explota (munición incendiaria, cartucho explosivo). Sale rápido y deja humo oscuro.
static func llama(p: Vector3, normal: Vector3, esc := 1.0, dura := 0.32) -> void:
	if yo == null or not is_instance_valid(yo):
		return
	yo._pon("boca", _hacia(normal, p), Color(1.0, randf_range(0.50, 0.62), 0.20, 0.95), dura * randf_range(0.85, 1.2), 0.42 * esc, 10.0 + yo._azar())
	yo.cuenta.llama += 1

## El fogonazo blanco de una aturdidora.
static func destello(p: Vector3, esc := 3.0) -> void:
	if yo == null or not is_instance_valid(yo):
		return
	for n in [Vector3.UP, Vector3(0.8, 0.5, 0.2), Vector3(-0.5, 0.5, 0.7)]:
		yo._pon("boca", _hacia(n, p), Color(1.0, 0.97, 0.90, 1.0), randf_range(0.20, 0.34), 0.42 * esc, 10.0 + yo._azar())

## Un copo de la granada de humo: se abre desde `de` hasta `p` y se deshace a los `dura` segundos (menos de 16, que es la vuelta del reloj). `techo` y `piso`: ahí se borra de a poco, para que no se corte derecho.
static func copo(p: Vector3, de: Vector3, lado: float, dura: float, azar: float, techo := 1e4, piso := -1e4) -> void:
	if yo == null or not is_instance_valid(yo):
		return
	var c: Color = Color(0.80, 0.81, 0.82) * yo._luz(p)
	c.a = 0.93
	yo._pon("nube", Transform3D(Basis(Vector3(techo, piso, 0), Vector3.UP, p - de), p), c, minf(dura, VUELTA - 0.5), lado, clampf(azar, 0.0, 0.99))

## El camino de la bala. `brilla`: 0 humo solo · 1 trazante · 2 incendiaria. `propia`: sale de tu arma en 1.ª persona. `cal`: diámetro de la bala en mm; de ahí sale el ancho.
static func estela(a: Vector3, b: Vector3, cal := 5.7, brilla := 0, propia := false) -> void:
	if yo == null or not is_instance_valid(yo) or a.distance_squared_to(b) < 0.25:
		return
	var c: Color = Color(0.93, 0.95, 0.98) * yo._luz(a.lerp(b, 0.5))
	c.a = 0.85
	yo._pon("propia" if propia else "estela", Transform3D(Basis(Vector3.RIGHT, Vector3.UP, b - a), a), c, 0.80 + a.distance_to(b) / 320.0, cal, brilla + yo._azar())
	yo.cuenta.estela += 1
	if brilla > 0:
		yo.cuenta.luz += 1
