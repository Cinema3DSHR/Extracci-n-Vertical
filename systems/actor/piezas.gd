extends RefCounted
## PIEZAS DE ARMAS (dueño 25/12/2026: «miras, silenciadores, cargadores, culatas, cañones, grip, rieles, miras nocturnas, térmicas»). Qué es cada una y qué cambia:
## data/piezas.json. Dónde va en cada una de las 71 armas y de qué color es su metal: data/montajes.json (tools/piezas/montajes.py lo mide sobre la malla).
## Las lleva puestas el arma en la meta «piezas» = {lugar: id}. Sin class_name (paquete de código).

const EQUIPO := preload("res://systems/actor/equipo.gd")
const RI := preload("res://systems/actor/rieles.gd")
const LUGARES := ["kit", "mira", "boca", "cano", "abajo", "laser", "lado", "carg", "culata", "mira2", "edicion"]
## El láser se compra o se encuentra, uno por tipo de arma (dueño 25/12/2026). Los de precisión y los revólveres no llevan.
const LASER := {"rifle": "laser_v", "smg": "laser_s", "shotgun": "laser_e", "pistol": "laser_p"}
const RIEL_ALTO := 0.0096
## Un arma de clase NEGRA (nivel VI) es la de siempre con esta «pieza» invisible: no se saca, no se vende suelta y no aparece en el banco.
const NEGRA := "negra"
static func es_negra(id: String) -> bool:
	return id.ends_with("+" + NEGRA) or id == "pz_" + NEGRA
## SEGUNDA MIRA (dueño 27/12/2026: «varias miras en los rieles»): el punto rojo de respaldo va arriba de una con aumento; el aumento 3×, detrás de un punto rojo.
## "" = van juntas; si no, por qué no.
static func traba(pz: Dictionary, id: String) -> String:
	var f := ficha(id)
	if str(f.get("s", "")) == "abajo" and pz.has("kit"):
		return "La conversión ya trae su empuñadura, de una pieza con el guardamanos"
	if str(f.get("s", "")) != "mira2":
		return ""
	var m := ficha(str(pz.get("mira", "")))
	if str(f.va) == "lente":
		if RI.puesto(pz).get("mira2", ["", 0])[0] in ["dd", "di"]:                 # en la placa a 45°, con cualquiera
			return "" if not m.is_empty() else "Es la segunda mira: primero va una en el riel de arriba"
		return "" if m.has("lomo") else "La mira chica va arriba de una con riel encima (prismática, tritio, variable…) o a 45° al costado"
	return "" if m.has("atras") else "El aumento 3× va detrás de un punto rojo, una holográfica o una reflex"
static var _vistas := {}
## La mira con la segunda puesta, como una sola: con cuál se apunta de cerca y con cuál de lejos.
static func vista(pz: Dictionary) -> Dictionary:
	var f := ficha(str(pz.get("mira", "")))
	if not pz.has("mira2") or traba(pz, str(pz.mira2)) != "":
		return f
	var canto: float = {"dd": 1.0, "di": -1.0}.get(str(RI.puesto(pz).get("mira2", ["", 0])[0]), 0.0)
	var k := "%s+%s%d" % [pz.mira, pz.mira2, int(canto)]
	if not _vistas.has(k):
		var s := ficha(str(pz.mira2))
		f = f.duplicate()
		if str(s.va) == "lente":
			f.doble = float(f.lomo[0]) + float(s.alto) if canto == 0.0 else float(s.alto)
			if f.has("z_cerca"): f.z_solo = f.z_cerca                # la variable, si se elige ella estando cerca
			f.z_cerca = s.z_cerca
			f.canto = canto
			f.ret2 = str(s.get("ret", "punto"))
		else:
			f.z_cerca = f.z1
			f.lente = [float(f.atras) + float(s.largo) + float(s.vidrio[0]), s.vidrio[1], s.vidrio[2]]
			f.v = "lente"
			f.ret = "lupa_holo" if str(f.ret) in ["holo", "cruz_r"] else "lupa"
			f.z1 = s.aum
			f.z3 = 1.8
		_vistas[k] = f
	return _vistas[k]
const CERCA := 11.0                        ## m: más cerca que esto, la variable casi no aumenta y la doble usa su punto rojo
static var _p := {}
static var _m := {}
static var _cortes := {}                   ## malla|grupos|versión → malla sin esas partes

static func _leer(r: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(r)) if FileAccess.file_exists(r) else null
	return d if d is Dictionary else {"_": {}}
static func todas() -> Dictionary:
	if _p.is_empty():
		_p = _leer("res://data/piezas.json")
	return _p
## Con una conversión puesta (KIT VEIL) cambia dónde va lo demás: montajes.json › kit pisa lo del arma.
static func montaje(arma: String, pz := {}) -> Dictionary:
	if _m.is_empty():
		_m = _leer("res://data/montajes.json")
	var m: Dictionary = _m.get(arma, {})
	return m.merged(m.kit, true) if pz.has("kit") and m.has("kit") else m
## De dónde agarra la mano de apoyo: [pieza, dónde]. Sin empuñadura, ["", …] = del guardamanos.
static func toma_de(arma: String, pz: Dictionary) -> Array:
	return [str(pz.get("kit", pz.get("abajo", ""))), va_abajo(arma, pz)]
