extends RefCounted
## ENCARGOS (dueño 27/12/2026: «encargos con personajes»). Cinco personas piden cosas, cada una en su orden; todas las que ya conocés piden a la vez y no hay que aceptar
## nada: se juega y se cumple. Los cinco del CONTACTO enseñan el juego y van abriendo a los demás. Qué pide cada uno: data/encargos.json.
## Lo que se junta (muebles, bajas, pisos, lugares, curas) queda aunque te bajen; traer algo o salir de cierta manera sólo cuenta si salís.
## Guardado en Profile.selected["encargos"] = {hechos: [id], va: {id: [avance por renglón]}, sigue: id}. Sin class_name (paquete de código).
## Este objeto es la MARCHA de una partida: incursion.gd le cuenta lo que pasa y al final `cerrar` paga.

const REFUGIO := preload("res://systems/modes/refugio.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const JUNTA := ["revisar", "cuerpo", "baja", "piso", "lugar", "cura"]          ## se guardan aunque no salgas

static var _d := {}
static func datos() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string("res://data/encargos.json"))
	return _d

static func _g() -> Dictionary:
	if not Profile.selected.get("encargos") is Dictionary:
		Profile.selected["encargos"] = {"hechos": [], "va": {}, "sigue": ""}
	return Profile.selected["encargos"]

static func persona(id: String) -> Dictionary:
	for p in datos().gente:
		if p.id == id:
			return p
	return {}
static func de(id: String) -> Array:
	return datos().lista.filter(func(e): return e.q == id)
static func hecho(id: String) -> bool:
	return id in _g().hechos
static func cumplidos(quien: String) -> int:
	return de(quien).filter(func(e): return hecho(e.id)).size()
static func conocido(quien: String) -> bool:
	return cumplidos("contacto") >= int(persona(quien).abre)

## Lo que está pidiendo cada uno ahora mismo.
static func activos() -> Array:
	var o := []
	for p in datos().gente:
		var e := actual(p.id)
		if not e.is_empty():
			o.append(e)
	return o
static func actual(quien: String) -> Dictionary:
	if not conocido(quien):
		return {}
	for e in de(quien):
		if not hecho(e.id):
			return e
	return {}

## El que se muestra en la partida y en la preparación: el que elegiste o, si no, el primero.
static func seguido() -> Dictionary:
	var l := activos()
	for e in l:
		if e.id == str(_g().get("sigue", "")):
			return e
	return l[0] if not l.is_empty() else {}
static func seguir(id: String) -> void:
	_g()["sigue"] = id
	Profile.save()

static func va(e: Dictionary) -> Array:
	var v: Array = (_g().va.get(e.id, []) as Array).map(func(x): return int(x))
	v.resize(e.pide.size())
	return v.map(func(x): return 0 if x == null else x)

static func color(p: Dictionary) -> Color:
	return Color(str(p.col))

## «800 CR · Venda ×3»
static func premio(e: Dictionary) -> String:
	var t := ["%s CR" % preload("res://systems/ui/menu_principal.gd")._miles(int(e.da.cr)), "%d XP" % int(e.da.xp)]
	for i in e.da.items:
		t.append("%s%s" % [_nombre(i), " ×%d" % int(e.da.items[i]) if int(e.da.items[i]) > 1 else ""])
	return "  ·  ".join(t)
static func _nombre(id: String) -> String:
	return str(Gear.def(id.substr(3)).name) if id.begins_with("eq_") else str(Inventory.def(id).get("name", id))

# ------------------------------------------------------------------------------------------------ la marcha de una partida

var inc
var l: Array = []                    ## encargos que cuentan en esta partida
var base := {}                       ## id → con cuánto entró cada renglón
var ev := {"revisar": {}, "cuerpo": 0, "bajas": [], "piso": -99, "lugar": {}}
var _dijo := {}
var _t := 0.0

func _init(i) -> void:
	inc = i
	l = activos()
	for e in l:
		base[e.id] = va(e)

