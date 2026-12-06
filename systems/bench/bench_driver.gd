class_name BenchDriver
extends Node
## Jugador guionado del benchmark: escribe en `player.inp` (la misma interfaz ActorInput que usan el control del jugador y la IA)
## y reubica al jugador entre estaciones. NO inventa mecánicas: lo que no se puede hacer de forma fiable queda anotado en
## `no_disponible` (por ejemplo, subir de piso caminando por escaleras y ascensor). Es determinista: sólo depende del tiempo
## transcurrido y de la semilla fija, nunca del azar.
##
## Modos:
##   quieto        el jugador no hace nada
##   ruta          estaciones por piso (como las del captador): el jugador aparece en cada una y camina de un lado a otro
##   cambios_piso  N cambios de piso a intervalos fijos (el camino real de Game._process: piso nuevo → visibilidad y sueño de personajes)
##   combate       los rivales cercanos pasan a COMBATE y el jugador (inmortal) se mueve de un lado a otro
##   explosiones   N explosiones a intervalos fijos con el sistema Explosion existente
##   ruta_combate  ruta + rivales cercanos a COMBATE en cada estación (prueba prolongada)

var game: Game
var mode := "quieto"
var params := {}
var t := 0.0
var no_disponible: Array = []
var acciones := 0
var _stops: Array = []
var _stop_i := -1
var _dwell := 3.0
var _floor_order: Array = []
var _next_expl := 0
var _expl_done := 0
var _kinds: Array = []

func setup(g: Game, mode_: String, params_: Dictionary) -> void:
	game = g
	mode = mode_
	params = params_
	t = 0.0
	no_disponible.clear()
	acciones = 0
	_stop_i = -1
	var fh := float(game.tower.data.floor_h)
	var nf: int = (game.tower.data.floors as Array).size()
	var width := float(game.tower.data.width)
	match mode:
		"ruta", "ruta_combate":
			var xs := [12.0, 30.0, 48.0, 70.0]
			for f in nf:
				for x in xs:
					if x < width - 8.0:
						_stops.append(Vector3(x, f * fh + 0.12, 0.0))
			_dwell = clampf(float(params.get("duracion_total", 70.0)) / maxf(_stops.size(), 1), 2.0, 6.0)
			no_disponible.append("subir de piso caminando (escaleras, escaleras de mano, ascensor): no hay forma fiable sin modificar mecánicas; el recorrido reubica al jugador en cada estación")
		"cambios_piso":
			var order := [0, 2, 4, 1, 3, 5, 2, 0, 3, 1]
			for i in int(params.get("cambios", 20)):
				var f: int = clampi(order[i % order.size()], 0, nf - 1)
				_floor_order.append(f)
			_dwell = 3.0
			no_disponible.append("los cambios de piso son reubicaciones del jugador; el camino de visibilidad es el real (Game._process → _update_floor_visibility), el traslado físico no")
		"explosiones":
			_kinds = ["frag", "c4", "frag", "incendiary", "frag", "stun", "frag", "c4", "frag", "barrel"]
		_:
			pass

func _physics_process(delta: float) -> void:
	if game == null or not is_instance_valid(game) or game.player == null:
		return
	t += delta
	var p := game.player
	var inp := p.inp
	inp.clear_edges()
	match mode:
		"quieto":
			inp.move = Vector2.ZERO
		"ruta", "ruta_combate":
			var i := int(t / _dwell) % _stops.size()
			if i != _stop_i:
				_stop_i = i
				_teleport(_stops[i])
				if mode == "ruta_combate":
					_provoke(16.0)
			var ph := fmod(t, _dwell) / _dwell
			inp.move = Vector2(0.55 if ph < 0.5 else -0.55, 0.0)
		"cambios_piso":
			var n := int(t / _dwell)
			if n < _floor_order.size() and n != _stop_i:
				_stop_i = n
				var fh := float(game.tower.data.floor_h)
				_teleport(Vector3(30.0 + 6.0 * float(n % 3), float(_floor_order[n]) * fh + 0.12, 0.0))
			inp.move = Vector2.ZERO
		"combate":
			if _stop_i < 0:
				_stop_i = 0
				_provoke(30.0)
			elif fmod(t, 4.0) < delta:
				_provoke(30.0)
			var ph2 := fmod(t, 6.0) / 6.0
			inp.move = Vector2(0.5 if ph2 < 0.5 else -0.5, 0.0)
		"explosiones":
			var due := 2.0 + 4.0 * float(_expl_done)
			if _expl_done < int(params.get("explosiones", 10)) and t >= due:
				var side := 6.0 if _expl_done % 2 == 0 else -6.0
				var kind: String = _kinds[_expl_done % _kinds.size()]
				var e := Explosion.spawn(game, kind, p.global_position + Vector3(side, 1.0, 0.0), p)
				acciones += 1
				_expl_done += 1
				if e == null:
					no_disponible.append("explosión %s no creada" % kind)
			inp.move = Vector2.ZERO

func _teleport(pos: Vector3) -> void:
	var p := game.player
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	acciones += 1

## Pone en COMBATE a los rivales vivos y activos cercanos (mismo piso, hasta `radius` metros): la IA hace el resto con sus
## reglas normales (apuntar, disparar, moverse). Sólo cambia el estado inicial del bot.
func _provoke(radius: float) -> void:
	var p := game.player
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		var a := e as Actor
		if a == null or a.is_dead() or not a.can_process() or absf(a.global_position.y - p.global_position.y) > 2.0:
			continue
		if a.global_position.distance_to(p.global_position) > radius:
			continue
		for c in a.get_children():
			if c is BotBrain:
				(c as BotBrain).state = BotBrain.S.COMBAT
				(c as BotBrain).target = p
				(c as BotBrain).last_seen = p.global_position
				n += 1
	acciones += n
