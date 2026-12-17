extends Node3D
## Visión del operador en el mapa C90 (sin class_name: paquete de código; sin luces/sombras/niebla del motor).
## Capa de oclusión: un abanico de rayos desde los ojos contra paredes, hojas de puerta y personajes; lo que queda fuera se oscurece con una malla plana (alfa por vértice).
## «Memoria»: un SubViewport cenital acumula lo que ya se vio (la GPU dibuja el abanico visible sin borrar) y la capa oscura se aclara donde ya se exploró.
## «Visión humana»: no es oclusión, es desenfoque + viñeta en pantalla alrededor del operador (lee la imagen con mipmaps; es la opción más pesada: medir en el celu).
const MASK := 1                          ## sólo paredes y hojas de puerta: los personajes NO proyectan sombra de visión (siempre se ven limpios)
## cono/cerca/lejos en grados y metros · suave = difuso hacia adentro (m) · a = oscuridad · nucleo/rampa (°) = línea nítida central y degradé lateral (adrenalina)
const MODOS := {
	"rivales": {"nombre": "Solo oculta rivales (lo de antes)", "cono": 130.0, "cerca": 1.3, "overlay": false},
	"negro": {"nombre": "Negro duro", "cono": 130.0, "cerca": 2.0, "lejos": 16.0, "suave": 0.0, "color": Color(0, 0, 0), "a": 1.0, "overlay": true},
	"penumbra": {"nombre": "Penumbra suave", "cono": 130.0, "cerca": 2.2, "lejos": 16.0, "suave": 1.6, "color": Color(0, 0, 0), "a": 0.9, "overlay": true},
	"frio": {"nombre": "Sombra fría (se ve el mapa)", "cono": 130.0, "cerca": 2.2, "lejos": 16.0, "suave": 1.0, "color": Color(0.02, 0.04, 0.12), "a": 0.62, "overlay": true},
	"linterna": {"nombre": "Linterna (cono angosto)", "cono": 70.0, "cerca": 1.3, "lejos": 18.0, "suave": 0.8, "color": Color(0, 0, 0), "a": 1.0, "overlay": true},
	"periferica": {"nombre": "360° solo línea de visión", "cono": 360.0, "cerca": 2.0, "lejos": 14.0, "suave": 1.4, "color": Color(0, 0, 0), "a": 0.88, "overlay": true},
	"adrenalina": {"nombre": "Adrenalina (línea nítida, borde oscuro)", "cono": 84.0, "cerca": 1.0, "lejos": 19.0, "suave": 0.0, "color": Color(0, 0, 0), "a": 1.0, "nucleo": 5.0, "rampa": 34.0, "overlay": true},
	"humana": {"nombre": "Visión humana (centro nítido, borde borroso)", "cono": 360.0, "cerca": 2.0, "overlay": false, "blur": true},
}
const ORDEN := ["rivales", "negro", "penumbra", "frio", "linterna", "periferica", "adrenalina", "humana"]
const RAYOS := 180
const ALTURA := 1.25
const TRANS := deg_to_rad(14.0)
const MEM_PXM := 16.0
const SHADER_CAPA := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, blend_mix;
uniform sampler2D mem : filter_linear, repeat_disable;
uniform vec4 rc;
uniform float memk = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = (wp.xz - rc.xy) / rc.zw;
	float m = texture(mem, uv).r;
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * (1.0 - memk * m);
}
"""
const SHADER_BORROSO := """
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
uniform vec2 centro = vec2(0.5, 0.5);
uniform vec2 dir = vec2(0.0, -1.0);
uniform float aspecto = 1.78;
uniform float cono_a = 0.2618;
uniform float cono_b = 0.95;
uniform float r0 = 0.07;
uniform float r1 = 0.2;
uniform float lodmax = 4.0;
uniform float oscuro = 0.5;
void fragment() {
	vec2 d = (SCREEN_UV - centro) * vec2(aspecto, 1.0);
	float L = length(d);
	float ang = acos(clamp(dot(d / max(L, 0.0001), dir), -1.0, 1.0));
	float kc = smoothstep(cono_a, cono_b, ang);
	float kr = smoothstep(r0, r1, L);
	float k = kc * kr;
	float lod = k * lodmax;
	vec2 px = SCREEN_PIXEL_SIZE * (1.0 + lod * 2.5);
	vec3 c = textureLod(scr, SCREEN_UV, lod).rgb * 0.28;
	c += textureLod(scr, SCREEN_UV + vec2(px.x, 0.0), lod).rgb * 0.18;
	c += textureLod(scr, SCREEN_UV - vec2(px.x, 0.0), lod).rgb * 0.18;
	c += textureLod(scr, SCREEN_UV + vec2(0.0, px.y), lod).rgb * 0.18;
	c += textureLod(scr, SCREEN_UV - vec2(0.0, px.y), lod).rgb * 0.18;
	COLOR = vec4(c * (1.0 - oscuro * k), 1.0);
}
"""
var modo := "rivales"
var marcos := true                       ## dibuja los marcos de las paredes (borde superior) sobre lo oculto, para saber qué habitaciones hay (sin mostrar a nadie)
var _marcos_mi: MeshInstance3D
var memoria := false
var activo := true
var jugador: Node3D
var camara: Camera3D
var rect := Rect2(-4, -3, 28, 20)
var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _t := 0.0
var _vp: SubViewport
var _vp_mi: MeshInstance3D
var _vp_mat: StandardMaterial3D
var _vp_first := 0
var _blur_layer: CanvasLayer
var _blur_rect: ColorRect
var _blur_mat: ShaderMaterial

func setup(p: Node3D, cam: Camera3D, r: Rect2, partes: Array = []) -> void:
	jugador = p
	camara = cam
	rect = r
	var sh := Shader.new()
	sh.code = SHADER_CAPA
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.render_priority = 20
	_mi = MeshInstance3D.new()
	_mi.material_override = _mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.set_meta("no_tech", true)
	_mi.extra_cull_margin = 200.0
	add_child(_mi)
	_build_memory()
	_build_blur()
	_build_marcos(partes)

func _build_marcos(partes: Array) -> void:
	var vs := PackedVector3Array()
	var idx := PackedInt32Array()
	for p in partes:
		if str(p.get("tag", "")) != "pared":
			continue
		var t: Array = p.t
		var c: Array = p.c
		var b := Basis(Vector3.UP, -deg_to_rad(float(p.rot)))
		var hx := float(t[0]) * 0.5
		var hz := float(t[2]) * 0.5
		var y := float(p.y0) + float(t[1])
		var o := Vector3(float(c[0]), y, float(c[1]))
		var base := vs.size()
		for q in [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]:
			vs.append(o + b * q)
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	if vs.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.68, 0.9, 0.55)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.render_priority = 25
	_marcos_mi = MeshInstance3D.new()
	_marcos_mi.mesh = mesh
	_marcos_mi.material_override = mat
	_marcos_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marcos_mi.set_meta("no_tech", true)
	_marcos_mi.visible = false
	add_child(_marcos_mi)

func cono_deg() -> float:
	return float(MODOS[modo].cono)

func cerca_m() -> float:
	return float(MODOS[modo].cerca)

func _build_memory() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(int(rect.size.x * MEM_PXM), int(rect.size.y * MEM_PXM))
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = rect.size.y
	cam.far = 60.0
	_vp.add_child(cam)
	cam.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3(0, 0, -1)), Vector3(rect.get_center().x, 20.0, rect.get_center().y))
	_vp_mat = StandardMaterial3D.new()
	_vp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vp_mat.albedo_color = Color.WHITE
	_vp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_vp_mi = MeshInstance3D.new()
	_vp_mi.material_override = _vp_mat
	_vp.add_child(_vp_mi)
	_mat.set_shader_parameter("mem", _vp.get_texture())
	_mat.set_shader_parameter("rc", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))

func _build_blur() -> void:
	_blur_layer = CanvasLayer.new()
	_blur_layer.layer = 0                      # bajo el HUD (capa 1): sólo se desenfoca el mundo
	add_child(_blur_layer)
	var sh := Shader.new()
	sh.code = SHADER_BORROSO
	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = sh
	_blur_rect = ColorRect.new()
	_blur_rect.material = _blur_mat
	_blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur_rect.visible = false
	_blur_layer.add_child(_blur_rect)

func _process(dt: float) -> void:
	_t += dt
	if _t < 1.0 / 30.0:
		return
	_t = 0.0
	var ok := activo and jugador != null and is_instance_valid(jugador) and MODOS.has(modo)
	var m: Dictionary = MODOS[modo] if MODOS.has(modo) else {}
	_mi.visible = ok and bool(m.get("overlay", false))
	_blur_rect.visible = ok and bool(m.get("blur", false))
	if _marcos_mi:
		_marcos_mi.visible = _mi.visible and marcos and modo != "frio"
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if (ok and memoria and _mi.visible) else SubViewport.UPDATE_DISABLED
	if _vp_first < 3:                                  # los primeros cuadros se limpia (negro = nada explorado); después se acumula sin borrar
		_vp_first += 1
		if _vp_first == 3:
			_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	if _blur_rect.visible and camara != null:
		var sp := camara.unproject_position(jugador.global_position + Vector3(0, 1.0, 0))
		var vs := get_viewport().get_visible_rect().size
		_blur_mat.set_shader_parameter("centro", Vector2(sp.x / vs.x, sp.y / vs.y))
		_blur_mat.set_shader_parameter("aspecto", vs.x / vs.y)
		var aim: Vector3 = jugador.aim_world() if jugador.has_method("aim_world") else Vector3(0, 0, -1)
		var sp2 := camara.unproject_position(jugador.global_position + Vector3(0, 1.0, 0) + aim * 3.0)
		var dd := Vector2((sp2.x - sp.x) / vs.x * (vs.x / vs.y), (sp2.y - sp.y) / vs.y)           # mismo espacio (corregido por aspecto) que usa el shader
		if dd.length() > 0.0001:
			_blur_mat.set_shader_parameter("dir", dd.normalized())
	if _mi.visible:
		_build(m)

func _build(m: Dictionary) -> void:
	var space := get_world_3d().direct_space_state
	var eye: Vector3 = jugador.global_position
	eye.y = ALTURA
	var aim: Vector3 = jugador.aim_world() if jugador.has_method("aim_world") else Vector3(0, 0, -1)
	var a0 := atan2(aim.z, aim.x)
	var half := deg_to_rad(float(m.cono)) * 0.5
	var full: bool = float(m.cono) >= 359.0
	var far := float(m.lejos)
	var near := float(m.cerca)
	var soft := float(m.suave)
	var col: Color = m.color
	var nuc := deg_to_rad(float(m.get("nucleo", 0.0)))
	var ramp := deg_to_rad(float(m.get("rampa", 0.0)))
	var vs := PackedVector3Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var vis_v := PackedVector3Array([Vector3(eye.x, ALTURA, eye.z)])           # abanico visible (adrenalina y memoria)
	var vis_c := PackedColorArray([Color(col.r, col.g, col.b, 0.0)])
	for k in RAYOS + 1:
		var an := TAU * float(k) / RAYOS
		var d := absf(wrapf(an - a0, -PI, PI))
		var lim := far
		if not full:
			var t := clampf((d - half) / TRANS, 0.0, 1.0)
			lim = lerpf(far, near, t * t * (3.0 - 2.0 * t))
		var dirv := Vector3(cos(an), 0, sin(an))
		var q := PhysicsRayQueryParameters3D.create(eye, eye + dirv * lim, MASK)
		var r := space.intersect_ray(q)
		var hit: float = eye.distance_to(r.position) if not r.is_empty() else lim
		var din := maxf(hit - soft, 0.05)
		vs.append(eye + dirv * din)
		cs.append(Color(col.r, col.g, col.b, 0.0 if soft > 0.0 else float(m.a)))
		vs.append(eye + dirv * hit)
		cs.append(Color(col.r, col.g, col.b, float(m.a)))
		vs.append(eye + dirv * 90.0)
		cs.append(Color(col.r, col.g, col.b, float(m.a)))
		var g := 0.0
		if ramp > 0.0:                                     # adrenalina: núcleo nítido y degradé lateral + se apaga a lo lejos
			g = smoothstep(0.0, 1.0, clampf((d - nuc) / ramp, 0.0, 1.0)) * float(m.a)
			g = maxf(g, pow(clampf(hit / far, 0.0, 1.0), 3.0) * 0.85)
		vis_v.append(eye + dirv * hit)
		vis_c.append(Color(col.r, col.g, col.b, g))
	for k in RAYOS:
		var b := k * 3
		var c := b + 3
		idx.append_array([b, b + 1, c, b + 1, c + 1, c])
		idx.append_array([b + 1, b + 2, c + 1, b + 2, c + 2, c + 1])
	for i in vs.size():
		vs[i].y = ALTURA
	for i in vis_v.size():
		vis_v[i].y = ALTURA
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var vidx := PackedInt32Array()
	for k in RAYOS:
		vidx.append_array([0, 1 + k, 2 + k])
	if ramp > 0.0:
		var a2 := []
		a2.resize(Mesh.ARRAY_MAX)
		a2[Mesh.ARRAY_VERTEX] = vis_v
		a2[Mesh.ARRAY_COLOR] = vis_c
		a2[Mesh.ARRAY_INDEX] = vidx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	_mi.mesh = mesh
	_mat.set_shader_parameter("memk", 0.6 if memoria else 0.0)
	if memoria:
		var a3 := []
		a3.resize(Mesh.ARRAY_MAX)
		a3[Mesh.ARRAY_VERTEX] = vis_v
		a3[Mesh.ARRAY_INDEX] = vidx
		var mm := ArrayMesh.new()
		mm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a3)
		_vp_mi.mesh = mm