## Los objetos propios de un encargo se esconden en su lugar, en un mueble que no pide llave. Sólo mientras alguien los esté pidiendo.
func esconder(botin) -> void:
	for e in l:
		for j in e.pide.size():
			var q: Dictionary = e.pide[j]
			if q.has("en") and q.k == "traer" and base[e.id][j] < int(q.n):
				botin._esconder(q.id, func(s): return str(s.mod.id) in q.en)

func revisado(t: String) -> void:
	if t == "cuerpo":
		ev.cuerpo += 1
	elif t != "suelo":
		ev.revisar[t] = int(ev.revisar.get(t, 0)) + 1
	mirar()
func bajo(arma: String, cabeza: bool, metros: float) -> void:
	ev.bajas.append({"clase": str(Firearm.all_stats().get(arma, {}).get("class", "")), "cabeza": cabeza, "lejos": metros})
	mirar()

func tic(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or l.is_empty() or inc.yo == null or not inc.yo.vivo:
		return
	_t = 0.5
	var w: Vector3 = inc.yo.pos()
	var s = inc.torre.inst_en(w)
	if s != null:
		ev.lugar[str(s.mod.id)] = true
		ev.lugar[str(s.tipo)] = true
	ev.piso = maxi(ev.piso, inc.torre.piso_en(w) - (int(inc.torre.SUBSUELOS) if "SUBSUELOS" in inc.torre else 0))
	mirar()

## Cuánto lleva un renglón, con lo guardado. `r` = cómo terminó ({} = todavía adentro: lo de traer se cuenta como «encima» y lo de salir, no).
func lleva(e: Dictionary, j: int, r := {}) -> int:
	var q: Dictionary = e.pide[j]
	var n := 0
	match str(q.k):
		"revisar":
			for t in ev.revisar:
				if not q.has("que") or t in q.que:
					n += int(ev.revisar[t])
		"cuerpo": n = ev.cuerpo
		"baja":
			for b in ev.bajas:
				if (not q.has("clase") or b.clase in q.clase) and b.lejos >= float(q.get("lejos", 0.0)) and (not q.get("cabeza", false) or b.cabeza):
					n += 1
		"piso": return maxi(int(base[e.id][j]), clampi(ev.piso, 0, int(q.n)))
		"lugar": n = 1 if q.en.any(func(m): return ev.lugar.has(m)) else 0
		"cura":
			var c: Dictionary = inc.yo.a.get_meta("curas", {})
			for i in q.que:
				n += int(c.get(i, 0))
		"traer":
			if r.is_empty() or r.res == "extraido":
				n = int(inc.yo.a.inventory.count(q.id)) if r.is_empty() else int(r.trae.get(q.id, 0))
		"salir":
			if not r.is_empty() and r.res == "extraido" and (not q.has("como") or str(r.como) in q.como) and (not q.get("limpio", false) or int(r.bajas) == 0) \
					and int(r.trae_valor) >= int(q.get("valor", 0)) and int(r.grado) >= int(q.get("contrato", 0)):
				n = 1
	return mini(int(base[e.id][j]) + n, int(q.n))

## Un aviso, una vez, por cada renglón que se completa jugando.
func mirar() -> void:
	for e in l:
		for j in e.pide.size():
			var q: Dictionary = e.pide[j]
			var k := "%s%d" % [e.id, j]
			if q.k == "salir" or _dijo.has(k) or int(base[e.id][j]) >= int(q.n) or lleva(e, j) < int(q.n):
				continue
			_dijo[k] = true
			inc.aviso.emit("%s: %s%s" % [persona(e.q).n, str(q.t).to_upper(), " · AHORA SALÍ" if q.k == "traer" else ""], color(persona(e.q)))

## Los renglones que faltan del encargo seguido, para la pantalla: [texto, lleva, pide, dónde (Vector3 o null)].
func faltan() -> Array:
	var e := seguido()
	if e.is_empty() or not base.has(e.id):
		return []
	var o := []
	for j in e.pide.size():
		var n := lleva(e, j)
		if n < int(e.pide[j].n):
			var c = inc.botin.tarjetas.get(str(e.pide[j].get("id", ""))) if e.pide[j].has("en") else null
			o.append([str(e.pide[j].t), n, int(e.pide[j].n), c if c != null and c.items.any(func(x): return x[0] == e.pide[j].id) else null])      # aunque otro ya lo haya abierto: los rivales no se lo llevan
	return o

## Terminó la partida: guarda avances, se queda con lo que le trajiste, paga. r: el resultado de incursion.gd con `trae`, `trae_valor`, `como` y `grado`.
## Devuelve [{q, n, t, listo, cr, items, sigue}] para la pantalla del final.
func cerrar(r: Dictionary) -> Array:
	var o := []
	var g := _g()
	var trae: Dictionary = r.trae.duplicate()
	for e in l:
		var antes: Array = base[e.id]
		var v := []
		var salio := true
		for j in e.pide.size():
			var q: Dictionary = e.pide[j]
			var n := lleva(e, j, r)
			if q.k == "traer":                                       # si dos piden lo mismo, primero el que está antes
				n = mini(int(antes[j]) + int(trae.get(q.id, 0)), int(q.n)) if r.res == "extraido" else int(antes[j])
				var usa: int = n - int(antes[j])
				if usa > 0:
					trae[q.id] = int(trae[q.id]) - usa
					_entregar(q.id, usa, r)
			v.append(n)
			salio = salio and n >= int(q.n)
		if v == antes:
			continue
		g.va[e.id] = v
		var p := persona(e.q)
		var q2 := {"q": e.q, "n": e.n, "listo": salio, "t": "", "cr": 0, "xp": 0, "premio": ""}
		if salio:
			g.hechos.append(e.id)
			g.va.erase(e.id)
			if str(g.sigue) == e.id:
				g.sigue = str(actual(e.q).get("id", ""))
			Profile.credits += int(e.da.cr)
			for i in e.da.items:
				_dar(i, int(e.da.items[i]))
			q2.merge({"cr": int(e.da.cr), "xp": int(e.da.xp), "premio": premio(e)}, true)
		else:
			var f := []
			for j in e.pide.size():
				if v[j] != antes[j]:
					f.append("%s %d/%d" % [e.pide[j].t, v[j], int(e.pide[j].n)])
			q2.t = "  ·  ".join(f)
		q2["quien"] = p.n
		o.append(q2)
	return o

## Lo que se lleva la persona sale de lo que acabás de traer: del alijo o, si se vendió por falta de lugar, de lo cobrado.
static func _entregar(id: String, n: int, r: Dictionary) -> void:
	for k in ["alijo", "botin"]:
		for x in r[k].duplicate():
			if str(x[0]) != id or n <= 0:
				continue
			var u := mini(int(x[1]), n)
			var v := int(int(x[2]) * float(u) / maxi(int(x[1]), 1))
			if k == "alijo":
				Profile._stash_take(id, u)
			else:
				Profile.credits -= v
				r.cobro = maxi(int(r.cobro) - v, 0)
			x[1] = int(x[1]) - u
			x[2] = int(x[2]) - v
			n -= u
			if int(x[1]) <= 0:
				r[k].erase(x)

static func _dar(id: String, n: int) -> void:
	if id.begins_with("eq_"):
		for _i in n:
			Profile.gear.append(Gear.piece(id.substr(3)))
	else:
		Profile._stash_add(id, n)

## PARA QUÉ SIRVE un objeto de valor: quién lo pide, qué mejora del refugio lo usa y por qué se cambia. "" = sólo para vender.
static func usos(id: String) -> String:
	var o := []
	for e in activos():
		for q in e.pide:
			if q.k == "traer" and q.id == id and not q.has("en"):
				o.append("%s (faltan %d)" % [persona(e.q).n, int(q.n) - int(va(e)[e.pide.find(q)])])
	o.append_array(REFUGIO.usos(id))
	return ", ".join(o)
