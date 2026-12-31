extends Node
## MEDIR UN MAPA (reglamento, R02 a R10 y R21 a R23): sin partidas, sólo el terreno, con el choque y la red de caminos de verdad. Una línea de JSON por mapa y tamaño.
## Lo usa tools/mapas/ficha.py, que es donde están los umbrales.
##   godot --headless --path . --fixed-fps 30 tests/medir_mapa.tscn -- <salida.jsonl> <mapa|lab>:<chico|->:<variante|-> …
const GameS := preload("res://systems/core/c90_game.gd")
const OJO := 1.5
const PECHO := 1.2
const CORTA := 12.0                    ## m: hasta acá, combate corto
const MEDIA := 28.0                    ## m: hasta acá, medio; de acá para arriba, largo
var g
var p
var nav

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for q in a.slice(1):
		var s: PackedStringArray = q.split(":")
		await _medir(a[0], s[0], "" if s[1] == "-" else s[1], "" if s[2] == "-" else s[2])
	get_tree().quit()

func _medir(salida: String, mapa: String, tam: String, vari: String) -> void:
	seed(5)
	g = GameS.new()
	g.map_script = preload("res://systems/map/cual.gd").de(mapa)
	g.map_estilo = "laboratorio" if mapa == "lab" else "mapa"
	if mapa != "lab":
		g.map_id = mapa
		g.map_tam = tam
		g.map_variante = vari
	g.modo = "duelo"
	g.modo_n = 1
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	p.sin_premio = true
	p.set_process(false)
	p.set_physics_process(false)
	g.controller.set_physics_process(false)
	for b in p.gente:
		b.a.process_mode = Node.PROCESS_MODE_DISABLED
		b.a.global_position.y -= 80.0
	for i in 3:
		await get_tree().physics_frame
	nav = p.nav
	var r := {"clave": "%s|%s|%s" % [mapa, tam if tam != "" else "-", vari if vari != "" else "-"], "mapa": mapa, "tam": tam, "var": vari}
	# ---- medidas de lo que se camina
	var x0 := Vector3.INF
	var x1 := -Vector3.INF
	var pisos := {}
	for i in nav.activos:
		x0 = x0.min(nav.p[i])
		x1 = x1.max(nav.p[i])
		pisos[roundi(nav.p[i].y / 1.5)] = int(pisos.get(roundi(nav.p[i].y / 1.5), 0)) + 1
	r.medidas = [snappedf(x1.x - x0.x, 0.1), snappedf(x1.z - x0.z, 0.1), snappedf(x1.y - x0.y, 0.1)]
	var sup := {}
	for i in nav.activos:
		sup[Vector3i(roundi(nav.p[i].x / 0.75), roundi(nav.p[i].y / 1.5), roundi(nav.p[i].z / 0.75))] = true
	r.m2 = roundi(sup.size() * 0.75 * 0.75)
	r.puntos = nav.activos.size()
	r.candidatos = p.ap.sitios.size()
	var sec := {}
	for i in nav.activos:
		var k: Vector3i = p.ap.sector(nav.p[i])
		sec[k] = int(sec.get(k, 0)) + 1
	r.sectores = sec.values().filter(func(n): return n > 6).size()
	# ---- bases, rutas
	var A: Vector3 = p.base_fija("A")
	var B: Vector3 = p.base_fija("B")
	var da: PackedFloat32Array = nav.distancias(A)
	var db: PackedFloat32Array = nav.distancias(B)
	r.entre_bases = snappedf(da[nav.cerca(B)], 0.1)
	r.rutas = _rutas(A, B)
	r.puntos_base = [p.puntos_base(1).size(), p.puntos_base(2).size()]
	# callejones: puntos desde los que sólo se sale para un lado
	var ci := 0
	var cn := 0
	for i in nav.activos:
		if i % 7 == 0:
			cn += 1
			ci += int(p.ap._salidas(i) < 2)
	r.callejones = snappedf(float(ci) / maxf(cn, 1.0), 0.01)
	# ---- líneas de tiro
	var des := []
	var has := []
	var ac: Array = Array(nav.activos)
	ac.shuffle()
	var ocup := {}
	for i in ac:
		var c := Vector3i(roundi(nav.p[i].x / 1.4), roundi(nav.p[i].y / 1.5), roundi(nav.p[i].z / 1.4))
		if not ocup.has(c):
			ocup[c] = true
			has.append(i)
	des = has.slice(0, 170)
	var banda := [0, 0, 0]
	var lejos := 0.0
	var dom := 0.0
	var dom_en := Vector3.ZERO
	var largas := []
	for i in des:
		var alc := PackedFloat32Array()
		alc.resize(16)
		var ve := 0
		for j in has:
			var d: Vector3 = nav.p[j] - nav.p[i]
			var l := d.length()
			if l < 1.0 or not _linea(nav.p[i], nav.p[j]):
				continue
			ve += 1
			lejos = maxf(lejos, l)
			var k := posmod(roundi(atan2(d.z, d.x) / (TAU / 16.0)), 16)
			alc[k] = maxf(alc[k], l)
		for l in alc:
			if l > 1.0:
				banda[0 if l <= CORTA else (1 if l <= MEDIA else 2)] += 1
				if l > 35.0:
					largas.append(l)
		var f := float(ve) / has.size()
		if f > dom:
			dom = f
			dom_en = nav.p[i]
	var tb := maxf(banda[0] + banda[1] + banda[2], 1.0)
	r.distancias = {"corta": snappedf(banda[0] / tb, 0.01), "media": snappedf(banda[1] / tb, 0.01), "larga": snappedf(banda[2] / tb, 0.01)}
	r.linea_max = snappedf(lejos, 0.1)
	r.lineas_35 = snappedf(largas.size() / tb, 0.01)
	r.domina = [snappedf(dom, 0.01), snappedf(dom_en.x, 0.1), snappedf(dom_en.y, 0.1), snappedf(dom_en.z, 0.1), p.ap._salidas(nav.cerca(dom_en))]
	# entre bases, y desde cuánto del mapa se le tira a cada base
	var pa: Array = p.puntos_base(1)
	var pb: Array = p.puntos_base(2)
	var n := 0
	for a in pa:
		for b in pb:
			n += int(_linea(a, b))
	r.bases_se_ven = [n, pa.size() * pb.size()]
	r.base_expuesta = [_expuesta(pa, has, A), _expuesta(pb, has, B)]
	# ---- objetivos
	r.zonas = []
	for q in g.map.d.get("captura", []):
		var c := Vector3((float(q.rect[0]) + float(q.rect[2])) * 0.5, float(q.y), (float(q.rect[1]) + float(q.rect[3])) * 0.5)
		var i := _adentro(q.rect, float(q.y))
		if i < 0:
			continue
		r.zonas.append({"id": str(q.id), "n": str(q.n), "c": [snappedf(c.x, 0.1), snappedf(c.y, 0.1), snappedf(c.z, 0.1)], "m": [snappedf(q.rect[2] - q.rect[0], 0.1), snappedf(q.rect[3] - q.rect[1], 0.1)],
			"da": snappedf(da[i], 0.1), "db": snappedf(db[i], 0.1), "accesos": _accesos(q.rect, float(q.y)), "expuesta": _expuesta([nav.p[i]], has, c)})
	r.bombas = []
	for q in p.sitios():
		var i: int = nav.cerca(q.c)
		if i < 0 or nav.p[i].distance_to(q.c) > 2.0:
			continue
		r.bombas.append({"id": q.id, "c": [snappedf(q.c.x, 0.1), snappedf(q.c.y, 0.1), snappedf(q.c.z, 0.1)], "da": snappedf(da[i], 0.1), "db": snappedf(db[i], 0.1), "accesos": _accesos([q.c.x - 2.5, q.c.z - 2.5, q.c.x + 2.5, q.c.z + 2.5], q.c.y)})
	p._maletin_al_centro()
	var im: int = nav.cerca(p.maletin.pos)
	r.centro = {"da": snappedf(da[im], 0.1), "db": snappedf(db[im], 0.1)}
	var f := FileAccess.open(salida, FileAccess.READ_WRITE) if FileAccess.file_exists(salida) else FileAccess.open(salida, FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify(r))
	f.close()
	print("TERRENO ", JSON.stringify(r))
	g.queue_free()
	for i in 4:
		await get_tree().process_frame

