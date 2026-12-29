extends RefCounted
## LOS RIELES DE LAS ARMAS LARGAS (dueño 29/12/2026: «primero me hace elegir rieles, arriba, abajo y a los costados, y luego qué cosa quiero meter en cada riel… debe ser un sistema lógico»).
## Acá están las reglas y las cuentas; dónde hay apoyo de verdad lo midió tools/piezas/rieles.py sobre la malla (data/montajes.json › rl).
##   arr  riel de arriba: la mira y, detrás de un punto rojo, el aumento       enc  el riel que traen encima las miras largas: mira chica o láser chico
##   dd·di  placa que muerde el riel de arriba y levanta otro a 45°: mira chica      izq·der  costados: láser o linterna      aba  manopla, láser o linterna
## Las reglas del dueño: las miras nunca van a los costados ni abajo; la linterna, sólo abajo y a los costados; una cosa por riel (si la linterna está de un lado, el láser va del otro);
## lo que alumbra queda siempre por delante de la mano; la mira de 45° derecha se usa inclinando el fusil a la izquierda, la de 45° izquierda sólo desde el hombro izquierdo.
## Lo elegido viaja con el arma en pz.rieles, «lugar.riel.paso,…» (paso = centímetros: negativo adelante). Sin eso, cada cosa va donde fue siempre. Sin class_name (paquete de código).

const RIELES := ["arr", "enc", "dd", "di", "izq", "der", "aba"]
const NOMBRE := {"arr": "ARRIBA", "enc": "SOBRE LA MIRA", "dd": "45° DERECHA", "di": "45° IZQUIERDA", "izq": "COSTADO IZQ.", "der": "COSTADO DER.", "aba": "ABAJO"}
const EN := {"arr": "en el riel de arriba", "enc": "arriba de la mira", "dd": "a 45° a la derecha", "di": "a 45° a la izquierda", "izq": "al costado izquierdo", "der": "al costado derecho", "aba": "abajo"}
const DICE := {"arr": "Las miras van acá. Se corren para adelante o para atrás.", "enc": "El riel que trae la mira encima: una mira chica o un láser chico.",
	"dd": "Una mira chica en una placa inclinada. Se usa inclinando el fusil a la izquierda, sin soltarlo.", "di": "Una mira chica en una placa inclinada. Sólo sirve con el fusil en el hombro izquierdo: el botón de la mira te cambia de hombro.",
	"izq": "Láser o linterna. Una cosa por riel.", "der": "Láser o linterna. Una cosa por riel.", "aba": "La empuñadura y, por delante de tu mano, un láser o una linterna."}
const PASO := 0.010
const TRAMO := 0.0086                      ## lo que levanta el pedazo de riel atornillado
const MANO := 0.045                        ## medio puño
const VUELO := 0.025                       ## cuánto puede asomar el aparato por delante de su pedazo de riel
const CORRE := 0.020                       ## cuánto puede retroceder la mano para hacerle lugar
const PLACA := 0.0205                      ## medio largo de la placa a 45°
const CARA45 := Vector2(0.03765, 0.00965)  ## la cara del riel de afuera de la placa (tools/piezas/rieles_modelo.py)
const LADOS := ["laser", "lado"]
static var _pz
static func P():
	if _pz == null:
		_pz = load("res://systems/actor/piezas.gd")
	return _pz

# ------------------------------------------------------------------------------------------------ lo que viaja con el arma

static var _leidos := {}
## Sólo para leer: el que lo vaya a cambiar, que lo duplique.
static func leer(t) -> Dictionary:
	if _leidos.has(t):
		return _leidos[t]
	var r := {}
	for q in str(t).split(",", false):
		var a: PackedStringArray = str(q).split(".")
		if a.size() == 3:
			r[a[0]] = [a[1], int(a[2])]
	if _leidos.size() > 400:
		_leidos.clear()
	_leidos[t] = r
	return r
static func escribir(d: Dictionary) -> String:
	var l := []
	for s in ["mira", "mira2", "laser", "lado"]:
		if d.has(s):
			l.append("%s.%s.%d" % [s, d[s][0], int(d[s][1])])
	return ",".join(l)
static func puesto(pz: Dictionary) -> Dictionary:
	return leer(pz.get("rieles", ""))
