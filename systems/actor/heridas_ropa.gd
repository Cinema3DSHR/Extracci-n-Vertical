extends RefCounted
## LAS HERIDAS SE PINTAN EN LA MISMA ROPA (dueño, 28/12/2026: «Black Veil tiene un nuevo sistema de daño… mucho mejor, fijate si podés implementarlo»). El dibujo es el de allá
## (agujero con la tela rota, desgarrada para afuera donde salió, piel y casco distintos, y la sangre que empapa y baja), pero sin sumar ningún dibujo: el cuerpo ya se dibuja
## de una vez y su sombreador (oliver.gdshader) pinta encima hasta MAX heridas. Antes cada balazo colgaba de un hueso dos o tres cartelitos transparentes que miraban a la cámara.
## Cada punto de la ropa sabe dónde estaba con el cuerpo quieto (CUSTOM0, lo pone ropa.gd): la herida se anota en ese mismo lugar, así que se dobla con la tela, cae con el cuerpo
## y vale para todas las versiones de lejos. Sin class_name.
## Este script viaja adentro del APK y se lee antes de bajar los paquetes: los dibujos se piden después, en la pantalla de carga (tools/closure.py --check lo vigila).
const ROPA := preload("res://systems/actor/ropa.gd")
const MAX := 6                               ## por cuerpo; la siguiente reemplaza a la más vieja
const DIBUJO := "res://assets/piezas/herida_agujeros.webp"      ## 4 × 2: tela (2), tela al salir (2) · piel, piel al salir, casco, casco al salir
const CORRE := "res://assets/piezas/herida_corre.webp"          ## cuándo llega la sangre a cada lugar (tela en R y V, piel en A)
enum { TELA, PIEL, CASCO }
const GRUESO := {"Head": 0.17, "Neck": 0.11, "Spine2": 0.24, "Spine1": 0.23, "Spine": 0.22, "Hips": 0.23, "UpLeg": 0.15, "Leg": 0.11, "Arm": 0.10, "ForeArm": 0.08}      ## m, para saber por dónde sale
const RADIO := 0.15                          ## m: hasta dónde puede llegar la sangre
const SECA_S := 11.0

static var _dib := []                        ## [agujeros, por dónde corre]
static var _frescas := []                    ## [material (débil), segundos] de las que todavía avanzan

## `punto`, `dir`: dónde pegó y hacia dónde iba. `tam`: ancho del agujero (m).
static func poner(a, hueso: String, punto: Vector3, dir: Vector3, tam: float, atraviesa := false) -> void:
	var cu: MeshInstance3D = a.skel.get_node_or_null("oliver_cuerpo") if a.skel else null
	if cu == null or cu.skin == null or not cu.material_override is ShaderMaterial or dir.length_squared() < 0.01:
		return
	var bi: int = a.skel.find_bone(hueso)
	var liga := _liga(cu.skin, hueso, bi)
	if liga < 0:
		return
	var x: Transform3D = _hueso(a.skel, hueso, bi) * cu.skin.get_bind_pose(liga)          # del cuerpo quieto al mundo, por el hueso que tocó
	var inv := x.affine_inverse()
	var d := (inv.basis * dir).normalized()
	var p := inv * punto
	var ab := inv.basis * Vector3.DOWN
	ab -= d * ab.dot(d)
	if ab.length() < 0.15 * inv.basis.x.length():                    # le tiraron desde arriba, o está acostado: corre para cualquier lado
		ab = d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP)
	ab = ab.normalized()
	var de := _de_que(a, hueso, p, cu.skin.get_bind_pose(liga).affine_inverse().origin)
	var m: ShaderMaterial = cu.material_override
	_anota(m, _toca(cu, p, d, 0.16, 0.34), d, ab, tam, [randi() % 2, 4, 6][de], 0.85)
	if atraviesa:
		var corto := hueso.trim_prefix("mixamorig_").trim_prefix("Left").trim_prefix("Right")
		var s := p + d * float(GRUESO.get(corto, 0.12))
		_anota(m, _toca(cu, s, -d, 0.10, 0.20), d, ab, tam * 1.6, [2 + randi() % 2, 5, 7][de], 1.0)
	_subir(m)

## Lo primero de la ropa, el equipo o la piel que cruza la bala: de `antes` m antes de `p` hasta `largo` más allá. (La zona de impacto es una cápsula: queda unos centímetros
## adentro o afuera de lo que se ve.) Si no cruza nada, `p`.
static func _toca(cu: MeshInstance3D, p: Vector3, d: Vector3, antes: float, largo: float) -> Vector3:
	var f: TriangleMesh = ROPA.forma(cu)
	var r: Dictionary = f.intersect_segment(p - d * antes, p - d * antes + d * largo) if f != null else {}
	return r.position if not r.is_empty() else p