func _linea(a: Vector3, b: Vector3) -> bool:
	return p.espacio().intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP * OJO, b + Vector3.UP * PECHO, 1 | 16)).is_empty() and not load("res://systems/map/pastizal.gd").corta(a + Vector3.UP * OJO, b + Vector3.UP * PECHO)

## El punto pisable más cercano al medio de ese rectángulo, adentro (−1 = no se juega en este tamaño).
func _adentro(rc: Array, y: float) -> int:
	var c := Vector3((float(rc[0]) + float(rc[2])) * 0.5, y, (float(rc[1]) + float(rc[3])) * 0.5)
	var r := -1
	var md := 1e9
	for i in nav.activos:
		var q: Vector3 = nav.p[i]
		if absf(q.y - y) < 1.3 and q.x > rc[0] and q.x < rc[2] and q.z > rc[1] and q.z < rc[3] and q.distance_to(c) < md:
			md = q.distance_to(c)
			r = i
	return r

## De los lugares a más de 12 m, qué parte tiene línea de tiro a alguno de esos puntos.
func _expuesta(ps: Array, has: Array, c: Vector3) -> float:
	var n := 0
	var t := 0
	for j in has:
		if nav.p[j].distance_to(c) < 12.0:
			continue
		t += 1
		for q in ps:
			if _linea(nav.p[j], q):
				n += 1
				break
	return snappedf(float(n) / maxf(t, 1.0), 0.01)

