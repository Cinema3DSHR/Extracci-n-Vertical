extends RefCounted
## MANOS EN LAS PISTOLAS Y REVÓLVERES (3.ª persona): dónde va cada mano y cómo se dobla cada dedo, por operador y por arma (data/agarres_op.json).
## Se resuelve FUERA del juego con colisión contra la malla del arma y de la otra mano (tools/agarre/resolver_operador.py): acá sólo se aplica la pose, sin colisiones.
## Cada cuerpo tiene los huesos de la mano distintos: por eso no hay una sola pose para todos. Sin class_name (paquete de código).
const RUTA := "res://data/agarres_op.json"
static var _d := {}
static var _hechas := {}

## {} si esa arma no está resuelta: entonces valen los marcos genéricos de WeaponGrip.
static func de(cuerpo: String, arma: String) -> Dictionary:
	var k := cuerpo + "/" + arma
	if _hechas.has(k):
		return _hechas[k]
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(RUTA)) if FileAccess.file_exists(RUTA) else null
		_d = j if j is Dictionary and not (j as Dictionary).is_empty() else {"-": {}}
	var v: Dictionary = (_d.get(cuerpo, {}) as Dictionary).get(arma, {})
	var res := {}
	if not v.is_empty():
		res = {"xr": _xf(v.r), "xl": _xf(v.l), "rd": _giros(v.rd), "ld": _giros(v.ld), "rg": _giros(v.rg)}
	_hechas[k] = res
	return res

static func _xf(a: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(a[0], a[3], a[6]), Vector3(a[1], a[4], a[7]), Vector3(a[2], a[5], a[8])).orthonormalized(), Vector3(a[9], a[10], a[11]))

static func _giros(a: Array) -> Array[Quaternion]:
	var r: Array[Quaternion] = []
	for i in range(0, a.size(), 4):
		r.append(Quaternion(a[i], a[i + 1], a[i + 2], a[i + 3]).normalized())
	return r

## Marco de la mano sobre el arma {wrist, finger, palm} (mundo): el resuelto para quien la lleva (metas que pone c90_arm_ik.tomar) o el genérico.
static func marco(xf: Transform3D, w: Firearm, der: bool) -> Dictionary:
	var k := &"toma_r" if der else &"toma_l"
	if w.is_pistol and w.has_meta(k):
		return poner(xf, w.get_meta(k))
	return WeaponGrip.hand_frame(xf, w.grip if der else w.support, der, w.is_pistol, w.support_kind)

static func poner(xf: Transform3D, m: Dictionary) -> Dictionary:
	var b := xf.basis.orthonormalized()
	return {"wrist": xf * (m.wrist as Vector3), "finger": b * (m.finger as Vector3), "palm": b * (m.palm as Vector3)}
