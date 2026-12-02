class_name OperatorBots
extends Node
## Relleno de la sala: hasta completar los 10 puestos con operadores controlados por la IA, con apodo y aspecto de jugador. Cada vez que
## entra un humano se saca un relleno (el más lejos de la vista). Los rellenos TOMAN el lugar de enemigos del mapa (no se suman), para no
## recargar el teléfono. Con la misma semilla de sala todos los clientes ven los mismos apodos.

signal changed(bots: int)

var tower: TowerBuilder
var capacity := 10
var humans := 1
var enabled := true
var names: Array = []
var bots: Array[Actor] = []
var _used_names := {}
var _rng := RandomNumberGenerator.new()
var _local: Actor

const LOOKS := ["alfa", "doc", "fantasma", "vigia"]

func setup(t: TowerBuilder, local: Actor, seed_: int, cap: int, humans_now: int, on := true) -> void:
	tower = t
	_local = local
	capacity = cap
	enabled = on
	_rng.seed = seed_
	names = NameGen.batch(_rng, cap * 2)
	set_humans(humans_now)

## Cuántos humanos hay en la sala (contándote a vos): se ajusta la cantidad de rellenos.
func set_humans(h: int) -> void:
	humans = maxi(h, 1)
	var want := maxi(capacity - humans, 0) if enabled else 0
	while bots.size() < want:
		if not _add_one():
			break
	while bots.size() > want:
		_remove_one()
	changed.emit(bots.size())

func _add_one() -> bool:
	var pool: Array[Actor] = []
	for e in tower.enemies:
		if is_instance_valid(e) and not e.is_dead() and not e.is_in_group("operator_bots"):
			pool.append(e)
	if pool.is_empty():
		return false
	var old: Actor = pool[_rng.randi() % pool.size()]
	var pos := old.global_position
	var wid := ""
	for slot in old.weapons:
		wid = (old.weapons[slot] as Firearm).id
		break
	if wid == "":
		wid = "m4a1"
	var parent := old.get_parent()
	tower.enemies.erase(old)
	old.queue_free()
	tower._enemy(parent, pos, str(LOOKS[_rng.randi() % LOOKS.size()]), wid, int(pos.y / float(tower.data.floor_h)))
	var a: Actor = tower.enemies.back()
	a.add_to_group("operator_bots")
	a.set_meta("display_name", _take_name())
	a.name = "Operador_%d" % bots.size()
	var lb := Label3D.new()
	lb.text = str(a.get_meta("display_name"))
	lb.font_size = 36
	lb.pixel_size = 0.004
	lb.position = Vector3(0, 2.15, 0)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.modulate = Color(1, 1, 1, 0.9)
	lb.set_meta("no_tech", true)
	a.add_child(lb)
	bots.append(a)
	return true

func _take_name() -> String:
	for n in names:
		if not _used_names.has(n):
			_used_names[n] = true
			return str(n)
	return "Operador%d" % _rng.randi_range(100, 999)

## Saca un relleno: el que está más lejos del jugador (sin que se note: desaparece fuera de la vista).
func _remove_one() -> void:
	var far: Actor = null
	var best := -1.0
	for b in bots:
		if not is_instance_valid(b):
			continue
		var d := b.global_position.distance_to(_local.global_position) if _local else 0.0
		if d > best:
			best = d
			far = b
	if far:
		bots.erase(far)
		_used_names.erase(str(far.get_meta("display_name", "")))
		tower.enemies.erase(far)
		far.queue_free()
	else:
		bots.clear()

func alive_count() -> int:
	bots = bots.filter(func(b): return is_instance_valid(b))
	return bots.size()
