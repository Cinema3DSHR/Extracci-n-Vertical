extends SkeletonModifier3D
## MUERTE: PRIMERO LA ANIMACIÓN, DESPUÉS EL CUERPO FLOJO (dueño 24/12/2026: «activar la animación de muerte y en el momento en que cae activamos la
## gelatina»; antes se aflojaba todo de golpe y los brazos quedaban entrecruzados con las piernas).
##  1. El clip de muerte (c90_anim_set.DEATHS) arranca desde la pose que tenía el operador y manda sobre todo el cuerpo. Los clips vienen sin desplazamiento:
##     acá se lo devuelve el pie que está apoyado.
##  2. Cuando la cadera se viene abajo (o si choca con una pared, o le siguen tirando) los músculos se aflojan: pasa a la física con la velocidad que traía, y
##     la pose del clip todavía tira un poco, cada vez menos, hasta que se asienta. Así cae flojo pero con la forma de la caída, no hecho un nudo.
##  3. Al final es sólo peso: se acomoda contra lo que toque, los tiros lo sacuden y al quedar quieto se duerme (no cuesta nada).
## Física propia y liviana: 16 puntos unidos por «huesos» de largo fijo, con gravedad, choque contra pisos, paredes y muebles (C90Blood.empujar), topes de
## articulación y brazos y piernas que no se atraviesan. Los huesos del personaje siguen a esos puntos.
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
const MEZCLA_S := 0.16            ## s para pasar de la pose que tenía al clip
const TIRA := 0.055               ## cuánto tira la pose del clip por paso al aflojarse (1 = la copia exacta)…
const TIRA_FIN := 0.012           ## … y cuando el clip ya casi se quedó quieto; después, nada
## partes que no se atraviesan: [a, b, c, d, separación entre los ejes]
const SEPARA := [[COI, MAI, CAI, ROI, 0.13], [COI, MAI, ROI, PII, 0.11], [COI, MAI, CAD, ROD, 0.13], [COI, MAI, ROD, PID, 0.11],
	[COD, MAD, CAI, ROI, 0.13], [COD, MAD, ROI, PII, 0.11], [COD, MAD, CAD, ROD, 0.13], [COD, MAD, ROD, PID, 0.11],
	[COI, MAI, COD, MAD, 0.09], [ROI, PII, ROD, PID, 0.12], [CAI, ROI, CAD, ROD, 0.14], [COI, MAI, PEL, PEC, 0.18], [COD, MAD, PEL, PEC, 0.18]]

var actor                        ## c90_actor dueño
var activo := false
var dormido := false
var en_piso_t := 0.0             ## s con la cadera abajo
var suelto := false              ## ya no queda nada de músculo
var fuerza := 1.0                ## 1 = manda el clip … 0 = manda la física
var _t := 0.0
var _afloja := 0.0               ## s en que se aflojan los músculos
var _dura := 0.8                 ## s que tarda en irse del todo
var _ref: PackedVector3Array = []    ## el clip de este cuadro, en el mundo
var _ref_a: PackedVector3Array = []  ## y el del anterior
var _corre := Vector3.ZERO       ## desplazamiento que se le devuelve al clip
var _corre_v := Vector3.ZERO     ## y el que traía (corría, lo empujó el tiro)
var _pie := -1                   ## pie apoyado
var _pie_en := Vector3.ZERO
var _desvio := Vector3.ZERO      ## cuánto se apartó la cadera del clip (paredes, caída)
var _flojo: PackedFloat32Array = []  ## 0 … 1 por punto: la parte que recibe un tiro deja de obedecer
var _par := 0
var x: PackedVector3Array = []   ## posiciones (mundo)
var v: PackedVector3Array = []   ## posiciones anteriores (Verlet)
var _foto: PackedVector3Array = []
var _bases := {}                 ## hueso → giro (mundo) de la pose de referencia: la última vivo; muriendo, la del clip
var _bases0 := {}                ## hueso → giro (mundo) al morir
var _idx := {}                   ## hueso → índice en el esqueleto
var _uniones: Array = []         ## [a, b, largo, rigidez]
var _minimos: Array = []         ## [a, b, distancia mínima]
var _x0: PackedVector3Array = []
var _fr_cad := Basis()
var _fr_pec := Basis()
var _frente := 1.0
var _acum := 0.0
var _quieto := 0.0
var _y0 := 0.0
var _alto := 0.0                 ## desnivel entre donde murió y el piso que tiene abajo
var _suelo: PackedFloat32Array = []   ## piso bajo cada punto (se busca de nuevo sólo si el punto se corrió: recorrer los pisos es lo caro)
var _suelo_en: PackedVector3Array = []
var _cerca := []                 ## lo que puede tocar en este cuadro (c90_blood.alrededor): se mira una vez y no por cada parte del cuerpo y cada paso
var _u_a: PackedInt32Array = []  ## las uniones, en listas planas: se recorren tres veces por paso
var _u_b: PackedInt32Array = []
var _u_l: PackedFloat32Array = []
var _u_ka: PackedFloat32Array = []   ## cuánto se mueve cada punta (rigidez y peso)
var _u_kb: PackedFloat32Array = []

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

