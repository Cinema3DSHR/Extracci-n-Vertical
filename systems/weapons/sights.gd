class_name Sights
extends RefCounted
## Miras de cada arma para apuntar en primera persona (ADS). El ojo se coloca detrás de la mira real del arma (marcador «Sight» de
## assets/weapons/models.json) a la distancia de ojo de cada tipo:
##   holo  → mira holográfica / punto rojo: se ve el marco de la mira a distancia y el punto en el centro
##   iron  → alza y guión: se alinea la muesca con el punto de mira del cañón
##   scope → visor de francotirador: el arma desaparece y se ve la retícula en un círculo (zoom)

const DEFAULTS := {
	"holo": {"relief": 0.13, "up": 0.0, "fov": 52.0},
	"iron": {"relief": 0.10, "up": 0.012, "fov": 56.0},
	"scope": {"relief": 0.08, "up": 0.0, "fov": 15.0},
	"dot": {"relief": 0.0, "up": 0.0, "fov": 62.0},
}

static var _data := {}

static func _load() -> void:
	if _data.is_empty() and FileAccess.file_exists("res://data/sights.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/sights.json"))
		if d is Dictionary:
			_data = d
	if _data.is_empty():
		_data = {"weapons": {}}

## {type, relief, up, fov, eye (local al arma)} del arma.
static func info(w: Firearm) -> Dictionary:
	_load()
	var ov: Dictionary = (_data.get("weapons", {}) as Dictionary).get(w.id, {})
	var t := str(ov.get("type", ""))
	if t == "":
		var wid := w.id
		if wid.begins_with("sniper") or wid in ["m4dmr", "flat_sniper_r", "flat_sniper_m", "scarh"]:
			t = "scope"
		elif w.is_pistol:
			t = "dot"                                # pistolas: por ahora sólo mira de punto (sin llevar el arma al ojo)
		else:
			t = str(_data.get("default_rifle", "iron"))
	var base: Dictionary = (DEFAULTS[t] as Dictionary).duplicate()
	for k in ov:
		base[k] = ov[k]
	base["type"] = t
	base["eye"] = w.sight + Vector3(0.0, float(base.up), float(base.relief))
	return base