## Las piezas solas, sin dónde van.
static func solo(pz: Dictionary) -> Dictionary:
	if not pz.has("rieles"):
		return pz
	var r := pz.duplicate()
	r.erase("rieles")
	return r

# ------------------------------------------------------------------------------------------------ qué rieles tiene y qué hay en cada uno

static func tiene(arma: String) -> bool:
	return P().montaje(arma).has("rl") and not P().es_pistola(arma)
static func _rl(arma: String, pz: Dictionary) -> Dictionary:
	return P().montaje(arma, pz).get("rl", {})

static func rieles(arma: String) -> Array:
	return RIELES.filter(func(r: String) -> bool: return not catalogo(arma, r).is_empty()) if tiene(arma) else []

## Lo que alguna vez puede ir en ese riel de esa arma, sin mirar qué más tiene.
static func catalogo(arma: String, riel: String) -> Array:
	var p = P()
	var chicas: Array = p.para(arma, "mira2").filter(func(i: String) -> bool: return str(p.ficha(i).va) == "lente")
	match riel:
		"arr": return p.para(arma, "mira") + p.para(arma, "mira2").filter(func(i: String) -> bool: return str(p.ficha(i).va) == "punto")
		"dd", "di": return chicas
		"enc":
			if not p.para(arma, "mira").any(func(i: String) -> bool: return p.ficha(i).has("lomo")): return []
			return chicas + ([] if arma.begins_with("revolver") else ["laser_s"])
		"izq", "der": return (p.para(arma, "laser") + p.para(arma, "lado")).filter(func(i: String) -> bool: return not _lista(arma, {}, riel, str(p.ficha(i).s)).is_empty())
		"aba": return p.para(arma, "abajo") + (p.para(arma, "laser") + p.para(arma, "lado")).filter(func(i: String) -> bool: return not pasos(arma, {str(p.ficha(i).s): i}, str(p.ficha(i).s), "aba").is_empty() or donde(arma, {str(p.ficha(i).s): i}, str(p.ficha(i).s)) == "aba")
	return []

## En qué riel está lo que va en ese lugar ("" = no tiene).
static func donde(arma: String, pz: Dictionary, s: String) -> String:
	if not pz.has(s):
		return ""
	var d := puesto(pz)
	if d.has(s) and str(d[s][0]) != "":
		return str(d[s][0])
	match s:
		"mira": return "arr"
		"mira2": return "enc" if str(P().ficha(str(pz.mira2)).va) == "lente" else "arr"
		"abajo", "kit": return "aba"
		"lado": return "der"
		"laser": return "izq" if str(pz.laser) == "laser_v" or int(P().montaje(arma, pz).get("laser", [0, 0, 0, 0])[3]) == 0 else "aba"
	return ""
static func en(arma: String, pz: Dictionary, riel: String) -> Array:
	return ["mira", "mira2", "abajo", "laser", "lado"].filter(func(s: String) -> bool: return donde(arma, pz, s) == riel)

# ------------------------------------------------------------------------------------------------ las cuentas

## Largo de la pieza desde su centro: [adelante, atrás] en metros. En las miras, el del pie.
static func _largo(id: String) -> Array:
	return P().ficha(id).get("ext", [0.03, 0.03])

static func _z(l: Array, i: int) -> float:
	return float(l[0]) + i * PASO

## Los lugares del costado o de abajo: [z del primero, [x o y, null…], altura (costado), ya trae dientes]
static func _lista(arma: String, pz: Dictionary, riel: String, s: String) -> Array:
	var m: Dictionary = P().montaje(arma, pz)
	var rl: Dictionary = m.get("rl", {})
	if riel == "aba":
		return [rl.aba[0], rl.aba[1], 0.0, 0] if rl.has("aba") else []
	if rl.has(riel):
		return [rl[riel][1], rl[riel][2], rl[riel][0], rl[riel][3]]
	var sg := 1.0 if riel == "der" else -1.0            # sin medida: el único lugar de siempre
	return [m.lado[2], [float(m.lado[0]) * sg], m.lado[1], 0] if m.has("lado") else []

## z donde termina lo libre delante de la mano de apoyo, de la manopla o de la conversión.
static func _mano(arma: String, pz: Dictionary, abajo: bool) -> float:
	var m: Dictionary = P().montaje(arma, pz)
	if pz.has("kit") or pz.has("abajo"):
		if not abajo:
			return 9.0                                       # la mano está en la empuñadura: los costados quedan libres
		return (float(m.abajo[1]) - 0.024 if pz.has("kit") else float(m.abajo[1]) - float(_largo(str(pz.abajo))[0]))
	return float((m.get("rl", {}) as Dictionary).get("mano", 0.0)) - (MANO if abajo else 0.014)

