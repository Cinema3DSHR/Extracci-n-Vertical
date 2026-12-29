extends RefCounted
## ELEGIR POR RIEL, para la ARMERÍA y la hoja del arma (dueño 29/12/2026: «primero me hace elegir rieles y luego qué cosa quiero meter en cada riel… y a qué distancia»). En las armas largas
## los lugares de la mira, la empuñadura, el láser y la linterna son los rieles; la boca, el caño, el cargador, la culata y la conversión siguen siendo partes. Las reglas: systems/actor/rieles.gd.
## Sin class_name (paquete de código).

const PZ := preload("res://systems/actor/piezas.gd")
const RI := preload("res://systems/actor/rieles.gd")
const CORTO := {"arr": "ARRIBA", "enc": "SOBRE MIRA", "dd": "45° DER.", "di": "45° IZQ.", "izq": "LADO IZQ.", "der": "LADO DER.", "aba": "ABAJO",
	"abajo": "AGARRE", "lado": "LUZ", "carg": "CARGADOR", "mira2": "2.ª MIRA", "kit": "KIT", "edicion": "EDICIÓN"}

static func es_riel(q: String) -> bool:
	return q in RI.RIELES
static func nombre(q: String) -> String:
	return RI.NOMBRE[q] if es_riel(q) else PZ.nombre_lugar(q)
static func corto(q: String) -> String:
	return CORTO.get(q, PZ.nombre_lugar(q))

## Los lugares que se eligen en esta arma: los rieles y, después, las partes. El de arriba de la mira, sólo si la mira puesta lo trae.
static func lugares(arma: String, pz: Dictionary) -> Array:
	if not RI.tiene(arma):
		return PZ.lugares(arma)
	return RI.rieles(arma).filter(func(r: String) -> bool: return r != "enc" or PZ.ficha(str(pz.get("mira", ""))).has("lomo")) + PZ.lugares(arma).filter(func(l: String) -> bool: return not RI.por_riel(l))
## El lugar que corresponde: «mira» es el riel de arriba, «lado» el riel donde esté la linterna…
static func a_lugar(arma: String, pz: Dictionary, q: String) -> String:
	if not RI.tiene(arma) or not RI.por_riel(q):
		return q
	var r := RI.donde(arma, pz, q)
	return r if r != "" else {"mira": "arr", "mira2": "enc" if PZ.ficha(str(pz.get("mira", ""))).has("lomo") else "dd", "abajo": "aba", "lado": "der", "laser": "izq"}[q]

## Lo que hay ahora en ese lugar.
static func hay(arma: String, pz: Dictionary, q: String) -> Array:
	return RI.en(arma, pz, q).map(func(s: String) -> String: return str(pz[s])) if es_riel(q) else ([str(pz[q])] if pz.has(q) else [])
## Todo lo que se puede poner ahí.
static func para(arma: String, q: String) -> Array:
	return RI.catalogo(arma, q) if es_riel(q) else PZ.para(arma, q)
## En qué otro riel está esa misma pieza ("" = en ninguno, o ya está en éste).
static func en_otro(arma: String, pz: Dictionary, id: String, q: String) -> String:
	var s := str(PZ.ficha(id).s)
	if not es_riel(q) or str(pz.get(s, "")) != id:
		return ""
	var r := RI.donde(arma, pz, s)
	return r if r != q else ""

## Poner `id` en ese lugar: {pz, aviso, no}
static func poner(arma: String, pz: Dictionary, id: String, q: String) -> Dictionary:
	if es_riel(q):
		return RI.poner(arma, pz, id, q)
	var no := PZ.traba(pz, id)
	if no != "":
		return {"pz": pz, "aviso": "", "no": no}
	var r := PZ.limpias(arma, pz.merged({str(PZ.ficha(id).s): id}, true))
	return {"pz": r, "aviso": _sale(pz, r, str(PZ.ficha(id).s)), "no": ""}
static func sacar(arma: String, pz: Dictionary, s: String) -> Dictionary:
	var r := pz.duplicate()
	r.erase(s)
	r = PZ.limpias(arma, r)
	return {"pz": r, "aviso": _sale(pz, r, s), "no": ""}
static func _sale(antes: Dictionary, pz: Dictionary, menos: String) -> String:
	var l := RI.solo(antes).keys().filter(func(s: String) -> bool: return s != menos and not pz.has(s)).map(func(s: String) -> String: return PZ.nombre(str(antes[s])))
	return "" if l.is_empty() else "También sale: " + ", ".join(l)

## Lo que se puede correr en ese riel ("" = nada).
static func se_corre(arma: String, pz: Dictionary, q: String) -> String:
	if es_riel(q) and q != "enc":
		for s in RI.en(arma, pz, q):
			if s in ["mira", "laser", "lado"] or (s == "mira2" and str(PZ.ficha(str(pz.mira2)).va) == "lente"):
				return s
	return ""
## Dónde está parado, en palabras.
static func esta(pz: Dictionary, s: String) -> String:
	var k := int(RI.puesto(pz).get(s, ["", 0])[1])
	if s == "mira2":
		return "Delante de la mira" + (", %d cm más allá" % (-1 - k) if k < -1 else "") if k < 0 else "Detrás de la mira" + (", %d cm más allá" % (k - 1) if k > 1 else "")
	return "En su lugar" if k == 0 else "%d cm más %s" % [absi(k), "adelante" if k < 0 else "atrás"]
