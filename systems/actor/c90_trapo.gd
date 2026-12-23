extends SkeletonModifier3D
## MUERTE DE TRAPO (dueño 23/12/2026: «el cuerpo queda flácido, como que se desconecta del cerebro, y se desvanece»).
## Física propia y liviana: 16 puntos (partículas) unidos por «huesos» de largo fijo, con gravedad, choque contra pisos, paredes y muebles
## (C90Blood.empujar) y unos pocos topes de articulación; los huesos del personaje siguen a esos puntos. No usa animaciones de muerte.
##  · Cabeza y brazos se aflojan al instante. Las piernas aguantan un momento (TONO): el cuerpo se tambalea, da pasos hacia atrás con cada
##    tiro y se le doblan las rodillas. Tiro a la cabeza o explosión: se apaga de golpe, sin tambaleo.
##  · Cada tiro empuja el punto que recibe (vivo el tono, además lo sostiene un instante); en el piso lo sacude.
##  · Quieto, se duerme: no cuesta nada hasta que le vuelven a pegar.
## Mientras el operador vive sólo guarda la última pose que se vio (de ahí arranca). Sin class_name (paquete de código).

const Manchas := preload("res://systems/map/c90_blood.gd")
const PASOS := preload("res://systems/audio/c90_pasos.gd")
const P := "mixamorig_"

enum {PEL, PEC, CUE, CAB, HOI, COI, MAI, HOD, COD, MAD, CAI, ROI, PII, CAD, ROD, PID}
const PUNTO := ["Hips", "Spine2", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]
const RADIO := [0.12, 0.13, 0.07, 0.11, 0.08, 0.055, 0.045, 0.08, 0.055, 0.045, 0.09, 0.065, 0.06, 0.09, 0.065, 0.06]
const LIV := [0.5, 0.5, 0.9, 1.0, 0.8, 1.4, 2.0, 0.8, 1.4, 2.0, 0.7, 1.1, 1.4, 0.7, 1.1, 1.4]      ## inversa de la masa
## huesos que se mueven, en orden padre → hijo
const HUESOS := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]
## [a, b, rigidez]: largo = el de la pose al morir
const UNIONES := [
	[PEL, PEC, 1.0], [PEL, CAI, 1.0], [PEL, CAD, 1.0], [CAI, CAD, 1.0], [PEC, HOI, 1.0], [PEC, HOD, 1.0], [HOI, HOD, 1.0],
	[PEC, CAI, 0.5], [PEC, CAD, 0.5], [PEL, HOI, 0.3], [PEL, HOD, 0.3], [CAI, HOI, 0.2], [CAD, HOD, 0.2], [CAI, HOD, 0.15], [CAD, HOI, 0.15],
	[PEC, CUE, 1.0], [CUE, CAB, 1.0], [HOI, CUE, 0.6], [HOD, CUE, 0.6],
	[HOI, COI, 1.0], [COI, MAI, 1.0], [HOD, COD, 1.0], [COD, MAD, 1.0],
	[CAI, ROI, 1.0], [ROI, PII, 1.0], [CAD, ROD, 1.0], [ROD, PID, 1.0]]
const GRAVEDAD := 9.8
const DT := 1.0 / 120.0
const R := DT * 180.0                 ## (los tirones «por paso» están ajustados a 180 pasos por segundo)
const TONO_S := 1.15              ## s que aguantan las piernas (tiro al cuerpo)
const SOSTEN_GOLPE := 0.12        ## s que cada tiro extra lo sostiene

var actor                        ## c90_actor dueño
var activo := false
var dormido := false
var en_piso_t := 0.0             ## s con la cadera abajo
var tono := 1.0                  ## 1 = todavía se aguanta … 0 = flácido
var x: PackedVector3Array = []   ## posiciones (mundo)
var v: PackedVector3Array = []   ## posiciones anteriores (Verlet)
var _foto: PackedVector3Array = []
var _bases := {}                 ## hueso → giro (mundo) al morir
var _idx := {}                   ## hueso → índice en el esqueleto
var _uniones: Array = []         ## [a, b, largo, rigidez]
var _minimos: Array = []         ## [a, b, distancia mínima]
var _sin: Array = []             ## punto → arrancado
var _x0: PackedVector3Array = []
var _fr_cad := Basis()
var _fr_pec := Basis()
var _frente := 1.0
var _alto := 0.95
var _acum := 0.0
var _quieto := 0.0
var _sosten := 0.0
var _paso := {}                  ## {pie, desde, hasta, t}
var _suelo: PackedFloat32Array = []   ## piso bajo cada punto (se busca de nuevo sólo si el punto se corrió: recorrer los pisos es lo caro)
var _suelo_en: PackedVector3Array = []