## Última pose visible (vivo): se guarda en crudo, tal como la tiene el esqueleto, porque corre en cada cuadro de cada operador; pasarla a posiciones y giros del
## mundo (_revelar) hace falta una sola vez, al morir.
var _cruda: Array[Transform3D] = []            ## un hueso de HUESOS por lugar (ahí están también todos los de PUNTO)
var _cruda_h: PackedInt32Array = []
var _cruda_g := Transform3D()
var _hay_foto := false
func _sacar_foto(sk: Skeleton3D) -> void:
	if _cruda_h.is_empty():
		_indices(sk)
		for n in HUESOS:
			_cruda_h.append(_idx[n])
		_cruda.resize(HUESOS.size())
	_cruda_g = sk.global_transform
	for i in _cruda_h.size():
		if _cruda_h[i] >= 0:
			_cruda[i] = sk.get_bone_global_pose(_cruda_h[i])
	_hay_foto = true

## Volvió a empezar (reapareció en otro lado): la pose vieja no sirve.
func olvidar_foto() -> void:
	_hay_foto = false

func _revelar() -> void:
	_foto.resize(PUNTO.size())
	for i in PUNTO.size():
		_foto[i] = _cruda_g * _cruda[HUESOS.find(PUNTO[i])].origin
	_foto[CAB] += (_foto[CAB] - _foto[CUE]).normalized() * 0.14                         # la coronilla, no la base del cráneo
	var g := _cruda_g.basis.orthonormalized()
	for i in HUESOS.size():
		if _cruda_h[i] >= 0:
			_bases[HUESOS[i]] = g * _cruda[i].basis.orthonormalized()

static func _marco(arriba: Vector3, derecha: Vector3) -> Basis:
	var y := arriba.normalized()
	var xx := (derecha - y * derecha.dot(y)).normalized()
	return Basis(xx, y, xx.cross(y))

## Empieza a morir. `vel` = velocidad que traía; `dir`/`k` = el tiro que mata; `m` = la muerte elegida (fila de c90_anim_set.DEATHS), que ya está sonando.
func activar(vel: Vector3, dir: Vector3, k: float, zona: String, hueso: String, tipo: String, m: Array) -> bool:
	var sk := get_skeleton()
	if sk == null or not _hay_foto or _idx.values().has(-1):
		return false
	_revelar()
	activo = true
	dormido = false
	suelto = false
	fuerza = 1.0
	en_piso_t = 0.0
	_quieto = 0.0
	_acum = 0.0
	_cerca = []
	_t = 0.0
	_afloja = maxf((float(m[5]) - float(m[4])) / float(m[3]), 0.05)
	_dura = clampf((actor.ap.get_animation(m[0]).length - float(m[5])) / float(m[3]), 0.4, 2.4)
	_corre = Vector3.ZERO
	var plano := Vector3(dir.x, 0.0, dir.z).normalized()
	_corre_v = vel.limit_length(4.0) * 0.7 + plano * k * (2.6 if tipo == "blast" else 0.45)
	_pie = -1
	_desvio = Vector3.ZERO
	_alto = 0.0
	_y0 = (actor as Node3D).global_position.y
	_flojo.resize(PUNTO.size())
	_flojo.fill(0.0)
	_bases0 = _bases.duplicate()
	x = _foto.duplicate()
	v = _foto.duplicate()
	_x0 = _foto.duplicate()
	_ref = _foto.duplicate()
	_ref_a = _foto.duplicate()
	_suelo.resize(x.size())
	_suelo_en.resize(x.size())
	_suelo_en.fill(Vector3.INF)
	_uniones = []
	for u in UNIONES:
		_uniones.append([u[0], u[1], x[u[0]].distance_to(x[u[1]]), u[2]])
	_aplanar()
	var l_brazo := x[HOI].distance_to(x[COI]) + x[COI].distance_to(x[MAI])
	var l_pierna := x[CAI].distance_to(x[ROI]) + x[ROI].distance_to(x[PII])
	var l_cuello := x[PEC].distance_to(x[CUE]) + x[CUE].distance_to(x[CAB])
	_minimos = [[HOI, MAI, l_brazo * 0.4], [HOD, MAD, l_brazo * 0.4], [CAI, PII, l_pierna * 0.4], [CAD, PID, l_pierna * 0.4],
		[PEC, CAB, l_cuello * 0.82], [PEL, CUE, x[PEL].distance_to(x[CUE]) * 0.85],
		[MAI, PEC, 0.17], [MAD, PEC, 0.17], [COI, PEC, 0.15], [COD, PEC, 0.15], [CAB, HOI, 0.17], [CAB, HOD, 0.17]]
	for m2 in _minimos:
		m2.append(m2[2])
	_fr_cad = _marco(x[PEC] - x[PEL], x[CAD] - x[CAI])
	_fr_pec = _marco(x[CUE] - x[PEC], x[HOD] - x[HOI])
	var mira: Vector3 = (actor as Node3D).get("model").global_basis.z
	_frente = 1.0 if (x[PEC] - x[PEL]).cross(x[CAD] - x[CAI]).dot(mira) > 0.0 else -1.0
	golpe(hueso, x[PEC], dir, k, true)
	set_process(true)
	return true

