extends "res://systems/torre/torre_map.gd"
## MERIDIANO: el mapa único de extracción (docs/MERIDIANO.md). El mismo motor de la torre con el plano de data/mundo.json (tools/mundo/plano.py): una base ancha
## (subte, estacionamiento, galería, comercios) y la torre encima, todo un solo edificio. El piso k de acá es el nivel k − 3 del plano (0 = andén del subte).
## Lo que todavía no está construido no se carga, y la abertura que daría ahí queda cerrada. Sin class_name (paquete de código).

const TERRAZA := 5                        ## piso (k) de la terraza: nivel 2
const SUBSUELOS := 3
const NOMBRES := {0: "SUBTE", 1: "SUBTE", 2: "SUBSUELO", 3: "PLANTA BAJA"}
## Qué tan rico es cada tipo de sector de la base (0 … 1). En la torre, según la altura.
const VALE := {"m_banco": 1.0, "m_armeria": 1.0, "m_galeria_e": 0.75, "m_electronica": 0.8, "m_laboratorio": 0.9, "banco_b": 0.85, "datos_b": 0.7, "m_subte": 0.55, "clinica_b": 0.5, "club_b": 0.55}
## Lugares por donde se entra: [sector, x, piso, z] en el mundo. Se usa el punto caminable más cercano.
const ENTRADAS := [["subte", -40.0, 0, 25.0], ["subte", 40.0, 0, 25.0], ["cochera_e", 4.0, 2, 40.0], ["cochera_o", -27.0, 2, 16.0], ["galeria_e", 14.0, 3, 37.0], ["muelles", 56.0, 2, 20.0], ["super", -56.0, 3, 18.0], ["tecnica", -56.0, 2, -8.0]]

var plan := {}
var solo: Array = []                     ## si no está vacío, sólo se arman esos sectores (una arena: arena_map.gd)
var _por := {}                           ## id del sector → Inst
var _sect := {}                          ## Inst → sector
var _tapones := {}                       ## Inst → [[posición local, a lo largo de x, ancho, alto, ambiente], …]

func _planear() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string("res://data/mundo.json"))
	plantas = 29
	piso_calle = SUBSUELOS
	piso_entrada = SUBSUELOS
	var v := variante.split(":")                                  # "plantas:semilla:contrato"
	contrato = PLAN.MERIDIANO[clampi(int(v[2]), 0, PLAN.MERIDIANO.size() - 1)] if v.size() > 2 else [1, plantas, 16, 32, 1.7, "MERIDIANO"]
	d = {"id": "nightfall", "niveles": {}, "pisos": [], "rampas": [], "partes": [], "sonido": "edificio", "rect": [-62, -15, 124, 58]}
	rect = Rect2(-62, -15, 124, 58)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 7919 + 13
	for k in plantas + 2:
		_pisos.append([])
		plano.append({"n": NOMBRES.get(k, "AZOTEA" if k == plantas + 1 else "PISO %d" % (k - SUBSUELOS)), "mods": []})
	for q in plan.sectores:
		if not solo.is_empty() and not q.id in solo:
			continue
		var m := _modulo(q)
		if m == "":
			continue
		var r := Rect2(q.rect[0], q.rect[1], q.rect[2], q.rect[3])
		var giro := int(q.giro) == 1
		var c := r.get_center()
		if str(MOD.de(m).d.modulo) == "ala":                  # las alas están dibujadas con el 0 en el centro de la torre
			c.x -= -18.0 if giro else 18.0
		if q.has("origen"):
			c += Vector2(q.origen[0], q.origen[1])
		var k := int(q.nivel) + SUBSUELOS
		var s := _inst(k, m, giro, rng, r, c, int(q.pisos))
		if s.tipo == "sector" or m.ends_with("_b"):
			s.nom = str(q.nombre)
		s.vale = float(VALE.get(m, 0.35)) if int(q.nivel) < 2 else lerpf(0.25, 1.0, float(k) / (plantas + 1))
		_por[str(q.id)] = s
		_sect[s] = q
		plano[k].mods.append([m, giro])
		await respiro()
	if _por.has("galeria_o") and _por.has("galeria_e"):
		gemelos = {_por.galeria_o: _por.galeria_e, _por.galeria_e: _por.galeria_o}
		for q in [_por.galeria_o, _por.galeria_e]:         # y un salón que parpadea entero no: cansa
			for o in q.junto[0]:
				q.falla.erase(o)
	_ver_tapones()
	var l := entradas()
	start = l[rng.randi() % l.size()] if not l.is_empty() else Vector3(0, SUBSUELOS * ALTO, 5)

## El módulo del sector; si esa versión todavía no está, la de siempre.
static func _modulo(q: Dictionary) -> String:
	var m := str(q.modulo)
	if MOD.hay(m):
		return m
	if m.begins_with("m_"):
		return ""
	var b := m.get_slice("_", 0)
	return b if MOD.hay(b) else ["hotel", "deptos", "oficinas", "presidencia"][absi(hash(q.id)) % 4]

func entradas() -> Array:
	var r := []
	for e in ENTRADAS:
		var s: Inst = _por.get(e[0])
		if s != null:
			var j: int = s.mod.cerca(s.inv * Vector3(e[1], e[2] * ALTO, e[3]))
			if j >= 0:
				r.append(s.xf * (s.mod.nav.p as PackedVector3Array)[j])
	return r