func _indices(sk: Skeleton3D) -> void:
	if not _idx.is_empty():
		return
	for n in PUNTO + HUESOS:
		_idx[n] = sk.find_bone(P + str(n))

func _punto(sk: Skeleton3D, i: int) -> Vector3:
	var h: int = _idx[PUNTO[i]]
	var o := sk.global_transform * sk.get_bone_global_pose(h).origin
	if i == CAB:                                    # la coronilla, no la base del cráneo
		var c: int = _idx["Neck"]
		var oc := sk.global_transform * sk.get_bone_global_pose(c).origin
		o += (o - oc).normalized() * 0.14
	return o

## Última pose visible (vivo): posiciones y giros en el mundo.
func _sacar_foto(sk: Skeleton3D) -> void:
	_indices(sk)
	if _foto.size() != PUNTO.size():
		_foto.resize(PUNTO.size())
	for i in PUNTO.size():
		_foto[i] = _punto(sk, i)
	var g := sk.global_transform.basis.orthonormalized()
	for n in HUESOS:
		var h: int = _idx[n]
		if h >= 0:
			_bases[n] = g * sk.get_bone_global_pose(h).basis.orthonormalized()

static func _marco(arriba: Vector3, derecha: Vector3) -> Basis:
	var y := arriba.normalized()
	var xx := (derecha - y * derecha.dot(y)).normalized()
	return Basis(xx, y, xx.cross(y))

## Apaga los músculos. `vel` = velocidad que traía; `dir`/`k` = el tiro que mata.
func activar(vel: Vector3, dir: Vector3, k: float, zona: String, hueso: String, tipo: String) -> bool:
	var sk := get_skeleton()
	if sk == null or _foto.size() != PUNTO.size() or _idx.values().has(-1):
		return false
	activo = true
	dormido = false
	en_piso_t = 0.0
	_quieto = 0.0
	_acum = 0.0
	_paso = {}
	x = _foto.duplicate()
	v = _foto.duplicate()
	_x0 = _foto.duplicate()
	_suelo.resize(x.size())
	_suelo_en.resize(x.size())
	_suelo_en.fill(Vector3.INF)
	for i in x.size():
		v[i] = x[i] - vel.limit_length(5.0) * DT
	_sin = []
	_sin.resize(PUNTO.size())
	_sin.fill(false)
	_uniones = []
	for u in UNIONES:
		_uniones.append([u[0], u[1], x[u[0]].distance_to(x[u[1]]), u[2]])
	var l_brazo := x[HOI].distance_to(x[COI]) + x[COI].distance_to(x[MAI])
	var l_pierna := x[CAI].distance_to(x[ROI]) + x[ROI].distance_to(x[PII])
	var l_cuello := x[PEC].distance_to(x[CUE]) + x[CUE].distance_to(x[CAB])
	_minimos = [[HOI, MAI, l_brazo * 0.4], [HOD, MAD, l_brazo * 0.4], [CAI, PII, l_pierna * 0.4], [CAD, PID, l_pierna * 0.4],
		[ROI, ROD, 0.13], [PII, PID, 0.12], [PEC, CAB, l_cuello * 0.82], [PEL, CUE, x[PEL].distance_to(x[CUE]) * 0.85],
		[MAI, PEC, 0.17], [MAD, PEC, 0.17], [COI, PEC, 0.15], [COD, PEC, 0.15], [CAB, HOI, 0.17], [CAB, HOD, 0.17]]
	_fr_cad = _marco(x[PEC] - x[PEL], x[CAD] - x[CAI])
	_fr_pec = _marco(x[CUE] - x[PEC], x[HOD] - x[HOI])
	var mira: Vector3 = (actor as Node3D).get("model").global_basis.z
	_frente = 1.0 if (x[PEC] - x[PEL]).cross(x[CAD] - x[CAI]).dot(mira) > 0.0 else -1.0
	_alto = clampf(x[PEL].y - _piso(x[PEL]), 0.15, 1.1)
	tono = 0.0 if (zona in ["head", "neck"] or tipo in ["blast", "fall", "bleed"] or _alto < 0.45) else 1.0
	# las rodillas ceden hacia adelante: se desploma, no cae como un palo
	var f := _adelante()
	for r in [ROI, ROD]:
		v[r] -= f * randf_range(0.5, 1.1) * DT
	golpe(hueso, x[PEC], dir, k * (1.4 if tipo != "blast" else 2.4), true)
	if tipo == "blast":
		for i in x.size():
			v[i] -= Vector3.UP * randf_range(1.5, 3.0) * DT
	set_process(true)
	return true

