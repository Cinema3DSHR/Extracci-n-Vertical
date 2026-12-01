class_name OperatorPanel
extends VBoxContainer
## Panel del operador (en la pausa): silueta en pose A con las zonas dañadas marcadas y, debajo, cada lesión con el consumible
## que la trata (venda, botiquín, kit quirúrgico) y un botón para usarlo; más inyecciones de vida y adrenalina.
## Pendiente: dibujo del operador (PNG) y vista de rayos X al abrir (docs/PENDIENTES.md).

signal use_item(id: String)

const ZONE_POS := {"cabeza": Vector2(60, 26), "órganos": Vector2(60, 84), "brazo": Vector2(22, 70), "mano": Vector2(10, 108),
	"pierna": Vector2(48, 170), "herida": Vector2(72, 120)}

var _actor: Actor

func setup(a: Actor) -> void:
	_actor = a
	add_theme_constant_override("separation", 6)
	var t := Label.new()
	t.text = "OPERADOR"
	t.add_theme_font_size_override("font_size", 26)
	add_child(t)
	var fig := Figure.new()
	fig.zones = a.injuries.zones()
	fig.custom_minimum_size = Vector2(120, 220)
	add_child(fig)
	var zs: Array = a.injuries.zones()
	if zs.is_empty():
		var ok := Label.new()
		ok.text = "Sin lesiones"
		ok.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6))
		add_child(ok)
	for z in zs:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = "%s · %s" % [str(z.zone).capitalize(), str(z.text)]
		l.add_theme_font_size_override("font_size", 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := Button.new()
		var it := str(z.item)
		b.text = "%s ×%d" % [str(Inventory.def(it).get("name", it)), a.inventory.count(it)]
		b.disabled = a.inventory.count(it) <= 0
		b.pressed.connect(func(): use_item.emit(it))
		row.add_child(b)
		add_child(row)
	for it in ["inj_life", "inj_adrenaline"]:
		var b := Button.new()
		b.text = "%s ×%d" % [str(Inventory.def(it).get("name", it)), a.inventory.count(it)]
		b.disabled = a.inventory.count(it) <= 0
		b.pressed.connect(func(): use_item.emit(it))
		add_child(b)

class Figure extends Control:
	var zones: Array = []
	func _draw() -> void:
		var ink := Color(0.85, 0.88, 0.95)
		var fill := Color(0.85, 0.88, 0.95, 0.12)
		# pose A: brazos separados en diagonal, piernas apenas abiertas
		var head := Vector2(60, 26)
		draw_circle(head, 15.0, fill)
		draw_arc(head, 15.0, 0, TAU, 24, ink, 2.0)
		var body := PackedVector2Array([Vector2(44, 46), Vector2(76, 46), Vector2(72, 120), Vector2(48, 120)])
		draw_colored_polygon(body, fill)
		draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[0]]), ink, 2.0)
		draw_polyline(PackedVector2Array([Vector2(44, 50), Vector2(14, 112)]), ink, 8.0)
		draw_polyline(PackedVector2Array([Vector2(76, 50), Vector2(106, 112)]), ink, 8.0)
		draw_polyline(PackedVector2Array([Vector2(52, 120), Vector2(40, 205)]), ink, 10.0)
		draw_polyline(PackedVector2Array([Vector2(68, 120), Vector2(80, 205)]), ink, 10.0)
		var shown := {}
		for z in zones:
			var zn := str(z.zone)
			if shown.has(zn) or not OperatorPanel.ZONE_POS.has(zn):
				continue
			shown[zn] = true
			var p: Vector2 = OperatorPanel.ZONE_POS[zn]
			draw_circle(p, 9.0, Color(0.9, 0.12, 0.1, 0.85))
			draw_arc(p, 9.0, 0, TAU, 20, Color.WHITE, 1.5)
