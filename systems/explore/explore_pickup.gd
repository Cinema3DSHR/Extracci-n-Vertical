class_name ExplorePickup
extends Node3D
## Objeto del suelo que se USA (botón USAR): munición, botiquín, granadas o un arma. Se dibuja como cajas lisas de color tenue.
## kind: "ammo" | "medkit" | "grenade" | "weapon" (con `weapon_id`).

var kind := "ammo"
var weapon_id := ""
var _used := false

static func make(parent: Node, k: String, pos: Vector3, wid := "") -> ExplorePickup:
	var p := ExplorePickup.new()
	p.kind = k
	p.weapon_id = wid
	parent.add_child(p)
	p.global_position = pos
	return p

func _ready() -> void:
	add_to_group("explore_use")
	match kind:
		"ammo":
			add_child(ExploreMap.box_mesh(Vector3(0.34, 0.2, 0.22), Color(0.52, 0.56, 0.38), Vector3(0, 0.1, 0)))
			add_child(ExploreMap.box_mesh(Vector3(0.36, 0.05, 0.24), Color(0.95, 0.80, 0.30), Vector3(0, 0.215, 0)))
		"medkit":
			add_child(ExploreMap.box_mesh(Vector3(0.36, 0.2, 0.26), Color(0.93, 0.93, 0.92), Vector3(0, 0.1, 0)))
			add_child(ExploreMap.box_mesh(Vector3(0.22, 0.205, 0.07), Color(0.86, 0.30, 0.30), Vector3(0, 0.1, 0)))
			add_child(ExploreMap.box_mesh(Vector3(0.07, 0.205, 0.22), Color(0.86, 0.30, 0.30), Vector3(0, 0.1, 0)))
		"grenade":
			add_child(ExploreMap.box_mesh(Vector3(0.12, 0.17, 0.12), Color(0.45, 0.52, 0.34), Vector3(0, 0.09, 0)))
			add_child(ExploreMap.box_mesh(Vector3(0.05, 0.05, 0.05), Color(0.8, 0.8, 0.82), Vector3(0, 0.2, 0)))
		"weapon":
			var f := Firearm.create(weapon_id)
			var m := f.model
			f.remove_child(m)
			add_child(m)
			f.free()
			m.rotation_degrees = Vector3(0, randf_range(0, 360), 90)      # plano sobre el suelo (de costado)
			m.position = Vector3(0, 0.12, 0)
	# marca amarilla en el piso
	add_child(ExploreMap.box_mesh(Vector3(0.7, 0.01, 0.7), Color(0.95, 0.82, 0.35), Vector3(0, 0.006, 0)))

func can_use() -> bool:
	return not _used

func label() -> String:
	match kind:
		"ammo": return "Munición"
		"medkit": return "Botiquín"
		"grenade": return "Granadas"
		_: return str(Firearm.all_stats().get(weapon_id, {}).get("name", weapon_id))

func use(who: Node) -> void:
	var a := who as ExplorePlayer
	if a == null or _used:
		return
	match kind:
		"ammo":
			var w := a.weapon()
			if w == null:
				return
			w.reserve += int(w.stats.mag) * 2
		"medkit":
			if a.health >= a.max_health - 0.5 and a.injuries.bleeding <= 0.0:
				return
			a.health = minf(a.max_health, a.health + 55.0)
			a.injuries.bleeding = 0.0
		"grenade":
			a.grenades["frag"] = int(a.grenades.get("frag", 0)) + 2
		"weapon":
			var slot := "secondary" if bool(Firearm.all_stats()[weapon_id].get("hold", "rifle") == "pistol") else "primary"
			var old = a.weapons.get(slot)
			a.give_weapon(slot, weapon_id)
			a.equip(slot)
			if old is Firearm and (old as Firearm).id != weapon_id and get_parent() != null:
				# deja el arma que tenía en el suelo
				var oid := (old as Firearm).id
				call_deferred("_drop_old", oid)
	Sfx.play({"ammo": "pickup_ammo", "medkit": "pickup_medkit", "weapon": "pickup_weapon"}.get(kind, "pickup_item"), global_position, -3.0, 1.0, 3.0, a)
	_used = true
	remove_from_group("explore_use")
	queue_free()

func _drop_old(oid: String) -> void:
	ExplorePickup.make(get_parent(), "weapon", global_position + Vector3(0.6, 0, 0.3), oid)