## El lugar «de siempre» de esa lista: el del costado, donde se midió la linterna; abajo, el más cercano a la mano.
static func _cero(arma: String, pz: Dictionary, riel: String, l: Array) -> int:
	var v: Array = range((l[1] as Array).size()).filter(func(i: int) -> bool: return l[1][i] != null)
	if riel == "aba":
		return int(v.back())
	var m: Dictionary = P().montaje(arma, pz)
	var z := float(m.lado[2]) if m.has("lado") else float(m.get("laser", [0, 0, -0.1])[2])
	var b: int = v[0]
	for i in v:
		if absf(_z(l, i) - z) < absf(_z(l, b) - z):
			b = i
	return b

## ¿Entra el aparato en el lugar i? {z, vuela (cuánto asoma por delante de su riel), mano (cuánto retrocede la mano)} o {por: "mano" | "boca" | "riel"}
static func _entra(arma: String, pz: Dictionary, s: String, riel: String, l: Array, i: int, cero := -1) -> Dictionary:
	if i < 0 or i >= (l[1] as Array).size() or l[1][i] == null:
		return {"por": "riel"}
	var e := _largo(str(pz[s]))
	var z := _z(l, i)
	var abajo := riel == "aba"
	var falta := z + float(e[1]) - _mano(arma, pz, abajo)
	var r := {"z": z, "vuela": 0.0, "mano": 0.0}
	var fijo: bool = not abajo and i == (cero if cero >= 0 else _cero(arma, pz, riel, l))      # el de siempre va siempre
	if falta > 0.0 and not fijo:
		if not abajo:
			return {"por": "mano"}
		r.vuela = minf(falta, VUELO)
		r.mano = falta - float(r.vuela)
		if float(r.mano) > (0.0 if pz.has("abajo") or pz.has("kit") else CORRE) + 0.0005:
			return {"por": "mano"}
		r.z = z - float(r.vuela)
	if not fijo and float(r.z) - float(e[0]) < float(P().montaje(arma, pz).boca[1]) + 0.005:
		return {"por": "boca"}
	return r

## El riel de arriba: hasta dónde llega. Si el arma no tiene, el que se le agrega mide 13 cm.
static func _arriba(arma: String, pz: Dictionary) -> Array:
	var m: Dictionary = P().montaje(arma, pz)
	if int(m.riel[3]) == 0:
		return [float(m.mira_z) - 0.069, float(m.mira_z) + 0.069]
	return [float(m.rl.arr[0]) - 0.004, float(m.rl.arr[1]) + 0.004] if m.has("rl") else [float(m.riel[1]), float(m.riel[2])]

static func z_mira(arma: String, pz: Dictionary) -> float:
	return float(P().montaje(arma, pz).mira_z) + float(puesto(pz).get("mira", ["", 0])[1]) * PASO
## Dónde queda la placa a 45°: pegada al pie de la mira, por delante (paso −1, −2…) o por detrás (1, 2…).
static func z_placa(arma: String, pz: Dictionary, k: int) -> float:
	var e := _largo(str(pz.get("mira", "")))
	var z := z_mira(arma, pz)
	return z - float(e[0]) - PLACA + (k + 1) * PASO if k < 0 else z + float(e[1]) + PLACA + (k - 1) * PASO

