extends SkeletonModifier3D
## REACCIÓN FÍSICA A LOS IMPACTOS. Cada bala le da un golpe de giro al hueso que la recibe y a los que arrastra (torso, cabeza, brazos,
## rodillas), en la dirección del disparo; cada hueso vuelve como un resorte amortiguado. Se suma encima de la animación (de pie, cayendo o
## tirado en el piso), sin tocar los clips. Va ÚLTIMO en el esqueleto (después del IK). Sin class_name (paquete de código).

const P := "mixamorig_"
const W := 15.0                     ## rigidez (rad/s)
const Z := 0.34                     ## amortiguación (< 1: rebota un poco)
const MAX_ANG := 0.85               ## rad
## hueso golpeado → [[hueso, peso]]: a quién mueve y cuánto. Peso negativo = latigazo (la cabeza queda atrás cuando el pecho se va).
const CADENA := {
	"Head": [["Head", 1.3], ["Neck", 0.8], ["Spine2", 0.3]],
	"Neck": [["Neck", 1.0], ["Head", 0.9], ["Spine2", 0.35]],
	"Torso": [["Spine", 0.35], ["Spine1", 0.6], ["Spine2", 0.75], ["Head", -0.7], ["LeftArm", 0.7], ["RightArm", 0.55]],
	"Hips": [["Spine", 0.6], ["Spine1", 0.45], ["LeftUpLeg", -0.45], ["RightUpLeg", -0.45], ["Head", -0.4]],
	"LeftArm": [["LeftArm", 1.6], ["LeftForeArm", 1.0], ["Spine2", 0.35]],
	"RightArm": [["RightArm", 1.6], ["RightForeArm", 1.0], ["Spine2", 0.35]],
	"LeftForeArm": [["LeftForeArm", 1.7], ["LeftArm", 0.8], ["Spine2", 0.2]],
	"RightForeArm": [["RightForeArm", 1.7], ["RightArm", 0.8], ["Spine2", 0.2]],
	"LeftUpLeg": [["LeftUpLeg", 1.0], ["LeftLeg", -0.9], ["Spine", 0.3]],
	"RightUpLeg": [["RightUpLeg", 1.0], ["RightLeg", -0.9], ["Spine", 0.3]],
	"LeftLeg": [["LeftLeg", 1.3], ["LeftUpLeg", 0.4], ["Spine", 0.2]],
	"RightLeg": [["RightLeg", 1.3], ["RightUpLeg", 0.4], ["Spine", 0.2]],
}

var tirado := 0.0                   ## 0 = de pie … 1 = en el piso (lo pone c90_actor): en el piso el torso se mueve menos y el cuerpo salta
var _ang := {}                      ## índice de hueso → giro actual (vector de rotación, espacio del esqueleto)
var _vel := {}
var _salto := 0.0
var _salto_v := 0.0

## Impacto de una bala: `hueso` golpeado, `punto` y `dir` en el mundo, `k` = fuerza (1 ≈ fusil).
func golpe(hueso: String, punto: Vector3, dir: Vector3, k: float) -> void:
	var sk := get_skeleton()
	if sk == null or dir.length() < 0.01:
		return
	var b := hueso.trim_prefix(P)
	if b.ends_with("Hand"):
		b = b.replace("Hand", "ForeArm")
	elif b.ends_with("Foot"):
		b = b.replace("Foot", "Leg")
	elif b.begins_with("Spine"):
		b = "Torso"
	if not CADENA.has(b):
		b = "Torso"
	var inv := sk.global_transform.basis.orthonormalized().inverse()
	var d := (inv * dir.normalized()).normalized()
	var arriba := (inv * Vector3.UP).normalized()
	# tiro descentrado en el pecho: además de empujarlo, lo hace girar
	var giro := Vector3.ZERO
	if b == "Torso":
		var c := sk.find_bone(P + "Spine2")
		if c >= 0:
			var rel: Vector3 = inv * (punto - sk.global_transform * sk.get_bone_global_pose(c).origin)
			giro = arriba * clampf(rel.cross(d).dot(arriba) * 6.0, -1.0, 1.0)
	for par in CADENA[b]:
		var i := sk.find_bone(P + str(par[0]))
		if i < 0:
			continue
		var hijos := sk.get_bone_children(i)
		var o := sk.get_bone_global_pose(i).origin
		var eje_hueso := (sk.get_bone_global_pose(hijos[0]).origin - o).normalized() if not hijos.is_empty() else arriba
		var eje := eje_hueso.cross(d)
		if eje.length() < 0.15:                      # la bala va a lo largo del hueso: se dobla de costado
			eje = eje_hueso.cross(arriba.cross(d) + Vector3(0.01, 0.0, 0.0))
		eje = eje.normalized()
		var f := float(par[1]) * k * randf_range(0.8, 1.2)
		if tirado > 0.5 and not (str(par[0]).ends_with("Arm") or str(par[0]).ends_with("Leg") or str(par[0]) == "Head"):
			f *= 0.45
		_vel[i] = _vel.get(i, Vector3.ZERO) + (eje + giro * 0.6) * f * 8.5
		if not _ang.has(i):
			_ang[i] = Vector3.ZERO
	_salto_v += (0.55 if tirado > 0.5 else 0.12) * minf(k, 1.6)

