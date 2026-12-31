extends Node
## LO QUE SE VE POR LA MIRA NOCTURNA Y LA TÉRMICA, CON LA VISIÓN NOCTURNA DEL CASCO Y CON LAS LINTERNAS (dueño 25/12/2026). No hay capas transparentes ni luces del motor: por la nocturna y la térmica se
## cambia el dibujo del mapa y el color de los cuerpos (luz_sala.gdshaderinc); la linterna deja asomar, adentro del haz, la imagen del ambiente con la luz prendida.
## Dos haces a la vez: el tuyo y el del rival más cercano que la lleve prendida. En los mapas de equipos (siempre iluminados) no hay linterna. Sin class_name.

const PZ := preload("res://systems/actor/piezas.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const ALCANCE := 17.0
var juego
var viva = null                      ## luz_viva.gd (en los mapas sin pisos se crea la primera vez que hace falta)
var vision := 0
var _brillo: MeshInstance3D
var _t := 0.0
var _otro = null
var _le := 0
var _le_s := 0
var _os := 1.0

func _process(dt: float) -> void:
	var p = juego.player
	if p == null or not is_instance_valid(p):
		return
	var v := _con_carga(p, _por_la_mira(p), dt)
	var lente := v > 0
	if v == 0 and juego.edificio() and p.get_meta("visor", false) and not p.is_dead() and EQUIPO.lleva(p, "noche"):      # la del casco, bajada: toda la pantalla
		v = 1
	_mirar(v, lente and juego.brazos != null and juego.brazos.activo and juego.brazos.con_lente())
	if juego.torre == null:
		return
	var w = p.weapon()
	var con: bool = p.linterna and w != null and w.stats.has("pz_luz") and not p.is_dead()
	if con:
		var ojos: bool = juego.brazos != null and juego.brazos.activo
		var o: Vector3 = juego.camera.global_position + juego.camera.global_basis * Vector3(0.10, -0.12, -0.1) if ojos else p.lente(w)
		var d: Vector3 = (-juego.camera.global_basis.z * 0.999 if ojos else p.fire_dir()) as Vector3
		juego.torre.alumbra(0, o, d.normalized(), ALCANCE * (0.7 if w.is_pistol else 1.0))
	elif juego.torre.haces[0][2] > 0.0:
		juego.torre.alumbra(0, Vector3.ZERO, Vector3.FORWARD, 0.0)
	_t -= dt
	if _t <= 0.0:
		_t = 0.2
		var le := 0 if p.is_dead() or not EQUIPO.lleva(p, "ojos") else int(Gear.def(str(p.get_meta("puesto").ojos.id)).get("lente", 0))
		if le != _le:
			_le = le
			if juego.map.has_method("con_lentes"):
				juego.map.con_lentes(le)
			if viva != null or juego.get("luz_viva") != null:
				(viva if viva != null else juego.luz_viva).resalta = 1.28 if le == 2 else 1.0
		var os := clampf(juego.torre.tinte(p.global_position).get_luminance() * 2.2, 0.10, 1.0) if vision % 10 == 0 else 1.0      # la sangre y el vidrio de la mira no brillan a oscuras
		if absf(os - _os) > 0.02 or le != _le_s:
			_os = os
			_le_s = le
			if Blood.instance:                                   # azules: la sangre del piso se enciende, como con el reactivo de los peritos
				preload("res://systems/map/c90_blood.gd")._material().albedo_color = Color(0.45, 0.95, 1.0, 0.95) if le == 3 else Color(0.5 * os, 0.03 * os, 0.03 * os, 0.8)
			if juego.brazos != null:
				juego.brazos.vidrio_luz(os)
		_otro = null
		var dm := 26.0
		for a in juego.npcs:
			if is_instance_valid(a) and a.visible and a.linterna and not a.is_dead() and a.weapon() != null and a.weapon().stats.has("pz_luz"):
				var d2: float = a.global_position.distance_to(p.global_position)
				if d2 < dm and absf(a.global_position.y - p.global_position.y) < 3.0:
					dm = d2
					_otro = a
	if _otro != null and is_instance_valid(_otro) and not _otro.is_dead() and _otro.weapon() != null:
		var o: Vector3 = _otro.lente(_otro.weapon())
		var d: Vector3 = -_otro.weapon().global_basis.z
		juego.torre.alumbra(1, o, d, ALCANCE)
		_encandila(o, d)
	elif juego.torre.haces[1][2] > 0.0:
		juego.torre.alumbra(1, Vector3.ZERO, Vector3.FORWARD, 0.0)
		if _brillo: _brillo.visible = false

## LA CARGA (dueño 31/12/2026: «para las partidas rápidas… se descarga un poco y hay que esperar que cargue; si no está cargada, usa sin térmica adentro»). La nocturna y la térmica duran USO segundos
## mirando por ellas; se recargan solas al dejar de apuntar. Si se vacían, son una mira con aumento común hasta que se llenan. En la campaña y en la extracción no se gastan.
const USO := 20.0
const CARGA := 30.0
var carga := 1.0
var vacia := false
var _pila: Control

func _con_carga(p, v: int, dt: float) -> int:
	if juego.edificio():
		return v
	if v > 0 and not vacia:
		carga = maxf(carga - dt / USO, 0.0)
		if carga <= 0.0:
			_vaciar(true)
	elif carga < 1.0:
		carga = minf(carga + dt / CARGA, 1.0)
		if vacia and carga >= 1.0:
			_vaciar(false)
	var tipo := int(PZ.mira_de(p.weapon()).get("ve", 0))
	if _pila == null and tipo > 0:
		_pila = Pila.new()
		juego.hud_layer.add_child(_pila)
	if _pila != null:
		_pila.poner(tipo if not p.is_dead() and (v > 0 or carga < 1.0) else 0, carga, vacia)
	return 0 if vacia else v

func _vaciar(si: bool) -> void:
	vacia = si
	if juego.brazos != null:
		juego.brazos.vidrio_pila(not si)

## La carga, debajo de la lente: cinco cuadritos. Sólo se ve mirando por la mira o mientras carga.
class Pila extends Control:
	const K := preload("res://systems/ui/kit_ui.gd")
	var _q := []
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
	func poner(tipo: int, k: float, vacia: bool) -> void:
		var q := [tipo, ceili(k * 5.0) if not vacia else floori(k * 5.0), vacia]
		if q != _q:
			_q = q
			visible = tipo > 0
			queue_redraw()
	func _draw() -> void:
		if _q.is_empty() or _q[0] == 0:
			return
		var c := Vector2(size.x * 0.5, size.y * 0.5 + size.y * 0.235)
		var col: Color = K.ROJO if _q[2] or _q[1] <= 1 else K.TEXTO
		var t: String = ("TÉRMICA" if _q[0] == 2 else "NOCTURNA") + (" · CARGANDO" if _q[2] else "")
		var f := K.letra(700)
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string_outline(f, c + Vector2(-w * 0.5, -6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, 0.7))
		draw_string(f, c + Vector2(-w * 0.5, -6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		for i in 5:
			var r := Rect2(c.x - 44.0 + i * 18.0, c.y, 16.0, 7.0)
			draw_rect(r.grow(1.0), Color(0, 0, 0, 0.6))
			if i < _q[1]:
				draw_rect(r, col)

## 1 o 2 si el jugador está mirando por una mira que ve a oscuras o el calor.
func _por_la_mira(p) -> int:
	var v := int(PZ.mira_de(p.weapon()).get("ve", 0))
	if v == 0 or p.is_dead():
		return 0
	var on: bool = (juego.brazos.con_telescopio() or juego.brazos.con_lente()) if juego.brazos != null and juego.brazos.activo else juego.camera.aim_k > 0.72
	return v if on else 0

## `lente` = sólo adentro del vidrio de la mira (1.ª persona); si no, toda la pantalla (3.ª persona).
func _mirar(v: int, lente := false) -> void:
	var q := v + (10 if lente else 0)
	if q == vision:
		return
	vision = q
	if viva == null:
		viva = juego.get("luz_viva")
		if viva == null:
			viva = load("res://systems/torre/luz_viva.gd").new()
			viva.juego = juego
			juego.add_child(viva)
	viva.mirar_con(v, lente)
	if juego.map.has_method("mirar_con"):
		juego.map.mirar_con(v, lente)

## El destello del foco del otro cuando te apunta: un disco chico que crece cuanto más de frente te da.
func _encandila(o: Vector3, d: Vector3) -> void:
	if _brillo == null:
		_brillo = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_brillo.mesh = q
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0]), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[0]), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() { float r = length(UV - 0.5) * 2.0; float k = max(1.0 - r, 0.0); ALBEDO = vec3(1.0, 0.98, 0.90) * (pow(k, 3.0) * 0.8 + smoothstep(0.16, 0.10, r)); }"""
		_brillo.material_override = m
		_brillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_brillo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_brillo)
	var a: Vector3 = juego.camera.global_position - o
	var k := clampf((a.normalized().dot(d) - 0.35) / 0.65, 0.0, 1.0) * (0.35 if _le == 4 else 1.0)
	_brillo.visible = k > 0.0
	_brillo.global_transform = Transform3D(Basis().scaled(Vector3.ONE * lerpf(0.10, 0.75, k * k)), o + d * 0.03)