static func ids() -> Array:
	return todas().keys().filter(func(k: String) -> bool: return not k.begins_with("_") and k != NEGRA)
static func ficha(id: String) -> Dictionary:
	return todas().get(id, {}) if not id.begins_with("_") else {}
static func nombre(id: String) -> String:
	return str(ficha(id).get("n", id))
static func nombre_lugar(l: String) -> String:
	return str(todas().get("_lugares", {}).get(l, l))

# ------------------------------------------------------------------------------------------------ ¿entra en esta arma?

static func es_pistola(arma: String) -> bool:
	var st: Dictionary = Firearm.all_stats().get(arma, {})
	return str(st.get("hold", "")) == "pistol" or str(st.get("class", "")) == "pistol"

## QUÉ VA EN CADA ARMA (dueño 27/12/2026: «hay armas que no van algunos accesorios por estética o porque no cumple una función»). Los de precisión: sin manoplas, sin linterna, sin
## caño ventilado y sólo bocas que ayudan a distancia. Subfusiles y escopetas: sin miras de mucho aumento. Los fusiles cortos: sin patas.
const NO_CORTAS := ["mira_lpvo", "mira_balis", "mira_pano"]
const CORTOS := ["cqbm4", "g36c"]
static func admite(arma: String, id: String) -> bool:
	var f := ficha(id)
	var m := montaje(arma)
	var st: Dictionary = Firearm.all_stats().get(arma, {})
	if f.is_empty() or m.is_empty() or st.is_empty():
		return false
	var pist := es_pistola(arma)
	var rev := arma.begins_with("revolver")
	var clase := str(st.get("class", "rifle"))
	var prec := clase in ["sniper", "dmr"]
	var bombeo := clase == "shotgun" and arma != "flat_shotgun_a"
	match str(f.s):
		"kit": return arma in f.armas
		"mira":
			if pist: return bool(f.get("pistola", false))
			if id in NO_CORTAS and clase in ["smg", "shotgun"]: return false
			return not bool(f.get("grande", false)) or prec          # la de pantalla completa, sólo en los de precisión
		"boca":
			if rev or arma == "shotgun_sawed": return false
			if pist: return id in ["silenciador", "comp_p"]
			return id != "comp_p" and not (prec and id in ["apagallamas", "compensador", "silenciador_c"]) and not (clase == "shotgun" and id in ["apagallamas", "compensador"])
		"cano":
			if pist or arma == "shotgun_sawed": return false
			if prec and id == "canon_vent": return false
			return id == "canon_largo" or float(m.cano[2]) - float(m.cano[1]) > 0.075
		"abajo":
			if pist or bombeo or not m.has("abajo"): return false
			if prec: return id == "bipode" and not arma in ["m4dmr", "sniper_5"]      # se tiran apoyados: nada de manoplas (dueño 27/12/2026: «queda mal»)
			return not id in ["bipode", "grip_bip"] or clase == "rifle" and not arma in CORTOS
		"laser": return not rev and id == str(LASER.get("pistol" if pist else clase, "")) and m.has("laser")
		"lado":
			if pist: return id == "linterna_p" and not rev and m.has("abajo")
			return id != "linterna_p" and m.has("lado") and not prec
		"carg":
			if not m.has("carg") or rev: return false
			return id in ["carg_amp", "carg_tiron"] or (m.has("pozo") and not prec and not arma in ["flat_shotgun_a", "flat_smg_c", "mp7"])
		"culata":
			if pist: return false
			return (id in ["culata_pleg", "culata_tubo"]) == bool(int(m.get("sin_culata", 0)))
		"mira2": return not pist and m.has("riel")
		"edicion": return true
	return false

## Las piezas puestas, sin los datos del riel.
static func puestas(pz: Dictionary) -> Array:
	return RI.solo(pz).values()
## Le sirve a esa arma, aunque sea sólo en un riel especial: el láser chico, arriba de una mira larga.
static func le_va(arma: String, id: String) -> bool:
	return admite(arma, id) or (id == "laser_s" and RI.tiene(arma) and id in RI.catalogo(arma, "enc"))

static func lugares(arma: String) -> Array:
	return LUGARES.filter(func(l: String) -> bool: return ids().any(func(i: String) -> bool: return str(ficha(i).s) == l and admite(arma, i)))
static func para(arma: String, lugar: String) -> Array:
	return ids().filter(func(i: String) -> bool: return str(ficha(i).s) == lugar and admite(arma, i))

## Sólo las que entran, cada una en su lugar. (Hasta la 0.99.2 el láser verde iba en el riel, en cualquier arma larga: se cambia por el que le toca a ésta.)
static func limpias(arma: String, pz) -> Dictionary:
	var r := {}
	if pz is Dictionary:
		var hay := {}
		for q in pz:
			var i := str(pz[q])
			if i == "laser_v" and not admite(arma, i):
				i = str(LASER.get(str(Firearm.all_stats().get(arma, {}).get("class", "")), ""))
			if i != "" and admite(arma, i):
				hay[str(ficha(i).s)] = i
		var donde := RI.puesto(pz)
		if str(pz.get("laser", "")) == "laser_s" and not hay.has("laser") and donde.get("laser", ["", 0])[0] == "enc" and RI.tiene(arma):
			hay["laser"] = "laser_s"                                    # el chico, arriba de una mira larga: en cualquier arma larga (dueño 29/12/2026)
		if not donde.is_empty():
			r["rieles"] = pz.rieles
		for l in LUGARES:
			if hay.has(l) and traba(r, str(hay[l])) == "":
				r[l] = hay[l]
		if r.has("rieles"):
			var q := RI.normal(arma, r)
			r.erase("rieles")
			var d := RI.leer(q)
			if r.has("laser") and not admite(arma, str(r.laser)) and d.get("laser", ["", 0])[0] != "enc":
				r.erase("laser")
			if r.has("mira2") and traba(r.merged({"rieles": q}), str(r.mira2)) != "":
				r.erase("mira2")
			if q != "":
				r["rieles"] = q
	return r

