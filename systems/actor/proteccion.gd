extends RefCounted
## PROTECCIÓN REAL, POR LADO DEL CUERPO (jugador y rivales, las mismas cuentas; dueño 26 y 28/12/2026). Cada pieza cubre lo que cubre en la realidad:
##   casco → la copa; la cara queda afuera, salvo la visera del Fortaleza y la mandíbula del de asalto (los sombreros no frenan nada)
##   careta → de la nariz para abajo; la Cúpula, también los ojos, con un vidrio que frena menos · cubrecuello → toda la vuelta; el Collarín deja la nuca
##   chaleco → placa delantera y placa trasera, cada una con su vida; la panza menos que el pecho; los costados, sólo tela, salvo el Muralla y el OBSIDIANA
##   cubre ingle → la pelvis de frente; las Alas, el arranque de los muslos; el Faldón, más de la mitad. Brazos, piernas, axilas y ojos van sin nada: ahí se busca.
## LA BALA TIENE UNA FUERZA (calibre + punta, más a quemarropa y menos cuanto más lejos) Y LA PIEZA UNA CLASE Y UNA VIDA:
##   fuerza ≤ clase → la frena · hasta AGUANTA más → una pieza sana la frena igual, pero se rompe o queda en las últimas: te salva UNA vez · más que eso → pasa.
##   Lo que frena no hiere (ni sangre ni hueso): duele, saca un poco de vida y nunca mata. En lo duro la bala sale desviada (c90_shots._desvia).
## Sin nada puesto en esa zona el daño es completo y las zonas sensibles (ingle, cuello, cara) se pagan caras.
## Las piezas son las de siempre {id, dur}; el chaleco lleva además df y dt (placa delantera y trasera). Sin class_name (paquete de código).

const P := "mixamorig_"
const KINDS := ["helmet", "cara", "cuello", "vest", "ingle"]
const NOMBRE := {"helmet": "CASCO", "cara": "CARETA", "df": "PLACA DELANTERA", "dt": "PLACA TRASERA", "vest": "CHALECO", "ingle": "CUBRE INGLE", "cuello": "CUBRECUELLO"}
## Clase de cada pieza: 1,7 frena pistola · 2,3 magnum · 2,8 fusil liviano desde unos metros · 3,6 fusil liviano siempre · 4,7 fusil pesado.
const CLASE := {"helmet_1": 1.75, "helmet_5": 2.0, "helmet_3": 2.4, "helmet_6": 2.75, "helmet_7": 2.95, "helmet_8": 3.9,
	"cara_4": 1.75, "cara_6": 2.3, "cara_5": 2.8, "cara_7": 3.8, "cuello_4": 1.65, "cuello_2": 2.6, "cuello_5": 3.3, "cuello_3": 3.9,
	"vest_1": 1.65, "vest_2": 2.75, "vest_3": 3.6, "vest_4": 4.7, "vest_6": 5.3, "ingle_1": 1.9, "ingle_2": 1.9, "ingle_3": 1.75, "ingle_4": 2.3, "ingle_5": 2.9}
const COSTADO := {"vest_4": 3.3, "vest_6": 4.0}            ## los que traen placas a los costados
const PANZA := {"vest_1": 0.95, "vest_2": 0.72, "vest_3": 0.88}      ## parte de la clase que queda abajo de las costillas (lo que no está, entera)
const MUSLO := {"ingle_4": 0.20, "ingle_5": 0.30}          ## m desde la cadera
const BLANDAS := ["vest_1", "cuello_4", "cuello_2", "ingle_1", "ingle_2", "ingle_3"]      ## tela: la bala queda adentro. En las demás, rebota
const BLANDO := 1.6                         ## la tela del chaleco en los costados
const AGUANTA := 1.35
const SANA := 0.6                           ## parte de la vida con la que todavía aguanta esa de más
## Fuerza de cada calibre y lo que pierde por metro: de cerca un fusil pasa lo que a 25 m ya no.
const CALIBRE := {"380": [1.0, 0.024], "9x19": [1.25, 0.022], "40sw": [1.3, 0.022], "45acp": [1.35, 0.024], "38sp": [1.1, 0.024], "357": [1.75, 0.020], "44mag": [2.0, 0.020], "454": [2.3, 0.019],
	"50ae": [2.15, 0.022], "46x30": [2.35, 0.026], "57x28": [2.35, 0.024], "556": [3.05, 0.016], "762x39": [3.15, 0.017], "762x51": [3.95, 0.011], "308": [4.0, 0.010], "300wm": [4.6, 0.008],
	"338": [5.4, 0.006], "50bmg": [8.0, 0.003], "12ga": [1.2, 0.055]}
