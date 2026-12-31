extends SceneTree
## Arma el paquete de un mapa suelto en un segundo, sin exportar el proyecto (lo usa tools/mapas/soltar.py):
##   godot --headless --path . -s tools/mapas/empaquetar.gd -- <id> <salida.pck> [otro id]
## Entra todo lo de assets/mapas/<id>/ menos lo que sólo sirve para hacerlo; las imágenes y sonidos, ya importados para el teléfono.
const NO := ["portada_chica.webp", "mapa.json", "ficha.json", "liviano.json"]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var de := "res://assets/mapas/%s/" % a[0]
	var como := "res://assets/mapas/%s/" % (a[2] if a.size() > 2 else a[0])
	var p := PCKPacker.new()
	p.pck_start(a[1])
	var n := 0
	for r in _todo(de):
		if r.get_file() in NO or r.ends_with(".gd") or r.ends_with(".tscn") or r.ends_with(".tres") or r.ends_with(".res"):      # un mapa suelto es sólo datos: nunca código
			continue
		if FileAccess.file_exists(r + ".import"):
			continue
		p.add_file(como + r.trim_prefix(de), r)
		n += 1
		if r.ends_with(".import"):
			var c := ConfigFile.new()
			c.load(r)
			for d in c.get_value("deps", "dest_files", []):
				if not str(d).contains(".s3tc.") and not str(d).contains(".bptc."):      # ésas son para la computadora
					p.add_file(d, d)
					n += 1
	p.flush()
	print("EMPAQUETADO ", n, " archivos")
	quit()
func _todo(d: String) -> Array:
	var r := []
	for f in DirAccess.get_files_at(d):
		r.append(d + f)
	for s in DirAccess.get_directories_at(d):
		r.append_array(_todo(d + s + "/"))
	return r