## Deja sólo una parte de la sacudida que está en curso.
func frenar(cuanto: float) -> void:
	for i in _vel.keys():
		_vel[i] = (_vel[i] as Vector3) * cuanto

func quieto() -> void:
	_ang.clear()
	_vel.clear()
	_salto = 0.0
	_salto_v = 0.0

func activo() -> bool:
	return not _ang.is_empty() or _salto != 0.0

func _process(delta: float) -> void:
	var sk := get_skeleton()
	if sk != null and activo() and sk.get_bone_count() > 0:
		# con la animación terminada (cuerpo quieto en el piso) el esqueleto no se recalcula solo: se lo marca para que corra este modificador
		sk.set_bone_pose_position(0, sk.get_bone_pose_position(0))
	var dt := minf(delta, 0.05)
	var pasos := 3
	var h := dt / pasos
	for _n in pasos:
		for i in _ang.keys():
			var a: Vector3 = _ang[i]
			var v: Vector3 = _vel.get(i, Vector3.ZERO)
			v += (-a * W * W - v * 2.0 * Z * W) * h
			a += v * h
			if a.length() > MAX_ANG:
				a = a.normalized() * MAX_ANG
				v *= 0.4
			_ang[i] = a
			_vel[i] = v
		_salto_v += (-_salto * 260.0 - _salto_v * 16.0) * h
		_salto += _salto_v * h
	for i in _ang.keys():
		if (_ang[i] as Vector3).length() < 0.004 and (_vel[i] as Vector3).length() < 0.05:
			_ang.erase(i)
			_vel.erase(i)
	if absf(_salto) < 0.002 and absf(_salto_v) < 0.02:
		_salto = 0.0
		_salto_v = 0.0

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not activo():
		return
	var orden: Array = _ang.keys()
	orden.sort()                                     # padres antes que hijos (en Mixamo el índice del padre es menor)
	for i in orden:
		var a: Vector3 = _ang[i]
		var l := a.length()
		if l < 0.002:
			continue
		var gb := sk.get_bone_global_pose(i).basis
		var padre := sk.get_bone_parent(i)
		var pb := sk.get_bone_global_pose(padre).basis if padre >= 0 else Basis()
		var nueva := pb.orthonormalized().inverse() * (Basis(a / l, l) * gb.orthonormalized())
		sk.set_bone_pose_rotation(i, nueva.orthonormalized().get_rotation_quaternion())
	if _salto > 0.0:
		var hip := sk.find_bone(P + "Hips")
		if hip >= 0:
			var sube := sk.global_transform.basis.inverse() * (Vector3.UP * _salto)
			var padre := sk.get_bone_parent(hip)
			if padre >= 0:
				sube = sk.get_bone_global_pose(padre).basis.inverse() * sube
			sk.set_bone_pose_position(hip, sk.get_bone_pose_position(hip) + sube)
