extends RefCounted
## PROTECCIÓN REAL, POR LADO DEL CUERPO (jugador y bots, las mismas cuentas). Cada pieza cubre lo que cubre en la realidad:
##   casco → la cabeza, menos la cara (los sombreros no frenan nada) · chaleco → placa delantera y placa trasera, cada una con su vida; los costados, sólo tela blanda,
##   salvo el Muralla, que trae placas ahí · cubre ingle → la pelvis de frente y, el de alas, el arranque de los muslos. El cuello, sólo con su protector; la cara y los brazos van sin nada.
## La bala tiene una FUERZA (calibre + punta − lo que perdió por la distancia) y la pieza una CLASE que baja a medida que se rompe:
##   fuerza ≤ clase → la frena: no entra, pero golpea (más, cuanto más cerca) y gasta la pieza · un poco más → pasa frenada · bastante más → pasa como si nada.
## Sin nada puesto en esa zona el daño es completo y las zonas sensibles (ingle, cuello, cara) se pagan caras.
## Las piezas son las de siempre {id, dur}; el chaleco lleva además df y dt (placa delantera y trasera). Sin class_name (paquete de código).

const P := "mixamorig_"
const KINDS := ["helmet", "vest", "ingle", "cuello"]
const NOMBRE := {"helmet": "CASCO", "df": "PLACA DELANTERA", "dt": "PLACA TRASERA", "vest": "CHALECO", "ingle": "CUBRE INGLE", "cuello": "PROTECTOR DE CUELLO"}
## Clase de cada pieza: 1,6 frena pistola · 2,7 frena fusil liviano de lejos · 3,6 frena fusil · 4,7 frena fusil pesado.
const CLASE := {"helmet_1": 1.75, "helmet_3": 2.4, "vest_1": 1.65, "vest_2": 2.75, "vest_3": 3.6, "vest_4": 4.7, "vest_6": 5.3, "helmet_5": 2.0, "helmet_6": 2.7, "helmet_7": 2.9, "helmet_8": 3.9, "cuello_2": 2.6, "cuello_3": 3.7,
	"ingle_1": 1.9, "ingle_2": 1.9, "ingle_3": 1.75, "ingle_4": 2.3}
const COSTADO := {"vest_4": 3.3, "vest_6": 4.0}            ## los que traen placas a los costados
const BLANDO := 1.6                         ## la tela del chaleco en los costados
## Fuerza de cada calibre a quemarropa y lo que pierde por metro.
const CALIBRE := {"380": [1.0, 0.020], "9x19": [1.25, 0.018], "40sw": [1.3, 0.018], "45acp": [1.35, 0.020], "38sp": [1.1, 0.020], "357": [1.75, 0.016], "44mag": [2.0, 0.016], "454": [2.3, 0.015],
	"50ae": [2.15, 0.018], "46x30": [2.35, 0.020], "57x28": [2.35, 0.018], "556": [3.05, 0.010], "762x39": [3.15, 0.011], "762x51": [3.95, 0.007], "308": [4.0, 0.007], "300wm": [4.6, 0.005],
	"338": [5.4, 0.004], "50bmg": [8.0, 0.002], "12ga": [1.2, 0.055]}
const PUNTA := {"hp": -0.75, "fl": -0.55, "std": 0.0, "tr": 0.15, "in": 0.3, "ap": 1.25}      ## (de escopeta: «fuerza» de cada cartucho en data/ammo.json)
const ROMPE := {"hp": 0.7, "fl": 0.8, "std": 1.0, "tr": 1.0, "in": 1.25, "ap": 1.3}
## Lo que cuesta no llevar nada ahí (multiplica el daño de la zona).
const DESNUDO := {"torso": 1.30, "pelvis": 1.70, "neck": 1.25, "head": 1.15, "arm": 1.10}

