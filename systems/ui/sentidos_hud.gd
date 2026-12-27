extends Control
## LO QUE TE DICEN LOS SENTIDOS Y EL APARATO: el detector de movimiento (especialidad RADAR), de dónde vino un ruido en las partidas rápidas (con auriculares o con la
## especialidad ESCUCHA; en la extracción lo dibuja hud_incursion.gd) y las trampas ajenas que sabés ver (RADAR y TRAMPERO). Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const TRAMPA := preload("res://systems/weapons/trampa.gd")

var juego
var _ruidos: Array = []                      ## [dónde, fuerza, tipo, s]
var _hubo := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func oido(donde: Vector3, fuerza: float, tipo: String) -> void:
	for r in _ruidos:
		if r[2] == tipo and (r[0] as Vector3).distance_to(donde) < 3.0:
			r[0] = donde
			r[1] = maxf(r[1], fuerza)
			r[3] = 1.2
			return
	_ruidos.append([donde, fuerza, tipo, 1.2])
	if _ruidos.size() > 6:
		_ruidos.pop_front()

func _process(dt: float) -> void:
	for r in _ruidos:
		r[3] -= dt
	_ruidos = _ruidos.filter(func(r): return r[3] > 0.0)
	var a = juego.player
	var hay: bool = a != null and is_instance_valid(a) and not a.is_dead() and juego.hud.visible and (not _ruidos.is_empty() or a.mej.esp == "radar" and a.mej.prendida() \
		or a.mej.esp in ["radar", "trampero"] and TRAMPA.puestas.size() > a.mej.trampas.size())
	if hay or _hubo:
		queue_redraw()
	_hubo = hay

func _draw() -> void:
	if not _hubo:
		return
	var a = juego.player
	var cam: Camera3D = juego.camera
	if a.mej.esp in ["radar", "trampero"]:
		var ve: float = ESP.v(a.mej.n, 8.0, 14.0)
		for t in TRAMPA.puestas:
			if t.is_queued_for_deletion() or t._mia() or a.global_position.distance_to(t.global_position) > ve or absf(a.global_position.y - t.global_position.y) > 2.0:
				continue
			var w: Vector3 = t.global_position + Vector3(0, 0.35, 0)
			if not cam.is_position_behind(w):
				K.pinta_icono(self, "mina", cam.unproject_position(w), 26.0, K.ROJO)
	var ad: Vector2 = a.aim_dir
	for r in _ruidos:
		arco(self, Vector2(size.x, size.y) * 0.5, size.y * 0.30, r[0] - a.global_position, ad, ESP.fino(a, EQUIPO.oye),
			{"tiro": K.ROJO}.get(r[2], K.TEXTO), clampf(r[3], 0.0, 1.0) * clampf(0.35 + r[1], 0.0, 1.0))
	if a.mej.esp == "radar" and a.mej.prendida():
		_radar(a, ad)

## Un arco del lado de donde vino. fino: 0 más o menos · 1 el lugar · 2 además a cuántos metros (systems/actor/especialidades.gd › fino).
static func arco(c: Control, o: Vector2, rad: float, d: Vector3, ad: Vector2, fino: int, col: Color, al: float, corrido := 0.0, aparte := 0.0) -> float:
	var ang := Vector2(d.x, -d.z).angle_to(ad) - PI * 0.5
	var ab: float = [0.42, 0.13, 0.07][clampi(fino, 0, 2)]
	c.draw_arc(o, rad, ang + corrido - ab, ang + corrido + ab, 10, Color(col, al * (0.55 if fino == 0 else 1.0)), 3.0 if fino == 0 else 4.0, true)
	if fino == 2:
		K.pinta(c, "%d m" % roundi(d.length()), o + Vector2.from_angle(ang) * (rad + 20.0 + aparte) + Vector2(0, 5), 14, Color(col, al), 1, 700)
	return ang

const R := 74.0
func _radar(a, ad: Vector2) -> void:
	var o := Vector2(size.x * 0.345, size.y * 0.76)
	var col: Color = ESP.DEFS.radar.col
	var al := ESP.alcance(a.mej.n)
	K.disco(self, o, R, Color(K.NOCHE, 0.72))
	K.aro(self, o, R, Color(col, 0.85))
	K.aro(self, o, R * 0.5, Color(col, 0.28))
	var k: float = 1.0 - a.mej.pulso / 0.7                 # el barrido que sale del centro
	K.aro(self, o, maxf(R * k, 3.0), Color(col, 0.5 * (1.0 - k)))
	K.figura(self, "_punta", Rect2(o - Vector2(6, 7), Vector2(12, 12)), K.TEXTO)
	for e in a.mej.ecos:
		var d: Vector3 = e.pos - a.global_position
		var ang := Vector2(d.x, -d.z).angle_to(ad) - PI * 0.5
		var q := o + Vector2.from_angle(ang) * minf(Vector2(d.x, d.z).length() / al, 1.0) * (R - 8.0)
		var f := clampf(e.t, 0.0, 1.0)
		if absf(d.y) > 1.6:
			K.figura(self, "_punta", Rect2(q - Vector2(6, 6 if d.y > 0.0 else -6), Vector2(12, 12 if d.y > 0.0 else -12)), Color(K.ROJO, f))
		else:
			K.disco(self, q, 5.0, Color(K.ROJO, f))
	K.pinta(self, "%d m" % roundi(al), o + Vector2(0, R + 16), 14, Color(col, 0.9), 1, 700)