## ¿Se puede ese paso? "" o por qué no.
static func paso(arma: String, pz: Dictionary, s: String, riel: String, k: int) -> String:
	var arr := _arriba(arma, pz) if s in ["mira", "mira2"] and riel != "enc" else []
	if s == "mira":
		if k == 0:
			return ""
		var f: Dictionary = P().ficha(str(pz.mira))
		if f.has("lente") and absi(k) > 3:
			return "Una mira con aumento tiene que quedar cerca del ojo: más lejos no se ve nada"
		var q := pz.duplicate()
		q["rieles"] = escribir({"mira": ["", k]})
		var z := z_mira(arma, q)
		var e := _largo(str(pz.mira))
		var cola := float(e[1])
		if pz.has("mira2") and str(P().ficha(str(pz.mira2)).va) == "punto":
			cola = float(f.get("atras", 0.03)) + float(P().ficha(str(pz.mira2)).largo) + 0.017
		return "" if z - float(e[0]) >= float(arr[0]) and z + cola <= float(arr[1]) else "Ahí se termina el riel"
	if s == "mira2":
		if riel == "enc":
			return "" if k == 0 else "Ese riel es corto: tiene un solo lugar"
		if k == 0 or not pz.has("mira"):
			return "Ahí está la otra mira"
		var z := z_placa(arma, pz, k)
		return "" if z - PLACA >= float(arr[0]) - 0.001 and z + PLACA <= float(arr[1]) + 0.001 else "Ahí se termina el riel"
	if riel == "enc":
		return "" if k == 0 else "Ese riel es corto: tiene un solo lugar"
	var l := _lista(arma, pz, riel, s)
	if l.is_empty():
		return "Ahí no hay riel"
	var r := _entra(arma, pz, s, riel, l, _cero(arma, pz, riel, l) + k)
	match str(r.get("por", "")):
		"mano": return ("Más atrás está tu mano" if not (pz.has("abajo") or pz.has("kit")) else "Más atrás está la empuñadura") + (": la tapa" if s == "lado" else ": taparía el rayo")
		"boca": return "Más adelante lo quema el fogonazo"
		"riel": return "Ahí se termina el riel"
	return ""
static func pasos(arma: String, pz: Dictionary, s: String, riel: String) -> Array:
	if riel == "enc":
		return [0]
	if s in ["mira", "mira2"]:
		var arr := _arriba(arma, pz)
		var n := int((float(arr[1]) - float(arr[0])) / PASO) + 1
		return range(-n, n + 1).filter(func(k: int) -> bool: return paso(arma, pz, s, riel, k) == "")
	var l := _lista(arma, pz, riel, s)
	if l.is_empty():
		return []
	var c := _cero(arma, pz, riel, l)
	return range((l[1] as Array).size()).filter(func(i: int) -> bool: return l[1][i] != null and not _entra(arma, pz, s, riel, l, i, c).has("por")).map(func(i: int) -> int: return i - c)
static func _cerca(l: Array, k: int) -> int:
	var b: int = l[0]
	for q in l:
		if absi(q - k) < absi(b - k):
			b = q
	return b

# ------------------------------------------------------------------------------------------------ las reglas

## Acomoda dónde va cada cosa después de cualquier cambio: lo que quedó fuera de lugar se corre al más cercano que sirva. Devuelve el texto de «rieles» ("" = todo en lo de siempre).
static func normal(arma: String, pz: Dictionary) -> String:
	if not pz.has("rieles") or not tiene(arma):
		return ""
	var d := puesto(pz)
	var q := pz.duplicate()
	var r := {}
	for s in ["mira", "mira2", "laser", "lado"]:
		q["rieles"] = escribir(r)
		if not d.has(s) or not pz.has(s):
			continue
		var riel := str(d[s][0])
		if s == "mira":
			riel = ""
		elif s == "mira2":
			if not riel in ["enc", "dd", "di"] or str(P().ficha(str(pz.mira2)).va) != "lente" or (riel == "enc" and not P().ficha(str(pz.get("mira", ""))).has("lomo")):
				continue
		elif not riel in (["enc"] if str(pz[s]) == "laser_s" and not P().admite(arma, "laser_s") else (["izq", "der", "aba", "enc"] if s == "laser" else ["izq", "der", "aba"])) or (riel == "enc" and (not P().ficha(str(pz.get("mira", ""))).has("lomo") or donde(arma, q, "mira2") == "enc" or str(pz[s]) != "laser_s")):
			continue
		var op := pasos(arma, q, s, riel)
		if op.is_empty():
			continue
		var k := _cerca(op, int(d[s][1]))
		if s != "mira" or k != 0:
			r[s] = [riel, k]
	q["rieles"] = escribir(r)
	if pz.has("laser") and pz.has("lado") and donde(arma, q, "laser") == donde(arma, q, "lado"):          # una cosa por riel: el láser se va al otro costado
		for riel in ["izq", "der", "aba"]:
			var op := pasos(arma, q, "laser", riel) if riel != donde(arma, q, "lado") else []
			if not op.is_empty():
				r["laser"] = [riel, _cerca(op, 0)]
				break
	return escribir(r)