static func fuerza(info: Dictionary) -> float:
	var c := [1.3, 0.02]
	var q = info.get("shooter")
	var propia := info.has("fuerza")                             # los cartuchos de escopeta traen la suya: un balón no es una posta (data/ammo.json)
	if str(info.get("type", "")) != "fragment" and q is Node and is_instance_valid(q) and q.has_method("weapon"):
		var w = q.weapon()
		if w != null:
			c = CALIBRE.get(_cal(w.id), c)
	if propia:
		c = info.fuerza
	var afx: Dictionary = info.get("ammo_fx", {})
	var f: float = c[0] + (0.0 if propia else float(PUNTA.get(str(afx.get("type", "std")), 0.0)) * (0.5 if c[0] < 2.0 else 1.0))
	var d := float(info.get("distance", 10.0))
	f -= maxf(d - 3.0, 0.0) * float(c[1])
	return f - (0.8 if bool(info.get("ricochet", false)) else 0.0)

static var _cals := {}
static func _cal(id: String) -> String:
	if not _cals.has(id):
		_cals[id] = Ammo.caliber_key(id)
	return _cals[id]

## Qué pieza cubre el punto donde pegó: [pieza (Dictionary) o null, clase, nombre de su vida («dur», «df», «dt»), lado]. Sin pieza: [null, 0, "", lado].
static func cubre(a, info: Dictionary) -> Array:
	var ar: Dictionary = a.armor
	var zona := str(info.get("zone", "torso"))
	var hueso := str(info.get("bone", ""))
	var de: Vector3 = -(info.get("dir", Vector3.BACK) as Vector3)                       # hacia el que tiró
	var ang := _lado(a, de, "Spine2" if zona != "pelvis" else "Hips")                   # 0 = de frente … 180 = por la espalda
	var frente := ang < 62.0
	var atras := ang > 122.0
	var q = null
	match zona:
		"head":
			q = ar.get("helmet")
			var t := _en_casco(a, info, str(q.id)) if q is Dictionary else 0
			if t == 0:
				return [null, 0.0, "", "cara" if q is Dictionary else "cabeza"]
			var rc := _da(q, "dur", "cabeza")
			return rc
		"neck":                                                    # el protector da toda la vuelta
			return _da(ar.get("cuello"), "dur", "cuello")
		"arm":
			return [null, 0.0, "", "brazo"]
		"leg":                                                     # las alas llegan al arranque del muslo
			q = ar.get("ingle")
			return _da(q if hueso.ends_with("UpLeg") and ang < 75.0 and q is Dictionary and str(q.id) == "ingle_4" and _muslo_alto(a, info, hueso) else null, "dur", "pierna")
		"pelvis":
			q = ar.get("ingle")
			return _da(q if ang < 75.0 else null, "dur", "ingle")
		"torso":
			q = ar.get("vest")
			if not q is Dictionary:
				return [null, 0.0, "", "pecho" if frente else ("espalda" if atras else "costado")]
			if frente or atras:
				var k := "df" if frente else "dt"
				_placas(q)
				var r := _da(q, k, "pecho" if frente else "espalda")
				if r[0] == null or r[1] < BLANDO * 0.6:                 # la placa está hecha pedazos: queda la tela
					return [q, 0.6, "tela", r[3]]
				return r
			return [q, float(COSTADO.get(str(q.id), minf(BLANDO, float(CLASE.get(str(q.id), 1.6))))) * (0.45 + 0.55 * clampf(float(q.get("dur", 0.0)) / maxf(float(Gear.def(str(q.id)).get("dur", 60.0)), 1.0), 0.0, 1.0)), "tela", "costado"]
	return [null, 0.0, "", zona]

static func _muslo_alto(a, info: Dictionary, hueso: String) -> bool:
	if not info.has("point"):
		return false
	var sk: Skeleton3D = a.skel
	var b := sk.find_bone(hueso if hueso.begins_with(P) else P + hueso)
	return (sk.global_transform * sk.get_bone_global_pose(b).origin).distance_to(info.point) < 0.20

## ¿Frena algo? (los sombreros van en la cabeza pero no protegen)
static func frena(q) -> bool:
	return q is Dictionary and CLASE.has(str(q.id))

