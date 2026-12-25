extends Blood
## La sangre del juego (Blood, congelada en la APK) adaptada al laboratorio: las gotas y los charcos usan las mismas superficies reales que
## C90Blood (nunca flotando). El charco no se hace donde el cuerpo estaba al morir: lo pone c90_actor debajo de la cadera cuando ya cayó.
const Manchas := preload("res://systems/map/c90_blood.gd")

## La protección frenó la bala: ese tiro no salpica ni deja orificio (c90_actor._armor_absorb).
var muda := false

## Blood dibuja sus texturas punto por punto la primera vez que las necesita: 90 ms en el contenedor (más en el teléfono) justo en el primer
## balazo. Acá se hacen al armar la partida, detrás de la pantalla de carga, y la de la mancha se comparte.
func _ready() -> void:
	super()
	_wound_mat = _herida(_wound_tex(), Color.WHITE, 4)
	_wound_stain_mat = _herida(_stain_mat.albedo_texture, Color(0.55, 0.03, 0.03, 0.9), 3)
	_con_profundidad(_wound_mat)
	_con_profundidad(_wound_stain_mat)
	Manchas._material()

func _herida(tex: Texture2D, color: Color, orden: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.render_priority = orden
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	return m

## Salpicadura pegada a la cámara (te dieron a vos, en 3.ª persona): sin esto eran bolas rojas gigantes tapando la pantalla.
func spray(point: Vector3, dir: Vector3, through: bool, heavy := false, power := 1.0) -> void:
	if muda:
		return
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(point) if cam else 9.0
	if d < 2.6:
		if d > 1.2 and randf() < 0.5:
			super.spray(point, dir, false, false, minf(power, 1.0) * 0.4)
		return
	super.spray(point, dir, through, heavy, power)

func stain(pos: Vector3, normal: Vector3, size: float, grow := false, mat: Material = null) -> MeshInstance3D:
	if mat == null:                                   # gotas: por las reglas de C90Blood
		if normal.y > 0.7:
			Manchas.stain(self, pos + Vector3.UP * 0.05, size * 0.6)
		elif absf(normal.y) < 0.3:
			Manchas.wall(self, pos, normal, size * 0.6)
		return _stains[_stain_i]
	return super.stain(pos, normal, size, grow, mat)

## Lo llaman Actor._die y Dismember en el lugar donde estaba parado: se ignora (ver charco()).
func pool(_pos: Vector3) -> void:
	pass

## Charco que crece debajo del cuerpo ya caído.
func charco(pos: Vector3) -> void:
	var y := Manchas.piso_bajo(pos)
	if is_nan(y):
		return
	for size in [1.1, 0.8, 0.55, 0.35]:
		if Manchas._cabe_piso(pos, y, size * 0.45):
			var mi := super.stain(Vector3(pos.x, y, pos.z), Vector3.UP, size, false, _pool_mat)
			var full := mi.scale
			mi.scale = full * Vector3(0.15, 0.15, 1.0)
			mi.create_tween().tween_property(mi, "scale", full, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			return

## ORIFICIOS Y MANCHAS DE HERIDA: Blood los dibuja «siempre por encima de todo» (no_depth_test), así que un cuerpo detrás de una mesada o de
## una pared dejaba sus manchas rojas flotando sobre ella. Acá se cambian por un material que las adelanta unos centímetros hacia la cámara
## (se ven sobre la ropa) pero que las paredes y los muebles sí tapan.
const SOBRE_LA_ROPA := """shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 color : source_color = vec4(1.0);
void vertex() {
	vec3 centro = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 escala = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	float k = max(1.0 - 0.18 / max(length(centro), 0.01), 0.1);      // 18 cm más cerca, en el mismo lugar de la pantalla
	POSITION = PROJECTION_MATRIX * vec4((centro + vec3(VERTEX.xy * escala, 0.0)) * k, 1.0);
}
void fragment() {
	vec4 c = texture(tex, UV) * color;
	ALBEDO = c.rgb;
	ALPHA = c.a;
}"""
var _sobre := {}                  ## material original → el que respeta la profundidad

func _con_profundidad(m: StandardMaterial3D) -> ShaderMaterial:
	if not _sobre.has(m):
		var s := Shader.new()
		s.code = SOBRE_LA_ROPA
		var sm := ShaderMaterial.new()
		sm.shader = s
		sm.set_shader_parameter("tex", m.albedo_texture)
		sm.set_shader_parameter("color", m.albedo_color)
		sm.render_priority = m.render_priority
		_sobre[m] = sm
	return _sobre[m]

func wound(a: Actor, bone: String, point: Vector3, dir: Vector3, power: float, through := false, wound_k := 1.0,
		entry := Vector3.INF, exit := Vector3.INF, entry_bone := "") -> void:
	if muda:
		return
	super.wound(a, bone, point, dir, power, through, wound_k, entry, exit, entry_bone)
	for att in a.get_meta("wound_holes", []):
		if not is_instance_valid(att):
			continue
		for mi in (att as Node).get_children():
			var m: Material = (mi as MeshInstance3D).material_override if mi is MeshInstance3D else null
			if m != null and (m == _wound_mat or m == _wound_stain_mat):
				(mi as MeshInstance3D).material_override = _con_profundidad(m)