## Tiro: empuja el punto más cercano al impacto (y un poco el tronco).
func golpe(hueso: String, punto: Vector3, dir: Vector3, k: float, mata := false) -> void:
	if not activo or dir.length() < 0.01:
		return
	var b := hueso.trim_prefix(P)
	var i := PUNTO.find(b)
	if b.begins_with("Spine"):
		i = PEC
	if i < 0:
		var md := 1e9
		for j in x.size():
			var d := x[j].distance_squared_to(punto)
			if d < md:
				md = d
				i = j
	var d := dir.normalized()
	var plano := Vector3(d.x, 0.0, d.z).normalized()
	_empujar(i, d * k * 1.9)
	var t := 0.25                                    # en el piso casi sólo se sacude la parte
	if tono > 0.2:
		t = 0.75 if mata else 0.4                    # de pie: el que mata lo voltea; los siguientes lo van empujando
	_empujar(PEL, plano * k * 0.55 * t)
	_empujar(PEC, plano * k * 0.9 * t)
	if tono <= 0.2:
		_empujar(i, Vector3.UP * k * 0.8)            # en el piso: saltito de la parte golpeada
	_sosten = SOSTEN_GOLPE
	dormido = false
	_quieto = 0.0
	set_process(true)

func _empujar(i: int, vel: Vector3) -> void:
	v[i] -= vel * DT

func _adelante() -> Vector3:
	var f := (x[PEC] - x[PEL]).cross(x[CAD] - x[CAI]).normalized() * _frente
	return f

func _piso(p: Vector3) -> float:
	return PASOS.altura(p.x, p.z, p.y - 0.2) if PASOS.multinivel else 0.0      # piso, escalera o descanso que tiene debajo ese punto

func _process(delta: float) -> void:
	var sk := get_skeleton()
	if not activo or dormido or sk == null:
		return
	_mirar_cortes()
	_acum = minf(_acum + delta, 0.05)
	while _acum >= DT:
		_acum -= DT
		_simular()
	# la animación está frenada: hay que pedir que el esqueleto se recalcule para que corra este modificador
	sk.set_bone_pose_position(0, sk.get_bone_pose_position(0))

## Miembros arrancados: sus puntos dejan de existir (quedan en la articulación). Sin una pierna ya no se aguanta parado.
func _mirar_cortes() -> void:
	var sev: Dictionary = actor.severed
	if sev.is_empty():
		return
	for j in sev:
		var n := str(j).trim_prefix(P)
		var puntos: Array = []
		match n:
			"LeftUpLeg", "LeftLeg": puntos = [ROI, PII]
			"RightUpLeg", "RightLeg": puntos = [ROD, PID]
			"LeftFoot": puntos = [PII]
			"RightFoot": puntos = [PID]
			"LeftArm", "LeftForeArm": puntos = [COI, MAI]
			"RightArm", "RightForeArm": puntos = [COD, MAD]
			"LeftHand": puntos = [MAI]
			"RightHand": puntos = [MAD]
			"Head", "Neck": puntos = [CAB]
		for p in puntos:
			_sin[p] = true
		if not puntos.is_empty() and (n.ends_with("Leg") or n.ends_with("Foot") or n in ["Head", "Neck"]):
			tono = 0.0