static func _da(q, k: String, lado: String) -> Array:
	if not q is Dictionary or float(q.get(k, 0.0)) <= 0.0:
		return [null, 0.0, "", lado]
	var m := maxf(float(Gear.def(str(q.id)).get("dur", 60.0)), 1.0)
	return [q, float(CLASE.get(str(q.id), 1.5)) * (0.62 + 0.38 * clampf(float(q[k]) / m, 0.0, 1.0)), k, lado]

## Las dos placas del chaleco: nuevas valen lo que diga su vida; `dur` (lo que ve el alijo) es el promedio.
static func _placas(q: Dictionary) -> void:
	if not q.has("df"):
		q["df"] = float(q.get("dur", 0.0))
		q["dt"] = float(q.get("dur", 0.0))

static func _lado(a, de: Vector3, hueso: String) -> float:
	var sk: Skeleton3D = a.skel
	var g := sk.global_transform
	var i := g * sk.get_bone_global_pose(sk.find_bone(P + ("LeftArm" if hueso == "Spine2" else "LeftUpLeg"))).origin
	var d := g * sk.get_bone_global_pose(sk.find_bone(P + ("RightArm" if hueso == "Spine2" else "RightUpLeg"))).origin
	var fr := (i - d).cross(Vector3.UP)
	return rad_to_deg(Vector2(fr.x, fr.z).angle_to(Vector2(de.x, de.z))) * (1.0 if Vector2(fr.x, fr.z).angle_to(Vector2(de.x, de.z)) >= 0.0 else -1.0)

## ¿El tiro pegó en el casco o por debajo del borde? 0 = no lo cubre · 1 = la copa. La cara queda afuera: de cejas para abajo, 60° a cada lado.
static func _en_casco(a, info: Dictionary, id: String) -> int:
	if not info.has("point"):
		return 1
	var sk: Skeleton3D = a.skel
	var b := sk.find_bone(P + "Head")
	var h := sk.global_transform * sk.get_bone_global_pose(b)
	var up := (h.basis * sk.get_bone_global_rest(b).basis.inverse() * Vector3.UP).normalized()
	var g := sk.global_transform
	var lat := (g * sk.get_bone_global_pose(sk.find_bone(P + "LeftArm")).origin) - (g * sk.get_bone_global_pose(sk.find_bone(P + "RightArm")).origin)
	lat = (lat - up * lat.dot(up)).normalized()
	var p := (info.point as Vector3) - h.origin
	var az := absf(rad_to_deg(atan2(p.dot(lat), p.dot(lat.cross(up)))))
	var alto := p.dot(up)                                        # sobre la articulación de la cabeza: ojos ≈ 9 cm, coronilla ≈ 20 cm
	if az < 60.0 and alto < 0.112:
		return 0
	return 1 if alto > ((0.10 if az < 120.0 else 0.06) if id in ["helmet_3", "helmet_5"] else 0.03) else 0