## ¿Hay lugar para caer hacia `d` (mundo)?
func libre(d: Vector3) -> bool:
	var o: Vector3 = (actor as Node3D).global_position
	for l in [0.5, 1.0, 1.5]:
		for h in [0.35, 0.9]:
			var p: Vector3 = o + d * float(l) + Vector3.UP * float(h)
			if Manchas.empujar(p, 0.1) != p:
				return false
	return absf(_piso(o + d + Vector3.UP * 0.3) - o.y) < 0.25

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
	_flojo[i] = 0.35 if mata else minf(_flojo[i] + 0.6, 1.0)
	if not mata and _t < _afloja:                    # le siguen tirando mientras cae: aguanta cada vez menos
		_afloja = maxf(_afloja - 0.14 * k, _t)
		_corre_v += plano * k * 0.3
	if fuerza < 0.5:
		_empujar(PEL, plano * k * 0.14)              # en el piso casi sólo se sacude la parte
		_empujar(PEC, plano * k * 0.22)
		_empujar(i, Vector3.UP * k * 0.8)            # y pega un saltito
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
	_acum = minf(_acum + delta, 0.05)                  # la cuenta se hace en _process_modification, con el clip de este cuadro ya puesto
	# si el clip terminó hay que pedir que el esqueleto se recalcule para que corra este modificador
	sk.set_bone_pose_position(0, sk.get_bone_pose_position(0))

## El clip de este cuadro, en el mundo: con el desplazamiento que le devuelve el pie apoyado y mezclado con la pose que tenía al morir.
func _leer_clip(sk: Skeleton3D, dt: float) -> void:
	var c := PackedVector3Array()
	c.resize(PUNTO.size())
	for i in PUNTO.size():
		c[i] = _punto(sk, i)
	var pie: int = PII if c[PII].y < c[PID].y else PID
	if c[PEL].y - _y0 > 0.3 and c[pie].y - _y0 < 0.2:
		if pie == _pie:
			var d := _pie_en - c[pie]
			d.y = 0.0
			_corre += d.limit_length(2.6 * dt)
		_pie = pie
		_pie_en = c[pie]
	else:
		_pie = -1
	_corre += _corre_v * dt
	_corre_v *= exp(-dt * 5.0)
	var k := smoothstep(0.0, 1.0, _t / MEZCLA_S)
	for i in c.size():
		_ref[i] = _foto[i].lerp(c[i], k) + _corre
	var g := sk.global_transform.basis.orthonormalized()
	for n in HUESOS:
		var b: Basis = g * sk.get_bone_global_pose(_idx[n]).basis.orthonormalized()
		_bases[n] = b if k >= 1.0 else Basis((_bases0[n] as Basis).get_rotation_quaternion().slerp(b.get_rotation_quaternion(), k))
	_x0 = _ref
	_fr_cad = _marco(_ref[PEC] - _ref[PEL], _ref[CAD] - _ref[CAI])
	_fr_pec = _marco(_ref[CUE] - _ref[PEC], _ref[HOD] - _ref[HOI])
	for m in _minimos:                                # si el clip lo dobla más, vale lo del clip
		m[3] = minf(m[2], _ref[m[0]].distance_to(_ref[m[1]]))
	for u in _uniones:                                # el tronco queda con la curva de la caída
		if float(u[3]) < 1.0:
			u[2] = _ref[u[0]].distance_to(_ref[u[1]])
	_aplanar()

