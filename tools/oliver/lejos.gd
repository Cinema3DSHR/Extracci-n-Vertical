extends Node
## Ver tools/oliver/lejos.py.
const ROPA := preload("res://systems/actor/ropa.gd")
func _ready() -> void:
	var u := OS.get_cmdline_user_args()
	var sal := {}
	for f in (DirAccess.get_files_at(ROPA.D) if u[0] != "puesto" else PackedStringArray()):
		var r: Resource = load(ROPA.D + f) if f.ends_with(".res") else null
		if r == null or not r.has_meta("a"):
			continue
		var a: Array = r.get_meta("a")
		var n := f.get_basename()
		if u[0] == "saca":
			var v := []
			for p in a[Mesh.ARRAY_VERTEX]: v.append_array([p.x, p.y, p.z])
			var t := []
			for p in a[Mesh.ARRAY_TEX_UV]: t.append_array([p.x, p.y])
			var c := []
			for p in a[Mesh.ARRAY_COLOR]: c.append_array([p.r, p.g, p.b, p.a])
			FileAccess.open("%s/%s.json" % [u[1], n], FileAccess.WRITE).store_string(JSON.stringify({"v": v, "uv": t, "c": c, "i": Array(a[Mesh.ARRAY_INDEX])}))
		else:
			var l := []
			for q in JSON.parse_string(FileAccess.get_file_as_string("%s/%s.sal" % [u[1], n])):
				var ix := PackedInt32Array()
				for i in q: ix.append(int(i))
				l.append(ix)
			sal[n] = l
	if u[0] == "junta":
		var r := Resource.new()
		r.set_meta("lejos", sal)
		ResourceSaver.save(r, ROPA.LEJOS_RES, ResourceSaver.FLAG_COMPRESS)
		ROPA.releer()
		var l: Array = ROPA.de_verdad(ROPA.DE_ENTRADA)
		var q: Array = ROPA._numeros(l)
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[0], [], q[1])
		m.set_meta("vistas", q[2])
		ResourceSaver.save(m, ROPA.PUESTO, ResourceSaver.FLAG_COMPRESS)
		print("puesto ", q[0][Mesh.ARRAY_INDEX].size() / 3, " ", q[1].values().map(func(x): return x.size() / 3))
	if u[0] in ["junta", "puesto"]:                             # «puesto»: sólo el operador de entrada, versión de la partida
		var l: Array = ROPA.de_verdad(ROPA.DE_ENTRADA)
		var m: ArrayMesh = ROPA._fabrica(ROPA._numeros(l, true), true)
		ResourceSaver.save(m, ROPA.PUESTO_JUEGO, ResourceSaver.FLAG_COMPRESS)
		print("en la partida ", [m.surface_get_array_len(0)] + m.get_meta("niveles").slice(1).map(func(x): return x.surface_get_array_len(0)), " puntos")
	get_tree().quit()
