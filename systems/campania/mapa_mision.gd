extends "res://systems/torre/mundo_map.gd"
## EL EDIFICIO PARA UNA MISIÓN: los mismos sectores de MERIDIANO (nada nuevo que bajar), sólo los que se pisan en el capítulo; lo que da a otro lado queda cerrado con
## chapa. Las puertas arrancan cerradas y sin tarjeta, menos las que diga el capítulo. Sin class_name (paquete de código).

const CAPITULOS := {"c1": preload("res://systems/campania/capitulo1.gd")}

func _cap():
	return CAPITULOS.get(variante.get_slice(":", 3) if variante.count(":") > 2 else "c1", CAPITULOS.c1)

func _planear() -> void:
	var c = _cap()
	solo = c.SECTORES
	await super._planear()
	start = c.PUNTOS[0].p
	for s: Inst in insts:
		s.falla.clear()
		for v in s.vivas:
			if v.has("llave") and not str(v.llave) in c.CON_LLAVE:
				v.erase("llave")
			for a in c.ABIERTAS:                                 # puertas que ya están abiertas (el paso grande de un lugar a otro)
				if Vector2(v.p.x - a.x, v.p.z - a.z).length() < 0.6 and absf(v.p.y - a.y) < 1.0:
					v.abierta = true
	for q in c.CERRADO:
		var s := inst_en(q[0] + Vector3(0, 0.3, 0))
		if s == null:
			continue
		if not _tapones.has(s):
			_tapones[s] = []
		_tapones[s].append([s.inv * q[0], q[1], q[2], q[3], s.mod.ambiente(s.inv * (q[0] + (Vector3(-1.0, 0.3, 0) if q[1] else Vector3(0, 0.3, -1.0))))])

func _enlazar() -> void:
	super()
	for q in _cap().SIN_PASO:
		cruces = cruces.filter(func(x): return x.w.distance_to(q) > 1.0)