func _simular() -> void:
	# ---- músculos: lo que queda de tono sostiene la cadera y el pecho; los pies pisan y dan pasos
	_sosten -= DT
	if tono > 0.0:
		if _sosten <= 0.0:
			tono = maxf(tono - DT / TONO_S, 0.0)
		_sostener()
	# ---- inercia y gravedad
	for i in x.size():
		var p := x[i]
		var d := (p - v[i]) * 0.9975
		d = d.limit_length(8.0 * DT)
		v[i] = p
		x[i] = p + d + Vector3.DOWN * GRAVEDAD * DT * DT
	# ---- articulaciones y choques
	for it in 3:
		for u in _uniones:
			var a: int = u[0]
			var b: int = u[1]
			if _sin[a] or _sin[b]:
				continue
			_unir(a, b, u[2], u[3])
		for m in _minimos:
			var a2: int = m[0]
			var b2: int = m[1]
			if not _sin[a2] and not _sin[b2] and x[a2].distance_squared_to(x[b2]) < float(m[2]) * float(m[2]):
				_unir(a2, b2, m[2], 0.5)
		_topes()
		if it == 2:
			for i in x.size():
				_chocar(i)
	for i in x.size():
		if _sin[i]:
			var padre := i - 1 if not i in [ROI, ROD, COI, COD, CAB] else (CAI if i == ROI else (CAD if i == ROD else (HOI if i == COI else (HOD if i == COD else CUE))))
			x[i] = x[padre]
			v[i] = x[i]
	# ---- quieto → se duerme
	var mayor := 0.0
	for i in x.size():
		mayor = maxf(mayor, x[i].distance_squared_to(v[i]))
	_quieto = _quieto + DT if (tono <= 0.0 and mayor < (0.32 * DT) * (0.32 * DT)) else 0.0
	en_piso_t = en_piso_t + DT if x[PEL].y - _piso(x[PEL]) < 0.3 else 0.0
	if _quieto > 0.5:
		dormido = true

func _unir(a: int, b: int, largo: float, rigidez: float) -> void:
	var d := x[b] - x[a]
	var l := d.length()
	if l < 0.0001:
		return
	var wa: float = LIV[a]
	var wb: float = LIV[b]
	var c := d * ((l - largo) / l * rigidez / (wa + wb))
	x[a] += c * wa
	x[b] -= c * wb

func _sostener() -> void:
	var piso := _piso(x[PEL])
	var meta := piso + _alto * lerpf(0.55, 0.99, sqrt(tono))
	if x[PEL].y < meta:
		var sube := minf(meta - x[PEL].y, 0.012 * R) * minf(tono * 2.0, 1.0)
		x[PEL].y += sube
		v[PEL].y += sube * 0.85
	# el tronco trata de seguir derecho, cada vez menos
	var derecho := x[PEL] + Vector3.UP * _x0[PEL].distance_to(_x0[PEC])
	var tira := (derecho - x[PEC]) * 0.012 * R * tono * tono
	x[PEC] += tira
	v[PEC] += tira * 0.7
	# pasos: si la cadera se va de encima de los pies, el pie de atrás la sigue
	if _paso.is_empty():
		var medio := (x[PII] + x[PID]) * 0.5
		var off := Vector3(x[PEL].x - medio.x, 0.0, x[PEL].z - medio.z)
		if off.length() > 0.2 and tono > 0.3 and not _sin[PII] and not _sin[PID]:
			var pie: int = PII if x[PII].distance_squared_to(x[PEL]) > x[PID].distance_squared_to(x[PEL]) else PID
			var hasta := Vector3(x[PEL].x, 0.0, x[PEL].z) + off.normalized() * 0.2
			_paso = {"pie": pie, "desde": x[pie], "hasta": hasta, "t": 0.0}
	else:
		var pie2: int = _paso.pie
		_paso.t = float(_paso.t) + DT / 0.24
		var t := minf(float(_paso.t), 1.0)
		var desde: Vector3 = _paso.desde
		var hasta2: Vector3 = _paso.hasta
		var q := Vector3(lerpf(desde.x, hasta2.x, t), 0.0, lerpf(desde.z, hasta2.z, t))
		q.y = _piso(q) + RADIO[pie2] + sin(t * PI) * 0.1
		x[pie2] = q
		v[pie2] = q
		if t >= 1.0:
			_paso = {}

## Rodillas sólo doblan hacia adelante, codos hacia atrás, la pierna no pasa por detrás de la espalda.
func _topes() -> void:
	var f := _adelante()
	if f.length_squared() < 0.5:
		return
	for t in [[CAI, ROI, PII], [CAD, ROD, PID]]:
		if _sin[t[1]]:
			continue
		var a: int = t[0]
		var m: int = t[1]
		var b: int = t[2]
		var eje := (x[b] - x[a]).normalized()
		var sale := x[m] - x[a] - eje * (x[m] - x[a]).dot(eje)
		var k := sale.dot(f)
		if k < 0.0:
			x[m] -= f * k * 0.5
			x[a] += f * k * 0.15
			x[b] += f * k * 0.15
		var atras := (x[m] - x[a]).dot(f) + 0.16
		if atras < 0.0:
			x[m] -= f * atras * 0.6
			x[a] += f * atras * 0.2
	for t in [[HOI, COI, MAI], [HOD, COD, MAD]]:
		if _sin[t[1]]:
			continue
		var eje2 := (x[t[2]] - x[t[0]]).normalized()
		var sale2 := x[t[1]] - x[t[0]] - eje2 * (x[t[1]] - x[t[0]]).dot(eje2)
		var k2 := sale2.dot(f)
		if k2 > 0.06:
			x[t[1]] -= f * (k2 - 0.06) * 0.25

