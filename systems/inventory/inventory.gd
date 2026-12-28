class_name Inventory
extends RefCounted
## Inventario del jugador: objetos por id (data/items.json) con cantidad. Al extraer se suma el valor.

signal changed

static var _items := {}
var items := {}          ## id → cantidad

static func defs() -> Dictionary:
	if _items.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
		for k in d:
			if not str(k).begins_with("_"):
				_items[k] = d[k]
	return _items

static func def(id: String) -> Dictionary:
	return defs().get(id, {"name": id, "type": "componente", "value": 0})

func add(id: String, n := 1) -> void:
	items[id] = int(items.get(id, 0)) + n
	changed.emit()

func remove(id: String, n := 1) -> bool:
	if int(items.get(id, 0)) < n:
		return false
	items[id] = int(items[id]) - n
	if items[id] <= 0:
		items.erase(id)
	changed.emit()
	return true

func count(id: String) -> int:
	return int(items.get(id, 0))


