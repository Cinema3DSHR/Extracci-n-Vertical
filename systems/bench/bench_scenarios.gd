class_name BenchScenarios
extends RefCounted
## Escenarios del benchmark. Arma una partida REAL (`Game`, modo «rápida»: equipo prestado, no toca el depósito ni el perfil) y
## la deja lista; el calentamiento y la medición los hace BenchmarkRunner. Nada de esto cambia calidad, mapas ni mecánicas.
##  * Se fija la semilla antes de crear la partida.
##  * `game.over = true` evita el fin de la partida rápida, la pausa por pérdida de foco, el inventario y cualquier guardado de
##    progresión durante la prueba (la partida «en curso» del benchmark no se guarda ni cuenta).
##  * El jugador es inmortal sólo para que el escenario no termine; sus armas y las de los rivales son las normales.

const CFG_PATH := "res://data/benchmark.json"
const CHARS := ["alfa", "doc", "fantasma", "mortero", "vigia", "zapador"]

static func load_cfg() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	return d if d is Dictionary else {}

static func scenarios(cfg: Dictionary) -> Array:
	return cfg.get("escenarios", [])

static func find(cfg: Dictionary, id: String) -> Dictionary:
	for s in scenarios(cfg):
		if str(s.id) == id:
			return s
	return {}

## Valor del escenario o, si no lo define, el general (calentamiento_s, medicion_s, repeticiones…).
static func value(cfg: Dictionary, scen: Dictionary, key: String, default_):
	return scen.get(key, cfg.get(key, default_))

static func _frames(tree: SceneTree, n: int) -> void:
	for i in n:
		await tree.process_frame

## Arma el escenario. Devuelve {ok, game, driver, notas, no_disponible, error}.
static func setup(host: Node, scen: Dictionary, cfg: Dictionary, driver_parent: Node) -> Dictionary:
	var out := {"ok": false, "game": null, "driver": null, "notas": [], "no_disponible": [], "error": ""}
	var tree := host.get_tree()
	seed(int(cfg.get("semilla", 12345)))
	Settings.camera_distance = float(scen.get("camara", 9.0))
	var g := Game.new()
	g.map_id = str(scen.get("mapa", "torre"))
	g.mode = "rapida"
	host.add_child(g)
	g.over = true
	out.game = g
	await _frames(tree, 6)
	if g.player == null or g.tower == null:
		out.error = "la partida no se pudo armar"
		return out
	g.player.max_health = 10000000.0
	g.player.health = 10000000.0
	if g.controller:
		g.controller.set_physics_process(false)
		g.controller.set_process(false)
	g.player.inp = ActorInput.new()
	var drv := BenchDriver.new()
	drv.process_physics_priority = -20
	driver_parent.add_child(drv)
	out.driver = drv
	var total := float(value(cfg, scen, "calentamiento_s", 10.0)) + float(value(cfg, scen, "medicion_s", 60.0))
	var kind := str(scen.get("tipo", "ruta"))
	var fh := float(g.tower.data.floor_h)
	match kind:
		"ruta":
			drv.setup(g, "ruta", {"duracion_total": total})
		"cambios_piso":
			drv.setup(g, "cambios_piso", {"cambios": int(scen.get("cambios", 20))})
		"explosiones":
			drv.setup(g, "explosiones", {"explosiones": int(scen.get("explosiones", 10))})
		"enemigos":
			var added := _fill_active(g, int(scen.get("personajes", 10)), out)
			drv.setup(g, "quieto", {})
			out.notas.append("personajes activos pedidos %d; creados %d extra con TowerBuilder._enemy (nada se eliminó)" % [int(scen.get("personajes", 10)), added])
		"combate":
			g.player.global_position = Vector3(30.0, 1.0 * fh + 0.12, 0.0)
			g.player.reset_physics_interpolation()
			await _frames(tree, 3)
			var n := _spawn_around(g, 8, 1)
			out.notas.append("%d rivales extra alrededor del jugador en el piso 1; todos los cercanos pasan a COMBATE" % n)
			drv.setup(g, "combate", {})
		"prolongada":
			drv.setup(g, "ruta_combate", {"duracion_total": total})
		"anatomia":
			drv.setup(g, "quieto", {})
		_:
			out.error = "tipo de escenario desconocido: %s" % kind
			return out
	out.no_disponible.append_array(drv.no_disponible)
	await _frames(tree, 4)
	out.ok = true
	return out

## Agrega rivales hasta que haya `target` personajes ACTIVOS (contando al jugador). No elimina ni duerme a nadie.
static func _fill_active(g: Game, target: int, out: Dictionary) -> int:
	var fh := float(g.tower.data.floor_h)
	var width := float(g.tower.data.width)
	var pf := g.tower.floor_at(g.player.global_position.y + 0.5)
	var active := 1
	for e in g.tower.enemies:
		if is_instance_valid(e) and e.can_process() and not e.is_dead():
			active += 1
	var added := 0
	if active >= target:
		out.notas.append("ya había %d personajes activos (≥ %d): no se agregó ninguno" % [active, target])
		return 0
	while active < target:
		var x := 8.0 + fmod(float(added) * 7.3, maxf(width - 16.0, 10.0))
		g.tower._enemy(g.tower.floors_nodes[pf], Vector3(x, pf * fh + 0.12, 0.0), CHARS[added % CHARS.size()], "m4a1", pf)
		active += 1
		added += 1
	return added

static func _spawn_around(g: Game, count: int, floor_i: int) -> int:
	var fh := float(g.tower.data.floor_h)
	var px := g.player.global_position.x
	for i in count:
		var side := 1.0 if i % 2 == 0 else -1.0
		var x := px + side * (6.0 + float(i / 2) * 2.5)
		g.tower._enemy(g.tower.floors_nodes[floor_i], Vector3(x, floor_i * fh + 0.12, 0.0), CHARS[i % CHARS.size()], "m4a1", floor_i)
	return count