## ¿Se puede poner `id` en ese riel, con lo que ya tiene el arma? "" o por qué no.
static func porque(arma: String, pz: Dictionary, id: String, riel: String) -> String:
	return str(poner(arma, pz, id, riel).no)

## Pone `id` en ese riel y acomoda lo demás. {pz, aviso (lo que se tuvo que correr), no (por qué no se puede)}
static func poner(arma: String, pz: Dictionary, id: String, riel: String) -> Dictionary:
	var p = P()
	var f: Dictionary = p.ficha(id)
	var s := str(f.get("s", ""))
	var no := func(t: String) -> Dictionary: return {"pz": pz, "aviso": "", "no": t}
	if s in ["mira", "mira2"] and riel in ["izq", "der", "aba"]:
		return no.call("Las miras no van ahí: no podrías mirar por ellas")
	if s == "lado" and riel in ["arr", "enc", "dd", "di"]:
		return no.call("La linterna va abajo o a un costado: arriba alumbraría la mira")
	var q := pz.duplicate()
	var d := puesto(pz).duplicate()
	var aviso := ""
	match s:
		"mira":
			q[s] = id
			if q.has("mira2"):
				var tr: String = p.traba(q, str(q.mira2))
				if tr != "":
					var de_punto: bool = str(p.ficha(str(q.mira2)).va) == "punto"
					var lugar := "" if de_punto else _placa_libre(arma, q, "dd")
					if lugar != "":
						d["mira2"] = ["dd", int(lugar)]
						aviso = "Esta mira no tiene riel encima: la chica pasa a 45° a la derecha"
					else:
						aviso = "%s sale: %s" % [p.nombre(str(q.mira2)), tr.to_lower()]
						q.erase("mira2")
						d.erase("mira2")
				elif donde(arma, q, "mira2") in ["dd", "di"] and pasos(arma, q, "mira2", donde(arma, q, "mira2")).is_empty():
					aviso = "%s sale: no queda riel libre al lado de esta mira" % p.nombre(str(q.mira2))
					q.erase("mira2")
					d.erase("mira2")
			if donde(arma, q, "laser") == "enc" and not f.has("lomo"):
				aviso = "El láser chico sale: esta mira no tiene riel encima"
				q.erase("laser")
				d.erase("laser")
			d.erase("mira")                                          # cada mira empieza en su lugar natural
		"mira2":
			if not q.has("mira"):
				return no.call("Primero poné una mira en el riel de arriba: ésta es la segunda")
			var m: Dictionary = p.ficha(str(q.mira))
			if str(f.va) == "punto":
				if not m.has("atras"):
					return no.call("Va detrás de un punto rojo, una holográfica o una reflex")
				d.erase(s)
			elif riel == "enc":
				if not m.has("lomo"):
					return no.call("%s no tiene riel encima. Sí las que son largas: prismática, tritio, variable…" % p.nombre(str(q.mira)))
				if donde(arma, q, "laser") == "enc":
					q.erase("laser")
					d.erase("laser")
					aviso = "Sale el láser: ese riel es de una sola cosa"
				d[s] = ["enc", 0]
			else:
				var k := ""
				for c in [0, 1, -1, 2, -2, 3, -3, 4]:                 # si no hay lugar, la principal se corre lo justo
					var ot := int(d.get("mira", ["", 0])[1]) + int(c)
					if paso(arma, q, "mira", "arr", ot) != "" and c != 0:
						continue
					var e := d.duplicate()
					e["mira"] = ["", ot]
					q["rieles"] = escribir(e)
					k = _placa_libre(arma, q, riel)
					if k != "":
						if c != 0:
							d = e
							aviso = "%s se corre %d cm para %s: le hace lugar a la placa" % [p.nombre(str(q.mira)), absi(c), "atrás" if c > 0 else "adelante"]
						break
				if k == "":
					return no.call("No queda riel de arriba libre para la placa: elegí una mira más corta")
				d[s] = [riel, int(k)]
			q[s] = id
		"abajo":
			if q.has("kit"):
				return no.call("La conversión ya trae su empuñadura, de una pieza con el guardamanos")
			q[s] = id
			q["rieles"] = escribir(d)
			for x in LADOS:
				if donde(arma, q, x) == "aba" and (pasos(arma, q, x, "aba").is_empty() if d.has(x) else false):
					var otro := _libre(arma, q, x, ["der", "izq"])
					if otro == "":
						return no.call("Abajo ya está %s y no hay otro riel para pasarlo" % _que(x))
					d[x] = [otro, _cerca(pasos(arma, q, x, otro), 0)]
					aviso = "%s pasa %s: con la empuñadura, abajo no entra" % [_que(x, true), EN[otro]]
		"laser", "lado":
			q[s] = id
			if riel == "enc":
				if not q.has("mira") or not p.ficha(str(q.mira)).has("lomo"):
					return no.call("Hace falta una mira larga, de las que tienen riel encima: prismática, tritio, variable…")
				if id != "laser_s":
					return no.call("Arriba de la mira sólo entra el láser chico")
				if donde(arma, q, "mira2") == "enc":
					return no.call("Ahí ya está la segunda mira: pasala a 45° y queda libre")
				d[s] = ["enc", 0]
			else:
				if s == "laser" and not p.admite(arma, id):
					return no.call("Ese láser es el chico: en esta arma va arriba de la mira")
				d.erase(s)
				q["rieles"] = escribir(d)
				var op := pasos(arma, q, s, riel)
				if op.is_empty() and donde(arma, q, s) == riel:      # su lugar de siempre, sin más para correrlo
					return {"pz": p.limpias(arma, q), "aviso": "", "no": ""}
				if op.is_empty():
					return no.call("No queda lugar por delante de %s: ahí te taparía la mano" % ("la empuñadura" if q.has("abajo") or q.has("kit") else "tu mano") if riel == "aba" else "Ahí el arma no tiene dónde atornillarlo")
				d[s] = [riel, _cerca(op, 0)]
				var x := "lado" if s == "laser" else "laser"
				q["rieles"] = escribir(d)
				if donde(arma, q, x) == riel:                            # una cosa por riel: el otro se va a donde estaba éste, o al primero libre
					var ant := donde(arma, pz, s)
					var otro := _libre(arma, q, x, ([ant] if ant in ["izq", "der", "aba"] else []) + ["izq", "der", "aba"])
					if otro == "":
						return no.call("Ahí ya está %s y no hay otro riel para pasarlo" % _que(x))
					d[x] = [otro, _cerca(pasos(arma, q, x, otro), 0)]
					aviso = "%s pasa %s: va una cosa por riel" % [_que(x, true), EN[otro]]
		_: q[s] = id
	q["rieles"] = escribir(d)
	if q.rieles == "":
		q.erase("rieles")
	return {"pz": p.limpias(arma, q), "aviso": aviso, "no": ""}

