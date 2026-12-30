class_name RankingScreen
extends Control
## RANKING MUNDIAL (dueño 30/12/2026): una sola tabla con los jugadores y los rivales del edificio, por lo que hacen en la extracción. Con los mismos puntos va primero la persona.
## La arma el servidor (función `ranking`, supabase/migrations/20261230000000_mundo.sql); sin conexión no hay tabla.

signal closed

const K := preload("res://systems/ui/kit_ui.gd")
var _list: VBoxContainer
var _me: Label

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	K.fondo(self, "mer_terraza_2", 0.26)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	root.add_child(K.cabeza("RANKING", func(): closed.emit(), false))
	_me = K.texto("", 21, K.FUERTE, 700)
	root.add_child(_me)
	root.add_child(K.texto("Suman las extracciones: salir con vida, las bajas y lo que sacás. Caer o abandonar resta. Los que llevan el ícono son jugadores; los demás, rivales del edificio.", 15, K.SUAVE, 500))
	var t := Fila.new()
	t.d = {}
	root.add_child(t)
	var sc := SafeScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	sc.add_child(_list)
	_load()

## Un renglón: puesto, quién, puntos, extracciones, bajas, muertes. Sin datos, los títulos.
class Fila extends Control:
	var d := {}
	const COL := [["PUNTOS", 0.56], ["EXTRACCIONES", 0.71], ["BAJAS", 0.84], ["MUERTES", 0.97]]
	func _init() -> void:
		custom_minimum_size = Vector2(0, 38)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if d.is_empty():
			K.pinta(self, "#", Vector2(52, 26), 14, K.SUAVE, 2, 600, false)
			K.pinta(self, "QUIÉN", Vector2(104, 26), 14, K.SUAVE, 0, 600, false)
			for c in COL:
				K.pinta(self, c[0], Vector2(size.x * c[1], 26), 14, K.SUAVE, 2, 600, false)
			return
		var yo: bool = d.get("yo", false)
		var p: bool = d.get("persona", false)
		var n := int(d.puesto)
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.FUERTE, 0.20) if yo else Color(K.PIZARRA, 0.88), K.FUERTE if yo else K.LINEA, 1.4 if yo else 1.0, 7)
		K.pinta(self, str(n), Vector2(52, 27), 21 if n < 1000 else 17, K.FUERTE if n <= 3 or yo else K.TEXTO, 2, 800, false)
		if p:
			K.pinta_icono(self, "usuario", Vector2(79, 19), 22, K.FUERTE)
		K.pinta(self, str(d.nombre), Vector2(104, 27), 20, K.TEXTO if p else Color(K.TEXTO, 0.78), 0, 700 if p else 500, false)
		var v := [int(d.puntos), int(d.extracciones), int(d.bajas), int(d.muertes)]
		for i in 4:
			K.pinta(self, str(v[i]), Vector2(size.x * COL[i][1], 27), 20, K.FUERTE if i == 0 else K.TEXTO, 2, 700 if i == 0 else 500, false)

func _fila(d: Dictionary) -> void:
	var f := Fila.new()
	f.d = d
	_list.add_child(f)

func _load() -> void:
	_me.text = "Conectando…"
	if not Online.en_linea():
		_me.text = "Estás jugando sin conexión. Para entrar en el ranking, registrate o entrá como invitado en CUENTA."
		return
	var r: Dictionary = await Online.ranking(50)
	if not is_inside_tree():
		return
	if r.is_empty():
		_me.text = "No hay conexión con el servidor."
		return
	var yo = r.get("yo")
	_me.text = "%s · puesto %d de %d · %d puntos" % [Online.player_name, int(yo.puesto), int(r.total), int(yo.puntos)] if yo is Dictionary else "Todavía no estás en la tabla: entrás con tu primera extracción."
	for d in r.arriba:
		_fila(d)
	var ult := int(r.arriba.back().puesto) if not r.arriba.is_empty() else 0
	if yo is Dictionary and int(yo.puesto) > ult:                  # más abajo: vos y los que tenés al lado
		_list.add_child(K.texto("· · ·", 18, K.SUAVE, 700))
		for d in r.cerca:
			if int(d.puesto) > ult:
				_fila(d)
	if r.arriba.is_empty():
		_list.add_child(K.texto("Todavía no jugó nadie. El primero que salga con vida abre la tabla.", 19, K.TEXTO, 500))
