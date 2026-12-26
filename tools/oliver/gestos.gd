extends SceneTree
## Las curas de OLIVER (NIGHTFALL LAB): buscar la cosa en su bolsillo, atenderse y volver. Copia sólo esos clips de bolsillos.res, a nuestra escala y sin las pistas del fusil (acá lo maneja c90_actor).
##   godot --headless --path . -s tools/oliver/gestos.gd -- <recursos de nightfall_lab>      →  assets/equipo/oliver/gestos.res
const ESC := 0.95245                  ## el esqueleto ya viene en metros en oliver.scn: 1,86 × 0,95245 respecto del de Nexus
const DE := ["busca_", "cura_", "dos_", "tercia_"]

func _initialize() -> void:
	var l: AnimationLibrary = load(OS.get_cmdline_user_args()[0].trim_suffix("/") + "/equipo/bolsillos.res")
	var o := AnimationLibrary.new()
	for n in l.get_animation_list():
		if not DE.any(func(d): return String(n).begins_with(d)):
			continue
		var a: Animation = l.get_animation(n).duplicate(true)
		for t in range(a.get_track_count() - 1, -1, -1):
			var h := String(a.track_get_path(t).get_concatenated_subnames())
			if not (h.begins_with("mixamorig_") or h.begins_with("antebrazo_")):
				a.remove_track(t)
			elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, a.track_get_key_value(t, k) * 1.86 * ESC)
		for m in l.get_animation(n).get_meta_list():
			a.set_meta(m, l.get_animation(n).get_meta(m))
		o.add_animation(n, a)
	print("GESTOS ", o.get_animation_list().size(), " ", ResourceSaver.save(o, "res://assets/equipo/oliver/gestos.res", ResourceSaver.FLAG_COMPRESS))
	quit()
