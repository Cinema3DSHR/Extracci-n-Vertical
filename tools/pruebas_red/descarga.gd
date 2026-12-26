extends SceneTree
## Baja un mapa como lo hace el menú, sobre una «APK» sin mapas. Lo corre tools/test_mapas.sh
func _initialize() -> void:
	_ir.call_deferred()
func _ir() -> void:
	var id := OS.get_environment("EV_MAPA")
	var q := OS.get_environment("EV_ESPERA")                    # listo | error
	DirAccess.make_dir_recursive_absolute("user://content")          # un mapa de antes que ya no se publica: tiene que irse solo
	for n in ["mapa_viejo.pck", "mapa_viejo.pck.seg000", "personajes.pck"]:
		FileAccess.open("user://content/" + n, FileAccess.WRITE).store_string("x")
	FileAccess.open("user://content/instalado.json", FileAccess.WRITE).store_string(JSON.stringify({"mapa_viejo": {"version": "1"}, "personajes": {"version": "1"}}))
	var P = load("res://systems/core/paquetes.gd").new()
	root.add_child(P)
	print("ANTES ", P.estado(id))
	for i in 600:
		if P.packs.has(id): break
		await process_frame
	print("LISTA %s %.1f MB" % [P.packs.keys(), P.mb(id)])
	P.bajar(id)
	var quedan := DirAccess.get_files_at("user://content")
	var inst: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://content/instalado.json"))
	print("RETIRADOS ", id != "nightfall" or (not "mapa_viejo.pck" in quedan and not "mapa_viejo.pck.seg000" in quedan and "personajes.pck" in quedan and inst.keys() == ["personajes"]))
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 45000 and not P.estado(id) in ["listo", "error"]:
		await process_frame
	print("DESPUES %s %s" % [P.estado(id), P.error.get(id, "")])
	if P.estado(id) == "listo" and id == "nightfall":             # MERIDIANO: sus módulos, las arenas y la ciudad; se arma de verdad con lo que bajó
		var idx = JSON.parse_string(FileAccess.get_file_as_string("res://assets/mapas/nightfall/h/indice.json"))
		var bien: bool = load("res://assets/mapas/nightfall/h/ciudad_baja.webp") != null
		var n := 0
		var are := 0
		for m in DirAccess.get_directories_at("res://assets/mapas/nightfall"):
			if m == "h":
				continue
			if m.begins_with("mer_"):
				are += int(P.estado(m) == "listo" and FileAccess.file_exists("res://assets/mapas/nightfall/%s/nav.json" % m))
				continue
			var mod = load("res://systems/torre/modulo.gd").de(m)
			bien = bien and mod != null and not mod.orden_z.is_empty()
			for z in mod.orden_z:
				bien = bien and mod.zonas[z].malla != null and mod.zonas[z].on_b != null
			n += 1
		print("USABLE %d módulos y %d arenas %s bin=%s" % [n, are, bien and n >= 43 and are >= 18, idx != null])
	elif P.estado(id) == "listo" and id == "liviano":             # no es un mapa suelto: se apoya en MERIDIANO (EV_MAS) y le cambia lo que se dibuja en los sectores que trae
		var MOD = load("res://systems/torre/modulo.gd")
		var bien: bool = ProjectSettings.load_resource_pack(OS.get_environment("EV_MAS"), false) and MOD.hay_liviano()
		MOD.usar_liviano(true)
		var n := 0
		for m in DirAccess.get_directories_at("res://assets/mapas/liviano"):
			if m == "h":
				continue
			var mod = MOD.de(m)
			bien = bien and mod != null and "liviano" in mod._h and not mod.orden_z.is_empty()
			for z in mod.orden_z:
				bien = bien and mod.zonas[z].malla != null and mod.zonas[z].on_b != null and load(mod._h + z + ".webp") != null
			n += 1
		bien = bien and MOD.de("hotel") != null and not "liviano" in MOD.de("hotel")._h      # y el que no tiene versión liviana sale del completo
		print("USABLE %d sectores %s bin=%s" % [n, bien and n > 0, bien])
	elif P.estado(id) == "listo":
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/mapas/%s/juego%s.json" % [id, "_7" if id == "tren" else ""]))
		var idx = JSON.parse_string(FileAccess.get_file_as_string("res://assets/mapas/%s/h/indice.json" % id))
		var z: String = idx.keys()[0]
		var tex = load("res://assets/mapas/%s/h/%s.webp" % [id, z])
		print("USABLE %s %s bin=%s" % [d.nombre, tex != null and tex.get_width() > 0, FileAccess.file_exists("res://assets/mapas/%s/h/%s.bin" % [id, z])])
	quit(0 if P.estado(id) == q else 1)