func _aplanar() -> void:
	var n := _uniones.size()
	if _u_a.size() != n:
		_u_a.resize(n)
		_u_b.resize(n)
		_u_l.resize(n)
		_u_ka.resize(n)
		_u_kb.resize(n)
	for i in n:
		var u: Array = _uniones[i]
		var a: int = u[0]
		var b: int = u[1]
		var k: float = u[3] / (LIV[a] + LIV[b])
		_u_a[i] = a
		_u_b[i] = b
		_u_l[i] = u[2]
		_u_ka[i] = k * LIV[a]
		_u_kb[i] = k * LIV[b]

func _simular(meta: PackedVector3Array) -> void:
	_t += DT
	if _t >= _afloja and not suelto:
		var u := _t - _afloja
		fuerza = 0.6 * exp(-u / 0.045) + lerpf(TIRA, TIRA_FIN, sqrt(u / _dura)) * clampf((_dura - u) / 0.2, 0.0, 1.0)
		if u >= _dura:
			fuerza = 0.0
			suelto = true
			if actor.ap:
				actor.ap.pause()
	# ---- inercia y gravedad
	for i in x.size():
		var p := x[i]
		var d := (p - v[i]) * 0.9975
		d = d.limit_length(8.0 * DT)
		v[i] = p
		x[i] = p + d + Vector3.DOWN * GRAVEDAD * DT * DT
	# ---- lo que queda de músculo: hacia la pose del clip. Ya flojo se la centra en el cuerpo (el promedio de las partes): da la forma, no sostiene ni empuja
	if fuerza > 0.0:
		_alto = move_toward(_alto, _piso(x[PEL]) - _y0, DT * 2.5)
		_desvio.y = _alto
		if fuerza < 1.0:
			_desvio = Vector3.ZERO
			var n := 0.0
			for i in x.size():
				var pe := 1.0 - _flojo[i]
				_desvio += (x[i] - meta[i]) * pe
				n += pe
			_desvio /= maxf(n, 0.1)
			_desvio.y = minf(_desvio.y, _alto)
		var bajo := _y0 + _alto + 0.05
		for i in x.size():
			var q := meta[i] + _desvio
			q.y = maxf(q.y, bajo)
			x[i] = x[i].lerp(q, fuerza * (1.0 - _flojo[i]))
	if fuerza >= 1.0:
		_chocar_clip(meta)
		return
	_par = (_par + 1) % 3
	if _par == 0:
		_separar()
	# ---- articulaciones y choques
	for it in 3:
		for i in _u_a.size():
			var a := _u_a[i]
			var b := _u_b[i]
			var d := x[b] - x[a]
			var l := d.length()
			if l < 0.0001:
				continue
			d *= (l - _u_l[i]) / l
			x[a] += d * _u_ka[i]
			x[b] -= d * _u_kb[i]
		for m in _minimos:
			var a2: int = m[0]
			var b2: int = m[1]
			var lm: float = m[2] if suelto else m[3]
			if x[a2].distance_squared_to(x[b2]) < lm * lm:
				_unir(a2, b2, lm, 0.5)
		if fuerza < 0.3:
			_topes()
		if it == 2:
			for i in x.size():
				_chocar(i)
	# ---- quieto → se duerme
	var mayor := 0.0
	for i in x.size():
		mayor = maxf(mayor, x[i].distance_squared_to(v[i]))
	var tope := (0.32 + maxf(_t - _afloja - _dura - 1.5, 0.0) * 0.4) * DT      # y si no termina de acomodarse (una escalera), cada vez se perdona más
	_quieto = _quieto + DT if (suelto and mayor < tope * tope) else 0.0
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

