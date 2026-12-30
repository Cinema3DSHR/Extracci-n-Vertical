extends RefCounted
## CURARSE EN 1.ª PERSONA (dueño 30/12/2026: «agarra el botiquín y lo tiene enfrente… es horrible. Que gire la venda en el brazo… en el pecho, que haga cosas con las
## manos… la pierna no hace falta que se vea»). Nada queda flotando delante: las manos trabajan donde está la herida.
##   brazo    el antebrazo herido cruza la vista y la otra mano le da vueltas a la venda, que va quedando puesta
##   pierna   las dos manos bajan: se ven pasar la venda por debajo y tirar para ajustarla
##   torso    las manos trabajan sobre el pecho: se pasan la venda por delante y por la espalda
##   botiquín y kit: sacan de abajo, limpian la herida, (el kit) cosen, y recién después vendan
## Todo se calcula como si el herido fuera el lado IZQUIERDO; si es el derecho, se da vuelta entero. Las manos se dan como «derecha» (brazos_1p.gd › Brazo). Sin class_name.
const G := PI / 180.0
const E := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO)
const VUELTAS := 5
const POR_VUELTA := 20
var b                                  ## los brazos (brazos_1p.gd)
var nodo: Node3D                       ## lo que se tiene en la mano, en el lado que toca
var rollo: Node3D
var gasa: MeshInstance3D
var jer: MeshInstance3D
var tira: MeshInstance3D               ## la venda estirada entre lo puesto y la mano (o el hilo)
var palo: MeshInstance3D               ## la varilla del torniquete
var manga: MultiMeshInstance3D         ## las vueltas ya puestas
var _blanco: ShaderMaterial
var _negro: ShaderMaterial

func _init(de) -> void:
	b = de
	nodo = Node3D.new()
	b._esp.add_child(nodo)
	_blanco = b.liso(Color("cfc8b4"), 0.05)
	_negro = b.liso(Color("23262a"), 0.25)
	rollo = Node3D.new()
	nodo.add_child(rollo)
	_mi(b._cil(0.026, 0.026, 0.050), _blanco, rollo)
	_mi(b._cil(0.009, 0.009, 0.0506), b.liso(Color("8d8674"), 0.0), rollo)
	gasa = _mi(b._caja(0.058, 0.010, 0.050), b.liso(Color("e4dfd0"), 0.0), nodo)
	tira = _mi(b._caja(1, 1, 1), _blanco, nodo)
	palo = _mi(b._cil(0.0045, 0.0045, 0.085), b.liso(Color("6d7276"), 0.5), nodo)
	jer = MeshInstance3D.new()
	var im: MeshInstance3D = b.EQUIPO.objeto("inj_life", true)
	jer.mesh = im.mesh
	jer.material_override = im.material_override
	for s in im.get_surface_override_material_count():
		jer.set_surface_override_material(s, im.get_surface_override_material(s))
	im.free()
	b._preparar(jer)
	nodo.add_child(jer)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _faja()
	mm.instance_count = VUELTAS * POR_VUELTA
	manga = MultiMeshInstance3D.new()
	manga.multimesh = mm
	b._preparar(manga)
	nodo.add_child(manga)
	apagar()

## Un tramo de venda: apenas curvo y con los bordes un poco más bajos, para que las vueltas se monten unas sobre otras sin escalones.
static func _faja() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs := [-0.0115, 0.0115]
	var zs := [[-0.021, -0.0022], [-0.018, 0.0], [0.018, 0.0], [0.021, -0.0022]]
	for i in 3:
		var p := [Vector3(xs[0], zs[i][1], zs[i][0]), Vector3(xs[1], zs[i][1], zs[i][0]), Vector3(xs[1], zs[i + 1][1], zs[i + 1][0]), Vector3(xs[0], zs[i + 1][1], zs[i + 1][0])]
		var nz: float = [-0.8, 0.0, 0.8][i]
		for q in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(-0.17 if p[q].x < 0.0 else 0.17, 1, nz).normalized())
			st.add_vertex(p[q])
	return st.commit()