## Llamada desde c90_actor en lugar de la cuenta vieja (un porcentaje fijo): devuelve cuánto daño NO pasa (negativo = pasa más) y deja en `info`:
##   armor_block (que la bala no llegue adentro) · freno 0 pasó / 1 pasó frenada / 2 frenada del todo · pieza · lado · rota
static func absorbe(a, zona: String, amount: float, info: Dictionary) -> float:
	if not info.has("zone"):
		info["zone"] = zona
	var c := cubre(a, info)
	info["lado"] = c[3]
	if c[0] == null:
		return -amount * (float(DESNUDO.get(zona, 1.0)) - 1.0)
	var q: Dictionary = c[0]
	var f := fuerza(info)
	var x: float = f - float(c[1])
	var cerca := clampf(1.0 - (float(info.get("distance", 10.0)) - 2.0) / 22.0, 0.0, 1.0)
	var perd := int(info.get("pellets", 1)) > 1
	var pasa := 1.0
	var golpe := float(info.get("damage", 20.0))
	var gasto := 0.0
	if x <= 0.0:                                                   # la frenó: moretón, falta de aire, a veces una costilla
		pasa = (0.24 + 0.30 * clampf(1.0 + x / 1.3, 0.0, 1.0)) * lerpf(0.7, 1.3, cerca)       # (Actor le saca la mitad a lo que no entra al cuerpo)
		if zona == "head":
			pasa *= 0.55                                          # (la cabeza multiplica por 3,5)
		gasto = golpe * lerpf(0.55, 0.95, clampf(1.0 + x / 1.5, 0.0, 1.0))
		if zona == "neck":
			pasa *= 0.6
		pasa = minf(pasa, maxf(float(a.health) - 1.0, 0.0) / maxf(amount, 0.1)) if amount > 0.0 else pasa      # lo que frenó la placa duele, pero no mata
		info["armor_block"] = 10.0
		info["freno"] = 2
	elif x < 0.75:                                                 # pasó, pero perdió fuerza
		pasa = lerpf(0.42, 0.85, x / 0.75)
		gasto = golpe * 0.9
		info["armor_block"] = 0.45
		info["freno"] = 1
	else:
		pasa = 0.95
		gasto = golpe * 0.6
		info["freno"] = 0
	gasto *= float(ROMPE.get(str((info.get("ammo_fx", {}) as Dictionary).get("type", "std")), 1.0)) * (0.55 if perd else 1.0)
	var k: String = c[2]
	info["pieza"] = k if k in ["df", "dt"] else str(Gear.def(str(q.id)).get("kind", "vest"))
	if k == "tela":
		k = "dur"
		gasto *= 0.6
	var antes := float(q.get(k, 0.0))
	q[k] = maxf(antes - gasto, 0.0)
	if q.has("df"):
		if k == "dur":
			q["df"] = maxf(float(q.df) - gasto * 0.5, 0.0)
			q["dt"] = maxf(float(q.dt) - gasto * 0.5, 0.0)
		q["dur"] = (float(q.df) + float(q.dt)) * 0.5
	if antes > 0.0 and float(q[k]) <= 0.0:
		info["rota"] = info.pieza
	return amount * (1.0 - pasa)

## Cuánto frena en promedio lo que lleva `a` contra `quien` a `d` metros (peleas simuladas que nadie ve): parte del daño que pasa, 0,2–1,3. Gasta las piezas igual.
static func simulada(a, w, d: float, dano: float) -> float:
	var ar: Dictionary = a.armor
	var c: Array = CALIBRE.get(_cal(w.id), [1.3, 0.02]) if w != null else [1.3, 0.02]
	if w != null and w.stats.has("fuerza"):
		c = w.stats.fuerza
	var f: float = c[0] - maxf(d - 3.0, 0.0) * float(c[1])
	var s := 0.0
	for z in [["vest", 0.62], ["helmet", 0.16], ["ingle", 0.10], ["", 0.12]]:
		var q = ar.get(z[0])
		var cl := 0.0
		if q is Dictionary and float(q.get("dur", 0.0)) > 0.0:
			cl = float(CLASE.get(str(q.id), 1.5))
			q["dur"] = maxf(float(q.dur) - dano * z[1] * 0.6, 0.0)
			if q.has("df"):
				q["df"] = q.dur
				q["dt"] = q.dur
		s += z[1] * (1.25 if cl <= 0.0 else (0.25 if f <= cl else 0.85))
	return s

## Estado de cada parte para la silueta del HUD: nombre → 0…1 (−1 = no lleva nada).
static func estado(a) -> Dictionary:
	var o := {}
	for k in KINDS:
		var q = a.armor.get(k) if frena(a.armor.get(k)) else null
		var m := maxf(float(Gear.def(str(q.id)).get("dur", 1.0)), 1.0) if q is Dictionary else 1.0
		if k == "vest":
			if q is Dictionary:
				_placas(q)
			o["df"] = float(q.df) / m if q is Dictionary else -1.0
			o["dt"] = float(q.dt) / m if q is Dictionary else -1.0
			o["lado"] = maxf(o.df, o.dt) if q is Dictionary and COSTADO.has(str(q.id)) else -1.0
		else:
			o[k] = float(q.get("dur", 0.0)) / m if q is Dictionary else -1.0
	return o