func lugar_jugador(_rng) -> Array:
	var s := inst_en(start)
	var c := s.rect.get_center()
	return [start, Vector3(c.x - start.x, 0, c.y - start.z)]

func nombre_piso(w: Vector3) -> String:
	var s := inst_en(w)
	return s.nom if s != null and (s.tipo == "sector" or str(s.mod.id).ends_with("_b")) else super.nombre_piso(w)

func etiqueta(s: Inst, k: int) -> String:
	return s.nom.capitalize() if s.tipo == "sector" or str(s.mod.id).ends_with("_b") else "Piso %d" % (k - SUBSUELOS)

## Primer piso de la franja donde esta vez hay más gente (systems/modes/ritmo.gd).
func barrio_caliente(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(6, 20)

func piso_al_azar(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(0, 5) if rng.randf() < 0.6 else rng.randi_range(6, 24)

# ------------------------------------------------------------------------------------------------ los techos de abajo

## Desde las ventanas de la torre se ve el techo del shopping y la terraza: una foto desde arriba (tools/mundo/techos.py) en tres planos y sus pretiles. Un dibujo.
func _hacer_ciudad() -> void:
	super()
	var f := dir_nav() + "h/techos.webp"
	if ciudad == null or not ResourceLoader.exists(f):
		return
	var y := TERRAZA * ALTO - 0.12
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var co := PackedColorArray()
	for r: Rect2 in [Rect2(-60, -13, 30, 26), Rect2(30, -13, 30, 26), Rect2(-60, 13, 120, 26)]:
		for e in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var p: Vector2 = r.position + r.size * (e as Vector2)
			v.append(Vector3(p.x, y, p.y))
			uv.append(Vector2((p.x + 60.0) / 120.0, (p.y + 13.0) / 52.0).clamp(Vector2(0.001, 0.002), Vector2(0.999, 0.998)))
			co.append(Color.WHITE)
	for l in [[-60, 39, 60, 39], [-60, -13, -60, 39], [60, -13, 60, 39], [-60, -13, -30, -13], [30, -13, 60, -13]]:       # el pretil: 1 m
		for e in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			v.append(Vector3(lerpf(l[0], l[2], e[0]), y + 1.1 * e[1], lerpf(l[1], l[3], e[0])))
			uv.append(Vector2(0.83, 0.6))
			co.append(Color(0.5, 0.5, 0.5))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = co
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CIUDAD.replace(", depth_draw_never", "")
	m.set_shader_parameter("img", load(f))
	m.render_priority = 90                                     # después de los cuartos: sólo lo que se ve por la ventana
	var mi := MeshInstance3D.new()
	mi.name = "Techos"
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_tech", true)
	add_child(mi)
	techos = mi

func _mover_ciudad() -> void:
	super()
	if techos != null:
		techos.visible = piso >= TERRAZA

# ------------------------------------------------------------------------------------------------ lo que falta construir

func _ver_tapones() -> void:
	for p in plan.pasos:                                     # [a, b, x, z, eje, ancho, alto, hoja]
		for par in [[p[0], p[1]], [p[1], p[0]]]:
			if not _por.has(par[0]) or _por.has(par[1]):
				continue
			var s: Inst = _por[par[0]]
			var k: int = maxi(int(_nivel(par[0])), int(_nivel(par[1]))) + SUBSUELOS
			var en_x: bool = str(p[4]) == "v"                    # la pared corre a lo largo de z: el paso la cruza en x
			var c := s.rect.get_center()
			var w := Vector3(float(p[2]), k * ALTO, float(p[3]))
			var af := signf(w.x - c.x) if en_x else signf(w.z - c.y)
			w += (Vector3(af, 0, 0) if en_x else Vector3(0, 0, af)) * 0.16
			if not _tapones.has(s):
				_tapones[s] = []
			_tapones[s].append([s.inv * w, en_x, float(p[5]) + 0.1, float(p[6]) + 0.05, s.mod.ambiente(s.inv * (w - (Vector3(af, 0, 0) if en_x else Vector3(0, 0, af)) * 1.2 + Vector3.UP * 0.2))])

func _nivel(id: String) -> int:
	for q in plan.sectores:
		if str(q.id) == id:
			return int(q.nivel)
	return 0

## Cierra con hojas de chapa las aberturas que dan a un sector que no está.
func _tapar(s: Inst) -> void:
	for t in _tapones.get(s, []):
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.set_meta("surface", "metal")
		sb.transform = Transform3D(Basis(Vector3.UP, PI * 0.5) if t[1] else Basis.IDENTITY, t[0])
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(t[2], t[3], 0.08)
		cs.shape = bs
		cs.position = Vector3(0, t[3] * 0.5, 0)
		sb.add_child(cs)
		var n := maxi(roundi(t[2] / 1.05), 1)
		for i in n:
			var mi := PUERTA.hoja("metal", t[2] / n, t[3])
			mi.position.x += -t[2] * 0.5 + i * t[2] / n
			mi.set_meta("amb", t[4])
			sb.add_child(mi)
			s.extras.append([mi, t[4]])
		s.choques.add_child(sb)
	_tenir_extras(s)