static func _que(s: String, mayus := false) -> String:
	var t := "el láser" if s == "laser" else "la linterna"
	return t.left(1).to_upper() + t.substr(1) if mayus else t
static func _libre(arma: String, pz: Dictionary, s: String, orden: Array) -> String:
	var x := "lado" if s == "laser" else "laser"
	if str(pz.get(s, "")) == "laser_s" and not P().admite(arma, "laser_s"):
		return ""
	for r in orden:
		if donde(arma, pz, x) != r and not pasos(arma, pz, s, r).is_empty():
			return r
	return ""
## El mejor lugar de la placa a 45°: detrás de una mira con aumento, delante de una chica. "" = no entra.
static func _placa_libre(arma: String, pz: Dictionary, riel: String) -> String:
	var op := pasos(arma, pz, "mira2", riel)
	return "" if op.is_empty() else str(_cerca(op, 1 if P().ficha(str(pz.mira)).has("lente") else -1))

## Poner una pieza sin elegir riel (desde el depósito, la mochila o un cuerpo): va a su lugar natural. {pz, aviso, no}
static func natural(arma: String, pz: Dictionary, id: String) -> Dictionary:
	var p = P()
	var f: Dictionary = p.ficha(id)
	var s := str(f.get("s", ""))
	if tiene(arma):
		if s == "mira":
			return poner(arma, pz, id, "arr")
		if s == "mira2":
			return poner(arma, pz, id, "arr" if str(f.va) == "punto" else ("enc" if p.ficha(str(pz.get("mira", ""))).has("lomo") else "dd"))
		if s == "abajo":
			return poner(arma, pz, id, "aba")
		if s == "laser" and not p.admite(arma, id):
			return poner(arma, pz, id, "enc")
	var no: String = p.traba(pz, id)
	if no != "" or not p.admite(arma, id):
		return {"pz": pz, "aviso": "", "no": no if no != "" else "Esa pieza no va en esta arma"}
	return {"pz": p.limpias(arma, pz.merged({s: id}, true)), "aviso": "", "no": ""}

