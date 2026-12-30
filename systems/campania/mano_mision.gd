extends "res://systems/torre/mano.gd"
## Lo que hay a mano, más lo propio de la misión (mision.usables): el tablero de la luz y lo que pida cada paso. Sin class_name (paquete de código).

var _u = null

func _process(dt: float) -> void:
	var antes := _t
	super._process(dt)
	if antes - dt > 0.0 or inc == null or inc.yo == null or not is_instance_valid(inc.yo.a):
		return
	_u = null
	var w: Vector3 = inc.yo.a.global_position
	for x in inc.usables:
		var d: Vector3 = x.p - w
		if absf(d.y) < 2.2 and Vector2(d.x, d.z).length() < float(x.r):
			_u = x
			_poner("mision", w + inc.yo.a.aim_world() * 0.5 + Vector3.UP)

func prompt_for(a: Actor) -> String:
	return str(_u.tx) if que == "mision" and _u != null else super.prompt_for(a)

func use(a: Actor) -> void:
	if que == "mision":
		if _u != null:
			(_u.fn as Callable).call()
		return
	super.use(a)