func _mi(m: Mesh, mat: Material, padre: Node3D) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	r.mesh = m
	r.material_override = mat
	b._preparar(r)
	padre.add_child(r)
	return r

func apagar() -> void:
	nodo.visible = false

static func _t(k: float, a: float, c: float) -> float:
	var x := clampf((k - a) / maxf(c - a, 1e-4), 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

## `ent` 0…1: cuánto entraron las manos · `k` 0…1 de la cura · `busca`: todavía revuelve la mochila · `seg`: lo que dura la cura
func pasar(id: String, lugar: String, k: float, ent: float, busca: bool, seg: float) -> void:
	nodo.visible = true
	for n in nodo.get_children():
		n.visible = false
	var zona := lugar.get_slice("_", 0)
	var der := lugar.ends_with("_d") and not id.begins_with("inj")
	if b._lado < 0.0:                                                  # con el arma en el otro hombro ya está todo dado vuelta
		der = not der
	nodo.scale = Vector3(-1 if der else 1, 1, 1)
	var her = b._der if der else b._izq                                # la mano del lado herido
	var tra = b._izq if der else b._der
	her.nodo.visible = true
	tra.nodo.visible = true
	var baja := Vector3(0, -0.30, 0.04) * (1.0 - ent)
	var t: float = b._t
	baja += Vector3(sin(t * 1.1) * 0.0015, sin(t * 1.9) * 0.0025, 0)
	if busca:                                                          # la derecha, en la mochila; la otra espera abajo
		var g := t * 7.0
		_poner(tra, _m(Vector3(0.245 + sin(g) * 0.012, -0.215 + cos(g * 0.7) * 0.014, -0.255) + baja, Vector3(0.35, -0.35, 0.85), Vector3(-0.6, -0.6, 0), 0.4), Vector3(0.24, -0.25, 0.02))
		_poner(her, _m(Vector3(0.13, -0.27, -0.33) + baja, Vector3(-0.4, 0.3, -0.85), Vector3(-0.9, -0.2, 0.2), 0.4), Vector3(0.20, -0.27, 0.05))
		return
	if id.begins_with("inj"):
		_inyeccion(k, baja, her, tra)
		return
	if id == "torniquete":
		if zona == "brazo":
			_brazo(k, baja, her, tra, "torniquete", seg)
		else:
			_pierna(k, baja, her, tra, "torniquete", seg)
		return
	var largo := id in ["medkit", "surgical_kit"]
	var fase := "venda"
	var q := k
	if largo:                                                          # sacar · limpiar · (coser) · vendar
		var cose := id == "surgical_kit"
		var c1 := 0.34 if cose else 0.40
		var c2 := 0.62 if cose else c1
		if k < c1:
			fase = "limpia"
			q = k / c1
			seg *= c1
		elif k < c2:
			fase = "cose"
			q = (k - c1) / (c2 - c1)
			seg *= c2 - c1
		else:
			q = (k - c2) / (1.0 - c2)
			seg *= 1.0 - c2
	match zona:
		"brazo": _brazo(q, baja, her, tra, fase, seg)
		"pierna": _pierna(q, baja, her, tra, fase, seg)
		_: _torso(q, baja, her, tra, fase, seg)

static func _m(p: Vector3, f: Vector3, palma: Vector3, cierre: float) -> Array:
	return load("res://systems/actor/brazos_1p.gd")._libre(p, f, palma, cierre)
func _poner(br, m: Array, hombro := Vector3(0.20, -0.25, 0.05), polo := Vector3(0.7, -0.9, 0.1)) -> void:
	br.poner(m[0], m[1], hombro, polo)

func _estira(a: Vector3, c: Vector3, ancho: float, grueso: float, mat: Material, cara := Vector3.UP) -> void:
	var y := c - a
	if y.length() < 0.004:
		return
	tira.visible = true
	tira.material_override = mat
	var f := y.normalized()
	var x := f.cross(cara).normalized()
	tira.transform = Transform3D(Basis(x * ancho, y, x.cross(f) * grueso), (a + c) * 0.5)

# ------------------------------------------------------------------------------------------------ el brazo

func _brazo(k: float, baja: Vector3, her, tra, fase: String, seg: float) -> void:
	# el antebrazo herido entra desde abajo a la izquierda, con la palma hacia la cara
	var acom := sin(b._t * 5.0) * 0.004
	var mu := Vector3(-0.045, -0.040 + acom, -0.455) + baja
	_poner(her, _m(mu, Vector3(-0.86, 0.34, -0.22), Vector3(0.10, 0.45, 0.85), 0.62), Vector3(0.33, -0.28, -0.22), Vector3(0.3, -1.0, 0.2))
	var codo: Vector3 = E * her.sk.get_bone_global_pose(her.i["Antebrazo1"]).origin
	var mano: Vector3 = E * her.sk.get_bone_global_pose(her.mano).origin
	var eje := (mano - codo).normalized()
	var u := (Vector3.UP - eje * eje.y).normalized()                  # arriba del brazo
	var v := eje.cross(u)                                             # hacia la cara
	if v.z < 0.0:
		v = -v
	var alza := _t(k, 0.0, 0.14)
	var sale := _t(k, 0.93, 1.0)
	var lejos := Vector3(0.20, -0.24, -0.30)
	match fase:
		"venda":
			var n := maxf(roundf(seg * 1.45), 2.0)
			n = minf(n, VUELTAS)
			var g := _lin(k, 0.12, 0.86) * n
			var c := codo + eje * lerpf(0.128, 0.190, g / n)
			_vueltas(g, n, codo, eje, u, v)
			var a := g * TAU + 0.9
			var fuera := (u * cos(a) + v * -sin(a))
			var p := c + fuera * 0.092
			_mano_en(tra, p, fuera, lejos + baja, alza * (1.0 - sale), a)
			rollo.visible = true
			rollo.transform = Transform3D(Basis(fuera, eje, fuera.cross(eje)) * Basis().scaled(Vector3.ONE * lerpf(1.0, 0.62, g / n)), (lejos + baja).lerp(p, alza * (1.0 - sale)))
			if k > 0.12 and k < 0.90:
				var tg := (u * -sin(a) + v * -cos(a))
				_estira(c + fuera * 0.056 - tg * 0.030, p, 0.042, 0.002, _blanco, fuera)
			if k >= 0.90:
				rollo.visible = false
		"torniquete":
			var c := codo + eje * 0.105
			var ajusta := _t(k, 0.14, 0.40)
			_vueltas(ajusta, 1.0, codo - eje * 0.030, eje, u, v, _negro)
			var g := _t(k, 0.40, 0.90) * TAU * 1.5
			var f := (u * 0.55 + v * 0.85).normalized()
			var s := f.cross(eje).normalized()
			palo.visible = k > 0.30
			var d := eje * cos(g) + s * sin(g)
			palo.transform = Transform3D(Basis(d.cross(f), d, f), c + f * 0.070)
			var p := c + f * 0.098
			if k < 0.40:                                              # primero tira de la correa
				p += (s * -0.5 + Vector3(0.8, 0.2, 0)) * 0.085 * _t(k, 0.18, 0.36)
				_estira(c + f * 0.060, p, 0.030, 0.0025, _negro, f)
			_mano_en(tra, p, f, lejos + baja, alza * (1.0 - sale), g * 0.5)
		"limpia", "cose":
			var c := codo + eje * 0.150
			var f := (u * 0.70 + v * 0.75).normalized()
			_trabajo(k, seg, fase, c + f * 0.058, f, eje, lejos + baja, tra)

static func _lin(k: float, a: float, c: float) -> float:
	return clampf((k - a) / (c - a), 0.0, 1.0)

## La mano que trabaja con lo que tiene en `p` (la palma mira al brazo), viniendo desde `desde`.
func _mano_en(tra, p: Vector3, fuera: Vector3, desde: Vector3, ya: float, a: float) -> void:
	var f := Vector3(-0.72, -0.18 + 0.30 * sin(a), -0.46 + 0.16 * cos(a)).normalized()
	var palma := (Vector3(-0.25, -0.75, -0.25) - fuera * 0.75).normalized()
	var q := desde.lerp(p, ya)
	_poner(tra, _m(q - f * 0.098 - (palma - f * palma.dot(f)).normalized() * 0.030, f, palma, 0.62), Vector3(0.24, -0.24, 0.02), Vector3(0.9, -0.6, 0.1))

## Las vueltas puestas: `g` de `n`.
func _vueltas(g: float, n: float, codo: Vector3, eje: Vector3, u: Vector3, v: Vector3, mat: Material = null) -> void:
	manga.visible = g > 0.02
	manga.material_override = mat if mat else _blanco
	var mm := manga.multimesh
	var tot := mini(int(g * POR_VUELTA), mm.instance_count)
	mm.visible_instance_count = tot
	for j in tot:
		var x := float(j) / POR_VUELTA
		var a := x * TAU + 0.9
		var fuera := u * cos(a) - v * sin(a)
		var tg := fuera.cross(eje)
		var s := x / n
		var l := lerpf(0.118, 0.196, s) if n > 1.5 else 0.135
		mm.set_instance_transform(j, Transform3D(Basis(tg, fuera, eje), codo + eje * l + fuera * (lerpf(0.0610, 0.0455, s) + 0.0006 * x)))

## Limpiar con la gasa (toques cortos) o coser (entrar, tirar del hilo) sobre `p`, con la piel mirando a `f`.
func _trabajo(k: float, seg: float, fase: String, p: Vector3, f: Vector3, eje: Vector3, lejos: Vector3, tra) -> void:
	var ya := _t(k, 0.0, 0.20) * (1.0 - _t(k, 0.90, 1.0))
	if fase == "limpia":
		var g := k * seg * 7.5
		var q := p + eje * sin(g * 0.5) * 0.026 + f * (0.012 + 0.016 * maxf(sin(g), 0.0))
		_mano_en(tra, q + f * 0.012, f, lejos, ya, g * 0.3)
		gasa.visible = true
		gasa.transform = Transform3D(Basis(f.cross(eje).normalized(), f, eje).orthonormalized(), lejos.lerp(q, ya))
	else:
		var g := k * seg * 1.15
		var c := g - floorf(g)
		var tiron := _t(c, 0.30, 0.62) * (1.0 - _t(c, 0.82, 1.0))
		var de := p + eje * lerpf(-0.022, 0.022, k)
		var q := de + (f * 0.6 + Vector3(0.45, 0.55, 0.2)).normalized() * (0.014 + 0.105 * tiron)
		_mano_en(tra, q, f, lejos, ya, c * TAU * 0.5)
		if ya > 0.9:
			_estira(de, q, 0.0014, 0.0014, _negro, Vector3.BACK)

# ------------------------------------------------------------------------------------------------ la pierna: casi todo pasa por debajo de la vista

func _pierna(k: float, baja: Vector3, her, tra, fase: String, seg: float) -> void:
	var ent := _t(k, 0.0, 0.12)
	var fin := _t(k, 0.92, 1.0)
	var g := k * seg * (1.25 if fase == "venda" else 1.0)
	var c := g - floorf(g)
	var pasa := _t(c, 0.0, 0.42)                                      # una mano pasa la venda por debajo de la pierna
	var ajusta := _t(c, 0.42, 0.62) * (1.0 - _t(c, 0.78, 1.0))         # y tira para arriba
	var hondo := Vector3(0, -0.10, 0.02) * (1.0 - ent * (1.0 - fin))
	var pd := Vector3(lerpf(0.085, 0.045, sin(pasa * PI)), -0.178 + 0.080 * ajusta - 0.05 * sin(pasa * PI), -0.350) + Vector3(0.050, 0.0, 0.01) * ajusta
	var pi_ := Vector3(0.070 - 0.030 * sin(pasa * PI), -0.172 - 0.020 * ajusta, -0.330)
	if fase == "limpia":
		pd = Vector3(0.035 + sin(g * 5.0) * 0.022, -0.170 + absf(sin(g * 7.0)) * 0.016, -0.360)
		pi_ = Vector3(0.095, -0.195, -0.335)
	elif fase == "cose":
		pd = Vector3(0.040, -0.180, -0.355) + Vector3(0.055, 0.085, 0.02) * _t(c, 0.30, 0.60) * (1.0 - _t(c, 0.80, 1.0))
		pi_ = Vector3(0.080, -0.192, -0.340)
	elif fase == "torniquete":
		var gi := _t(k, 0.38, 0.90) * TAU * 1.5
		pd = Vector3(0.050, -0.172, -0.360) + (Vector3(0.080, 0.075, 0.02) * _t(k, 0.14, 0.30) * (1.0 - _t(k, 0.34, 0.44)) if k < 0.44 else Vector3(sin(gi), cos(gi) - 1.0, 0) * 0.016)
		pi_ = Vector3(0.075, -0.192, -0.340)
	pd += baja + hondo
	pi_ += baja + hondo
	_poner(tra, _m(pd, Vector3(-0.42, -0.52, -0.74), Vector3(-0.75, -0.25, 0.35), 0.66), Vector3(0.24, -0.20, 0.02), Vector3(1.0, -0.4, 0.1))
	_poner(her, _m(pi_, Vector3(-0.45, -0.60, -0.66), Vector3(-0.70, -0.45, 0.30), 0.42), Vector3(0.24, -0.20, 0.02), Vector3(1.0, -0.4, 0.1))
	var punta := pd + Vector3(-0.42, -0.52, -0.74) * 0.098
	match fase:
		"venda":
			rollo.visible = true
			rollo.transform = Transform3D(Basis.from_euler(Vector3(20, 0, 70) * G), punta)
			_estira(Vector3(-0.045, -0.330, -0.400) + baja + hondo, punta, 0.044, 0.002, _blanco, Vector3.BACK)
		"limpia":
			gasa.visible = true
			gasa.transform = Transform3D(Basis.from_euler(Vector3(30, 0, 0) * G), punta)
		"cose": _estira(Vector3(-0.015, -0.315, -0.410) + baja + hondo, punta, 0.0014, 0.0014, _negro, Vector3.BACK)
		"torniquete":
			if k < 0.44:
				_estira(Vector3(-0.035, -0.320, -0.400) + baja + hondo, punta, 0.032, 0.0025, _negro, Vector3.BACK)

# ------------------------------------------------------------------------------------------------ el torso: las manos se pasan la venda por delante del pecho

func _torso(k: float, baja: Vector3, her, tra, fase: String, seg: float) -> void:
	var ent := _t(k, 0.0, 0.14) * (1.0 - _t(k, 0.92, 1.0))
	var hondo := Vector3(0, -0.12, 0.03) * (1.0 - ent) + Vector3(0, 0.045, -0.025)
	var g := k * seg * 0.95
	var c := g - floorf(g)
	if fase != "venda":                                               # la izquierda aprieta al costado, la derecha trabaja
		_poner(her, _m(Vector3(0.105, -0.158, -0.290) + baja + hondo, Vector3(-0.92, 0.10, -0.25), Vector3(0.0, -0.35, 0.95), 0.22), Vector3(0.27, -0.24, -0.02), Vector3(1.0, -0.6, 0.0))
		_trabajo(k, seg, fase, Vector3(0.010, -0.150, -0.320) + baja, Vector3(0.10, 0.62, -0.72).normalized(), Vector3(1, 0, 0), Vector3(0.20, -0.30, -0.28) + baja, tra)
		return
	# media vuelta: la derecha cruza el pecho con la venda y se la da a la izquierda; ésta la lleva por la espalda y vuelve por la derecha
	var cruza := _t(c, 0.0, 0.40)
	var vuelve := _t(c, 0.46, 0.90)
	var pd := Vector3(0.210, -0.200, -0.265).lerp(Vector3(0.050, -0.150, -0.305), cruza).lerp(Vector3(0.210, -0.205, -0.250), vuelve)
	pd += baja + hondo + Vector3(0, 0.018, -0.012) * sin(cruza * PI)
	var pi_ := Vector3(0.120, -0.195, -0.285).lerp(Vector3(0.045, -0.165, -0.300), _t(c, 0.18, 0.42)).lerp(Vector3(0.215, -0.205, -0.240), _t(c, 0.46, 0.80)).lerp(Vector3(0.120, -0.195, -0.285), _t(c, 0.84, 1.0))
	pi_ += baja + hondo
	var fd := Vector3(-0.90, 0.16, -0.36).normalized()
	_poner(tra, _m(pd, fd, Vector3(-0.15, -0.35, 0.90), 0.60), Vector3(0.27, -0.24, -0.02), Vector3(1.0, -0.6, 0.0))
	var fi := Vector3(-0.88, 0.12, -0.30).normalized()
	_poner(her, _m(pi_, fi, Vector3(-0.05, -0.30, 0.95), 0.46), Vector3(0.27, -0.24, -0.02), Vector3(1.0, -0.6, 0.0))
	var con_izq := c > 0.44 and c < 0.86
	var punta := E * (pi_ + fi * 0.095) if con_izq else pd + fd * 0.095
	rollo.visible = c < 0.86 or k < 0.1
	rollo.transform = Transform3D(Basis.from_euler(Vector3(12, 0, 6) * G), punta + Vector3(0, 0, 0.020))
	var borde := Vector3(0.250, -0.275, -0.250) + baja + hondo
	_estira(borde, punta + Vector3(0, 0, 0.015) if c < 0.44 else Vector3(-0.250, -0.262, -0.250) + baja + hondo, 0.048, 0.002, _blanco, Vector3(0, 0.35, 0.94))

# ------------------------------------------------------------------------------------------------ la inyección: destapar, clavarla en el muslo, sostener

func _inyeccion(k: float, baja: Vector3, her, tra) -> void:
	var tapa := _t(k, 0.10, 0.26)
	var clava := _t(k, 0.30, 0.42)
	var saca := _t(k, 0.84, 1.0)
	var p := Vector3(0.060, -0.085, -0.360).lerp(Vector3(0.075, -0.120, -0.340), tapa).lerp(Vector3(0.090, -0.205, -0.320), clava).lerp(Vector3(0.190, -0.300, -0.270), saca) + baja
	p.y -= 0.006 * absf(sin(k * 40.0)) * float(k > 0.42 and k < 0.84)
	var inc := lerpf(-20.0, -150.0, _t(k, 0.22, 0.40))
	var bs := Basis.from_euler(Vector3(inc, 0, lerpf(28.0, 12.0, clava)) * G)
	jer.visible = true
	jer.transform = Transform3D(bs, p + bs * -Vector3(0, 0, 0))
	# el puño alrededor del cuerpo de la jeringa: los dedos cruzan y el pulgar queda en la punta de atrás
	var ej := bs.y
	var f := (Vector3(-0.80, 0.0, -0.55) - ej * Vector3(-0.80, 0.0, -0.55).dot(ej)).normalized()
	var palma := f.cross(ej)
	if palma.x > 0.0:
		palma = -palma
	_poner(tra, _m(p - f * 0.070 - palma * 0.030, f, palma, 0.80), Vector3(0.24, -0.24, 0.02), Vector3(0.9, -0.6, 0.1))
	var q := Vector3(0.015, -0.030, -0.375).lerp(Vector3(0.170, -0.060, -0.330), tapa).lerp(Vector3(0.150, -0.230, -0.310), clava) + baja
	_poner(her, _m(q + Vector3(0.060, -0.040, 0.030), Vector3(-0.62, 0.45, -0.60), Vector3(-0.60, -0.50, -0.20), 0.66), Vector3(0.24, -0.24, 0.02))
