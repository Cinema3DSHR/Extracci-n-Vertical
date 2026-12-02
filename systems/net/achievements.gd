class_name Achievements
extends RefCounted
## Logros (data/achievements.json). `evaluate` devuelve las claves que se cumplen con el resultado de una partida y el estado del perfil;
## el servidor ignora las que ya estaban y devuelve las nuevas.

static var _d := {}

static func defs() -> Dictionary:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/achievements.json"))
		if j is Dictionary:
			for k in j:
				if not str(k).begins_with("_"):
					_d[k] = j[k]
	return _d

static func name_of(key: String) -> String:
	return str(defs().get(key, {}).get("name", key))

## result: {result: "extraido"|"muerto"|"abandono", kills, loot, secs}
static func evaluate(result: Dictionary) -> Array:
	var out: Array = []
	var extracted := str(result.get("result", "")) == "extraido"
	var kills := int(result.get("kills", 0))
	var loot := int(result.get("loot", 0))
	var secs := int(result.get("secs", 0))
	if extracted:
		out.append("primera_extraccion")
		if loot >= 5000:
			out.append("botin_5000")
		if loot >= 20000:
			out.append("botin_20000")
		if kills == 0:
			out.append("fantasma")
		if secs >= 600:
			out.append("maraton")
	if kills >= 5:
		out.append("cazador")
	if Profile.owned.size() >= 8:
		out.append("arsenal")
	if Profile.credits >= 20000:
		out.append("ricachon")
	var vest = Profile.worn.get("vest")
	if vest is Dictionary and int(Gear.def(str(vest.id)).get("lvl", 0)) >= 3:
		out.append("blindado")
	return out