## Un surtido al azar para armas encontradas y rivales: `suerte` 0…1 (más piezas y mejores con contratos más difíciles).
static func al_azar(arma: String, suerte: float, rng: RandomNumberGenerator = null) -> Dictionary:
	var r := {}
	for l in LUGARES:
		var az := rng.randf() if rng else randf()
		if az > (0.12 + suerte * 0.42) * (0.3 if l == "kit" else 1.0):
			continue
		var op := para(arma, l).filter(func(i: String) -> bool: return traba(r, i) == "")
		var pesos := op.map(func(i: String) -> float: return pow(0.30 + suerte * 0.55, float(ficha(i).tier) - 1.0))
		var tot := 0.0
		for p in pesos: tot += p
		var q := (rng.randf() if rng else randf()) * tot
		for k in op.size():
			q -= pesos[k]
			if q <= 0.0:
				r[l] = op[k]
				break
	return r

## Un arma con sus piezas, como objeto de inventario: «w_ak47+mira_holo+silenciador» (y «+@laser.der.2», en qué riel va lo que se corrió de su lugar). Así viaja entera por muebles, cuerpos, mochilas y el alijo.
static func id_arma(arma: String, pz := {}) -> String:
	var id := "w_" + arma
	if pz.has("rieles"):
		id += "+@" + str(pz.rieles)
	for l in LUGARES:
		if pz.has(l):
			id += "+" + str(pz[l])
	registrar(id)
	return id
static func de_id(id: String) -> Dictionary:
	var r := {}
	for q in id.split("+").slice(1):
		if q.begins_with("@"):
			r["rieles"] = q.substr(1)
		else:
			r[str(ficha(q).get("s", ""))] = q
	return r
## Da de alta el objeto para que el inventario lo conozca (nombre, valor…). También sirve con uno recién leído del perfil.
static func registrar(id: String) -> void:
	if not "+" in id or Inventory.defs().has(id):
		return
	var base: Dictionary = Inventory.defs().get(id.get_slice("+", 0), {})
	if base.is_empty():
		return
	var df := base.duplicate()
	df.value = int(base.get("value", 0)) + int(valor(de_id(id)) * 0.4)
	df.piezas = true
	Inventory.defs()[id] = df

## Color del rayo de mi arma: el que elegí en el banco (dueño 25/12/2026: «¿puedo meterle rojo si quiero?»; gratis, para cada arma) o, si no toqué nada, el que trae el láser.
static func rayo_verde(arma: String, de_fabrica: bool) -> bool:
	var q = Profile.selected.get("rayo:" + arma.get_slice("+", 0))
	return de_fabrica if q == null else str(q) == "verde"

static func valor(pz: Dictionary) -> int:
	var v := 0
	for l in pz:
		v += int(ficha(str(pz[l])).get("precio", 0))
	return v

# ------------------------------------------------------------------------------------------------ lo que cambia

static func de(w) -> Dictionary:
	return w.get_meta("piezas", {}) if w != null and is_instance_valid(w) else {}
static func clave(w) -> String:
	if w == null: return ""
	var pz := de(w)
	return str(w.id) if pz.is_empty() else "%s|%s" % [w.id, ",".join(pz.values())]
static func mira_de(w) -> Dictionary:
	return vista(de(w))
static func ef(w, k: String, base := 1.0) -> float:
	return float(w.stats.get(k, base)) if w != null else base

## Las cifras del arma con sus piezas y su munición. Se recalculan siempre desde data/weapons.json (cambiar de munición las pisa: al_dia lo nota y las repone).
static func cifras(arma: String, pz: Dictionary, municion := "std") -> Dictionary:
	var st: Dictionary = Ammo.apply(Firearm.all_stats()[arma], arma, municion if municion in Ammo.TYPE_ORDER else "std")
	st["_pz"] = true
	var m := Ammo.mods(arma, municion)                       # lo que cambia el cartucho además de lo que hace Ammo.apply (data/ammo.json, tools/ammo/gen_ammo.py)
	if m.has("postas"):
		st["pellets"] = maxi(roundi(float(Firearm.all_stats()[arma].get("pellets", 1)) * float(m.postas)), 1)
	st["range"] = float(st.get("range", 40.0)) * float(m.get("alcance", 1.0))
	st["recoil"] = float(st.get("recoil", 1.0)) * float(m.get("culata", 1.0))
	for k in ["muro", "quema", "explota", "fuerza"]:
		if m.has(k):
			st[k] = m[k]
	for l in pz:
		var f := ficha(str(pz[l]))
		for k in f:
			match str(k):
				"recoil", "spread", "reload", "range", "damage", "speed", "mag": st[k] = float(st.get(k, 1.0)) * float(f[k])
				"ruido": st["noise"] = float(st.get("noise", 40.0)) * float(f[k])
				"mira": st["pz_mira"] = float(st.get("pz_mira", 1.0)) * float(f[k])
				"peso": st["pz_peso"] = float(st.get("pz_peso", 1.0)) * float(f[k])
				"cadera", "calor", "fogonazo": st["pz_" + str(k)] = float(st.get("pz_" + str(k), 1.0)) * float(f[k])
				"bipode": st["pz_bipode"] = float(f[k])
				"suppressed": st["suppressed"] = true
				"luz": st["pz_luz"] = 1
	if pz.has("laser"): st["pz_laser"] = 2 if str(ficha(str(pz.laser)).get("rayo", "")) == "verde" else 1
	st["mag"] = roundi(float(st.mag))
	return st

