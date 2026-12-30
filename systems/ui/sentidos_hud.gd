extends Control
## LO QUE TE DICEN LOS SENTIDOS Y EL APARATO: el RADAR en el mapa chico, de dónde vino un ruido en las partidas rápidas (con auriculares o con la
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
	var hay: bool = a != null and is_instance_valid(a) and not a.is_dead() and juego.hud.visible and (not _ruidos.is_empty() \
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

## Un arco del lado de donde vino. fino: 0 más o menos · 1 el lugar · 2 además a cuántos metros (systems/actor/especialidades.gd › fino).
static func arco(c: Control, o: Vector2, rad: float, d: Vector3, ad: Vector2, fino: int, col: Color, al: float, corrido := 0.0, aparte := 0.0) -> float:
	var ang := Vector2(d.x, -d.z).angle_to(ad) - PI * 0.5
	var ab: float = [0.42, 0.13, 0.07][clampi(fino, 0, 2)]
	c.draw_arc(o, rad, ang + corrido - ab, ang + corrido + ab, 10, Color(col, al * (0.55 if fino == 0 else 1.0)), 3.0 if fino == 0 else 4.0, true)
	if fino == 2:
		K.pinta(c, "%d m" % roundi(d.length()), o + Vector2.from_angle(ang) * (rad + 20.0 + aparte) + Vector2(0, 5), 14, Color(col, al), 1, 700)
	return ang

## RADAR: en el mapa chico (hud_partida › Mapita, hud_incursion › Plano), una mancha roja por cada uno que haya cerca. Es la zona, no el punto. El que cae fuera del
## recuadro queda en el borde, del lado que es. `o` centro en el mapa, `yaw` giro, `k` píxeles por metro.
static func radar(c: Control, a, o: Vector2, yaw: float, k: float) -> void:
	if a.mej.esp != "radar" or not a.mej.prendida():
		return
	var col: Color = ESP.DEFS.radar.col
	var al := ESP.alcance(a.mej.n)
	var u: float = 1.0 - a.mej.pulso / ESP.PULSO                 # el barrido que sale del centro
	c.draw_arc(o, al * k, 0.0, TAU, 40, Color(col, 0.45), 1.5)
	c.draw_arc(o, maxf(al * k * u, 3.0), 0.0, TAU, 40, Color(col, 0.7 * (1.0 - u)), 2.5)
	for e in a.mej.ecos:
		var d: Vector3 = e.pos - a.global_position
		var q := (o + Vector2(d.x, d.z).rotated(-yaw) * k).clamp(Vector2.ONE * 9.0, c.size - Vector2(9, 28))
		var f := clampf(e.t, 0.0, 1.0)
		K.disco(c, q, 2.0 * k, Color(K.ROJO, 0.38 * f))
		K.disco(c, q, 4.5, Color(K.ROJO, f))
	K.bloque(c, Rect2(0, c.size.y - 20, c.size.x, 20), Color(K.NOCHE, 0.8))
	K.pinta(c, "NADIE CERCA" if a.mej.ecos.is_empty() else "%d CERCA" % a.mej.ecos.size(), Vector2(c.size.x * 0.5, c.size.y - 5), 15, col if a.mej.ecos.is_empty() else K.ROJO, 1, 700)
	K.marco(c, Rect2(Vector2.ZERO, c.size), col)

## Los cuartos y las puertas del piso de `p` (torre_map o arena_map), en metros del mundo: el que llama ya puso la transformación. M = metros a cada lado.
static func cuartos(c: Control, t, p: Vector3, M: float) -> void:
	var cerca := Rect2(p.x - M * 1.3, p.z - M * 1.3, M * 2.6, M * 2.6)
	for s in t.planta(t.piso_en(p)):
		if s.lejos(p) > M * 1.5:
			continue
		for i in s.mod.ambientes.size():
			var a: Array = s.mod.ambientes[i]
			if s.alto > 1 and absf(s.xf.origin.y + a[4] - p.y) > 1.6:      # el otro piso de una doble altura
				continue
			var e0: Vector3 = s.xf * Vector3(a[0], 0, a[1])
			var e1: Vector3 = s.xf * Vector3(a[2], 0, a[3])
			var r := Rect2(minf(e0.x, e1.x), minf(e0.z, e1.z), a[2] - a[0], a[3] - a[1])
			if not cerca.intersects(r):
				continue
			var esc: bool = str(a[6]).begins_with("Escalera") or str(a[6]).begins_with("Ascensor")
			K.bloque(c, r, Color(1.0, 0.66, 0.2, 0.55) if esc else Color(0.55, 0.64, 0.74, lerpf(0.14, 0.46, s.luz[i].w)))
			K.marco(c, r, Color(0.93, 0.95, 0.97, 0.55), 0.14)
		for v in s.vivas:
			var e := Vector2(0.55, 0.15) if str(v.ori) == "h" else Vector2(0.15, 0.55)
			var q := Vector2(v.p.x, v.p.z)
			if cerca.has_point(q):
				K.bloque(c, Rect2(q - e, e * 2.0), K.ROJO if v.has("llave") and not v.abierta else (K.NOCHE if v.abierta else K.TEXTO))
