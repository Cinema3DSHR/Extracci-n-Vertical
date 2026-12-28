extends "res://tools/oliver/traer.gd"
## Ver tools/oliver/blindaje.py. Las piezas como llegan de Black Veil (ya atadas al mismo esqueleto), a nuestra altura y con su lámina.
const LEJOS := "res://assets/piezas/lejos.res"
## lámina con la que toma el color (systems/render/oliver.gdshader) y cuánto se corre su dibujo
const CORRE := {"go_collarin": [33, Vector2.ZERO], "go_gola": [33, Vector2.ZERO], "go_muralla": [33, Vector2.ZERO], "in_faldon": [34, Vector2.ZERO],
	"fa_perfil": [35, Vector2(0.5, 0.0)], "fa_yunque": [35, Vector2(-0.5, 0.5)], "fa_cupula": [35, Vector2(0.5, 0.0)]}

func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	if u[0] == "saca":
		for q in CORRE:
			var a: Array = (load(u[1].trim_suffix("/") + "/%s.res" % q) as ArrayMesh).surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var t: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			for i in v.size():
				v[i] *= ALTO
				c[i].g = CORRE[q][0] / 255.0
				if int(c[i].b * 255.0 + 0.5) == 5:                   # el plástico es negro con cualquier camuflaje: la careta toma la tela del casco y las placas, su tono liso
					c[i].b = (17.0 if q.begins_with("fa_") else 13.0) / 255.0
				t[i] += CORRE[q][1]
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_TEX_UV] = t
			for k in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1):
				a[k] = null
			_guardar(q, [[a, {}]])
			var pl := func(x) -> Array:
				var o := []
				for p in x:
					o.append_array([p.x, p.y, p.z] if p is Vector3 else ([p.x, p.y] if p is Vector2 else [p.r, p.g, p.b, p.a]))
				return o
			FileAccess.open("%s/%s.json" % [u[2], q], FileAccess.WRITE).store_string(JSON.stringify({"v": pl.call(v), "uv": pl.call(t), "c": pl.call(c), "i": Array(a[Mesh.ARRAY_INDEX])}))
	else:
		var d: Dictionary = (load(LEJOS) as Resource).get_meta("lejos").duplicate()
		d.erase("cu_cuello")
		for q in CORRE:
			d[q] = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.sal" % [u[1], q])).map(func(l): return PackedInt32Array(l.map(func(i): return int(i))))
			print(q, " ", d[q].map(func(l): return l.size() / 3))
		var r := Resource.new()
		r.set_meta("lejos", d)
		ResourceSaver.save(r, LEJOS, ResourceSaver.FLAG_COMPRESS)
	quit()
