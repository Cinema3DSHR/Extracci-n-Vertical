extends "res://systems/torre/mundo_map.gd"
## ARENA: una partida rápida en un pedazo de MERIDIANO. Se arman sólo sus sectores (los mismos módulos e imágenes de la extracción: nada nuevo que bajar), las aberturas
## que dan a lo demás quedan cerradas con chapa y las puertas de adentro, abiertas y quietas. Bases, zonas, bombas y red de caminos: assets/mapas/nightfall/mer_<id>/
## (tools/mundo/arenas.py). Para los modos es un mapa más (docs/MAPAS_Y_MODOS.md §3 bis). Sin class_name (paquete de código).

const RAIZ_MAPAS := "res://assets/mapas/nightfall/"          ## viajan en el paquete del mapa

static func es(id: String) -> bool:
	return id.begins_with("mer_")

func dir_nav() -> String:
	return RAIZ_MAPAS + id_mapa + "/"

func _planear() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir_nav() + "juego.json"))
	solo = j.sectores
	variante = ""
	await super._planear()
	j.erase("fotos")
	d = j
	var r: Array = j.rect
	rect = Rect2(r[0], r[1], r[2], r[3])
	start = Vector3(float(j.inicio[0]), float(j.inicio_y), float(j.inicio[1]))
	for s: Inst in insts:
		s.falla.clear()
		for a in MOD.MAX_AMB:                                    # todo prendido: acá se viene a pelear, no a buscar la llave de la luz
			s.on[a] = 1
			s.luz[a] = Vector4(1, 1, 1, 1)
		for v in s.vivas:
			var w: Vector3 = v.p
			var cerrada: bool = j.cerradas.any(func(c): return Vector2(w.x - float(c.c[0]), w.z - float(c.c[1])).length() < 0.3 and absf(w.y - float(c.y)) < 0.5)
			v.fija = true
			v.abierta = not cerrada
			v.erase("llave")
	for c in j.cierres:                                          # [sector, x, y, z, corre en x, ancho, alto]
		var s: Inst = _por[str(c[0])]
		var q := Vector3(float(c[1]), float(c[2]), float(c[3]))
		if not _tapones.has(s):
			_tapones[s] = []
		_tapones[s].append([q, int(c[4]) == 0, float(c[5]) + 0.1, float(c[6]) + 0.05, s.mod.ambiente(q + Vector3.UP * 0.2)])

## Es chica y se juega entera: queda toda armada (los rivales caminan, ven y tiran en cualquier parte).
func _deseados(foco: Vector3, _k: int) -> Dictionary:
	var q := {}
	for s: Inst in insts:
		q[s] = s.rect.get_center().distance_to(Vector2(foco.x, foco.z))
	return q