## Un centímetro (o el lugar siguiente) para adelante (−1) o para atrás (+1). {pz, no}
static func mover(arma: String, pz: Dictionary, s: String, dir: int) -> Dictionary:
	var riel := donde(arma, pz, s)
	if s == "abajo" or not pz.has(s):
		return {"pz": pz, "no": "La empuñadura va donde llega tu mano"}
	if s == "mira2" and str(P().ficha(str(pz.mira2)).va) == "punto":
		return {"pz": pz, "no": "Va pegado al punto rojo: corré la mira"}
	var d := puesto(pz).duplicate()
	var k := int(d.get(s, ["", 0])[1])
	var op := pasos(arma, pz, s, riel).filter(func(q: int) -> bool: return q * dir > k * dir)
	if op.is_empty():
		return {"pz": pz, "no": paso(arma, pz, s, riel, k + dir)}
	return ir(arma, pz, s, _cerca(op, k))
## Directo a un paso (el puntito que se tocó en el visor). {pz, no}
static func ir(arma: String, pz: Dictionary, s: String, k: int) -> Dictionary:
	var riel := donde(arma, pz, s)
	var no := paso(arma, pz, s, riel, k)
	if no != "":
		return {"pz": pz, "no": no}
	var d := puesto(pz).duplicate()
	d[s] = ["" if s == "mira" else riel, k]
	var q := pz.duplicate()
	q["rieles"] = escribir(d)
	if s == "mira" and donde(arma, q, "mira2") in ["dd", "di"] and pasos(arma, q, "mira2", donde(arma, q, "mira2")).is_empty():
		return {"pz": pz, "no": "La placa de la segunda mira se quedaría sin riel"}
	return {"pz": P().limpias(arma, q), "no": ""}

## Los lugares del arma que se eligen por riel (los demás, boca, caño, cargador…, siguen por pieza).
static func por_riel(s: String) -> bool:
	return s in ["mira", "mira2", "laser", "lado", "abajo"]

# ------------------------------------------------------------------------------------------------ dónde se dibuja

## Dónde está el lugar `k` de ese riel, en el espacio del arma (los carteles y los puntitos del visor). null = no tiene.
static func punto(arma: String, pz: Dictionary, riel: String, k = null) -> Variant:
	var m: Dictionary = P().montaje(arma, pz)
	if not m.has("riel"):
		return null
	var arriba := float(m.riel[0]) + (0.0086 if int(m.riel[3]) == 0 else 0.0)
	var f: Dictionary = P().ficha(str(pz.get("mira", "")))
	match riel:
		"arr": return Vector3(0, arriba, float(m.mira_z) + int(k) * PASO if k != null else z_mira(arma, pz))
		"enc": return Vector3(0, arriba + float(f.lomo[0]), z_mira(arma, pz) + float(f.lomo[1])) if f.has("lomo") else null
		"dd", "di":
			var sg := 1.0 if riel == "dd" else -1.0
			var z := z_placa(arma, pz, int(k)) if k != null else (z_placa(arma, pz, int(puesto(pz).mira2[1])) if donde(arma, pz, "mira2") == riel else z_mira(arma, pz) - float(_largo(str(pz.get("mira", "")))[0]) - PLACA)
			return Vector3(CARA45.x * sg, arriba + CARA45.y, z)
	var s := "lado" if donde(arma, pz, "lado") == riel else ("laser" if donde(arma, pz, "laser") == riel else "")
	var l := _lista(arma, pz, riel, s if s != "" else "laser")
	if l.is_empty():
		return null
	var c := _cero(arma, pz, riel, l)
	var i := c + (int(k) if k != null else int(puesto(pz).get(s, ["", 0])[1]))
	if i < 0 or i >= (l[1] as Array).size() or l[1][i] == null:
		i = c
	return Vector3(0, float(l[1][i]), _z(l, i)) if riel == "aba" else Vector3(float(l[1][i]), float(l[2]), _z(l, i))

