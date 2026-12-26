extends "res://systems/torre/mundo_map.gd"
## MERIDIANO con un solo sector armado, para la lámina del corte (tests/corte.gd).
var este: Array = []
func _deseados(_p: Vector3, _k: int) -> Dictionary:
	var r := {}
	for s in este:
		r[s] = 0.0
	return r
func armar(l: Array) -> void:
	este = l
	var c: Vector2 = l[0].rect.get_center()
	_focus = Vector3(c.x, l[0].piso * ALTO, c.y)
	piso = l[0].piso
	por_puertas = false
	_acomodar()
	while not _cola.is_empty():
		_avanzar()
	for s: Inst in l:
		for z in s.mod.orden_z:
			s.mod.pedir_zona(z)
		s.mod.recibir(true)
		_texturas(s.mod)
		for a in MOD.MAX_AMB:
			s.on[a] = 1
			s.luz[a] = Vector4(1, 1, 1, 1)
		for q in s.mats:
			q[0].set_shader_parameter("luz", s.luz)
		for q in s.mallas + s.extras:
			q[0].visible = true
		vidrios.ver(s, true)
		for p in s.puertas:
			_ver_puerta(p, true)
	if ciudad != null:
		ciudad.visible = false
