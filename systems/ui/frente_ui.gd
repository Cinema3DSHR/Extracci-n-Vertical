extends Control
## EL FRENTE (modo CONFLICTO), mientras esperás volver: el tren entero, vagón por vagón, con todos los que están peleando (puntos rojos = rivales, azules = los tuyos).
## Se toca el vagón propio donde querés entrar: con el rojo a la vista, el riesgo lo elegís vos. Arriba, PEDIR MÉDICO. Lo crea hud_partida.gd. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const ALTO_BOTON := 46.0
const VERDE := Color(0.46, 0.90, 0.58)
var p                                       ## partida.gd
var _fotos := {}
var _tipos: Array = []
var _ya := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tipos = p.mapa.d.get("vagones", [])
	for t in _tipos:
		var r := "res://systems/ui/fotos/tren_carga_v_%s.webp" % t
		if not _fotos.has(t) and ResourceLoader.exists(r):
			_fotos[t] = load(r)
	visible = false

func _process(_dt: float) -> void:
	var ver: bool = p.yo != null and not p.yo.vivo and not p.fin
	if ver != visible:
		visible = ver
		p.juego.hud.tapa = self if ver else null                       # los toques que caen acá son de este dibujo, no de los controles
	if visible:
		queue_redraw()

func _boton() -> Rect2:
	return Rect2(size.x * 0.5 - 125.0, 0.0, 250.0, ALTO_BOTON - 8.0)

func _caja(i: int) -> Rect2:
	var w: float = size.x / p.zonas.size()
	return Rect2(i * w + 2.0, ALTO_BOTON, w - 4.0, size.y - ALTO_BOTON - 24.0)

func _gui_input(e: InputEvent) -> void:
	if not ((e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed)):
		return
	accept_event()
	if Engine.get_process_frames() == _ya:                              # el toque llega dos veces (como dedo y como ratón)
		return
	_ya = Engine.get_process_frames()
	if e.position.y < ALTO_BOTON:
		if _boton().has_point(e.position):
			p.regla.pedir("medico")
		return
	var i := clampi(int(e.position.x / size.x * p.zonas.size()), 0, p.zonas.size() - 1)
	if i in p.regla.mios():
		p.regla.elegir(i)
		Sfx.play_ui("nf_boton", -8.0)

func _x(v: Vector3) -> float:
	return clampf((v.x - float(p.zonas[0].rect[0]) + 3.4) / (20.0 * p.zonas.size()) * size.x, 5.0, size.x - 5.0)

func _draw() -> void:
	var l: Array = p.regla.mios()
	var va: int = p.regla.destino()
	var c: Dictionary = p.regla.caidos.get(p.yo, {})
	var b := _boton()
	if c.get("va") == null:
		K.placa(self, b, Color(K.NOCHE, 0.9), VERDE, 2.0)
		K.pinta_icono(self, "curar", b.position + Vector2(28, b.size.y * 0.5), 24, VERDE)
		K.pinta(self, "PEDIR MÉDICO", b.get_center() + Vector2(14, 7), 20, VERDE, 1, 700)
	for i in p.zonas.size():
		var z: Dictionary = p.zonas[i]
		var r := _caja(i)
		var puede: bool = i in l
		K.bloque(self, r, Color(K.NOCHE, 0.88))
		var f: Texture2D = _fotos.get(_tipos[i] if i < _tipos.size() else "")
		if f != null:
			var k := r.size.x / r.size.y
			var t := f.get_size()
			var w := minf(t.x, t.y * k)
			var h := minf(t.y, t.x / k)
			draw_texture_rect_region(f, r, Rect2((t - Vector2(w, h)) * 0.5, Vector2(w, h)), Color(1, 1, 1, 0.85 if puede else 0.3))
		K.bloque(self, Rect2(r.position.x, r.end.y, r.size.x, 4.0), K.AZUL if z.duenio == 1 else (K.ROJO if z.duenio == 2 else K.SUAVE))
		if i == va:
			K.marco(self, r.grow(1.0), K.FUERTE, 3.0)
			K.pinta(self, "ENTRÁS ACÁ", Vector2(r.get_center().x, r.end.y + 21.0), 14, K.FUERTE, 1, 700)
	var y0 := ALTO_BOTON + 8.0
	var alto := size.y - ALTO_BOTON - 40.0
	for g in p.gente:
		if g.vivo:
			var q: Vector3 = g.pos()
			K.disco(self, Vector2(_x(q), y0 + clampf((q.z + 6.0) / 12.0, 0.0, 1.0) * alto), 5.0, K.AZUL if g.eq == 1 else K.ROJO)
	if not c.is_empty():
		K.pinta_icono(self, "calavera", Vector2(_x(c.p), y0 + clampf((c.p.z + 6.0) / 12.0, 0.0, 1.0) * alto), 20, K.FUERTE)
