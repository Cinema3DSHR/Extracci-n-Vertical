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

## Ícono de cualquier objeto del depósito (equipo, consumibles, munición «ammo:<calibre>_<tipo>», armas).
static func icon(id: String) -> Texture2D:
	var ic := id
	if id.begins_with("ammo:"):
		ic = ammo_icon_for_key(id.substr(5))
	elif not is_gear(id):
		ic = str(Inventory.def(id).get("icon", id))
	var path := icon_path(ic)
	return load(path) if ResourceLoader.exists(path) else null

static func ammo_icon_for_key(key: String) -> String:
	if key.begins_with("12"):
		return "ammo_shotgun_buckshot"
	if key.begins_with("127") or key.begins_with("338") or key.begins_with("762") or key.begins_with("300"):
		return "ammo_127_ap"
	if key.begins_with("9") or key.begins_with("45") or key.begins_with("38") or key.begins_with("357") or key.begins_with("22") or key.begins_with("40") or key.begins_with("10"):
		return "ammo_9mm_common"
	return "ammo_556_common"