const QUEMARROPA := 0.25                    ## lo que suma pegado al caño (se va a los 6 m)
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
	return _a(c, "std" if propia else str((info.get("ammo_fx", {}) as Dictionary).get("type", "std")), float(info.get("distance", 10.0))) - (0.8 if bool(info.get("ricochet", false)) else 0.0)
## La fuerza de una bala de ese calibre [de cerca, pierde por metro] y esa punta a `d` metros.
static func _a(c: Array, punta: String, d: float) -> float:
	return float(c[0]) + float(PUNTA.get(punta, 0.0)) * (0.5 if float(c[0]) < 2.0 else 1.0) + QUEMARROPA * clampf((6.0 - d) / 4.0, 0.0, 1.0) - maxf(d - 3.0, 0.0) * float(c[1])

## LO QUE DICE LA TIENDA, sacado de la misma cuenta: qué hace esa pieza, con la vida que le queda, contra esa bala. [0 la frena · 1 la frena desde tantos metros · 2 sólo te salva del primer tiro · 3 pasa, metros]
const LEJOS_M := 30.0          ## más lejos que eso, adentro de un edificio, da lo mismo
static func contra(id: String, cal: String, punta := "std", fza := [], parte := 1.0, vida := 1.0) -> Array:
	var cl := float(CLASE.get(id, 0.0)) * parte * (0.62 + 0.38 * vida)
	var c: Array = fza if not fza.is_empty() else CALIBRE.get(cal, [1.3, 0.02])
	if not fza.is_empty():
		punta = "std"
	if _a(c, punta, 3.0) <= cl:
		return [0, 0]
	var d := (_a(c, punta, 6.0) - cl) / maxf(float(c[1]), 0.001) + 6.0
	if d <= LEJOS_M:
		return [1, maxi(ceili(d), 4)]
	var x := _a(c, punta, 12.0) - cl
	return [2 if x <= AGUANTA and (vida >= SANA or vida * float(Gear.def(id).get("dur", 60.0)) >= 30.0 * (0.95 + 2.2 * x)) else 3, 0]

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
			return _cabeza(a, info)
		"neck":                                                    # la gola da toda la vuelta; el collarín deja la nuca
			q = ar.get("cuello")
			return _da(null if q is Dictionary and str(q.id) == "cuello_4" and ang > 118.0 else q, "dur", "cuello")
		"arm":
			return [null, 0.0, "", "brazo"]
		"leg":                                                     # hasta dónde baja el cubre ingle
			q = ar.get("ingle")
			return _da(q if hueso.ends_with("UpLeg") and ang < 75.0 and q is Dictionary and _muslo(a, info, hueso) < float(MUSLO.get(str(q.id), 0.0)) else null, "dur", "pierna")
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
				var panza := frente and hueso.ends_with("Spine")
				var r := _da(q, k, "panza" if panza else ("pecho" if frente else "espalda"), float(PANZA.get(str(q.id), 1.0)) if panza else 1.0)
				if r[0] == null or r[1] < BLANDO * 0.6:                 # la placa está hecha pedazos: queda la tela
					return [q, 0.6, "tela", r[3]]
				return r
			return [q, float(COSTADO.get(str(q.id), minf(BLANDO, float(CLASE.get(str(q.id), 1.6))))) * (0.45 + 0.55 * clampf(float(q.get("dur", 0.0)) / maxf(float(Gear.def(str(q.id)).get("dur", 60.0)), 1.0), 0.0, 1.0)), "tela", "costado"]
	return [null, 0.0, "", zona]