static func _anota(m: ShaderMaterial, p: Vector3, d: Vector3, ab: Vector3, tam: float, celda: int, sangra: float) -> void:
	var l: Array = m.get_meta("heridas", [])
	if l.size() >= MAX:
		l.pop_front()
	l.append([p, d, ab, tam, celda + randf() * 0.99, sangra, 0.0])      # (lo que sobra del número de dibujo es cuánto está girado)
	m.set_meta("heridas", l)
	for f in _frescas:
		if f[0].get_ref() == m:
			f[1] = SECA_S
			return
	_frescas.append([weakref(m), SECA_S])

static func _subir(m: ShaderMaterial) -> void:
	var l: Array = m.get_meta("heridas", [])
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var c := PackedVector4Array()
	for q in l:
		var t: float = q[6]                                          # rápido al principio y después despacio
		var va := 0.34 * (1.0 - pow(1.0 - minf(t / 0.7, 1.0), 2.0)) + 0.59 * (1.0 - pow(1.0 - clampf((t - 0.7) / (SECA_S - 0.7), 0.0, 1.0), 2.0))
		a.append(Vector4(q[0].x, q[0].y, q[0].z, q[3]))
		b.append(Vector4(q[1].x, q[1].y, q[1].z, q[4]))
		c.append(Vector4(q[2].x, q[2].y, q[2].z, maxf(va * q[5], 0.02)))
	a.resize(MAX)
	b.resize(MAX)
	c.resize(MAX)
	m.set_shader_parameter("h_donde", a)
	m.set_shader_parameter("h_hacia", b)
	m.set_shader_parameter("h_abajo", c)
	m.set_shader_parameter("heridas", l.size())
	if not m.get_shader_parameter("h_dibujo"):
		m.set_shader_parameter("h_dibujo", dibujos()[0])
		m.set_shader_parameter("h_corre", dibujos()[1])

static func dibujos() -> Array:
	if _dib.is_empty():
		_dib = [load(DIBUJO), load(CORRE)]
	return _dib

## La sangre que avanza: diez veces por segundo y sólo en las heridas recientes. Lo llama la partida.
static var _t := 0.0
static func tic(dt: float) -> void:
	_t += dt
	if _t < 0.1 or _frescas.is_empty():
		return
	var d := _t
	_t = 0.0
	for i in range(_frescas.size() - 1, -1, -1):
		var f: Array = _frescas[i]
		var m: ShaderMaterial = f[0].get_ref()
		f[1] -= d
		if m == null or f[1] < -0.2:
			_frescas.remove_at(i)
			continue
		for q in m.get_meta("heridas", []):
			q[6] += d
		_subir(m)

## Vuelve a la partida, o se cambió: cuerpo sano.
static func limpiar(a) -> void:
	var cu: MeshInstance3D = a.skel.get_node_or_null("oliver_cuerpo") if a.skel else null
	if cu != null and cu.material_override is ShaderMaterial and cu.material_override.has_meta("heridas"):
		cu.material_override.remove_meta("heridas")
		cu.material_override.set_shader_parameter("heridas", 0)

static func cuantas(a) -> int:
	var cu: MeshInstance3D = a.skel.get_node_or_null("oliver_cuerpo") if a.skel else null
	return (cu.material_override.get_meta("heridas", []) as Array).size() if cu != null and cu.material_override != null else 0

## Dónde está el hueso AHORA, con el apunte y la caída ya aplicados: lo sabe la zona de impacto que cuelga de él (el esqueleto, fuera de su cuenta, contesta la pose del clip).
static func _hueso(sk: Skeleton3D, hueso: String, bi: int) -> Transform3D:
	for n in sk.get_children():
		if n is BoneAttachment3D and n.bone_name == hueso:
			return n.global_transform
	return sk.global_transform * sk.get_bone_global_pose(bi)

static var _ligas := {}
static func _liga(s: Skin, hueso: String, bi: int) -> int:
	var k := "%d %s" % [s.get_rid().get_id(), hueso]
	if not _ligas.has(k):
		_ligas[k] = -1
		for i in s.get_bind_count():
			if s.get_bind_name(i) == StringName(hueso) or (str(s.get_bind_name(i)) == "" and s.get_bind_bone(i) == bi):
				_ligas[k] = i
				break
	return _ligas[k]

## De qué está hecho lo que tocó. `nudo`: dónde empieza la cabeza con el cuerpo quieto.
static func _de_que(a, hueso: String, p: Vector3, nudo: Vector3) -> int:
	if not hueso.ends_with("Head"):
		return TELA
	var l: Array = a.get_meta("mallas", [])
	if p.y > nudo.y + 0.10 and l.any(func(n): return str(n).begins_with("ca_") and not str(n) in ["ca_patrulla"]):
		return CASCO
	return TELA if l.any(func(n): return str(n).begins_with("ba_")) or p.y < nudo.y - 0.02 else PIEL
