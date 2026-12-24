extends SceneTree
## Baja un mapa como lo hace el menú, sobre una «APK» sin mapas. Lo corre tools/test_mapas.sh
func _initialize() -> void:
	_ir.call_deferred()
func _ir() -> void:
	var id := OS.get_environment("EV_MAPA")
	var q := OS.get_environment("EV_ESPERA")                    # listo | error
	var P = load("res://systems/core/paquetes.gd").new()
	root.add_child(P)
	print("ANTES ", P.estado(id))
	for i in 600:
		if P.packs.has(id): break
		await process_frame
	print("LISTA %s %.1f MB" % [P.packs.keys(), P.mb(id)])
	P.bajar(id)
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 45000 and not P.estado(id) in ["listo", "error"]:
		await process_frame
	print("DESPUES %s %s" % [P.estado(id), P.error.get(id, "")])
	if P.estado(id) == "listo":
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/mapas/%s/mapa.json" % id))
		var idx = JSON.parse_string(FileAccess.get_file_as_string("res://assets/mapas/%s/h/indice.json" % id))
		var z: String = idx.keys()[0]
		var tex = load("res://assets/mapas/%s/h/%s.webp" % [id, z])
		print("USABLE %s %s bin=%s" % [d.nombre, tex != null and tex.get_width() > 0, FileAccess.file_exists("res://assets/mapas/%s/h/%s.bin" % [id, z])])
	quit(0 if P.estado(id) == q else 1)