## Mientras manda el clip: paredes, muebles y desniveles. Si lo frenan de verdad, se afloja ahí mismo y resbala contra lo que tocó.
func _chocar_clip(meta: PackedVector3Array) -> void:
	_par = (_par + 1) % 3
	for i in range(_par, x.size(), 3):                 # un tercio de los puntos por paso (cada punto, 40 veces por segundo): era lo más caro de cada muerte
		var p := x[i]
		var q := _empuja(p, float(RADIO[i]) * 0.7)
		var y: float = _piso(p) + float(RADIO[i]) * 0.6
		if q.y < y:
			q.y = y
		if q == p:
			continue
		x[i] = q
		var l := Vector2(q.x - p.x, q.z - p.z).length()
		if i == PEL:
			_desvio.x += q.x - p.x
			_desvio.z += q.z - p.z
		if l > 0.10 or q.y - p.y > 0.16:
			_afloja = minf(_afloja, _t)
	en_piso_t = en_piso_t + DT if x[PEL].y - _piso(x[PEL]) < 0.3 else 0.0

## Brazos y piernas no se atraviesan: si dos quedan demasiado cerca, se empujan (lo que ya venía junto en el clip se respeta).
func _separar() -> void:
	for s in SEPARA:
		var a: int = s[0]
		var b: int = s[1]
		var c: int = s[2]
		var d: int = s[3]
		var lim: float = s[4]
		if (x[a] + x[b] - x[c] - x[d]).length_squared() > 4.0 * 0.45 * 0.45:      # lejos: ni se calcula
			continue
		var q := Geometry3D.get_closest_points_between_segments(x[a], x[b], x[c], x[d])
		var n := q[0] - q[1]
		var l := n.length()
		if l >= lim:
			continue
		n = n / l if l > 0.004 else Vector3.UP
		var e := n * (lim - l) * 0.3
		var ta := clampf(x[a].distance_to(q[0]) / maxf(x[a].distance_to(x[b]), 0.01), 0.0, 1.0)
		var tc := clampf(x[c].distance_to(q[1]) / maxf(x[c].distance_to(x[d]), 0.01), 0.0, 1.0)
		var kt := 0.35 if c == PEL else 0.7                   # el tronco pesa más
		x[a] += e * (1.0 - ta) * 1.3
		x[b] += e * ta * 1.3
		x[c] -= e * (1.0 - tc) * kt
		x[d] -= e * tc * kt

## Rodillas sólo doblan hacia adelante, codos hacia atrás, la pierna no pasa por detrás de la espalda.
func _topes() -> void:
	var f := _adelante()
	if f.length_squared() < 0.5:
		return
	for t in [[CAI, ROI, PII], [CAD, ROD, PID]]:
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
		var eje2 := (x[t[2]] - x[t[0]]).normalized()
		var sale2 := x[t[1]] - x[t[0]] - eje2 * (x[t[1]] - x[t[0]]).dot(eje2)
		var k2 := sale2.dot(f)
		if k2 > 0.06:
			x[t[1]] -= f * (k2 - 0.06) * 0.25

func _empuja(p: Vector3, r: float) -> Vector3:
	if _cerca.is_empty():
		return Manchas.empujar(p, r)
	if _cerca[2].is_empty():
		return p
	var l: Vector3 = _cerca[1] * p
	var q := Manchas._empujar(l, r, _cerca[2])
	return p if q == l else _cerca[0] * q

func _chocar(i: int) -> void:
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
	var q := _empuja(p, r)
	if q != p:
		toca = true
		if q.y <= p.y:                                # pared o costado de un mueble: sin velocidad hacia adentro
			v[i] = v[i].lerp(q, 0.5)
		p = q
	x[i] = p
	if toca:                                          # rozamiento: en el piso no patina
		var agarre := 0.12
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
	if not dormido:
		if not suelto:
			_leer_clip(sk, _acum)
		var pasos := int(_acum / DT + 0.001)
		_acum -= pasos * DT
		var meta := PackedVector3Array()
		meta.resize(x.size())
		if pasos > 0:
			var lo := x[0]
			var hi := x[0]
			for p in x:
				lo = lo.min(p)
				hi = hi.max(p)
			_cerca = Manchas.alrededor(lo - Vector3(0.15, 0.0, 0.15), hi + Vector3(0.15, 0.0, 0.15))
		for s in pasos:
			if not suelto:
				for i in x.size():
					meta[i] = _ref_a[i].lerp(_ref[i], float(s + 1) / pasos)
			_simular(meta)
			if dormido:
				break
		if pasos > 0:
			_ref_a = _ref.duplicate()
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
