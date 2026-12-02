class_name Gear
extends RefCounted
## Catálogo del equipo que se viste (data/gear.json): casco, chaleco, cinturón y mochila.
## Una pieza concreta es un Dictionary {id, dur} (la vida útil baja con los golpes y se guarda en el perfil).

const KINDS := ["helmet", "vest", "belt", "pack"]
const KIND_NAME := {"helmet": "CASCO", "vest": "CHALECO", "belt": "CINTURÓN", "pack": "MOCHILA"}
static var _d := {}

static func data() -> Dictionary:
	if _d.is_empty():
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gear.json"))
		for k in j:
			if not str(k).begins_with("_"):
				_d[k] = j[k]
	return _d

static func is_gear(id: String) -> bool:
	return data().has(id)

static func def(id: String) -> Dictionary:
	return data().get(id, {})

static func slots_of(piece) -> int:
	return int(def(str(piece.id)).get("slots", 0)) if piece is Dictionary else 0

static func piece(id: String) -> Dictionary:
	return {"id": id, "dur": float(def(id).get("dur", 0))}

## Protección actual (0–1): la de la pieza mientras le quede vida útil.
static func prot(piece) -> float:
	if not (piece is Dictionary):
		return 0.0
	var d := def(str(piece.id))
	if float(d.get("dur", 0)) <= 0.0 or float(piece.get("dur", 0.0)) <= 0.0:
		return 0.0
	return float(d.get("prot", 0.0))

static func icon_path(id: String) -> String:
	return "res://assets/icons/%s.png" % id

## Ícono de equipo y consumibles. La munición («ammo:<calibre>_<tipo>») y las armas se dibujan desde sus modelos propios (WeaponIcons).
static func icon(id: String) -> Texture2D:
	var ic := id
	if not is_gear(id):
		ic = str(Inventory.def(id).get("icon", id))
	var path := icon_path(ic)
	return load(path) if ResourceLoader.exists(path) else null