## Carga otro tipo de bala, con sus cifras. La reserva de cada tipo la lleva el arma.
static func bala(w, tipo: String) -> void:
	w.set_ammo(tipo)
	al_dia(w)

## Cambiar de bala con el arma en la mano: lo que estaba en el cargador vuelve a la reserva y hay que recargar (antes las cargadas se volvían de la otra gratis).
static func cambiar_bala(w, tipo: String) -> bool:
	if tipo == w.ammo_type or int(w.reserves.get(tipo, 0)) <= 0:
		return false
	w.cancel_reload()
	w.reserve += w.mag
	w.mag = 0
	w.set_meta("sin_carg", true)
	bala(w, tipo)
	return true

## Color de la vaina de cada cartucho de escopeta (el mismo del ícono) y nombre corto para el HUD.
const COLOR_12 := {"std": Color(0.62, 0.10, 0.08), "hp": Color(0.17, 0.18, 0.19), "tr": Color(0.80, 0.33, 0.07), "in": Color(0.12, 0.27, 0.72), "fl": Color(0.05, 0.30, 0.12), "ap": Color(0.03, 0.03, 0.035)}
static func color_bala(w) -> Color:
	return COLOR_12.get(str(w.ammo_type), COLOR_12.std) if w != null and Ammo.is_shotgun(w.id) else Color("c79a45")

static func nombre_bala(arma: String, tipo: String) -> String:
	return str((Ammo.data().shotgun_types if Ammo.is_shotgun(arma) else Ammo.data().types).get(tipo, {}).get("name", tipo)).get_slice(" (", 0)

## Lo que hace una bala en esa arma, en números y sin adornos (banco de armas, fichas).
static func bala_dice(arma: String, tipo: String) -> String:
	var st := cifras(arma, {}, tipo)
	var o := ["%d %s de %.0f" % [int(st.pellets), "dardos" if tipo == "tr" else "postas", float(st.damage)] if int(st.pellets) > 1 else "Daño %.0f" % float(st.damage)]
	if st.has("explota"):
		o.append("explosión %.0f a %.1f m" % [float(st.explota[1]), float(st.explota[0])])
	if st.has("quema"):
		o.append("quema %.0f en %.0f s" % [float(st.quema[0]) * float(st.quema[1]), float(st.quema[0])])
	if Ammo.is_shotgun(arma):
		o.append("alcance %.0f m" % float(st.range))
	return " · ".join(o)

static func al_dia(w) -> void:
	if w != null and not w.stats.has("_pz"):
		w.stats = cifras(w.id, de(w), w.ammo_type)

## Le pone estas piezas al arma (y le saca las que tenía): cifras, forma y boca del caño. Devuelve los cartuchos que ya no entran en el cargador.
static func poner(w, pz: Dictionary) -> int:
	pz = limpias(w.id, pz)
	var antes := de(w)
	if antes == pz and (w.has_meta("n_piezas") or pz.is_empty()):
		al_dia(w)
		return 0
	w.set_meta("piezas", pz)
	w.stats = cifras(w.id, pz, w.ammo_type)
	var sobra := maxi(w.mag - w.mag_cap(), 0)
	w.mag -= sobra
	_forma(w, pz)
	return sobra

# ------------------------------------------------------------------------------------------------ la forma

static func _forma(w, pz: Dictionary) -> void:
	if not w.has_meta("boca0"):
		w.set_meta("boca0", w.muzzle)
		w.set_meta("fondo0", w.butt)
		w.set_meta("sin_culata0", w.extended)
		w.set_meta("apoyo0", w.support)
	var v = w.get_meta("n_piezas") if w.has_meta("n_piezas") else null
	if v != null and is_instance_valid(v):
		v.get_parent().remove_child(v)
		v.free()
	var a := armar(w.id, pz, false)
	w.muzzle = (w.get_meta("boca0") as Vector3) + (a.boca as Vector3)
	w.butt = (w.get_meta("fondo0") as Vector3) + (a.fondo as Vector3)
	w.extended = bool(w.get_meta("sin_culata0")) and not pz.has("culata")
	w.support = (w.get_meta("apoyo0") as Vector3) + Vector3(0, 0, RI.corre_mano(w.id, pz))
	w.set_meta("n_piezas", a.n)
	w.set_meta("n_carg", a.carg)
	if a.has("luz"): w.set_meta("luz", a.luz)
	elif w.has_meta("luz"): w.remove_meta("luz")
	if a.laser != null: w.set_meta("laser", a.laser)
	elif w.has_meta("laser"): w.remove_meta("laser")
	w.add_child(a.n)
	for mi in w.model.find_children("*", "MeshInstance3D", true, false):
		if not mi.has_meta("malla0"):
			mi.set_meta("malla0", mi.mesh)
		var m0: Mesh = mi.get_meta("malla0")
		mi.mesh = recortar(m0, pz)
	for k in ["clip_mats_dentro", "clip_mats_fuera"]:
		if w.has_meta(k): w.remove_meta(k)