static func _muslo(a, info: Dictionary, hueso: String) -> float:
	if not info.has("point"):
		return 1.0
	var sk: Skeleton3D = a.skel
	var b := sk.find_bone(hueso if hueso.begins_with(P) else P + hueso)
	return (sk.global_transform * sk.get_bone_global_pose(b).origin).distance_to(info.point)

## ¿Frena algo? (los sombreros van en la cabeza pero no protegen)
static func frena(q) -> bool:
	return q is Dictionary and CLASE.has(str(q.id))

static func _da(q, k: String, lado: String, parte := 1.0) -> Array:
	if not q is Dictionary or float(q.get(k, 0.0)) <= 0.0:
		return [null, 0.0, "", lado]
	var m := maxf(float(Gear.def(str(q.id)).get("dur", 60.0)), 1.0)
	return [q, float(CLASE.get(str(q.id), 1.5)) * parte * (0.62 + 0.38 * clampf(float(q[k]) / m, 0.0, 1.0)), k, lado]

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

## Qué hay donde pegó el tiro a la cabeza: la copa del casco, la visera o la mandíbula que trae, la careta, o nada.
static func _cabeza(a, info: Dictionary) -> Array:
	var c = a.armor.get("helmet")
	var m = a.armor.get("cara")
	var id := str(c.id) if c is Dictionary else ""
	if not info.has("point"):
		return _da(c, "dur", "cabeza")
	var sk: Skeleton3D = a.skel
	var b := sk.find_bone(P + "Head")
	var h := sk.global_transform * sk.get_bone_global_pose(b)
	var up := (h.basis * sk.get_bone_global_rest(b).basis.inverse() * Vector3.UP).normalized()
	var g := sk.global_transform
	var lat := (g * sk.get_bone_global_pose(sk.find_bone(P + "LeftArm")).origin) - (g * sk.get_bone_global_pose(sk.find_bone(P + "RightArm")).origin)
	lat = (lat - up * lat.dot(up)).normalized()
	# la zona que detiene la bala es más grande que la cabeza: se la sigue hasta donde de verdad la toca (si pasa rozando, donde más se acerca)
	var p := (info.point as Vector3) - h.origin
	var dir: Vector3 = info.get("dir", -lat.cross(up))
	var o := p - up * 0.10
	var m0 := -o.dot(dir)
	p += dir * maxf(m0 - sqrt(maxf(m0 * m0 - o.length_squared() + 0.118 * 0.118, 0.0)), 0.0)
	var az := absf(rad_to_deg(atan2(p.dot(lat), p.dot(lat.cross(up)))))
	var alto := p.dot(up)                                        # sobre la articulación de la cabeza: boca ≈ 3 cm, ojos ≈ 9 cm, coronilla ≈ 20 cm
	if alto < (-0.012 if az < 120.0 else 0.02):                  # debajo del mentón o de la nuca ya es el cuello
		var cu = a.armor.get("cuello")
		return _da(null if cu is Dictionary and str(cu.id) == "cuello_4" and az > 118.0 else cu, "dur", "cuello")
	if m is Dictionary and CLASE.has(str(m.id)):
		var ojos := alto > 0.068
		if az < 82.0 and alto < 0.112 and (not ojos or str(m.id) == "cara_6"):
			return _da(m, "dur", "ojos" if ojos else "cara", 0.76 if ojos else 1.0)      # el vidrio frena menos que el mentón
	if az < 60.0 and alto < 0.112:                               # de cejas para abajo, 60° a cada lado
		if id == "helmet_7":
			return _da(c, "dur", "ojos" if alto > 0.068 else "cara", 0.85)
		return _da(c if id == "helmet_6" and alto < 0.045 else null, "dur", "ojos" if alto > 0.068 else "cara", 0.85)
	var borde := (0.10 if az < 120.0 else 0.06) if id in ["helmet_3", "helmet_5", "helmet_8"] else 0.03
	return _da(c if alto > borde else null, "dur", "cabeza" if az < 120.0 else "nuca")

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
	var k: String = c[2]
	var dura: bool = k != "tela" and not str(q.id) in BLANDAS
	var x: float = fuerza(info) - float(c[1])
	var recta := 1.0                                              # 1 = le pegó de lleno; en el casco, la careta y la visera, de refilón resbala
	if zona == "head" and info.has("normal"):
		recta = clampf(-(info.get("dir", Vector3.FORWARD) as Vector3).dot(info.normal), 0.0, 1.0)
		x -= 0.7 * (1.0 - recta)
	var cerca := clampf(1.0 - (float(info.get("distance", 10.0)) - 2.0) / 22.0, 0.0, 1.0)
	var pasa := 1.0
	var golpe := float(info.get("damage", 20.0))
	var toda := maxf(float(Gear.def(str(q.id)).get("dur", 60.0)), 1.0)
	var queda := float(q.get(k if k != "tela" else "dur", 0.0))
	var gasto := golpe * (lerpf(0.5, 0.95, clampf(1.0 + x / 1.5, 0.0, 1.0)) if x <= 0.0 else 0.95 + 2.2 * x)
	gasto *= float(ROMPE.get(str((info.get("ammo_fx", {}) as Dictionary).get("type", "std")), 1.0)) * (0.55 if int(info.get("pellets", 1)) > 1 else 1.0)
	if x <= 0.0 or (k != "tela" and x <= AGUANTA and (queda >= toda * SANA or queda >= gasto)):      # la frenó: moretón, falta de aire, a veces una costilla
		pasa = (0.22 + 0.28 * clampf(1.0 + x / 1.3, 0.0, 1.35)) * lerpf(0.75, 1.25, cerca)       # (Actor le saca la mitad a lo que no entra al cuerpo)
		if zona == "head":
			pasa *= 0.55                                          # (la cabeza multiplica por 3,5)
		if zona == "neck":
			pasa *= 0.6
		pasa = minf(pasa, maxf(float(a.health) - 1.0, 0.0) / maxf(amount, 0.1)) if amount > 0.0 else pasa      # lo que frenó la placa duele, pero no mata
		info["armor_block"] = 10.0
		info["freno"] = 2
		info["desvia"] = dura and (zona == "head" or recta < 0.9 or randf() < 0.35)      # la placa es plana: casi siempre se la queda; el casco la escupe
	elif x < 0.75:                                                 # pasó, pero perdió fuerza
		pasa = lerpf(0.42, 0.85, clampf(x / 0.75, 0.0, 1.0))
		gasto = golpe * 0.9
		info["armor_block"] = 0.45
		info["freno"] = 1
	else:
		pasa = 0.95
		gasto = golpe * 0.6
		info["freno"] = 0
	info["dura"] = dura
	info["pieza"] = k if k in ["df", "dt"] else str(Gear.def(str(q.id)).get("kind", "vest"))
	if k == "tela":
		k = "dur"
		gasto *= 0.6
	var antes := float(q.get(k, 0.0))
	q[k] = maxf(antes - gasto, 0.0)
	if q[k] < toda * 0.04:                                       # un pedacito colgando no es nada
		q[k] = 0.0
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
	var f := _a(c, str(w.ammo_type) if w != null and not w.stats.has("fuerza") else "std", d)
	var s := 0.0
	for z in [["vest", 0.56], ["helmet", 0.11], ["cara", 0.06], ["cuello", 0.04], ["ingle", 0.09], ["", 0.14]]:
		var q = ar.get(z[0]) if frena(ar.get(z[0])) else null
		var cl := 0.0
		if q is Dictionary and float(q.get("dur", 0.0)) > 0.0:
			cl = float(CLASE.get(str(q.id), 1.5))
			q["dur"] = maxf(float(q.dur) - dano * z[1] * 0.6, 0.0)
			if q.has("df"):
				q["df"] = q.dur
				q["dt"] = q.dur
		s += z[1] * (1.25 if cl <= 0.0 else (0.25 if f <= cl else (0.5 if f <= cl + 0.6 else 0.9)))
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
	if o.cara < 0.0 and a.armor.get("helmet") is Dictionary and str(a.armor.helmet.id) == "helmet_7":      # trae la visera puesta
		o.cara = o.helmet
	return o
