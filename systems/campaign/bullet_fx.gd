class_name BulletFx
extends Node3D
## Lo que se ve de la bala en la toma en vuelo (HISTORIA):
##   * El proyectil (modelo de Blender, cobre y plomo), girando sobre su eje por el estriado del cañón.
##   * La ONDA DE CHOQUE: un cono abierto con la punta en la ojiva y el ángulo de Mach real (sen μ = 343 / v): el aire que
##     comprime se ve como una distorsión del fondo con un borde brillante, no como una línea.
##   * ANILLOS de aire que deja atrás (vórtices) que se agrandan y se desvanecen, también con distorsión.
##   * Una ESTELA corta de aire caliente (ondulación) detrás de la base.
## Todo usa la textura de pantalla (refracción); sin ella (o con poca calidad) queda un velo tenue.

const C_AIR := 343.0
var bullet: MeshInstance3D
var cone: MeshInstance3D
var wake: MeshInstance3D
var rings: Array[MeshInstance3D] = []
var _ring_i := 0
var _ring_dist := 0.0
var _last := Vector3.INF
var _cone_mat: ShaderMaterial
var _ring_mat: ShaderMaterial

const DISTORT := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.03;
uniform float alpha = 1.0;
uniform float rim = 0.7;
uniform float fade_axis = 1.0;    // 1: se desvanece hacia la base del cono (y negativa)
uniform float time_k = 0.0;
varying float vy;
varying vec3 lpos;
void vertex() { vy = UV.y; lpos = VERTEX; }
void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = abs(dot(n, normalize(VIEW)));
	float edge = pow(1.0 - facing, 3.5);                       // silueta del frente de choque
	float bands = smoothstep(0.75, 1.0, sin(vy * 46.0 - time_k * 24.0) * 0.5 + 0.5);   // bandas de presión
	vec2 off = n.xy * strength * (0.25 + edge + bands * 0.4);
	vec3 bg = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	float f = mix(1.0, clamp(1.0 - vy, 0.0, 1.0), fade_axis);
	f *= f;
	ALBEDO = bg * (1.0 + 0.08 * bands) + vec3(1.0, 0.98, 0.94) * edge * rim * f;
	ALPHA = alpha * f * clamp(0.07 + edge * 0.9 + bands * 0.1, 0.0, 1.0);
}"""

func _ready() -> void:
	set_meta("no_tech", true)
	top_level = true
	var sh := Shader.new()
	sh.code = DISTORT
	_cone_mat = ShaderMaterial.new()
	_cone_mat.shader = sh
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = sh
	_ring_mat.set_shader_parameter("fade_axis", 0.0)
	_ring_mat.set_shader_parameter("rim", 0.5)
	bullet = MeshInstance3D.new()
	bullet.set_meta("no_tech", true)
	bullet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bullet)
	cone = MeshInstance3D.new()
	cone.set_meta("no_tech", true)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 32
	cm.rings = 6
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	cone.material_override = _cone_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cone)
	wake = MeshInstance3D.new()
	wake.set_meta("no_tech", true)
	var wm := CylinderMesh.new()
	wm.top_radius = 1.0
	wm.bottom_radius = 0.35
	wm.height = 1.0
	wm.radial_segments = 16
	wm.cap_top = false
	wm.cap_bottom = false
	wake.mesh = wm
	var wmat := _cone_mat.duplicate() as ShaderMaterial
	wmat.set_shader_parameter("rim", 0.08)
	wmat.set_shader_parameter("strength", 0.02)
	wake.material_override = wmat
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wake)
	for i in 10:
		var r := MeshInstance3D.new()
		r.set_meta("no_tech", true)
		var tm := TorusMesh.new()
		tm.inner_radius = 0.8
		tm.outer_radius = 1.0
		tm.rings = 24
		tm.ring_segments = 8
		r.mesh = tm
		r.material_override = _ring_mat.duplicate()
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.visible = false
		r.set_meta("age", 99.0)
		add_child(r)
		rings.append(r)
	visible = false

func start(mesh: Mesh) -> void:
	bullet.mesh = mesh
	if mesh:
		for k in mesh.get_surface_count():
			var src := mesh.surface_get_material(k)
			var bm: StandardMaterial3D = src.duplicate() if src is StandardMaterial3D else StandardMaterial3D.new()
			bm.metallic = 0.3
			bm.roughness = 0.3
			bm.rim_enabled = true
			bm.rim = 0.6
			bm.emission_enabled = true
			bm.emission = bm.albedo_color * 0.6               # cobre brillante aun sin luces en la escena
			bullet.set_surface_override_material(k, bm)
	for r in rings:
		r.visible = false
		r.set_meta("age", 99.0)
	_last = Vector3.INF
	_ring_dist = 0.0
	visible = true

func stop() -> void:
	visible = false

## pos: ojiva · dir: hacia dónde va · spin: giro acumulado · speed_k: 1 = a toda velocidad en pantalla, 0 = casi quieta ·
## v: velocidad real (m/s) para el ángulo de Mach.
func place(pos: Vector3, dir: Vector3, spin: float, speed_k: float, v: float) -> void:
	var rd := 1.0 / 60.0
	var basis := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	var b2 := basis * Basis(Vector3.BACK, spin)
	var sc := 2.2                                          # 2,2× el tamaño real: se lee sin parecer de juguete
	var mc := bullet.mesh.get_aabb().get_center() if bullet.mesh else Vector3.ZERO
	bullet.global_transform = Transform3D(b2.scaled(Vector3.ONE * sc), pos) * Transform3D(Basis.IDENTITY, -mc)
	# cono de Mach: punta en la ojiva, se abre hacia atrás
	var mu := asin(clampf(C_AIR / maxf(v, 360.0), 0.0, 0.99))
	var L := 0.42
	var rad := L * tan(mu)
	var tip := pos + dir * 0.03
	# CylinderMesh: eje Y; top (radio 0) arriba → se orienta con +Y hacia adelante
	var cb := Basis(basis.x, -basis.z, basis.y).orthonormalized()          # y local = dir
	cone.global_transform = Transform3D(cb * Basis.from_scale(Vector3(rad, L, rad)), tip - dir * (L * 0.5))     # escala en ejes propios
	_cone_mat.set_shader_parameter("alpha", 0.55 + 0.45 * speed_k)
	_cone_mat.set_shader_parameter("time_k", TimeFx.now())
	var wl := 0.35 + speed_k * 0.6
	wake.global_transform = Transform3D(cb * Basis.from_scale(Vector3(0.0045, wl, 0.0045)), pos - dir * (wl * 0.5 + 0.035))
	# anillos de aire cada tantos centímetros recorridos
	if _last != Vector3.INF:
		_ring_dist += _last.distance_to(pos)
	_last = pos
	if _ring_dist > 0.09:
		_ring_dist = 0.0
		var r := rings[_ring_i % rings.size()]
		_ring_i += 1
		r.set_meta("age", 0.0)
		r.set_meta("at", pos - dir * 0.05)
		r.set_meta("basis", cb)
		r.visible = true
	for r in rings:
		var age := float(r.get_meta("age")) + rd
		r.set_meta("age", age)
		if age > 0.9:
			r.visible = false
			continue
		var s := 0.012 + age * 0.09
		r.global_transform = Transform3D((r.get_meta("basis") as Basis) * Basis.from_scale(Vector3(s, s * 0.6, s)), r.get_meta("at"))
		(r.material_override as ShaderMaterial).set_shader_parameter("alpha", (1.0 - age / 0.9) * 0.7)