## El modelo de cada arma que se usó queda en la memoria hasta salir de la partida (28/12/2026). Firearm.create lo pide al disco y nadie lo guardaba: cada vez que uno caía y se
## le soltaba el fusil, el teléfono volvía a leer del disco el arma entera en ese cuadro (el mismo AK‑47, cinco veces en veinte segundos).
static var _armas := {}
static func retener(id: String) -> void:
	if _armas.has(id):
		return
	var r := "res://assets/lined/weapons_skin/%s.scn" % str(Firearm.all_stats().get(id, {}).get("model", ""))
	_armas[id] = load(r) if ResourceLoader.exists(r) else null
static func soltar_armas() -> void:
	_armas.clear()

## Copia del arma con sus piezas para mostrarla colgada, en el piso o en un menú (sin cifras).
static func copia(w) -> Node3D:
	return copia_de(w.id, de(w))
static func copia_de(arma: String, pz: Dictionary) -> Node3D:
	if EQUIPO.ROPA.partidas > 0:
		retener(arma)
	var f := Firearm.create(arma)
	if not pz.is_empty():
		poner(f, pz)
	var n := Node3D.new()
	var m: Node3D = f.model
	f.remove_child(m)
	n.add_child(m)
	if f.has_meta("n_piezas"):
		var p: Node3D = f.get_meta("n_piezas")
		f.remove_child(p)
		n.add_child(p)
	f.free()
	return n

static func _en_arma(mi: Node3D, w: Node) -> Transform3D:
	var x := Transform3D()
	var p: Node = mi
	while p != null and p != w:
		x = (p as Node3D).transform * x
		p = p.get_parent()
	return x

const DEL_OTRO := Vector3(-1, 1, 1)
## Las piezas de `pz` acomodadas en el espacio del arma. `costado` = las que van a un lado ([nodo, su lugar, su lugar con el arma en espejo]): en 1.ª persona, con el
## hombro izquierdo el arma se dibuja reflejada y el láser o la linterna tienen que seguir viéndose del lado en que están puestos (`laser_i` = el rayo, ídem).
## El rayo sale del vidrio del aparato (dueño: «saliendo de su láser, no de la boca del cañón»): en las armas largas, acostado contra el costado izquierdo del
## guardamanos, donde midió tools/piezas/laser.py; en las pistolas, colgado abajo (con la linterna de pistola puesta, sale de la misma linterna).
##  {n, boca, fondo (cuánto se corren), mira (centro del visor), mira2 (el punto rojo de una doble), laser (de dónde sale el rayo)}
## Dónde va colgada la pieza de abajo del guardamanos (espacio del arma): ahí la toma la mano de apoyo.
static func va_abajo(arma: String, pz := {}) -> Vector3:
	var a: Array = montaje(arma, pz).get("abajo", [0.0, 0.0])
	return Vector3(0, float(a[0]) + 0.003, float(a[1]))

