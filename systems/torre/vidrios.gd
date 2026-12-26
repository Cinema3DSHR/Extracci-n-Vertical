extends Node3D
## VIDRIOS de la torre (dueño 24/12/2026: «acordate, puedo romper el vidrio… todo tiene que tener su sonido»). Las ventanas y mamparas se tiran por el medio desde
## siempre (los choques «glass» sólo paran a las personas); esto les pone el vidrio: entero, RAJADO por el primer tiro de poca fuerza, ROTO con el segundo, con uno fuerte,
## con una explosión o a culatazos. Roto deja restos en el marco y pedazos en el piso, que crujen al pisarlos (también se los oyen a los rivales). Una mampara de adentro
## rota se puede saltar; las de la fachada, no: afuera no hay piso.
## Se dibuja con UN MultiMesh por módulo a la vista (vidrio + restos): un dibujo, casi transparente y sólo donde hay ventana. Sin class_name.

const ESPACIO := preload("res://systems/audio/espacio.gd")
const DIBUJO := "res://assets/mapas/nightfall/vidrio.webp"      ## tools/mapas/vidrio.py: R rajaduras · G marco · B piso
const NUEVO := 0
const RAJADO := 1
const ROTO := 2
const SH := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D dib : filter_linear_mipmap, repeat_disable;
varying flat vec4 d;
varying flat vec2 tam;
varying flat vec3 luz;
void vertex() {
	d = INSTANCE_CUSTOM;
	luz = COLOR.rgb;
	tam = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
}
void fragment() {
	if (d.x < 1.5) {
		float f = 1.0 - abs(dot(normalize(NORMAL), VIEW));
		vec2 q = UV * tam;
		float r = smoothstep(0.0, 0.05, abs(fract(q.x * 0.31 + q.y * 0.42 + d.w * 7.0) - 0.5) - 0.40);
		float a = 0.05 + 0.34 * f * f * f + 0.045 * r;
		vec3 c = vec3(0.60, 0.72, 0.80) * luz;
		if (d.x > 0.5) {
			vec2 u = (q - d.yz * tam) * 0.62 + 0.5;
			float g = smoothstep(0.07, 0.48, texture(dib, u).r);
			c = mix(c, vec3(0.86, 0.94, 1.0) * luz, g);
			a = max(a + 0.04, g * 0.95);
		}
		ALBEDO = c;
		ALPHA = a;
	} else {
		vec2 u = d.w > 0.5 ? vec2(1.0 - UV.x, UV.y) : UV;
		vec4 t = texture(dib, u);
		float g = d.x < 2.5 ? t.g : t.b;
		if (g < 0.30) discard;
		ALBEDO = vec3(0.58, 0.70, 0.78) * luz * (0.45 + 0.75 * g);
		ALPHA = d.x < 2.5 ? 0.42 + 0.30 * g : 0.75;
	}
}
"""

static var yo = null
var torre
var _por := {}                               ## Inst → {v: [paño], mm: MultiMeshInstance3D o null}
var _mat: ShaderMaterial
static var _de_mod := {}                     ## módulo → [[orden en su cuerpo de choques, centro, mitades, finito en x], …]

func _ready() -> void:
	yo = self
	name = "Vidrios"
	torre.cambio_luz.connect(func(s, _a, _on, _q): _tenir(s))
	torre.corte.connect(func(_on: bool):
		for s in _por:
			_tenir(s))
func _exit_tree() -> void:
	if yo == self:
		yo = null

static func _panios(mod) -> Array:
	if not _de_mod.has(mod):
		var l := []
		var j := 0
		for p in mod.d.choques:
			if int(p[8]) != 1 or str(p[9]) != "glass":
				continue
			var h := Vector3(float(p[3]), float(p[4]), float(p[5])) * 0.5
			if minf(h.x, h.z) < 0.07 and h.y > 0.4 and absf(float(p[6])) < 0.01:
				l.append([j, Vector3(float(p[0]), float(p[2]) + h.y, float(p[1])), h, h.x < h.z])
			j += 1
		_de_mod[mod] = l
	return _de_mod[mod]

func _de(s) -> Dictionary:
	if not _por.has(s):
		var l := []
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([torre.semilla, s.i, "vidrios"])
		for q in _panios(s.mod):
			var c: Vector3 = s.xf * (q[1] as Vector3)
			var az := rng.randf()
			l.append({"j": q[0], "c": c, "h": q[2], "x": q[3], "ext": torre.da_a_la_calle(c, q[3]), "st": RAJADO if az < 0.06 else NUEVO, "g": Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.25, 0.75)), "r": rng.randf(),
				"piso": torre.ALTO * (s.piso + maxi(floori((q[1].y - q[2].y + 0.3) / torre.ALTO), 0)) + 0.012})
			if az > 0.96 and not l[-1].ext:
				l[-1].st = ROTO
		_por[s] = {"v": l, "mm": null}
	return _por[s]

## El módulo se armó en este piso: lo roto de antes sigue roto (y las mamparas rotas dejan pasar).
func montar(s) -> void:
	var e := _de(s)
	if e.v.is_empty():
		return
	for v in e.v:
		if v.st == ROTO and not v.ext:
			_abrir(s, v)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = e.v.size() * 3
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = Shader.new()
		_mat.shader.code = SH
		_mat.set_shader_parameter("dib", load(DIBUJO))
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.set_meta("no_tech", true)
	mi.visible = false
	add_child(mi)
	e.mm = mi
	for i in e.v.size():
		_poner(s, i)

func desmontar(s) -> void:
	if _por.has(s) and _por[s].mm != null:
		_por[s].mm.queue_free()
		_por[s].mm = null

func ver(s, on: bool) -> void:
	if _por.has(s) and _por[s].mm != null:
		_por[s].mm.visible = on

func _poner(s, i: int) -> void:
	var e: Dictionary = _por[s]
	if e.mm == null:
		return
	var v: Dictionary = e.v[i]
	var mm: MultiMesh = e.mm.multimesh
	var h: Vector3 = v.h
	var an := (h.z if v.x else h.x) * 2.0
	var b := Basis(Vector3.UP, PI * 0.5 if v.x else 0.0)
	mm.set_instance_transform(i * 3, Transform3D(b.scaled_local(Vector3(an, h.y * 2.0, 1.0)), v.c))
	mm.set_instance_custom_data(i * 3, Color(float(v.st), v.g.x, v.g.y, v.r))
	mm.set_instance_color(i * 3, _luz(s, v.c))
	var n := b * Vector3.BACK                     # los pedazos: un manto a cada lado, más cerca de la pared más tupido
	for q in 2:
		var lado := n * (1.0 if q == 0 else -1.0)
		var p: Vector3 = v.c + lado * 0.62
		var on: bool = v.st == ROTO and not (v.ext and (absf(p.x) > absf(v.c.x) + 0.1 or absf(p.z) > absf(v.c.z) + 0.1))
		var pb := Basis(lado.cross(Vector3.UP), -lado, Vector3.UP) if on else Basis.from_scale(Vector3.ZERO)
		p.y = v.piso
		mm.set_instance_transform(i * 3 + 1 + q, Transform3D(pb.scaled_local(Vector3(an + 0.7, 1.25, 1.0)) if on else pb, p))
		mm.set_instance_custom_data(i * 3 + 1 + q, Color(3.0, 0, 0, v.r if q == 0 else 1.0 - v.r))
		mm.set_instance_color(i * 3 + 1 + q, _luz(s, p))

func _luz(s, w: Vector3) -> Color:
	var hacia: Vector3 = Vector3(signf(w.x) * -0.4 if absf(w.x) > 29.0 else 0.0, 0, signf(w.z) * -0.4 if absf(w.z) > 12.0 else 0.0)
	var a: int = s.mod.ambiente(s.inv * (w + hacia))
	return torre.tinte_de(s, a) if a >= 0 else Color(0.8, 0.8, 0.8)
func _tenir(s) -> void:
	if _por.has(s) and _por[s].mm != null:
		for i in _por[s].v.size():
			_poner(s, i)

## Una granada que vuela contra un vidrio sano lo atraviesa y lo rompe.
var _iban := {}
func _physics_process(_dt: float) -> void:
	var l := get_tree().get_nodes_in_group("granadas")
	if l.is_empty():
		_iban.clear()
		return
	for g in l:
		var p: Vector3 = g.global_position
		if _iban.has(g) and p.distance_to(_iban[g]) > 0.02:
			tiro(_iban[g], p + (p - _iban[g]) * 0.5, 100.0, null)
		_iban[g] = p

# ------------------------------------------------------------------------------------------------ golpes

## Un tiro de `a` a `b`: raja o rompe los vidrios que cruza.
func tiro(a: Vector3, b: Vector3, dano: float, quien: Node) -> void:
	for k in ([torre.piso_de(a.y)] if absf(b.y - a.y) < 2.0 else [torre.piso_de(a.y), torre.piso_de(b.y)]):
		for s in torre.planta(k):
			var e := _de(s)
			for i in e.v.size():
				var v: Dictionary = e.v[i]
				if v.st == ROTO:
					continue
				var ej := 0 if v.x else 2
				var ej2 := 2 if v.x else 0
				var den := b[ej] - a[ej]
				if absf(den) < 0.001:
					continue
				var t: float = (v.c[ej] - a[ej]) / den
				if t <= 0.0 or t >= 1.0:
					continue
				var p := a.lerp(b, t)
				if absf(p.y - v.c.y) > v.h.y or absf(p[ej2] - v.c[ej2]) > v.h[ej2]:
					continue
				if v.st == NUEVO and dano < 70.0 and randf() < 0.62:
					v.st = RAJADO
					var u: float = (p[ej2] - v.c[ej2]) / (v.h[ej2] * 2.0)
					v.g = Vector2(0.5 + (-u if v.x else u), 0.5 - (p.y - v.c.y) / (v.h.y * 2.0))
					ESPACIO.sonar("nf_vidrio_raja", p, -2.0, randf_range(0.92, 1.1), 12.0, quien)
					Fx.emit("glass", p, (a - b).normalized(), 0.35)
					_poner(s, i)
				else:
					_romper(s, i, p, (b - a).normalized(), quien)

func _romper(s, i: int, p: Vector3, dir: Vector3, quien: Node) -> void:
	var v: Dictionary = _por[s].v[i]
	v.st = ROTO
	ESPACIO.sonar("nf_vidrio", p, 3.0, randf_range(0.92, 1.08), 24.0, quien)
	if _por[s].mm != null and _por[s].mm.visible:
		for q in [Vector3.ZERO, Vector3(0.5, 0.4, 0.5), Vector3(-0.5, -0.4, -0.5)]:
			Fx.emit("glass", v.c + (v.h as Vector3) * q, dir + Vector3.DOWN * 0.3, 1.0)
	if not v.ext:
		_abrir(s, v)
	_poner(s, i)

func _abrir(s, v: Dictionary) -> void:
	if s.choques == null:
		return
	var c: StaticBody3D = s.choques.get_node_or_null("Col_2_glass")
	if c == null:
		return
	var o := c.get_shape_owners()
	if int(v.j) < o.size():
		c.shape_owner_set_disabled(o[int(v.j)], true)

## Explosión: todo lo que esté cerca y a la vista del estallido.
func onda(p: Vector3, r: float, quien: Node = null) -> void:
	for s in torre.planta(torre.piso_de(p.y)):
		var e := _de(s)
		for i in e.v.size():
			var v: Dictionary = e.v[i]
			if v.st != ROTO and (v.c as Vector3).distance_to(p) < r and torre.linea(p + Vector3.UP * 0.4, (v.c as Vector3).lerp(p, 0.12)):
				_romper(s, i, v.c, ((v.c as Vector3) - p).normalized(), quien)

## Culatazo, patada o puño: el vidrio que tenga adelante. true = rompió uno.
func golpe(w: Vector3, dir: Vector3, quien: Node) -> bool:
	for s in torre.planta(torre.piso_de(w.y)):
		var e := _de(s)
		for i in e.v.size():
			var v: Dictionary = e.v[i]
			var d: Vector3 = v.c - (w + Vector3.UP * 1.2)
			if v.st == ROTO or absf(d.y) > v.h.y + 0.3:
				continue
			var ej := 0 if v.x else 2
			var ej2 := 2 if v.x else 0
			if absf(d[ej]) < 1.0 and absf(d[ej2]) < v.h[ej2] and d[ej] * dir[ej] > 0.0 and absf(dir[ej]) > 0.5:
				_romper(s, i, w + Vector3.UP * 1.3 + dir * 0.6, dir, quien)
				return true
	return false

## ¿Hay pedazos en el piso acá?
func pisa(w: Vector3) -> bool:
	var s = torre.inst_en(w)
	if not _por.has(s):
		return false
	for v in _por[s].v:
		if v.st == ROTO:
			var ej := 0 if v.x else 2
			var ej2 := 2 if v.x else 0
			if absf(w[ej] - v.c[ej]) < 1.05 and absf(w[ej2] - v.c[ej2]) < v.h[ej2] + 0.25 and absf(w.y - v.piso) < 0.5:
				return true
	return false

## La mampara rota de adentro que tiene adelante, a la que se puede saltar (antepecho de hasta 1,1 m): [centro, normal] o [].
func paso(w: Vector3, dir: Vector3) -> Array:
	var s = torre.inst_en(w)
	for v in _de(s).v:
		if v.st != ROTO or v.ext or v.c.y - v.h.y - v.piso > 1.1:
			continue
		var ej := 0 if v.x else 2
		var ej2 := 2 if v.x else 0
		var d: float = v.c[ej] - w[ej]
		if absf(d) < 0.95 and absf(w[ej2] - v.c[ej2]) < v.h[ej2] - 0.2 and absf(w.y - v.piso) < 0.5 and d * dir[ej] > 0.0 and absf(dir[ej]) > 0.6:
			var n := Vector3.ZERO
			n[ej] = signf(d)
			return [Vector3(v.c.x if v.x else w.x, v.piso, w.z if v.x else v.c.z), n]
	return []