const GIRO := {"der": 0.0, "enc": PI * 0.5, "izq": PI, "aba": -PI * 0.5}      ## para dónde sale cada riel
## [giro de la pieza en su modelo, dónde nace la luz o el rayo: afuera, de costado, z]
static func _aparato(id: String, modelo: String) -> Array:
	if id == "linterna": return [0.0, Vector3(0.025, 0.0, -0.068)]
	if id == "laser_v": return [PI * 0.5, Vector3(0.022, 0.0135, -0.055)]
	return [-PI * 0.5, Vector3(0.020, 0.0, -0.0310 if modelo == "laser_e" else -0.0226)]
## El láser o la linterna en su riel: {x (la pieza), tramo (el pedazo de riel, o null), sale (de dónde sale la luz)}. `espejo` = del otro lado, para la 1.ª persona con el hombro izquierdo.
static func aparato(arma: String, pz: Dictionary, s: String, espejo := false) -> Dictionary:
	var riel := donde(arma, pz, s)
	var l := _lista(arma, pz, riel, s)
	var i := _cero(arma, pz, riel, l) + int(puesto(pz)[s][1])
	var e := _entra(arma, pz, s, riel, l, i)
	var v := float(l[1][clampi(i, 0, (l[1] as Array).size() - 1)])
	var pie := Vector3(0, v, _z(l, i)) if riel == "aba" else Vector3(v, float(l[2]), _z(l, i))
	return _en(pz, s, "der" if espejo and riel == "izq" else ("izq" if espejo and riel == "der" else riel), pie * (Vector3(-1, 1, 1) if espejo else Vector3.ONE), float(e.get("z", pie.z)), int(l[3]) == 1)
static func _en(pz: Dictionary, s: String, riel: String, pie: Vector3, z: float, dientes: bool) -> Dictionary:
	var md := str(P().ficha(str(pz[s])).get("m", pz[s]))
	var a := _aparato(str(pz[s]), md)
	var th: float = GIRO[riel]
	var sale := Vector3(cos(th), sin(th), 0)
	var x := Transform3D(Basis(Vector3.BACK, th - float(a[0])), pie + sale * (0.0 if dientes else TRAMO))
	x.origin.z = z
	var em: Vector3 = a[1]
	return {"x": x, "m": md, "tramo": null if dientes else Transform3D(Basis(Vector3.BACK, th - PI * 0.5), pie - sale * 0.001), "sale": x.origin + sale * em.x + Vector3(-sale.y, sale.x, 0) * em.y + Vector3(0, 0, em.z)}
## El láser chico arriba de la mira: `lomo` = la cara del riel de la mira, en el espacio del arma.
static func encima(pz: Dictionary, lomo: Vector3) -> Dictionary:
	return _en(pz, "laser", "enc", lomo - Vector3(0, 0.0005, 0), lomo.z, true)
## La mano de apoyo retrocede esto para dejarle lugar a lo que va abajo.
static func corre_mano(arma: String, pz: Dictionary) -> float:
	if pz.has("abajo") or pz.has("kit") or not pz.has("rieles"):
		return 0.0
	var d := puesto(pz).duplicate()
	for s in LADOS:
		if d.has(s) and str(d[s][0]) == "aba" and pz.has(s):
			var l := _lista(arma, pz, "aba", s)
			return float(_entra(arma, pz, s, "aba", l, _cero(arma, pz, "aba", l) + int(d[s][1])).get("mano", 0.0))
	return 0.0
## La placa a 45° y la mira que lleva: {placa, mira, ojo (centro del visor)}. lado = 1 a la derecha, −1 a la izquierda.
static func placa(arma: String, pz: Dictionary, lado: float, alto: float) -> Dictionary:
	var y: float = float(P().montaje(arma, pz).riel[0]) + (0.0096 - 0.001 if int(P().montaje(arma, pz).riel[3]) == 0 else 0.0)
	var z := z_placa(arma, pz, int(puesto(pz).mira2[1]))
	var c := Vector3(CARA45.x * lado, y + CARA45.y, z)
	var b := Basis(Vector3.BACK, -PI * 0.25 * lado)
	return {"placa": Transform3D(Basis() if lado > 0.0 else Basis(Vector3.UP, PI), Vector3(0, y, z)), "mira": Transform3D(b, c - b.y * 0.0005), "ojo": c + b.y * alto}