static func armar(arma: String, pz: Dictionary, primera: bool) -> Dictionary:
	var n := Node3D.new()
	n.name = "Piezas"
	var m := montaje(arma, pz)
	var cg := Node3D.new()                                                  # lo que sale con el cargador al recargar
	cg.name = "Cargador"
	n.add_child(cg)
	var r := {"n": n, "boca": Vector3.ZERO, "fondo": Vector3.ZERO, "mira": null, "mira2": null, "laser": null, "f": {}, "carg": cg, "costado": [], "laser_i": null}
	if m.is_empty():
		return r
	var pone := func(modelo: String, x: Transform3D, zurdo = null) -> void:
		var o := EQUIPO.objeto(modelo, primera)
		if o == null:
			return
		if primera and zurdo is Transform3D:
			r.costado.append([o, x, zurdo])
		o.transform = x
		if not primera:
			o.visibility_range_end = 24.0                                # de lejos no se distinguen: no se dibujan
		var t: Array = m.get("tono_c" if modelo.begins_with("carg") else "tono", m.get("tono", [0.5, 0.5, 0.5]))
		var tv := Vector3(t[0], t[1], t[2])
		if modelo in ["carg_tambor", "carg_cuello"] and m.has("tono"):      # el tambor es del metal del arma, no del color de su cargador
			tv = tv.lerp(Vector3(m.tono[0], m.tono[1], m.tono[2]), 0.7)
		o.set_instance_shader_parameter("tono", tv)
		(cg if modelo.begins_with("carg") else n).add_child(o)
	var pist := es_pistola(arma)
	var by := float(m.boca[0])
	var bz := float(m.boca[1])
	if pz.has("kit"):                                                  # adelante, atrás y su freno (se va si va otra cosa en la boca)
		pone.call(str(pz.kit), Transform3D(Basis(), Vector3(0, float(m.va[0]), float(m.va[1]))))
		pone.call(str(pz.kit) + "_c", Transform3D(Basis(), Vector3(0, float(m.va_c[0]), float(m.va_c[1]))))
		if not pz.has("boca") and str(pz.get("cano", "")) != "canon_largo":
			pone.call(str(pz.kit) + "_b", Transform3D(Basis(), Vector3(0, by, bz)))
			bz -= 0.042
	if pz.has("cano"):
		if str(pz.cano) == "canon_largo":
			var e := clampf(float(m.boca[2]) / 0.0116, 0.95, 1.5)
			pone.call("canon_largo", Transform3D(Basis().scaled(Vector3(e, e, 1)), Vector3(0, by, bz)))
			bz -= 0.0860
		else:
			var largo := float(m.cano[2]) - bz - 0.008
			var e := clampf(float(m.cano[3]) / 0.0118, 0.9, 1.4)
			pone.call(str(pz.cano), Transform3D(Basis().scaled(Vector3(e, e, clampf(largo / 0.128, 0.5, 1.5))), Vector3(0, by, bz)))
	if pz.has("boca"):
		var md: String = "silenciador_p" if pist and pz.boca == "silenciador" else str(pz.boca)
		var fb := ficha(str(pz.boca))
		var rb := 0.0094 if pz.has("cano") and pz.cano == "canon_largo" else float(m.boca[2])
		var e := clampf(rb / (0.0140 if md == "silenciador_p" else float(fb.get("rad", 0.0108))), 0.9, 1.7 if md.begins_with("sil") else 1.35)
		pone.call(md, Transform3D(Basis().scaled(Vector3(e, e, 1)), Vector3(0, by, bz)))
		bz -= 0.128 if md == "silenciador_p" else float(fb.get("avance", 0.0))
	r.boca = Vector3(0, 0, bz - float(m.boca[1]))
	if pz.has("mira"):
		var f := vista(pz)
		var y := float(m.riel[0])
		var rz := float(m.mira_z)                                          # el riel agregado queda en su lugar; la mira se corre sobre él
		var mz := rz + (0.0 if pist else RI.z_mira(arma, pz) - rz)
		var s2 := ficha(str(pz.get("mira2", ""))) if f.has("lente") or f.has("doble") else {}
		if str(s2.get("va", "")) == "punto":                               # los dos en fila: el punto rojo se adelanta lo que haga falta para que el aumento entre en el riel
			var mz0 := mz
			mz -= clampf(mz + float(f.atras) + float(s2.largo) + 0.020 - float(m.riel[2]), 0.0, maxf(mz - 0.045 - float(m.riel[1]), 0.0))
			rz += mz - mz0
		if not pist and int(m.riel[3]) == 0:
			pone.call("riel_sup", Transform3D(Basis(), Vector3(0, y - 0.001, rz + (0.035 if str(s2.get("va", "")) == "punto" else 0.0))))
			y += RIEL_ALTO - 0.001
		pone.call(str(pz.mira), Transform3D(Basis(), Vector3(0, y - 0.0005, mz)))
		if str(s2.get("va", "")) == "punto":
			pone.call("lupa", Transform3D(Basis(), Vector3(0, y - 0.0005 + float(f.eje) - 0.0380, mz + float(f.atras) + float(s2.largo))))
		elif str(s2.get("va", "")) == "lente":
			var md2 := str(s2.get("m", pz.mira2))
			var canto := float(f.get("canto", 0.0))
			if canto == 0.0:
				pone.call(md2, Transform3D(Basis(), Vector3(0, y + float(f.lomo[0]), mz + float(f.lomo[1]))))
			else:                                                        # a 45°: en 1.ª persona con el arma en espejo, del otro lado de la malla para seguir en su costado de verdad
				var a := RI.placa(arma, pz, canto, float(s2.alto))
				var b := RI.placa(arma, pz, -canto, float(s2.alto))
				pone.call("mont45", a.placa, b.placa)
				pone.call(md2, a.mira, b.mira)
				r.mira2 = (a if canto > 0.0 else b).ojo                    # siempre a la derecha de la malla: es el único lado que se puede usar inclinando
		if pz.get("laser", "") == "laser_s" and RI.donde(arma, pz, "laser") == "enc" and ficha(str(pz.mira)).has("lomo"):
			var lm: Array = ficha(str(pz.mira)).lomo
			var a := RI.encima(pz, Vector3(0, y + float(lm[0]), mz + float(lm[1])))
			pone.call(a.m, a.x)
			r.laser = a.sale
		r.mira = Vector3(0, y + float(f.eje), mz)
		if f.has("doble") and r.mira2 == null:
			r.mira2 = Vector3(0, y + float(f.doble), mz + (float(f.lomo[1]) if f.has("lomo") else 0.0))
		if pz.mira == "mira_hierro":                                    # el guion, bien adelante y a la altura del alza
			var g: Array = m.get("frente", [y, float(m.riel[1]) + 0.012])
			if absf(float(g[0]) - y) > 0.020 or float(g[1]) > float(m.mira_z) - 0.10:
				g = [y, minf(float(m.riel[1]) + 0.012, float(m.mira_z) - 0.06)]
			var e := (y + float(f.eje) - float(g[0])) / float(f.eje)
			pone.call("mira_hierro_f", Transform3D(Basis().scaled(Vector3(1, e, 1)), Vector3(0, float(g[0]) - 0.0005, float(g[1]))))
		r.f = f
	if pz.has("abajo"):
		pone.call(str(pz.abajo), Transform3D(Basis(), va_abajo(arma, pz)))
	var elegido := RI.puesto(pz) if not pist else {}                       # lo que el jugador puso en un riel a elección
	for s in ["lado", "laser"]:
		if not pz.has(s) or not elegido.has(s) or elegido[s][0] == "enc":
			continue
		var a := RI.aparato(arma, pz, s)
		var b := RI.aparato(arma, pz, s, true) if primera and elegido[s][0] != "aba" else {}
		if a.tramo != null:
			pone.call("tramo", a.tramo, b.get("tramo"))
		pone.call(a.m, a.x, b.get("x"))
		if s == "lado":
			r.luz = a.sale
		else:
			r.laser = a.sale
			r.laser_i = b.get("sale")
	if pz.has("lado") and not elegido.has("lado"):
		if pz.lado == "linterna_p":
			pone.call("linterna_p", Transform3D(Basis(), Vector3(0, float(m.abajo[0]) + 0.002, float(m.abajo[1]))))
			r.luz = Vector3(0, float(m.abajo[0]) - 0.020, float(m.abajo[1]) - 0.045)
			r.laser = r.luz
		else:
			var q: Array = m.lado
			var o := Vector3(float(q[0]) - 0.001, float(q[1]), float(q[2]))
			pone.call("linterna", Transform3D(Basis(), o), Transform3D(Basis(Vector3.BACK, PI), o * DEL_OTRO))
			r.luz = Vector3(float(q[0]) + 0.024, float(q[1]), float(q[2]) - 0.068)
	if pz.has("laser") and not elegido.has("laser"):
		var md := str(ficha(str(pz.laser)).get("m", pz.laser))
		if pz.laser == "laser_v":                                          # el de fusil es grande: acostado contra el costado izquierdo (arriba taparía la mira)
			var q: Array = m.lado
			var o := Vector3(-float(q[0]) + 0.004, float(q[1]), float(q[2]))
			pone.call(md, Transform3D(Basis(Vector3.BACK, PI * 0.5), o), Transform3D(Basis(Vector3.BACK, -PI * 0.5), o * DEL_OTRO))
			r.laser = Vector3(-float(q[0]) - 0.018, float(q[1]) - 0.0135, float(q[2]) - 0.055)
			r.laser_i = (r.laser as Vector3) * DEL_OTRO + Vector3(0, 0.027, 0)
		elif int(m.laser[3]) == 0:
			var q: Array = m.laser
			var d := float(m.get("laser_d", -float(q[0])))
			var ad := 0.0310 if md == "laser_e" else 0.0226
			pone.call(md, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(float(q[0]) + 0.001, float(q[1]), float(q[2]))), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(d - 0.001, float(q[1]), float(q[2]))))
			r.laser = Vector3(float(q[0]) - 0.0190, float(q[1]), float(q[2]) - ad)
			r.laser_i = Vector3(d + 0.0190, float(q[1]), float(q[2]) - ad)
		elif pz.get("lado", "") == "linterna_p":
			r.laser = r.luz
		else:
			var o := Vector3(0, float(m.laser[1]) + 0.001, float(m.laser[2]) - (0.048 if pz.has("abajo") else 0.0))
			pone.call(md, Transform3D(Basis(), o))
			r.laser = o + Vector3(0, -0.0132 if md == "laser_p" else -0.0200, -0.0236)
	if pz.has("carg") and pz.carg == "carg_tambor":                       # el tambor va EN LUGAR del cargador: un cuello corto en el brocal y el tambor abajo
		var q: Array = m.pozo
		var b := Basis(Vector3.RIGHT, deg_to_rad(float(q[5])))
		var pos := Vector3(float(q[0]), float(q[1]), float(q[2]))
		pone.call("carg_cuello", Transform3D(b * Basis().scaled(Vector3(clampf(float(q[3]) / 0.0128, 0.6, 1.7), 1.0, clampf(float(q[4]) / 0.0325, 0.5, 1.5))), pos))
		pone.call("carg_tambor", Transform3D(b, pos - b.y * 0.030))
	elif pz.has("carg"):
		var q: Array = m.carg
		var e := Vector3(clampf(float(q[3]) / 0.0128, 0.7, 1.5), 1.0, clampf(float(q[4]) / 0.0325, 0.45, 1.5))
		if pist: e.y = 0.62
		var b := Basis(Vector3.RIGHT, deg_to_rad(float(q[5])))
		var pos := Vector3(float(q[0]), float(q[1]), float(q[2])) + b.y * 0.004
		pone.call(str(pz.carg), Transform3D(b * Basis().scaled(e), pos))
	if pz.has("culata"):
		var q: Array = m.culata
		if str(pz.culata) in ["culata_pleg", "culata_tubo"]:
			pone.call(str(pz.culata), Transform3D(Basis(), Vector3(0, float(q[0]), float(q[1]))))
			r.fondo = Vector3(0, -0.012, 0.205)
		else:
			pone.call(str(pz.culata), Transform3D(Basis().scaled(Vector3(clampf(float(q[3]) / 0.0180, 0.6, 1.5), clampf(float(q[2]) / 0.058, 0.6, 1.35), 1)), Vector3(0, float(q[0]), float(q[1]) - 0.001)))
			r.fondo = Vector3(0, 0, 0.026 if pz.culata == "culata_cant" else 0.041)
	return r