func _chocar(i: int) -> void:
	if _sin[i]:
		return
	var r: float = RADIO[i]
	var p := x[i]
	if absf(p.x - _suelo_en[i].x) + absf(p.z - _suelo_en[i].z) > 0.08 or absf(p.y - _suelo_en[i].y) > 0.4:
		_suelo[i] = _piso(p)
		_suelo_en[i] = p
	var suelo := _suelo[i] + r
	var toca := false
	if p.y < suelo:
		p.y = suelo
		toca = true
	var q := Manchas.empujar(p, r)
	if q != p:
		toca = true
		if q.y <= p.y:                                # pared o costado de un mueble: sin velocidad hacia adentro
			v[i] = v[i].lerp(q, 0.5)
		p = q
	x[i] = p
	if toca:                                          # rozamiento: en el piso no patina
		var agarre := 0.35 if (tono > 0.3 and (i == PII or i == PID)) else 0.12
		v[i] = v[i].lerp(Vector3(p.x, v[i].y, p.z), agarre)
		if v[i].y < p.y:
			v[i].y = lerpf(v[i].y, p.y, 0.6)          # casi sin rebote

# ------------------------------------------------------------------------------------------------ huesos

static func _arco(de: Vector3, a: Vector3) -> Basis:
	if de.length_squared() < 0.00001 or a.length_squared() < 0.00001:
		return Basis()
	return Basis(Quaternion(de.normalized(), a.normalized()))

func _seg(padre: Basis, a: int, b: int) -> Basis:
	return _arco(padre * (_x0[b] - _x0[a]), x[b] - x[a]) * padre

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or actor == null:
		return
	if not activo:
		if actor.state != Actor.State.DEAD:
			_sacar_foto(sk)
		return
	var dcad := _marco(x[PEC] - x[PEL], x[CAD] - x[CAI]) * _fr_cad.inverse()
	var dpec := _marco(x[CUE] - x[PEC], x[HOD] - x[HOI]) * _fr_pec.inverse()
	var qc := dcad.get_rotation_quaternion()
	var qp := dpec.get_rotation_quaternion()
	var cuello := _seg(dpec, CUE, CAB)
	var bi := _seg(dpec, HOI, COI)
	var abi := _seg(bi, COI, MAI)
	var bd := _seg(dpec, HOD, COD)
	var abd := _seg(bd, COD, MAD)
	var mi := _seg(dcad, CAI, ROI)
	var pi := _seg(mi, ROI, PII)
	var md := _seg(dcad, CAD, ROD)
	var pd := _seg(md, ROD, PID)
	var giro := {"Hips": dcad, "Spine": Basis(qc.slerp(qp, 0.33)), "Spine1": Basis(qc.slerp(qp, 0.66)), "Spine2": dpec,
		"Neck": cuello, "Head": cuello, "LeftShoulder": dpec, "LeftArm": bi, "LeftForeArm": abi, "LeftHand": abi,
		"RightShoulder": dpec, "RightArm": bd, "RightForeArm": abd, "RightHand": abd,
		"LeftUpLeg": mi, "LeftLeg": pi, "LeftFoot": pi, "RightUpLeg": md, "RightLeg": pd, "RightFoot": pd}
	var gt := sk.global_transform
	var inv := gt.basis.orthonormalized().inverse()
	for n in HUESOS:
		var h: int = _idx[n]
		if h < 0:
			continue
		var padre := sk.get_bone_parent(h)
		var tp := sk.get_bone_global_pose(padre) if padre >= 0 else Transform3D()
		if n == "Hips":
			sk.set_bone_pose_position(h, tp.affine_inverse() * (gt.affine_inverse() * x[PEL]))
		var quiero: Basis = inv * ((giro[n] as Basis) * (_bases[n] as Basis))
		sk.set_bone_pose_rotation(h, (tp.basis.orthonormalized().inverse() * quiero).orthonormalized().get_rotation_quaternion())