## Por cuántos lados se entra a ese rectángulo: los caminos que cruzan el borde, juntados si están pegados.
func _accesos(rc: Array, y: float) -> int:
	var r := Rect2(rc[0], rc[1], rc[2] - rc[0], rc[3] - rc[1])
	var cr := []
	for i in nav.activos:
		var q: Vector3 = nav.p[i]
		if absf(q.y - y) > 1.3 or not r.has_point(Vector2(q.x, q.z)):
			continue
		for j in nav.a.get_point_connections(i):
			if nav.a.is_point_disabled(j):
				continue
			var w: Vector3 = nav.p[j]
			if not r.has_point(Vector2(w.x, w.z)) or absf(w.y - y) > 1.3:
				cr.append(w)
	var gr := []                                                # grupos por cercanía
	while not cr.is_empty():
		var l := [cr.pop_back()]
		var k := 0
		while k < l.size():
			for w in cr.duplicate():
				if (w as Vector3).distance_to(l[k]) < 1.3:
					l.append(w)
					cr.erase(w)
			k += 1
		gr.append(l)
	var n := 0
	for l in gr:                                               # un frente abierto de más de 5 m vale por dos: no se lo cierra una persona
		var c: Vector3 = l[0]
		var m := 0.0
		for w in l:
			m = maxf(m, c.distance_to(w))
		n += 1 + int(m > 5.0) + int(m > 10.0)
	return n

## Caminos distintos de una base a la otra: el más corto, después otro que no pase a menos de 2,5 m de su cuarto del medio, y así (en el tren: por adentro y por los techos). Largos en m.
func _rutas(A: Vector3, B: Vector3) -> Array:
	var r := []
	var tapados := []
	for _k in 5:
		var c: PackedVector3Array = nav.a.get_point_path(nav.cerca(A), nav.cerca(B))
		var l := 0.0
		for i in range(1, c.size()):
			l += c[i].distance_to(c[i - 1])
		if c.size() < 2 or (not r.is_empty() and l > float(r[0]) * 1.9):
			break
		r.append(snappedf(l, 0.1))
		var u := 0.0
		for i in range(1, c.size()):
			u += c[i].distance_to(c[i - 1])
			if u < l * 0.38 or u > l * 0.62:
				continue
			for j in nav.activos:
				if nav.p[j].distance_to(c[i]) < 2.5 and not nav.a.is_point_disabled(j):
					nav.a.set_point_disabled(j, true)
					tapados.append(j)
	for j in tapados:
		nav.a.set_point_disabled(j, false)
	return r