## Las partes de un arma: cada malla guarda (meta «partes», tools/armas) de qué grupo es cada triángulo, en la versión entera y en las livianas.
const G_MIRA := 1
const G_KIT := 2
const G_CARG := 4
const G_MOVIL := 8                          ## la corredera o el bombeo
## La malla sin lo de fábrica que estas piezas reemplazan: la mira, lo que saca la conversión y, con el tambor, el cargador.
static func recortar(m: Mesh, pz: Dictionary, nivel := 0, ademas := 0, solo := 0) -> Mesh:
	return parte(m, (G_MIRA if pz.has("mira") else 0) | (G_KIT if pz.has("kit") else 0) | (G_CARG if pz.get("carg", "") == "carg_tambor" else 0) | ademas, nivel, solo)

## `m` sin los grupos `quita` (o sólo con los de `solo`). `nivel` 0 = entera, con sus versiones para lejos · 1, 2… = siempre esa versión (1.ª persona: está pegada a la cámara).
static func parte(m: Mesh, quita: int, nivel := 0, solo := 0) -> Mesh:
	if m == null or not m.has_meta("partes") or (quita == 0 and nivel == 0 and solo == 0):
		return m
	var k := "%d|%d|%d|%d" % [m.get_instance_id(), quita, nivel, solo]
	if _cortes.has(k):
		return _cortes[k]
	var pa: Array = m.get_meta("partes")
	var a := ArrayMesh.new()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var vs := [[0.0, arr[Mesh.ARRAY_INDEX], pa[s].g]] + (pa[s].l as Array)
		var base := PackedInt32Array()
		var lods := {}
		var ult := 0
		for j in range(mini(nivel, vs.size() - 1), vs.size()):
			var ix: PackedInt32Array = vs[j][1]
			var g: PackedInt32Array = vs[j][2]
			var va := PackedInt32Array()
			for i in range(0, g.size(), 3):
				if g[i] & quita == 0 and (solo == 0 or g[i] & solo != 0):
					va.append_array(ix.slice(g[i + 1], g[i + 1] + g[i + 2]))
			if ult == 0:
				base = va
				ult = maxi(va.size(), 1)
				if nivel > 0:
					break
			elif va.size() >= 12 and va.size() < ult * 0.85:
				lods[float(vs[j][0])] = va
				ult = va.size()
		arr[Mesh.ARRAY_INDEX] = base if base.size() > 0 else PackedInt32Array([0, 0, 0])
		a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods, m.surface_get_format(s) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		a.surface_set_material(s, m.surface_get_material(s))
	_cortes[k] = a
	return a

# ------------------------------------------------------------------------------------------------ aumento y visión

## Aumento al apuntar (0 = el de siempre del arma). `lejos` = m hasta lo que hay en el centro de la vista al empezar a apuntar.
static func aumento(w, primera: bool, lejos := 99.0) -> float:
	var f := mira_de(w)
	if f.is_empty():
		return 0.0
	if con_segunda(f, lejos):
		return float(f.z_cerca)
	if absf(lejos) < CERCA and not f.has("doble") and f.has("z_cerca"):      # la variable
		return float(f.z_cerca)
	if absf(lejos) < CERCA and f.has("z_solo"):
		return float(f.z_solo)
	return float(f.z1 if primera else f.z3)

## DOS MIRAS: `lejos` dice con cuál se apunta. Menos de CERCA, con la segunda (la de arriba, la de 45°, el punto de una doble); con signo menos, con la principal a esa distancia.
static func con_segunda(f: Dictionary, lejos: float) -> bool:
	return f.has("doble") and lejos >= 0.0 and lejos < CERCA
static func tiene_dos(w) -> bool:
	return mira_de(w).has("doble")
## Para dónde está la segunda: 0 arriba, 1 a 45° a la derecha, −1 a la izquierda.
static func canto(w) -> float:
	return float(mira_de(w).get("canto", 0.0))
## Con cuál se apunta a algo que está a `lejos` metros. `orden`: −1 sola, por distancia · 0 la principal · 1 la segunda. `hombro`: 1 derecho, −1 izquierdo: la de 45° sólo sirve
## desde su hombro (la derecha se levanta inclinando el fusil a la izquierda; para la otra hay que cambiarlo de lado).
static func elige(w, lejos: float, orden := -1, hombro := 1.0) -> float:
	var f := mira_de(w)
	if not f.has("doble"):
		return absf(lejos)
	var c := float(f.get("canto", 0.0))
	var sirve := c == 0.0 or c == hombro
	var segunda := sirve and (orden == 1 or (orden == -1 and absf(lejos) < CERCA and f.has("lente")))
	return 0.0 if segunda else -maxf(absf(lejos), 0.01)

## El zoom se ve adentro de la lente, con el arma a la vista (lente.gd). Pantalla completa, sólo la larga y las de fábrica de los francotiradores.
static func en_la_lente(w, lejos := 99.0) -> bool:
	var f := mira_de(w)
	return f.has("lente") and not bool(f.get("grande", false)) and not con_segunda(f, lejos)
